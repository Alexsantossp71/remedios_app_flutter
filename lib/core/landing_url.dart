/// Ponte para manipular a URL do navegador sem depender de `dart:html`
/// (deprecado). O alvo é escolhido em tempo de compilação: no web usa o
/// pacote `package:web` (js_interop); no nativo, um stub no-op.
///
/// Padrão oficial de código condicional do Flutter:
/// `export stub if (dart.library.js_interop) web_impl`.
library;

export 'landing_url_stub.dart' if (dart.library.js_interop) 'landing_url_web.dart';
