import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'dose_notification_planner.dart';
import 'reminder_health.dart';
import 'reminder_scheduler.dart';

/// Schedules system alarms for upcoming doses on mobile (APK).
///
/// Web deliberately stays out: the browser build keeps the in-app reminder
/// (Today screen, including overdue doses on arrival), and this service
/// becomes a no-op behind [kIsWeb] so the same code path ships to both
/// targets. Best-effort by contract: any plugin failure is logged and
/// swallowed so the core treatment flows never depend on notifications.
///
/// Onda 1 (avaliação pós-3.5.0): degradações deixam de ser silenciosas.
/// Toda falha relevante (permissão negada, alarme exato indisponível,
/// falha de inicialização/sincronização) é registrada no
/// [ReminderHealthTracker] e exposta via [health], para que a tela Hoje
/// avise o usuário em vez de deixar o alarme morrer no log.
class NotificationService implements ReminderScheduler {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  static const String _channelId = 'dose_reminders';
  static const String _channelName = 'Lembretes de remédio';
  static const String _channelDescription =
      'Alertas no horário de tomar cada dose';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _ready = false;
  final ReminderHealthTracker _healthTracker = ReminderHealthTracker();

  /// True after a successful [init] on a mobile target. Providers use it to
  /// skip planning work that would be thrown away on web.
  @override
  bool get isReady => _ready;

  /// Estado corrente dos lembretes do sistema (Onda 1: verificável).
  @override
  ReminderHealth get health => _healthTracker.health;

