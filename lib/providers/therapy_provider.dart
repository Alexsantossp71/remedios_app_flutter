import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/dose_event.dart';
import '../models/prescription_record.dart';
import '../models/treatment.dart';
import '../services/dose_notification_planner.dart';
import '../services/reminder_health.dart';
import '../services/reminder_scheduler.dart';
import '../services/therapy_storage_service.dart';

class TherapyProvider extends ChangeNotifier {
  TherapyProvider({
    TherapyStorageService? storage,
    ReminderScheduler? notifications,
  }) : _storage = storage ?? TherapyStorageService(),
       // Interface, não o singleton concreto: testes injetam fakes de
       // agendador sem tocar em canais de plataforma (Onda 1).
       _notifications = notifications;

  final TherapyStorageService _storage;
  final ReminderScheduler? _notifications;
  final Uuid _uuid = const Uuid();

  List<Treatment> _treatments = [];
  List<DoseEvent> _doseEvents = [];
  List<PrescriptionRecord> _prescriptionRecords = [];
  bool _isLoading = true;

  UnmodifiableListView<Treatment> get treatments =>
      UnmodifiableListView(_treatments);
  UnmodifiableListView<Treatment> get activeTreatments => UnmodifiableListView(
    _treatments.where((treatment) => !treatment.isArchived),
  );

  /// Estado dos lembretes do sistema na última sincronização (Onda 1):
  /// `unknown` na web e quando não há agendador — os dois casos em que o
  /// banner da tela Hoje deve ficar oculto.
  ReminderHealth get reminderHealth =>
      _notifications?.health ?? ReminderHealth.unknown;

  /// (Re)pede a permissão de notificações pelo diálogo do sistema —
  /// CTA do banner quando a permissão está negada. No-op na web e
  /// quando indisponível.
  Future<void> requestReminderPermission() async {
    await _notifications?.requestPermission();
  }

  /// Pede a permissão de alarmes exatos (Android 12+) — CTA do banner
  /// quando os alarmes caíram para o modo inexato. No-op fora do Android.
  Future<void> requestExactAlarmsPermission() async {
    await _notifications?.requestExactAlarms();
  }

  /// Histórico de "quem receitou e em que dia", mais recente primeiro.
  UnmodifiableListView<PrescriptionRecord> get prescriptionRecords =>
      UnmodifiableListView(_prescriptionRecords);
  bool get isLoading => _isLoading;

  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();

    _treatments = await _storage.loadTreatments();
    _doseEvents = await _storage.loadDoseEvents();
    _prescriptionRecords = await _storage.loadPrescriptionRecords();
    await ensureDoseEventsFor(DateTime.now(), notify: false);
    await _syncDoseNotifications();

