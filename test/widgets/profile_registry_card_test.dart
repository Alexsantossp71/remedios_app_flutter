import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:remedios_app_flutter/screens/profile/widgets/profile_registry_card.dart';
import 'package:remedios_app_flutter/screens/registry_open.dart';

/// Contrato dual de `openRegistryScreen` pelo card "Meus cadastros":
/// com MainShellScope (desktop) o atalho abre DENTRO do shell; sem escopo
/// (mobile) empurra a rota de página inteira.
void main() {
  testWidgets('com escopo (desktop): card abre dentro do shell', (
    tester,
  ) async {
    RegistryPage? opened;
    await tester.pumpWidget(
      MaterialApp(
        home: MainShellScope(
          openRegistry: (page) => opened = page,
          child: Scaffold(body: ProfileRegistryCard()),
        ),
      ),
    );

    await tester.tap(find.text('Planos e convênios'));
    expect(opened, RegistryPage.healthPlans);
  });

  testWidgets('sem escopo (mobile): card empurra a rota cheia', (tester) async {
    final pushed = <Route<dynamic>>[];
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [_PushSpy(pushed)],
        home: const Scaffold(body: ProfileRegistryCard()),
      ),
    );

    await tester.tap(find.text('Médicos'));
    expect(pushed, isNotEmpty);
  });

  testWidgets('card tem ordem FIXA: nenhuma abertura troca posições', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MainShellScope(
          openRegistry: (page) {},
          child: const Scaffold(body: ProfileRegistryCard()),
        ),
      ),
    );

    List<String> tileLabels() => [
      for (final tile in tester.widgetList<ListTile>(find.byType(ListTile)))
        (tile.title as Text).data!,
    ];

    // Ordem canônica do enum, sempre — a mesma da barra lateral.
    expect(tileLabels(), [
      'Médicos',
      'Exames',
      'Resultados de laboratório',
      'Planos e convênios',
      'Progresso',
    ]);

    // Abrir um registro (por qualquer superfície) não muda a ordem do
    // card: o menu é estável por decisão do usuário.
    MainShellScope.maybeOf(
      tester.element(find.byType(ProfileRegistryCard)),
    )!.openRegistry(RegistryPage.progress);

    expect(tileLabels(), [
      'Médicos',
      'Exames',
      'Resultados de laboratório',
      'Planos e convênios',
      'Progresso',
    ]);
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
