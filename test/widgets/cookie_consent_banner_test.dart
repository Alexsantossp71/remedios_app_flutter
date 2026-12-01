import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:remedios_app_flutter/services/cookie_consent_service.dart';
import 'package:remedios_app_flutter/widgets/cookie_consent_banner.dart';

/// Serviço com prefs mock, já carregado na decisão informada.
Future<CookieConsentService> makeService({
  CookieConsent decision = CookieConsent.undecided,
  Map<String, Object> persisted = const {},
}) async {
  SharedPreferences.setMockInitialValues(persisted);
  final service = CookieConsentService();
  await service.load();
  if (decision != CookieConsent.undecided) {
    if (decision == CookieConsent.accepted) {
      await service.acceptAll();
    } else {
      await service.keepEssentialOnly();
    }
  }
  return service;
}

Widget gate(CookieConsentService service, {bool enabled = true}) =>
    MaterialApp(
      home: CookieConsentGate(
        enabled: enabled,
        service: service,
        child: const Scaffold(body: Text('Conteúdo por baixo')),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('banner aparece quando undecided e explica o armazenamento', (
    tester,
  ) async {
    final service = await makeService();
    await tester.pumpWidget(gate(service));
    await tester.pumpAndSettle();

    expect(find.text('Conteúdo por baixo'), findsOneWidget);
    expect(find.text('Cookies e armazenamento local'), findsOneWidget);
    expect(
      find.textContaining('apenas neste aparelho'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Não usamos cookies de publicidade'),
      findsOneWidget,
    );
    // Duas escolhas claras.
    expect(find.text('Aceitar todos'), findsOneWidget);
    expect(find.text('Apenas essenciais'), findsOneWidget);
    // Detalhes começam recolhidos.
    expect(find.text('Ver detalhes'), findsOneWidget);
    expect(find.textContaining('Estritamente necessários'), findsNothing);
  });

  testWidgets('"Ver detalhes" expande as categorias', (tester) async {
    final service = await makeService();
    await tester.pumpWidget(gate(service));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ver detalhes'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Estritamente necessários', findRichText: true),
      findsOneWidget,
    );
    expect(
      find.textContaining('Relatórios de erro', findRichText: true),
      findsOneWidget,
    );
    expect(find.textContaining('Sentry', findRichText: true), findsOneWidget);
    expect(find.text('Ocultar detalhes'), findsOneWidget);
  });

  testWidgets('"Aceitar todos" grava a decisão e fecha o banner', (
    tester,
  ) async {
    final service = await makeService();
    await tester.pumpWidget(gate(service));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Aceitar todos'));
    await tester.pumpAndSettle();

    expect(service.decision, CookieConsent.accepted);
    expect(find.text('Cookies e armazenamento local'), findsNothing);
    expect(find.text('Conteúdo por baixo'), findsOneWidget);
  });

  testWidgets('"Apenas essenciais" grava a recusa e fecha o banner', (
    tester,
  ) async {
    final service = await makeService();
    await tester.pumpWidget(gate(service));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Apenas essenciais'));
    await tester.pumpAndSettle();

    expect(service.decision, CookieConsent.essentialOnly);
    expect(find.text('Cookies e armazenamento local'), findsNothing);
  });

  testWidgets('não reaparece com decisão persistida de sessão anterior', (
    tester,
  ) async {
    final service = await makeService(
      persisted: {'cookie_consent_v1': 'accepted'},
    );
    await tester.pumpWidget(gate(service));
    await tester.pumpAndSettle();

    expect(find.text('Cookies e armazenamento local'), findsNothing);
  });

  testWidgets('enabled=false nunca monta o banner (nativo)', (tester) async {
    final service = await makeService();
    await tester.pumpWidget(gate(service, enabled: false));
    await tester.pumpAndSettle();

    expect(find.text('Cookies e armazenamento local'), findsNothing);
  });

  testWidgets('decisão em uma árvore fecha o banner em outra (singleton)', (
    tester,
  ) async {
    // Simula a jornada real: banner no boot (gate A) e no diário (gate B),
    // ambos observando o mesmo serviço — decidir em um fecha nos dois.
    SharedPreferences.setMockInitialValues(const {});
    final service = CookieConsentService();
    await service.load();

    await tester.pumpWidget(
      MaterialApp(
        home: CookieConsentGate(
          service: service,
          child: const Scaffold(body: Text('Tela A')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Cookies e armazenamento local'), findsOneWidget);

    await tester.tap(find.text('Aceitar todos'));
    await tester.pumpAndSettle();

    // Mesma árvore: banner sumiu…
    expect(find.text('Cookies e armazenamento local'), findsNothing);

    // …e uma nova árvore com o MESMO serviço também não mostra.
    await tester.pumpWidget(
      MaterialApp(
        home: CookieConsentGate(
          service: service,
          child: const Scaffold(body: Text('Tela B')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Cookies e armazenamento local'), findsNothing);
  });
}
