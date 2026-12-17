import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../core/uuid.dart';
import '../models/shift.dart';
import '../repositories/shift_repository.dart';

class SqliteShiftRepository implements ShiftRepository {
  SqliteShiftRepository();

  /// Owner used for shifts saved before accounts existed (Phase 3). The
  /// first account that signs in on the phone takes them over.
  static const legacyUserId = 'local-demo';

  String? _userId;
  Future<Database>? _opening;

  Future<Database> _database() async {
    try {
      return await (_opening ??= _open());
    } catch (_) {
      _opening = null; // A failed initialization can be retried.
      rethrow;
    }
  }

  Future<Database> _open() async {
    final folder = await getDatabasesPath();
    return openDatabase(
      p.join(folder, 'spentr_phase3.db'),
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE shifts (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            user_id TEXT NOT NULL,
            server_id TEXT,
            start_time INTEGER NOT NULL,
            end_time INTEGER NOT NULL,
            duration_ms INTEGER NOT NULL,
            note TEXT NOT NULL,
            tags TEXT NOT NULL,
            links TEXT NOT NULL,
            updated_at INTEGER NOT NULL,
            is_synced INTEGER NOT NULL DEFAULT 0,
            is_deleted INTEGER NOT NULL DEFAULT 0,
            CHECK(end_time > start_time),
            CHECK(duration_ms >= 0 AND duration_ms <= end_time - start_time)
          )
        ''');
        await db.execute(
          'CREATE INDEX shifts_owner_start ON shifts(user_id, start_time DESC)',
        );
      },
    );
  }

  String get _owner {
    final id = _userId;
    if (id == null) throw StateError('Sign in to save shifts.');
    return id;
  }

  @override
  Future<void> useAccount(String userId) async {
    if (userId.trim().isEmpty) throw ArgumentError('userId is required.');
    final db = await _database();
    await db.transaction((txn) async {
      await txn.update(
        'shifts',
        {'user_id': userId},
        where: 'user_id = ?',
        whereArgs: [legacyUserId],
      );
      // Phase 3 rows have no server id yet; give each one so it can sync.
      final missing = await txn.query(
        'shifts',
        columns: ['id'],
        where: 'user_id = ? AND server_id IS NULL',
        whereArgs: [userId],
      );
      for (final row in missing) {
        await txn.update(
          'shifts',
          {'server_id': newUuid(), 'is_synced': 0},
          where: 'id = ?',
          whereArgs: [row['id']],
        );
      }
    });
    _userId = userId;
  }

  @override
  void clearAccount() => _userId = null;

  @override
  Future<List<Shift>> getAll() async {
    final userId = _userId;
    if (userId == null) return const [];
    final db = await _database();
    final rows = await db.query(
      'shifts',
      where: 'user_id = ? AND is_deleted = 0',
      whereArgs: [userId],
      orderBy: 'start_time DESC, id DESC',
    );
    return rows.map(Shift.fromMap).toList();
  }

  @override
  Future<Shift> insert(Shift shift) async {
    shift.validate();
    if (shift.id != null || shift.isDeleted) {
      throw ArgumentError('A new shift must not have an ID or be deleted.');
    }
    final owner = _owner;
    final db = await _database();
    final saved = shift.copyWith(
      serverId: shift.serverId ?? newUuid(),
      updatedAt: DateTime.now().toUtc(),
      isSynced: false,
    );
    final id = await db.insert('shifts', {...saved.toMap(), 'user_id': owner});
    return saved.copyWith(id: id);
  }

  @override
  Future<void> update(Shift shift) async {
    shift.validate();
    if (shift.id == null || shift.isDeleted) {
      throw ArgumentError('An existing active shift is required.');
    }
    final owner = _owner;
    final db = await _database();
    final values = shift.toMap()..remove('id');
    final changed = await db.update(
      'shifts',
      values,
      where: 'id = ? AND user_id = ? AND is_deleted = 0',
      whereArgs: [shift.id, owner],
    );
    if (changed != 1) throw StateError('The shift no longer exists.');
  }

  @override
  Future<void> softDelete(int id) async {
    final owner = _owner;
    final db = await _database();
    final changed = await db.update(
      'shifts',
      {
        'is_deleted': 1,
        'is_synced': 0,
        'updated_at': DateTime.now().toUtc().millisecondsSinceEpoch,
      },
      where: 'id = ? AND user_id = ? AND is_deleted = 0',
      whereArgs: [id, owner],
    );
    if (changed != 1) throw StateError('The shift no longer exists.');
  }

  @override
  Future<List<Shift>> pendingSync() async {
    final userId = _userId;
    if (userId == null) return const [];
    final db = await _database();
    final rows = await db.query(
      'shifts',
      where: 'user_id = ? AND is_synced = 0 AND server_id IS NOT NULL',
      whereArgs: [userId],
      orderBy: 'updated_at ASC',
    );
    return rows.map(Shift.fromMap).toList();
  }

  @override
  Future<void> markSynced(Shift sent, Shift stored) async {
    final owner = _owner;
    final db = await _database();
    final serverWon = stored.updatedAt.isAfter(sent.updatedAt);
    final values = serverWon
        ? (_remoteValues(stored)..['is_synced'] = 1)
        : <String, Object?>{'is_synced': 1};
    // Only if nobody edited the row while the push was in flight.
    await db.update(
      'shifts',
      values,
      where: 'id = ? AND user_id = ? AND updated_at = ?',
      whereArgs: [
        sent.id,
        owner,
        sent.updatedAt.toUtc().millisecondsSinceEpoch,
      ],
    );
  }

  @override
  Future<void> applyRemote(Shift remote) async {
    final owner = _owner;
    final db = await _database();
    final rows = await db.query(
      'shifts',
      where: 'user_id = ? AND server_id = ?',
      whereArgs: [owner, remote.serverId],
      limit: 1,
    );
    if (rows.isEmpty) {
      if (remote.isDeleted) return; // Never seen here; nothing to remove.
      await db.insert('shifts', {
        ..._remoteValues(remote),
        'user_id': owner,
        'server_id': remote.serverId,
        'is_synced': 1,
      });
      return;
    }
    final local = Shift.fromMap(rows.first);
    final localIsNewer =
        !local.isSynced && !local.updatedAt.isBefore(remote.updatedAt);
    if (localIsNewer) return; // The phone's change will be pushed instead.
    await db.update(
      'shifts',
      {..._remoteValues(remote), 'is_synced': 1},
      where: 'id = ?',
      whereArgs: [local.id],
    );
  }

  static Map<String, Object?> _remoteValues(Shift remote) => remote.toMap()
    ..remove('id')
    ..remove('is_synced');
}
