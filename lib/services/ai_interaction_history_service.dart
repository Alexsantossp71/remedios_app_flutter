import 'dart:convert';

import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../models/treatment.dart';
import 'ai/ai_models.dart';
import 'database_service.dart';

/// Quantidade máxima de checagens guardadas — a cada nova gravação as mais
/// antigas são descartadas. O histórico é um registro de acompanhamento, não
/// um prontuário: manter tudo para sempre cresceria sem limite no SQLite.
const int kMaxSavedInteractionChecks = 30;

/// Uma checagem de interações arquivada: os medicamentos que estavam em uso
/// no momento da análise (snapshot em texto, mesmo formato enviado ao
/// modelo) + o relatório completo devolvido pela IA.
class AiInteractionHistoryEntry {
  const AiInteractionHistoryEntry({
    required this.id,
    required this.checkedAt,
    required this.medications,
    required this.report,
  });

  final String id;

  /// Momento em que a checagem rodou (local).
  final DateTime checkedAt;

  /// Ex.: ["Losartana 50mg — 1 comprimido", "AAS 100mg"].
  final List<String> medications;
  final AiInteractionReport report;
}

/// Persiste o resultado das checagens de interação da IA — o usuário pediu
/// para não perder o que já analisou: cada checagem bem-sucedida grava uma
/// linha em `ai_interaction_reports` e a tela "Checagens salvas" lista tudo
/// em ordem do mais novo para o mais antigo. Corrompida uma linha (JSON
/// inválido de backup antigo, por exemplo), ela é ignorada — o histórico
/// inteiro nunca deixa de abrir por causa de um registro.
class AiInteractionHistoryService {
  AiInteractionHistoryService({DatabaseService? dbService})
    : _dbService = dbService ?? DatabaseService.instance;

  static final AiInteractionHistoryService instance =
      AiInteractionHistoryService();

  final DatabaseService _dbService;

  /// Snapshot das linhas de medicamentos no mesmo formato do prompt de
  /// interações ("Nome — dosagem"), sem tratamentos sem nome — os que a
  /// análise nem teria considerado.
  static List<String> medicationLinesFromTreatments(
    List<Treatment> treatments,
  ) {
    return treatments
        .map((item) {
          final name = item.name.trim();
          final dosage = item.dosage.trim();
          return dosage.isEmpty ? name : '$name — $dosage';
        })
        .where((line) => line.isNotEmpty)
        .toList();
  }

  /// Grava uma checagem e poda o histórico para o teto de
  /// [kMaxSavedInteractionChecks] registros.
  Future<void> saveCheck({
    required List<Treatment> treatments,
    required AiInteractionReport report,
  }) async {
    final db = await _dbService.database;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await db.insert(
      'ai_interaction_reports',
      {
        'id': const Uuid().v4(),
        'medications_json': jsonEncode(
          medicationLinesFromTreatments(treatments),
        ),
        'report_json': jsonEncode(report.toJson()),
        'created_at': nowIso,
        'updated_at': nowIso,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await _prune(db);
  }

  /// Histórico completo, do mais recente para o mais antigo.
  Future<List<AiInteractionHistoryEntry>> loadHistory() async {
    final db = await _dbService.database;
    final rows = await db.query(
      'ai_interaction_reports',
      orderBy: 'created_at DESC',
    );
    final entries = <AiInteractionHistoryEntry>[];
    for (final row in rows) {
      try {
        entries.add(_entryFromRow(row));
      } catch (_) {
        // Registro corrompido é pulado; o resto do histórico continua.
      }
    }
    return entries;
  }

  Future<void> deleteEntry(String id) async {
    final db = await _dbService.database;
    await db.delete(
      'ai_interaction_reports',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  AiInteractionHistoryEntry _entryFromRow(Map<String, Object?> row) {
    final checkedAtUtc = DateTime.parse(row['created_at'] as String);
    final medicationsRaw =
        jsonDecode(row['medications_json'] as String? ?? '[]') as List<dynamic>;
    final reportRaw =
        jsonDecode(row['report_json'] as String? ?? '{}') as Map<String, dynamic>;
    return AiInteractionHistoryEntry(
      id: row['id'] as String,
      checkedAt: checkedAtUtc.toLocal(),
      medications: medicationsRaw.whereType<String>().toList(),
      report: AiInteractionReport.fromJson(reportRaw),
    );
  }

  /// Mantém só as [kMaxSavedInteractionChecks] linhas mais recentes.
  Future<void> _prune(Database db) {
    return db.execute(
      'DELETE FROM ai_interaction_reports WHERE id NOT IN '
      '(SELECT id FROM ai_interaction_reports '
      'ORDER BY created_at DESC LIMIT $kMaxSavedInteractionChecks)',
    );
  }
}
