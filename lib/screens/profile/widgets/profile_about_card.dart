import 'package:material_ui/material_ui.dart';

import '../../../core/design/brand_colors.dart';
import '../../../core/design/record_card.dart';
import '../../terms_screen.dart';

/// Card "Sobre o app" no perfil: acesso ao documento legal completo.
///
/// O aviso de privacidade resumido já vive dentro do card "Dados pessoais"
/// ([ProfileFormCard]); este card dá acesso ao texto integral dos Termos de
/// Uso — requisito para a oferta comercial do app (CDC/LGPD: regras de uso,
/// direitos do titular e aviso de saúde sempre acessíveis ao consumidor).
class ProfileAboutCard extends StatelessWidget {
  const ProfileAboutCard({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return RecordCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          ListTile(
            leading: Icon(
              Icons.description_outlined,
              color: isDark ? BrandColors.teal400 : BrandColors.teal700,
            ),
            title: const Text('Termos de Uso'),
            subtitle: const Text(
              'Regras de uso, privacidade (LGPD) e aviso de saúde',
            ),
            trailing: Icon(
              Icons.chevron_right,
              color: Theme.of(context).colorScheme.outline,
            ),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const TermsScreen()),
            ),
          ),
        ],
      ),
    );
  }
}
