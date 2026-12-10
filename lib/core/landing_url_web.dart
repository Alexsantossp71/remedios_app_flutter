import 'package:web/web.dart' as web;

/// Web: remove o fragmento (`#/landing`) da URL atual via
/// `history.replaceState` — sem recarregar a página e sem disparar navegação.
///
/// Assim, depois de "Abrir o app", um F5 ou o botão de atualizar cai direto
/// no BootLoader do aplicativo em vez de voltar para a landing.
void replaceStateWithoutFragment() {
  web.window.history.replaceState(null, '', web.window.location.pathname);
}
