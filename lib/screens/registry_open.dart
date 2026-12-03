import 'package:material_ui/material_ui.dart';

import '../services/recent_registries_service.dart';
import 'registry_entries.dart';

/// Quem importa `registry_open.dart` também enxerga [RegistryPage] — o
/// enum é parte do contrato de abertura de Registros.
export 'registry_entries.dart';

/// Escopo exposto pelo [MainShell] enquanto a barra lateral do desktop
/// está visível (largura >= 900px). O card "Meus cadastros" do Perfil usa
/// este escopo para abrir as telas de Registros DENTRO do shell — a
/// lateral permanece na tela, igual ao comportamento das abas.
///
/// Fora do escopo (mobile, sem barra lateral) a mesma chamada empurra a
/// rota de página inteira, como sempre fez — o comportamento de celular
/// não muda.
class MainShellScope extends InheritedWidget {
  const MainShellScope({
    super.key,
    required this.openRegistry,
    required super.child,
  });

  /// Abre a tela de Registros [page] no espaço de conteúdo do shell.
  final void Function(RegistryPage page) openRegistry;

  /// Leitura SEM registrar dependência: só é chamada em handlers de toque,
  /// nunca durante o build — o escopo não precisa reconstruir ninguém.
  static MainShellScope? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<MainShellScope>();

  @override
  bool updateShouldNotify(MainShellScope oldWidget) => false;
}

/// Abre a tela de Registros [page] pelo caminho padrão da versão desktop:
/// com a barra lateral presente o conteúdo troca dentro do shell (lateral
/// continua visível); sem ela (mobile) a tela empurra a rota cheia, com
/// botão de voltar na AppBar.
void openRegistryScreen(BuildContext context, RegistryPage page) {
  final scope = MainShellScope.maybeOf(context);
  if (scope != null) {
    scope.openRegistry(page);
    return;
  }
  // Mobile (rota de página inteira): a abertura entra na ordem de uso
  // recente — mesma regra da lateral no desktop (que registra no
  // MainShell._openRegistry, caminho do escopo acima).
  RecentRegistriesService.instance.record(page);
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => page.screen));
}
