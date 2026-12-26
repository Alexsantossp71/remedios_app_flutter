import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'error_trap_sink.dart' show ErrorTrapSink, kErrorTrapCapacity;

/// Sink de log de erros para plataformas IO (Android/iOS/macOS/Windows/
/// Linux): arquivo `error_log.jsonl` no diretório de suporte da
/// aplicação, uma linha JSON por registro.
///
/// Rotação: quando o arquivo ultrapassa [kErrorTrapCapacity] linhas, é
/// reescrito com as últimas [kErrorTrapCapacity] — o log nunca cresce sem
/// limite. Toda operação é defensiva: falha de disco (permissão, espaço,
/// diretório indisponível) nunca lança para fora do sink.
class FileErrorTrapSink implements ErrorTrapSink {
  FileErrorTrapSink({Future<String>? directoryResolver})
    : _directoryResolver = directoryResolver;

  final Future<String>? _directoryResolver;
  File? _file;

  Future<File> _resolveFile() async {
    final cached = _file;
    if (cached != null) return cached;
    final directory =
        await _directoryResolver ??
        (await getApplicationSupportDirectory()).path;
    final file = File('$directory${Platform.pathSeparator}error_log.jsonl');
    _file = file;
    return file;
  }

  @override
  Future<void> append(String jsonLine) async {
    try {
      final file = await _resolveFile();
      final IOSink out = file.openWrite(mode: FileMode.append);
      out.writeln(jsonLine);
      await out.flush();
      await out.close();
      await _rotateIfNeeded(file);
    } catch (_) {
      // Disco cheio, permissão negada, diretório ausente: o log local não
      // pode derrubar o app que está reportando um erro.
    }
  }

  Future<void> _rotateIfNeeded(File file) async {
    final lines = await file.readAsLines();
    if (lines.length <= kErrorTrapCapacity) return;
    final kept = lines.sublist(lines.length - kErrorTrapCapacity);
    await file.writeAsString(kept.join('\n') + '\n');
  }

  @override
  Future<String?> readAll() async {
    try {
      final file = await _resolveFile();
      if (!await file.exists()) return null;
      return await file.readAsString();
    } catch (_) {
      return null;
    }
  }
}

/// Fábrica usada pelo [installErrorTrap] (resolvida por import condicional:
/// IO usa este arquivo; web usa o stub no-op).
ErrorTrapSink createDefaultErrorTrapSink() => FileErrorTrapSink();
