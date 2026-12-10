import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_app_flutter/core/landing_route.dart';

/// Contrato da rota de divulgação `#/landing`: reconhecida exatamente nesse
/// fragmento (com ou sem espaços residuais) e ignorada em qualquer outra
/// URL — o BootLoader continua a entrada padrão do app.
void main() {
  test('fragmento #/landing é reconhecido', () {
    final uri = Uri.parse(
      'https://remedios-app-flutter.vercel.app/#/landing',
    );
    expect(uri.fragment, '/landing');
    expect(isLandingRoute(uri), isTrue);
  });

  test('fragmento com espaços residuais é reconhecido (trim)', () {
    // Via replace: Uri.parse não preserva o espaço literal no fragmento.
    final uri = Uri.parse('https://exemplo.app/index.html')
        .replace(fragment: '/landing ');
    expect(isLandingRoute(uri), isTrue);
  });

  test('URL sem fragmento não é landing', () {
    expect(
      isLandingRoute(Uri.parse('https://remedios-app-flutter.vercel.app/')),
      isFalse,
    );
  });

  test('qualquer outro fragmento não é landing', () {
    for (final url in [
      'https://exemplo.app/#/home',
      'https://exemplo.app/#landing',
      'https://exemplo.app/#/landingx',
      'https://exemplo.app/#/',
    ]) {
      expect(isLandingRoute(Uri.parse(url)), isFalse, reason: url);
    }
  });

  test('isLandingUrl em plataforma nativa (testes) é false', () {
    // kIsWeb é false no ambiente de teste Dart — a landing só existe no web.
    expect(isLandingUrl(), isFalse);
  });

  test('clearLandingFragment é no-op seguro fora do web', () {
    expect(() => clearLandingFragment(), returnsNormally);
  });
}
