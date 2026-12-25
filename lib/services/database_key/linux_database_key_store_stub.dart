import 'database_key_store.dart';

/// Stub WEB do cofre Linux — `dart:ffi` não existe na plataforma web, então
/// o `database_key_service.dart` importa este arquivo quando NÃO há
/// `dart.library.io`, e o `linux_database_key_store.dart` real no nativo.
///
/// Nunca é construído em produção: o `DatabaseKeyService` só instancia o
/// cofre Linux em `TargetPlatform.linux` (nunca na web).
class LinuxDatabaseKeyStore implements DatabaseKeyStore {
  LinuxDatabaseKeyStore();

  @override
  Future<List<int>?> readKey() async => throw UnsupportedError(
        'O cofre do sistema Linux não existe na plataforma web.',
      );

  @override
  Future<bool> createKeyIfAbsent(List<int> key) async => throw UnsupportedError(
        'O cofre do sistema Linux não existe na plataforma web.',
      );

  @override
  Future<void> deleteKey() async => throw UnsupportedError(
        'O cofre do sistema Linux não existe na plataforma web.',
      );
}
