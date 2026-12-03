import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;

import 'database_key_service.dart';
import 'database_key_store.dart';
import '../database_service.dart';

/// Disponibilidade do bloqueio manual do cofre.
///
/// O bloqueio é uma função do WEB: lá a chave da sessão vive em memória e
/// o espelho do aparelho em localStorage — ambos podem ser descartados
/// para o gate voltar a pedir o PIN. No nativo (Android/iOS/macOS) o cofre
/// do SO resolve a chave de forma transparente e não existe sessão a
/// bloquear (apagar a DEK perderia os dados).
///
/// No modo demo o botão também não aparece: o demo roda sem cofre e não
/// pode apagar o espelho do aparelho de quem já tem um cofre real.
class VaultLock {
  /// Test-only: força a disponibilidade (widget tests rodam na VM, onde
  /// kIsWeb é sempre false).
  @visibleForTesting
  static bool? availableOverride;

  /// true quando o item "Bloquear cofre" deve aparecer na barra lateral.
  static bool get isAvailable {
    final override = availableOverride;
    if (override != null) return override;
    return kIsWeb &&
        !DatabaseService.demoMode &&
        DatabaseKeyService.instance.webState == DatabaseKeyState.unlocked;
  }
}
