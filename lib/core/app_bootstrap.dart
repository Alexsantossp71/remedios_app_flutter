import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalMaterialLocalizations, GlobalCupertinoLocalizations;
import 'package:provider/provider.dart';

import '../core/service_locator.dart';
import '../core/theme/app_theme.dart';
import '../models/emergency_contact.dart';
import '../providers/consultation_provider.dart';
import '../providers/doctor_provider.dart';
import '../providers/exam_provider.dart';
import '../providers/health_plan_provider.dart';
import '../providers/lab_result_provider.dart';
import '../providers/therapy_provider.dart';
import '../providers/user_profile_provider.dart';
import '../models/user_profile.dart';
import '../screens/landing/landing_screen.dart';
import '../screens/main_shell.dart';
import '../screens/terms_screen.dart';
import '../screens/profile/profile_setup_screen.dart';
import '../services/consultation_storage_service.dart';
import '../services/database_key/database_key_service.dart';
import '../services/database_key/database_key_store.dart';
import '../services/database_service.dart';
import '../services/doctor_storage_service.dart';
import '../services/exam_storage_service.dart';
import '../services/health_plan_storage_service.dart';
import '../services/lab_result_storage_service.dart';
import '../services/notification_service.dart';
import '../services/therapy_storage_service.dart';
import '../services/web_reminder_service.dart';
import '../widgets/boot_loader.dart';
import '../widgets/cookie_consent_banner.dart';
import '../widgets/database_unlock_gate.dart';
import 'boot/boot_steps.dart';

/// Bootstrap da app em diferentes modos.
///
/// Separado de `main.dart` para que [MainShell] possa chamar [exitDemoMode]
/// quando o usuário sai do demo, sem criar dependência circular com o
/// entry point.

/// Configuração comum de MaterialApp (tema, locale, semantics).
///
/// Único builder de MaterialApp do app (M7): as telas de entrada
/// (BootLoader, gate do cofre, convite de perfil, landing, Termos) e o
/// diário ([RemediosApp]) passam por aqui — tema, locale e delegates são
/// declarados UMA vez e nunca divergem.
///
/// [title] é contrato do E2E: apenas o diário ([RemediosApp]) define
/// 'Meus Remédios' como document.title — o helper do Playwright usa isso
/// para distinguir "shell renderizado" de "ainda nas telas de entrada"
/// (e2e/utils/helpers.ts). Telas de entrada NÃO passam title.
///
/// Locale único pt-BR (M10, ADR 0011): o público é nacional e não existe
/// tradução; `en-US` declarado sem tradução só produzia telas mistas.
MaterialApp _materialApp({required Widget home, String? title}) {
  return MaterialApp(
    title: title ?? '',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light(),
    darkTheme: AppTheme.dark(),
    themeMode: ThemeMode.system,
    locale: const Locale('pt', 'BR'),
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: const [Locale('pt', 'BR')],
    // Cookies só existem no navegador — no nativo o banner não é montado.
    home: CookieConsentGate(enabled: kIsWeb, child: home),
  );
}

/// Mostra o BootLoader — tela de carregamento com porcentagem (0–100%)
/// que roda em TODA abertura do app, web e nativo.
///
/// Ao chegar a 100% o carregamento PARA — não navega sozinho. Na própria
/// tela aparecem os botões:
/// - **Entrar** → [enterPersistentApp]: web leva à criação do cofre
///   ([runUnlockGate]) na primeira interação do app — seguida do convite
///   de preenchimento do perfil ([runFirstRunProfileSetup]) — ou abre o
///   app direto quando o cofre já está desbloqueado (espelho da chave);
///   nativo → [bootstrapApp] (cofre do SO resolve a chave);
/// - **Demo (não salva dados)** → [runDemoMode] (banco em memória).
void runBootLoader(NotificationService notifications) {
  runApp(
    _materialApp(
      home: BootLoader(
        steps: buildBootSteps(),
        onEnter: () => enterPersistentApp(notifications),
        onDemo: () => runDemoMode(notifications),
      ),
    ),
  );
}

