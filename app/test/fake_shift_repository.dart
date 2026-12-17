import 'package:spentr/core/uuid.dart';
import 'package:spentr/data/models/shift.dart';
import 'package:spentr/data/repositories/shift_repository.dart';

/// One phone's shift table, in memory. Same rules as SqliteShiftRepository.
class FakeShiftRepository implements ShiftRepository {
  final List<Shift> records = [];
  bool failReads = false;
  bool failWrites = false;
  int nextId = 1;
  String? userId;

  @override
  Future<void> useAccount(String userId) async => this.userId = userId;

  @override
  void clearAccount() => userId = null;

  @override
  Future<List<Shift>> getAll() async {
    if (failReads) throw Exception('Simulated read failure');
    return records.where((s) => !s.isDeleted).toList()
      ..sort((a, b) => b.start.compareTo(a.start));
  }

  @override
  Future<Shift> insert(Shift shift) async {
    if (failWrites) throw Exception('Simulated write failure');
    final saved = shift.copyWith(
      id: nextId++,
      serverId: shift.serverId ?? newUuid(),
      isSynced: false,
    );
    records.add(saved);
    return saved;
  }

  @override
  Future<void> update(Shift shift) async {
    if (failWrites) throw Exception('Simulated write failure');
    final index = records.indexWhere((s) => s.id == shift.id && !s.isDeleted);
    if (index == -1) throw StateError('Missing record');
    records[index] = shift;
  }

  @override
  Future<void> softDelete(int id) async {
    if (failWrites) throw Exception('Simulated write failure');
    final index = records.indexWhere((s) => s.id == id && !s.isDeleted);
    if (index == -1) throw StateError('Missing record');
    records[index] = records[index].copyWith(
      isDeleted: true,
      isSynced: false,
      updatedAt: DateTime.now().toUtc(),
    );
  }

  @override
  Future<List<Shift>> pendingSync() async =>
      records.where((s) => !s.isSynced && s.serverId != null).toList();

  @override
  Future<void> markSynced(Shift sent, Shift stored) async {
    final index = records.indexWhere(
      (s) => s.id == sent.id && s.updatedAt == sent.updatedAt,
    );
    if (index == -1) return; // Edited again while the push was in flight.
    final serverWon = stored.updatedAt.isAfter(sent.updatedAt);
    records[index] = serverWon
        ? stored.copyWith(id: sent.id, isSynced: true)
        : records[index].copyWith(isSynced: true);
  }

  @override
  Future<void> applyRemote(Shift remote) async {
    final index = records.indexWhere((s) => s.serverId == remote.serverId);
    if (index == -1) {
      if (!remote.isDeleted) {
        records.add(remote.copyWith(id: nextId++, isSynced: true));
      }
      return;
    }
    final local = records[index];
    if (!local.isSynced && !local.updatedAt.isBefore(remote.updatedAt)) return;
    records[index] = remote.copyWith(id: local.id, isSynced: true);
  }
}
