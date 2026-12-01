import 'package:material_ui/material_ui.dart';

import '../services/cookie_consent_service.dart';

/// Envelope que exibe o [CookieConsentBanner] sobre qualquer tela enquanto o
/// visitante não decidiu sobre cookies.
///
/// Montado sobre TODAS as árvores de entrada (`_materialApp` cobre
/// BootLoader → gate do cofre → convite de perfil; [RemediosApp] cobre o
/// diário) — a decisão é a mesma em todas porque o serviço é um singleton
/// compartilhado. Não bloqueia a interação com a tela por baixo (padrão de
/// banners de consentimento); cobre visualmente a base, então a UI por baixo
/// continua utilizável rolando.
///
/// [enabled] deve receber `kIsWeb`: cookies são conceito de navegador — no
/// nativo o banner não existe.
class CookieConsentGate extends StatefulWidget {
  const CookieConsentGate({
    super.key,
    required this.child,
    this.enabled = true,
    this.service,
  });

  final Widget child;

  /// False = nunca exibe o banner (nativo).
  final bool enabled;

  /// Injetável para testes; default é o singleton de aplicação.
  final CookieConsentService? service;

  @override
  State<CookieConsentGate> createState() => _CookieConsentGateState();
}

class _CookieConsentGateState extends State<CookieConsentGate> {
  late CookieConsentService _service;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? CookieConsentService.instance;
    _service.addListener(_onServiceChanged);
  }

  @override
  void didUpdateWidget(CookieConsentGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.service != oldWidget.service) {
      _service.removeListener(_onServiceChanged);
      _service = widget.service ?? CookieConsentService.instance;
      _service.addListener(_onServiceChanged);
    }
  }

  void _onServiceChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _service.removeListener(_onServiceChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final showBanner = widget.enabled && _service.needsPrompt;
    if (!showBanner) return widget.child;

    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: CookieConsentBanner(service: _service),
        ),
      ],
    );
  }
}

/// Banner de consentimento (LGPD/GDPR): explica o que o app guarda, oferece
/// os dois níveis de escolha e expande os detalhes por categoria.
///
/// Texto honesto com o estado real do produto: o único armazenamento é o
/// local do navegador (estritamente necessário para o cofre e os registros);
/// não há rastreamento/publicidade; relatórios de erro (Sentry) só saem do
/// dispositivo quando habilitados no build E aceitos aqui.
class CookieConsentBanner extends StatefulWidget {
  const CookieConsentBanner({super.key, required this.service});

  final CookieConsentService service;

  @override
  State<CookieConsentBanner> createState() => _CookieConsentBannerState();
}

class _CookieConsentBannerState extends State<CookieConsentBanner> {
  bool _detailsOpen = false;

  Future<void> _decide(Future<void> Function() persist) async {
    await persist();
    // O listener do gate re-renderiza e o banner desaparece sozinho.
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return SafeArea(
      top: false,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        builder: (context, t, child) => Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 24 * (1 - t)),
            child: child,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Material(
            color: colorScheme.surface,
            elevation: 6,
            shadowColor: colorScheme.shadow.withValues(alpha: 0.35),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: colorScheme.outlineVariant),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.cookie_outlined,
                        size: 22,
                        color: colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Cookies e armazenamento local',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () =>
                            setState(() => _detailsOpen = !_detailsOpen),
                        child: Text(
                          _detailsOpen ? 'Ocultar detalhes' : 'Ver detalhes',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'O Remédio na Hora guarda seus registros apenas neste '
                    'aparelho, no armazenamento local do navegador — cookies '
                    'estritamente necessários. Não usamos cookies de '
                    'publicidade nem de rastreamento.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: _detailsOpen
                        ? Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _categoryRow(
                                  context,
                                  icon: Icons.lock_outline,
                                  title: 'Estritamente necessários (sempre '
                                      'ativos)',
                                  text: 'manter o cofre protegido por PIN, '
                                      'seus registros e esta preferência no '
                                      'aparelho.',
                                ),
                                const SizedBox(height: 8),
                                _categoryRow(
                                  context,
                                  icon: Icons.bug_report_outlined,
                                  title: 'Relatórios de erro (opcional)',
                                  text: 'quando habilitados no build, enviar '
                                      'avisos anônimos de falhas ao serviço '
                                      'Sentry — sem dados do seu diário e '
                                      'somente com o seu consentimento.',
                                ),
                              ],
                            ),
                          )
                        : const SizedBox(width: double.infinity),
                  ),
                  const SizedBox(height: 10),
                  OverflowBar(
                    alignment: MainAxisAlignment.end,
                    spacing: 8,
                    overflowSpacing: 8,
                    children: [
                      TextButton(
                        onPressed: () =>
                            _decide(widget.service.keepEssentialOnly),
                        child: const Text('Apenas essenciais'),
                      ),
                      FilledButton(
                        onPressed: () => _decide(widget.service.acceptAll),
                        child: const Text('Aceitar todos'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _categoryRow(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String text,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: colorScheme.primary),
        const SizedBox(width: 8),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
                height: 1.4,
              ),
              children: [
                TextSpan(
                  text: '$title: ',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(text: text),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
