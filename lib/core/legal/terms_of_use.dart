/// Termos de Uso do Remédio na Hora — fonte única do texto exibido na
/// tela [TermsScreen] e replicado (com os dados de identificação do
/// responsável completos) em `docs/legal/termos-de-uso.md`.
///
/// O texto é estruturado em dados para que a tela apenas renderize — sem
/// interpolação dinâmica, sem exceções de conteúdo por plataforma — e para
/// que os testes possam verificar seções específicas pelo título.
///
/// Base legal utilizada (normas vigentes no Brasil):
/// - LGPD — Lei nº 13.709/2018 (dados pessoais; art. 18: direitos do titular);
/// - CDC — Lei nº 8.078/1990 (relação de consumo; art. 49: arrependimento);
/// - Marco Civil da Internet — Lei nº 12.965/2014 (uso da internet).
library;

/// Identificação pública do responsável — o nome do perfil GitHub do projeto
/// é o canal de contato hoje publicado. Ao cadastrar domínio próprio e
/// e-mail de suporte (item 3 do plano de venda), atualize aqui e em
/// `docs/legal/termos-de-uso.md`.
const String kResponsibleName = 'Alexsantossp71';
const String kResponsibleContact = 'github.com/Alexsantossp71';

const String kTermsVersion = 'v1.0';
const String kTermsUpdated = 'Dezembro de 2026';

class LegalSection {
  const LegalSection(this.heading, this.paragraphs);

  final String heading;
  final List<String> paragraphs;
}

