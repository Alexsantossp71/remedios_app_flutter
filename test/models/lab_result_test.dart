import 'package:flutter_test/flutter_test.dart';

import 'package:remedios_app_flutter/core/lab_values.dart';
import 'package:remedios_app_flutter/models/lab_result.dart';

LabValue valueOf(String name, double? numeric, String flag) {
  return LabValue(
    examName: name,
    valueText: numeric == null ? '' : numeric.toString(),
    numericValue: numeric,
    unit: 'mg/dL',
    referenceLow: 70,
    referenceHigh: 99,
    referenceText: '70 - 99',
    flag: flag,
  );
}

void main() {
  group('LabResult.create', () {
    test('gera id e carimba createdAt em UTC', () {
      final result = LabResult.create(
        date: DateTime(2026, 3, 10),
        labName: 'Laboratório Central',
      );
      expect(result.id, isNotEmpty);
      expect(result.createdAt, isNotNull);
      expect(result.createdAt!.isUtc, isTrue);
    });
  });

  group('LabResult round-trip', () {
    test('toJson → fromJson preserva laudo com valores', () {
      final result = LabResult.create(
        date: DateTime(2026, 3, 10, 7, 30),
        labName: 'Laboratório Central',
        photo: 'aGVsbG8=',
        values: [
          valueOf('Glicemia', 95, 'normal'),
          valueOf('Hemoglobina', 15.4, 'normal'),
        ],
        notes: 'Jejum de 12 horas',
      );
      final restored = LabResult.fromJson(result.toJson());
      expect(restored.labName, 'Laboratório Central');
      expect(restored.photo, 'aGVsbG8=');
      expect(restored.notes, 'Jejum de 12 horas');
      expect(restored.date, DateTime(2026, 3, 10, 7, 30));
      expect(restored.values, hasLength(2));
      expect(restored.values.first.examName, 'Glicemia');
      expect(restored.values.first.numericValue, 95);
      expect(restored.values.first.flag, 'normal');
      expect(restored.values.last.examName, 'Hemoglobina');
      expect(restored.values.last.numericValue, 15.4);
    });

    test('laudo sem valores sobrevive ao round-trip', () {
      final result = LabResult.create(date: DateTime(2026, 3, 10));
      final restored = LabResult.fromJson(result.toJson());
      expect(restored.values, isEmpty);
      expect(restored.photo, isNull);
      expect(restored.valuesSummary, 'Nenhum valor registrado');
    });

    test('valuesJson ↔ valuesFromJsonText fecha o ciclo', () {
      final result = LabResult.create(
        date: DateTime(2026, 3, 10),
        values: [valueOf('Creatinina', 1.1, 'normal')],
      );
      final restored = LabResult.valuesFromJsonText(result.valuesJson);
      expect(restored, hasLength(1));
      expect(restored.single.examName, 'Creatinina');
      expect(restored.single.numericValue, 1.1);
    });
  });

  group('LabResult.valuesFromJsonText — tolerância', () {
    test('null, vazio e JSON inválido viram lista vazia', () {
      expect(LabResult.valuesFromJsonText(null), isEmpty);
      expect(LabResult.valuesFromJsonText(''), isEmpty);
      expect(LabResult.valuesFromJsonText('não é json {'), isEmpty);
      expect(LabResult.valuesFromJsonText('{"objeto": "solto"}'), isEmpty,
          reason: 'JSON que não é lista devolve vazio');
    });
  });

  group('LabResult — resumo e contagens', () {
    test('valuesSummary resume altas e baixas', () {
      final result = LabResult(
        id: 'l1',
        date: DateTime(2026, 3, 10),
        values: [
          valueOf('A', 60, 'low'),
          valueOf('B', 120, 'high'),
          valueOf('C', 130, 'high'),
          valueOf('D', 90, 'normal'),
        ],
      );
      expect(result.valuesSummary, '4 valores · 2 acima · 1 abaixo');
      expect(result.highCount, 2);
      expect(result.lowCount, 1);
    });

    test('tudo na faixa menciona a faixa', () {
      final result = LabResult(
        id: 'l1',
        date: DateTime(2026, 3, 10),
        values: [valueOf('A', 90, 'normal')],
      );
      expect(result.valuesSummary, '1 valores na faixa ou sem faixa');
    });
  });

  group('LabResult.copyWith', () {
    test('clearPhoto remove a foto; copyWith sem flag preserva', () {
      final result = LabResult.create(
        date: DateTime(2026, 3, 10),
        photo: 'aGVsbG8=',
        labName: 'Lab',
      );
      expect(result.copyWith(labName: 'Lab 2').photo, 'aGVsbG8=');
      expect(result.copyWith(clearPhoto: true).photo, isNull);
      expect(result.copyWith(clearPhoto: true).labName, 'Lab');
    });
  });

  group('LabValue.fromJson — tolerância', () {
    test('tipos errados viram valores neutros, não exceção', () {
      final value = LabValue.fromJson({
        'examName': 'Glicemia',
        'valueText': 42,
        'numericValue': 'não é número',
        'referenceText': null,
      });
      expect(value.examName, 'Glicemia');
      expect(value.valueText, '');
      expect(value.numericValue, isNull);
      expect(value.referenceText, '');
      expect(value.flag, '');
    });
  });
}
