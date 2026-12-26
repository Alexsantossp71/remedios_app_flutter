import 'error_trap_sink.dart' show ErrorTrapSink;

/// Stub web do sink de log de erros: não há filesystem no navegador, então
/// não há persistência — o buffer circular em memória do trap cobre a
/// sessão corrente. [readAll] devolve null por contrato.
class NoopErrorTrapSink implements ErrorTrapSink {
  const NoopErrorTrapSink();

  @override
  Future<void> append(String jsonLine) async {}

  @override
  Future<String?> readAll() async => null;
}

ErrorTrapSink createDefaultErrorTrapSink() => const NoopErrorTrapSink();