const List<LegalSection> kTermsOfUse = [
  LegalSection('1. Sobre o aplicativo e aceitação', [
    'O Remédio na Hora é um aplicativo de gestão pessoal de medicamentos e '
        'informações de saúde, desenvolvido e operado de forma independente '
        'por $kResponsibleName (o "Responsável"). Estas regras regulam o uso '
        'do aplicativo, disponibilizado para web e demais plataformas em que '
        'venha a ser publicado.',
    'Ao criar seu cofre, usar o modo demo ou interagir com qualquer recurso '
        'do aplicativo, você declara que leu, entendeu e concorda com estes '
        'Termos de Uso. Se não concordar com qualquer cláusula, não utilize o '
        'aplicativo.',
  ]),
  LegalSection('2. Aviso de saúde — leia com atenção', [
    'O Remédio na Hora é uma ferramenta de organização pessoal. Ele NÃO é um '
        'dispositivo médico, não tem registro na Anvisa, não faz diagnóstico, '
        'não prescreve, não ajusta doses e não substitui a avaliação de '
        'médico, farmacêutico ou qualquer profissional de saúde.',
    'Nunca inicie, altere ou suspenda um medicamento com base apenas em '
        'informações do aplicativo. Horários, doses e intervalos exibidos '
        'refletem o que você cadastrou — verifique sempre a receita original '
        'e a orientação do seu profissional de saúde.',
    'Em emergência, procure imediatamente os serviços de urgência ou ligue '
        '192 (SAMU). Use o cartão de emergência do aplicativo como apoio para '
        'informar quem atende você.',
  ]),
  LegalSection('3. Recursos com inteligência artificial', [
    'O aplicativo oferece funcionalidades assistidas por IA e leitura '
        'automática de texto (OCR): leitura de receitas por foto, consultas '
        'de interações entre medicamentos e sugestões de horários. Essas '
        'funcionalidades são auxiliares e podem errar, omitir ou interpretar '
        'de forma incompleta — por isso o resultado é sempre apresentado para '
        'sua conferência antes de qualquer cadastro.',
    'Ao acionar um recurso de IA, você autoriza o processamento do conteúdo '
        'necessário àquela operação (por exemplo, a imagem da receita ou os '
        'nomes dos medicamentos) por serviços de tecnologia contratados para '
        'esse fim. Essa autorização é opcional: você pode usar o aplicativo '
        'cadastrando tudo manualmente.',
    'Não fotografe nem envie documentos que contenham informações de '
        'terceiros sem autorização, e revise o resultado antes de salvar — a '
        'responsabilidade pela conferência do conteúdo cadastrado é sua.',
  ]),
  LegalSection('4. Seus dados e privacidade (LGPD)', [
    'Seus dados ficam armazenados apenas no seu aparelho, dentro de um banco '
        'de dados criptografado protegido pelo seu PIN. O aplicativo não '
        'possui cadastro em servidor, não mantém contas de usuário e não '
        'publica seus dados na internet.',
    'Tratamos dados pessoais somente com base no seu consentimento (art. 7º, '
        'I, da Lei nº 13.709/2018 — LGPD), que você concede ao concordar com o '
        'aviso de privacidade no aplicativo e pode revogar a qualquer momento '
        'apagando seus dados. Cookies e armazenamento local do navegador são '
        'usados apenas para preferências e funcionamento — nunca para '
        'rastreamento publicitário.',
    'Você tem os direitos do art. 18 da LGPD — confirmação de tratamento, '
        'acesso, correção, portabilidade, anonimização, informação sobre '
        'compartilhamento e revogação do consentimento, entre outros. As '
        'telemetrias de erro são opcionais, dependem do seu aceite no banner '
        'de cookies e são redacionadas antes do envio para remover dados '
        'pessoais e de saúde.',
  ]),
  LegalSection('5. Uso adequado do aplicativo', [
    'Você se compromete a usar o aplicativo de forma lícita e apenas para '
        'gestão de tratamento próprio ou de pessoas sob sua responsabilidade '
        'legal, com a autorização delas.',
    'É proibido: revender ou redistribuir o aplicativo; tentar desmontar, '
        'descompilar ou burlar a criptografia e os mecanismos de segurança; '
        'sobrecarregar ou atacar os serviços conectados; usar os recursos de '
        'IA para finalidades ilícitas.',
    'Guarde seu PIN e sua senha de recuperação em segurança. Sem eles, não '
        'há como acessar os dados cifrados — e o Responsável não tem como '
        'recuperar, redefinir ou extrair conteúdo de um cofre cuja chave não '
        'possui.',
  ]),
  LegalSection('6. Backup e troca de aparelho', [
    'Os dados não são sincronizados entre aparelhos ou navegadores. Ao '
        'trocar de aparelho, limpar dados do navegador ou reinstalar o '
        'aplicativo, use o recurso de backup: exporte o arquivo no aparelho '
        'antigo e restaure no novo.',
    'O backup é exportado sob sua responsabilidade — guarde o arquivo em '
        'local seguro, pois ele contém suas informações de saúde cifradas '
        'com a sua senha.',
  ]),
  LegalSection('7. Propriedade intelectual', [
    'O aplicativo, seu nome, sua interface, seu código-fonte e sua '
        'identidade visual pertencem ao Responsável e são protegidos pela '
        'legislação brasileira de direitos autorais (Lei nº 9.610/1998) e de '
        'marcas. O uso conforme estes Termos não transfere qualquer direito '
        'de propriedade para você.',
  ]),
  LegalSection('8. Limitação de responsabilidade', [
    'O aplicativo é oferecido no estado em que se encontra ("as is"), com '
        'esforço razoável para funcionar corretamente. Na medida permitida '
        'pela lei, o Responsável não responde por danos decorrentes de: '
        'informações cadastradas incorretamente por você; decisões clínicas '
        'tomadas sem consulta a profissional de saúde; falha do aparelho, do '
        'navegador ou de serviços de terceiros (incluindo os provedores de '
        'IA); perda de dados por ausência de backup; ou uso do aplicativo em '
        'desacordo com estes Termos.',
    'Nada nestes Termos exclui ou limita responsabilidade que a lei não '
        'permita excluir — em relação de consumo, são nulas as cláusulas que '
        'exonerem integralmente o fornecedor (art. 51 do CDC, Lei nº '
        '8.078/1990).',
  ]),
  LegalSection('9. Disponibilidade, suporte e alterações', [
    'O Responsável se esforça para manter o aplicativo disponível, mas não '
        'garante operação ininterrupta: recursos conectados dependem de '
        'serviços de terceiros e podem ficar temporariamente indisponíveis '
        'sem aviso prévio.',
    'Dúvidas, suporte, exercício de direitos e notificações podem ser '
        'encaminhados pelo canal de contato do Responsável: '
        '$kResponsibleContact.',
    'Estes Termos podem ser atualizados para refletir novas funcionalidades '
        'ou exigências legais. A versão e a data de atualização constam no '
        'rodapé desta tela; mudanças relevantes serão indicadas dentro do '
        'próprio aplicativo. Ao continuar usando após a atualização, você '
        'aceita a nova versão.',
  ]),
  LegalSection('10. Custo e direito de arrependimento', [
    'A versão atual do aplicativo é gratuita e completa, sem cobrança ou '
        'assinatura. Caso recursos pagos sejam criados no futuro, as '
        'condições de preço serão informadas antes da compra.',
    'Comprou pela internet e não ficou satisfeito? É garantido o direito de '
        'arrependimento: até 7 (sete) dias após a contratação, você pode '
        'cancelar e recuperar integralmente o valor pago (art. 49 do CDC), '
        'pelo canal de contato do Responsável.',
  ]),
  LegalSection('11. Exclusão de dados e encerramento', [
    'Você pode encerrar o uso a qualquer momento. A opção "Apagar meus '
        'dados", no perfil do aplicativo, exclui permanentemente o banco '
        'criptografado deste aparelho e revoga os consentimentos concedidos. '
        'Sem cópia de backup feita por você, os dados não podem ser '
        'recuperados — inclusive pelo Responsável, que jamais os teve.',
  ]),
  LegalSection('12. Legislação e foro', [
    'Estes Termos são regidos pelas leis da República Federativa do Brasil, '
        'em especial o CDC (Lei nº 8.078/1990), a LGPD (Lei nº 13.709/2018) '
        'e o Marco Civil da Internet (Lei nº 12.965/2014).',
    'Em relação de consumo, qualquer controvérsia será processada no foro do '
        'domicílio do consumidor (art. 101, I, do CDC). Fora dela, fica '
        'eleito o foro do domicílio do Responsável.',
  ]),
];
