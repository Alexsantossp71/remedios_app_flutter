import 'package:flutter_test/flutter_test.dart';

import 'package:remedios_app_flutter/models/consultation.dart';
import 'package:remedios_app_flutter/models/doctor.dart';
import 'package:remedios_app_flutter/providers/consultation_provider.dart';
import 'package:remedios_app_flutter/providers/doctor_provider.dart';
import 'package:remedios_app_flutter/services/database_service.dart';

import '../database_setup.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await setupTestDatabase();
    // A tabela consultations tem FK para doctors: semeia os médicos
    // referenciados pelos testes antes de qualquer consulta.
    final doctors = DoctorProvider();
    await doctors.saveDoctor(const Doctor(id: 'd1', name: 'Dra. Ana'));
    await doctors.saveDoctor(const Doctor(id: 'd2', name: 'Dr. Bruno'));
  });

  tearDown(() async {
    await DatabaseService.instance.close();
  });

  Consultation consultationOf(String id, String doctorId, DateTime date) {
    return Consultation(
      id: id,
      doctorId: doctorId,
      date: date,
      title: 'Consulta de $id',
    );
  }

  test('initialize carrega consultas salvas ordenadas por data', () async {
    final provider = ConsultationProvider();
    await provider.saveConsultation(
      consultationOf('c2', 'd1', DateTime(2026, 6, 10)),
    );
    await provider.saveConsultation(
      consultationOf('c1', 'd1', DateTime(2026, 6, 2)),
    );

    final reloaded = ConsultationProvider();
    await reloaded.initialize();

    expect(reloaded.consultations.map((c) => c.id).toList(), ['c1', 'c2']);
    expect(reloaded.isLoading, isFalse);
  });

  test('saveConsultation insere e atualiza pela mesma chamada', () async {
    final provider = ConsultationProvider();
    await provider.saveConsultation(
      consultationOf('c1', 'd1', DateTime(2026, 6, 2)),
    );
    expect(provider.consultations.single.title, 'Consulta de c1');

    await provider.saveConsultation(
      Consultation(
        id: 'c1',
        doctorId: 'd1',
        date: DateTime(2026, 6, 2),
        title: 'Retorno cardiologia',
      ),
    );
    expect(provider.consultations.length, 1);
    expect(provider.consultations.single.title, 'Retorno cardiologia');

    final reloaded = ConsultationProvider();
    await reloaded.initialize();
    expect(reloaded.consultations.single.title, 'Retorno cardiologia');
  });

  test('markAsCompleted e markAsCancelled mudam o status no banco', () async {
    final provider = ConsultationProvider();
    await provider.saveConsultation(
      consultationOf('c1', 'd1', DateTime(2026, 6, 2)),
    );

    await provider.markAsCompleted('c1');
    expect(provider.consultations.single.status, ConsultationStatus.completed);

    await provider.markAsCancelled('c1');
    expect(provider.consultations.single.status, ConsultationStatus.cancelled);

    final reloaded = ConsultationProvider();
    await reloaded.initialize();
    expect(reloaded.consultations.single.status, ConsultationStatus.cancelled);
  });

  test('returnDate só persiste em consulta completada', () async {
    final provider = ConsultationProvider();
    await provider.saveConsultation(
      consultationOf('c1', 'd1', DateTime(2026, 6, 2)),
    );
    await provider.markAsCompleted('c1');

    final completed = provider.consultations.single;
    final withReturn = completed.copyWith(
      returnDate: DateTime(2026, 9, 1),
    );
    await provider.saveConsultation(withReturn);

    final reloaded = ConsultationProvider();
    await reloaded.initialize();
    expect(reloaded.consultations.single.status, ConsultationStatus.completed);
    expect(reloaded.consultations.single.returnDate, DateTime(2026, 9, 1));
  });

  test('removeConsultation apaga do estado e do banco', () async {
    final provider = ConsultationProvider();
    await provider.saveConsultation(
      consultationOf('c1', 'd1', DateTime(2026, 6, 2)),
    );
    await provider.removeConsultation('c1');
    expect(provider.consultations, isEmpty);

    final reloaded = ConsultationProvider();
    await reloaded.initialize();
    expect(reloaded.consultations, isEmpty);
  });

  test('getConsultationsForDoctor filtra pelo médico', () async {
    final provider = ConsultationProvider();
    await provider.saveConsultation(
      consultationOf('c1', 'd1', DateTime(2026, 6, 2)),
    );
    await provider.saveConsultation(
      consultationOf('c2', 'd2', DateTime(2026, 6, 3)),
    );
    await provider.saveConsultation(
      consultationOf('c3', 'd1', DateTime(2026, 6, 4)),
    );

    final forD1 = provider.getConsultationsForDoctor('d1');
    expect(forD1.map((c) => c.id).toList(), ['c3', 'c1'],
        reason: 'do mais recente para o mais antigo');
    expect(provider.getConsultationsForDoctor('inexistente'), isEmpty);
  });

  test('getConsultationsForDay e getConsultationsFromDay recortam o dia',
      () async {
    final provider = ConsultationProvider();
    await provider.saveConsultation(
      consultationOf('c1', 'd1', DateTime(2026, 6, 2, 9)),
    );
    await provider.saveConsultation(
      consultationOf('c2', 'd1', DateTime(2026, 6, 2, 15)),
    );
    await provider.saveConsultation(
      Consultation(
        id: 'c3',
        doctorId: 'd1',
        date: DateTime(2026, 6, 3, 10),
        status: ConsultationStatus.cancelled,
      ),
    );
    await provider.saveConsultation(
      consultationOf('c4', 'd1', DateTime(2026, 6, 4, 10)),
    );

    final day = provider.getConsultationsForDay(DateTime(2026, 6, 2));
    expect(day.map((c) => c.id).toList(), ['c1', 'c2']);

    // Mesmo dia: todos os estados (inclusive cancelado); dias seguintes:
    // só agendadas.
    final fromDay = provider.getConsultationsFromDay(DateTime(2026, 6, 2));
    expect(fromDay.map((c) => c.id).toList(), ['c1', 'c2', 'c4']);
  });
}
