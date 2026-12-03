import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'database_encryption/database_encryption_service.dart'
    show kEncryptedDatabaseName, kEncryptionStateStorageKey;
import 'database_factory_io.dart' show initializeDatabaseFactory;

/// NATIVO (Android/iOS/macOS/desktop): apaga o arquivo de banco [name] nos
/// locais possíveis — databasesPath do sqflite (banco criptografado) e
/// documentsDirectory (local alternativo do banco legado). Ausência do
/// arquivo é sucesso — o apagamento é best-effort por contrato.
Future<void> deletePlatformDatabase(String name) async {
  initializeDatabaseFactory();

  // 1. databasesPath: onde o sqflite resolve nomes relativos — é onde o
  //    banco criptografado (remedios_app_enc.db) é criado.
  try {
    await deleteDatabase(name);
  } catch (_) {
    // Arquivo ausente ou já removido.
  }

  // 2. documentsDirectory: o banco legado (remedios_app.db) pode ter sido
  //    criado ali pela versão pré-migração.
  try {
    final documents = await getApplicationDocumentsDirectory();
    await deleteDatabase(p.join(documents.path, name));
  } catch (_) {
    // Diretório indisponível ou arquivo ausente.
  }
}

/// NATIVO: remove marcadores locais do cofre (metadata de migração em
/// SharedPreferences). Nunca remove material de chaves — isso é papel do
/// [DatabaseKeyService.deleteVault].
Future<void> clearVaultMarkers() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(kEncryptionStateStorageKey);
  } catch (_) {
    // Best-effort: metadata não afeta a segurança do estado zerado.
  }
}

/// NATIVO: apaga os artefatos que a migração deixou no disco e que o
/// apagamento completo precisa levar:
///
/// - `remedios_app_backup_pre_encryption/` (em documents): cópia em TEXTO
///   CLARO do banco legado, feita pela migração para poder reverter. Sem
///   esta limpeza, um backup completo e legível dos dados de saúde
///   sobreviveria ao "Apagar meus dados" (LGPD art. 18) — e até sairia do
///   aparelho no Auto Backup do Android (por isso o manifest também
///   declara allowBackup=false).
/// - lock/temp da migração (`*.migration.lock`, `*.migrating.tmp`):
///   órfãos cosméticos após um crash a meio da migração.
///
/// I/O SÍNCRONO de propósito — o mesmo padrão da migração
/// (`existsSync`/`copySync`/`deleteSync` em database_migration_io.dart):
/// o apagamento é uma ação única e curta, e o `deleteSync` lançando para
/// arquivo ausente é engolido pelos catch (best-effort).
Future<void> deleteMigrationArtifacts() async {
  initializeDatabaseFactory();

  // 1. Lock/temp da migração ao lado do banco criptografado.
  try {
    final databases = await getDatabasesPath();
    for (final suffix in ['.migration.lock', '.migrating.tmp']) {
      try {
        File(p.join(databases, '$kEncryptedDatabaseName$suffix')).deleteSync();
      } catch (_) {
        // Arquivo ausente: sucesso por contrato.
      }
    }
  } catch (_) {
    // Best-effort.
  }

  // 2. Diretório do backup pré-criptografia (recursivo — contém o banco
  //    plaintext e os sidecars -wal/-shm/-journal da cópia).
  try {
    final documents = await getApplicationDocumentsDirectory();
    try {
      Directory(
        p.join(documents.path, 'remedios_app_backup_pre_encryption'),
      ).deleteSync(recursive: true);
    } catch (_) {
      // Diretório ausente (máquina nunca migrou): sucesso por contrato.
    }
  } catch (_) {
    // Storage indisponível: best-effort.
  }
}
