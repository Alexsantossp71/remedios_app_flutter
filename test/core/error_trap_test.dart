import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:remedios_app_flutter/core/error_trap.dart';
import 'package:remedios_app_flutter/core/error_trap_sink.dart';

/// Sink falso: grava as linhas em memória para as asserções.
class FakeErrorTrapSink implements ErrorTrapSink {
  final List<String> lines = <String>[];

  @override
  Future<void> append(String jsonLine) async {
    lines.add(jsonLine);
  }

  @override
  Future<String?> readAll() async => lines.isEmpty ? null : lines.join('\n');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    resetErrorTrap();
  });

  group('buffer circular em memória', () {
    test('record de erro do Flutter entra no buffer com fonte e mensagem', () {
      installErrorTrap(sink: FakeErrorTrapSink());
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: StateError('boom'),
          stack: StackTrace.current,
          library: 'teste',
        ),
      );
      expect(errorTrapEntries.length, 1);
      expect(errorTrapEntries.single.source, 'flutter');
      expect(errorTrapEntries.single.message, contains('boom'));
      expect(errorTrapEntries.single.at.isUtc, isTrue);
    });

    test('erro de Dart não capturado (platform) entra como fonte platform', () async {
      installErrorTrap(sink: FakeErrorTrapSink());
      final handler = PlatformDispatcher.instance.onError;
      expect(handler, isNotNull);
      final handled = await handler!(StateError('fora da zona'), StackTrace.current);
      expect(errorTrapEntries.single.source, 'platform');
      // Sem handler anterior instalado: o trap não consome o erro (false).
      expect(handled, isFalse);
    });

    test('capacidade máxima respeitada — o mais antigo é descartado', () {
      installErrorTrap(sink: FakeErrorTrapSink());
      for (var i = 0; i < kErrorTrapCapacity + 10; i++) {
        FlutterError.reportError(
          FlutterErrorDetails(exception: 'erro $i', library: 'teste'),
        );
      }
      expect(errorTrapEntries.length, kErrorTrapCapacity);
      // O primeiro registro ('erro 0') já foi descartado.
      expect(errorTrapEntries.first.message, contains('erro 10'));
      expect(errorTrapEntries.last.message, contains('erro ${kErrorTrapCapacity + 9}'));
    });
  });

  group('redação de PII', () {
    test('CPF na mensagem é redactado antes de guardar', () {
      installErrorTrap(sink: FakeErrorTrapSink());
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: 'falha ao salvar perfil do CPF 123.456.789-09',
          library: 'teste',
        ),
      );
      expect(errorTrapEntries.single.message, isNot(contains('123.456.789-09')));
      expect(errorTrapEntries.single.message, contains('[REDACTED]'));
    });
  });

  group('encadeamento de handlers', () {
    test('FlutterError.onError anterior continua recebendo o erro', () {
      final relatoriosRecebidos = <FlutterErrorDetails>[];
      FlutterError.onError = relatoriosRecebidos.add;

      final restore = installErrorTrap(sink: FakeErrorTrapSink());
      FlutterError.reportError(
        FlutterErrorDetails(exception: 'encadeado', library: 'teste'),
      );

      expect(relatoriosRecebidos.length, 1, reason: 'handler anterior chamado');
      expect(errorTrapEntries.single.message, contains('encadeado'));

      restore();
      expect(
        errorTrapEntries,
        isEmpty,
        reason: 'restore limpa o buffer',
      );
      expect(FlutterError.onError, equals(relatoriosRecebidos.add),
          reason: 'handler anterior restabelecido');
    });

    test('PlatformDispatcher.onError anterior decide o valor de retorno', () async {
      Future<bool> anterior(Object error, StackTrace stack) async => true;
      PlatformDispatcher.instance.onError = anterior;

      installErrorTrap(sink: FakeErrorTrapSink());
      final handler = PlatformDispatcher.instance.onError!;
      expect(await handler(StateError('x'), StackTrace.current), isTrue,
          reason: 'resposta do handler anterior repassada');

      resetErrorTrap();
      expect(PlatformDispatcher.instance.onError, isNull,
          reason: 'restore devolve o estado anterior (sem handler)');
    });
  });

  group('idempotência', () {
    test('segunda instalação não empilha handlers', () {
      installErrorTrap(sink: FakeErrorTrapSink());
      installErrorTrap(sink: FakeErrorTrapSink());

      FlutterError.reportError(
        FlutterErrorDetails(exception: 'único', library: 'teste'),
      );
      expect(errorTrapEntries.length, 1);
    });
  });

  group('exportação', () {
    test('errorTrapExportJson devolve lista de entradas válidas', () {
      installErrorTrap(sink: FakeErrorTrapSink());
      FlutterError.reportError(
        FlutterErrorDetails(exception: 'para exportar', library: 'teste'),
      );

      final decoded = jsonDecode(errorTrapExportJson()) as List<dynamic>;
      expect(decoded, hasLength(1));
      final entry = decoded.single as Map<String, dynamic>;
      expect(entry['source'], 'flutter');
      expect(entry['message'], contains('para exportar'));
      expect(DateTime.tryParse(entry['at'] as String), isNotNull);
    });
  });

  group('sink de persistência', () {
    test('cada registro vira uma linha JSON no sink', () async {
      final sink = FakeErrorTrapSink();
      installErrorTrap(sink: sink);
      FlutterError.reportError(
        FlutterErrorDetails(exception: 'linha um', library: 'teste'),
      );
      await pumpEventQueue();
      expect(sink.lines.length, 1);
      final decoded = jsonDecode(sink.lines.single) as Map<String, dynamic>;
      expect(decoded['message'], contains('linha um'));
    });
  });
}
