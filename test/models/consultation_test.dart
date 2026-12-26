import 'package:flutter_test/flutter_test.dart';

import 'package:remedios_app_flutter/models/consultation.dart';

void main() {
  group('ConsultationStatus.label', () {
    test('rótulos em português dos três estados', () {
      expect(ConsultationStatus.label(ConsultationStatus.scheduled), 'Agendada');
      expect(ConsultationStatus.label(ConsultationStatus.completed), 'Realizada');
      expect(ConsultationStatus.label(ConsultationStatus.cancelled), 'Cancelada');
    });

    test('status desconhecido volta como veio (passthrough)', () {
      expect(ConsultationStatus.label('status-inventado'), 'status-inventado');
    });
  });

  group('Consultation.create', () {
    test('gera id e nasce agendada', () {
      final consultation = Consultation.create(
        doctorId: 'd1',
        date: DateTime(2026, 6, 1, 10, 30),
        title: 'Retorno cardiologia',
      );
      expect(consultation.id, isNotEmpty);
      expect(consultation.doctorId, 'd1');
      expect(consultation.status, ConsultationStatus.scheduled);
      expect(consultation.title, 'Retorno cardiologia');
    });
  });

  group('Consultation.fromJson — defaults tolerantes', () {
    test('campos opcionais ausentes viram vazio/padrão', () {
      final consultation = Consultation.fromJson({
        'id': 'c1',
        'doctorId': 'd1',
        'date': DateTime(2026, 6, 1).toIso8601String(),
      });
      expect(consultation.title, '');
      expect(consultation.notes, '');
      expect(consultation.status, ConsultationStatus.scheduled);
      expect(consultation.returnDate, isNull);
      expect(consultation.completedAt, isNull);
    });
  });

  group('Consultation round-trip', () {
    test('toJson → fromJson preserva todos os campos', () {
      const consultation = Consultation(
        id: 'c1',
        doctorId: 'd1',
        date: DateTime(2026, 6, 1, 10, 30),
        title: 'Consulta de rotina',
        notes: 'Paciente relatou melhora',
        status: ConsultationStatus.completed,
        returnDate: DateTime(2026, 9, 1),
        completedAt: DateTime(2026, 6, 1, 11, 0),
      );
      final restored = Consultation.fromJson(consultation.toJson());
      expect(restored.id, 'c1');
      expect(restored.doctorId, 'd1');
      expect(restored.date, DateTime(2026, 6, 1, 10, 30));
      expect(restored.title, 'Consulta de rotina');
      expect(restored.notes, 'Paciente relatou melhora');
      expect(restored.status, ConsultationStatus.completed);
      expect(restored.returnDate, DateTime(2026, 9, 1));
      expect(restored.completedAt, DateTime(2026, 6, 1, 11, 0));
    });

    test('datas nulas sobrevivem ao round-trip', () {
      const consultation = Consultation(
        id: 'c2',
        doctorId: 'd2',
        date: DateTime(2026, 7, 10),
      );
      final restored = Consultation.fromJson(consultation.toJson());
      expect(restored.returnDate, isNull);
      expect(restored.completedAt, isNull);
    });
  });

  group('Consultation.copyWith — invariantes de status', () {
    test('returnDate só existe em consulta completada (ArgumentError)', () {
      const consultation = Consultation(
        id: 'c1',
        doctorId: 'd1',
        date: DateTime(2026, 6, 1),
        status: ConsultationStatus.scheduled,
      );
      expect(
        () => consultation.copyWith(
          status: ConsultationStatus.scheduled,
          returnDate: DateTime(2026, 7, 1),
        ),
        throwsArgumentError,
      );
    });

    test('reverter para não-completada limpa o returnDate', () {
      const completed = Consultation(
        id: 'c1',
        doctorId: 'd1',
        date: DateTime(2026, 6, 1),
        status: ConsultationStatus.completed,
        returnDate: DateTime(2026, 9, 1),
      );
      final reverted = completed.copyWith(
        status: ConsultationStatus.cancelled,
      );
      expect(reverted.status, ConsultationStatus.cancelled);
      expect(reverted.returnDate, isNull);
    });

    test('clearReturnDate e clearCompletedAt zeram campos explícitos', () {
      const completed = Consultation(
        id: 'c1',
        doctorId: 'd1',
        date: DateTime(2026, 6, 1),
        status: ConsultationStatus.completed,
        returnDate: DateTime(2026, 9, 1),
        completedAt: DateTime(2026, 6, 1, 11),
      );
      final withoutReturn = completed.copyWith(clearReturnDate: true);
      expect(withoutReturn.returnDate, isNull);
      expect(withoutReturn.completedAt, isNotNull);

      final withoutCompletion = completed.copyWith(clearCompletedAt: true);
      expect(withoutCompletion.completedAt, isNull);
      expect(withoutCompletion.returnDate, DateTime(2026, 9, 1));
    });

    test('copyWith sem argumentos preserva a identidade dos campos', () {
      const consultation = Consultation(
        id: 'c1',
        doctorId: 'd1',
        date: DateTime(2026, 6, 1),
        title: 'T',
        notes: 'N',
      );
      final copy = consultation.copyWith();
      expect(copy.id, 'c1');
      expect(copy.doctorId, 'd1');
      expect(copy.title, 'T');
      expect(copy.notes, 'N');
    });
  });

  group('Consultation — predicates de data', () {
    test('isPast/isFuture dividem pelo agora', () {
      final now = DateTime.now();
      final past = Consultation.create(
        doctorId: 'd1',
        date: now.subtract(const Duration(days: 1)),
      );
      final future = Consultation.create(
        doctorId: 'd1',
        date: now.add(const Duration(days: 1)),
      );
      expect(past.isPast, isTrue);
      expect(past.isFuture, isFalse);
      expect(future.isFuture, isTrue);
      expect(future.isPast, isFalse);
    });

    test('statusLabel usa os rótulos do enum', () {
      const consultation = Consultation(
        id: 'c1',
        doctorId: 'd1',
        date: DateTime(2026, 6, 1),
        status: ConsultationStatus.completed,
      );
      expect(consultation.statusLabel, 'Realizada');
      expect(consultation.isCompleted, isTrue);
      expect(consultation.isScheduled, isFalse);
      expect(consultation.isCancelled, isFalse);
    });
  });
}
