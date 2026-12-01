import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Decisão do visitante sobre cookies e armazenamento local (web).
enum CookieConsent {
  /// Nenhuma escolha registrada — o banner precisa ser exibido.
  undecided,

  /// Visitante aceitou todos os recursos (essenciais + relatórios de erro).
  accepted,

  /// Visitante escolheu apenas o armazenamento estritamente necessário.
  essentialOnly,
}

/// Registro do consentimento de cookies do web app (LGPD/GDPR).
///
/// O banner vive em várias árvores do app (BootLoader, gate do cofre, convite
/// de perfil e MainShell) e todas precisam observar a MESMA decisão — por
/// isso um singleton estático em vez do service locator: [RemediosApp] é
/// construída como `const` e os testes de widget a montam sem registrar o
/// locator; um serviço acessível por `CookieConsentService.instance` funciona
/// em qualquer árvore sem acoplamento ao GetIt.
///
/// A decisão é persistida em `SharedPreferences` (no web: localStorage) sob
/// uma chave própria e versionada. Ela sobrevive a "Apagar meus dados" — é um
/// registro de preferência do site, não dado clínico — e o banner só aparece
/// depois de [load] (guard de teste: em suítes que nunca carregam o serviço,
/// o banner fica oculto e não interfere em taps).
///
/// O consentimento tem efeito real: [CookieConsent.accepted] é a única
/// decisão com que `setupObservability` inicializa a telemetria de erros
/// (Sentry) quando o build traz DSN. Sem aceite, nada sai do dispositivo.
class CookieConsentService extends ChangeNotifier {
  CookieConsentService({SharedPreferences? prefs}) : _injectedPrefs = prefs;

  static CookieConsentService? _instance;
  static CookieConsentService get instance =>
      _instance ??= CookieConsentService();

  /// Chave versionada — mudar o texto/policy do banner futuramente exige
  /// re-ask; é só subir a versão (cookie_consent_v2) e mapear a antiga.
  static const String _prefKey = 'cookie_consent_v1';

  final SharedPreferences? _injectedPrefs;
  bool _loaded = false;
  CookieConsent _decision = CookieConsent.undecided;

  /// True depois do primeiro [load] (ou gravação) — o banner só exibe após.
  bool get isLoaded => _loaded;

  /// Decisão registrada (ou [CookieConsent.undecided] antes do load).
  CookieConsent get decision => _decision;

  /// O banner deve aparecer? Só após o load e enquanto não houver decisão.
  bool get needsPrompt => _loaded && _decision == CookieConsent.undecided;

  /// Lê a decisão persistida. Chame uma vez no boot, antes de qualquer
  /// árvore montar o banner.
  Future<void> load() async {
    final prefs = _injectedPrefs ?? await SharedPreferences.getInstance();
    _decision = _decode(prefs.getString(_prefKey));
    _loaded = true;
    notifyListeners();
  }

  /// Visitante aceitou todos os cookies/recursos opcionais.
  Future<void> acceptAll() => _persist(CookieConsent.accepted);

  /// Visitante manteve apenas o armazenamento estritamente necessário.
  Future<void> keepEssentialOnly() =>
      _persist(CookieConsent.essentialOnly);

  /// Apaga a decisão registrada — o banner volta a aparecer no próximo
  /// load. Disponível para testes e para um eventual "revisar escolhas".
  Future<void> reset() async {
    final prefs = _injectedPrefs ?? await SharedPreferences.getInstance();
    await prefs.remove(_prefKey);
    _decision = CookieConsent.undecided;
    _loaded = true;
    notifyListeners();
  }

  Future<void> _persist(CookieConsent value) async {
    final prefs = _injectedPrefs ?? await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, _encode(value));
    _decision = value;
    _loaded = true;
    notifyListeners();
  }

  String _encode(CookieConsent value) => switch (value) {
        CookieConsent.accepted => 'accepted',
        CookieConsent.essentialOnly => 'essential',
        CookieConsent.undecided => 'undecided',
      };

  CookieConsent _decode(String? raw) => switch (raw) {
        'accepted' => CookieConsent.accepted,
        'essential' => CookieConsent.essentialOnly,
        _ => CookieConsent.undecided,
      };
}
