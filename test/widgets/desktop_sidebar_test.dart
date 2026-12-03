import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:remedios_app_flutter/core/theme/app_theme.dart';
import 'package:remedios_app_flutter/providers/consultation_provider.dart';
import 'package:remedios_app_flutter/providers/doctor_provider.dart';
import 'package:remedios_app_flutter/providers/exam_provider.dart';
import 'package:remedios_app_flutter/providers/health_plan_provider.dart';
import 'package:remedios_app_flutter/providers/lab_result_provider.dart';
import 'package:remedios_app_flutter/providers/therapy_provider.dart';
import 'package:remedios_app_flutter/providers/user_profile_provider.dart';
import 'package:remedios_app_flutter/screens/main_shell.dart';
import 'package:remedios_app_flutter/screens/treatments_screen.dart';
import 'package:remedios_app_flutter/services/database_key/vault_lock.dart';
import 'package:remedios_app_flutter/services/database_service.dart';
import 'package:remedios_app_flutter/services/recent_registries_service.dart';

import '../database_setup.dart';

/// Barra lateral do desktop (>= 900px): abas principais e atalhos de
/// Registros na mesma disposição (sem cabeçalhos de seção, sem chevron).
/// Os Registros abrem DENTRO do shell (a lateral permanece visível, como
/// nas abas) — inclusive pelo card "Meus cadastros" do Perfil. No mobile
/// seguem como rota de página inteira.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TherapyProvider therapy;
  late DoctorProvider doctors;
  late ConsultationProvider consultations;
  late HealthPlanProvider plans;
  late ExamProvider exams;
  late LabResultProvider labs;
  late UserProfileProvider profile;

  setUp(() async {
    await initializeDateFormatting('pt_BR');
    SharedPreferences.setMockInitialValues({});
    RecentRegistriesService.resetForTesting();
    await setupTestDatabase();
    therapy = TherapyProvider();
    doctors = DoctorProvider();
    consultations = ConsultationProvider();
    plans = HealthPlanProvider();
    exams = ExamProvider();
    labs = LabResultProvider();
    profile = UserProfileProvider();
    await therapy.initialize();
    await doctors.initialize();
    await consultations.initialize();
    await plans.initialize();
    await exams.initialize();
    await labs.initialize();
    await profile.initialize();
  });

  tearDown(() async {
    await DatabaseService.instance.close();
  });

  // Bounded pump: a aba Hoje agenda timers recorrentes — pumpAndSettle
  // não terminaria nunca sob o relógio falso dos testes.
  Future<void> pump(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> pumpShellWide(WidgetTester tester, {double height = 800}) async {
    tester.view.physicalSize = Size(1000, height);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<TherapyProvider>.value(value: therapy),
          ChangeNotifierProvider<DoctorProvider>.value(value: doctors),
          ChangeNotifierProvider<ConsultationProvider>.value(
            value: consultations,
          ),
          ChangeNotifierProvider<HealthPlanProvider>.value(value: plans),
          ChangeNotifierProvider<ExamProvider>.value(value: exams),
          ChangeNotifierProvider<LabResultProvider>.value(value: labs),
          ChangeNotifierProvider<UserProfileProvider>.value(value: profile),
        ],
        child: MaterialApp(theme: AppTheme.light(), home: const MainShell()),
      ),
    );
    await pump(tester);
  }

  testWidgets('barra lateral mostra as abas e os 5 atalhos de registros', (
    tester,
  ) async {
    await pumpShellWide(tester);

    // Sem rail — foi substituído pela barra lateral.
    expect(find.byType(NavigationRail), findsNothing);

    // Sem cabeçalhos de seção (removidos por pedido do usuário).
    expect(find.text('NAVEGAÇÃO'), findsNothing);
    expect(find.text('REGISTROS'), findsNothing);

    // Abas principais + Perfil fixado no rodapé da lateral.
    expect(find.text('Hoje'), findsOneWidget);
    expect(find.text('Tratamentos'), findsOneWidget);
    expect(find.text('Consultas'), findsOneWidget);
    expect(find.text('Perfil'), findsOneWidget);

    // Os 5 registros da lateral (mesmos do card "Meus cadastros").
    expect(find.text('Médicos'), findsOneWidget);
    expect(find.text('Exames'), findsOneWidget);
    expect(find.text('Resultados de laboratório'), findsOneWidget);
    expect(find.text('Planos e convênios'), findsOneWidget);
    expect(find.text('Progresso'), findsOneWidget);

    // Nenhum item tem chevron (">") ao lado.
    expect(find.byIcon(Icons.chevron_right), findsNothing);
  });

  testWidgets('atalho Médicos abre a tela dentro do shell (lateral fica)', (
    tester,
  ) async {
    await pumpShellWide(tester);

    await tester.tap(find.text('Médicos'));
    await pump(tester);
    await pump(tester);

    // Tela de médicos renderizada NO espaço de conteúdo (AppBar própria).
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Seus médicos'),
      ),
      findsOneWidget,
    );

    // Barra lateral continua na tela — mesmo comportamento das abas.
    expect(find.text('Planos e convênios'), findsOneWidget);

    // Não é rota empurrada: nada de botão de voltar.
    expect(find.byType(BackButton), findsNothing);

    // Item selecionado ganha a pill da lateral (fundo preenchido), como
    // nas abas; os outros atalhos continuam transparentes.
    Color bgOf(String label) => tester
        .widget<Material>(
          find
              .ancestor(of: find.text(label), matching: find.byType(Material))
              .first,
        )
        .color!;
    expect(bgOf('Médicos'), isNot(Colors.transparent));
    expect(bgOf('Exames'), Colors.transparent);

    // Voltar para uma aba fecha o registro aberto — é o "voltar" natural.
    await tester.tap(find.text('Tratamentos'));
    await pump(tester);
    await pump(tester);
    expect(find.byType(TreatmentsScreen), findsOneWidget);
    expect(find.text('Seus médicos'), findsNothing);
  });

  testWidgets('atalho Progresso abre a tela de progresso', (tester) async {
    await pumpShellWide(tester);

    await tester.tap(find.text('Progresso'));
    await pump(tester);
    await pump(tester);

    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Progresso'),
      ),
      findsOneWidget,
    );
    // Padrão desktop: a lateral segue na tela com o registro aberto.
    expect(find.text('Médicos'), findsOneWidget);
  });

  testWidgets('card "Meus cadastros" do Perfil também abre dentro do shell', (
    tester,
  ) async {
    // Viewport alto: o ListView do Perfil é lazy e o card "Meus cadastros"
    // fica abaixo da dobra em 800px — com 2400px ele é construído direto,
    // sem depender de drags (instáveis no ambiente de teste).
    await pumpShellWide(tester, height: 2400);

    await tester.tap(find.text('Perfil'));
    await pump(tester);
    await pump(tester);

    // Atalho do card (ListTile) — não o item da barra lateral.
    final cardItem = find.descendant(
      of: find.byType(ListTile),
      matching: find.text('Médicos'),
    );
    expect(cardItem, findsOneWidget);
    await tester.ensureVisible(cardItem);
    await pump(tester);
    await tester.tap(cardItem);
    await pump(tester);
    await pump(tester);

    // Mesmo caminho das abas: conteúdo no shell, lateral intacta.
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Seus médicos'),
      ),
      findsOneWidget,
    );
    expect(find.text('Planos e convênios'), findsOneWidget);
    expect(find.byType(BackButton), findsNothing);
  });

  testWidgets('aba Perfil continua trocando o conteúdo pela lateral', (
    tester,
  ) async {
    await pumpShellWide(tester);

    await tester.tap(find.text('Perfil'));
    await pump(tester);
    await pump(tester);

    // Conteúdo da aba Perfil renderizado no shell.
    expect(find.text('Salvar perfil'), findsOneWidget);
    // A seleção da lateral trocou (pill no item Perfil).
    final perfilItem = find.ancestor(
      of: find.text('Perfil'),
      matching: find.byType(Semantics),
    );
    expect(perfilItem, findsWidgets);
  });

  double topOf(WidgetTester tester, String label) =>
      tester.getTopLeft(find.text(label)).dy;

  testWidgets('atalho aberto sobe no grupo de Registros e a ordem persiste', (
    tester,
  ) async {
    await pumpShellWide(tester);

    // Ordem canônica inicial: Médicos antes de Progresso.
    expect(topOf(tester, 'Médicos'), lessThan(topOf(tester, 'Progresso')));

    // Abre Progresso pela lateral…
    await tester.tap(find.text('Progresso'));
    await pump(tester);
    await pump(tester);
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Progresso'),
      ),
      findsOneWidget,
    );

    // …e volta a uma aba (o "voltar" natural). Na lateral, Progresso
    // subiu para o topo do grupo de Registros.
    await tester.tap(find.text('Tratamentos'));
    await pump(tester);
    await pump(tester);
    expect(topOf(tester, 'Progresso'), lessThan(topOf(tester, 'Médicos')));

    // Nova sessão (nova árvore, mesmo storage): a ordem persistida chega
    // pelo load e o topo continua.
    await pumpShellWide(tester);
    await pump(tester);
    await pump(tester);
    expect(topOf(tester, 'Progresso'), lessThan(topOf(tester, 'Médicos')));
    expect(topOf(tester, 'Progresso'), lessThan(topOf(tester, 'Exames')));
  });

  testWidgets('item "Bloquear cofre" não aparece fora do web', (tester) async {
    await pumpShellWide(tester);

    // VM não é web — e o cofre do SO não tem sessão a bloquear.
    expect(find.text('Bloquear cofre'), findsNothing);
  });

  testWidgets('"Bloquear cofre": diálogo confirma e cancelar mantém o shell', (
    tester,
  ) async {
    VaultLock.availableOverride = true;
    addTearDown(() => VaultLock.availableOverride = null);

    await pumpShellWide(tester);
    expect(find.text('Bloquear cofre'), findsOneWidget);

    await tester.tap(find.text('Bloquear cofre'));
    await pump(tester);

    expect(find.text('Bloquear o cofre?'), findsOneWidget);

    // Cancelar: nada acontece — o shell segue de pé.
    await tester.tap(find.text('Cancelar'));
    await pump(tester);
    expect(find.text('Bloquear o cofre?'), findsNothing);
    expect(find.text('Hoje'), findsOneWidget);
  });
}
