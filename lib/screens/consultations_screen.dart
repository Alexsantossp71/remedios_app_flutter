import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/consultation.dart';
import '../models/doctor.dart';
import '../providers/consultation_provider.dart';
import '../providers/doctor_provider.dart';
import '../core/theme/app_theme.dart';
import '../core/design/quick_action.dart';
import '../widgets/ai_consultation_questions_sheet.dart';
import '../widgets/consultation_form_dialog.dart';
import 'registry_open.dart';
import '../core/design/app_tokens.dart';
import '../core/design/brand_colors.dart';
import '../core/design/record_card.dart';
import '../core/design/stat_card.dart';
import '../widgets/app_snack_bar.dart';
import '../widgets/empty_illustration.dart';
import '../widgets/skeleton.dart';
import '../widgets/empty_state.dart';
import '../widgets/section_header.dart';
import '../widgets/stepped_form_sheet.dart';

class ConsultationsScreen extends StatelessWidget {
  const ConsultationsScreen({super.key});

  Future<void> _openConsultationForm(
    BuildContext context, {
    Consultation? consultation,
    String? initialDoctorId,
  }) async {
    final result = await showSteppedFormSheet<Consultation>(
      context: context,
      builder: (_) => ConsultationFormDialog(
        initialConsultation: consultation,
        initialDoctorId: initialDoctorId,
      ),
    );
    if (result == null || !context.mounted) return;

    final provider = context.read<ConsultationProvider>();
    await provider.saveConsultation(result);
    unawaited(HapticFeedback.mediumImpact());
    if (!context.mounted) return;
    showAppSnackBar(
      context,
      consultation == null ? 'Consulta agendada.' : 'Consulta atualizada.',
      type: AppSnackType.success,
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    Consultation consultation,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Excluir consulta?'),
        content: Text(
          'A consulta de ${_formatDateTime(consultation.date)} será removida permanentemente.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await context.read<ConsultationProvider>().removeConsultation(
        consultation.id,
      );
    }
  }

  Future<void> _changeStatus(
    BuildContext context,
    Consultation consultation,
    String newStatus,
  ) async {
    final provider = context.read<ConsultationProvider>();
    final updated = consultation.copyWith(status: newStatus);
    await provider.saveConsultation(updated);
  }

  String _formatDateTime(DateTime dateTime) {
    final dateFormat = DateFormat('dd/MM/yyyy', 'pt_BR');
    final timeFormat = DateFormat('HH:mm');
    return '${dateFormat.format(dateTime)} às ${timeFormat.format(dateTime)}';
  }

