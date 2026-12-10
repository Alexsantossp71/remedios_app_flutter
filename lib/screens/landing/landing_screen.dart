import 'package:material_ui/material_ui.dart';

import '../../core/design/brand_colors.dart';
import '../../core/legal/terms_of_use.dart';
import '../terms_screen.dart';

/// Landing page de divulgação — rota `#/landing`.
///
/// Para quem chega por um link de divulgação (redes sociais, WhatsApp,
/// cartão digital), o app abre nesta página de apresentação em vez do
/// BootLoader. É 100% informativa: apresenta o produto, a postura de
/// privacidade e leva ao app real pelo botão "Abrir o app" — que devolve o
/// controle ao fluxo normal de entrada ([runBootLoader]).
///
/// Honestidade de produto (nada aqui promete o que não existe hoje): os
/// dados são locais e criptografados, não há conta nem sincronização, e o
/// aviso de saúde aparece duas vezes (seção própria + rodapé). Preços e
/// sincronização só entram na landing quando existirem de verdade.
class LandingScreen extends StatelessWidget {
  const LandingScreen({super.key, required this.onEnterApp});

  /// Chamado por todos os botões "Abrir o app": entra no fluxo normal do
  /// aplicativo (BootLoader → cofre/convite → diário).
  final VoidCallback onEnterApp;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? BrandColors.darkCanvas : BrandColors.canvas,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1060),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _TopBar(onEnterApp: onEnterApp),
                  _Hero(onEnterApp: onEnterApp),
                  _Section(
                    title: 'Tudo que seu tratamento pede',
                    subtitle:
                        'Um diário completo do seu cuidado — do lembrete da '
                        'dose ao laudo do exame.',
                    child: _FeatureGrid(),
                  ),
                  _Section(
                    title: 'Como funciona',
                    subtitle: 'Comece a usar em poucos minutos.',
                    child: const _HowItWorks(),
                  ),
                  _Section(
                    title: 'Sua privacidade vem primeiro',
                    subtitle:
                        'Feito para você cuidar da sua saúde sem entregar '
                        'sua vida digital.',
                    child: const _PrivacyList(),
                  ),
                  _Section(
                    title: 'Perguntas frequentes',
                    subtitle: 'As dúvidas que aparecem antes do primeiro uso.',
                    child: const _Faq(),
                  ),
                  const _MedicalDisclaimer(),
                  _FinalCta(onEnterApp: onEnterApp),
                  _Footer(onEnterApp: onEnterApp),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Barra superior
// ─────────────────────────────────────────────────────────────────────────────

class _TopBar extends StatelessWidget {
  const _TopBar({required this.onEnterApp});

  final VoidCallback onEnterApp;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 0),
      child: Row(
        children: [
          _BrandMark(size: 34, isDark: isDark),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Remédio na Hora',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          FilledButton(onPressed: onEnterApp, child: const Text('Abrir o app')),
        ],
      ),
    );
  }
}

/// Marca da landing: o mesmo gradiente teal do herói do app (heroDeep →
/// teal400), com o ícone de medicamento centralizado.
class _BrandMark extends StatelessWidget {
  const _BrandMark({required this.size, required this.isDark});

  final double size;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [BrandColors.heroDeep, BrandColors.teal400],
        ),
        borderRadius: BorderRadius.circular(size * .32),
        boxShadow: [
          BoxShadow(
            color: BrandColors.shadowHero.withValues(alpha: isDark ? .35 : .25),
            offset: const Offset(0, 6),
            blurRadius: 16,
          ),
        ],
      ),
      child: Icon(Icons.medication_rounded, color: Colors.white, size: size * .58),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Herói
// ─────────────────────────────────────────────────────────────────────────────

class _Hero extends StatelessWidget {
  const _Hero({required this.onEnterApp});

  final VoidCallback onEnterApp;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isWide = MediaQuery.sizeOf(context).width >= 900;

