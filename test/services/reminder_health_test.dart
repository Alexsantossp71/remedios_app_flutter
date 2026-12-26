import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_app_flutter/services/reminder_health.dart';

/// Regressão da Onda 1 (avaliação pós-3.5.0): degradações de lembrete
/// deixaram de ser silenciosas. O tracker é a máquina de estado pura que
/// o NotificationService alimenta — as regras de transição valem tanto
/// para o app real quanto para os fakes de teste.
void main() {
  group('ReminderHealthTracker — estado inicial', () {
    test('começa unknown (web / não inicializado / sem agendador)', () {
      final tracker = ReminderHealthTracker();
      expect(tracker.health, ReminderHealth.unknown);
      expect(tracker.health.needsAttention, isFalse);
    });
  });

  group('ReminderHealthTracker — permissão', () {
    test('negada vira noPermission e pede atenção', () {
      final tracker = ReminderHealthTracker();
      tracker.onPermissionResult(false);
      expect(tracker.health, ReminderHealth.noPermission);
      expect(tracker.health.needsAttention, isTrue);
    });

    test('concedida a partir de unknown promove para ready', () {
      final tracker = ReminderHealthTracker();
      tracker.onPermissionResult(true);
      expect(tracker.health, ReminderHealth.ready);
      expect(tracker.health.needsAttention, isFalse);
    });

    test('consulta indisponível (null) mantém o estado atual', () {
      final tracker = ReminderHealthTracker();
      tracker.onPermissionResult(null);
      expect(tracker.health, ReminderHealth.unknown);
    });

    test('usuário reautoriza depois de ter negado: noPermission → ready', () {
      final tracker = ReminderHealthTracker();
      tracker.onPermissionResult(false);
      tracker.onPermissionResult(true);
      expect(tracker.health, ReminderHealth.ready);
    });
  });

  group('ReminderHealthTracker — alarmes exatos', () {
    test('fallback de exato para inexato marca inexact', () {
      final tracker = ReminderHealthTracker();
      tracker.onPermissionResult(true);
      tracker.onFallbackToInexact();
      expect(tracker.health, ReminderHealth.inexact);
      expect(tracker.health.needsAttention, isTrue);
    });

    test('fallback NÃO rebaixa permissão negada (a causa raiz não mudou)', () {
      final tracker = ReminderHealthTracker();
      tracker.onPermissionResult(false);
      tracker.onFallbackToInexact();
      expect(tracker.health, ReminderHealth.noPermission);
    });

    test('fallback NÃO rebaixa falha de inicialização', () {
      final tracker = ReminderHealthTracker();
      tracker.onInitFailed();
      tracker.onFallbackToInexact();
      expect(tracker.health, ReminderHealth.unavailable);
    });
  });

  group('ReminderHealthTracker — sincronização', () {
    test('sincronização bem-sucedida com doses promove unknown → ready', () {
      final tracker = ReminderHealthTracker();
      tracker.onSyncSucceeded(scheduledAny: true);
      expect(tracker.health, ReminderHealth.ready);
    });

    test('sincronização sem doses futuras mantém o estado anterior', () {
      final tracker = ReminderHealthTracker();
      tracker.onPermissionResult(true);
      tracker.onFallbackToInexact();
      tracker.onSyncSucceeded(scheduledAny: false);
      expect(tracker.health, ReminderHealth.inexact);
    });

    test('sincronização não desfaz permissão negada', () {
      final tracker = ReminderHealthTracker();
      tracker.onPermissionResult(false);
      tracker.onSyncSucceeded(scheduledAny: true);
      expect(tracker.health, ReminderHealth.noPermission);
    });

    test('sincronização não desfaz inexact (exatidão não volta sozinha)', () {
      final tracker = ReminderHealthTracker();
      tracker.onPermissionResult(true);
      tracker.onFallbackToInexact();
      tracker.onSyncSucceeded(scheduledAny: true);
      expect(tracker.health, ReminderHealth.inexact);
    });

    test('falha total da sincronização marca unavailable', () {
      final tracker = ReminderHealthTracker();
      tracker.onPermissionResult(true);
      tracker.onSyncFailed();
      expect(tracker.health, ReminderHealth.unavailable);
      expect(tracker.health.needsAttention, isTrue);
    });
  });

  group('ReminderHealthTracker — cenário completo (app real)', () {
    test('inicialização ok + permissão ok + sync com doses = ready', () {
      final tracker = ReminderHealthTracker();
      tracker.onPermissionResult(true);
      tracker.onSyncSucceeded(scheduledAny: true);
      expect(tracker.health, ReminderHealth.ready);
    });

    test('Android 12+ sem alarmes exatos: pronto, mas com aviso de atraso', () {
      final tracker = ReminderHealthTracker();
      tracker.onPermissionResult(true);
      tracker.onFallbackToInexact();
      tracker.onSyncSucceeded(scheduledAny: true);
      expect(tracker.health, ReminderHealth.inexact);
    });

    test('permissão revogada entre sessões volta a ser detectada', () {
      final tracker = ReminderHealthTracker();
      tracker.onPermissionResult(true);
      tracker.onSyncSucceeded(scheduledAny: true);
      // Usuário revogou nas configurações do sistema; nova sincronização
      // reavalia a permissão antes de reagendar.
      tracker.onPermissionResult(false);
      expect(tracker.health, ReminderHealth.noPermission);
    });
  });
}
