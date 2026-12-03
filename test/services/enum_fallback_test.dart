import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import 'package:remedios_app_flutter/models/dose_event.dart';
import 'package:remedios_app_flutter/models/treatment.dart';
import 'package:remedios_app_flutter/services/database_service.dart';
import 'package:remedios_app_flutter/services/therapy_storage_service.dart';

/// Enum desconhecido no banco não pode impedir o app de abrir: um
/// `frequency`/`status` estranho (versão antiga, rename, corrupção,
/// restore parcial) lançava ArgumentError em `values.byName` e — sem
/// tratamento no bootstrap — travava o boot em tela branca. O fallback
/// mantém a tela funcionando com o valor padrão.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DatabaseService dbService;
  late TherapyStorageService therapyService;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    dbService = DatabaseService.instance;
    await dbService.initInMemoryDatabase();
    therapyService = TherapyStorageService(dbService: dbService);
  });

  tearDown(() async {
    await DatabaseService.instance.close();
  });

  test(
    'frequency desconhecida cai em daily; status estranho cai em pending',
    () async {
      final db = await dbService.database;
      await db.insert('treatments', {
        'id': 'treat-x',
        'name': 'Remédio antigo',
        'dosage': '10mg',
        'presentation': 'Comprimido',
        'instructions': '',
        'start_date': '2026-01-01T00:00:00.000Z',
        'frequency': 'weeklyButRenamed',
        'dose_times': '[{"hour":8,"minute":0}]',
        'weekdays': null,
        'stock': null,
        'refill_threshold': null,
        'is_archived': 0,
        'created_at': '2026-01-01T00:00:00.000Z',
        'updated_at': '2026-01-01T00:00:00.000Z',
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await db.insert('dose_events', {
        'id': 'dose-x',
        'treatment_id': 'treat-x',
        'scheduled_at': '2026-01-01T11:00:00.000Z',
        'status': 'skipped-renamed',
        'created_at': '2026-01-01T00:00:00.000Z',
      }, conflictAlgorithm: ConflictAlgorithm.replace);

      final treatments = await therapyService.loadTreatments();
      expect(treatments.single.frequency, TreatmentFrequency.daily);
      expect(treatments.single.name, 'Remédio antigo');

      final doses = await therapyService.loadDoseEvents();
      expect(doses.single.status, DoseStatus.pending);
    },
  );

  test(
    'valores válidos continuam funcionando (fallback só no estranho)',
    () async {
      final now = DateTime.now();
      await therapyService.saveTreatment(
        Treatment(
          id: 'treat-1',
          name: 'Losartana',
          dosage: '50mg',
          presentation: 'Comprimido',
          instructions: 'Pela manhã',
          startDate: DateTime(now.year, now.month, now.day, 8),
          endDate: DateTime(now.year, now.month, now.day + 7, 8),
          frequency: TreatmentFrequency.weekly,
          doseTimes: const [DoseTime(hour: 8, minute: 0)],
          weekdays: const [1, 4],
          stock: 30,
          refillThreshold: 5,
        ),
      );

      final loaded = (await therapyService.loadTreatments()).single;
      expect(loaded.frequency, TreatmentFrequency.weekly);
      expect(loaded.weekdays, [1, 4]);
    },
  );
}
