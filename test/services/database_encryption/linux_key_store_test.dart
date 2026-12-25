import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:remedios_app_flutter/services/database_key/database_key_store.dart';
import 'package:remedios_app_flutter/services/database_key/linux_database_key_store.dart';

/// Cofre de chaves Linux (ADR 0010, F5): o caminho de fallback — sem
/// secret service — grava a DEK em arquivo 0600 com aviso explícito, com
/// compare-and-set (nunca sobrescreve). O caminho libsecret só existe com
/// um cofre real no ambiente (headless: fallback). Fora do Linux a suíte
/// não roda: o cofre exerce FFI de SO (chmod(2) via DynamicLibrary).
void main() {
  if (!Platform.isLinux) {
    // Fora do Linux não há chmod(2) nem cofre local — nada a testar aqui.
    return;
  }
  late Directory home;

  setUp(() {
    home = Directory.systemTemp.createTempSync('meus-remedios-key-');
  });

  tearDown(() {
    if (home.existsSync()) home.deleteSync(recursive: true);
  });

  LinuxDatabaseKeyStore newStore({void Function(String)? warn}) =>
      LinuxDatabaseKeyStore(
        bindings: null, // headless: sem secret service.
        warn: warn ?? (_) {},
        homeResolver: () async => home.path,
      );

  final dek = List<int>.generate(32, (i) => i);

  test('sem chave: readKey devolve null (instalação nova)', () async {
    final key = await newStore().readKey();
    expect(key, isNull);
  });

  test('createKeyIfAbsent grava o hex da DEK uma única vez', () async {
    final store = newStore();
    expect(await store.createKeyIfAbsent(dek), isTrue);

    final file = File('${home.path}/.config/meus-remedios/dek');
    expect(await file.exists(), isTrue);
    expect(
      (await file.readAsString()).trim(),
      dek.map((b) => b.toRadixString(16).padLeft(2, '0')).join(),
    );
  });

  test('segunda criação NÃO sobrescreve (compare-and-set)', () async {
    final store = newStore();
    expect(await store.createKeyIfAbsent(dek), isTrue);
    expect(await store.createKeyIfAbsent(List<int>.filled(32, 9)), isFalse);

    // A chave gravada continua sendo a primeira.
    final key = await store.readKey();
    expect(key, dek);
  });

  test('readKey devolve a DEK gravada (roundtrip)', () async {
    final store = newStore();
    await store.createKeyIfAbsent(dek);
    expect(await store.readKey(), dek);
  });

  test('DEK com tamanho errado nem chega ao disco', () async {
    final store = newStore();
    await expectLater(
      store.createKeyIfAbsent(List.filled(31, 0)),
      throwsArgumentError,
    );
    expect(
      await File('${home.path}/.config/meus-remedios/dek').exists(),
      isFalse,
    );
  });

  test('deleteKey remove o arquivo', () async {
    final store = newStore();
    await store.createKeyIfAbsent(dek);
    await store.deleteKey();
    expect(await store.readKey(), isNull);
  });

  test(
    'arquivo do fallback nasce 0600 (dono lê/escreve, resto nada)',
    () async {
      final store = newStore();
      await store.createKeyIfAbsent(dek);
      final file = File('${home.path}/.config/meus-remedios/dek');
      final mode = await file.stat();
      // 0o600 = 384: usuário rw; grupo e outros sem permissão.
      expect(mode.mode & 0xFFF, 384);
    },
  );

  test('aviso explícito quando cai no fallback (nunca silêncio)', () async {
    final warnings = <String>[];
    final store = newStore(warn: warnings.add);
    await store.createKeyIfAbsent(dek);
    expect(warnings, hasLength(1));
    expect(warnings.single, contains('sem cofre do sistema'));
  });

  test('hex inválido no arquivo vira recovery (fail-closed)', () async {
    final dir = Directory('${home.path}/.config/meus-remedios');
    dir.createSync(recursive: true);
    File('${dir.path}/dek').writeAsStringSync('zz' * 32);

    await expectLater(
      newStore().readKey(),
      throwsA(isA<DatabaseKeyRecoveryRequiredException>()),
    );
  });

  test('hex com comprimento errado vira recovery (fail-closed)', () async {
    final dir = Directory('${home.path}/.config/meus-remedios');
    dir.createSync(recursive: true);
    File('${dir.path}/dek').writeAsStringSync('0011');

    await expectLater(
      newStore().readKey(),
      throwsA(isA<DatabaseKeyRecoveryRequiredException>()),
    );
  });

  test('usesSecretService reflete a presença das bindings', () {
    expect(newStore().usesSecretService, isFalse);
  });
}
