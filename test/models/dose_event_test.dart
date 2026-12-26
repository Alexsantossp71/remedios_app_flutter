import 'package:flutter_test/flutter_test.dart';

import 'package:remedios_app_flutter/models/dose_event.dart';

void main() {
  group('DoseEvent.fromJson — defaults', () {
    test('status ausente vira pending e completedAt ausente vira null', () {
      final event = DoseEvent.fromJson({
        'id': 'de1',
        'treatmentId': 't1',
        'scheduledAt': DateTime(2026, 3, 12, 8).toIso8601String(),
      });
      expect(event.status, DoseStatus.pending);
      expect(event.completedAt, isNull);
    });
  });

  group('DoseEvent round-trip', () {
    test('toJson → fromJson preserva campos de dose pendente', () {
      const scheduled = '2026-03-12T08:00:00.000';
      final event = DoseEvent(
        id: 'de1',
        treatmentId: 't1',
        scheduledAt: DateTime.parse(scheduled),
      );
      final restored = DoseEvent.fromJson(event.toJson());
      expect(restored.id, 'de1');
      expect(restored.treatmentId, 't1');
      expect(restored.scheduledAt, DateTime.parse(scheduled));
      expect(restored.status, DoseStatus.pending);
      expect(restored.completedAt, isNull);
    });

    test('toJson → fromJson preserva dose tomada com completedAt', () {
      final event = DoseEvent(
        id: 'de2',
        treatmentId: 't1',
        scheduledAt: DateTime(2026, 3, 12, 8),
        status: DoseStatus.taken,
        completedAt: DateTime(2026, 3, 12, 8, 15),
      );
      final restored = DoseEvent.fromJson(event.toJson());
      expect(restored.status, DoseStatus.taken);
      expect(restored.completedAt, DateTime(2026, 3, 12, 8, 15));
    });

    test('dose pulada sobrevive ao round-trip', () {
      final event = DoseEvent(
        id: 'de3',
        treatmentId: 't2',
        scheduledAt: DateTime(2026, 3, 12, 20),
        status: DoseStatus.skipped,
      );
      final restored = DoseEvent.fromJson(event.toJson());
      expect(restored.status, DoseStatus.skipped);
    });
  });

  group('DoseEvent.copyWith — transições', () {
    test('pending → taken marca completedAt informado', () {
      final event = DoseEvent(
        id: 'de1',
        treatmentId: 't1',
        scheduledAt: DateTime(2026, 3, 12, 8),
      );
      final taken = event.copyWith(
        status: DoseStatus.taken,
        completedAt: DateTime(2026, 3, 12, 8, 15),
      );
      expect(taken.status, DoseStatus.taken);
      expect(taken.completedAt, DateTime(2026, 3, 12, 8, 15));
      // Identidade preservada.
      expect(taken.id, 'de1');
      expect(taken.scheduledAt, event.scheduledAt);
    });

    test('taken → pending lança ArgumentError (dose resolvida é imutável)', () {
      final taken = DoseEvent(
        id: 'de1',
        treatmentId: 't1',
        scheduledAt: DateTime(2026, 3, 12, 8),
        status: DoseStatus.taken,
        completedAt: DateTime(2026, 3, 12, 8, 15),
      );
      expect(
        () => taken.copyWith(status: DoseStatus.pending),
        throwsArgumentError,
      );
      expect(
        () => taken.copyWith(status: DoseStatus.skipped),
        throwsArgumentError,
      );
    });

    test('taken → taken não lança (mesma resolução)', () {
      final taken = DoseEvent(
        id: 'de1',
        treatmentId: 't1',
        scheduledAt: DateTime(2026, 3, 12, 8),
        status: DoseStatus.taken,
      );
      final again = taken.copyWith(
        status: DoseStatus.taken,
        completedAt: DateTime(2026, 3, 12, 9),
      );
      expect(again.completedAt, DateTime(2026, 3, 12, 9));
    });

    test('pending → pending preserva campos sem mudar status', () {
      final event = DoseEvent(
        id: 'de1',
        treatmentId: 't1',
        scheduledAt: DateTime(2026, 3, 12, 8),
      );
      final same = event.copyWith(completedAt: null);
      expect(same.status, DoseStatus.pending);
      expect(same.id, 'de1');
    });
  });
}
