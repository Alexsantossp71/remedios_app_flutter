import 'package:material_ui/material_ui.dart';

import 'registry_entries.dart';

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

  /// Abre a tela de Registros [index] no espaço de conteúdo do shell.
  final void Function(int index) openRegistry;

  static MainShellScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MainShellScope>();

  @override
  bool updateShouldNotify(MainShellScope oldWidget) => false;
}

/// Abre a tela de Registros [registryIndex] pelo caminho padrão da versão
/// desktop: com a barra lateral presente o conteúdo troca dentro do shell
/// (lateral continua visível); sem ela (mobile) a tela empurra a rota
/// cheia, com botão de voltar na AppBar.
void openRegistryScreen(BuildContext context, int registryIndex) {
  final scope = MainShellScope.maybeOf(context);
  if (scope != null) {
    scope.openRegistry(registryIndex);
    return;
  }
  Navigator.of(context).push(
    MaterialPageRoute(builder: kRegistryEntries[registryIndex].builder),
  );
}
