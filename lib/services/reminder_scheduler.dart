import 'dose_notification_planner.dart';
import 'reminder_health.dart';

/// Fronteira do agendamento de alarmes nativos, consumida pelo
/// [TherapyProvider].
///
/// A implementação real é `NotificationService`; testes injetam fakes pela
/// interface em vez de depender do singleton com canais de plataforma.
/// Contrato best-effort: nenhum método lança para cima — lembretes ficam
/// POR CIMA dos fluxos essenciais (cadastro, dose, histórico), e falhas
/// aparecem como estado em [health], nunca como exceção que quebra a dose.
abstract interface class ReminderScheduler {
  /// True quando alarmes nativos estão disponíveis (mobile inicializado).
  /// False na web (lembrete in-app) e enquanto o serviço não inicializou.
  bool get isReady;

  /// Estado corrente da saúde dos lembretes (permissão, exatidão, falhas).
  ReminderHealth get health;

  /// Substitui TODO o conjunto de alarmes persistidos pelo conjunto
  /// planejado [doses] (o replace completo evita alarme órfão após editar,
  /// arquivar ou tomar uma dose adiantada).
  Future<void> sync(List<PlannedDose> doses);

  /// Abre a tela de configurações de notificação do app no sistema
  /// (Android e iOS: `openAppNotificationSettings`). Best-effort: falhas
  /// são ignoradas — o banner continua orientando o caminho manual.
  Future<void> openSystemSettings();
}
