/// Regressão do design audit multiplataforma (bug visto no mobile web):
///
/// 1. O painel "Hoje" usava `SliverGrid` com `childAspectRatio: 4.0` — no
///    mobile (1 coluna, ~350px úteis) o card de dose pendente recebia
///    ~87px para ~164px de conteúdo e os botões Tomar/Pular empilhados
///    transbordavam a borda inferior do card (RenderFlex overflow pintado
///    sobre o card seguinte). Correção: desktop (>=900px) usa grade de 2
///    colunas com `mainAxisExtent` fixo; mobile usa lista de altura
///    natural.
///
/// 2. `StatCard` em telas estreitas (<380px) espremia labels como
///    "consultas no dia" cortando no meio da palavra. O modo compacto
///    precisa funcionar DENTRO de `IntrinsicHeight` (estatísticas de
///    Consultas) — motivo pelo qual a decisão usa `MediaQuery` e não
///    `LayoutBuilder`.
///
/// 3. A Row da data do card de Consulta estourava 39px em telas de 320px
///    (texto "10/12/2026 às 10:30" sem Expanded).
library;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'package:remedios_app_flutter/core/design/stat_card.dart';
import 'package:remedios_app_flutter/models/consultation.dart';
import 'package:remedios_app_flutter/models/doctor.dart';
import 'package:remedios_app_flutter/models/treatment.dart';
import 'package:remedios_app_flutter/providers/consultation_provider.dart';
import 'package:remedios_app_flutter/providers/doctor_provider.dart';
import 'package:remedios_app_flutter/providers/therapy_provider.dart';
import 'package:remedios_app_flutter/screens/consultations_screen.dart';
import 'package:remedios_app_flutter/screens/today_screen.dart';
import 'package:remedios_app_flutter/services/database_service.dart';

import '../database_setup.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Inicializações com I/O real ficam FORA do corpo de testWidgets (o
  // SQLite não completa dentro da zona fake do binding — padrão dos
  // testes de telas).
  late TherapyProvider therapy;
  late ConsultationProvider consultations;
  late DoctorProvider doctors;

  setUp(() async {
    await initializeDateFormatting('pt_BR');
    await setupTestDatabase();
    therapy = TherapyProvider();
    consultations = ConsultationProvider();
    doctors = DoctorProvider();
    await therapy.initialize();
    await consultations.initialize();
    await doctors.initialize();
  });

  tearDown(() async {
    await DatabaseService.instance.close();
  });

  Treatment dipironaDeHoje() {
    final now = DateTime.now();
    return Treatment(
      id: 't-dose-layout',
      name: 'DIPIRONA',
      dosage: '500mg',
      presentation: 'comprimido',
      instructions: '',
      startDate: DateTime(now.year, now.month, now.day),
      endDate: null,
      frequency: TreatmentFrequency.daily,
      doseTimes: const [DoseTime(hour: 8, minute: 0)],
      stock: null,
      refillThreshold: null,
    );
  }

  Future<void> pumpToday(WidgetTester tester) async {
    await tester.runAsync(() => therapy.addTreatment(dipironaDeHoje()));
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<TherapyProvider>.value(value: therapy),
          ChangeNotifierProvider<ConsultationProvider>.value(
            value: consultations,
          ),
          ChangeNotifierProvider<DoctorProvider>.value(value: doctors),
        ],
        child: const MaterialApp(home: Scaffold(body: TodayScreen())),
      ),
    );
    await tester.pumpAndSettle();
  }

  void assertPularDentroDoCard(WidgetTester tester) {
    expect(tester.takeException(), isNull,
        reason: 'nenhum RenderFlex overflow pode ocorrer no painel Hoje');

    // O botão Pular (e seu rótulo) deve caber inteiro dentro do card —
    // antes da correção ele era pintado fora da borda inferior.
    final cardRect = tester.getRect(find.byType(Card).first);
    final pularRect = tester.getRect(find.byTooltip('Pular'));
    expect(
      pularRect.bottom,
      lessThanOrEqualTo(cardRect.bottom),
      reason: 'botão Pular deve ficar dentro da borda do card de dose',
    );
    expect(
      pularRect.top,
      greaterThanOrEqualTo(cardRect.top),
      reason: 'botão Pular deve começar dentro do card de dose',
    );
  }

  testWidgets(
    'mobile (390px): card de dose pendente contém os botões Tomar/Pular sem overflow',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.binding.setSurfaceSize(null);
      });

      await pumpToday(tester);
      assertPularDentroDoCard(tester);
    },
  );

  testWidgets(
    'desktop (1440px): grade de 2 colunas com altura que contém os botões',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await pumpToday(tester);
      assertPularDentroDoCard(tester);

      // Na largura larga a grade de 2 colunas permanece (ritmo do painel).
      final grid = find.descendant(
        of: find.byType(CustomScrollView),
        matching: find.byType(SliverGrid),
      );
      expect(grid, findsOneWidget);
    },
  );

  testWidgets(
    'tela estreita (320px): StatCard compacto dentro de IntrinsicHeight não quebra layout',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      // Estatísticas só aparecem com consultas cadastradas (FK para doctors).
      // Datas RELATIVAS ao agora: duas consultas em dias passados
      // (2 e 5 dias atrás) mantêm pastCount == 2 — o label do StatCard é
      // plural ("consultas no histórico") hoje e daqui a anos. A versão
      // anterior semeava DateTime(2026, 12, 10) fixo e só passava no dia
      // 10/12/2026: a exclusão de "mesmo dia" em pastConsultations fazia
      // pastCount == 0 (plural) naquele dia, e 1 (singular, quebrando a
      // expectativa) em qualquer execução posterior — teste-bomba-relógio
      // descoberto na avaliação de 25/12/2026.
      final now = DateTime.now();
      await tester.runAsync(() async {
        await doctors.saveDoctor(
          const Doctor(
            id: 'd1',
            name: 'Dra. Ana Ribeiro',
            specialty: 'Cardiologia',
          ),
        );
        await consultations.saveConsultation(
          Consultation.create(
            doctorId: 'd1',
            date: DateTime(
              now.year,
              now.month,
              now.day,
            ).subtract(const Duration(days: 2)),
            title: 'Cardiologia',
          ),
        );
        await consultations.saveConsultation(
          Consultation.create(
            doctorId: 'd1',
            date: DateTime(
              now.year,
              now.month,
              now.day,
            ).subtract(const Duration(days: 5)),
            title: 'Retorno',
          ),
        );
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ConsultationProvider>.value(
              value: consultations,
            ),
            ChangeNotifierProvider<DoctorProvider>.value(value: doctors),
          ],
          child: const MaterialApp(
            home: Scaffold(body: ConsultationsScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(StatCard), findsNWidgets(2));
      expect(find.text('consultas no histórico'), findsOneWidget);
    },
  );
}
