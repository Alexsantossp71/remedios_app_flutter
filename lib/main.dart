import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show SystemChannels;
import 'package:flutter/widgets.dart';
import 'package:flutter_web_plugins/url_strategy.dart' show setUrlStrategy;
import 'package:intl/date_symbol_data_local.dart';

import 'core/app_bootstrap.dart';
import 'core/error_trap.dart' show installErrorTrap;
import 'core/landing_route.dart';
import 'core/observability.dart';
import 'core/service_locator.dart';
import 'services/cookie_consent_service.dart';
import 'services/notification_service.dart';

// Re-export para que testes e integration tests que importam main.dart
// continuem tendo acesso a RemediosApp e bootstrapApp (agora em
// app_bootstrap.dart).
export 'core/app_bootstrap.dart' show RemediosApp, bootstrapApp;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('pt_BR');

  // P1-5: Flutter web defaulta para semantics OFF até o usuário clicar no
  // botão "Enable accessibility" do canto do canvas. Para um app de saúde
  // onde o público-alvo inclui idosos, baixa visão e usuários de screen
  // reader (VoiceOver/NVDA), isso é gap de acessibilidade.
  if (kIsWeb) {
    await SystemChannels.accessibility.send('enable');

    // URLs publicadas (#/landing e #/termos): sem isso, a engine web
    // "envelopa" a entrada de histórico na inicialização e limpa o
    // fragmento da URL (replaceState para o pathname) — o F5 em #/termos
    // cairia no BootLoader em vez dos Termos, quebrando o requisito da
    // Play Store (URL pública e estável da política). Com estratégia nula
    // a framework não toca na URL: o fragmento fica intacto e quem decide
    // o que fazer com ele é o app (landing limpa; termos mantém).
    setUrlStrategy(null);
  }

  setupServiceLocator();

  // Consentimento de cookies (web): carrega a decisão persistida ANTES de
  // subir qualquer árvore — o banner do [CookieConsentGate] e o gate de
  // telemetria do [setupObservability] dependem dela.
  await CookieConsentService.instance.load();

  // Telemetria de erros só inicializa com DSN no build E consentimento
  // "Aceitar todos" — decisão pendente ou "apenas essenciais" = nada sai.
  await setupObservability(consent: CookieConsentService.instance.decision);

  // M3: capturador global de erros independente do Sentry — buffer em
  // memória + arquivo rotativo local, sempre ativo. Instalado DEPOIS do
  // Sentry: os handlers anteriores são encadeados, então quando a
  // telemetria está ativa o erro segue para ela também; quando não, nada
  // se perde — o trap guarda a trilha local para diagnóstico.
  installErrorTrap();

  final notifications = sl<NotificationService>();
  await notifications.init();

  // Link de divulgação (#/landing): visitante que chega por um post, WhatsApp
  // ou cartão digital cai na página de apresentação em vez do BootLoader.
  // O fragmento já é limpo da URL (sem recarregar) para que um F5 depois de
  // "Abrir o app" caia direto no aplicativo — não na landing de novo.
  if (isLandingUrl()) {
    clearPublicFragment();
    runLanding(onEnterApp: () => runBootLoader(notifications));
    return;
  }

  // Termos de Uso públicos (#/termos): endereço do documento legal citado
  // em lojas e divulgação — o visitante lê o texto sem passar pelo
  // BootLoader. O fragmento permanece na URL durante a leitura (F5 reabre
  // os Termos); só é limpo quando o visitante opta por entrar no app.
  if (isTermsUrl()) {
    runTerms(
      onEnterApp: () {
        clearPublicFragment();
        runBootLoader(notifications);
      },
    );
    return;
  }

  // Toda abertura (web e nativo) passa pelo BootLoader — tela de
  // carregamento com porcentagem 0–100% que PARA ao chegar a 100% e mostra
  // os botões "Entrar" (cofre + convite de perfil na 1ª interação / app
  // direto) e "Demo (não salva dados)". Nada navega automaticamente.
  runBootLoader(notifications);
}
