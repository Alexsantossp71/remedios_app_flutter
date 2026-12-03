import 'dart:ui' show SemanticsRole;

import 'package:material_ui/material_ui.dart';

import '../core/app_bootstrap.dart';
import '../core/design/app_shell.dart';
import '../core/design/app_tokens.dart';
import '../core/service_locator.dart';
import '../services/database_key/database_key_service.dart';
import '../services/database_key/vault_lock.dart';
import '../services/database_service.dart';
import '../services/notification_service.dart';
import '../services/recent_registries_service.dart';
import '../widgets/create_choice_sheet.dart';
import 'consultations_screen.dart';
import 'create_flows.dart';
import 'profile_screen.dart';
import 'registry_open.dart';
import 'today_screen.dart';
import 'treatments_screen.dart';

/// Shell principal V4: 4 abas (Hoje, Tratamentos, Consultas, Perfil) com o
/// FAB central que abre o menu de cadastro com TODAS as funcionalidades —
/// Medicamento, Consulta, Exame, Laudo, Plano de saúde e Médico —, cada uma
/// perguntando manual × foto quando existe leitura por IA. Em telas largas
/// (>= 900px) a navegação vira uma barra lateral com abas principais e
/// atalhos de Registros (Médicos, Exames, Resultados de laboratório, Planos
/// e convênios, Progresso) na mesma disposição, sem cabeçalhos de seção.
/// Os Registros abrem DENTRO do shell — a lateral permanece visível como
/// nas abas — e esse é o padrão de toda a versão desktop: o card "Meus
/// cadastros" do Perfil abre pelo mesmo caminho (MainShellScope). No mobile
/// as telas seguem como rota de página inteira.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

/// Como o usuário quer cadastrar um domínio que tem leitura de foto:
/// preencher no dedo ou deixar a IA ler a imagem para conferência.
enum _CreationMode { manual, photo }