  /// Idempotent: safe to call from `main()` regardless of platform.
  Future<void> init() async {
    if (kIsWeb || _ready) return;
    try {
      tz_data.initializeTimeZones();

      const initializationSettings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      );
      // v20 do plugin recebe os parâmetros por nome (era posicional antes).
      await _plugin.initialize(settings: initializationSettings);

      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      // Android 13+ gates notifications behind a runtime permission; on
      // older versions this call is a no-op.
      await android?.requestNotificationsPermission();
      await android?.createNotificationChannel(
        const AndroidNotificationChannel(
          _channelId,
          _channelName,
          description: _channelDescription,
          importance: Importance.max,
        ),
      );
      _ready = true;
      await _evaluatePermission();
    } on PlatformException catch (error) {
      debugPrint('[NotificationService] init falhou: $error');
      _healthTracker.onInitFailed();
    }
  }

  /// Replaces the whole alarm set: cancel everything persisted, schedule the
  /// [doses] the planner projected. Going through the same replace on every
  /// sync (app start, treatment edit, dose status change) means no stale
  /// alarm survives an edit, an archive or a dose taken early.
  @override
  Future<void> sync(List<PlannedDose> doses) async {
    if (kIsWeb || !_ready) return;
    // Reavalia a permissão a cada sincronização: o usuário pode revogar
    // (ou conceder) nas configurações do sistema entre uma sessão e outra.
    await _evaluatePermission();
    try {
      await _plugin.cancelAll();
      var hadExactFallback = false;
      for (final dose in doses) {
        // Alarm scheduling is instant-based: representing the local
        // wall-clock dose time in UTC keeps the exact same moment, so the
        // IANA timezone database is not needed (see ADR 0005). If the device
        // changes timezone afterwards, the next sync re-aligns everything.
        final when = tz.TZDateTime.from(dose.scheduledAt, tz.UTC);
        const details = NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            _channelName,
            channelDescription: _channelDescription,
            importance: Importance.max,
            priority: Priority.high,
            category: AndroidNotificationCategory.alarm,
            fullScreenIntent: true,
          ),
          iOS: DarwinNotificationDetails(),
        );
        try {
          await _plugin.zonedSchedule(
            id: dose.notificationId,
            title: 'Hora do remédio',
            body: '${dose.treatmentName} — ${dose.dosage}',
            scheduledDate: when,
            notificationDetails: details,
            androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
            payload: dose.treatmentId,
          );
        } on PlatformException {
          // Exact alarms need the user to grant SCHEDULE_EXACT_ALARM on
          // Android 12+. Degrade to inexact instead of losing the reminder
          // entirely — and record the degradation (Onda 1) em vez de
          // engolir: o usuário vê que o aviso pode atrasar.
          hadExactFallback = true;
          await _plugin.zonedSchedule(
            id: dose.notificationId,
            title: 'Hora do remédio',
            body: '${dose.treatmentName} — ${dose.dosage}',
            scheduledDate: when,
            notificationDetails: details,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            payload: dose.treatmentId,
          );
        }
      }
      if (hadExactFallback) {
        _healthTracker.onFallbackToInexact();
      }
      _healthTracker.onSyncSucceeded(scheduledAny: doses.isNotEmpty);
    } on PlatformException catch (error) {
      debugPrint('[NotificationService] sync falhou: $error');
      _healthTracker.onSyncFailed();
    }
  }

  /// Consulta best-effort do estado de permissão por plataforma.
  ///
  /// Android: `areNotificationsEnabled()` cobre todas as versões (o estado
  /// real, não só o pedido em tela). iOS: `checkPermissions()` lê o status
  /// concedido na inicialização. `null`/falha mantém o estado anterior.
  Future<void> _evaluatePermission() async {
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android != null) {
        _healthTracker.onPermissionResult(
          await android.areNotificationsEnabled(),
        );
        return;
      }
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      if (ios != null) {
        final options = await ios.checkPermissions();
        _healthTracker.onPermissionResult(options?.isEnabled);
      }
    } on PlatformException catch (error) {
      debugPrint('[NotificationService] consulta de permissão falhou: $error');
    }
  }

  /// (Re)pede a permissão de notificações pelo diálogo do sistema.
  ///
  /// Android: `requestNotificationsPermission()` (diálogo do Android 13+;
  /// no-op nas versões anteriores — resultado `null` mantém o estado). iOS:
  /// `requestPermissions(sound/alert/badge)` devolve o status atual
  /// concedido. Best-effort — falhas só vão para o log.
  @override
  Future<void> requestPermission() async {
    if (kIsWeb || !_ready) return;
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android != null) {
        _healthTracker.onPermissionResult(
          await android.requestNotificationsPermission(),
        );
        return;
      }
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      if (ios != null) {
        final granted = await ios.requestPermissions(
          sound: true,
          alert: true,
          badge: true,
        );
        _healthTracker.onPermissionResult(granted);
      }
    } on PlatformException catch (error) {
      debugPrint('[NotificationService] pedido de permissão falhou: $error');
    }
  }

  /// Pede a permissão de alarmes exatos do Android 12+
  /// (`requestExactAlarmsPermission`) — CTA do banner quando os alarmes
  /// caíram para o modo inexato. No-op fora do Android; o resultado não
  /// muda o estado diretamente — a próxima sincronização reavalia o
  /// fallback real de cada dose. Best-effort.
  @override
  Future<void> requestExactAlarms() async {
    if (kIsWeb || !_ready) return;
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await android?.requestExactAlarmsPermission();
    } on PlatformException catch (error) {
      debugPrint(
        '[NotificationService] pedido de alarmes exatos falhou: $error',
      );
    }
  }

  /// Cancela TODOS os alarmes agendados (o plugin persiste os alarmes
  /// fora do app: nome e dosagem ficam no texto). Chamado pelo
  /// apagamento completo de dados — sem isso, o Android continuaria
  /// disparando notificações de tela cheia de tratamentos já excluídos
  /// até que uma nova sessão re-sincronizasse. Best-effort.
  Future<void> cancelAllScheduled() async {
    if (kIsWeb || !_ready) return;
    try {
      await _plugin.cancelAll();
    } on PlatformException catch (error) {
      debugPrint('[NotificationService] cancelAll falhou: $error');
    }
  }
}
