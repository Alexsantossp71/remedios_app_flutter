import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/design/app_tokens.dart';
import '../models/doctor.dart';
import '../models/doctor_draft.dart';
import '../providers/doctor_provider.dart';
import 'doctor_form_dialog.dart';
import 'stepped_form_sheet.dart';

/// Cadastro de médico POR CIMA de outro formulário (consulta, exame,
/// tratamento): abre o formulário de médico, salva direto no catálogo e
/// devolve quem foi salvo. O formulário chamador seleciona o médico novo
/// na hora — o usuário não recomeça o que já tinha digitado.
///
/// Regra do produto: consulta e exame exigem médico cadastrado antes de
/// serem salvos. O trecho "Quem receitou" do tratamento é OPCIONAL desde a
/// avaliação de 25/12/2026 (achado F8: remédios de venda livre não têm
/// prescritor) — mas o banner continua disponível ali para facilitar o
/// cadastro quando o usuário quer registrar quem receitou.
///
/// [draft] pré-preenche o formulário de médico (ex.: nome lido da receita
/// ou já digitado em "quem receitou") — preencher não é salvar; a
/// conferência continua sendo do usuário.
Future<Doctor?> createDoctorInline(
  BuildContext context, {
  DoctorDraft? draft,
}) async {
  final provider = context.read<DoctorProvider>();
  final result = await showSteppedFormSheet<Doctor>(
    context: context,
    builder: (_) => DoctorFormDialog(draft: draft),
  );
  if (result == null || !context.mounted) return null;
  await provider.saveDoctor(result);
  if (!context.mounted) return null;
  return result;
}

/// Aviso "nenhum médico cadastrado" com o botão que resolve ali mesmo.
/// Usado nos formulários de consulta e exame (médico obrigatório) e no
/// trecho "Quem receitou" do tratamento (opcional) quando o catálogo está
/// vazio. [message] permite ajustar a copy por contexto. Ao salvar o
/// médico novo, [onDoctorCreated] entrega o médico já gravado no catálogo
/// para o formulário selecionar.
class InlineDoctorBanner extends StatelessWidget {
  const InlineDoctorBanner({
    super.key,
    this.draft,
    required this.onDoctorCreated,
    this.message,
  });

  /// Pré-preenchimento opcional do formulário de médico.
  final DoctorDraft? draft;

  final ValueChanged<Doctor> onDoctorCreated;

  /// Copy do aviso. Nula usa a padrão dos formulários com médico
  /// obrigatório (consulta/exame); o tratamento passa a copy opcional.
  final String? message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: theme.colorScheme.errorContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: theme.colorScheme.error),
              const SizedBox(width: AppSpacing.sm + 2),
              Expanded(
                child: Text(
                  message ??
                      'Nenhum médico cadastrado. O médico é obrigatório — '
                          'cadastre aqui para continuar.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onErrorContainer,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          FilledButton.icon(
            onPressed: () async {
              final created = await createDoctorInline(context, draft: draft);
              if (created != null) onDoctorCreated(created);
            },
            icon: const Icon(Icons.person_add_alt_1),
            label: const Text('Cadastrar médico'),
          ),
        ],
      ),
    );
  }
}

/// Convite depois de uma leitura por foto (pedido de exame/receita): a IA
/// identificou um médico que NÃO está no catálogo. Um toque abre o cadastro
/// pré-preenchido com o nome lido — criar continua sendo decisão do usuário
/// (padrão do app: preencher não é salvar). Ao salvar, [onDoctorCreated]
/// entrega o médico já gravado para o formulário selecionar na hora.
class ScannedDoctorCta extends StatelessWidget {
  const ScannedDoctorCta({
    super.key,
    required this.scannedName,
    required this.onDoctorCreated,
  });

  /// Nome lido da foto que não casou com nenhum médico do catálogo.
  final String scannedName;

  final ValueChanged<Doctor> onDoctorCreated;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                Icons.person_search_rounded,
                color: theme.colorScheme.onSecondaryContainer,
              ),
              const SizedBox(width: AppSpacing.sm + 2),
              Expanded(
                child: Text(
                  'A leitura identificou o médico "${scannedName.trim()}", '
                  'que não está no seu catálogo.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSecondaryContainer,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          FilledButton.tonalIcon(
            onPressed: () async {
              final created = await createDoctorInline(
                context,
                draft: DoctorDraft(name: scannedName),
              );
              if (created != null) onDoctorCreated(created);
            },
            icon: const Icon(Icons.person_add_alt_1),
            label: const Text('Cadastrar médico'),
          ),
        ],
      ),
    );
  }
}
