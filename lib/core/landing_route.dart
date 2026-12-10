import 'package:flutter/foundation.dart' show kIsWeb;

import 'landing_url.dart';

/// Rotas públicas de divulgação/documentação — fragmentos de URL que mostram
/// uma tela própria em vez do BootLoader.
enum PublicRoute {
  /// Página de apresentação (`#/landing`): links de divulgação (redes
  /// sociais, WhatsApp, cartão digital).
  landing,

  /// Termos de Uso (`#/termos`): URL pública do documento legal — exigência
  /// de lojas (Play Store pede URL acessível da política) e para divulgação.
  termos,
}

/// Extrai e normaliza o fragmento de [uri] (Dart `Uri.fragment` devolve o
/// fragmento COM escapes percentuais — decodificamos antes do trim).
String _normalizedFragment(Uri uri) {
  var fragment = uri.fragment.trim();
  try {
    fragment = Uri.decodeComponent(fragment);
  } on ArgumentError {
    // Fragmento com sequência de escape inválida: usa como veio.
  }
  return fragment.trim();
}

/// Reconhece uma rota pública pelo fragmento da URL: `#/landing` e
/// `#/termos` (com ou sem espaços residuais). Qualquer outro fragmento — ou
/// URL sem fragmento — devolve null e o app segue para o BootLoader.
PublicRoute? publicRouteFromUri(Uri uri) {
  return switch (_normalizedFragment(uri)) {
    '/landing' => PublicRoute.landing,
    '/termos' => PublicRoute.termos,
    _ => null,
  };
}

/// Rota de divulgação: `#/landing`.
///
/// A detecção é pura e testável: `Uri.parse('https://app/#/landing').fragment`
/// devolve `/landing` (sem o `#`).
bool isLandingRoute(Uri uri) =>
    publicRouteFromUri(uri) == PublicRoute.landing;

/// Rota pública dos Termos de Uso: `#/termos`.
bool isTermsRoute(Uri uri) => publicRouteFromUri(uri) == PublicRoute.termos;

/// Resolve true apenas em web quando a URL atual aponta para a landing.
bool isLandingUrl() => kIsWeb && isLandingRoute(Uri.base);

/// Resolve true apenas em web quando a URL atual aponta para os Termos.
bool isTermsUrl() => kIsWeb && isTermsRoute(Uri.base);

/// Remove o fragmento público (`#/landing` ou `#/termos`) da barra de
/// endereço (web) sem recarregar a página.
///
/// Dois usos:
/// - No boot da landing: um F5 depois da visita cai direto no app — não na
///   landing de novo.
/// - Ao sair dos Termos via "Abrir o app": um F5 dentro do aplicativo não
///   deve devolver o usuário à tela de leitura dos Termos.
///
/// A URL PUBLICADA `#/termos` em si permanece intacta enquanto o visitante
/// está lendo (o fragmento só é limpo ao sair para o app).
///
/// No-op em plataformas nativas (não há barra de endereço para limpar).
void clearPublicFragment() {
  if (!kIsWeb) return;
  replaceStateWithoutFragment();
}
