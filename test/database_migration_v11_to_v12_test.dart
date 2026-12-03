import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:remedios_app_flutter/services/database_service.dart';

/// Migração v11 → v12: cria `ai_interaction_reports` (histórico das
/// checagens de interações da IA). Usuários já no banco criptografado v11
/// recebem a tabela nova via _onUpgrade sem perder nada; v9 → v12 roda a
/// trilha completa.
///
/// Limpeza do diretório temporário ignora falhas de lock (no Windows o
/// arquivo SQLite pode ainda estar referenciado pelo pool de conexões do
/// FFI — PathAccessException não pode derrubar o teste).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DatabaseService dbService;

  setUp(() async {
    dbService = DatabaseService.instance;
    await dbService.initInMemoryDatabase();
  });

  tearDown(() async {
    await dbService.close();
  });

  /// Fecha o banco de teste e tenta remover o diretório temporário; lock
  /// residual do Windows não é falha de teste.
  Future<void> cleanup(Database db, Directory dir) async {
    await db.close();
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      // Diretório fica para o SO limpar — nada além de lixo temporário.
    }
  }

  group('Migração para o schema v12', () {
    test('v11 → v12 cria ai_interaction_reports', () async {
      final dir = Directory.systemTemp.createTempSync('legacy_v11');
      final path = '${dir.path}/v11.db';
      final db = await openDatabase(path, version: 11);

      await dbService.applyUpgradesForTesting(db, 11);

      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' "
        "AND name='ai_interaction_reports'",
      );
      expect(tables, hasLength(1), reason: 'tabela v12 não foi criada');

      await cleanup(db, dir);
    });

    test('v9 → v12 aplica a trilha completa e a tabela aceita inserts', () async {
      final dir = Directory.systemTemp.createTempSync('legacy_v9');
      final path = '${dir.path}/v9.db';
      final db = await openDatabase(path, version: 9);

      // A trilha v9→v12 faz ALTER em treatments — a tabela precisa existir
      // no banco legado (mesmo esquema mínimo do teste v9→v11 existente).
      await db.execute('''
        CREATE TABLE treatments (
          id TEXT PRIMARY KEY,
          name TEXT NOT NULL,
          dosage TEXT NOT NULL DEFAULT '',
          presentation TEXT NOT NULL DEFAULT '',
          instructions TEXT NOT NULL DEFAULT '',
          start_date TEXT NOT NULL,
          end_date TEXT,
          frequency TEXT NOT NULL,
          dose_times TEXT NOT NULL,
          stock INTEGER,
          refill_threshold INTEGER,
          is_archived INTEGER NOT NULL DEFAULT 0,
          created_at TEXT NOT NULL,
          updated_at TEXT NOT NULL
        )
      ''');

      await dbService.applyUpgradesForTesting(db, 9);

      final nowIso = DateTime.now().toUtc().toIso8601String();
      await db.insert('ai_interaction_reports', {
        'id': 'check-1',
        'medications_json': '["Losartana — 50mg", "AAS"]',
        'report_json': '{"summary":"ok","duplicates":[],"interactions":[],'
            '"sources":[]}',
        'created_at': nowIso,
        'updated_at': nowIso,
      });
      final rows = await db.query('ai_interaction_reports');
      expect(rows, hasLength(1));
      expect(rows.single['medications_json'],
          '["Losartana — 50mg", "AAS"]');

      await cleanup(db, dir);
    });
  });
}
