import 'package:material_ui/material_ui.dart';

import '../../../core/design/app_tokens.dart';
import '../../../services/reminder_health.dart';

/// Banner discreto de estado dos lembretes do sistema (Onda 1 da avaliação
/// pós-3.5.0): o app sempre degradou falhas de alarme em silêncio —
/// permissão negada, alarmes exatos indisponíveis ou falha de
/// inicialização só existiam no `debugPrint`. O usuário só descobria que o
/// lembrete não tocou quando a dose já tinha passado.
///
/// Exibido no topo da tela Hoje apenas quando há tratamentos ativos e o
/// estado pede atenção ([ReminderHealthAttention.needsAttention]). Widget
/// de apresentação pura: estado e CTA vêm de fora (facilita o teste e
/// mantém a regra no provider/tela).
class ReminderStatusBanner extends StatelessWidget {
  const ReminderStatusBanner({super.key, required this.health, this.onAction});

  final ReminderHealth health;

  /// CTA "Permitir" — presente quando a correção depende de ação do
  /// usuário no sistema (permissão de notificações negada ou alarmes
  /// exatos indisponíveis). Para falhas internas (`unavailable`) não há
  /// CTA: a orientação é textual. O destino do pedido é escolhido pela
  /// tela (permissão de notificações vs alarmes exatos).
  final VoidCallback? onAction;

  static String _titleFor(ReminderHealth health) => switch (health) {
    ReminderHealth.noPermission => 'Lembretes desativados',
    ReminderHealth.inexact => 'Lembretes podem atrasar',
    ReminderHealth.unavailable => 'Lembretes indisponíveis',
    // ready e unknown não geram banner — cases exigidos pelo switch
    // exaustivo; nunca exibidos com needsAttention.
    _ => '',
  };

  static String _messageFor(ReminderHealth health) => switch (health) {
    ReminderHealth.noPermission =>
      'Permita notificações do Meus Remédios para o aviso tocar na hora '
          'da dose — sem isso, o alarme não soa fora do app.',
    ReminderHealth.inexact =>
      'Alarmes exatos não estão disponíveis neste aparelho; o aviso pode '
          'chegar com alguns minutos de diferença.',
    ReminderHealth.unavailable =>
      'Não foi possível agendar os alarmes nesta sessão. O aviso de dose '
          'aparece apenas com o app aberto.',
    _ => '',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDenied = health == ReminderHealth.noPermission;
    // Permissão negada é a falha mais grave (nada toca fora do app):
    // cores de erro. As demais usam o contêiner secundário, aviso sem pânico.
    final backgroundColor = isDenied
        ? theme.colorScheme.errorContainer
        : theme.colorScheme.secondaryContainer;
    final foregroundColor = isDenied
        ? theme.colorScheme.onErrorContainer
        : theme.colorScheme.onSecondaryContainer;
    final icon = switch (health) {
      ReminderHealth.noPermission => Icons.notifications_off_outlined,
      ReminderHealth.inexact => Icons.schedule_outlined,
      ReminderHealth.unavailable => Icons.error_outline,
      _ => Icons.notifications_outlined,
    };

    return Semantics(
      container: true,
      // Leitor de tela (F6): anuncia o estado sem exigir foco em cada texto.
      liveRegion: true,
      label: '${_titleFor(health)}. ${_messageFor(health)}',
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 22, color: foregroundColor),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _titleFor(health),
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: foregroundColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _messageFor(health),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: foregroundColor,
                    ),
                  ),
                ],
              ),
            ),
            if (onAction != null) ...[
              const SizedBox(width: AppSpacing.sm),
              TextButton(
                onPressed: onAction,
                style: TextButton.styleFrom(foregroundColor: foregroundColor),
                child: const Text('Permitir'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
