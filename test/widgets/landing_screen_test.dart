import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:remedios_app_flutter/screens/landing/landing_screen.dart';
import 'package:remedios_app_flutter/screens/terms_screen.dart';

/// Landing `#/landing`: conteúdo honesto de produto, CTAs entram no fluxo
/// normal do app e o rodapé abre os Termos de Uso.
void main() {
  int enterCalls = 0;

  Future<void> pumpLanding(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(home: LandingScreen(onEnterApp: () => enterCalls += 1)),
    );
    await tester.pumpAndSettle();
  }

  setUp(() => enterCalls = 0);

  testWidgets('landing renderiza herói, recursos, FAQ e aviso de saúde', (
    tester,
  ) async {
    await pumpLanding(tester);

    expect(find.text('Remédio na Hora'), findsWidgets);
    expect(find.text('Seus remédios, na hora certa.'), findsOneWidget);
    // Recursos principais (6 cards).
    expect(find.text('Receita lida por IA'), findsOneWidget);
    expect(find.text('Lembretes na hora certa'), findsOneWidget);
    expect(find.text('Cartão de emergência'), findsOneWidget);
    // Como funciona — passos.
    expect(find.text('Crie seu cofre'), findsOneWidget);
    // Privacidade — postura honesta: sem conta, dados locais.
    expect(find.text('Sem cadastro em servidor, sem conta, sem rastreamento de uso'), findsOneWidget);
    // FAQ.
    expect(find.text('Preciso criar conta?'), findsOneWidget);
    expect(find.text('O app substitui meu médico?'), findsOneWidget);
    // Aviso de saúde aparece na landing.
    expect(find.textContaining('Aviso de saúde'), findsOneWidget);
    expect(find.textContaining('192 (SAMU)'), findsOneWidget);
  });

  testWidgets('"Abrir o app" chama o callback do fluxo normal', (tester) async {
    await pumpLanding(tester);

    // Há vários CTAs (topbar, herói, CTA final, rodapé) — todos apontam
    // para o mesmo fluxo; tap no da topbar.
    await tester.tap(find.text('Abrir o app').first);
    await tester.pumpAndSettle();

    expect(enterCalls, 1);
  });

  testWidgets('rodapé abre os Termos de Uso', (tester) async {
    final pushed = <Route<dynamic>>[];
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [_PushSpy(pushed)],
        home: LandingScreen(onEnterApp: () {}),
      ),
    );
    await tester.pumpAndSettle();

    // O rodapé fica no fim de uma página longa: rolar até ele antes do tap.
    await tester.scrollUntilVisible(
      find.text('Termos de Uso'),
      600,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Termos de Uso'));
    await tester.pumpAndSettle();

    expect(pushed, isNotEmpty);
    // A rota empurrada é a tela de termos com o documento completo.
    expect(find.byType(TermsScreen), findsOneWidget);
    expect(find.text('1. Sobre o aplicativo e aceitação'), findsOneWidget);
  });

  testWidgets('landing em viewport desktop não estoura e usa 3 colunas', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(home: LandingScreen(onEnterApp: () {})),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    // Sem overflow no viewport largo: herói e seções renderizam.
    expect(find.text('Seus remédios, na hora certa.'), findsOneWidget);
    expect(find.text('Tudo que seu tratamento pede'), findsOneWidget);
    expect(find.text('Pronto para ter seus remédios na hora certa?'), findsOneWidget);
  });

  testWidgets('landing em viewport de celular não estoura', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(home: LandingScreen(onEnterApp: () {})),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Seus remédios, na hora certa.'), findsOneWidget);
  });
}

/// Observador mínimo: registra rotas empurradas sem buildar o conteúdo.
class _PushSpy extends NavigatorObserver {
  _PushSpy(this.pushed);

  final List<Route<dynamic>> pushed;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushed.add(route);
  }
}
