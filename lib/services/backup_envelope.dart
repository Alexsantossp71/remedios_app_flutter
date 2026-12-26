/// Envelope tipado do arquivo de backup (P2-4 da auditoria arquitetural).
///
/// O formato em disco continua sendo o mesmo JSON estável e independente de
/// modelo — backups antigos continuam restauráveis byte a byte. O envelope
/// tipa a fronteira do serviço em memória: `BackupService.exportAll()` devolve
/// um [BackupEnvelope] e `restore` passa a consumir o tipo, eliminando o
/// vazamento de `Map<String, dynamic>` na API pública.
///
/// Onda 1 (avaliação pós-3.5.0): integridade criptográfica do conteúdo.
/// Novos backups carregam um [checksum] SHA-256 do conteúdo serializado das
/// tabelas; a leitura recalcula e rejeita arquivo corrompido ou alterado
/// (troca de valores entre tabelas, edição manual do JSON, download
/// truncado). O campo cobre SÓ `tables`: metadados (versões, carimbo) não
/// invalidam o conteúdo — e o mesmo checksum permite comparar dois backups
/// quanto ao conteúdo. Backups antigos sem checksum continuam aceitos (a
/// verificação é opcional por design, não por omissão); nos backups
/// criptografados o checksum soma-se ao MAC do AES-GCM — a autenticação
/// forte continua sendo a do envelope criptografado.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

class BackupEnvelope {
  const BackupEnvelope({
    required this.formatVersion,
    required this.schemaVersion,
    required this.exportedAt,
    required this.tables,
    this.checksum,
  });

  /// Marcador de origem: arquivos de outros apps/JSONs soltos são rejeitados.
  static const String appMarker = 'remedios-app';

  /// Versão do formato do arquivo de backup (independe do schema do banco).
  static const int currentFormatVersion = 1;

  /// Versão do schema de dados incluído no backup. Acompanha a versão
  /// atual do banco; versões antigas continuam aceitas na restauração.
  static const int maxSchemaVersion = 12;

  final int formatVersion;
  final int schemaVersion;

  /// Carimbo de data/hora da exportação (serializado em UTC no JSON).
  final DateTime exportedAt;

  /// Linhas brutas por tabela (pais antes de filhos na restauração — a
  /// ordem de inserção é responsabilidade do [BackupService]).
  final Map<String, List<Map<String, dynamic>>> tables;

  /// SHA-256 (hex) do conteúdo serializado das tabelas. Nulo em backups
  /// antigos — a ausência não rejeita o arquivo.
  final String? checksum;

  /// Checksum canônico do conteúdo: SHA-256 do `jsonEncode` das tabelas.
  ///
  /// O `jsonEncode` de `Map` é determinístico em Dart (LinkedHashMap
  /// preserva a ordem de inserção) e o round-trip JSON preserva a ordem de
  /// chaves e a representação de números — por isso a mesma expressão
  /// reconstrói o valor idêntico na exportação e na leitura.
  static String computeChecksum(
    Map<String, List<Map<String, dynamic>>> tables,
  ) => sha256.convert(utf8.encode(jsonEncode(tables))).toString();

  /// Serializa para o mapa JSON do formato estável do arquivo de backup.
  ///
  /// O checksum é calculado aqui (e não na exportação) para que TODO
  /// envelope serializado por este app saia com integridade declarada,
  /// inclusive envelopes construídos direto em testes.
  Map<String, dynamic> toJson() => {
    'app': appMarker,
    'formatVersion': formatVersion,
    'schemaVersion': schemaVersion,
    'exportedAt': exportedAt.toUtc().toIso8601String(),
    'checksum': checksum ?? computeChecksum(tables),
    'tables': tables,
  };

  /// Faz o parse de um backup decodificado (ex.: `jsonDecode` de um arquivo)
  /// validando marcador, versões, integridade e estrutura das tabelas.
  ///
  /// Lança [BackupFormatException] quando o arquivo não é um backup válido
  /// deste app, é de formato/schema mais novo que o app suporta, tem
  /// estrutura de tabela inválida OU não confere com o checksum declarado
  /// (conteúdo corrompido/alterado — nada é restaurado). Backups antigos
  /// sem checksum passam pela mesma leitura. As chaves de integridade por
  /// linha (PKs/FKs) são validadas pelo `BackupService.restore`, que
  /// conhece a ordem e a dependência entre tabelas.
  factory BackupEnvelope.fromJson(Map<String, dynamic> raw) {
    if (raw['app'] != appMarker) {
      throw const BackupFormatException(
        'Este arquivo não é um backup do Meus Remédios.',
      );
    }

    final format = _readInt(raw['formatVersion']);
    if (format == null || format > currentFormatVersion) {
      throw BackupFormatException(
        'Formato de backup ($format) é mais novo que este app suporta '
        '($currentFormatVersion). Atualize o app.',
      );
    }

    final schema = _readInt(raw['schemaVersion']);
    if (schema == null || schema > maxSchemaVersion) {
      throw BackupFormatException(
        'O backup foi feito por uma versão mais nova do app '
        '(schema $schema > $maxSchemaVersion). Atualize o app.',
      );
    }

    final rawTables = raw['tables'];
    final tables = <String, List<Map<String, dynamic>>>{};
    if (rawTables != null) {
      if (rawTables is! Map) {
        throw const BackupFormatException('"tables" deveria ser um objeto.');
      }
      rawTables.cast<String, dynamic>().forEach((table, value) {
        if (value is! List) {
          throw BackupFormatException('"tables.$table" deveria ser uma lista.');
        }
        final rows = <Map<String, dynamic>>[];
        for (var i = 0; i < value.length; i++) {
          final row = value[i];
          if (row is! Map) {
            throw BackupFormatException(
              'Linha $i de "$table" não é um objeto JSON.',
            );
          }
          rows.add(row.cast<String, dynamic>());
        }
        tables[table] = rows;
      });
    }

    final exportedAtRaw = raw['exportedAt'];
    final exportedAt = exportedAtRaw is String
        ? DateTime.tryParse(exportedAtRaw)
        : null;

    // Integridade (Onda 1): o checksum declarado é recalculado sobre as
    // tabelas JÁ parseadas — divergência significa conteúdo corrompido ou
    // alterado, e a leitura inteira falha antes de qualquer alteração no
    // banco. Ausente (backups antigos) = sem verificação, aceito igual.
    final declaredChecksum = raw['checksum'];
    if (declaredChecksum is String && declaredChecksum.isNotEmpty) {
      final actual = computeChecksum(tables);
      if (actual != declaredChecksum) {
        throw const BackupFormatException(
          'O conteúdo do backup não confere com o checksum registrado — '
          'arquivo corrompido ou alterado. Nada foi restaurado.',
        );
      }
    }

    return BackupEnvelope(
      formatVersion: format,
      schemaVersion: schema,
      // Backups antigos de versões anteriores ao carimbo restauram igual;
      // o campo é informativo e não participa da validação.
      exportedAt: exportedAt ?? DateTime.now(),
      tables: tables,
      checksum: declaredChecksum is String && declaredChecksum.isNotEmpty
          ? declaredChecksum
          : null,
    );
  }

  static int? _readInt(dynamic value) => value is int ? value : null;
}

/// O arquivo não é um backup válido deste app.
class BackupFormatException implements Exception {
  const BackupFormatException(this.message);

  final String message;

  @override
  String toString() => message;
}
