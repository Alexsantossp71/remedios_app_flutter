import 'package:flutter_test/flutter_test.dart';

import 'package:remedios_app_flutter/models/treatment.dart';

Treatment treatmentOf() {
  return Treatment(
    id: 't1',
    name: 'Dipirona',
    dosage: '500mg',
    presentation: 'Comprimido 500mg',
    instructions: 'Tomar após o almoço',
    startDate: DateTime(2026, 3, 1),
    endDate: DateTime(2026, 3, 20),
    frequency: TreatmentFrequency.daily,
    doseTimes: const [DoseTime(hour: 8, minute: 0), DoseTime(hour: 20, minute: 0)],
    stock: 30,
    refillThreshold: 5,
    prescriberDoctorId: 'd1',
    prescriberName: 'Dra. Ana',
    prescriberCrm: '123456',
    prescriberCrmState: 'SP',
    prescribedOn: DateTime(2026, 2, 25, 14, 30),
  );
}

void main() {
  group('Treatment — invariantes do construtor', () {
    test('id, nome, dosagem e apresentação vazios são rejeitados', () {
      Treatment build({String? id, String? name, String? dosage}) =>
          Treatment(
            id: id ?? 't1',
            name: name ?? 'Dipirona',
            dosage: dosage ?? '500mg',
            presentation: 'Comprimido',
            instructions: '',
            startDate: DateTime(2026, 3, 1),
            endDate: null,
            frequency: TreatmentFrequency.daily,
            doseTimes: const [DoseTime(hour: 8, minute: 0)],
            stock: null,
            refillThreshold: null,
          );
      expect(() => build(id: ''), throwsA(isA<Error>()));
      expect(() => build(name: ''), throwsA(isA<Error>()));
      expect(() => build(dosage: ''), throwsA(isA<Error>()));
    });

    test('sem horário de dose não há agendamento às cegas', () {
      expect(
        () => Treatment(
          id: 't1',
          name: 'Dipirona',
          dosage: '500mg',
          presentation: 'Comprimido',
          instructions: '',
          startDate: DateTime(2026, 3, 1),
          endDate: null,
          frequency: TreatmentFrequency.daily,
          doseTimes: const [],
          stock: null,
          refillThreshold: null,
        ),
        throwsA(isA<Error>()),
      );
    });

    test('estoque negativo e weekday fora da semana são rejeitados', () {
      Treatment build({int? stock, List<int> weekdays = const []}) =>
          Treatment(
            id: 't1',
            name: 'Dipirona',
            dosage: '500mg',
            presentation: 'Comprimido',
            instructions: '',
            startDate: DateTime(2026, 3, 1),
            endDate: null,
            frequency: TreatmentFrequency.weekly,
            doseTimes: const [DoseTime(hour: 8, minute: 0)],
            weekdays: weekdays,
            stock: stock,
            refillThreshold: null,
          );
      expect(() => build(stock: -1), throwsA(isA<Error>()));
      expect(() => build(weekdays: [0]), throwsA(isA<Error>()));
      expect(() => build(weekdays: [8]), throwsA(isA<Error>()));
      expect(() => build(weekdays: [1, 6]), returnsNormally);
    });

    test('endDate anterior à startDate é rejeitado', () {
      expect(
        () => Treatment(
          id: 't1',
          name: 'Dipirona',
          dosage: '500mg',
          presentation: 'Comprimido',
          instructions: '',
          startDate: DateTime(2026, 3, 10),
          endDate: DateTime(2026, 3, 9),
          frequency: TreatmentFrequency.daily,
          doseTimes: const [DoseTime(hour: 8, minute: 0)],
          stock: null,
          refillThreshold: null,
        ),
        throwsA(isA<Error>()),
      );
    });
  });

  group('Treatment round-trip', () {
    test('toJson → fromJson preserva todos os campos do tratamento', () {
      final restored = Treatment.fromJson(treatmentOf().toJson());
      expect(restored.id, 't1');
      expect(restored.name, 'Dipirona');
      expect(restored.dosage, '500mg');
      expect(restored.presentation, 'Comprimido 500mg');
      expect(restored.instructions, 'Tomar após o almoço');
      expect(restored.startDate, DateTime(2026, 3, 1));
      expect(restored.endDate, DateTime(2026, 3, 20));
      expect(restored.frequency, TreatmentFrequency.daily);
      expect(restored.doseTimes, const [DoseTime(hour: 8, minute: 0), DoseTime(hour: 20, minute: 0)]);
      expect(restored.weekdays, isEmpty);
      expect(restored.stock, 30);
      expect(restored.refillThreshold, 5);
      expect(restored.isArchived, isFalse);
      expect(restored.prescriberDoctorId, 'd1');
      expect(restored.prescriberName, 'Dra. Ana');
      expect(restored.prescriberCrm, '123456');
      expect(restored.prescriberCrmState, 'SP');
      expect(restored.prescribedOn, DateTime(2026, 2, 25, 14, 30));
    });

    test('tratamento semanal com weekdays fecha o round-trip', () {
      final treatment = Treatment(
        id: 't2',
        name: 'Metotrexato',
        dosage: '2,5mg',
        presentation: 'Comprimido 2,5mg',
        instructions: 'Uma vez por semana',
        startDate: DateTime(2026, 3, 1),
        endDate: null,
        frequency: TreatmentFrequency.weekly,
        doseTimes: const [DoseTime(hour: 9, minute: 0)],
        weekdays: const [6],
        stock: 4,
        refillThreshold: 2,
        isArchived: true,
      );
      final restored = Treatment.fromJson(treatment.toJson());
      expect(restored.frequency, TreatmentFrequency.weekly);
      expect(restored.weekdays, [6]);
      expect(restored.endDate, isNull);
      expect(restored.isArchived, isTrue);
    });

    test('campos de prescritor ausentes sobrevivem ao round-trip', () {
      final restored = Treatment.fromJson({
        'id': 't3',
        'name': 'Ibuprofeno',
        'dosage': '600mg',
        'presentation': 'Comprimido 600mg',
        'instructions': '',
        'startDate': DateTime(2026, 3, 1).toIso8601String(),
        'frequency': 'daily',
        'doseTimes': [
          {'hour': 12, 'minute': 0},
        ],
        'stock': null,
        'refillThreshold': null,
      });
      expect(restored.prescriberDoctorId, isNull);
      expect(restored.prescriberName, '');
      expect(restored.prescribedOn, isNull);
      expect(restored.weekdays, isEmpty);
      expect(restored.stock, isNull);
    });
  });

  group('Treatment — prescritor', () {
    test('hasPrescriber é verdadeiro com nome ou vínculo ao catálogo', () {
      expect(treatmentOf().hasPrescriber, isTrue);
      expect(
        Treatment(
          id: 't4',
          name: 'A',
          dosage: '1mg',
          presentation: 'P',
          instructions: '',
          startDate: DateTime(2026, 3, 1),
          endDate: null,
          frequency: TreatmentFrequency.daily,
          doseTimes: const [DoseTime(hour: 8, minute: 0)],
          stock: null,
          refillThreshold: null,
          prescriberDoctorId: 'd9',
        ).hasPrescriber,
        isTrue,
      );
      expect(
        Treatment(
          id: 't5',
          name: 'A',
          dosage: '1mg',
          presentation: 'P',
          instructions: '',
          startDate: DateTime(2026, 3, 1),
          endDate: null,
          frequency: TreatmentFrequency.daily,
          doseTimes: const [DoseTime(hour: 8, minute: 0)],
          stock: null,
          refillThreshold: null,
        ).hasPrescriber,
        isFalse,
        reason: 'venda livre sem receita: sem prescritor é estado normal',
      );
    });

    test('prescriberCrmLabel segue o formato do catálogo', () {
      expect(treatmentOf().prescriberCrmLabel, 'CRM 123456/SP');
    });
  });

  group('Treatment.samePrescription — identidade da receita', () {
    test('mesmo nome (caixa/espaços), CRM e data = mesma receita', () {
      final first = treatmentOf();
      final renewed = Treatment(
        id: 't9',
        name: 'Dipirona',
        dosage: '500mg',
        presentation: 'Comprimido 500mg',
        instructions: 'Tomar após o almoço',
        startDate: DateTime(2026, 4, 1),
        endDate: null,
        frequency: TreatmentFrequency.daily,
        doseTimes: const [DoseTime(hour: 8, minute: 0), DoseTime(hour: 20, minute: 0)],
        stock: null,
        refillThreshold: null,
        prescriberName: ' dra. ana ',
        prescriberCrm: '123456',
        prescriberCrmState: 'SP',
        prescribedOn: DateTime(2026, 2, 25, 8, 0),
      );
      expect(Treatment.samePrescription(first, renewed), isTrue,
          reason: 'mesmo dia (horário diferente) e mesmo prescritor');
    });

    test('CRM diferente = renovação nova', () {
      final first = treatmentOf();
      final otherCrm = Treatment(
        id: 't9',
        name: 'Dipirona',
        dosage: '500mg',
        presentation: 'Comprimido 500mg',
        instructions: '',
        startDate: DateTime(2026, 3, 1),
        endDate: null,
        frequency: TreatmentFrequency.daily,
        doseTimes: const [DoseTime(hour: 8, minute: 0), DoseTime(hour: 20, minute: 0)],
        stock: null,
        refillThreshold: null,
        prescriberName: 'Dra. Ana',
        prescriberCrm: '654321',
        prescriberCrmState: 'SP',
        prescribedOn: DateTime(2026, 2, 25, 14, 30),
      );
      expect(Treatment.samePrescription(first, otherCrm), isFalse);
    });

    test('data da receita diferente = renovação nova', () {
      final first = treatmentOf();
      final later = Treatment.fromJson(first.toJson());
      final renewed = Treatment(
        id: 't9',
        name: 'Dipirona',
        dosage: '500mg',
        presentation: 'Comprimido 500mg',
        instructions: '',
        startDate: DateTime(2026, 3, 1),
        endDate: null,
        frequency: TreatmentFrequency.daily,
        doseTimes: const [DoseTime(hour: 8, minute: 0), DoseTime(hour: 20, minute: 0)],
        stock: null,
        refillThreshold: null,
        prescriberName: 'Dra. Ana',
        prescriberCrm: '123456',
        prescriberCrmState: 'SP',
        prescribedOn: DateTime(2026, 3, 26, 14, 30),
      );
      expect(Treatment.samePrescription(first, later), isTrue);
      expect(Treatment.samePrescription(first, renewed), isFalse);
    });
  });

  group('Treatment.copyWith — flags de clear', () {
    test('clearEndDate limpa o fim sem tocar no início', () {
      final cleared = treatmentOf().copyWith(clearEndDate: true);
      expect(cleared.endDate, isNull);
      expect(cleared.startDate, DateTime(2026, 3, 1));
    });

    test('clearStock e clearRefillThreshold zeram o estoque', () {
      final cleared = treatmentOf().copyWith(
        clearStock: true,
        clearRefillThreshold: true,
      );
      expect(cleared.stock, isNull);
      expect(cleared.refillThreshold, isNull);
    });

    test('clearPrescriber apaga o vínculo e o snapshot; a data só sai com clearPrescribedOn', () {
      final cleared = treatmentOf().copyWith(clearPrescriber: true);
      expect(cleared.prescriberDoctorId, isNull);
      expect(cleared.prescriberName, '');
      expect(cleared.prescriberCrm, '');
      expect(cleared.prescriberCrmState, '');
      expect(cleared.hasPrescriber, isFalse);
      // Semântica do copyWith: clearPrescriber NÃO toca em prescribedOn —
      // a data da receita só é removida por clearPrescribedOn.
      expect(cleared.prescribedOn, DateTime(2026, 2, 25, 14, 30));

      final semData = cleared.copyWith(clearPrescribedOn: true);
      expect(semData.prescribedOn, isNull);
    });

    test('copyWith preserva id e campos não informados', () {
      final edited = treatmentOf().copyWith(name: 'Dipirona 500', stock: 10);
      expect(edited.id, 't1');
      expect(edited.name, 'Dipirona 500');
      expect(edited.stock, 10);
      expect(edited.dosage, '500mg');
      expect(edited.prescriberName, 'Dra. Ana');
    });
  });

  group('Treatment.needsRefill', () {
    test('dispara quando o estoque alcança o limiar de reposição', () {
      expect(treatmentOf().copyWith(stock: 5).needsRefill, isTrue);
      expect(treatmentOf().copyWith(stock: 4).needsRefill, isTrue);
      expect(treatmentOf().copyWith(stock: 6).needsRefill, isFalse);
    });

    test('sem estoque ou sem limiar, nunca dispara', () {
      finalTreatment() => Treatment(
        id: 't6',
        name: 'Dipirona',
        dosage: '500mg',
        presentation: 'Comprimido 500mg',
        instructions: '',
        startDate: DateTime(2026, 3, 1),
        endDate: null,
        frequency: TreatmentFrequency.daily,
        doseTimes: const [DoseTime(hour: 8, minute: 0)],
        stock: null,
        refillThreshold: null,
      );
      expect(finalTreatment().needsRefill, isFalse);
      expect(finalTreatment().copyWith(stock: 1).needsRefill, isFalse,
          reason: 'limiar ausente: sem decisão automática');
    });
  });

  group('Treatment.isScheduledOn', () {
    test('daily agenda dentro do intervalo; fora dele não', () {
      final treatment = treatmentOf();
      expect(treatment.isScheduledOn(DateTime(2026, 3, 5)), isTrue);
      expect(treatment.isScheduledOn(DateTime(2026, 3, 20)), isTrue);
      expect(treatment.isScheduledOn(DateTime(2026, 3, 21)), isFalse,
          reason: 'endDate encerra o agendamento');
      expect(treatment.isScheduledOn(DateTime(2026, 2, 28)), isFalse,
          reason: 'antes da startDate');
    });

    test('arquivado nunca agenda', () {
      final archived = treatmentOf().copyWith(isArchived: true);
      expect(archived.isScheduledOn(DateTime(2026, 3, 5)), isFalse);
    });

    test('weekdays agenda só nos dias escolhidos', () {
      final weekly = Treatment(
        id: 't7',
        name: 'Metotrexato',
        dosage: '2,5mg',
        presentation: 'Comprimido 2,5mg',
        instructions: '',
        startDate: DateTime(2026, 3, 2),
        endDate: null,
        frequency: TreatmentFrequency.weekly,
        doseTimes: const [DoseTime(hour: 9, minute: 0)],
        weekdays: const [6],
        stock: null,
        refillThreshold: null,
      );
      // 2026-03-07 é sábado (weekday 6).
      expect(weekly.isScheduledOn(DateTime(2026, 3, 7)), isTrue);
      // 2026-03-08 é domingo (weekday 7).
      expect(weekly.isScheduledOn(DateTime(2026, 3, 8)), isFalse);
    });

    test('weekly sem dia escolhido não agenda nada', () {
      final weekly = Treatment(
        id: 't8',
        name: 'Metotrexato',
        dosage: '2,5mg',
        presentation: 'Comprimido 2,5mg',
        instructions: '',
        startDate: DateTime(2026, 3, 2),
        endDate: null,
        frequency: TreatmentFrequency.weekly,
        doseTimes: const [DoseTime(hour: 9, minute: 0)],
        weekdays: const [],
        stock: null,
        refillThreshold: null,
      );
      expect(weekly.isScheduledOn(DateTime(2026, 3, 7)), isFalse);
    });
  });
}