  @override
  Widget build(BuildContext context) {
    final consultationProvider = context.watch<ConsultationProvider>();
    final doctorProvider = context.watch<DoctorProvider>();
    final semantic = AppSemanticColors.of(context);

    final allUpcoming = consultationProvider.upcomingConsultations;
    final past = consultationProvider.pastConsultations;

    // Próximos 5 dias (inclui hoje até 5 dias adiante)
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final limit5Days = todayStart.add(
      const Duration(days: 6),
    ); // cobre 5 dias completos adiante

    final highlighted =
        allUpcoming
            .where(
              (c) =>
                  c.date.isAfter(
                    todayStart.subtract(const Duration(seconds: 1)),
                  ) &&
                  c.date.isBefore(limit5Days),
            )
            .toList()
          ..sort((a, b) => a.date.compareTo(b.date));

    final otherUpcoming =
        allUpcoming
            .where(
              (c) =>
                  c.date.isAfter(limit5Days) ||
                  c.date.isAtSameMomentAs(limit5Days),
            )
            .toList()
          ..sort((a, b) => a.date.compareTo(b.date));

    final hasConsultations = allUpcoming.isNotEmpty || past.isNotEmpty;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Consultas',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Agendamentos e histórico de atendimentos médicos.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: QuickAction(
                        icon: Icons.medical_information_outlined,
                        label: 'Preparar consulta com IA',
                        onTap: () => showAiConsultationQuestionsSheet(context),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    SizedBox(
                      width: double.infinity,
                      child: QuickAction(
                        icon: Icons.science_outlined,
                        label: 'Exames — do pedido ao laudo',
                        // Desktop: abre dentro do shell (lateral permanece);
                        // mobile: rota cheia.
                        onTap: () => openRegistryScreen(
                          context,
                          RegistryPage.exams,
                        ),
                      ),
                    ),
                    if (hasConsultations) ...[
                      const SizedBox(height: 22),
                      _ConsultationsStats(
                        upcomingCount: allUpcoming.length,
                        pastCount: past.length,
                      ),
                      const SizedBox(height: 26),
                    ],
                  ],
                ),
              ),
            ),
            if (consultationProvider.isLoading)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                  child: Center(child: SkeletonList()),
                ),
              )
            else if (!hasConsultations)
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(
                  icon: Icons.calendar_month_outlined,
                  illustration: EmptyIllustrationKind.calendarHeart,
                  title: 'Nenhuma consulta agendada',
                  description:
                      'Agende sua primeira consulta médica e acompanhe o histórico de atendimentos.',
                  actionLabel: doctorProvider.doctors.isEmpty
                      ? 'Cadastrar médico'
                      : 'Agendar consulta',
                  onAction: () {
                    if (doctorProvider.doctors.isEmpty) {
                      // Sem médico no catálogo, a consulta fica órfã —
                      // levar direto ao catálogo para começar por lá.
                      // Desktop: abre dentro do shell; mobile: rota cheia.
                      openRegistryScreen(context, RegistryPage.doctors);
                    } else {
                      _openConsultationForm(context);
                    }
                  },
                ),
              )
            else ...[
              // Seção em Destaque: Próximos 5 dias
              if (highlighted.isNotEmpty) ...[
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                  sliver: SliverToBoxAdapter(
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: semantic.warning.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.notification_important_rounded,
                            size: 18,
                            color: semantic.warning,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Atenção: Consultas nos Próximos 5 Dias (${highlighted.length})',
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: semantic.warning,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                  sliver: SliverList.separated(
                    itemCount: highlighted.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final consultation = highlighted[index];
                      final doctor = doctorProvider.doctors
                          .where((d) => d.id == consultation.doctorId)
                          .firstOrNull;
                      return _ConsultationTile(
                        consultation: consultation,
                        doctor: doctor,
                        isHighlighted: true,
                        onEdit: () => _openConsultationForm(
                          context,
                          consultation: consultation,
                        ),
                        onDelete: () => _confirmDelete(context, consultation),
                        onComplete: () => _changeStatus(
                          context,
                          consultation,
                          ConsultationStatus.completed,
                        ),
                        onCancel: () => _changeStatus(
                          context,
                          consultation,
                          ConsultationStatus.cancelled,
                        ),
                        onReopen: () => _changeStatus(
                          context,
                          consultation,
                          ConsultationStatus.scheduled,
                        ),
                      );
                    },
                  ),
                ),
              ],

              // Demais Consultas Agendadas
              if (otherUpcoming.isNotEmpty) ...[
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                  sliver: SliverToBoxAdapter(
                    child: SectionHeader(
                      title: 'Próximas Consultas (${otherUpcoming.length})',
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                  sliver: SliverList.separated(
                    itemCount: otherUpcoming.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final consultation = otherUpcoming[index];
                      final doctor = doctorProvider.doctors
                          .where((d) => d.id == consultation.doctorId)
                          .firstOrNull;
                      return _ConsultationTile(
                        consultation: consultation,
                        doctor: doctor,
                        isHighlighted: false,
                        onEdit: () => _openConsultationForm(
                          context,
                          consultation: consultation,
                        ),
                        onDelete: () => _confirmDelete(context, consultation),
                        onComplete: () => _changeStatus(
                          context,
                          consultation,
                          ConsultationStatus.completed,
                        ),
                        onCancel: () => _changeStatus(
                          context,
                          consultation,
                          ConsultationStatus.cancelled,
                        ),
                        onReopen: () => _changeStatus(
                          context,
                          consultation,
                          ConsultationStatus.scheduled,
                        ),
                      );
                    },
                  ),
                ),
              ],

              // Design audit: empty state CTA quando há histórico mas nenhuma
              // próxima consulta agendada. Antes: stat card "0" sem ação.
              if (allUpcoming.isEmpty && past.isNotEmpty) ...[
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                  sliver: SliverToBoxAdapter(
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.event_available_outlined,
                              size: 36,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Nenhuma consulta agendada',
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Agende sua próxima consulta para não interromper o tratamento.',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                            ),
                            const SizedBox(height: 14),
                            FilledButton.icon(
                              onPressed: () =>
                                  _openConsultationForm(context),
                              icon: const Icon(Icons.add),
                              label: const Text('Agendar consulta'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],

              // Histórico
              if (past.isNotEmpty) ...[
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                  sliver: SliverToBoxAdapter(
                    child: SectionHeader(title: 'Histórico (${past.length})'),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
                  sliver: SliverList.separated(
                    itemCount: past.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final consultation = past[index];
                      final doctor = doctorProvider.doctors
                          .where((d) => d.id == consultation.doctorId)
                          .firstOrNull;
                      return _ConsultationTile(
                        consultation: consultation,
                        doctor: doctor,
                        isHighlighted: false,
                        onEdit: () => _openConsultationForm(
                          context,
                          consultation: consultation,
                        ),
                        onDelete: () => _confirmDelete(context, consultation),
                        onComplete: () => _changeStatus(
                          context,
                          consultation,
                          ConsultationStatus.completed,
                        ),
                        onCancel: () => _changeStatus(
                          context,
                          consultation,
                          ConsultationStatus.cancelled,
                        ),
                        onReopen: () => _changeStatus(
                          context,
                          consultation,
                          ConsultationStatus.scheduled,
                        ),
                      );
                    },
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
      // FAB removido — MainShell já tem FAB central com menu radial que
      // inclui "Consulta". Design audit: CTA redundante corrigido.
    );
  }
}

/// Fileira de estatísticas da tela — a linha de `.app-stat-card` do PWA:
/// próximas consultas e histórico, cada uma em seu cartão de estatística.
class _ConsultationsStats extends StatelessWidget {
  const _ConsultationsStats({
    required this.upcomingCount,
    required this.pastCount,
  });

  final int upcomingCount;
  final int pastCount;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
        Expanded(
          child: StatCard(
            icon: Icons.event_available_rounded,
            value: '$upcomingCount',
            label: upcomingCount == 1
                ? 'próxima consulta'
                : 'próximas consultas',
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: StatCard(
            icon: Icons.history_rounded,
            value: '$pastCount',
            label: pastCount == 1
                ? 'consulta no histórico'
                : 'consultas no histórico',
            iconColor: BrandColors.teal600,
          ),
        ),
      ],
      ),
    );
  }
}

