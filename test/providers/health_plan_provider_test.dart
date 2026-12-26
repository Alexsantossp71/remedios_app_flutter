import 'package:flutter_test/flutter_test.dart';

import 'package:remedios_app_flutter/models/health_plan.dart';
import 'package:remedios_app_flutter/providers/health_plan_provider.dart';
import 'package:remedios_app_flutter/services/database_service.dart';

import '../database_setup.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await setupTestDatabase();
  });

  tearDown(() async {
    await DatabaseService.instance.close();
  });

  HealthPlan planOf(
    String id,
    String name,
    String provider, {
    String? cardNumber,
    List<String> specialties = const [],
  }) {
    final now = DateTime.now().toUtc().toIso8601String();
    return HealthPlan(
      id: id,
      name: name,
      provider: provider,
      cardNumber: cardNumber,
      specialties: specialties,
      notes: 'Rede própria',
      createdAt: now,
      updatedAt: now,
    );
  }

  test('initialize carrega planos ordenados por nome', () async {
    final provider = HealthPlanProvider();
    await provider.saveHealthPlan(planOf('hp1', 'Unimed Nacional', 'Unimed'));
    await provider.saveHealthPlan(planOf('hp2', 'Amil 400', 'Amil'));

    final reloaded = HealthPlanProvider();
    await reloaded.initialize();

    expect(reloaded.healthPlans.map((p) => p.name).toList(),
        ['Amil 400', 'Unimed Nacional']);
    expect(reloaded.isLoading, isFalse);
  });

  test('saveHealthPlan insere e atualiza pela mesma chamada', () async {
    final provider = HealthPlanProvider();
    await provider.saveHealthPlan(planOf('hp1', 'Unimed Nacional', 'Unimed'));
    expect(provider.healthPlans.single.name, 'Unimed Nacional');

    await provider.saveHealthPlan(planOf('hp1', 'Unimed Plus', 'Unimed'));
    expect(provider.healthPlans.length, 1);
    expect(provider.healthPlans.single.name, 'Unimed Plus');

    final reloaded = HealthPlanProvider();
    await reloaded.initialize();
    expect(reloaded.healthPlans.single.name, 'Unimed Plus');
  });

  test('round-trip do banco preserva especialidades e cartão', () async {
    final provider = HealthPlanProvider();
    await provider.saveHealthPlan(
      planOf(
        'hp1',
        'Unimed Nacional',
        'Unimed',
        cardNumber: '0000111122223333',
        specialties: const ['Cardiologia', 'Oftalmologia'],
      ),
    );

    final reloaded = HealthPlanProvider();
    await reloaded.initialize();
    final restored = reloaded.healthPlans.single;
    expect(restored.cardNumber, '0000111122223333');
    expect(restored.specialties, ['Cardiologia', 'Oftalmologia']);
    expect(restored.notes, 'Rede própria');
  });

  test('removeHealthPlan apaga do estado e do banco', () async {
    final provider = HealthPlanProvider();
    await provider.saveHealthPlan(planOf('hp1', 'Unimed Nacional', 'Unimed'));
    await provider.removeHealthPlan('hp1');
    expect(provider.healthPlans, isEmpty);

    final reloaded = HealthPlanProvider();
    await reloaded.initialize();
    expect(reloaded.healthPlans, isEmpty);
  });

  test('search cobre nome, operadora e número do cartão', () async {
    final provider = HealthPlanProvider();
    await provider.saveHealthPlan(
      planOf('hp1', 'Unimed Nacional', 'Unimed',
          cardNumber: '0000111122223333'),
    );
    await provider.saveHealthPlan(planOf('hp2', 'Amil 400', 'Amil'));

    expect(provider.search('unimed').map((p) => p.id), ['hp1']);
    expect(provider.search('amil').map((p) => p.id), ['hp2']);
    expect(provider.search('2222').map((p) => p.id), ['hp1']);
    expect(provider.search(''), hasLength(2));
    expect(provider.search('bradesco'), isEmpty);
  });

  test('getById devolve o plano ou null', () async {
    final provider = HealthPlanProvider();
    await provider.saveHealthPlan(planOf('hp1', 'Unimed Nacional', 'Unimed'));
    expect(provider.getById('hp1')?.name, 'Unimed Nacional');
    expect(provider.getById('inexistente'), isNull);
  });

  test('getBySpecialty filtra pela cobertura', () async {
    final provider = HealthPlanProvider();
    await provider.saveHealthPlan(
      planOf(
        'hp1',
        'Unimed Nacional',
        'Unimed',
        specialties: const ['Cardiologia', 'Oftalmologia'],
      ),
    );
    await provider.saveHealthPlan(
      planOf(
        'hp2',
        'Amil Dental',
        'Amil',
        specialties: ['Odontológico'],
      ),
    );
    expect(provider.getBySpecialty('Cardiologia').map((p) => p.id), ['hp1']);
    expect(provider.getBySpecialty('Odontológico').map((p) => p.id), ['hp2']);
    expect(provider.getBySpecialty('Neurologia'), isEmpty);
  });
}
