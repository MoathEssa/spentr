import '../models/shift.dart';

/// UI/state depend on this contract, so SQLite can be replaced in tests.
abstract class ShiftRepository {
  /// Selects whose shifts are read and written. Until this is called, the
  /// repository holds no account and [getAll] returns nothing.
  Future<void> useAccount(String userId);

  /// Forgets the account (after sign-out); its rows stay on the phone.
  void clearAccount();

  Future<List<Shift>> getAll();
  Future<Shift> insert(Shift shift);
  Future<void> update(Shift shift);
  Future<void> softDelete(int id);

  // --- Sync -----------------------------------------------------------

  /// Changed rows the server has not confirmed yet, deleted ones included.
  Future<List<Shift>> pendingSync();

  /// Records the server's answer to pushing [sent]. If the row was edited
  /// again while the push was in flight, it stays pending.
  Future<void> markSynced(Shift sent, Shift stored);

  /// Stores a shift pulled from the server, unless the phone has a newer
  /// unsynced change to the same shift.
  Future<void> applyRemote(Shift remote);
}