class _ConsultationTile extends StatelessWidget {
  const _ConsultationTile({
    required this.consultation,
    required this.doctor,
    required this.onEdit,
    required this.onDelete,
    required this.onComplete,
    required this.onCancel,
    required this.onReopen,
    this.isHighlighted = false,
  });

  final Consultation consultation;
  final Doctor? doctor;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onComplete;
  final VoidCallback onCancel;
  final VoidCallback onReopen;
  final bool isHighlighted;

  String _formatDateTime(DateTime dateTime) {
    final dateFormat = DateFormat('dd/MM/yyyy', 'pt_BR');
    final timeFormat = DateFormat('HH:mm');
    return '${dateFormat.format(dateTime)} às ${timeFormat.format(dateTime)}';
  }

  int _daysUntil(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    return target.difference(today).inDays;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = AppSemanticColors.of(context);
    final isUpcoming =
        consultation.status == ConsultationStatus.scheduled &&
        consultation.date.isAfter(DateTime.now());

    Color statusColor;
    IconData statusIcon;
    String statusText;

    switch (consultation.status) {
      case ConsultationStatus.completed:
        statusColor = semantic.success;
        statusIcon = Icons.check_circle_outline;
        statusText = 'Realizada';
        break;
      case ConsultationStatus.cancelled:
        statusColor = semantic.danger;
        statusIcon = Icons.cancel_outlined;
        statusText = 'Cancelada';
        break;
      default:
        if (isHighlighted) {
          statusColor = semantic.warning;
          statusIcon = Icons.priority_high_rounded;
          final days = _daysUntil(consultation.date);
          if (days == 0) {
            statusText = 'Hoje!';
          } else if (days == 1) {
            statusText = 'Amanhã!';
          } else {
            statusText = 'Em $days dias';
          }
        } else if (isUpcoming) {
          statusColor = theme.colorScheme.primary;
          statusIcon = Icons.schedule_outlined;
          statusText = 'Agendada';
        } else {
          statusColor = semantic.warning;
          statusIcon = Icons.pending_outlined;
          statusText = 'Pendente';
        }
    }

    final doctorName = doctor?.name ?? 'Médico não encontrado';
    final doctorSpecialty = doctor?.specialty ?? '';

    return RecordCard(
      accentColor: isHighlighted ? semantic.warning : null,
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: .13),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(statusIcon, color: statusColor, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      consultation.title.isNotEmpty
                          ? consultation.title
                          : (doctorSpecialty.isNotEmpty
                                ? 'Consulta de $doctorSpecialty'
                                : 'Consulta médica'),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Icon(
                          Icons.person_outline,
                          size: 16,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            doctorName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: .15),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            statusText,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: statusColor,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Mais ações',
                onSelected: (value) {
                  switch (value) {
                    case 'edit':
                      onEdit();
                      break;
                    case 'delete':
                      onDelete();
                      break;
                    case 'complete':
                      onComplete();
                      break;
                    case 'cancel':
                      onCancel();
                      break;
                    case 'reopen':
                      onReopen();
                      break;
                  }
                },
                itemBuilder: (context) {
                  final semantic = AppSemanticColors.of(context);
                  final items = <PopupMenuEntry<String>>[
                    const PopupMenuItem(
                      value: 'edit',
                      child: ListTile(
                        leading: Icon(Icons.edit_outlined),
                        title: Text('Editar'),
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ];

                  if (consultation.status != ConsultationStatus.completed) {
                    items.add(
                      PopupMenuItem(
                        value: 'complete',
                        child: ListTile(
                          leading: Icon(
                            Icons.check_circle_outline,
                            color: semantic.success,
                          ),
                          title: const Text('Marcar como realizada'),
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    );
                  }

                  if (consultation.status != ConsultationStatus.cancelled) {
                    items.add(
                      PopupMenuItem(
                        value: 'cancel',
                        child: ListTile(
                          leading: Icon(
                            Icons.cancel_outlined,
                            color: semantic.danger,
                          ),
                          title: const Text('Cancelar'),
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    );
                  }

                  if (consultation.status != ConsultationStatus.scheduled) {
                    items.add(
                      PopupMenuItem(
                        value: 'reopen',
                        child: ListTile(
                          leading: Icon(
                            Icons.schedule_outlined,
                            color: theme.colorScheme.primary,
                          ),
                          title: const Text('Reagendar'),
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    );
                  }

                  items.add(
                    PopupMenuItem(
                      value: 'delete',
                      child: ListTile(
                        leading: Icon(
                          Icons.delete_outline,
                          color: semantic.danger,
                        ),
                        title: const Text('Excluir'),
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  );

                  return items;
                },
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                Icons.calendar_today_outlined,
                size: 16,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              // Design audit: Expanded — em telas estreitas (320px) a data
              // completa "10/12/2026 às 10:30" estourava 39px além da borda
              // do card. Quebra em 2 linhas quando necessário.
              Expanded(
                child: Text(
                  _formatDateTime(consultation.date),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (consultation.returnDate != null) ...[
                const SizedBox(width: 16),
                Icon(
                  Icons.event_repeat_outlined,
                  size: 16,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 4),
                Text(
                  'Retorno: ${DateFormat("dd/MM/yyyy", "pt_BR").format(consultation.returnDate!)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
          if (consultation.notes.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.3,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.notes_outlined,
                    size: 18,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      consultation.notes,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
