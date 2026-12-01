import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show SystemChannels;
import 'package:flutter/widgets.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/app_bootstrap.dart';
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
  }

  setupServiceLocator();

  // Consentimento de cookies (web): carrega a decisão persistida ANTES de
  // subir qualquer árvore — o banner do [CookieConsentGate] e o gate de
  // telemetria do [setupObservability] dependem dela.
  await CookieConsentService.instance.load();

  // Telemetria de erros só inicializa com DSN no build E consentimento
  // "Aceitar todos" — decisão pendente ou "apenas essenciais" = nada sai.
  await setupObservability(consent: CookieConsentService.instance.decision);

  final notifications = sl<NotificationService>();
  await notifications.init();

  // Toda abertura (web e nativo) passa pelo BootLoader — tela de
  // carregamento com porcentagem 0–100% que PARA ao chegar a 100% e mostra
  // os botões "Entrar" (cofre + convite de perfil na 1ª interação / app
  // direto) e "Demo (não salva dados)". Nada navega automaticamente.
  runBootLoader(notifications);
}
