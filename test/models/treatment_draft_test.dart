import 'package:flutter_test/flutter_test.dart';

import 'package:remedios_app_flutter/models/treatment.dart';
import 'package:remedios_app_flutter/models/treatment_draft.dart';

void main() {
  group('TreatmentDraft — defaults', () {
    test('rascunho vazio não infere nada', () {
      const draft = TreatmentDraft();
      expect(draft.name, '');
      expect(draft.dosage, '');
      expect(draft.presentation, '');
      expect(draft.instructions, '');
      expect(draft.doseTimes, isEmpty);
      expect(draft.endDate, isNull);
      expect(draft.frequency, isNull,
          reason: 'ausência de informação não é inferência — formulário '
              'fica no padrão diário');
      expect(draft.weekdays, isEmpty);
    });
  });

  group('TreatmentDraft — rascunho preenchido pela leitura da receita', () {
    test('carrega todos os campos lidos pelo OCR', () {
      const draft = TreatmentDraft(
        name: 'Amoxicilina',
        dosage: '500mg',
        presentation: 'Cápsula 500mg',
        instructions: 'Tomar 1 cápsula a cada 8 horas por 7 dias',
        doseTimes: [
          DoseTime(hour: 8, minute: 0),
          DoseTime(hour: 16, minute: 0),
          DoseTime(hour: 0, minute: 0),
        ],
        endDate: null,
        frequency: TreatmentFrequency.everyOtherDay,
        weekdays: [],
      );
      expect(draft.name, 'Amoxicilina');
      expect(draft.dosage, '500mg');
      expect(draft.presentation, 'Cápsula 500mg');
      expect(draft.instructions, contains('a cada 8 horas'));
      expect(draft.doseTimes, hasLength(3));
      expect(draft.doseTimes.first, const DoseTime(hour: 8, minute: 0));
      expect(draft.frequency, TreatmentFrequency.everyOtherDay);
    });

    test('receita semanal lida carrega os weekdays nomeados', () {
      const draft = TreatmentDraft(
        name: 'Metotrexato',
        dosage: '2,5mg',
        presentation: 'Comprimido 2,5mg',
        instructions: 'Tomar aos sábados',
        frequency: TreatmentFrequency.weekly,
        weekdays: [6],
      );
      expect(draft.frequency, TreatmentFrequency.weekly);
      expect(draft.weekdays, [6]);
    });
  });
}
