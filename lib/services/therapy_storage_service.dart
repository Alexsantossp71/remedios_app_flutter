import 'dart:convert';
import 'package:sqflite/sqflite.dart';

import '../models/dose_event.dart';
import '../models/prescription_record.dart';
import '../models/treatment.dart';
import 'database_service.dart';
import 'database_upsert.dart';

class TherapyStorageService {
  final DatabaseService _dbService;

  TherapyStorageService({DatabaseService? dbService})
    : _dbService = dbService ?? DatabaseService.instance;

  /// Fallback defensivo de enum: um valor desconhecido no banco (versão
  /// antiga, rename, corrupção, restore parcial) NÃO pode impedir o app
  /// de abrir — `values.byName` lançava ArgumentError e, sem tratamento
  /// no bootstrap, travava o boot em tela branca. Mesmo espírito dos
  /// demais enums do projeto (PrescriptionSource.fromName,
  /// TipoSanguineo.fromValue). Log implícito: o dado estranho é mantido
  /// na linha e sobrescrito no próximo save com o valor válido.
  static T enumFromName<T extends Enum>(
    List<T> values,
    String? name,
    T fallback,
  ) {
    if (name == null) return fallback;
    for (final value in values) {
      if (value.name == name) return value;
    }
    return fallback;
  }

  Future<List<Treatment>> loadTreatments() async {
    final db = await _dbService.database;
    final rows = await db.query('treatments', orderBy: 'name ASC');

    return rows.map((row) {
      final doseTimesRaw =
          jsonDecode(row['dose_times'] as String) as List<dynamic>;
      final doseTimes = doseTimesRaw
          .map((item) => DoseTime.fromJson(item as Map<String, dynamic>))
          .toList();

      final startDateUtc = DateTime.parse(row['start_date'] as String);
      final endDateRaw = row['end_date'] as String?;
      final endDateUtc = endDateRaw != null ? DateTime.parse(endDateRaw) : null;

      return Treatment(
        id: row['id'] as String,
        name: row['name'] as String,
        dosage: row['dosage'] as String? ?? '',
        presentation: row['presentation'] as String? ?? '',
        instructions: row['instructions'] as String? ?? '',
        startDate: startDateUtc.toLocal(),
        endDate: endDateUtc?.toLocal(),
        frequency: enumFromName(
          TreatmentFrequency.values,
          row['frequency'] as String?,
          TreatmentFrequency.daily,
        ),
        doseTimes: doseTimes,
        weekdays: (row['weekdays'] == null)
            ? const <int>[]
            : (jsonDecode(row['weekdays'] as String) as List<dynamic>)
                  .map((day) => day as int)
                  .where((day) => day >= 1 && day <= 7)
                  .toList(),
        stock: row['stock'] as int?,
        refillThreshold: row['refill_threshold'] as int?,
        isArchived: (row['is_archived'] as int? ?? 0) == 1,
        prescriberDoctorId: row['prescriber_doctor_id'] as String?,
        prescriberName: row['prescriber_name'] as String? ?? '',
        prescriberCrm: row['prescriber_crm'] as String? ?? '',
        prescriberCrmState: row['prescriber_crm_state'] as String? ?? '',
        prescribedOn: row['prescribed_on'] == null
            ? null
            : DateTime.parse(row['prescribed_on'] as String).toLocal(),
      );
    }).toList();
  }

  Future<List<DoseEvent>> loadDoseEvents() async {
    final db = await _dbService.database;
    final rows = await db.query('dose_events', orderBy: 'scheduled_at ASC');

    return rows.map((row) {
      final scheduledAtUtc = DateTime.parse(row['scheduled_at'] as String);
      final completedAtRaw = row['completed_at'] as String?;
      final completedAtUtc = completedAtRaw != null
          ? DateTime.parse(completedAtRaw)
          : null;

      return DoseEvent(
        id: row['id'] as String,
        treatmentId: row['treatment_id'] as String,
        scheduledAt: scheduledAtUtc.toLocal(),
        status: enumFromName(
          DoseStatus.values,
          row['status'] as String?,
          DoseStatus.pending,
        ),
        completedAt: completedAtUtc?.toLocal(),
      );
    }).toList();
  }

  Future<void> saveTreatment(Treatment treatment) async {
    final db = await _dbService.database;
    await _upsertTreatment(db, treatment);
  }

  Future<void> saveTreatments(List<Treatment> treatments) async {
    final db = await _dbService.database;
    await db.transaction((txn) async {
      for (final treatment in treatments) {
        await _upsertTreatment(txn, treatment);
      }
    });
  }

