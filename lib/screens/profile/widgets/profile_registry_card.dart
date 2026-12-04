import 'package:material_ui/material_ui.dart';

import '../../../core/design/record_card.dart';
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
/// A ordem é FIXA — a mesma ordem canônica do enum em todas as
/// superfícies (lateral do desktop, card, links cruzados). Nenhuma
/// abertura troca posições: o usuário escolheu menu estável.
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
      child: Column(
        children: [
          for (var i = 0; i < RegistryPage.values.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: 16, endIndent: 16),
            ListTile(
              leading: CadastroIconBox(
                icon: _icons[RegistryPage.values[i]]!,
                isDark: isDark,
              ),
              title: Text(RegistryPage.values[i].label),
              subtitle: Text(_subtitles[RegistryPage.values[i]]!),
              trailing: Icon(
                Icons.chevron_right,
                color: Theme.of(context).colorScheme.outline,
              ),
              onTap: () => openRegistryScreen(context, RegistryPage.values[i]),
            ),
          ],
        ],
      ),
    );
  }
}
