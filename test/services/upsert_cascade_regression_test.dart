import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:remedios_app_flutter/models/consultation.dart';
import 'package:remedios_app_flutter/models/doctor.dart';
import 'package:remedios_app_flutter/models/dose_event.dart';
import 'package:remedios_app_flutter/models/prescription_record.dart';
import 'package:remedios_app_flutter/models/treatment.dart';
import 'package:remedios_app_flutter/services/consultation_storage_service.dart';
import 'package:remedios_app_flutter/services/database_service.dart';
import 'package:remedios_app_flutter/services/doctor_storage_service.dart';
import 'package:remedios_app_flutter/services/therapy_storage_service.dart';

/// Regressão do bug de cascata de foreign keys.
///
/// `INSERT OR REPLACE` com PK colidente DELETA a linha pai antes de
/// reinseri-la — e, com `PRAGMA foreign_keys = ON` + `ON DELETE CASCADE`
/// (dose_events e treatment_prescriptions → treatments; consultations →
/// doctors), o save de um cadastro apagava em cascata TODO o histórico
/// ligado a ele: doses tomadas, receitas e consultas. O upsert correto
/// (UPDATE quando o id existe, INSERT quando novo) preserva tudo — e de
/// quebra mantém o `created_at` original.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DatabaseService dbService;
  late TherapyStorageService therapyService;
  late DoctorStorageService doctorService;
  late ConsultationStorageService consultationService;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    dbService = DatabaseService.instance;
    await dbService.initInMemoryDatabase();
    therapyService = TherapyStorageService(dbService: dbService);
    doctorService = DoctorStorageService(dbService: dbService);
    consultationService = ConsultationStorageService(dbService: dbService);
  });

  Treatment treatment({String name = 'Amoxicilina', String id = 'treat-1'}) {
    final now = DateTime.now();
    return Treatment(
      id: id,
      name: name,
      dosage: '500mg',
      presentation: 'Cápsula',
      instructions: 'Tomar após as refeições',
      startDate: DateTime(now.year, now.month, now.day, 8, 0),
      endDate: DateTime(now.year, now.month, now.day + 7, 8, 0),
      frequency: TreatmentFrequency.daily,
      doseTimes: const [DoseTime(hour: 8, minute: 0)],
      stock: 14,
      refillThreshold: 4,
    );
  }

  Future<String> createdAtOf(String table, String id) async {
    final db = await dbService.database;
    final row = await db.query(
      table,
      columns: ['created_at'],
      where: 'id = ?',
      whereArgs: [id],
    );
    return row.single['created_at'] as String;
  }

  test(
    'editar tratamento preserva dose_events e treatment_prescriptions',
    () async {
      await therapyService.saveTreatment(treatment());
      await therapyService.saveDoseEvent(
        DoseEvent(
          id: 'dose-1',
          treatmentId: 'treat-1',
          scheduledAt: DateTime.utc(2026, 12, 1, 11),
          status: DoseStatus.taken,
          completedAt: DateTime.utc(2026, 12, 1, 11, 5),
        ),
      );
      await therapyService.insertPrescriptionRecord(
        PrescriptionRecord(
          id: 'rx-1',
          treatmentId: 'treat-1',
          doctorName: 'Dra. Ana',
          prescribedOn: DateTime.utc(2026, 12, 1),
          createdAt: DateTime.utc(2026, 12, 1),
        ),
      );

      // Edição: mesmo id, nome novo — o caminho de updateTreatment/archive.
      await therapyService.saveTreatment(treatment(name: 'Amoxicilina 875mg'));

      final doses = await therapyService.loadDoseEvents();
      expect(doses, hasLength(1), reason: 'REPLACE apagava a dose em cascata');
      expect(doses.single.status, DoseStatus.taken);

      final prescriptions = await therapyService.loadPrescriptionRecords(
        treatmentId: 'treat-1',
      );
      expect(prescriptions, hasLength(1));

      final loaded = (await therapyService.loadTreatments()).single;
      expect(loaded.name, 'Amoxicilina 875mg');
    },
  );

  test('saveTreatments em lote também não dispara a cascata', () async {
    await therapyService.saveTreatment(treatment());
    await therapyService.saveDoseEvent(
      DoseEvent(
        id: 'dose-1',
        treatmentId: 'treat-1',
        scheduledAt: DateTime.utc(2026, 12, 1, 11),
        status: DoseStatus.taken,
      ),
    );

    await therapyService.saveTreatments([treatment(name: 'Novo nome')]);

    expect(await therapyService.loadDoseEvents(), hasLength(1));
    expect((await therapyService.loadTreatments()).single.name, 'Novo nome');
  });

  test('editar médico preserva as consultas dele', () async {
    await doctorService.saveDoctor(
      const Doctor(id: 'doc-1', name: 'Dr. Bruno'),
    );
    await consultationService.saveConsultation(
      Consultation(
        id: 'con-1',
        doctorId: 'doc-1',
        date: DateTime.utc(2026, 12, 15, 13),
      ),
    );

    await doctorService.saveDoctor(
      const Doctor(id: 'doc-1', name: 'Dr. Bruno Souza'),
    );

    final consultations = await consultationService.loadConsultations();
    expect(consultations, hasLength(1), reason: 'REPLACE apagava em cascata');
    expect(consultations.single.doctorId, 'doc-1');
    expect((await doctorService.loadDoctors()).single.name, 'Dr. Bruno Souza');
  });

  test(
    'created_at original sobrevive às edições (treatment e doctor)',
    () async {
      await therapyService.saveTreatment(treatment());
      await doctorService.saveDoctor(
        const Doctor(id: 'doc-1', name: 'Dr. Bruno'),
      );
      final treatmentCreatedAt = await createdAtOf('treatments', 'treat-1');
      final doctorCreatedAt = await createdAtOf('doctors', 'doc-1');

      await Future<void>.delayed(const Duration(milliseconds: 10));
      await therapyService.saveTreatment(treatment(name: 'Outro nome'));
      await doctorService.saveDoctor(const Doctor(id: 'doc-1', name: 'Novo'));

      expect(await createdAtOf('treatments', 'treat-1'), treatmentCreatedAt);
      expect(await createdAtOf('doctors', 'doc-1'), doctorCreatedAt);
    },
  );

  test('completedAt da consulta é persistido e relido', () async {
    final completedAt = DateTime.utc(2026, 12, 2, 14, 30);
    await consultationService.saveConsultation(
      Consultation(
        id: 'con-1',
        doctorId: 'doc-1',
        date: DateTime.utc(2026, 12, 2, 13),
        status: ConsultationStatus.completed,
        completedAt: completedAt,
      ),
    );

    final loaded = (await consultationService.loadConsultations()).single;
    // O storage grava em UTC e relê com toLocal(): o instante é o mesmo.
    expect(loaded.completedAt?.isAtSameMomentAs(completedAt), isTrue);
  });

  test(
    'nova consulta sem completedAt persiste null e created_at é o da criação',
    () async {
      await consultationService.saveConsultation(
        Consultation(
          id: 'con-1',
          doctorId: 'doc-1',
          date: DateTime.utc(2026, 12, 2, 13),
        ),
      );
      final createdAt = await createdAtOf('consultations', 'con-1');

      await Future<void>.delayed(const Duration(milliseconds: 10));
      await consultationService.saveConsultation(
        Consultation(
          id: 'con-1',
          doctorId: 'doc-1',
          date: DateTime.utc(2026, 12, 2, 13),
          title: 'Atualizada',
        ),
      );

      final loaded = (await consultationService.loadConsultations()).single;
      expect(loaded.completedAt, isNull);
      expect(loaded.title, 'Atualizada');
      expect(await createdAtOf('consultations', 'con-1'), createdAt);
    },
  );
}
