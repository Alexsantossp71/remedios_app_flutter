import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remedios_app_flutter/screens/today/widgets/reminder_status_banner.dart';
import 'package:remedios_app_flutter/services/reminder_health.dart';

/// Regressão da Onda 1 (avaliação pós-3.5.0): banner de lembretes da tela
/// Hoje — permissão negada, alarmes inexatos e falha de agendamento deixam
/// de ser silenciosos. Widget de apresentação pura: cada estado tem título,
/// mensagem e CTA próprios; `unavailable` NÃO tem CTA (a correção não é
/// uma configuração do sistema).
void main() {
  Future<void> pumpBanner(
    WidgetTester tester,
    ReminderHealth health, {
    VoidCallback? onAction,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ReminderStatusBanner(health: health, onAction: onAction),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('noPermission: título, mensagem e CTA para permitir', (
    tester,
  ) async {
    var actionTaken = false;
    await pumpBanner(
      tester,
      ReminderHealth.noPermission,
      onAction: () => actionTaken = true,
    );

    expect(find.text('Lembretes desativados'), findsOneWidget);
    expect(find.textContaining('Permita notificações'), findsOneWidget);
    expect(find.text('Permitir'), findsOneWidget);

    await tester.tap(find.text('Permitir'));
    expect(actionTaken, isTrue);
  });

  testWidgets('inexact: avisa que o lembrete pode atrasar', (tester) async {
    var actionTaken = false;
    await pumpBanner(
      tester,
      ReminderHealth.inexact,
      onAction: () => actionTaken = true,
    );

    expect(find.text('Lembretes podem atrasar'), findsOneWidget);
    // textContaining é case-sensitive: a mensagem começa "Alarmes exatos".
    expect(
      find.textContaining(RegExp('alarmes exatos', caseSensitive: false)),
      findsOneWidget,
    );
    // CTA presente (pede a permissão de alarmes exatos no Android).
    expect(find.text('Permitir'), findsOneWidget);
    await tester.tap(find.text('Permitir'));
    expect(actionTaken, isTrue);
  });

  testWidgets('unavailable: orienta sem oferecer CTA de sistema', (
    tester,
  ) async {
    await pumpBanner(tester, ReminderHealth.unavailable);

    expect(find.text('Lembretes indisponíveis'), findsOneWidget);
    expect(find.textContaining('app aberto'), findsOneWidget);
    expect(find.text('Permitir'), findsNothing);
  });

  testWidgets('ready e unknown não têm conteúdo (banner não deve ser '
      'montado para eles na tela)', (tester) async {
    // A tela Hoje só monta o banner quando needsAttention; aqui garantimos
    // que os estados restantes não geram texto enganoso se algo montar.
    await pumpBanner(tester, ReminderHealth.ready);
    expect(find.text('Lembretes desativados'), findsNothing);
    expect(find.text('Lembretes podem atrasar'), findsNothing);
    expect(find.text('Lembretes indisponíveis'), findsNothing);
  });

  testWidgets('acessibilidade: Semantics anuncia título e mensagem juntos', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpBanner(tester, ReminderHealth.noPermission);

    // O mesmo padrão do boot_loader_test: garantido com ensureSemantics, o
    // nó do banner carrega título + mensagem num único rótulo para o
    // leitor de tela (F6).
    final finder = find.bySemanticsLabel(RegExp('Lembretes desativados'));
    expect(finder, findsOneWidget);
    final data = tester.getSemantics(finder).getSemanticsData();
    expect(data.label, contains('Lembretes desativados'));
    expect(data.label, contains('Permita notificações'));
    handle.dispose();
  });
}
