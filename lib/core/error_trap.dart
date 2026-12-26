/// Capturador global de erros independente do Sentry (M3 da avaliação
/// pós-3.5.0).
///
/// O Sentry é dormant por default (sem DSN de build ou sem consentimento
/// ele nunca inicializa). Antes deste trap, qualquer exceção não tratada
/// fora do widget em foco desaparecia sem trilha nenhuma — nem console,
/// nem arquivo — o que tornava reclamações de usuário inatingíveis de
/// diagnóstico. O trap:
///
/// 1. Registra TODA falha em um buffer circular em memória
///    ([errorTrapEntries], capacidade [kErrorTrapCapacity]) — sempre, em
///    qualquer plataforma, incluindo web;
/// 2. Persiste cada registro via [ErrorTrapSink] (arquivo rotativo nas
///    plataformas IO; no-op na web, onde não há filesystem);
/// 3. Encadeia com os handlers anteriores em vez de substituí-los — se o
///    Sentry estiver ativo (instalado antes por `setupObservability`), o
///    erro continua chegando a ele; se não, o comportamento default do
///    framework (dump no console) é preservado;
/// 4. Redacta PII/PHI (e-mail, CPF, telefone, cartão) antes de guardar —
///    o log pode ser exportado e anexado a um backup compartilhado, então
///    nunca pode conter dado sensível.
///
/// O consentimento de cookies NÃO governa este log: ele é diagnóstico
/// local no aparelho do usuário, nunca sai do dispositivo por conta
/// própria — só sai se o usuário exportar voluntariamente (ex.: anexar ao
/// backup). A mesma regra do Sentry permanece para telemetria remota.
import 'dart:async';
import 'dart:convert';
import 'dart:ui' show ErrorCallback;

import 'package:flutter/foundation.dart';

import 'error_trap_sink.dart' show ErrorTrapSink, kErrorTrapCapacity;
import 'error_trap_sink_stub.dart'
    if (dart.library.io) 'error_trap_sink_io.dart' as sink_impl;
import 'observability.dart' show redactPii;

/// Um erro capturado pelo trap.
class ErrorTrapEntry {
  const ErrorTrapEntry({
    required this.at,
    required this.source,
    required this.message,
    this.stack,
  });

  final DateTime at;

  /// 'flutter' (FlutterError.onError) ou 'platform'
  /// (PlatformDispatcher.onError).
  final String source;

  final String message;

  /// Pilha truncada — opcional.
  final String? stack;

  Map<String, dynamic> toJson() => {
    'at': at.toIso8601String(),
    'source': source,
    'message': message,
    if (stack != null) 'stack': stack,
  };

  static ErrorTrapEntry fromJson(Map<String, dynamic> json) {
    return ErrorTrapEntry(
      at: DateTime.tryParse(json['at'] as String? ?? '') ?? DateTime.now(),
      source: json['source'] as String? ?? 'unknown',
      message: json['message'] as String? ?? '',
      stack: json['stack'] as String?,
    );
  }
}

const int _kErrorTrapStackMaxChars = 2000;

final List<ErrorTrapEntry> _entries = <ErrorTrapEntry>[];
ErrorTrapSink? _sink;
bool _installed = false;

/// Handlers anteriores — tipos do próprio SDK (foundation/dart:ui). O
/// `onError` de PlatformDispatcher é SÍNCrono nas versões atuais (bool
/// Function): o trap repassa a decisão do handler anterior sem async.
FlutterExceptionHandler? _previousFlutterHandler;
ErrorCallback? _previousPlatformHandler;

/// Registros em memória, do mais antigo ao mais recente (máximo
/// [kErrorTrapCapacity]).
List<ErrorTrapEntry> get errorTrapEntries =>
    List<ErrorTrapEntry>.unmodifiable(_entries);

/// Instala o capturador global. Idempotente: chamar de novo não empilha
/// handlers (a segunda chamada é ignorada e devolve o restore atual).
///
/// [sink] substitui o destino de persistência (padrão: arquivo rotativo
/// nas plataformas IO). Usado pelos testes com um sink falso.
///
/// Devolve função que desfaz a instalação (handlers anteriores voltam e o
/// buffer é limpo) — os testes usam em `addTearDown`.
void Function() installErrorTrap({ErrorTrapSink? sink}) {
  if (_installed) return resetErrorTrap;
  _installed = true;
  _sink = sink ?? sink_impl.createDefaultErrorTrapSink();

  _previousFlutterHandler = FlutterError.onError;
  FlutterError.onError = (FlutterErrorDetails details) {
    _record(
      source: 'flutter',
      message: details.exceptionAsString(),
      stack: details.stack,
    );
    // Encadeia: comportamento default (dump no console em debug) e Sentry
    // (quando ativo) continuam recebendo o erro.
    _previousFlutterHandler?.call(details);
  };

  _previousPlatformHandler = PlatformDispatcher.instance.onError;
  bool trapPlatformError(Object error, StackTrace stack) {
    _record(source: 'platform', message: error.toString(), stack: stack);
    // true = tratado (consome o erro); repassa a decisão do handler
    // anterior — Sentry responde true quando capturou.
    final previous = _previousPlatformHandler;
    if (previous != null) return previous(error, stack);
    return false;
  }
  PlatformDispatcher.instance.onError = trapPlatformError;

  return resetErrorTrap;
}

/// Desfaz a instalação (handlers anteriores voltam) e limpa o buffer.
void resetErrorTrap() {
  _entries.clear();
  _sink = null;
  _installed = false;
  PlatformDispatcher.instance.onError = _previousPlatformHandler;
  _previousPlatformHandler = null;
  // Sem handler anterior: restabelece o default do framework (dump no
  // console).
  FlutterError.onError =
      _previousFlutterHandler ?? FlutterError.dumpErrorToConsole;
  _previousFlutterHandler = null;
}

/// Exporta o log em JSON (uma lista de entradas) — formato anexável a um
/// backup compartilhado pelo usuário. Só memória: quem quiser o arquivo
/// completo lê via [ErrorTrapSink] da plataforma.
String errorTrapExportJson() {
  return jsonEncode(_entries.map((entry) => entry.toJson()).toList());
}

void _record({
  required String source,
  required String message,
  StackTrace? stack,
}) {
  final entry = ErrorTrapEntry(
    at: DateTime.now().toUtc(),
    source: source,
    // Redacta antes de guardar: o buffer e o arquivo podem ser exportados
    // pelo usuário — PII/PHI não pode estar ali.
    message: redactPii(message),
    stack: stack == null
        ? null
        : redactPii(
            stack.toString().length > _kErrorTrapStackMaxChars
                ? stack.toString().substring(0, _kErrorTrapStackMaxChars)
                : stack.toString(),
          ),
  );
  _entries.add(entry);
  if (_entries.length > kErrorTrapCapacity) {
    _entries.removeAt(0);
  }
  final sink = _sink;
  if (sink != null) {
    // Fire-and-forget: falha de disco nunca pode derrubar o app que está
    // reportando um erro.
    unawaited(sink.append(jsonEncode(entry.toJson())).catchError((Object _) {}));
  }
}
