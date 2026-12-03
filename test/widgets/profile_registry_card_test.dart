import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:remedios_app_flutter/screens/profile/widgets/profile_registry_card.dart';
import 'package:remedios_app_flutter/screens/registry_open.dart';
import 'package:remedios_app_flutter/services/recent_registries_service.dart';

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

  testWidgets('card segue a ordem de uso recente e reage a aberturas', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    RecentRegistriesService.resetForTesting();
    final service = RecentRegistriesService.instance;
    // Progresso aberto em outra superfície: vem para o topo.
    await service.record(RegistryPage.progress);

    await tester.pumpWidget(
      MaterialApp(
        home: MainShellScope(
          openRegistry: (page) {},
          child: const Scaffold(body: ProfileRegistryCard()),
        ),
      ),
    );

    String? firstTileLabel() {
      final title = tester.widget<ListTile>(find.byType(ListTile).first).title;
      return title is Text ? title.data : null;
    }

    expect(firstTileLabel(), 'Progresso');

    // Nova abertura por outra superfície: o card reordena sozinho
    // (ListenableBuilder no serviço) — sem reconstruir a tela pai.
    await service.record(RegistryPage.healthPlans);
    await tester.pump();

    expect(firstTileLabel(), 'Planos e convênios');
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