    _isLoading = false;
    notifyListeners();
  }

  List<DoseEvent> doseEventsForDay(DateTime date) {
    final day = _dateOnly(date);
    final events =
        _doseEvents
            .where((event) => _isSameDay(event.scheduledAt, day))
            .toList()
          ..sort(
            (first, second) => first.scheduledAt.compareTo(second.scheduledAt),
          );
    return events;
  }

  Treatment? treatmentById(String treatmentId) {
    for (final treatment in _treatments) {
      if (treatment.id == treatmentId) return treatment;
    }
    return null;
  }

  /// Registros de receita de um tratamento (mais recente primeiro).
  List<PrescriptionRecord> prescriptionRecordsFor(String treatmentId) =>
      _prescriptionRecords
          .where((record) => record.treatmentId == treatmentId)
          .toList()
        ..sort(
          (first, second) => second.prescribedOn.compareTo(first.prescribedOn),
        );

  /// Registra uma receita no histórico do tratamento ("quem receitou e em
  /// que dia"). Só-append: cada renovação vira um registro novo.
  Future<void> recordPrescription(PrescriptionRecord record) async {
    _prescriptionRecords = [..._prescriptionRecords, record];
    await _storage.insertPrescriptionRecord(record);
    notifyListeners();
  }

  Future<void> addTreatment(Treatment treatment) async {
    if (treatment.doseTimes.isEmpty) {
      throw ArgumentError('DoseTimes cannot be empty');
    }
    _treatments = [..._treatments, treatment];
    await _storage.saveTreatment(treatment);
    await ensureDoseEventsFor(DateTime.now(), notify: false);
    await _syncDoseNotifications();
    notifyListeners();
  }

  Future<void> updateTreatment(Treatment treatment) async {
    _treatments = _treatments
        .map((current) => current.id == treatment.id ? treatment : current)
        .toList();
    await _storage.saveTreatment(treatment);
    await ensureDoseEventsFor(DateTime.now(), notify: false);
    await _syncDoseNotifications();
    notifyListeners();
  }

  Future<void> archiveTreatment(String treatmentId) async {
    final treatment = treatmentById(treatmentId);
    if (treatment == null) return;
    await updateTreatment(treatment.copyWith(isArchived: true));
  }

  Future<void> ensureDoseEventsFor(DateTime date, {bool notify = true}) async {
    final day = _dateOnly(date);
    final eventsToAdd = <DoseEvent>[];

    for (final treatment in activeTreatments) {
      if (!treatment.isScheduledOn(day)) continue;
      for (final doseTime in treatment.doseTimes) {
        final scheduledAt = DateTime(
          day.year,
          day.month,
          day.day,
          doseTime.hour,
          doseTime.minute,
        );
        final alreadyExists = _doseEvents.any(
          (event) =>
              event.treatmentId == treatment.id &&
              event.scheduledAt.isAtSameMomentAs(scheduledAt),
        );
        if (!alreadyExists) {
          eventsToAdd.add(
            DoseEvent(
              id: _uuid.v4(),
              treatmentId: treatment.id,
              scheduledAt: scheduledAt,
            ),
          );
        }
      }
    }

    if (eventsToAdd.isEmpty) return;
    _doseEvents = [..._doseEvents, ...eventsToAdd];
    await _storage.saveDoseEvents(_doseEvents);
    if (notify) notifyListeners();
  }

  Future<void> setDoseStatus(DoseEvent doseEvent, DoseStatus status) async {
    if (doseEvent.status == status) return;

    final treatment = treatmentById(doseEvent.treatmentId);
    if (treatment == null) return;

    var updatedTreatment = treatment;
    if (treatment.stock != null) {
      if (doseEvent.status != DoseStatus.taken && status == DoseStatus.taken) {
        updatedTreatment = treatment.copyWith(
          stock: treatment.stock! > 0 ? treatment.stock! - 1 : 0,
        );
      }
    }

    final updatedEvent = doseEvent.copyWith(
      status: status,
      completedAt: status == DoseStatus.pending ? null : DateTime.now(),
    );
    _doseEvents = _doseEvents
        .map((event) => event.id == updatedEvent.id ? updatedEvent : event)
        .toList();
    _treatments = _treatments
        .map(
          (current) =>
              current.id == updatedTreatment.id ? updatedTreatment : current,
        )
        .toList();

    await Future.wait([
      _storage.saveDoseEvent(updatedEvent),
      _storage.saveTreatment(updatedTreatment),
    ]);
    await _syncDoseNotifications();
    notifyListeners();
  }

  DayAdherence adherenceForDay(DateTime date) {
    final events = doseEventsForDay(date);
    final completed = events
        .where((event) => event.status != DoseStatus.pending)
        .length;
    final taken = events
        .where((event) => event.status == DoseStatus.taken)
        .length;
    return DayAdherence(
      total: events.length,
      completed: completed,
      taken: taken,
    );
  }

  /// Keeps system alarms aligned with the current treatment rules and dose
  /// statuses (ADR 0005). Never throws: notifications are best-effort on top
  /// of the core flows, so any failure here is logged and swallowed.
  Future<void> _syncDoseNotifications() async {
    final scheduler = _notifications;
    if (scheduler == null || !scheduler.isReady) return;
    try {
      final planned = const DoseNotificationPlanner().plan(
        treatments: activeTreatments.toList(),
        now: DateTime.now(),
      );
      await scheduler.sync(planned);
    } catch (error) {
      debugPrint('[TherapyProvider] notification sync falhou: $error');
    }
  }

  static DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  static bool _isSameDay(DateTime first, DateTime second) =>
      first.year == second.year &&
      first.month == second.month &&
      first.day == second.day;
}

class DayAdherence {
  const DayAdherence({
    required this.total,
    required this.completed,
    required this.taken,
  });

  final int total;
  final int completed;
  final int taken;

  double get completionRate => total == 0 ? 0 : completed / total;
  double get adherenceRate => total == 0 ? 0 : taken / total;
}
