import 'package:flutter/foundation.dart' show kIsWeb;

import 'landing_url.dart';

/// Rota de divulgação: `#/landing`.
///
/// O app não tem roteador — qualquer fragmento de URL é hoje ignorado no
/// boot. Este módulo reconhece o fragmento usado exclusivamente em links de
/// divulgação (redes sociais, WhatsApp, cartão digital) para que o visitante
/// chegue à página de apresentação ([LandingScreen]) em vez do BootLoader.
///
/// A detecção é pura e testável: `Uri.parse('https://app/#/landing').fragment`
/// devolve `/landing` (sem o `#`). Atenção ao Dart `Uri.fragment`: ele
/// retorna o fragmento COM escapes percentuais (`%20`), então decodificamos
/// antes do trim — espaços residuais (`#/landing%20`) ainda batem.
bool isLandingRoute(Uri uri) {
  var fragment = uri.fragment.trim();
  try {
    fragment = Uri.decodeComponent(fragment);
  } on ArgumentError {
    // Fragmento com sequência de escape inválida: usa como veio.
  }
  return fragment.trim() == '/landing';
}

/// Resolve true apenas em web quando a URL atual aponta para a landing.
bool isLandingUrl() => kIsWeb && isLandingRoute(Uri.base);

/// Remove o fragmento `#/landing` da barra de endereço (web) sem recarregar
/// a página. Chamado no boot e ao clicar em "Abrir o app", para que um F5
/// depois da visita caia direto no app — não na landing de novo.
///
/// No-op em plataformas nativas (não há barra de endereço para limpar).
void clearLandingFragment() {
  if (!kIsWeb) return;
  replaceStateWithoutFragment();
}
