import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_app_flutter/core/landing_route.dart';

/// Contrato das rotas públicas `#/landing` e `#/termos`: reconhecidas
/// exatamente nesses fragmentos (com ou sem espaços residuais) e ignoradas
/// em qualquer outra URL — o BootLoader continua a entrada padrão do app.
void main() {
  test('fragmento #/landing é reconhecido', () {
    final uri = Uri.parse(
      'https://remedios-app-flutter.vercel.app/#/landing',
    );
    expect(uri.fragment, '/landing');
    expect(isLandingRoute(uri), isTrue);
    expect(publicRouteFromUri(uri), PublicRoute.landing);
  });

  test('fragmento com espaços residuais é reconhecido (trim)', () {
    // Via replace: Uri.parse não preserva o espaço literal no fragmento.
    final uri = Uri.parse('https://exemplo.app/index.html')
        .replace(fragment: '/landing ');
    expect(isLandingRoute(uri), isTrue);
  });

  test('fragmento #/termos é reconhecido como rota pública de Termos', () {
    for (final url in [
      'https://remedios-app-flutter.vercel.app/#/termos',
      'https://remedionahora.com.br/#/termos',
      'https://exemplo.app/index.html#/termos',
    ]) {
      final uri = Uri.parse(url);
      expect(isTermsRoute(uri), isTrue, reason: url);
      expect(isLandingRoute(uri), isFalse, reason: url);
      expect(publicRouteFromUri(uri), PublicRoute.termos, reason: url);
    }
  });

  test('URL sem fragmento não é landing nem termos', () {
    final uri = Uri.parse('https://remedios-app-flutter.vercel.app/');
    expect(isLandingRoute(uri), isFalse);
    expect(isTermsRoute(uri), isFalse);
    expect(publicRouteFromUri(uri), isNull);
  });

  test('qualquer outro fragmento não é rota pública', () {
    for (final url in [
      'https://exemplo.app/#/home',
      'https://exemplo.app/#landing',
      'https://exemplo.app/#/landingx',
      'https://exemplo.app/#/termosx',
      'https://exemplo.app/#/term',
      'https://exemplo.app/#/',
    ]) {
      expect(isLandingRoute(Uri.parse(url)), isFalse, reason: url);
      expect(isTermsRoute(Uri.parse(url)), isFalse, reason: url);
      expect(publicRouteFromUri(Uri.parse(url)), isNull, reason: url);
    }
  });

  test('isLandingUrl em plataforma nativa (testes) é false', () {
    // kIsWeb é false no ambiente de teste Dart — a landing só existe no web.
    expect(isLandingUrl(), isFalse);
  });

  test('isTermsUrl em plataforma nativa (testes) é false', () {
    expect(isTermsUrl(), isFalse);
  });

  test('clearLandingFragment é no-op seguro fora do web', () {
    expect(() => clearLandingFragment(), returnsNormally);
  });
}
