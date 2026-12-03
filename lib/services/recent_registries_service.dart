import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../screens/registry_entries.dart';

/// Ordem dos Registros pelo uso recente, persistida entre sessões.
///
/// Cada abertura de tela de Registro (barra lateral do desktop, card
/// "Meus cadastros" do Perfil ou links cruzados entre telas) move o
/// registro para o topo da lista. A ordem sobrevive a fechar o app — no
/// web fica no localStorage (SharedPreferences) — e as superfícies de
/// navegação leem [orderedPages]: os abertos por último primeiro, os
/// nunca abertos na ordem canônica do enum. Nada é duplicado nem ganha
/// cabeçalho de seção: a lista continua com os mesmos 5 atalhos, só muda
/// de posição o que você realmente usa.
///
/// Só o NOME da tela é guardado — nenhum dado clínico. Assim como o
/// consentimento de cookies, é preferência de interface, não conteúdo do
/// cofre: sobrevive a "Apagar meus dados".
///
/// Singleton estático (mesmo padrão do CookieConsentService): RemediosApp
/// é `const` e os testes montam o shell sem registrar o locator —
/// `instance` funciona em qualquer árvore sem acoplar ao GetIt. Falhas de
/// storage (teste sem mock, modo privado) não quebram a UI: a ordem fica
/// só em memória.
class RecentRegistriesService extends ChangeNotifier {
  RecentRegistriesService({SharedPreferences? prefs}) : _injectedPrefs = prefs;

  static RecentRegistriesService? _instance;
  static RecentRegistriesService get instance =>
      _instance ??= RecentRegistriesService();

  /// Chave versionada em SharedPreferences (web: localStorage). Guarda um
  /// JSON com os nomes do enum, mais recente primeiro.
  static const String _prefKey = 'rnh.registries.recent.v1';

  /// Test-only: a mesma chave, exposta para os testes montarem cenários.
  @visibleForTesting
  static const String prefKeyForTesting = _prefKey;

  final SharedPreferences? _injectedPrefs;
  List<RegistryPage> _recent = const [];

  /// Registros abertos, mais recente primeiro (subconjunto do enum).
  List<RegistryPage> get recentPages => List.unmodifiable(_recent);

  /// Ordem para exibir atalhos: uso recente primeiro; os demais (incluídos
  /// os nunca abertos) mantêm a ordem canônica do enum.
  List<RegistryPage> get orderedPages {
    final rest = RegistryPage.values
        .where((page) => !_recent.contains(page))
        .toList();
    return [..._recent, ...rest];
  }

  /// Lê a ordem persistida. Chame uma vez ao subir a shell; antes dela
  /// (ou em caso de falha) a ordem é a canônica do enum.
  Future<void> load() async {
    try {
      final prefs = _injectedPrefs ?? await SharedPreferences.getInstance();
      _recent = _decode(prefs.getString(_prefKey));
    } catch (_) {
      // Sem storage disponível (teste sem mock, navegação restrita): a
      // ordem canônica vale para esta sessão.
      _recent = const [];
    }
    notifyListeners();
  }

  /// Move [page] para o topo da lista de uso recente e persiste. No-op
  /// (sem notificação) quando ele já é o mais recente. Nunca lança:
  /// falha de storage degrada para memória.
  Future<void> record(RegistryPage page) async {
    if (_recent.isNotEmpty && _recent.first == page) return;
    _recent = [page, ..._recent.where((p) => p != page)];
    if (_recent.length > RegistryPage.values.length) {
      _recent = _recent.sublist(0, RegistryPage.values.length);
    }
    notifyListeners();
    try {
      final prefs = _injectedPrefs ?? await SharedPreferences.getInstance();
      await prefs.setString(
        _prefKey,
        jsonEncode([for (final p in _recent) p.name]),
      );
    } catch (_) {
      // Ordem vale só para esta sessão.
    }
  }

  /// Testes: descarta o singleton (e a ordem em memória).
  @visibleForTesting
  static void resetForTesting({RecentRegistriesService? override}) {
    _instance?.dispose();
    _instance = override;
  }

  // Sobrevive a "Apagar meus dados": preferência de UI, não dado clínico
  // — nada a fazer no reset de dados.

  List<RegistryPage> _decode(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    final List<String> names;
    try {
      names = (jsonDecode(raw) as List).cast<String>();
    } on FormatException {
      return const [];
    }
    final seen = <RegistryPage>{};
    return [
      for (final name in names)
        if (RegistryPage.values.any((p) => p.name == name) &&
            seen.add(RegistryPage.values.byName(name)))
          RegistryPage.values.byName(name),
    ];
  }
}
