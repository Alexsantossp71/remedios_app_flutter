import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:remedios_app_flutter/screens/registry_entries.dart';
import 'package:remedios_app_flutter/services/recent_registries_service.dart';

/// Ordem dos Registros pelo uso recente: record move para o topo, load
/// recupera entre sessões e degrada com segurança quando o storage falha
/// ou guarda lixo. A chave é `rnh.registries.recent.v1`.
void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    RecentRegistriesService.resetForTesting();
  });

  test('sem histórico: ordem canônica do enum', () async {
    final service = RecentRegistriesService();
    await service.load();

    expect(service.recentPages, isEmpty);
    expect(service.orderedPages, RegistryPage.values);
  });

  test('record move para o topo; os demais mantêm a ordem canônica', () async {
    final service = RecentRegistriesService();
    await service.load();

    await service.record(RegistryPage.progress);
    await service.record(RegistryPage.doctors);

    expect(service.recentPages, [RegistryPage.doctors, RegistryPage.progress]);
    expect(service.orderedPages, [
      // Recentes, mais recente primeiro…
      RegistryPage.doctors,
      RegistryPage.progress,
      // …e os nunca abertos na ordem canônica.
      RegistryPage.exams,
      RegistryPage.labResults,
      RegistryPage.healthPlans,
    ]);
  });

  test('record do mais recente é no-op: não reordena nem notifica', () async {
    final service = RecentRegistriesService();
    await service.load();
    await service.record(RegistryPage.exams);

    var notifications = 0;
    service.addListener(() => notifications++);

    await service.record(RegistryPage.exams);
    expect(notifications, 0);
    expect(service.recentPages, [RegistryPage.exams]);
  });

  test('record notifica ouvintes quando a ordem muda', () async {
    final service = RecentRegistriesService();
    await service.load();

    var notifications = 0;
    service.addListener(() => notifications++);

    await service.record(RegistryPage.labResults);
    expect(notifications, 1);
  });

  test('a ordem sobrevive a uma nova instância (nova sessão)', () async {
    final service = RecentRegistriesService();
    await service.load();
    await service.record(RegistryPage.healthPlans);
    await service.record(RegistryPage.progress);

    // Nova sessão: mesma storage (mock), nova instância.
    final nextSession = RecentRegistriesService();
    await nextSession.load();

    expect(nextSession.recentPages, [
      RegistryPage.progress,
      RegistryPage.healthPlans,
    ]);
    expect(nextSession.orderedPages.first, RegistryPage.progress);
  });

  test('load com JSON inválido degrada para a ordem canônica', () async {
    SharedPreferences.setMockInitialValues({
      RecentRegistriesService.prefKeyForTesting: '{não é json',
    });

    final service = RecentRegistriesService();
    await service.load();

    expect(service.recentPages, isEmpty);
    expect(service.orderedPages, RegistryPage.values);
  });

  test('load ignora nomes desconhecidos e deduplica', () async {
    SharedPreferences.setMockInitialValues({
      RecentRegistriesService.prefKeyForTesting:
          '["progress","plano-inexistente","progress","exams"]',
    });

    final service = RecentRegistriesService();
    await service.load();

    expect(service.recentPages, [RegistryPage.progress, RegistryPage.exams]);
  });

  test('record sem load funciona (ordem em memória)', () async {
    final service = RecentRegistriesService();

    await service.record(RegistryPage.exams);

    expect(service.orderedPages.first, RegistryPage.exams);
  });
}
