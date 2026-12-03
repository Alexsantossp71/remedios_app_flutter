import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_app_flutter/models/treatment.dart';
import 'package:remedios_app_flutter/services/ai/ai_models.dart';
import 'package:remedios_app_flutter/services/ai_interaction_history_service.dart';
import 'package:remedios_app_flutter/services/database_service.dart';
import 'package:uuid/uuid.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DatabaseService dbService;
  late AiInteractionHistoryService service;

  setUp(() async {
    // O singleton mantém o :memory: aberto entre testes — fechar para cada
    // teste começar com um banco realmente vazio.
    await DatabaseService.instance.close();
    dbService = DatabaseService.instance;
    await dbService.initInMemoryDatabase();
    service = AiInteractionHistoryService(dbService: dbService);
  });

  Treatment treatment({
    String id = 'trt-1',
    String name = 'Losartana',
    String dosage = '50mg',
  }) {
    return Treatment(
      id: id,
      name: name,
      dosage: dosage,
      presentation: 'Comprimido',
      instructions: '',
      startDate: DateTime(2026, 11, 1, 8, 0),
      endDate: null,
      frequency: TreatmentFrequency.daily,
      doseTimes: const [DoseTime(hour: 8, minute: 0)],
      stock: null,
      refillThreshold: null,
    );
  }

  AiInteractionReport report({
    String summary = 'Duas combinações merecem atenção.',
    List<AiInteractionAlert> interactions = const [],
    List<AiDuplicateGroup> duplicates = const [],
    List<String> sources = const [],
  }) {
    return AiInteractionReport(
      summary: summary,
      duplicates: duplicates,
      interactions: interactions,
      sources: sources,
    );
  }

  group('AiInteractionHistoryService', () {
    test('saveCheck + loadHistory preserva snapshot e relatório', () async {
      await service.saveCheck(
        treatments: [treatment(), treatment(id: 'trt-2', name: 'AAS')],
        report: report(
          interactions: [
            const AiInteractionAlert(
              severity: AiInteractionSeverity.alta,
              medications: ['Losartana — 50mg', 'AAS'],
              description: 'Risco de redução do efeito anti-hipertensivo.',
              recommendation: 'Converse com o médico antes de usar juntos.',
            ),
          ],
          duplicates: [
            const AiDuplicateGroup(
              activeIngredient: 'AAS',
              medications: ['AAS 100mg', 'Aspirina 100mg'],
              note: 'Mesmo princípio ativo.',
            ),
          ],
          sources: const ['Bulas (ANVISA)'],
        ),
      );

      final history = await service.loadHistory();
      expect(history, hasLength(1));

      final entry = history.single;
      // O helper usa a dosagem padrão 50mg para o AAS também.
      expect(entry.medications, ['Losartana — 50mg', 'AAS — 50mg']);
      expect(entry.report.summary, 'Duas combinações merecem atenção.');
      expect(entry.report.interactions.single.severity,
          AiInteractionSeverity.alta);
      expect(
        entry.report.interactions.single.medications,
        ['Losartana — 50mg', 'AAS'],
      );
      expect(entry.report.duplicates.single.activeIngredient, 'AAS');
      expect(entry.report.sources, ['Bulas (ANVISA)']);
    });

    test('tratamento sem nome e sem dosagem não entram no snapshot', () async {
      // Dosagem " " (espaço): o construtor exige dosage não vazio, mas o
      // trim no snapshot devolve só o nome.
      await service.saveCheck(
        treatments: [
          treatment(name: '   ', dosage: ' '),
          treatment(dosage: ' '),
        ],
        report: report(),
      );

      final history = await service.loadHistory();
      expect(history.single.medications, ['Losartana']);
    });

    test('histórico vem do mais recente para o mais antigo', () async {
      await service.saveCheck(
        treatments: [treatment(), treatment(id: 'trt-2', name: 'AAS')],
        report: report(summary: 'primeira'),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await service.saveCheck(
        treatments: [treatment(), treatment(id: 'trt-2', name: 'AAS')],
        report: report(summary: 'segunda'),
      );

      final history = await service.loadHistory();
      expect(history, hasLength(2));
      expect(history.first.report.summary, 'segunda');
      expect(history.last.report.summary, 'primeira');
    });

    test('deleteEntry remove só o registro pedido', () async {
      await service.saveCheck(
        treatments: [treatment(), treatment(id: 'trt-2', name: 'AAS')],
        report: report(summary: 'a'),
      );
      await service.saveCheck(
        treatments: [treatment(), treatment(id: 'trt-2', name: 'AAS')],
        report: report(summary: 'b'),
      );

      final before = await service.loadHistory();
      // Apaga a mais recente ("b") — sobra a primeira ("a").
      await service.deleteEntry(before.first.id);

      final after = await service.loadHistory();
      expect(after, hasLength(1));
      expect(after.single.report.summary, 'a');
    });

    test('histórico é podado no teto de 30 checagens', () async {
      for (var i = 0; i < 33; i++) {
        await service.saveCheck(
          treatments: [treatment(), treatment(id: 'trt-2', name: 'AAS')],
          report: report(summary: 'checagem $i'),
        );
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }

      final history = await service.loadHistory();
      expect(history, hasLength(kMaxSavedInteractionChecks));
      // As mais novas sobrevivem — a checagem 0 (mais antiga) foi podada.
      expect(history.first.report.summary, 'checagem 32');
      expect(
        history.any((entry) => entry.report.summary == 'checagem 0'),
        isFalse,
      );
    });

    test('linha corrompida é ignorada sem derrubar o histórico', () async {
      await service.saveCheck(
        treatments: [treatment(), treatment(id: 'trt-2', name: 'AAS')],
        report: report(summary: 'válida'),
      );

      final db = await dbService.database;
      await db.insert('ai_interaction_reports', {
        'id': const Uuid().v4(),
        'medications_json': '[]',
        'report_json': '{json quebrado',
        'created_at': DateTime.now().toUtc().toIso8601String(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });

      final history = await service.loadHistory();
      expect(history, hasLength(1));
      expect(history.single.report.summary, 'válida');
    });
  });
}
