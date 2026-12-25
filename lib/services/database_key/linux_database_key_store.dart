import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

import 'package:flutter/foundation.dart' show visibleForTesting;

import 'database_key_store.dart';

// libsecret via dart:ffi (ADR 0010): a DEK (hex) é guardada no secret service
// (GNOME Keyring / KWallet via D-Bus). Sem um cofre no ambiente (servidor
// headless), cai no arquivo 0600 com aviso explícito — nunca em texto puro
// silencioso.

// ── Tipos C do libsecret/glib ────────────────────────────────────────────

/// `SecretSchemaAttribute`: { name: utf8, type: SecretSchemaAttributeType }.
final class _SecretSchemaAttribute extends Struct {
  external Pointer<Utf8> name;
  @Uint32()
  external int type;
}

/// `SecretSchema`: { name, flags, attributes[32], _reserved }. Só os campos
/// usados importam — o layout precisa casar com a lib (`attribute_types[32]`
/// de structs de 2 campos + padding para o limite de 32 atributos).
final class _SecretSchema extends Struct {
  external Pointer<Utf8> name;
  @Uint32()
  external int flags;
  @Array(32)
  external Array<_SecretSchemaAttribute> attributes;
}

typedef _StoreSyncNative =
    Int32 Function(
      Pointer<Void> schema,
      Pointer<Utf8> collection,
      Pointer<Utf8> label,
      Pointer<Utf8> password,
      Pointer<Void> cancellable,
      Pointer<Pointer<Void>> error,
    );
typedef _StoreSyncDart =
    int Function(
      Pointer<Void> schema,
      Pointer<Utf8> collection,
      Pointer<Utf8> label,
      Pointer<Utf8> password,
      Pointer<Void> cancellable,
      Pointer<Pointer<Void>> error,
    );

typedef _LookupSyncNative =
    Pointer<Utf8> Function(
      Pointer<Void> schema,
      Pointer<Void> attributes,
      Pointer<Void> cancellable,
      Pointer<Pointer<Void>> error,
    );
typedef _LookupSyncDart =
    Pointer<Utf8> Function(
      Pointer<Void> schema,
      Pointer<Void> attributes,
      Pointer<Void> cancellable,
      Pointer<Pointer<Void>> error,
    );

typedef _ClearSyncNative =
    Int32 Function(
      Pointer<Void> schema,
      Pointer<Void> attributes,
      Pointer<Void> cancellable,
      Pointer<Pointer<Void>> error,
    );
typedef _ClearSyncDart =
    int Function(
      Pointer<Void> schema,
      Pointer<Void> attributes,
      Pointer<Void> cancellable,
      Pointer<Pointer<Void>> error,
    );

typedef _PasswordFreeNative = Void Function(Pointer<Utf8> password);
typedef _PasswordFreeDart = void Function(Pointer<Utf8> password);

typedef _HashTableNewNative =
    Pointer<Void> Function(Pointer<Void> hashFunc, Pointer<Void> equalFunc);
typedef _HashTableNewDart =
    Pointer<Void> Function(Pointer<Void> hashFunc, Pointer<Void> equalFunc);

typedef _HashTableInsertNative =
    Uint32 Function(
      Pointer<Void> hashTable,
      Pointer<Utf8> key,
      Pointer<Utf8> value,
    );
typedef _HashTableInsertDart =
    int Function(
      Pointer<Void> hashTable,
      Pointer<Utf8> key,
      Pointer<Utf8> value,
    );

typedef _HashTableUnrefNative = Void Function(Pointer<Void> hashTable);
typedef _HashTableUnrefDart = void Function(Pointer<Void> hashTable);

