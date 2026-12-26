import 'package:flutter_test/flutter_test.dart';

import 'package:remedios_app_flutter/models/health_plan.dart';

Map<String, dynamic> planJson() {
  return {
    'id': 'hp1',
    'name': 'Unimed Nacional',
    'provider': 'Unimed',
    'cardNumber': '00123456789012345678',
    'groupNumber': 'GRP-77',
    'beneficiaryCode': 'BEN-001',
    'validity': '2026-12-31',
    'coverageType': 'Ambulatorial + Hospitalar',
    'specialties': ['Cardiologia', 'Oftalmologia'],
    'notes': 'Rede própria em todo o país',
    'createdAt': '2026-01-15T12:00:00.000Z',
    'updatedAt': '2026-02-20T09:30:00.000Z',
  };
}

void main() {
  group('HealthPlan.create', () {
    test('gera id e carimba createdAt/updatedAt em UTC', () {
      final plan = HealthPlan.create(
        name: 'Bradesco Top Nacional',
        provider: 'Bradesco Saúde',
        specialties: ['Clínico Geral'],
      );
      expect(plan.id, isNotEmpty);
      expect(plan.createdAt, isNotEmpty);
      expect(plan.updatedAt, isNotEmpty);
      expect(DateTime.tryParse(plan.createdAt)!.isUtc, isTrue);
      expect(plan.createdAt, plan.updatedAt);
    });
  });

  group('HealthPlan round-trip', () {
    test('toJson → fromJson preserva todos os campos', () {
      final plan = HealthPlan.fromJson(planJson());
      final restored = HealthPlan.fromJson(plan.toJson());
      expect(restored.id, 'hp1');
      expect(restored.name, 'Unimed Nacional');
      expect(restored.provider, 'Unimed');
      expect(restored.cardNumber, '00123456789012345678');
      expect(restored.groupNumber, 'GRP-77');
      expect(restored.beneficiaryCode, 'BEN-001');
      expect(restored.validity, '2026-12-31');
      expect(restored.coverageType, 'Ambulatorial + Hospitalar');
      expect(restored.specialties, ['Cardiologia', 'Oftalmologia']);
      expect(restored.notes, 'Rede própria em todo o país');
      expect(restored.createdAt, '2026-01-15T12:00:00.000Z');
      expect(restored.updatedAt, '2026-02-20T09:30:00.000Z');
    });

    test('campos opcionais nulos sobrevivem ao round-trip', () {
      final plan = HealthPlan.fromJson({
        'id': 'hp2',
        'name': 'Plano simples',
        'provider': 'Amil',
        'createdAt': '2026-01-01T00:00:00.000Z',
        'updatedAt': '2026-01-01T00:00:00.000Z',
      });
      final restored = HealthPlan.fromJson(plan.toJson());
      expect(restored.cardNumber, isNull);
      expect(restored.groupNumber, isNull);
      expect(restored.beneficiaryCode, isNull);
      expect(restored.validity, isNull);
      expect(restored.coverageType, isNull);
      expect(restored.notes, isNull);
      expect(restored.specialties, isEmpty);
    });
  });

  group('HealthPlan.copyWith', () {
    test('altera campo informado, preserva id/createdAt e atualiza updatedAt',
        () async {
      final plan = HealthPlan.create(name: 'Antigo', provider: 'Unimed');
      final before = DateTime.parse(plan.updatedAt);
      // Pequena pausa para o carimbo de updatedAt avançar.
      await Future<void>.delayed(const Duration(milliseconds: 5));
      final edited = plan.copyWith(name: 'Novo');
      expect(edited.id, plan.id);
      expect(edited.createdAt, plan.createdAt);
      expect(edited.name, 'Novo');
      expect(DateTime.parse(edited.updatedAt).isAfter(before), isTrue);
    });
  });

  group('HealthPlan.maskedCardNumber', () {
    HealthPlan planWithCard(String? cardNumber) {
      final base = HealthPlan.fromJson(planJson());
      return HealthPlan(
        id: base.id,
        name: base.name,
        provider: base.provider,
        cardNumber: cardNumber,
        createdAt: base.createdAt,
        updatedAt: base.updatedAt,
      );
    }

    test('null devolve null', () {
      expect(planWithCard(null).maskedCardNumber, isNull);
    });

    test('cartão curto volta como está', () {
      expect(planWithCard('123').maskedCardNumber, '123');
    });

    test('cartão longo mostra só os 4 últimos dígitos', () {
      expect(planWithCard('0000111122223333').maskedCardNumber, '•••• 3333');
    });
  });

  group('HealthPlan.fromJson — tolerância', () {
    test('specialties ausente vira lista vazia', () {
      final json = planJson()..remove('specialties');
      final plan = HealthPlan.fromJson(json);
      expect(plan.specialties, isEmpty);
    });
  });
}
