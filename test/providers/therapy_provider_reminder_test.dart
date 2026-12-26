import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:remedios_app_flutter/models/treatment.dart';
import 'package:remedios_app_flutter/providers/therapy_provider.dart';
import 'package:remedios_app_flutter/services/database_service.dart';
import 'package:remedios_app_flutter/services/dose_notification_planner.dart';
import 'package:remedios_app_flutter/services/reminder_health.dart';
import 'package:remedios_app_flutter/services/reminder_scheduler.dart';
import 'package:remedios_app_flutter/services/therapy_storage_service.dart';

/// Regressão da Onda 1 (avaliação pós-3.5.0): o provider consome a
/// interface [ReminderScheduler] (não o singleton com canais de
/// plataforma) e expõe a saúde dos lembretes para o banner da tela Hoje.
/// Web e app sem agendador continuam funcionando identicamente — só sem
/// alarmes nativos e sem banner.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeReminderScheduler scheduler;
  late TherapyProvider provider;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    // O singleton mantém o :memory: aberto entre testes — fechar para cada
    // teste começar com um banco realmente vazio.
    await DatabaseService.instance.close();
    await DatabaseService.instance.initInMemoryDatabase();
    scheduler = FakeReminderScheduler();
    provider = TherapyProvider(
      storage: TherapyStorageService(dbService: DatabaseService.instance),
      notifications: scheduler,
    );
  });

  tearDown(() async {
    await DatabaseService.instance.close();
  });

  Treatment buildDailyTreatment() {
    final now = DateTime.now();
    return Treatment(
      id: 'treat-reminder',
      name: 'Amoxicilina',
      dosage: '500mg',
      presentation: 'Cápsula',
      instructions: '',
      startDate: DateTime(now.year, now.month, now.day),
      endDate: null,
      frequency: TreatmentFrequency.daily,
      doseTimes: const [DoseTime(hour: 23, minute: 59)],
      stock: null,
      refillThreshold: null,
    );
  }

  test(
    'initialize sincroniza os alarmes e propaga a saúde do agendador',
    () async {
      scheduler.health = ReminderHealth.ready;
      await provider.initialize();

      expect(scheduler.syncCalls.length, 1);
      expect(provider.reminderHealth, ReminderHealth.ready);
    },
  );

  test('addTreatment planeja doses futuras para o agendador', () async {
    scheduler.health = ReminderHealth.ready;
    await provider.initialize();
    await provider.addTreatment(buildDailyTreatment());

    expect(scheduler.syncCalls.length, greaterThan(1));
    // Tratamento diário dentro do horizonte de 7 dias sempre tem ao menos
    // uma dose futura planejada — independente da hora em que roda o teste.
    expect(scheduler.syncCalls.last, isNotEmpty);
    expect(scheduler.syncCalls.last.first.treatmentId, 'treat-reminder');
  });

  test(
    'saúde inexact do agendador aparece no provider após sincronizar',
    () async {
      await provider.initialize();
      scheduler.health = ReminderHealth.inexact;
      await provider.addTreatment(buildDailyTreatment());

      expect(provider.reminderHealth, ReminderHealth.inexact);
      expect(provider.reminderHealth.needsAttention, isTrue);
    },
  );

  test('saúde noPermission aparece no provider (permissão revogada)', () async {
    await provider.initialize();
    scheduler.health = ReminderHealth.noPermission;
    await provider.updateTreatment(
      buildDailyTreatment().copyWith(name: 'Dipirona'),
    );

    expect(provider.reminderHealth, ReminderHealth.noPermission);
  });

  test(
    'sem agendador (web): funciona igual, saúde unknown, sem sync',
    () async {
      final webProvider = TherapyProvider(
        storage: TherapyStorageService(dbService: DatabaseService.instance),
      );
      await webProvider.initialize();

      expect(webProvider.reminderHealth, ReminderHealth.unknown);
      expect(webProvider.reminderHealth.needsAttention, isFalse);
      expect(scheduler.syncCalls, isEmpty);
      expect(webProvider.activeTreatments, isEmpty);
    },
  );

  test('agendador não pronto: provider ignora a sincronização', () async {
    scheduler.isReady = false;
    await provider.initialize();

    expect(scheduler.syncCalls, isEmpty);
    expect(provider.reminderHealth, ReminderHealth.unknown);
  });

  test('requestReminderPermission chega ao agendador', () async {
    await provider.requestReminderPermission();
    expect(scheduler.requestPermissionCalls, 1);
    expect(scheduler.requestExactAlarmsCalls, 0);
  });

  test('requestExactAlarmsPermission chega ao agendador', () async {
    await provider.requestExactAlarmsPermission();
    expect(scheduler.requestExactAlarmsCalls, 1);
    expect(scheduler.requestPermissionCalls, 0);
  });

  test('falha do agendador não derruba o fluxo essencial de doses', () async {
    scheduler.throwOnSync = true;
    await provider.initialize(); // não deve lançar

    expect(provider.treatments, isEmpty);
    expect(provider.isLoading, isFalse);
    expect(provider.reminderHealth, ReminderHealth.unknown);
  });
}

class FakeReminderScheduler implements ReminderScheduler {
  FakeReminderScheduler({this.isReady = true});

  @override
  bool isReady;

  @override
  ReminderHealth health = ReminderHealth.unknown;

  bool throwOnSync = false;

  final List<List<PlannedDose>> syncCalls = [];

  int requestPermissionCalls = 0;

  int requestExactAlarmsCalls = 0;

  @override
  Future<void> sync(List<PlannedDose> doses) async {
    syncCalls.add(doses);
    if (throwOnSync) {
      throw Exception('agendador indisponível (teste)');
    }
  }

  @override
  Future<void> requestPermission() async {
    requestPermissionCalls++;
  }

  @override
  Future<void> requestExactAlarms() async {
    requestExactAlarmsCalls++;
  }
}