    return Padding(
      padding: EdgeInsets.fromLTRB(24, isWide ? 56 : 36, 24, isWide ? 56 : 36),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: BrandColors.teal700.withValues(alpha: isDark ? .22 : .10),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: BrandColors.teal700.withValues(alpha: isDark ? .45 : .25),
              ),
            ),
            child: Text(
              'Gestão pessoal de medicamentos',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: isDark ? BrandColors.teal400 : BrandColors.teal700,
              ),
            ),
          ),
          SizedBox(height: isWide ? 22 : 16),
          Text(
            'Seus remédios, na hora certa.',
            textAlign: TextAlign.center,
            style: (isWide
                    ? theme.textTheme.displaySmall
                    : theme.textTheme.headlineMedium)
                ?.copyWith(fontWeight: FontWeight.w800, height: 1.15),
          ),
          const SizedBox(height: 18),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Text(
              'Lembretes na hora certa, receita lida por IA e um diário '
              'completo do seu tratamento. Seus dados ficam só no seu '
              'aparelho — criptografados, sem conta e sem rastreamento.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                height: 1.5,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          SizedBox(height: isWide ? 30 : 24),
          FilledButton.icon(
            onPressed: onEnterApp,
            icon: const Icon(Icons.play_arrow_rounded),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              textStyle: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            label: const Text('Abrir o app — sem criar conta'),
          ),
          const SizedBox(height: 10),
          Text(
            'Cofre com PIN · Modo demo para conhecer antes',
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.outline,
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Casca de seção
// ─────────────────────────────────────────────────────────────────────────────

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 20),
          child,
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Recursos (grid responsivo)
// ─────────────────────────────────────────────────────────────────────────────

class _Feature {
  const _Feature(this.icon, this.title, this.text);

  final IconData icon;
  final String title;
  final String text;
}

const List<_Feature> _features = [
  _Feature(
    Icons.alarm_outlined,
    'Lembretes na hora certa',
    'Notificações no navegador para cada dose, no horário e intervalo que '
        'você cadastrou.',
  ),
  _Feature(
    Icons.document_scanner_outlined,
    'Receita lida por IA',
    'Fotografe a receita: o app lê médico, medicamentos e horários. Você '
        'confere tudo antes de salvar.',
  ),
  _Feature(
    Icons.timeline_outlined,
    'Diário e progresso',
    'Registre as doses tomadas e acompanhe a adesão ao tratamento ao longo '
        'do tempo.',
  ),
  _Feature(
    Icons.warning_amber_rounded,
    'Interações e horários',
    'Consultas de interações entre medicamentos e sugestões de horários — '
        'com IA e revisão sua.',
  ),
  _Feature(
    Icons.folder_special_outlined,
    'Médicos, exames e laudos',
    'Histórico de consultas, exames e resultados de laboratório num só '
        'lugar, com leitura por IA.',
  ),
  _Feature(
    Icons.emergency_outlined,
    'Cartão de emergência',
    'Tipo sanguíneo, alergias, condições crônicas e contatos — prontos para '
        'mostrar a quem atender.',
  ),
];

class _FeatureGrid extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = width >= 900 ? 3 : (width >= 560 ? 2 : 1);
        final gap = 16.0;
        final cardWidth = (width - (columns - 1) * gap) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          alignment: WrapAlignment.center,
          children: [
            for (final feature in _features)
              SizedBox(
                width: columns == 1 ? double.infinity : cardWidth,
                child: _FeatureCard(feature: feature),
              ),
          ],
        );
      },
    );
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({required this.feature});

  final _Feature feature;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? BrandColors.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? BrandColors.darkLine : BrandColors.line,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: BrandColors.teal700.withValues(alpha: isDark ? .24 : .10),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              feature.icon,
              color: isDark ? BrandColors.teal400 : BrandColors.teal700,
              size: 24,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            feature.title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            feature.text,
            style: theme.textTheme.bodyMedium?.copyWith(
              height: 1.45,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Como funciona (3 passos)
// ─────────────────────────────────────────────────────────────────────────────

class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  static const List<(String, String, String)> _steps = [
    (
      '1',
      'Crie seu cofre',
      'Defina um PIN de 6 dígitos — seus dados passam a ficar criptografados '
          'no aparelho.',
    ),
    (
      '2',
      'Cadastre seus remédios',
      'Manualmente, ou enviando uma foto da receita para leitura por IA.',
    ),
    (
      '3',
      'Tome na hora e registre',
      'Siga os lembretes e marque as doses tomadas — o diário cuida do '
          'resto.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 760;

    final cards = [
      for (final (number, title, text) in _steps)
        _StepCard(number: number, title: title, text: text),
    ];

    if (isWide) {
      return Row(
        children: [
          for (var i = 0; i < cards.length; i++) ...[
            if (i > 0) const SizedBox(width: 16),
            Expanded(child: cards[i]),
          ],
        ],
      );
    }
    return Column(
      children: [
        for (final card in cards) ...[
          card,
          const SizedBox(height: 16),
        ],
      ],
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({
    required this.number,
    required this.title,
    required this.text,
  });

  final String number;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? BrandColors.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? BrandColors.darkLine : BrandColors.line,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: BrandColors.teal700,
              shape: BoxShape.circle,
            ),
            child: Text(
              number,
              style: theme.textTheme.titleMedium?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  text,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    height: 1.45,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Privacidade
// ─────────────────────────────────────────────────────────────────────────────

class _PrivacyList extends StatelessWidget {
  const _PrivacyList();

  static const List<String> _items = [
    'Os dados ficam armazenados apenas no seu aparelho',
    'Cofre criptografado, protegido pelo seu PIN',
    'Sem cadastro em servidor, sem conta, sem rastreamento de uso',
    'Conforme com a LGPD — aviso de privacidade e direitos do titular no app',
    'Apague tudo com um toque, quando quiser',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isWide = MediaQuery.sizeOf(context).width >= 760;

    Widget item(String text) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.check_circle_outline,
          size: 20,
          color: isDark ? BrandColors.teal400 : BrandColors.teal700,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: theme.textTheme.bodyMedium?.copyWith(
              height: 1.45,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: BrandColors.teal700.withValues(alpha: isDark ? .16 : .07),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: BrandColors.teal700.withValues(alpha: isDark ? .4 : .22),
        ),
      ),
      child: isWide
          ? Column(
              children: [
                for (var i = 0; i < _items.length; i += 3)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var j = i; j < i + 3 && j < _items.length; j++)
                          Expanded(child: item(_items[j])),
                      ],
                    ),
                  ),
              ],
            )
          : Column(
              children: [
                for (final text in _items) ...[
                  item(text),
                  const SizedBox(height: 12),
                ],
              ],
            ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// FAQ
// ─────────────────────────────────────────────────────────────────────────────

class _Faq extends StatelessWidget {
  const _Faq();

  static const List<(String, String)> _entries = [
    (
      'Onde ficam meus dados?',
      'No seu aparelho, dentro de um banco criptografado. Nada é publicado '
          'na internet. Ao trocar de aparelho, exporte o backup no antigo e '
          'restaure no novo.',
    ),
    (
      'Preciso criar conta?',
      'Não. O Remédio na Hora não tem cadastro em servidor: você cria um '
          'cofre com PIN e começa a usar.',
    ),
    (
      'O app substitui meu médico?',
      'Não. É uma ferramenta de organização pessoal. As leituras de receitas '
          'e as consultas de IA são auxiliares: sempre confira com a receita '
          'original e, em dúvida, fale com seu médico ou farmacêutico.',
    ),
    (
      'Preciso de internet?',
      'Para o dia a dia (cofre, cadastros, diário), não. Os recursos '
          'conectados — leitura de receita por IA e consultas de interações '
          'e horários — precisam de conexão.',
    ),
    (
      'Posso experimentar sem cadastrar nada?',
      'Sim: no primeiro acesso, escolha "Demo (não salva dados)" para '
          'explorar tudo com dados de exemplo.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isWide = MediaQuery.sizeOf(context).width >= 760;

    Widget entry((String, String) pair) => Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? BrandColors.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? BrandColors.darkLine : BrandColors.line,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            pair.$1,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            pair.$2,
            style: theme.textTheme.bodyMedium?.copyWith(
              height: 1.45,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );

    if (isWide) {
      return Column(
        children: [
          for (var i = 0; i < _entries.length; i += 2)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: entry(_entries[i])),
                  if (i + 1 < _entries.length) ...[
                    const SizedBox(width: 14),
                    Expanded(child: entry(_entries[i + 1])),
                  ],
                ],
              ),
            ),
        ],
      );
    }
    return Column(
      children: [
        for (final pair in _entries) ...[entry(pair), const SizedBox(height: 14)],
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Aviso de saúde
// ─────────────────────────────────────────────────────────────────────────────

class _MedicalDisclaimer extends StatelessWidget {
  const _MedicalDisclaimer();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 6, 24, 6),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: BrandColors.yellow.withValues(alpha: isDark ? .16 : .12),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: BrandColors.yellow.withValues(alpha: isDark ? .5 : .4),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.health_and_safety_outlined,
              size: 22,
              color: isDark ? BrandColors.yellow : BrandColors.yellow,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Aviso de saúde: o Remédio na Hora é uma ferramenta de '
                'organização pessoal e não substitui orientação médica, '
                'diagnóstico ou tratamento. Não altere nenhum medicamento com '
                'base apenas no app. Em emergências, ligue 192 (SAMU).',
                style: theme.textTheme.bodySmall?.copyWith(height: 1.45),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// CTA final e rodapé
// ─────────────────────────────────────────────────────────────────────────────

class _FinalCta extends StatelessWidget {
  const _FinalCta({required this.onEnterApp});

  final VoidCallback onEnterApp;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 34, 24, 10),
      child: Column(
        children: [
          Text(
            'Pronto para ter seus remédios na hora certa?',
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Crie seu cofre e comece em poucos minutos. Seus dados, só no '
            'seu aparelho.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: onEnterApp,
            icon: const Icon(Icons.play_arrow_rounded),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            ),
            label: const Text('Abrir o app'),
          ),
        ],
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({required this.onEnterApp});

  final VoidCallback onEnterApp;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
      child: Column(
        children: [
          const Divider(height: 1),
          const SizedBox(height: 18),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              TextButton(
                onPressed: onEnterApp,
                child: const Text('Abrir o app'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const TermsScreen(),
                  ),
                ),
                child: const Text('Termos de Uso'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '© 2026 Remédio na Hora · Dados locais e criptografados',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.outline,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Desenvolvido por $kResponsibleName · $kResponsibleContact',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.outline,
            ),
          ),
        ],
      ),
    );
  }
}