/// Trata o botão **Entrar** do [BootLoader].
///
/// Web: se o aparelho já tem o cofre resolvido (espelho da chave em
/// localStorage), entra direto no app — nenhum prompt. Caso contrário
/// (primeira interação → criação do PIN; espelho ausente → desbloqueio;
/// material corrompido → recuperação), mostra o [DatabaseUnlockGate].
/// Nativo: o cofre do SO resolve a chave transparentemente.
void enterPersistentApp(NotificationService notifications) {
  if (kIsWeb) {
    final state = DatabaseKeyService.instance.webState;
    if (state == DatabaseKeyState.unlocked) {
      bootstrapApp(notifications);
      return;
    }
    runUnlockGate(notifications);
    return;
  }
  bootstrapApp(notifications);
}

/// Mostra o DatabaseUnlockGate — fluxo persistente com cofre criptográfico.
///
/// Quando o gate criou o cofre AGORA (primeira interação com o app neste
/// aparelho), a abertura continua com o convite de preenchimento do perfil
/// ([runFirstRunProfileSetup]) antes do diário. Desbloqueio por senha,
/// restauração de backup e auto-unlock vão direto ao [bootstrapApp] — o
/// banco já contém os dados do usuário (inclusive o perfil).
void runUnlockGate(NotificationService notifications) {
  runApp(
    _materialApp(
      home: DatabaseUnlockGate(
        onDatabaseReady: (bool vaultCreatedNow) {
          if (vaultCreatedNow) {
            runFirstRunProfileSetup(notifications);
            return;
          }
          bootstrapApp(notifications);
        },
      ),
    ),
  );
}

/// Mostra o convite de preenchimento do perfil — tela única exibida logo
/// depois da criação do cofre, na primeira interação com o app (web).
/// O usuário preenche os dados de saúde e cadastra contatos de emergência
/// (ambos salvos no banco pelo [bootstrapApp] assim que os providers sobem)
/// ou pula; de qualquer forma, a navegação seguinte é o diário (MainShell).
void runFirstRunProfileSetup(NotificationService notifications) {
  runApp(
    _materialApp(
      home: ProfileSetupScreen(
        onFinish: (UserProfile? profile, List<EmergencyContact> contacts) =>
            bootstrapApp(
              notifications,
              initialProfile: profile,
              initialContacts: contacts,
            ),
      ),
    ),
  );
}

/// Mostra a landing page de divulgação (`#/landing`) — rota de entrada para
/// visitantes que chegam por links de divulgação (redes sociais, WhatsApp,
/// cartão digital). Somente informativa: o botão "Abrir o app" (e os demais
/// CTAs) chamam [onEnterApp], que devolve o controle ao fluxo normal
/// ([runBootLoader]) — o BootLoader continua sendo a única porta de entrada
/// do aplicativo em si.
void runLanding({required VoidCallback onEnterApp}) {
  runApp(
    _materialApp(home: LandingScreen(onEnterApp: onEnterApp)),
  );
}

/// Mostra os Termos de Uso na rota pública `#/termos` — URL do documento
/// legal citada em lojas (a Play Store exige endereço acessível da
/// política), contratos e divulgação. O visitante chega direto no texto,
/// sem passar pelo BootLoader; "Abrir o app" na barra chama [onEnterApp],
/// devolvendo o controle ao fluxo normal.
///
/// Diferente da landing, o fragmento NÃO é limpo da URL: recarregar a
/// página (F5) deve permanecer nos Termos — é o endereço publicado.
void runTerms({required VoidCallback onEnterApp}) {
  runApp(
    _materialApp(home: TermsScreen(onEnterApp: onEnterApp)),
  );
}

