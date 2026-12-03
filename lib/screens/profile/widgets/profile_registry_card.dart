import 'package:material_ui/material_ui.dart';

import '../../../core/design/record_card.dart';
import '../../../services/recent_registries_service.dart';
import '../../registry_open.dart';
import 'cadastro_icon_box.dart';

/// Card "Meus cadastros": atalhos de navegação para as telas de
/// médicos, exames, resultados de laboratório, planos e progresso.
///
/// Na versão desktop os atalhos abrem DENTRO do shell (barra lateral
/// permanece visível — mesmo comportamento das abas) via MainShellScope;
/// no mobile a mesma chamada empurra a rota de página inteira. Veja
/// `openRegistryScreen`.
///
/// A ordem segue o uso recente (RecentRegistriesService): o registro
/// aberto por último vem primeiro, os demais mantêm a ordem canônica —
/// a MESMA ordem da barra lateral do desktop, persistida entre sessões.
/// O card ouve o serviço para acompanhar aberturas feitas em qualquer
/// superfície (lateral, links cruzados) sem perder a posição na árvore.
class ProfileRegistryCard extends StatelessWidget {
  const ProfileRegistryCard({super.key});

  /// Ícone por registro — mantém o desenho atual do card (o mesmo do
  /// CadastroIconBox); difere do enum só no plano de saúde (filled).
  static const Map<RegistryPage, IconData> _icons = {
    RegistryPage.doctors: Icons.medical_services_outlined,
    RegistryPage.exams: Icons.science_outlined,
    RegistryPage.labResults: Icons.biotech_outlined,
    RegistryPage.healthPlans: Icons.health_and_safety,
    RegistryPage.progress: Icons.insights_outlined,
  };

  static const Map<RegistryPage, String> _subtitles = {
    RegistryPage.doctors: 'Seu catálogo de médicos e contatos',
    RegistryPage.exams: 'Do pedido do médico ao laudo, com leitura por IA',
    RegistryPage.labResults: 'Laudos, valores e evolução dos exames',
    RegistryPage.healthPlans: 'Gerencie seus planos de saúde',
    RegistryPage.progress: 'Constância e histórico de doses',
  };

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return RecordCard(
      padding: EdgeInsets.zero,
      child: ListenableBuilder(
        listenable: RecentRegistriesService.instance,
        builder: (context, _) {
          final pages = RecentRegistriesService.instance.orderedPages;
          return Column(
            children: [
              for (var i = 0; i < pages.length; i++) ...[
                if (i > 0) const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  leading: CadastroIconBox(
                    icon: _icons[pages[i]]!,
                    isDark: isDark,
                  ),
                  title: Text(pages[i].label),
                  subtitle: Text(_subtitles[pages[i]]!),
                  trailing: Icon(
                    Icons.chevron_right,
                    color: Theme.of(context).colorScheme.outline,
                  ),
                  onTap: () => openRegistryScreen(context, pages[i]),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
