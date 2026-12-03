import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:remedios_app_flutter/models/treatment.dart';
import 'package:remedios_app_flutter/providers/therapy_provider.dart';
import 'package:remedios_app_flutter/providers/user_profile_provider.dart';
import 'package:remedios_app_flutter/screens/treatments_screen.dart';
import 'package:remedios_app_flutter/services/ai_interaction_history_service.dart';
import 'package:remedios_app_flutter/services/ai_proxy_client.dart';
import 'package:remedios_app_flutter/services/ai_service.dart';
import 'package:remedios_app_flutter/services/database_service.dart';
import 'package:remedios_app_flutter/widgets/ai_interaction_history_sheet.dart';
import 'package:remedios_app_flutter/widgets/ai_interactions_sheet.dart';

import '../database_setup.dart';

/// Serviço de IA de mentira: devolve um relatório fixo sem tocar rede.
class _StubAiService extends AiService {
  _StubAiService(this._report);

  final AiInteractionReport _report;

  @override
  Future<AiInteractionReport> analyzeInteractions(
    List<Treatment> treatments,
  ) async {
    return _report;
  }
}

/// Serviço de IA que sempre falha (limite atingido, rede, etc.).
class _FailingAiService extends AiService {
  @override
  Future<AiInteractionReport> analyzeInteractions(
    List<Treatment> treatments,
  ) async {
    throw AiException('Limite de solicitações foi atingido.');
  }
}

/// Histórico que falha ao gravar (ex.: disco cheio) — o resultado na tela
/// não pode sofrer com isso.
class _FailingHistoryService extends AiInteractionHistoryService {
  @override
  Future<void> saveCheck({
    required List<Treatment> treatments,
    required AiInteractionReport report,
  }) async {
    throw StateError('falha de gravação simulada');
  }
}

/// Histórico em memória para os testes de UI da folha: sem IO real, os
/// estados da folha respondem dentro da zona fake do binding.
class _InMemoryHistoryService extends AiInteractionHistoryService {
  _InMemoryHistoryService(List<AiInteractionHistoryEntry> initial)
    : _entries = List.of(initial);

  final List<AiInteractionHistoryEntry> _entries;
  List<AiInteractionHistoryEntry> get entries => List.of(_entries);

  @override
  Future<List<AiInteractionHistoryEntry>> loadHistory() async {
    return List.of(_entries);
  }

  @override
  Future<void> deleteEntry(String id) async {
    _entries.removeWhere((item) => item.id == id);
  }
}