class _MainShellState extends State<MainShell>
    with SingleTickerProviderStateMixin {
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    // Ordem dos Registros pelo uso recente: carrega o que foi aberto em
    // sessões anteriores (localStorage no web). Ao chegar, a notificação
    // reconstrói a lateral e o card "Meus cadastros" na ordem nova.
    RecentRegistriesService.instance.load();
  }

  @override
  void dispose() {
    // A shell é desmontada em trocas de árvore reais ("Sair do demo",
    // "Bloquear cofre", "Apagar meus dados") — sem o dispose o controller
    // vazava no SchedulerBinding.
    _tabFade.dispose();
    super.dispose();
  }

  /// Tela de Registros aberta no espaço de conteúdo (desktop): null mostra
  /// as abas normais; um [RegistryPage] mostra aquela tela com a barra
  /// lateral intacta — mesmo padrão das abas.
  RegistryPage? _openRegistryPage;

  static const _breakpoint = 900.0;

  /// Crossfade calmo entre abas (fim do corte seco do IndexedStack).
  late final AnimationController _tabFade = AnimationController(
    vsync: this,
    duration: AppDurations.medium,
    value: 1,
  );

  void _switchTab(int index) {
    if (_openRegistryPage == null && index == _selectedIndex) return;
    setState(() {
      _selectedIndex = index;
      _openRegistryPage = null;
    });
    _tabFade.forward(from: 0);
  }

  /// Padrão desktop: Registros abrem como as abas — o conteúdo troca e a
  /// barra lateral segue na tela. Qualquer aba principal fecha o registro
  /// aberto (é o "voltar" natural). A abertura entra na ordem de uso
  /// recente (persistida — sobrevive a fechar o app).
  void _openRegistry(RegistryPage page) {
    RecentRegistriesService.instance.record(page);
    if (_openRegistryPage == page) return;
    setState(() => _openRegistryPage = page);
    _tabFade.forward(from: 0);
  }

  /// Bloqueia o cofre (web): descarta a chave da sessão e o espelho do
  /// aparelho — o gate volta a pedir o PIN, inclusive depois de fechar e
  /// reabrir a aba. Confirma antes: é a ação que encerra esta sessão de
  /// uso. Nativo não tem bloqueio manual (o cofre do SO resolve a chave
  /// de forma transparente).
  Future<void> _lockVault() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Bloquear o cofre?'),
        content: const Text(
          'O app volta à tela de desbloqueio e o PIN volta a ser pedido '
          'para reabrir neste navegador — inclusive depois de fechar e '
          'abrir a aba de novo. Seus dados continuam salvos e '
          'criptografados.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Bloquear'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    DatabaseKeyService.instance.lockVault();
    enterPersistentApp(sl<NotificationService>());
  }

  static const _destinations = [
    (icon: Icons.today_outlined, selectedIcon: Icons.today, label: 'Hoje'),
    (
      icon: Icons.medication_outlined,
      selectedIcon: Icons.medication,
      label: 'Tratamentos',
    ),
    (
      icon: Icons.calendar_month_outlined,
      selectedIcon: Icons.calendar_month,
      label: 'Consultas',
    ),
    (icon: Icons.person_outline, selectedIcon: Icons.person, label: 'Perfil'),
  ];

  static const _pages = <Widget>[
    TodayScreen(),
    TreatmentsScreen(),
    ConsultationsScreen(),
    ProfileScreen(),
  ];

  // ── Cadastros pelo menu central ─────────────────────────────────────
  //
  // Todo domínio com leitura de foto PERGUNTA antes (manual × foto) —
  // escolhido o caminho, o fluxo compartilhado de create_flows.dart roda
  // igual ao da tela correspondente.

  /// Respira entre fechar uma folha e abrir o próximo diálogo (o scrim
  /// precisa terminar de baixar antes de a próxima rota subir).
  Future<void> _settleSheet() async {
    await Future<void>.delayed(AppDurations.fast);
  }

  Future<void> _createTreatment() async {
    final mode = await showCreateChoiceSheet<_CreationMode>(
      context,
      title: 'Novo medicamento',
      options: [
        const CreateChoiceOption(
          value: _CreationMode.manual,
          icon: Icons.edit_outlined,
          title: 'Digitar manualmente',
          subtitle: 'Preencha nome, dosagem e horários no formulário.',
        ),
        const CreateChoiceOption(
          value: _CreationMode.photo,
          icon: Icons.photo_camera_outlined,
          title: 'Usar foto da receita',
          subtitle:
              'A IA lê a receita e você confere cada medicamento antes de '
              'salvar.',
        ),
      ],
    );
    if (mode == null || !mounted) return;
    await _settleSheet();
    if (!mounted) return;
    if (mode == _CreationMode.manual) {
      await createTreatmentManually(context);
    } else {
      await createTreatmentFromPrescription(context);
    }
  }

  Future<void> _createConsultation() async {
    await createConsultation(context);
  }

  Future<void> _createExam() async {
    await createExam(context);
  }

  Future<void> _createLabResult() async {
    final mode = await showCreateChoiceSheet<_CreationMode>(
      context,
      title: 'Novo laudo',
      options: [
        const CreateChoiceOption(
          value: _CreationMode.manual,
          icon: Icons.edit_outlined,
          title: 'Digitar manualmente',
          subtitle: 'Informe laboratório, data e os valores dos marcadores.',
        ),
        const CreateChoiceOption(
          value: _CreationMode.photo,
          icon: Icons.photo_camera_outlined,
          title: 'Ler foto com IA',
          subtitle:
              'A IA transcreve os valores impressos para você conferir e '
              'salvar.',
        ),
      ],
    );
    if (mode == null || !mounted) return;
    await _settleSheet();
    if (!mounted) return;
    if (mode == _CreationMode.manual) {
      await createLabResultManually(context);
    } else {
      await createLabResultFromPhoto(context);
    }
  }

  Future<void> _createHealthPlan() async {
    // O módulo de planos já tem a folha própria (foto do cartão × manual) —
    // é ela a entrada canônica.
    await addHealthPlan(context);
  }

  Future<void> _createDoctor() async {
    final mode = await showCreateChoiceSheet<_CreationMode>(
      context,
      title: 'Novo médico',
      options: [
        const CreateChoiceOption(
          value: _CreationMode.manual,
          icon: Icons.edit_outlined,
          title: 'Digitar manualmente',
          subtitle: 'Nome, especialidade, contato e endereço.',
        ),
        const CreateChoiceOption(
          value: _CreationMode.photo,
          icon: Icons.photo_camera_outlined,
          title: 'Foto da receita',
          subtitle:
              'A IA identifica quem assinou (nome e CRM) para você conferir.',
        ),
      ],
    );
    if (mode == null || !mounted) return;
    await _settleSheet();
    if (!mounted) return;
    if (mode == _CreationMode.manual) {
      await createDoctorManually(context);
    } else {
      await createDoctorFromPrescription(context);
    }
  }

  Future<void> _openCreateMenu() async {
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Fechar menu de cadastro',
      barrierColor: Colors.black38,
      transitionDuration: AppDurations.medium,
      pageBuilder: (dialogContext, _, __) => _RadialCreateMenu(
        onTreatment: _createTreatment,
        onConsultation: _createConsultation,
        onExam: _createExam,
        onLabResult: _createLabResult,
        onHealthPlan: _createHealthPlan,
        onDoctor: _createDoctor,
      ),
    );
  }

  // ── Build ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= _breakpoint;

    // Abas vivem no IndexedStack; um Registro aberto troca o conteúdo e a
    // lateral segue na tela. O fade calmo vale para ambos (mesma
    // controller _tabFade).
    final openRegistry = _openRegistryPage;
    final content = openRegistry == null
        ? IndexedStack(index: _selectedIndex, children: _pages)
        : openRegistry.screen;

    return Scaffold(
      // AppShell pinta o brilho radial teal do PWA atrás de todas as abas.
      // Demo mode: banner no topo avisando que dados não persistem.
      body: isWide
          ? MainShellScope(
              openRegistry: _openRegistry,
              child: Row(
                children: [
                  _buildSidebar(),
                  const VerticalDivider(width: 1, thickness: 1),
                  Expanded(
                    child: _wrapWithDemoBannerIfNeeded(
                      FadeTransition(opacity: _tabFade, child: content),
                    ),
                  ),
                ],
              ),
            )
          : _wrapWithDemoBannerIfNeeded(
              FadeTransition(opacity: _tabFade, child: content),
            ),
      // Desktop: botão "Cadastrar" vive na própria barra lateral. Não
      // precisamos de um segundo FAB floating — era redundante e obstruía
      // conteúdo no rodapé. Mobile: mantém endFloat (não há lateral).
      // Design audit: FAB oculto na aba Perfil (índice 3) — não há ação
      // de criação óbvia no perfil, e o FAB sobrepondo campos de formulário
      // é falha de UX. Nas outras 3 abas (Hoje, Tratamentos, Consultas)
      // o FAB abre o menu radial de cadastro.
      floatingActionButton: (isWide || _selectedIndex == 3)
          ? null
          : FloatingActionButton(
              tooltip: 'Cadastrar',
              shape: const CircleBorder(),
              onPressed: _openCreateMenu,
              child: const Icon(Icons.add),
            ),
      // Design audit: FAB endFloat (canto direito) em vez de centerDocked.
      // Antes: FAB central sobreposte conteúdo em todas as telas (dose
      // subtitle, instructions, histórico, tipo sanguíneo). Agora: FAB
      // no canto direito — menos invasivo, padrão Material 3.
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      bottomNavigationBar: isWide ? null : _buildBottomBar(),
    );
  }

  /// Envolve o conteúdo com o banner demo se [DatabaseService.demoMode]
  /// estiver ativo. Caso contrário, retorna apenas AppShell com o conteúdo.
  Widget _wrapWithDemoBannerIfNeeded(Widget content) {
    if (!DatabaseService.demoMode) {
      return AppShell(child: content);
    }
    return Column(
      children: [
        const _DemoBanner(),
        Expanded(child: AppShell(child: content)),
      ],
    );
  }

  /// Barra lateral do desktop: CTA de cadastro e todos os itens (abas
  /// principais e atalhos de Registros) na MESMA disposição — sem
  /// cabeçalhos de seção e sem chevron. Registros abrem DENTRO do shell
  /// (lateral permanece), no mesmo idioma visual das abas.
  ///
  /// Semântica: cada item de ABA é role=tab (mesmo contrato acessível do
  /// NavigationRail que este widget substituiu — o E2E navega por
  /// getByRole('tab')). Os atalhos de Registros ficam com role=button,
  /// por isso o contêiner NÃO é um tabBar (o assert de debug do Flutter
  /// exige que todo filho de um tabBar seja tab).
  Widget _buildSidebar() {
    return Material(
      type: MaterialType.transparency,
      child: SizedBox(
        width: 248,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Tooltip(
                message: 'Cadastrar',
                child: FilledButton.tonalIcon(
                  onPressed: _openCreateMenu,
                  icon: const Icon(Icons.add),
                  label: const Text('Cadastrar'),
                ),
              ),
            ),
            Expanded(
              // Ouve o serviço de uso recente: a ordem persistida chega
              // async no boot e qualquer abertura troca as posições.
              child: ListenableBuilder(
                listenable: RecentRegistriesService.instance,
                builder: (context, _) => ListView(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                  children: [
                    for (var i = 0; i < 3; i++)
                      _SidebarNavItem(
                        icon: _destinations[i].icon,
                        selectedIcon: _destinations[i].selectedIcon,
                        label: _destinations[i].label,
                        selected:
                            _openRegistryPage == null && _selectedIndex == i,
                        onTap: () => _switchTab(i),
                      ),
                    // Respiro entre o grupo de abas e os atalhos de
                    // Registros — sem virar cabeçalho de seção.
                    const SizedBox(height: 8),
                    // Ordem pelo uso recente (persistida entre sessões):
                    // o que você abriu por último vem primeiro, os demais
                    // seguem na ordem canônica. Reage a aberturas feitas
                    // por qualquer caminho (card do Perfil, links cruzados).
                    for (final page
                        in RecentRegistriesService.instance.orderedPages)
                      _SidebarNavItem(
                        icon: page.icon,
                        label: page.label,
                        selected: _openRegistryPage == page,
                        onTap: () => _openRegistry(page),
                        buttonSemantics: true,
                      ),
                  ],
                ),
              ),
            ),
            const Divider(height: 1, indent: 16, endIndent: 16),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: _SidebarNavItem(
                icon: _destinations[3].icon,
                selectedIcon: _destinations[3].selectedIcon,
                label: _destinations[3].label,
                selected: _openRegistryPage == null && _selectedIndex == 3,
                onTap: () => _switchTab(3),
              ),
            ),
            // Bloqueio manual do cofre — só no web, com o cofre já
            // criado/desbloqueado e fora do modo demo (que não usa o
            // cofre e não pode apagar o espelho do aparelho real).
            if (VaultLock.isAvailable)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: _SidebarNavItem(
                  icon: Icons.lock_outline,
                  label: 'Bloquear cofre',
                  selected: false,
                  onTap: _lockVault,
                  buttonSemantics: true,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar() {
    return BottomAppBar(
      // Design audit: sem notch central (FAB agora é endFloat).
      shape: const AutomaticNotchedShape(
        RoundedRectangleBorder(),
        RoundedRectangleBorder(
          borderRadius: BorderRadius.only(topLeft: Radius.circular(20)),
        ),
      ),
      notchMargin: 8,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          for (var i = 0; i < _destinations.length; i++)
            _NavItem(
              icon: _destinations[i].icon,
              selectedIcon: _destinations[i].selectedIcon,
              label: _destinations[i].label,
              selected: _selectedIndex == i,
              onTap: () => _switchTab(i),
            ),
        ],
      ),
    );
  }
}

