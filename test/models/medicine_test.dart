import 'package:flutter_test/flutter_test.dart';

import 'package:remedios_app_flutter/models/medicine.dart';

Medicine medicineOf() {
  return Medicine(
    name: 'Dipirona Sódica',
    dosage: '500mg',
    presentation: 'COM CT BL AL X 20',
    activeIngredient: 'dipirona',
    registrationNumber: '1234567',
    aliases: ['Analgina', 'Novalgina'],
    eans: ['7891234567890'],
    requiresManualDetails: false,
  );
}

void main() {
  group('Medicine round-trip', () {
    test('toJson → fromJson preserva todos os campos', () {
      final restored = Medicine.fromJson(medicineOf().toJson());
      expect(restored.name, 'Dipirona Sódica');
      expect(restored.dosage, '500mg');
      expect(restored.presentation, 'COM CT BL AL X 20');
      expect(restored.activeIngredient, 'dipirona');
      expect(restored.registrationNumber, '1234567');
      expect(restored.aliases, ['Analgina', 'Novalgina']);
      expect(restored.eans, ['7891234567890']);
      expect(restored.requiresManualDetails, isFalse);
    });

    test('medicine com detalhe manual sobrevive ao round-trip', () {
      final restored = Medicine.fromJson(
        medicineOf().toJson()
          ..['requiresManualDetails'] = true
          ..['dosage'] = '',
      );
      expect(restored.requiresManualDetails, isTrue);
      expect(restored.dosage, '');
    });
  });

  group('Medicine.fromJson — tolerância a campos ausentes', () {
    test('opcionais ausentes viram defaults', () {
      final medicine = Medicine.fromJson({
        'name': 'Paracetamol',
        'presentation': 'CX 1',
      });
      expect(medicine.dosage, '');
      expect(medicine.activeIngredient, '');
      expect(medicine.registrationNumber, '');
      expect(medicine.aliases, isEmpty);
      expect(medicine.eans, isEmpty);
      expect(medicine.requiresManualDetails, isFalse);
    });
  });

  group('Medicine.matchRank — escada de prioridade', () {
    test('EAN exato é o ranque mais específico', () {
      expect(medicineOf().matchRank('7891234567890'), 0);
    });

    test('nome normalizado exato vem depois do EAN', () {
      expect(medicineOf().matchRank('dipirona sodica'), 1);
    });

    test('apelido exato ranque 2', () {
      expect(medicineOf().matchRank('novalgina'), 2);
    });

    test('prefixo de nome ranque 3 e prefixo de apelido ranque 4', () {
      expect(medicineOf().matchRank('dipirona'), 3);
      expect(medicineOf().matchRank('noval'), 4);
    });

    test('princípio ativo ranque 5 e busca solta ranque 6', () {
      // 'dipi' é prefixo do NOME (rank 3) — para exercitar o rank 5,
      // um medicamento cujo nome não começa pelo princípio ativo.
      final bronco = Medicine(
        name: 'Broncodil',
        dosage: '',
        presentation: 'XAROPE 2MG/ML',
        activeIngredient: 'salbutamol',
      );
      expect(bronco.matchRank('salbut'), 5);
      expect(bronco.matchRank('bronc'), 3);
      expect(medicineOf().matchRank('1234567'), 6,
          reason: 'número de registro aparece na busca solta');
    });

    test('consulta sem correspondência ranque -1', () {
      expect(medicineOf().matchRank('ibuprofeno'), -1);
    });
  });

  group('normalizeMedicineText', () {
    test('remove acentos e separa dígitos de letras', () {
      expect(normalizeMedicineText('Dipirona 500MG'), 'dipirona 500 mg');
      expect(normalizeMedicineText('ÇEDILHA ÁÉÍ'), 'cedilha aei');
    });

    test('limpa pontuação e espaços múltiplos', () {
      expect(normalizeMedicineText('  SODICA - 500MG  '), 'sodica 500 mg');
    });
  });

  group('Medicine.listedDosage — caso representativo', () {
    test('apresentação embutida é extraída; sem dose devolve vazio', () {
      expect(
        Medicine(
          name: 'X',
          dosage: '',
          presentation: 'SODICA - 500MG CX C/ 100 CPR',
        ).listedDosage,
        '500MG',
      );
      expect(
        Medicine(name: 'X', dosage: '', presentation: 'FRASCO X 1 U')
            .listedDosage,
        '',
      );
    });
  });
}
