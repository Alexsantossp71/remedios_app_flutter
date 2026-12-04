import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

/// Aviso de privacidade (LGPD) com finalidade, fluxos de compartilhamento,
/// armazenamento, limites de segurança e direitos do titular.
class PrivacyNoticeCard extends StatelessWidget {
  const PrivacyNoticeCard({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    Widget row(String label, String text) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: RichText(
          text: TextSpan(
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
              height: 1.4,
            ),
            children: [
              TextSpan(
                text: '$label: ',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              TextSpan(text: text),
            ],
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(
                Icons.privacy_tip_outlined,
                size: 20,
                color: colorScheme.primary,
              ),
              const SizedBox(width: 8),
              // Expanded: em telas estreitas (ou com text scale grande de
              // acessibilidade) o título quebra de linha em vez de estourar.
              Expanded(
                child: Text(
                  'Aviso de privacidade',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          row(
            'Finalidade',
            'guardar e organizar o que você registra no app: tratamentos, '
                'doses, consultas, exames e outras informações de saúde. '
                'O app ajuda na sua rotina, mas não substitui a orientação '
                'de um médico ou farmacêutico.',
          ),
          row(
            'Base legal',
            'dados de saúde são considerados sensíveis pela lei (LGPD). '
                'Por isso, o app só usa essas informações quando você '
                'autoriza — a autorização aparece na tela e você pode '
                'apagar tudo quando quiser.',
          ),
          row(
            'Controlador e contato',
            'Remédio na Hora. Quer pedir, corrigir ou apagar seus dados? '
                'Fale com o responsável pelo app pelos canais publicados '
                'no repositório do projeto.',
          ),
          row(
            'Armazenamento local',
            'os registros ficam salvos só no seu aparelho ou navegador. '
                'Ajude a mantê-los seguros: proteja o aparelho, feche a '
                'sessão quando precisar e guarde bem os arquivos que '
                'exportar.',
          ),
          row(
            'Recursos conectados',
            'recursos de inteligência artificial (IA) são opcionais. Ao '
                'usá-los, o necessário para responder pode ser enviado '
                'pela internet ao servidor do projeto e aos serviços de '
                'IA contratados por ele (hoje: NVIDIA, Groq e '
                'Pollinations): nomes de remédios, doses, instruções e, '
                'em alguns casos, fotos de documentos de saúde. Envie só '
                'o que for preciso. A leitura de receita e cartão por '
                'OCR acontece no servidor do projeto; quando o OCR não '
                'lê quem assinou a receita, a identificação do médico é '
                'lida pela IA do projeto sobre a mesma foto. A busca de '
                'endereço por CEP consulta o ViaCEP — confira o '
                'resultado antes de salvar.',
          ),
          row(
            'Backup e compartilhamento',
            'o arquivo de backup sai sempre criptografado com a senha '
                'que você escolhe no app — sem a senha, o conteúdo é '
                'irrecuperável. Guarde arquivo e senha em lugar seguro e '
                'não compartilhe. O cartão de emergência também traz '
                'dados pessoais quando você escolhe compartilhá-lo.',
          ),
          row(
            'Seus direitos',
            'a lei (art. 18 da LGPD) garante a você: acessar seus dados, '
                'corrigir erros, pedir a exclusão e saber como eles são '
                'usados. Para apagar tudo daqui, use “Apagar meus dados” '
                'na seção Dados e privacidade — o app volta a ser como '
                'numa primeira instalação, e a senha do cofre também é '
                'apagada (preferências do site, como a decisão sobre '
                'cookies e a ordem de registros acessados, ficam). Isso '
                'não apaga cópias que você já exportou nem o que já foi '
                'enviado a serviços externos.',
          ),
        ],
      ),
    );
  }
}

/// Consentimento específico e destacado para o tratamento de dados
/// sensíveis de saúde. Uma vez registrado ([grantedAt] != null), o
/// checkbox fica marcado e desabilitado — a revogação é feita apagando
/// os dados (“Apagar meus dados”).
class ConsentCheckbox extends StatelessWidget {
  const ConsentCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
    this.grantedAt,
  });

  final bool value;
  final ValueChanged<bool?>? onChanged;
  final DateTime? grantedAt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final locked = grantedAt != null;

    return Container(
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: colorScheme.primary.withValues(alpha: 0.7),
          width: 1.5,
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: CheckboxListTile(
          value: value,
          onChanged: locked ? null : onChanged,
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: const EdgeInsets.symmetric(horizontal: 8),
          checkboxShape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(4),
          ),
          title: Text(
            'Autorizo o tratamento dos meus dados sensíveis de saúde '
            '(tipo sanguíneo, alergias, condições crônicas, peso, altura, '
            'observações e contatos de emergência), conforme o aviso de '
            'privacidade acima.',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w700,
              height: 1.4,
            ),
          ),
          subtitle: locked
              ? Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'Consentimento registrado em '
                    '${DateFormat('dd/MM/yyyy HH:mm').format(grantedAt!.toLocal())}. '
                    'Para revogar, use “Apagar meus dados”.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onPrimaryContainer,
                    ),
                  ),
                )
              : null,
        ),
      ),
    );
  }
}