/// Bindings de libsecret + glib resolvidas de uma vez (null quando a lib não
/// existe — o fallback de arquivo assume).
@visibleForTesting
class SecretServiceBindings {
  /// Abre as bibliotecas e resolve os símbolos; null se indisponíveis.
  static SecretServiceBindings? load([
    DynamicLibrary Function(String name)? open,
  ]) {
    DynamicLibrary tryOpen(String name) {
      if (open != null) return open(name);
      return DynamicLibrary.open(name);
    }

    late final DynamicLibrary secret;
    late final DynamicLibrary glib;
    try {
      secret = tryOpen('libsecret-1.so.0');
      glib = tryOpen('libglib-2.0.so.0');
    } on ArgumentError {
      return null; // sem secret service no ambiente.
    }

    final store = secret.lookupFunction<_StoreSyncNative, _StoreSyncDart>(
      'secret_password_store_sync',
    );
    final lookup = secret.lookupFunction<_LookupSyncNative, _LookupSyncDart>(
      'secret_password_lookup_sync',
    );
    final clear = secret.lookupFunction<_ClearSyncNative, _ClearSyncDart>(
      'secret_password_clear_sync',
    );
    final free = secret.lookupFunction<_PasswordFreeNative, _PasswordFreeDart>(
      'secret_password_free',
    );
    final hashNew = glib.lookupFunction<_HashTableNewNative, _HashTableNewDart>(
      'g_hash_table_new',
    );
    final hashInsert = glib
        .lookupFunction<_HashTableInsertNative, _HashTableInsertDart>(
          'g_hash_table_insert',
        );
    final hashUnref = glib
        .lookupFunction<_HashTableUnrefNative, _HashTableUnrefDart>(
          'g_hash_table_unref',
        );
    return SecretServiceBindings._(
      store: store,
      lookup: lookup,
      clear: clear,
      free: free,
      hashNew: hashNew,
      hashInsert: hashInsert,
      hashUnref: hashUnref,
    );
  }

  SecretServiceBindings._({
    required _StoreSyncDart store,
    required _LookupSyncDart lookup,
    required _ClearSyncDart clear,
    required _PasswordFreeDart free,
    required _HashTableNewDart hashNew,
    required _HashTableInsertDart hashInsert,
    required _HashTableUnrefDart hashUnref,
  }) : _store = store,
       _lookup = lookup,
       _clear = clear,
       _free = free,
       _hashNew = hashNew,
       _hashInsert = hashInsert,
       _hashUnref = hashUnref;

  final _StoreSyncDart _store;
  final _LookupSyncDart _lookup;
  final _ClearSyncDart _clear;
  final _PasswordFreeDart _free;
  final _HashTableNewDart _hashNew;
  final _HashTableInsertDart _hashInsert;
  final _HashTableUnrefDart _hashUnref;

  /// Guarda [password] sob o schema [schema] com os atributos de [attrs].
  bool storePassword(
    Pointer<Void> schema,
    Pointer<Void> attrs,
    String password,
  ) {
    final passwordPtr = password.toNativeUtf8();
    final labelPtr = 'Meus Remédios — chave do banco'.toNativeUtf8();
    final error = calloc<Pointer<Void>>();
    try {
      final ok = _store(
        schema,
        nullptr, // coleção padrão (login).
        labelPtr,
        passwordPtr,
        nullptr,
        error,
      );
      return ok == 1;
    } finally {
      calloc.free(passwordPtr);
      calloc.free(labelPtr);
      calloc.free(error);
    }
  }

  /// Lê a senha sob o schema [schema] com os atributos de [attrs] (ou null).
  String? lookupPassword(Pointer<Void> schema, Pointer<Void> attrs) {
    final error = calloc<Pointer<Void>>();
    try {
      final result = _lookup(schema, attrs, nullptr, error);
      if (result == nullptr) return null;
      try {
        return result.toDartString();
      } finally {
        _free(result);
      }
    } finally {
      calloc.free(error);
    }
  }

  /// Remove a senha sob o schema [schema] com os atributos de [attrs].
  bool clearPassword(Pointer<Void> schema, Pointer<Void> attrs) {
    final error = calloc<Pointer<Void>>();
    try {
      final removed = _clear(schema, attrs, nullptr, error);
      return removed == 1;
    } finally {
      calloc.free(error);
    }
  }

