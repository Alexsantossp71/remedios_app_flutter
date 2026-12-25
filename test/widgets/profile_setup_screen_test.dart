import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:remedios_app_flutter/models/emergency_contact.dart';
import 'package:remedios_app_flutter/models/user_profile.dart';
import 'package:remedios_app_flutter/screens/profile/profile_setup_screen.dart';

/// Botão por rótulo via predicado ButtonStyleButton.
///
/// Não dá para usar `find.widgetWithText(FilledButton, ...)`: como em
/// profile_consent_test.dart, `FilledButton.icon` cria um
/// `_FilledButtonWithIcon`, cujo `runtimeType` não é `FilledButton`.
Finder buttonWithLabel(String label) => find.ancestor(
  of: find.text(label),
  matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
);

/// Resultado entregue pelo convite: perfil (null = pulou) + contatos.
class SetupResult {
  const SetupResult(this.profile, this.contacts);
  final UserProfile? profile;
  final List<EmergencyContact> contacts;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await initializeDateFormatting('pt_BR');
  });

  Future<void> pumpScreen(
    WidgetTester tester, {
    required void Function(
      UserProfile? profile,
      List<EmergencyContact> contacts,
    )
    onFinish,
  }) async {
    // Viewport alto: os campos de baixo (peso/altura, consentimento) ficam
    // fora da primeira dobra — os testes de fluxo completo garantem
    // posições de tap dentro da área visível.
    tester.view.physicalSize = const Size(800, 3200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(home: ProfileSetupScreen(onFinish: onFinish)),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('mostra o convite com título, formulário e opções de saída', (
    tester,
  ) async {
    final results = <SetupResult>[];
    await pumpScreen(
      tester,
      onFinish: (profile, contacts) =>
          results.add(SetupResult(profile, contacts)),
    );

    expect(find.text('Quem vai usar o app?'), findsOneWidget);
    expect(find.text('Salvar e começar'), findsOneWidget);
    expect(find.text('Pular por agora'), findsOneWidget);
    // Formulário reutilizado da aba Perfil:
    expect(find.text('Nome'), findsOneWidget);
    expect(find.text('Alergias'), findsOneWidget);
    expect(find.text('Condições crônicas'), findsOneWidget);
    // Consentimento LGPD específico e destacado (art. 11).
    expect(find.textContaining('Autorizo o tratamento'), findsOneWidget);
    // Contatos de emergência são PEDIDOS no convite (pedido do usuário) —
    // mesmo slot do card de Perfil, entre Observações e o aviso.
    expect(find.text('Contatos de emergência'), findsOneWidget);
    expect(find.textContaining('Quem deve ser avisado'), findsOneWidget);
    expect(find.text('Adicionar contato'), findsOneWidget);
    // Nada é entregue sem interação do usuário.
    expect(results, isEmpty);
  });

  testWidgets('pular entrega null e lista vazia — nenhum dado é gravado', (
    tester,
  ) async {
    final results = <SetupResult>[];
    await pumpScreen(
      tester,
      onFinish: (profile, contacts) =>
          results.add(SetupResult(profile, contacts)),
    );

    // Mesmo com dados digitados, pular não entrega perfil nem contatos.
    await tester.enterText(find.byType(TextFormField).first, 'Maria');
    await tester.tap(find.text('Pular por agora'));
    await tester.pumpAndSettle();

    expect(results, hasLength(1));
    expect(results.single.profile, isNull);
    expect(results.single.contacts, isEmpty);
  });

  testWidgets('salvar sem consentimento é bloqueado e não entrega perfil', (
    tester,
  ) async {
    final results = <SetupResult>[];
    await pumpScreen(
      tester,
      onFinish: (profile, contacts) =>
          results.add(SetupResult(profile, contacts)),
    );

    await tester.enterText(find.byType(TextFormField).first, 'Maria');
    await tester.tap(buttonWithLabel('Salvar e começar'));
    await tester.pumpAndSettle();

    expect(results, isEmpty);
    expect(find.textContaining('Autorize o tratamento'), findsOneWidget);
  });

  testWidgets('validação impede salvar com peso fora da faixa', (tester) async {
    final results = <SetupResult>[];
    await pumpScreen(
      tester,
      onFinish: (profile, contacts) =>
          results.add(SetupResult(profile, contacts)),
    );

    await tester.enterText(find.byType(TextFormField).first, 'Maria');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Peso (kg)'),
      '9999',
    );
    await tester.tap(find.textContaining('Autorizo o tratamento'));
    await tester.pumpAndSettle();
    await tester.tap(buttonWithLabel('Salvar e começar'));
    await tester.pumpAndSettle();

    expect(results, isEmpty);
    expect(find.text('Peso deve estar entre 1 e 500 kg'), findsOneWidget);
    expect(
      find.textContaining('Verifique os campos destacados'),
      findsOneWidget,
    );
  });

  testWidgets('salvar entrega o perfil preenchido com consentimento', (
    tester,
  ) async {
    final results = <SetupResult>[];
    await pumpScreen(
      tester,
      onFinish: (profile, contacts) =>
          results.add(SetupResult(profile, contacts)),
    );

    await tester.enterText(find.byType(TextFormField).first, 'Maria Silva');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Peso (kg)'),
      '70,5',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Altura (m)'),
      '1,70',
    );
    await tester.tap(find.textContaining('Autorizo o tratamento'));
    await tester.pumpAndSettle();
    await tester.tap(buttonWithLabel('Salvar e começar'));
    await tester.pumpAndSettle();

    expect(results, hasLength(1));
    final profile = results.single.profile!;
    expect(profile.nome, 'Maria Silva');
    // parseNumber aceita vírgula como separador decimal.
    expect(profile.peso, 70.5);
    expect(profile.altura, 1.70);
    expect(profile.consentAt, isNotNull);
    expect(profile.createdAt, isNotEmpty);
    // Nenhum contato foi cadastrado — a lista entregue é vazia.
    expect(results.single.contacts, isEmpty);
  });

  testWidgets('pede contatos de emergência e entrega os cadastrados', (
    tester,
  ) async {
    final results = <SetupResult>[];
    await pumpScreen(
      tester,
      onFinish: (profile, contacts) =>
          results.add(SetupResult(profile, contacts)),
    );

    // O convite pede o cadastro explicitamente…
    expect(find.textContaining('Quem deve ser avisado'), findsOneWidget);

    // …e o dialog reutilizado da aba Perfil cadastra o contato.
    await tester.tap(find.text('Adicionar contato'));
    await tester.pumpAndSettle();
    expect(find.text('Adicionar contato'), findsExactly(2)); // botão + título

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nome *'),
      'João Silva',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Parentesco'),
      'Filho',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Telefone *'),
      '11912345678',
    );
    await tester.tap(buttonWithLabel('Adicionar'));
    await tester.pumpAndSettle();

    // Contato visível na lista do convite.
    expect(find.text('João Silva'), findsOneWidget);
    expect(find.textContaining('Filho'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'Maria Silva');
    await tester.tap(find.textContaining('Autorizo o tratamento'));
    await tester.pumpAndSettle();
    await tester.tap(buttonWithLabel('Salvar e começar'));
    await tester.pumpAndSettle();

    expect(results, hasLength(1));
    expect(results.single.profile?.nome, 'Maria Silva');
    final contact = results.single.contacts.single;
    expect(contact.nome, 'João Silva');
    expect(contact.parentesco, 'Filho');
    // O PhoneInputFormatter aplica a máscara brasileira.
    expect(contact.telefone, '(11) 91234-5678');
  });

  testWidgets(
    'botões abaixo da dobra existem na árvore de semântica em tela baixa (F3)',
    (tester) async {
      final results = <SetupResult>[];

      // Tela baixa comum (600px): com ListView lazy, "Salvar e começar" e
      // "Pular por agora" não eram montados — inacessíveis a tabulação e
      // leitores de tela até rolar por toque (achado F3 da avaliação de
      // 25/12/2026). Com SingleChildScrollView + Column, tudo é montado no
      // primeiro frame.
      tester.view.physicalSize = const Size(800, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final semantics = tester.ensureSemantics();

      await tester.pumpWidget(
        MaterialApp(
          home: ProfileSetupScreen(
            onFinish: (profile, contacts) =>
                results.add(SetupResult(profile, contacts)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Existentes SEM rolar: os nós de semântica existem desde o 1º frame —
      // o foco por tabulação alcança e o navegador rola até o nó.
      expect(find.text('Pular por agora'), findsOneWidget);
      expect(buttonWithLabel('Salvar e começar'), findsOneWidget);
      // O nó existe de fato na árvore de semântica (não só o widget).
      expect(tester.getSemantics(find.text('Pular por agora')), isNotNull);
      semantics.dispose();

      // Alcançável e funcional: rola até o botão e pula sem interação extra.
      await tester.ensureVisible(find.text('Pular por agora'));
      await tester.tap(find.text('Pular por agora'));
      await tester.pumpAndSettle();
      expect(results, hasLength(1));
      expect(results.single.profile, isNull);
      expect(results.single.contacts, isEmpty);
    },
  );

  testWidgets('contato pode ser removido antes de salvar', (tester) async {
    final results = <SetupResult>[];
    await pumpScreen(
      tester,
      onFinish: (profile, contacts) =>
          results.add(SetupResult(profile, contacts)),
    );

    await tester.tap(find.text('Adicionar contato'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nome *'),
      'João Silva',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Telefone *'),
      '11912345678',
    );
    await tester.tap(buttonWithLabel('Adicionar'));
    await tester.pumpAndSettle();
    expect(find.text('João Silva'), findsOneWidget);

    // Remoção volta ao estado vazio (mensagem do card).
    await tester.tap(find.byTooltip('Remover'));
    await tester.pumpAndSettle();
    expect(find.text('João Silva'), findsNothing);
    expect(find.textContaining('Nenhum contato cadastrado'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'Maria Silva');
    await tester.tap(find.textContaining('Autorizo o tratamento'));
    await tester.pumpAndSettle();
    await tester.tap(buttonWithLabel('Salvar e começar'));
    await tester.pumpAndSettle();

    expect(results, hasLength(1));
    expect(results.single.profile?.nome, 'Maria Silva');
    expect(results.single.contacts, isEmpty);
  });
}
