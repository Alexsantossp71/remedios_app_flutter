/// Saúde dos lembretes do sistema (alarmes nativos) — Onda 1 da avaliação
/// pós-3.5.0: o app degrada os lembretes em silêncio desde sempre
/// (`debugPrint` e nada mais); o usuário só descobre que o alarme não tocou
/// quando a dose passou. Este módulo torna o estado **verificável**: uma
/// máquina de estado pura, sem canais de plataforma, que
/// [NotificationService] alimenta e a tela Hoje exibe.
library;

/// Estado corrente dos alarmes nativos de dose — máquina de estado pura
/// alimentada pelo serviço de notificações e exibida pela tela Hoje.
enum ReminderHealth {
  /// Alarmes nativos indisponíveis ou ainda não avaliados: web (que fica
  /// com o lembrete in-app), serviço não inicializado ou provider sem
  /// agendador injetado. Não pede atenção do usuário — o banner fica
  /// oculto, exatamente como hoje.
  unknown,

  /// Permissão concedida e alarmes agendados. Nada a fazer.
  ready,

  /// Alarmes agendados, mas em modo inexato (Android 12+ sem
  /// SCHEDULE_EXACT_ALARM): o aviso pode chegar com alguns minutos de
  /// atraso em vez de no minuto exato.
  inexact,

  /// Permissão de notificações negada: nada toca fora do app.
  noPermission,

  /// Falha ao inicializar o plugin ou ao sincronizar os alarmes nesta
  /// sessão: sem lembretes nativos até a próxima sincronização bem-sucedida.
  unavailable,
}

/// Estados que exigem aviso visível ao usuário. A tela Hoje só exibe o
/// banner quando o estado pede atenção E há tratamentos ativos — em um app
/// sem tratamentos, o aviso é ruído.
extension ReminderHealthAttention on ReminderHealth {
  bool get needsAttention =>
      this == ReminderHealth.inexact ||
      this == ReminderHealth.noPermission ||
      this == ReminderHealth.unavailable;
}

/// Máquina de estado pura da saúde dos lembretes.
///
/// Pura de propósito (zero dependência de plugin): unit-testável sem
/// plataforma, e regras de transição ficam em um só lugar — o
/// [NotificationService] apenas reporta eventos observados.
class ReminderHealthTracker {
  ReminderHealth _health = ReminderHealth.unknown;

  ReminderHealth get health => _health;

  /// Inicialização do plugin falhou (ex.: canal de notificação rejeitado
  /// pelo fabricante). Sem alarmes nativos nesta sessão.
  void onInitFailed() {
    _health = ReminderHealth.unavailable;
  }

  /// Resultado da consulta de permissão de notificações.
  ///
  /// `false` = negada (estado mais crítico, sobrepõe o que veio antes).
  /// `true` = concedida (recupera `noPermission`; usuário reautorizou).
  /// `null` = consulta indisponível nesta plataforma — mantém o estado
  /// atual em vez de inventar um (o estado seguinte corrige).
  void onPermissionResult(bool? granted) {
    if (granted == false) {
      _health = ReminderHealth.noPermission;
      return;
    }
    if (granted == true &&
        (_health == ReminderHealth.unknown ||
            _health == ReminderHealth.noPermission)) {
      _health = ReminderHealth.ready;
    }
  }

  /// O agendamento exato falhou e caiu para inexato (Android 12+ sem
  /// alarmes exatos). Não rebaixa estados mais críticos: um aparelho com
  /// permissão negada continua `noPermission` — a causa raiz não mudou.
  void onFallbackToInexact() {
    if (_health == ReminderHealth.noPermission ||
        _health == ReminderHealth.unavailable) {
      return;
    }
    _health = ReminderHealth.inexact;
  }

  /// Sincronização completa sem exceções.
  ///
  /// Sem doses futuras não há o que validar — mantém o estado anterior
  /// (zerar o plano não significa que a permissão foi revogada). Estados
  /// já definidos (`inexact`, `noPermission`, `unavailable`) não são
  /// promovidos para `ready`: a sincronização em si não desfaz a causa.
  void onSyncSucceeded({required bool scheduledAny}) {
    if (!scheduledAny) return;
    if (_health == ReminderHealth.unknown) {
      _health = ReminderHealth.ready;
    }
  }

  /// A sincronização falhou por inteiro (ex.: `cancelAll` lançou). Sem
  /// garantia de alarmes nesta sessão.
  void onSyncFailed() {
    _health = ReminderHealth.unavailable;
  }
}