  /// GHashTable com pares chave/valor utf8 (atributos do schema).
  Pointer<Void> newAttributeTable(Map<String, String> attributes) {
    final table = _hashNew(nullptr, nullptr);
    for (final entry in attributes.entries) {
      _hashInsert(table, entry.key.toNativeUtf8(), entry.value.toNativeUtf8());
    }
    return table;
  }

  void disposeAttributeTable(Pointer<Void> table) => _hashUnref(table);
}

/// Cofre de chaves do banco no Linux (ADR 0010).
///
/// Primeira escolha: secret service via libsecret (GNOME Keyring, KWallet).
/// Sem cofre no ambiente (headless): arquivo `~/.config/meus-remedios/dek`
/// com permissão 0600 e aviso explícito no log — nunca silêncio sobre texto
/// puro.
class LinuxDatabaseKeyStore implements DatabaseKeyStore {
  LinuxDatabaseKeyStore({
    SecretServiceBindings? bindings,
    void Function(String message)? warn,
    Future<String> Function()? homeResolver,
  }) : _bindings = bindings,
       _warn = warn ?? _defaultWarn,
       _homeResolver = homeResolver ?? _defaultHome;

  final SecretServiceBindings? _bindings;
  final void Function(String message) _warn;
  final Future<String> Function() _homeResolver;

  static void _defaultWarn(String message) {
    // print() propositadamente evitado em produção: stderr do processo.
    // ignore: avoid_print
    stderr.writeln(message);
  }

  static Future<String> _defaultHome() async =>
      Platform.environment['HOME'] ?? '/';

  /// true quando o cofre do SO está em uso (exposto para testes/telemetria).
  bool get usesSecretService => _bindings != null;

  String get _user => Platform.environment['USER'] ?? '';

  // ── Contrato DatabaseKeyStore ─────────────────────────────────────────

  @override
  Future<List<int>?> readKey() async {
    if (_bindings case final bindings?) {
      final schema = _newSchema();
      final schemaStrings = _SchemaStrings.from(schema);
      try {
        final attrs = bindings.newAttributeTable({'user': _user});
        try {
          final hex = bindings.lookupPassword(schema.cast<Void>(), attrs);
          if (hex == null) return null;
          return _decodeHex(hex);
        } finally {
          bindings.disposeAttributeTable(attrs);
        }
      } finally {
        schemaStrings.dispose();
        calloc.free(schema);
      }
    }
    return _readFallbackFile();
  }

  @override
  Future<bool> createKeyIfAbsent(List<int> key) async {
    if (key.length != 32) {
      throw ArgumentError('Database key must contain exactly 32 bytes.');
    }
    if (_bindings case final bindings?) {
      final schema = _newSchema();
      final schemaStrings = _SchemaStrings.from(schema);
      try {
        final attrs = bindings.newAttributeTable({'user': _user});
        try {
          // Compare-and-set: primeiro LÊ — nunca sobrescreve chave existente.
          final existing = bindings.lookupPassword(schema.cast<Void>(), attrs);
          if (existing != null) return false;
          final stored = bindings.storePassword(
            schema.cast<Void>(),
            attrs,
            _encodeHex(key),
          );
          if (!stored) {
            throw const DatabaseKeyRecoveryRequiredException(
              'Não foi possível guardar a chave do banco no cofre do sistema.',
            );
          }
          return true;
        } finally {
          bindings.disposeAttributeTable(attrs);
        }
      } finally {
        schemaStrings.dispose();
        calloc.free(schema);
      }
    }
    return _writeFallbackFile(key);
  }

  @override
  Future<void> deleteKey() async {
    if (_bindings case final bindings?) {
      final schema = _newSchema();
      final schemaStrings = _SchemaStrings.from(schema);
      try {
        final attrs = bindings.newAttributeTable({'user': _user});
        try {
          bindings.clearPassword(schema.cast<Void>(), attrs);
        } finally {
          bindings.disposeAttributeTable(attrs);
        }
      } finally {
        schemaStrings.dispose();
        calloc.free(schema);
      }
    }
    final file = await _fallbackFile();
    if (await file.exists()) {
      await file.delete();
    }
  }