/// Item da barra inferior com alvo de toque folgado e rótulo em linha única.
class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = selected
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;

    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                height: 32,
                width: 56,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    AnimatedContainer(
                      duration: AppDurations.medium,
                      curve: AppCurves.emphasized,
                      width: selected ? 56 : 0,
                      height: 30,
                      decoration: BoxDecoration(
                        color: selected
                            ? theme.colorScheme.primaryContainer
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    Icon(
                      selected ? selectedIcon : icon,
                      color: color,
                      size: 22,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontSize: 11.5,
                  height: 1.15,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Item da barra lateral: MESMA disposição para abas e atalhos de
/// Registros — seleção em pill (mesmo idioma visual da barra inferior do
/// mobile), sem chevron e sem cabeçalho de seção. Semântica: abas usam
/// role=tab (contrato do E2E, que navega por getByRole('tab')); atalhos
/// de Registros usam button=true (a enum SemanticsRole não tem "button").
class _SidebarNavItem extends StatelessWidget {
  const _SidebarNavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.selectedIcon,
    this.buttonSemantics = false,
  });

  final IconData icon;

  /// Ícone quando selecionado; ausente => usa [icon] sempre.
  final IconData? selectedIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// true nos atalhos de Registros: Semantics(button) em vez de role=tab.
  final bool buttonSemantics;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selected = this.selected;
    final contentColor = selected
        ? theme.colorScheme.onSecondaryContainer
        : theme.colorScheme.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: MergeSemantics(
        child: Semantics(
          role: buttonSemantics ? null : SemanticsRole.tab,
          button: buttonSemantics,
          selected: selected,
          label: label,
          child: Material(
            color: selected
                ? theme.colorScheme.secondaryContainer
                : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Icon(
                      selected ? (selectedIcon ?? icon) : icon,
                      size: 20,
                      color: contentColor,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 2,
                        style: theme.textTheme.labelLarge?.copyWith(
                          height: 1.2,
                          fontWeight: FontWeight.w600,
                          color: contentColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Menu de cadastro do FAB central: as seis pétalas brotam do botão com
/// stagger — o gesto memorável de criar algo novo no app, agora com todos
/// os domínios e com os caminhos de foto lida por IA no mesmo lugar.
class _RadialCreateMenu extends StatelessWidget {
  const _RadialCreateMenu({
    required this.onTreatment,
    required this.onConsultation,
    required this.onExam,
    required this.onLabResult,
    required this.onHealthPlan,
    required this.onDoctor,
  });

  final VoidCallback onTreatment;
  final VoidCallback onConsultation;
  final VoidCallback onExam;
  final VoidCallback onLabResult;
  final VoidCallback onHealthPlan;
  final VoidCallback onDoctor;

  Future<void> _pick(BuildContext context, VoidCallback action) async {
    Navigator.of(context).pop();
    // Pequeno atraso para o scrim fechar antes do próximo diálogo subir.
    await Future<void>.delayed(AppDurations.fast);
    action();
  }

  @override
  Widget build(BuildContext context) {
    final options = [
      (
        icon: Icons.medication_rounded,
        label: 'Medicamento',
        action: onTreatment,
        stagger: 0.0,
      ),
      (
        icon: Icons.calendar_month_rounded,
        label: 'Consulta',
        action: onConsultation,
        stagger: 0.1,
      ),
      (
        icon: Icons.science_rounded,
        label: 'Exame',
        action: onExam,
        stagger: 0.2,
      ),
      (
        icon: Icons.description_rounded,
        label: 'Laudo',
        action: onLabResult,
        stagger: 0.3,
      ),
      (
        icon: Icons.health_and_safety_rounded,
        label: 'Plano de saúde',
        action: onHealthPlan,
        stagger: 0.4,
      ),
      (
        icon: Icons.medical_services_rounded,
        label: 'Médico',
        action: onDoctor,
        stagger: 0.5,
      ),
    ];

    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 96),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final option in options)
              _RadialOption(
                icon: option.icon,
                label: option.label,
                onTap: () => _pick(context, option.action),
                stagger: option.stagger,
              ),
          ],
        ),
      ),
    );
  }
}

class _RadialOption extends StatelessWidget {
  const _RadialOption({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.stagger,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// Fração da animação (0..1) em que esta pétala começa a aparecer.
  final double stagger;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: AppDurations.medium,
        curve: Interval(stagger, 1, curve: AppCurves.emphasized),
        builder: (context, value, child) => Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, 24 * (1 - value)),
            child: Transform.scale(scale: 0.6 + 0.4 * value, child: child),
          ),
        ),
        child: FilledButton.tonalIcon(
          onPressed: onTap,
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.surface,
            foregroundColor: Theme.of(context).colorScheme.primary,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.xl),
            ),
            elevation: 4,
          ),
          icon: Icon(icon),
          label: Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
      ),
    );
  }
}

/// Banner fixo no topo quando [DatabaseService.demoMode] está ativo.
///
/// Avisa ao visitante que os dados não persistem (banco em memória) e
/// oferece botão "Sair do demo" que volta para o BootLoader (tela de % com
/// os botões Entrar/Demo).
class _DemoBanner extends StatelessWidget {
  const _DemoBanner();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.tertiaryContainer,
      elevation: 4,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Icon(
                Icons.science_outlined,
                size: 18,
                color: theme.colorScheme.onTertiaryContainer,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Modo demo — dados não persistem ao fechar a aba.',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onTertiaryContainer,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => exitDemoMode(sl<NotificationService>()),
                style: TextButton.styleFrom(
                  foregroundColor: theme.colorScheme.onTertiaryContainer,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                child: const Text('Sair do demo'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