  /// Upsert SEM `ConflictAlgorithm.replace`: com as FKs de cascata ativas
  /// (dose_events e treatment_prescriptions → treatments), o replace
  /// deletava a linha e apagava doses tomadas e receitas do tratamento a
  /// cada edição. Veja `database_upsert.dart`.
  Future<void> _upsertTreatment(
    DatabaseExecutor db,
    Treatment treatment,
  ) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await upsertPreservingChildren(
      db,
      'treatments',
      idColumn: 'id',
      id: treatment.id,
      values: {
        'id': treatment.id,
        'name': treatment.name,
        'dosage': treatment.dosage,
        'presentation': treatment.presentation,
        'instructions': treatment.instructions,
        'start_date': treatment.startDate.toUtc().toIso8601String(),
        'end_date': treatment.endDate?.toUtc().toIso8601String(),
        'frequency': treatment.frequency.name,
        'dose_times': jsonEncode(
          treatment.doseTimes.map((t) => t.toJson()).toList(),
        ),
        'weekdays': treatment.weekdays.isEmpty
            ? null
            : jsonEncode(treatment.weekdays),
        'stock': treatment.stock,
        'refill_threshold': treatment.refillThreshold,
        'is_archived': treatment.isArchived ? 1 : 0,
        'prescriber_doctor_id': treatment.prescriberDoctorId,
        'prescriber_name': treatment.prescriberName.isEmpty
            ? null
            : treatment.prescriberName,
        'prescriber_crm': treatment.prescriberCrm.isEmpty
            ? null
            : treatment.prescriberCrm,
        'prescriber_crm_state': treatment.prescriberCrmState.isEmpty
            ? null
            : treatment.prescriberCrmState,
        'prescribed_on': treatment.prescribedOn?.toUtc().toIso8601String(),
        'updated_at': nowIso,
      },
      createdAtColumn: 'created_at',
    );
  }

  Future<void> saveDoseEvent(DoseEvent event) async {
    final db = await _dbService.database;
    await _upsertDoseEvent(db, event);
  }

  Future<void> saveDoseEvents(List<DoseEvent> doseEvents) async {
    final db = await _dbService.database;
    await db.transaction((txn) async {
      for (final event in doseEvents) {
        await _upsertDoseEvent(txn, event);
      }
    });
  }

  /// Mesmo upsert dos tratamentos, para os dose_events: mantém o
  /// `created_at` original em vez de deletar + reinserir.
  Future<void> _upsertDoseEvent(DatabaseExecutor db, DoseEvent event) async {
    await upsertPreservingChildren(
      db,
      'dose_events',
      idColumn: 'id',
      id: event.id,
      values: {
        'id': event.id,
        'treatment_id': event.treatmentId,
        'scheduled_at': event.scheduledAt.toUtc().toIso8601String(),
        'status': event.status.name,
        'completed_at': event.completedAt?.toUtc().toIso8601String(),
      },
      createdAtColumn: 'created_at',
    );
  }

  /// Histórico de "quem receitou e em que dia". Sem [treatmentId], devolve
  /// todos os registros; com, só os daquele tratamento (mais recente
  /// primeiro — a receita atual vem antes das antigas).
  Future<List<PrescriptionRecord>> loadPrescriptionRecords({
    String? treatmentId,
  }) async {
    final db = await _dbService.database;
    final rows = await db.query(
      'treatment_prescriptions',
      where: treatmentId == null ? null : 'treatment_id = ?',
      whereArgs: treatmentId == null ? null : [treatmentId],
      orderBy: 'prescribed_on DESC, created_at DESC',
    );

    return rows.map((row) {
      return PrescriptionRecord(
        id: row['id'] as String,
        treatmentId: row['treatment_id'] as String,
        doctorId: row['doctor_id'] as String?,
        doctorName: row['doctor_name'] as String? ?? '',
        doctorCrm: row['doctor_crm'] as String? ?? '',
        doctorCrmState: row['doctor_crm_state'] as String? ?? '',
        prescribedOn: DateTime.parse(row['prescribed_on'] as String).toLocal(),
        source: PrescriptionSource.fromName(row['source'] as String?),
        createdAt: DateTime.parse(row['created_at'] as String).toLocal(),
      );
    }).toList();
  }

  /// Grava um novo registro de receita. NUNCA usa replace: cada chamada é
  /// uma renovação e o histórico é só-append — sobrescrever apagaria a
  /// memória de quem receitou antes.
  Future<void> insertPrescriptionRecord(PrescriptionRecord record) async {
    final db = await _dbService.database;
    await db.insert('treatment_prescriptions', {
      'id': record.id,
      'treatment_id': record.treatmentId,
      'doctor_id': record.doctorId,
      'doctor_name': record.doctorName,
      'doctor_crm': record.doctorCrm.isEmpty ? null : record.doctorCrm,
      'doctor_crm_state': record.doctorCrmState.isEmpty
          ? null
          : record.doctorCrmState,
      'prescribed_on': record.prescribedOn.toUtc().toIso8601String(),
      'source': record.source.name,
      'created_at': record.createdAt.toUtc().toIso8601String(),
    });
  }
}
