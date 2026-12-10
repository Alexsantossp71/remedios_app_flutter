import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:remedios_app_flutter/screens/profile/widgets/profile_about_card.dart';
import 'package:remedios_app_flutter/screens/terms_screen.dart';

/// Card "Sobre o app" do perfil: único ponto de acesso aos Termos de Uso
/// dentro do app — o tap empurra a tela do documento completo.
void main() {
  testWidgets('card abre os Termos de Uso como rota cheia', (tester) async {
    final pushed = <Route<dynamic>>[];
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [_PushSpy(pushed)],
        home: const Scaffold(body: ProfileAboutCard()),
      ),
    );

    expect(find.text('Termos de Uso'), findsOneWidget);
    expect(find.text('Regras de uso, privacidade (LGPD) e aviso de saúde'), findsOneWidget);

    await tester.tap(find.text('Termos de Uso'));
    await tester.pumpAndSettle();

    expect(pushed, isNotEmpty);
    expect(find.byType(TermsScreen), findsOneWidget);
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
