import 'dart:math';

final _random = Random.secure();

/// A random (version 4) UUID such as `3f2b8c1e-9d4a-4c7e-8b1f-2a6d5e9c0b47`.
///
/// Each shift gets one when it is created on the phone and keeps it on the
/// server, so sending the same shift again can never create a duplicate.
String newUuid() {
  final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
  bytes[8] = (bytes[8] & 0x3f) | 0x80; // RFC 4122 variant
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}
