import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:remedios_app_flutter/core/legal/terms_of_use.dart';
import 'package:remedios_app_flutter/screens/terms_screen.dart';

/// Tela de leitura dos Termos de Uso: documento completo e legível, com as
/// cláusulas críticas de um app de saúde sempre presentes (aviso de saúde,
/// IA auxiliar, LGPD, arrependimento CDC art. 49).
///
/// O ListView é lazy: asserts de conteúdo longe da viewport usam os dados
/// de [kTermsOfUse] (fonte única renderizada pela tela) em vez de finders.
void main() {
  testWidgets('termos: cabeçalho, versão e primeira seção renderizam', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: TermsScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Termos de Uso'), findsWidgets); // AppBar + título
    expect(find.textContaining(kTermsUpdated), findsOneWidget);
    expect(find.text('1. Sobre o aplicativo e aceitação'), findsOneWidget);
  });

  testWidgets('termos: seções de saúde e fim do documento são roláveis', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: TermsScreen()));
    await tester.pumpAndSettle();

    // Seção 2 — cláusulas críticas de um app de saúde.
    await tester.scrollUntilVisible(
      find.text('2. Aviso de saúde — leia com atenção'),
      500,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('NÃO é um dispositivo médico'), findsOneWidget);
    expect(find.textContaining('192 (SAMU)'), findsOneWidget);

    // Fim do documento.
    await tester.scrollUntilVisible(
      find.text('12. Legislação e foro'),
      500,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('12. Legislação e foro'), findsOneWidget);
    expect(find.textContaining('art. 101, I, do CDC'), findsOneWidget);
  });

  testWidgets('termos: documento tem 12 seções completas e cláusulas legais', (
    tester,
  ) async {
    // Contrato estrutural da fonte única — nenhum parágrafo "em branco".
    expect(kTermsOfUse.length, 12);
    for (final section in kTermsOfUse) {
      expect(section.heading, isNotEmpty);
      expect(section.paragraphs, isNotEmpty);
      for (final paragraph in section.paragraphs) {
        expect(paragraph.trim(), isNotEmpty, reason: section.heading);
      }
    }

    // Cláusulas legais mínimas para venda (CDC/LGPD) presentes no texto.
    final allText = kTermsOfUse
        .expand((section) => section.paragraphs)
        .join(' ');
    expect(allText, contains('art. 7º')); // base legal do consentimento (LGPD)
    expect(allText, contains('art. 18')); // direitos do titular (LGPD)
    expect(allText, contains('13.709/2018')); // LGPD
    expect(allText, contains('art. 49 do CDC')); // arrependimento
    expect(allText, contains('art. 51 do CDC')); // cláusulas nulas
    expect(allText, contains('art. 101, I, do CDC')); // foro do consumidor
    expect(allText, contains('8.078/1990')); // CDC
    expect(allText, contains('12.965/2014')); // Marco Civil da Internet
    expect(allText, contains('NÃO é um dispositivo médico')); // aviso de saúde
    expect(allText, contains('192 (SAMU)'));
  });

  testWidgets('termos: sem onEnterApp não há CTA (navegação interna)', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: TermsScreen()));
    await tester.pumpAndSettle();

    // Aberta pelo Perfil/landing: a seta de voltar basta — sem "Abrir o app".
    expect(find.text('Abrir o app'), findsNothing);
  });

  testWidgets('termos: rota pública #/termos exibe CTA que dispara onEnterApp',
      (tester) async {
    var entered = false;
    await tester.pumpWidget(
      MaterialApp(
        home: TermsScreen(onEnterApp: () => entered = true),
      ),
    );
    await tester.pumpAndSettle();

    // Rota pública: o visitante que chegou só para ler pode seguir ao app.
    expect(find.text('Abrir o app'), findsOneWidget);
    await tester.tap(find.text('Abrir o app'));
    await tester.pumpAndSettle();
    expect(entered, isTrue);
  });
}
