import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../core/design/app_tokens.dart';
import '../core/design/brand_colors.dart';
import '../services/ai/ai_models.dart';
import '../services/ai_interaction_history_service.dart';
import 'ai_interactions_sheet.dart';
import 'ai_sheet_shell.dart';
import 'stepped_form_sheet.dart';

/// Histórico das checagens de interações: cada checagem bem-sucedida é
/// arquivada automaticamente quando o resultado aparece; aqui o usuário
/// revisa o que já foi analisado (com os medicamentos de época), expande o
/// relatório completo e apaga o que não quiser mais guardar.
Future<void> showAiInteractionHistorySheet(
  BuildContext context, {
  AiInteractionHistoryService? historyService,
}) {
  return showSteppedFormSheet<void>(
    context: context,
    builder: (_) => AiInteractionHistorySheet(
      historyService: historyService ?? AiInteractionHistoryService.instance,
    ),
  );
}

class AiInteractionHistorySheet extends StatefulWidget {
  const AiInteractionHistorySheet({super.key, required this.historyService});

  final AiInteractionHistoryService historyService;

  @override
  State<AiInteractionHistorySheet> createState() =>
      _AiInteractionHistorySheetState();
}

class _AiInteractionHistorySheetState extends State<AiInteractionHistorySheet> {
  bool _loading = true;
  List<AiInteractionHistoryEntry> _entries = const [];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    setState(() => _loading = true);
    try {
      final entries = await widget.historyService.loadHistory();
      if (!mounted) return;
      setState(() {
        _entries = entries;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _entries = const [];
        _loading = false;
      });
    }
  }

  Future<void> _confirmDelete(AiInteractionHistoryEntry entry) async {
    final theme = Theme.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Apagar esta checagem?'),
        content: Text(
          'O relatório de ${DateFormat('dd/MM/yyyy').format(entry.checkedAt)} '
          'deixa de ficar salvo no app.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Apagar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await widget.historyService.deleteEntry(entry.id);
    await _reload();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Checagem apagada.',
            style: theme.textTheme.bodyMedium,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      builder: (context, scrollController) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: BrandColors.accentSoft,
                    borderRadius: BorderRadius.circular(AppRadius.iconBox),
                    border: Border.all(
                      color: BrandColors.teal700.withValues(alpha: .07),
                    ),
                  ),
                  child: Icon(
                    Icons.history_rounded,
                    color: BrandColors.teal700,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Checagens salvas',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Resultado das análises de interações, do mais '
                        'recente ao mais antigo',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Fechar',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          const Divider(height: 20),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _entries.isEmpty
                ? _EmptyHistory(onOpenCheck: () => Navigator.of(context).pop())
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                    controller: scrollController,
                    itemCount: _entries.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) => _HistoryEntryCard(
                      entry: _entries[index],
                      onDelete: () => _confirmDelete(_entries[index]),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Estado vazio: explica que o arquivo acontece sozinho a cada checagem.
class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory({required this.onOpenCheck});

  final VoidCallback onOpenCheck;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
      children: [
        Icon(
          Icons.history_rounded,
          size: 44,
          color: theme.colorScheme.onSurfaceVariant.withValues(alpha: .5),
        ),
        const SizedBox(height: 14),
        Text(
          'Nenhuma checagem salva ainda',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Cada checagem de interações que você rodar é guardada aqui '
          'automaticamente, com os medicamentos que estavam em uso no '
          'momento da análise.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            height: 1.45,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 18),
        Center(
          child: FilledButton.tonalIcon(
            onPressed: onOpenCheck,
            icon: const Icon(Icons.health_and_safety_outlined),
            label: const Text('Checar interações agora'),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

/// Card de uma checagem arquivada: data, resumo de alertas, medicamentos de
/// época e o relatório completo ao tocar. O disclaimer educativo acompanha —
/// conteúdo de IA guardado continua sendo conteúdo de IA.
class _HistoryEntryCard extends StatefulWidget {
  const _HistoryEntryCard({required this.entry, required this.onDelete});

  final AiInteractionHistoryEntry entry;
  final VoidCallback onDelete;

  @override
  State<_HistoryEntryCard> createState() => _HistoryEntryCardState();
}

class _HistoryEntryCardState extends State<_HistoryEntryCard> {
  bool _expanded = false;

  Color get _summaryColor {
    final report = widget.entry.report;
    final severities = report.interactions.map((alert) => alert.severity);
    if (severities.contains(AiInteractionSeverity.alta)) {
      return BrandColors.red;
    }
    if (severities.contains(AiInteractionSeverity.moderada)) {
      return BrandColors.yellow;
    }
    if (report.interactions.isNotEmpty || report.duplicates.isNotEmpty) {
      return BrandColors.teal600;
    }
    return Colors.grey.shade600;
  }

  String get _summaryLabel {
    final report = widget.entry.report;
    if (report.interactions.isEmpty && report.duplicates.isEmpty) {
      return 'Sem alertas';
    }
    final alerts = report.interactions.length;
    final duplicates = report.duplicates.length;
    return [
      if (alerts > 0) '$alerts ${alerts == 1 ? 'interação' : 'interações'}',
      if (duplicates > 0)
        '$duplicates ${duplicates == 1 ? 'duplicidade' : 'duplicidades'}',
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entry = widget.entry;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(AppRadius.md),
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          DateFormat('dd/MM/yyyy HH:mm').format(entry.checkedAt),
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: _summaryColor.withValues(alpha: .14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          _summaryLabel,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: _summaryColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        _expanded
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        size: 20,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      IconButton(
                        tooltip: 'Apagar',
                        visualDensity: VisualDensity.compact,
                        onPressed: widget.onDelete,
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          size: 20,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final medication in entry.medications)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: theme.brightness == Brightness.dark
                                ? BrandColors.darkInputFill
                                : const Color(0xFFFFFFFF),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: theme.colorScheme.outlineVariant,
                            ),
                          ),
                          child: Text(
                            medication,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (_expanded) ...[
            Divider(
              height: 1,
              color: theme.colorScheme.outlineVariant.withValues(alpha: .6),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AiInteractionReportView(report: entry.report),
                  const SizedBox(height: 14),
                  const AiDisclaimer(),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
