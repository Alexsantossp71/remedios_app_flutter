import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:remedios_app_flutter/services/cookie_consent_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late CookieConsentService service;

  void setUpPrefs([Map<String, Object> initial = const {}]) {
    SharedPreferences.setMockInitialValues(initial);
    service = CookieConsentService();
  }

  group('load', () {
    test('sem decisão persistida fica undecided e pede consentimento', () async {
      setUpPrefs();
      expect(service.isLoaded, isFalse);
      // Guard de teste: banner oculto enquanto o serviço não foi carregado.
      expect(service.needsPrompt, isFalse);

      await service.load();

      expect(service.isLoaded, isTrue);
      expect(service.decision, CookieConsent.undecided);
      expect(service.needsPrompt, isTrue);
    });

    test('lê "accepted" persistido de uma sessão anterior', () async {
      setUpPrefs({'cookie_consent_v1': 'accepted'});
      await service.load();

      expect(service.decision, CookieConsent.accepted);
      expect(service.needsPrompt, isFalse);
    });

    test('lê "essential" persistido de uma sessão anterior', () async {
      setUpPrefs({'cookie_consent_v1': 'essential'});
      await service.load();

      expect(service.decision, CookieConsent.essentialOnly);
      expect(service.needsPrompt, isFalse);
    });

    test('valor desconhecido cai em undecided (re-ask)', () async {
      setUpPrefs({'cookie_consent_v1': 'penguins'});
      await service.load();

      expect(service.decision, CookieConsent.undecided);
      expect(service.needsPrompt, isTrue);
    });
  });

  group('decisões', () {
    test('acceptAll persiste e notifica listeners', () async {
      setUpPrefs();
      await service.load();
      var notified = 0;
      service.addListener(() => notified++);

      await service.acceptAll();

      expect(service.decision, CookieConsent.accepted);
      expect(service.needsPrompt, isFalse);
      expect(notified, 1);

      // A decisão sobrevive a uma nova leitura (próxima sessão).
      final reloaded = CookieConsentService();
      await reloaded.load();
      expect(reloaded.decision, CookieConsent.accepted);
    });

    test('keepEssentialOnly persiste a recusa dos opcionais', () async {
      setUpPrefs();
      await service.load();

      await service.keepEssentialOnly();

      expect(service.decision, CookieConsent.essentialOnly);
      expect(service.needsPrompt, isFalse);

      final reloaded = CookieConsentService();
      await reloaded.load();
      expect(reloaded.decision, CookieConsent.essentialOnly);
    });

    test('reset volta a undecided e apaga a chave', () async {
      setUpPrefs();
      await service.load();
      await service.acceptAll();

      await service.reset();

      expect(service.decision, CookieConsent.undecided);
      expect(service.needsPrompt, isTrue);

      final reloaded = CookieConsentService();
      await reloaded.load();
      expect(reloaded.decision, CookieConsent.undecided);
    });
  });

  group('singleton de aplicação', () {
    test('instance devolve o mesmo objeto entre chamadas', () {
      expect(CookieConsentService.instance, same(CookieConsentService.instance));
    });
  });
}