  // ── libsecret helpers ──────────────────────────────────────────────────

  /// Aloca o SecretSchema com um único atributo `user` (string). As strings
  /// referenciadas ficam vivas até [_SchemaStrings.dispose].
  Pointer<_SecretSchema> _newSchema() {
    final schema = calloc<_SecretSchema>();
    final name = 'meus-remedios.dek'.toNativeUtf8();
    final attrName = 'user'.toNativeUtf8();
    schema.ref.name = name;
    schema.ref.flags = 0; // SECRET_SCHEMA_NONE.
    schema.ref.attributes[0].name = attrName;
    schema.ref.attributes[0].type = 0; // SECRET_SCHEMA_ATTRIBUTE_STRING.
    return schema;
  }

  // ── Fallback de arquivo (sem secret service) ────────────────────────────

  Future<File> _fallbackFile() async {
    final home = await _homeResolver();
    return File('$home/.config/meus-remedios/dek');
  }

  Future<List<int>?> _readFallbackFile() async {
    final file = await _fallbackFile();
    if (!await file.exists()) return null;
    try {
      final hex = (await file.readAsString()).trim();
      if (hex.isEmpty) return null;
      return _decodeHex(hex);
    } on FileSystemException {
      throw const DatabaseKeyRecoveryRequiredException(
        'A chave do banco não pôde ser lida do cofre local.',
      );
    }
  }

  Future<bool> _writeFallbackFile(List<int> key) async {
    final file = await _fallbackFile();
    if (await file.exists()) return false; // compare-and-set.
    await file.parent.create(recursive: true);
    _warn(
      'Aviso (ADR 0010): sem cofre do sistema (secret service) neste '
      'ambiente — a chave do banco vai para um arquivo 0600 em '
      '${file.path}. Instale/abra um keyring (GNOME Keyring/KWallet) para '
      'proteção nativa.',
    );
    try {
      await file.writeAsString(
        _encodeHex(key),
        mode: FileMode.writeOnly,
        flush: true,
      );
      // 0600 (0o600): dono lê/escreve; grupo e outros, nada — via chmod(2)
      // (dart:io não expõe chmod no File).
      _chmod0600(file.path);
    } on FileSystemException {
      throw const DatabaseKeyRecoveryRequiredException(
        'Não foi possível guardar a chave do banco no cofre local.',
      );
    }
    return true;
  }

  /// chmod(2) via FFI: 0600 no arquivo da DEK (dart:io não expõe chmod).
  void _chmod0600(String path) {
    final lib = DynamicLibrary.process();
    final chmod = lib
        .lookupFunction<
          Int32 Function(Pointer<Utf8>, Uint32),
          int Function(Pointer<Utf8>, int)
        >('chmod');
    final pathPtr = path.toNativeUtf8();
    try {
      chmod(pathPtr, 0x180); // 0o600.
    } finally {
      calloc.free(pathPtr);
    }
  }

  // ── Hex ────────────────────────────────────────────────────────────────

  String _encodeHex(List<int> bytes) =>
      bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

  List<int> _decodeHex(String hex) {
    if (hex.length != 64) {
      throw const DatabaseKeyRecoveryRequiredException(
        'A chave recuperada tem comprimento inválido.',
      );
    }
    return List<int>.generate(64 ~/ 2, (i) {
      final byte = int.tryParse(hex.substring(i * 2, i * 2 + 2), radix: 16);
      if (byte == null) {
        throw const DatabaseKeyRecoveryRequiredException(
          'A chave recuperada tem formato inválido.',
        );
      }
      return byte;
    });
  }
}

/// Strings UTF-8 referenciadas por um [_SecretSchema] — liberadas quando o
/// schema deixa de ser usado.
class _SchemaStrings {
  _SchemaStrings.from(Pointer<_SecretSchema> schema)
    : _name = schema.ref.name,
      _attrName = schema.ref.attributes[0].name;

  final Pointer<Utf8> _name;
  final Pointer<Utf8> _attrName;

  void dispose() {
    calloc.free(_name);
    calloc.free(_attrName);
  }
}
