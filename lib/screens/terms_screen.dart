import 'package:material_ui/material_ui.dart';

import '../core/design/brand_colors.dart';
import '../core/legal/terms_of_use.dart';

/// Tela de leitura dos Termos de Uso — documento completo, sem interações:
/// renderiza [kTermsOfUse] (fonte única em `lib/core/legal/terms_of_use.dart`)
/// com o mesmo padrão de leitura do perfil (coluna única, largura máxima de
/// conforto, tema claro/escuro automático).
///
/// Aberta a partir de: card "Sobre o app" no Perfil, rodapé da landing
/// (`#/landing`) e diretamente pela URL pública `#/termos` — usada como
/// endereço do documento legal em lojas e divulgação. Segue o mesmo padrão
/// visual das telas de registro.
class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key, this.onEnterApp});

  /// Quando informado (rota pública `#/termos`), exibe o botão "Abrir o
  /// app" na barra — o visitante que chegou só para ler os Termos pode
  /// seguir para o fluxo normal (BootLoader). Nulo quando aberta por
  /// navegação interna (Perfil/landing): a seta de voltar já basta.
  final VoidCallback? onEnterApp;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Termos de Uso'),
        actions: [
          if (onEnterApp != null)
            TextButton(
              key: const ValueKey('terms-enter-app'),
              onPressed: onEnterApp,
              child: const Text('Abrir o app'),
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Scrollbar(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 48),
                children: [
                  Text(
                    'Termos de Uso',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Remédio na Hora · $kTermsVersion · Última atualização: '
                    '$kTermsUpdated',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Por favor, leia com atenção. Ao usar o Remédio na Hora '
                    'você aceita estas regras. O texto abaixo é o documento '
                    'completo — o resumo em linguagem simples fica no aviso '
                    'de privacidade, dentro do app.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      height: 1.5,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 24),
                  for (var i = 0; i < kTermsOfUse.length; i++) ...[
                    _SectionBlock(section: kTermsOfUse[i], isDark: isDark),
                    if (i < kTermsOfUse.length - 1) const SizedBox(height: 22),
                  ],
                  const SizedBox(height: 28),
                  Text(
                    'Remédio na Hora · $kResponsibleName · $kResponsibleContact',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.outline,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionBlock extends StatelessWidget {
  const _SectionBlock({required this.section, required this.isDark});

  final LegalSection section;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          section.heading,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            color: isDark ? BrandColors.teal400 : BrandColors.teal700,
          ),
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < section.paragraphs.length; i++) ...[
          Text(
            section.paragraphs[i],
            style: theme.textTheme.bodyMedium?.copyWith(height: 1.55),
          ),
          if (i < section.paragraphs.length - 1) const SizedBox(height: 10),
        ],
      ],
    );
  }
}
