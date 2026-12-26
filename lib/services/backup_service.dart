import 'package:sqflite/sqflite.dart';

import 'backup_envelope.dart';
import 'database_service.dart';

// P2-4: o envelope tipado é a fronteira pública; reexportado aqui para que
// imports existentes de backup_service.dart continuem funcionando.
export 'backup_envelope.dart';

/// Serviço de backup/restauração de todos os dados do app em JSON.
///
/// O app é offline-first: tudo vive no SQLite do dispositivo (IndexedDB na
/// web). Sem backup, limpar os dados do navegador ou trocar de aparelho
/// significa perder todo o histórico de medicação — para dados de saúde,
/// isso é inaceitável. Este serviço exporta todas as tabelas de dados do app (round-trip
/// exato: linha de volta para linha) e as restaura numa única transação.
///
/// O formato é independente de modelo: exporta as linhas do banco como
/// estão, de modo que novas colunas não quebrem backups antigos (colunas
/// novas vêm vazias ao restaurar um backup antigo, respeitando os DEFAULTs).
class BackupService {
  BackupService({DatabaseService? dbService})
    : _dbService = dbService ?? DatabaseService.instance;

  final DatabaseService _dbService;

  /// Singleton padrão usado pela UI.
  static final BackupService instance = BackupService();

  /// Marcador de origem: arquivos de outros apps/JSONs soltos são rejeitados.
  static const String appMarker = BackupEnvelope.appMarker;

  /// Versão do formato do arquivo de backup (independe do schema do banco).
  static const int backupFormatVersion = BackupEnvelope.currentFormatVersion;

  /// Versão do schema de dados incluído no backup. Acompanha a versão
  /// atual do banco; versões antigas continuam aceitas na restauração.
  static const int maxSchemaVersion = BackupEnvelope.maxSchemaVersion;

  /// Ordem de INSERÇÃO (pais antes de filhos, para respeitar foreign keys).
  static const List<String> _tableOrder = [
    'treatments',
    'treatment_prescriptions',
    'dose_events',
    'doctors',
    'consultations',
    'health_plans',
    'user_profile',
    'emergency_contacts',
    'exams',
    'lab_results',
    'ai_interaction_reports',
  ];

  /// Ordem de EXCLUSÃO (filhos antes de pais).
  static const List<String> _deleteOrder = [
    'ai_interaction_reports',
    'dose_events',
    'treatment_prescriptions',
    'consultations',
    'emergency_contacts',
    'exams',
    'lab_results',
    'user_profile',
    'health_plans',
    'doctors',
    'treatments',
  ];

  /// Chaves obrigatórias por tabela (PKs e FKs que dão integridade mínima).
  static const Map<String, List<String>> _requiredKeys = {
    'treatments': ['id'],
    'treatment_prescriptions': ['id', 'treatment_id'],
    'dose_events': ['id', 'treatment_id'],
    'doctors': ['id'],
    'consultations': ['id', 'doctor_id'],
    'health_plans': ['id'],
    'user_profile': ['id'],
    'emergency_contacts': ['id'],
    'exams': ['id'],
    'lab_results': ['id'],
    'ai_interaction_reports': ['id'],
  };

  /// Nome de arquivo padrão do backup exportado.
  static String backupFileName({DateTime? at}) {
    final t = at ?? DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    final date = '${t.year}${two(t.month)}${two(t.day)}';
    final time = '${two(t.hour)}${two(t.minute)}${two(t.second)}';
    return 'remedios-backup-$date-$time.json';
  }

  /// Conta o conteúdo de um envelope SEM tocar no banco — base da prévia
  /// de restauração (Onda 1 da avaliação pós-3.5.0): o usuário vê O QUE o
  /// arquivo contém (quantos tratamentos, doses, médicos…) e SÓ ENTÃO
  /// autoriza a substituição de tudo. A mesma [RestoreSummary] do pós-
  /// restore é reutilizada para que o "antes" e o "depois" usem as mesmas
  /// palavras na UI.
  static RestoreSummary summarize(BackupEnvelope backup) {
    int count(String table) => backup.tables[table]?.length ?? 0;
    return RestoreSummary(
      treatments: count('treatments'),
      doseEvents: count('dose_events'),
      doctors: count('doctors'),
      consultations: count('consultations'),
      healthPlans: count('health_plans'),
      hasUserProfile: count('user_profile') > 0,
      emergencyContacts: count('emergency_contacts'),
      exams: count('exams'),
      labResults: count('lab_results'),
      prescriptionRecords: count('treatment_prescriptions'),
      interactionChecks: count('ai_interaction_reports'),
    );
  }