/// Ativa o modo demo: banco em memória + dados mock, sem cofre.
/// O visitante explora a UI completa sem precisar criar senha.
void runDemoMode(NotificationService notifications) {
  DatabaseService.enableDemoMode();
  bootstrapApp(notifications);
}

/// Sai do modo demo: fecha banco em memória, desativa flag e volta para
/// o BootLoader (tela de % com os botões Entrar/Demo). Chamado pelo banner
/// "Sair do demo" no MainShell.
Future<void> exitDemoMode(NotificationService notifications) async {
  DatabaseService.disableDemoMode();
  await DatabaseService.instance.close();
  runBootLoader(notifications);
}

/// Inicializa os 7 providers, registra via MultiProvider e roda RemediosApp.
/// Chamado por [runFirstRunProfileSetup] (convite pós-cofre), por
/// [runUnlockGate]/[enterPersistentApp] e por [runDemoMode] para o demo.
///
/// [initialProfile] vem do convite de perfil da primeira interação: quando
/// não-nulo, é persistido no banco logo após a inicialização dos providers
/// — antes do primeiro frame do app, para que a aba Perfil já mostre os
/// dados. Nulo = usuário pulou o convite (nada é gravado).
///
/// [initialContacts] são os contatos de emergência cadastrados no convite;
/// são gravados independentemente do perfil (o usuário pode preencher só os
/// contatos e pular o formulário de saúde).
Future<void> bootstrapApp(
  NotificationService notifications, {
  UserProfile? initialProfile,
  List<EmergencyContact> initialContacts = const [],
}) async {
  final therapyProvider = TherapyProvider(
    notifications: notifications,
    storage: sl<TherapyStorageService>(),
  );
  final doctorProvider = DoctorProvider(storage: sl<DoctorStorageService>());
  final consultationProvider = ConsultationProvider(
    storage: sl<ConsultationStorageService>(),
  );
  final examProvider = ExamProvider(storage: sl<ExamStorageService>());
  final labResultProvider = LabResultProvider(
    storage: sl<LabResultStorageService>(),
  );
  final healthPlanProvider = HealthPlanProvider(
    storage: sl<HealthPlanStorageService>(),
  );
  final userProfileProvider = UserProfileProvider(
    dbService: sl<DatabaseService>(),
  );
  await therapyProvider.initialize();
  await doctorProvider.initialize();
  await consultationProvider.initialize();
  await examProvider.initialize();
  await labResultProvider.initialize();
  await healthPlanProvider.initialize();
  await userProfileProvider.initialize();

  // Primeira interação (cofre recém-criado): persiste o perfil preenchido
  // no convite — ou nada, quando o usuário pulou. Os contatos de emergência
  // cadastrados no convite são gravados mesmo sem perfil preenchido.
  if (initialProfile != null) {
    await userProfileProvider.saveProfile(initialProfile);
  }
  for (final contact in initialContacts) {
    await userProfileProvider.addEmergencyContact(contact);
  }

  WebReminderService.instance.attach(therapyProvider);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: therapyProvider),
        ChangeNotifierProvider.value(value: doctorProvider),
        ChangeNotifierProvider.value(value: consultationProvider),
        ChangeNotifierProvider.value(value: examProvider),
        ChangeNotifierProvider.value(value: labResultProvider),
        ChangeNotifierProvider.value(value: healthPlanProvider),
        ChangeNotifierProvider.value(value: userProfileProvider),
      ],
      child: const RemediosApp(),
    ),
  );
}

class RemediosApp extends StatelessWidget {
  const RemediosApp({super.key});

  @override
  Widget build(BuildContext context) {
    // M7: mesma configuração das telas de entrada — um só MaterialApp.
    // title é exclusivo do diário: contrato do E2E (ver _materialApp).
    // Mesmo gate das telas de entrada: se o visitante chega ao diário sem
    // ter decidido sobre cookies (entrou antes de decidir), o banner o
    // segue até a decisão.
    return _materialApp(home: const MainShell(), title: 'Meus Remédios');
  }
}
