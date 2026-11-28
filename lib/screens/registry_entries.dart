import 'package:material_ui/material_ui.dart';

import 'doctors_screen.dart';
import 'exams_screen.dart';
import 'health_plans_screen.dart';
import 'lab_results_screen.dart';
import 'progress_screen.dart';

/// Catálogo canônico das telas de Registros — Médicos, Exames, Resultados
/// de laboratório, Planos e convênios e Progresso — compartilhado pela
/// barra lateral do desktop e pelo card "Meus cadastros" do Perfil, para
/// que os dois caminhos abram sempre a mesma tela com o mesmo ícone e
/// rótulo.
///
/// Em telas largas as entradas são abertas DENTRO do shell (a barra
/// lateral permanece visível, como nas abas); no mobile a mesma entrada
/// empurra a rota de página inteira — veja `openRegistryScreen`.
final List<({IconData icon, String label, WidgetBuilder builder})>
kRegistryEntries = [
  (
    icon: Icons.medical_services_outlined,
    label: 'Médicos',
    builder: (_) => const DoctorsScreen(),
  ),
  (
    icon: Icons.science_outlined,
    label: 'Exames',
    builder: (_) => const ExamsScreen(),
  ),
  (
    icon: Icons.biotech_outlined,
    label: 'Resultados de laboratório',
    builder: (_) => const LabResultsScreen(),
  ),
  (
    icon: Icons.health_and_safety_outlined,
    label: 'Planos e convênios',
    builder: (_) => const HealthPlansScreen(),
  ),
  (
    icon: Icons.insights_outlined,
    label: 'Progresso',
    builder: (_) => const ProgressScreen(),
  ),
];
