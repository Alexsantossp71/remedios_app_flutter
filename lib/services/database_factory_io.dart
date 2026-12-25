// Mobile/Desktop database factory.
//
// Every native platform (Android, iOS, macOS, Windows and Linux) uses
// `sqflite_common_ffi`, whose SQLite library is compiled by the build hook
// as SQLite3MultipleCiphers (ChaCha20) — see the `hooks.user_defines.sqlite3`
// section of pubspec.yaml. iOS/macOS joined the encrypted delivery with the
// ADR 0009 activation (F5, avaliação de 25/12/2026): the Keychain-backed DEK
// and the Dart-only migration flow work on both.

import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Compile-time stub for [databaseFactoryWeb] (only defined on web).
/// Never used at runtime: access is guarded by `kIsWeb`.
final databaseFactoryWeb = databaseFactory;

/// Compile-time stub for [databaseFactoryWebDemo] (only defined on web).
/// Never used at runtime: access is guarded by `kIsWeb`.
final databaseFactoryWebDemo = databaseFactory;

/// True when the current native platform must use the FFI factory backed by
/// the SQLite3MultipleCiphers build — all native platforms since the iOS/
/// macOS activation (F5/ADR 0009).
bool get usesSqlite3McFfi => true;

/// Initialize database factory per platform.
void initializeDatabaseFactory() {
  if (usesSqlite3McFfi) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
}

/// Initialize the FFI database factory unconditionally for tests.
///
/// Production and tests use the same FFI factory on every native platform
/// (P3-1 multi-OS matrix included).
/// Production code must not call this — use [initializeDatabaseFactory].
void initializeDatabaseFactoryForTesting() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
}