  /// Exporta todas as tabelas para um envelope tipado, serializável em JSON
  /// via [BackupEnvelope.toJson] (formato de arquivo estável).
  Future<BackupEnvelope> exportAll() async {
    final db = await _dbService.database;
    final tables = <String, List<Map<String, dynamic>>>{};
    for (final table in _tableOrder) {
      tables[table] = await db.query(table);
    }
    return BackupEnvelope(
      formatVersion: backupFormatVersion,
      schemaVersion: maxSchemaVersion,
      exportedAt: DateTime.now(),
      tables: tables,
    );
  }

  /// Valida e restaura um backup tipado, substituindo TODO o conteúdo atual
  /// do banco numa única transação (ou tudo entra, ou nada muda).
  ///
  /// O parse de arquivos (JSON decodificado) passa por
  /// [BackupEnvelope.fromJson], que valida marcador, versões e estrutura.
  /// Aqui ficam as chaves de integridade por linha (PKs/FKs), que dependem
  /// da ordem de inserção entre tabelas.
  ///
  /// Lança [BackupFormatException] quando o envelope tem linhas sem as
  /// chaves de integridade mínima.
  Future<RestoreSummary> restore(BackupEnvelope backup) async {
    final rowsByTable = <String, List<Map<String, dynamic>>>{};
    for (final table in _tableOrder) {
      final rawRows = backup.tables[table];
      if (rawRows == null) {
        rowsByTable[table] = const [];
        continue;
      }
      final required = _requiredKeys[table]!;
      final rows = <Map<String, dynamic>>[];
      for (var i = 0; i < rawRows.length; i++) {
        final map = rawRows[i];
        for (final key in required) {
          final value = map[key];
          if (value == null || (value is String && value.isEmpty)) {
            throw BackupFormatException(
              'Linha $i de "$table" está sem "$key" (obrigatório).',
            );
          }
        }
        rows.add(map);
      }
      rowsByTable[table] = rows;
    }

    final db = await _dbService.database;
    await db.transaction((txn) async {
      for (final table in _deleteOrder) {
        await txn.delete(table);
      }
      for (final table in _tableOrder) {
        for (final row in rowsByTable[table]!) {
          await txn.insert(
            table,
            row,
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
    });

    return RestoreSummary(
      treatments: rowsByTable['treatments']!.length,
      doseEvents: rowsByTable['dose_events']!.length,
      doctors: rowsByTable['doctors']!.length,
      consultations: rowsByTable['consultations']!.length,
      healthPlans: rowsByTable['health_plans']!.length,
      hasUserProfile: rowsByTable['user_profile']!.isNotEmpty,
      emergencyContacts: rowsByTable['emergency_contacts']!.length,
      exams: rowsByTable['exams']!.length,
      labResults: rowsByTable['lab_results']!.length,
      prescriptionRecords: rowsByTable['treatment_prescriptions']!.length,
      interactionChecks: rowsByTable['ai_interaction_reports']!.length,
    );
  }
}

/// Resumo do que foi restaurado, para feedback na UI.
class RestoreSummary {
  const RestoreSummary({
    required this.treatments,
    required this.doseEvents,
    required this.doctors,
    required this.consultations,
    required this.healthPlans,
    required this.hasUserProfile,
    required this.emergencyContacts,
    this.exams = 0,
    this.labResults = 0,
    this.prescriptionRecords = 0,
    this.interactionChecks = 0,
  });

  final int treatments;
  final int doseEvents;
  final int doctors;
  final int consultations;
  final int healthPlans;
  final bool hasUserProfile;
  final int emergencyContacts;
  final int exams;
  final int labResults;
  final int prescriptionRecords;

  /// Histórico de checagens de interações restaurado junto.
  final int interactionChecks;

  /// Texto curto em pt-BR com os contadores não nulos, ex.:
  /// "3 tratamentos, 45 doses, 2 médicos".
  String describe() {
    final parts = <String>[];
    if (treatments > 0) parts.add('$treatments tratamentos');
    if (doseEvents > 0) parts.add('$doseEvents doses');
    if (doctors > 0) parts.add('$doctors médicos');
    if (consultations > 0) parts.add('$consultations consultas');
    if (healthPlans > 0) parts.add('$healthPlans planos');
    if (hasUserProfile) parts.add('perfil');
    if (prescriptionRecords > 0) {
      parts.add('$prescriptionRecords registros de receita');
    }
    if (exams > 0) parts.add('$exams exames');
    if (labResults > 0) parts.add('$labResults laudos');
    if (interactionChecks > 0) {
      parts.add('$interactionChecks checagens de interações');
    }
    if (emergencyContacts > 0) {
      parts.add('$emergencyContacts contatos de emergência');
    }
    return parts.isEmpty ? 'nenhum registro' : parts.join(', ');
  }
}
