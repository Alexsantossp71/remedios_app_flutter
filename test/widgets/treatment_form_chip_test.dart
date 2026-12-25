import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:remedios_app_flutter/widgets/treatment_form_dialog.dart';

void main() {
  /// Meio-dia — o cenário da avaliação de 25/12/2026: tratamento iniciado
  /// às 12h não pode nascer com 1ª dose às 08h retroativas.
  DateTime atNoon() => DateTime(2026, 12, 25, 12, 0);

  Widget buildSubject({DateTime Function()? nowProvider}) {
    return MaterialApp(
      home: Scaffold(
        body: TreatmentFormDialog(nowProvider: nowProvider ?? atNoon),
      ),
    );
  }

  /// V4 em passos: os horários vivem no passo 2. Preenche o nome (obriga-
  /// tório) e avança com "Continuar".
  Future<void> openStep2(WidgetTester tester) async {
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Buscar medicamento'),
      'Remédio ZZ',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
  }

  testWidgets('renders interval and routine preset chips', (tester) async {
    await tester.pumpWidget(buildSubject());
    await tester.pumpAndSettle();
    await openStep2(tester);

    expect(find.widgetWithText(ActionChip, 'A cada 8h'), findsOneWidget);
    expect(find.widgetWithText(ActionChip, 'A cada 12h'), findsOneWidget);
    expect(find.widgetWithText(ActionChip, 'Café 08:00'), findsOneWidget);
    expect(find.widgetWithText(ActionChip, 'Almoço 12:00'), findsOneWidget);
    expect(find.widgetWithText(ActionChip, 'Janta 19:00'), findsOneWidget);
    expect(find.widgetWithText(ActionChip, 'Dormir 22:00'), findsOneWidget);
  });

  testWidgets('tapping the lunch preset adds 12:00 to the dose-time list', (
    tester,
  ) async {
    await tester.pumpWidget(
      buildSubject(nowProvider: () => DateTime(2026, 12, 25, 9, 30)),
    );
    await tester.pumpAndSettle();
    await openStep2(tester);

    // Tratamento iniciado às 09:30: o almoço não está pré-marcado.
    expect(find.widgetWithText(Chip, '12:00'), findsNothing);

    await tester.tap(find.widgetWithText(ActionChip, 'Almoço 12:00'));
    await tester.pump();

    expect(find.widgetWithText(Chip, '12:00'), findsOneWidget);
  });

  testWidgets('tapping a routine preset twice toggles the time off', (
    tester,
  ) async {
    await tester.pumpWidget(
      buildSubject(nowProvider: () => DateTime(2026, 12, 25, 9, 30)),
    );
    await tester.pumpAndSettle();
    await openStep2(tester);

    await tester.tap(find.widgetWithText(ActionChip, 'Almoço 12:00'));
    await tester.pump();
    expect(find.widgetWithText(Chip, '12:00'), findsOneWidget);

    await tester.tap(find.widgetWithText(ActionChip, 'Almoço 12:00'));
    await tester.pump();
    expect(find.widgetWithText(Chip, '12:00'), findsNothing);
  });

  testWidgets('tapping a routine preset for the pre-added time removes it', (
    tester,
  ) async {
    await tester.pumpWidget(buildSubject());
    await tester.pumpAndSettle();
    await openStep2(tester);

    // Início ao meio-dia: 12:00 está pré-adicionado — o toggle remove em
    // vez de duplicar.
    expect(find.widgetWithText(Chip, '12:00'), findsOneWidget);
    await tester.tap(find.widgetWithText(ActionChip, 'Almoço 12:00'));
    await tester.pump();
    expect(find.widgetWithText(Chip, '12:00'), findsNothing);
  });

  testWidgets('added times stay sorted in the dose-time list', (tester) async {
    await tester.pumpWidget(
      buildSubject(nowProvider: () => DateTime(2026, 12, 25, 9, 30)),
    );
    await tester.pumpAndSettle();
    await openStep2(tester);

    await tester.tap(find.widgetWithText(ActionChip, 'Janta 19:00'));
    await tester.pump();
    await tester.tap(find.widgetWithText(ActionChip, 'Almoço 12:00'));
    await tester.pump();

    final order = tester
        .widgetList<Chip>(find.byType(Chip))
        .map((chip) => (chip.label as Text).data)
        .toList();
    expect(order, ['09:30', '12:00', '19:00']);
  });

  testWidgets('shows a preview of the upcoming doses', (tester) async {
    await tester.pumpWidget(buildSubject());
    await tester.pumpAndSettle();
    await openStep2(tester);

    // Novo tratamento ancorado no agora (12:00): a prévia existe e usa o
    // rótulo.
    expect(find.textContaining('Próximas doses:'), findsOneWidget);
  });
}