Treatment _treatment(String id, String name, String dosage) => Treatment(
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TherapyProvider therapy;
  late UserProfileProvider profile;
  late AiInteractionHistoryService history;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await setupTestDatabase();
    therapy = TherapyProvider();
    profile = UserProfileProvider();
    history = AiInteractionHistoryService();
    await therapy.initialize();
    await profile.initialize();
  });

  /// grantAiConsent toca SQLite (IO real): só completa dentro de runAsync.
  Future<void> grantConsent(WidgetTester tester) {
    return tester.runAsync(() => profile.grantAiConsent());
  }

  tearDown(() async {
    await DatabaseService.instance.close();
  });

  Widget host({required WidgetBuilder onOpen}) => MultiProvider(
    providers: [
      ChangeNotifierProvider<TherapyProvider>.value(value: therapy),
      ChangeNotifierProvider<UserProfileProvider>.value(value: profile),
    ],
    child: MaterialApp(
      home: Scaffold(
        body: Builder(builder: (context) => Center(child: onOpen(context))),
      ),
    ),
  );

  Future<void> addTwoTreatments(WidgetTester tester) async {
    await tester.runAsync(() async {
      await therapy.addTreatment(_treatment('trt-1', 'Losartana', '50mg'));
      await therapy.addTreatment(_treatment('trt-2', 'AAS', '100mg'));
    });
  }

  group('Checagem de interações — resultado salvo automaticamente', () {
    testWidgets('checagem bem-sucedida grava uma entrada no histórico', (
      tester,
    ) async {
      await grantConsent(tester);
      await addTwoTreatments(tester);
      const report = AiInteractionReport(
        summary: 'Uma combinação merece atenção.',
        duplicates: [],
        interactions: [
          AiInteractionAlert(
            severity: AiInteractionSeverity.alta,
            medications: ['Losartana — 50mg', 'AAS — 100mg'],
            description: 'Descrição educativa de teste.',
            recommendation: 'Confirme com um profissional.',
          ),
        ],
        sources: ['Bulas (ANVISA)'],
      );

      await tester.pumpWidget(
        host(
          onOpen: (context) => ElevatedButton(
            onPressed: () => showAiInteractionsSheet(
              context,
              aiService: _StubAiService(report),
              historyService: history,
            ),
            child: const Text('abrir'),
          ),
        ),
      );

      // O fluxo (consentimento → análise → gravação) é IO real.
      await tester.runAsync(() async {
        await tester.tap(find.text('abrir'));
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 400));
      });
      await tester.pumpAndSettle();

      expect(find.text('Uma combinação merece atenção.'), findsOneWidget);

      // O histórico ficou com a checagem, snapshot incluído.
      final saved = await tester.runAsync(() => history.loadHistory());
      expect(saved, hasLength(1));
      expect(saved!.single.medications, ['Losartana — 50mg', 'AAS — 100mg']);
      expect(
        saved.single.report.interactions.single.severity,
        AiInteractionSeverity.alta,
      );
    });

    testWidgets('IA falha: nada é salvo no histórico', (tester) async {
      await grantConsent(tester);
      await addTwoTreatments(tester);

      await tester.pumpWidget(
        host(
          onOpen: (context) => ElevatedButton(
            onPressed: () => showAiInteractionsSheet(
              context,
              aiService: _FailingAiService(),
              historyService: history,
            ),
            child: const Text('abrir'),
          ),
        ),
      );

      await tester.runAsync(() async {
        await tester.tap(find.text('abrir'));
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pumpAndSettle();

      expect(find.textContaining('Limite de solicitações'), findsOneWidget);
      final saved = await tester.runAsync(() => history.loadHistory());
      expect(saved, isEmpty);
    });

    testWidgets('falha de gravação não derruba o resultado na tela', (
      tester,
    ) async {
      await grantConsent(tester);
      await addTwoTreatments(tester);
      const report = AiInteractionReport(
        summary: 'Relatório visível mesmo sem histórico.',
        duplicates: [],
        interactions: [],
        sources: [],
      );

      await tester.pumpWidget(
        host(
          onOpen: (context) => ElevatedButton(
            onPressed: () => showAiInteractionsSheet(
              context,
              aiService: _StubAiService(report),
              historyService: _FailingHistoryService(),
            ),
            child: const Text('abrir'),
          ),
        ),
      );

      await tester.runAsync(() async {
        await tester.tap(find.text('abrir'));
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 400));
      });
      await tester.pumpAndSettle();

      expect(
        find.text('Relatório visível mesmo sem histórico.'),
        findsOneWidget,
      );
    });
  });

  group('Tela de tratamentos — atalho do histórico', () {
    testWidgets('mostra o QuickAction "Checagens salvas"', (tester) async {
      await tester.runAsync(
        () => therapy.addTreatment(_treatment('trt-1', 'Losartana', '50mg')),
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<TherapyProvider>.value(
          value: therapy,
          child: const MaterialApp(
            home: Scaffold(body: TreatmentsScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Checar interações'), findsOneWidget);
      expect(find.text('Checagens salvas'), findsOneWidget);
    });
  });

  group('Folha "Checagens salvas"', () {
    // A folha usa um serviço em memória: o contrato (loadHistory/deleteEntry)
    // é testado unitariamente contra o SQLite real; aqui o alvo é o
    // comportamento da UI. IO real não completa na zona fake do binding
    // depois da continuação de um showDialog.
    AiInteractionHistoryEntry entry(String id, {bool withAlerts = true}) {
      return AiInteractionHistoryEntry(
        id: id,
        checkedAt: DateTime(2026, 12, 1, 14, 30),
        medications: const ['Losartana — 50mg', 'AAS — 100mg'],
        report: AiInteractionReport(
          summary: 'Uma combinação merece atenção.',
          duplicates: const [],
          interactions: withAlerts
              ? const [
                  AiInteractionAlert(
                    severity: AiInteractionSeverity.moderada,
                    medications: ['Losartana — 50mg', 'AAS — 100mg'],
                    description: 'Descrição educativa de teste.',
                    recommendation: 'Confirme com um profissional.',
                  ),
                ]
              : const [],
          sources: const ['Bulas (ANVISA)'],
        ),
      );
    }

    testWidgets('lista checagens, expande o relatório e apaga', (tester) async {
      final fake = _InMemoryHistoryService([entry('check-1')]);

      await tester.pumpWidget(
        host(
          onOpen: (context) => ElevatedButton(
            onPressed: () =>
                showAiInteractionHistorySheet(context, historyService: fake),
            child: const Text('abrir'),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();

      // Cabeçalho + entrada com snapshot e resumo por gravidade.
      expect(find.text('Checagens salvas'), findsOneWidget);
      expect(find.text('01/12/2026 14:30'), findsOneWidget);
      expect(find.text('Losartana — 50mg'), findsOneWidget);
      expect(find.text('AAS — 100mg'), findsOneWidget);
      expect(find.text('1 interação'), findsOneWidget);

      // Expandir mostra o relatório completo com o disclaimer.
      await tester.tap(find.text('Losartana — 50mg'));
      await tester.pumpAndSettle();
      expect(find.text('Uma combinação merece atenção.'), findsOneWidget);
      expect(find.text('Gravidade moderada'), findsOneWidget);
      // "educativa" aparece na descrição do alerta E no disclaimer.
      expect(find.textContaining('educativa'), findsNWidgets(2));

      // Apagar pede confirmação e esvazia a lista.
      await tester.tap(find.byIcon(Icons.delete_outline_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Apagar esta checagem?'), findsOneWidget);

      await tester.tap(find.text('Apagar'));
      await tester.pumpAndSettle();

      expect(find.text('Nenhuma checagem salva ainda'), findsOneWidget);
      expect(fake.entries, isEmpty);
    });

    testWidgets('"Cancelar" mantém a checagem na lista', (tester) async {
      final fake = _InMemoryHistoryService([entry('check-1')]);

      await tester.pumpWidget(
        host(
          onOpen: (context) => ElevatedButton(
            onPressed: () =>
                showAiInteractionHistorySheet(context, historyService: fake),
            child: const Text('abrir'),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.delete_outline_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(find.text('Losartana — 50mg'), findsOneWidget);
      expect(find.text('Nenhuma checagem salva ainda'), findsNothing);
    });

    testWidgets('sem histórico mostra estado vazio com CTA', (tester) async {
      final fake = _InMemoryHistoryService(const []);

      await tester.pumpWidget(
        host(
          onOpen: (context) => ElevatedButton(
            onPressed: () =>
                showAiInteractionHistorySheet(context, historyService: fake),
            child: const Text('abrir'),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();

      expect(find.text('Nenhuma checagem salva ainda'), findsOneWidget);
      expect(find.text('Checar interações agora'), findsOneWidget);
      expect(find.textContaining('automaticamente'), findsOneWidget);
    });
  });
}
