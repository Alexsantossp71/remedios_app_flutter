import 'package:material_ui/material_ui.dart';

import 'doctors_screen.dart';
import 'exams_screen.dart';
import 'health_plans_screen.dart';
import 'lab_results_screen.dart';
import 'progress_screen.dart';

/// Telas de Registros — Médicos, Exames, Resultados de laboratório, Planos
/// e convênios e Progresso — compartilhadas pela barra lateral do desktop
/// e pelo card "Meus cadastros" do Perfil, para que os dois caminhos abram
/// sempre a mesma tela com o mesmo ícone e rótulo.
///
/// Em telas largas elas abrem DENTRO do shell (a barra lateral permanece
/// visível, como nas abas); no mobile a mesma chamada empurra a rota de
/// página inteira — veja `openRegistryScreen`.
enum RegistryPage { doctors, exams, labResults, healthPlans, progress }

/// Ícone, rótulo e tela de cada registro — a fonte única da verdade.
/// Os atalhos nunca se referem por índice: reordenar o enum não muda
/// para onde nenhum botão aponta.
extension RegistryPageInfo on RegistryPage {
  IconData get icon => switch (this) {
    RegistryPage.doctors => Icons.medical_services_outlined,
    RegistryPage.exams => Icons.science_outlined,
    RegistryPage.labResults => Icons.biotech_outlined,
    RegistryPage.healthPlans => Icons.health_and_safety_outlined,
    RegistryPage.progress => Icons.insights_outlined,
  };

  String get label => switch (this) {
    RegistryPage.doctors => 'Médicos',
    RegistryPage.exams => 'Exames',
    RegistryPage.labResults => 'Resultados de laboratório',
    RegistryPage.healthPlans => 'Planos e convênios',
    RegistryPage.progress => 'Progresso',
  };

  /// A tela correspondente — construtores const, reconstruir é barato.
  Widget get screen => switch (this) {
    RegistryPage.doctors => const DoctorsScreen(),
    RegistryPage.exams => const ExamsScreen(),
    RegistryPage.labResults => const LabResultsScreen(),
    RegistryPage.healthPlans => const HealthPlansScreen(),
    RegistryPage.progress => const ProgressScreen(),
  };
}
