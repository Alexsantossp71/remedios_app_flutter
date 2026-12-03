import 'package:flutter/foundation.dart' show visibleForTesting;

import 'app_reset_platform_web.dart'
    if (dart.library.io) 'app_reset_platform_io.dart';
import 'database_encryption/database_encryption_service.dart'
    show kEncryptedDatabaseName, kLegacyDatabaseName;
import 'database_key/database_key_service.dart';
import 'database_service.dart';
import 'notification_service.dart';
import 'web_reminder_service.dart';

/// Apagamento completo do app no aparelho (LGPD + reinício como novo).
///
/// Diferente de `UserProfileProvider.deleteAllData` (que apaga apenas as
/// linhas de perfil e contatos), este serviço devolve o aparelho ao estado
/// de fábrica do app:
///
/// 1. desliga os lembretes da sessão (timer + provider antigo);
/// 2. fecha a conexão com o banco;
/// 3. apaga os bancos — o criptografado (ativo) e o legado (pré-migração);
/// 4. apaga TODO o material de chaves do cofre ([DatabaseKeyService
///    .deleteVault]): envelope + espelho do aparelho no web, DEK do
///    Keystore/Keychain no nativo;
/// 5. remove marcadores locais de migração.
///
/// A ordem importa: remover a chave antes do banco deixaria o banco
/// criptografado irrecuperável durante a janela do apagamento. A UI deve
/// reiniciar no BootLoader logo em seguida (`runBootLoader`) — o usuário
/// volta a ser tratado como novo no aparelho: cria um novo PIN e recebe o
/// convite de preenchimento do perfil.
class AppDataResetService {
  AppDataResetService._({this.databaseDeleter});

  static AppDataResetService? _instance;

  static AppDataResetService get instance =>
      _instance ??= AppDataResetService._();

  /// Test-only: reconstrói o singleton com hooks injetados (a deleção de
  /// bancos reais não roda dentro dos testes de widget).
  @visibleForTesting
  static void resetInstanceForTesting({
    Future<void> Function(String name)? databaseDeleter,
  }) {
    _instance = AppDataResetService._(databaseDeleter: databaseDeleter);
  }

  /// Test-only: pula a limpeza de artefatos da migração. O passo resolve
  /// o diretório de documentos via path_provider — canal de plataforma
  /// que, sem mock, fica BUFFERED para sempre sob o relógio falso dos
  /// testes de widget (não é exceção: é silêncio). Mesmo espírito do
  /// [databaseDeleter] injetável: a lógica de estados (ordem, guard de
  /// demo, cofre) é testada; o I/O de arquivos não.
  @visibleForTesting
  static bool skipMigrationArtifactsForTesting = false;

  /// Injetável para testes: recebe os nomes lógicos dos bancos
  /// (criptografado e legado) e apaga-os. Nulo = deleção real por
  /// plataforma.
  final Future<void> Function(String name)? databaseDeleter;

  Future<void> _deleteDatabase(String name) async {
    final deleter = databaseDeleter;
    try {
      if (deleter != null) {
        await deleter(name);
        return;
      }
      await deletePlatformDatabase(name);
    } catch (_) {
      // Best-effort por contrato: falha isolada (arquivo ausente, storage
      // indisponível) não impede as demais etapas do apagamento.
    }
  }

  /// Executa o apagamento completo. Best-effort por etapa: qualquer falha
  /// isolada (arquivo já ausente, storage indisponível) não impede as
  /// demais — o estado-alvo é "nada de dados e nada de chaves".
  Future<void> wipeAllDataAndVault() async {
    // MODO DEMO: o visitante está explorando com um banco em memória e
    // NADA real é tocado — apagar aqui destruiria o cofre e os bancos
    // REAIS do dono do aparelho (envelope/espelho no navegador, DEK do
    // Keystore no Android), que o visitante pode nem ter. O "Apagar meus
    // dados" no demo apenas encerra a sessão de demonstração: o caller
    // reinicia no BootLoader e, com demoMode desativado, a próxima
    // "Entrar" segue o fluxo real de cofre.
    if (DatabaseService.demoMode) {
      WebReminderService.instance.detach();
      await DatabaseService.instance.close();
      DatabaseService.disableDemoMode();
      DatabaseService.instance.lastOpenError = null;
      return;
    }

    // 1. Para os lembretes da sessão antes de derrubar os dados: o timer
    //    periodic dispararia contra o provider antigo durante o reinício.
    //    E cancela os alarmes NATIVOS agendados (o plugin os persiste
    //    fora do app, com nome/dosagem no texto): sem o cancelamento, o
    //    Android seguiria disparando notificações de tratamentos
    //    excluídos até uma nova sessão re-sincronizar.
    WebReminderService.instance.detach();
    await NotificationService.instance.cancelAllScheduled();

    // 2. Fecha a conexão aberta (obrigatório antes de deletar o storage).
    await DatabaseService.instance.close();
    DatabaseService.instance.lastOpenError = null;

    // 3. Bancos: criptografado (ativo) e legado (original pré-migração).
    await _deleteDatabase(kEncryptedDatabaseName);
    await _deleteDatabase(kLegacyDatabaseName);

    // 4. Cofre: envelope + espelho (web) ou DEK do SO (nativo). Depois
    //    desta linha o estado do key store volta a needsSetup.
    await DatabaseKeyService.instance.deleteVault();

    // 5. Metadata de migração + artefatos que a migração deixou no disco
    //    (em especial o backup em texto claro do banco legado no nativo —
    //    um resíduo completo dos dados que o apagamento precisa levar).
    await clearVaultMarkers();
    if (!skipMigrationArtifactsForTesting) {
      await deleteMigrationArtifacts();
    }
  }
}
