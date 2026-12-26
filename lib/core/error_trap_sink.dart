/// Capacidade do buffer circular em memória (e do arquivo rotativo).
/// Definida aqui para que sink e trap compartilhem o limite sem ciclo de
/// import entre os arquivos.
const int kErrorTrapCapacity = 100;

/// Destino de persistência do [ErrorTrap] — uma linha JSON por registro.
///
/// Abstrai onde o log vive: arquivo rotativo nas plataformas IO
/// (`error_trap_sink_io.dart`), no-op na web (`error_trap_sink_stub.dart`,
/// onde não há filesystem e só o buffer em memória existe).
abstract class ErrorTrapSink {
  /// Persiste uma linha JSON. Implementações não podem lançar: o trap
  /// reportando um erro nunca pode falhar por causa do próprio log.
  Future<void> append(String jsonLine);

  /// Conteúdo completo do log (texto), quando houver persistência — null
  /// em sinks sem arquivo.
  Future<String?> readAll();
}
