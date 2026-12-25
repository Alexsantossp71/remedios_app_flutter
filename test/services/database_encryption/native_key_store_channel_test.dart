import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:remedios_app_flutter/services/database_key/android_database_key_store.dart';
import 'package:remedios_app_flutter/services/database_key/database_key_store.dart';
import 'package:remedios_app_flutter/services/database_key/native_database_key_store.dart';

/// Contrato do canal `remedios_app/database_key_store` (F5, avaliação de
/// 25/12/2026): os hosts nativos — Kotlin (Android), Swift (iOS/macOS) e C++
/// (Windows) — e o wrapper Dart precisam concordar sobre:
///
///   readKey()                 -> String? (hex, 64 chars) | null
///   createKeyIfAbsent(keyHex) -> bool          (args: {'keyHex': <64 hex>})
///   deleteKey()               -> void
///   erros: PlatformException com código 'key_recovery_required' |
///   'key_store_error' | 'invalid_argument' e MissingPluginException — todos
///   traduzidos para DatabaseKeyRecoveryRequiredException (fail-closed).
///
/// Estes testes travam o protocolo no lado Dart: qualquer divergência de
/// host nativo quebra aqui antes de quebrar em produção.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('remedios_app/database_key_store');
  late List<String> invoked;
  late List<Object?> argList;
  late Object? Function(String method, Object? args) handler;

  void mockChannel() {
    TestWidgetsFlutterBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          invoked.add(call.method);
          argList.add(call.arguments);
          return handler(call.method, call.arguments);
        });
  }

  setUp(() {
    invoked = [];
    argList = [];
    handler = (method, args) => null;
  });

  tearDown(() {
    TestWidgetsFlutterBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  group('readKey — protocolo', () {
    test('null do host significa "sem chave" (instalação nova)', () async {
      mockChannel();
      final store = AndroidDatabaseKeyStore();
      final key = await store.readKey();
      expect(key, isNull);
      expect(invoked, ['readKey']);
    });

    test('hex de 64 chars decai para 32 bytes', () async {
      handler = (method, args) =>
          '00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff';
      mockChannel();
      final key = await AndroidDatabaseKeyStore().readKey();
      expect(key, hasLength(32));
      expect(key!.sublist(0, 4), [0x00, 0x11, 0x22, 0x33]);
    });

    test(
      'hex com comprimento errado vira recovery (nunca chave parcial)',
      () async {
        handler = (method, args) => '0011';
        mockChannel();
        await expectLater(
          AndroidDatabaseKeyStore().readKey(),
          throwsA(isA<DatabaseKeyRecoveryRequiredException>()),
        );
      },
    );

    test('hex inválido vira recovery', () async {
      handler = (method, args) => 'z' * 64;
      mockChannel();
      await expectLater(
        AndroidDatabaseKeyStore().readKey(),
        throwsA(isA<DatabaseKeyRecoveryRequiredException>()),
      );
    });

    test('PlatformException key_recovery_required vira recovery', () async {
      handler = (method, args) => throw PlatformException(
        code: 'key_recovery_required',
        message: 'envelope corrompido',
      );
      mockChannel();
      await expectLater(
        AndroidDatabaseKeyStore().readKey(),
        throwsA(
          isA<DatabaseKeyRecoveryRequiredException>().having(
            (e) => e.message,
            'message',
            contains('envelope corrompido'),
          ),
        ),
      );
    });

    test('MissingPluginException vira recovery (fail-closed)', () async {
      handler = (method, args) => throw MissingPluginException();
      mockChannel();
      await expectLater(
        AndroidDatabaseKeyStore().readKey(),
        throwsA(isA<DatabaseKeyRecoveryRequiredException>()),
      );
    });
  });

  group('createKeyIfAbsent — protocolo', () {
    final dek = List<int>.generate(32, (i) => i);

    test('envia keyHex de 64 chars e devolve o bool do host', () async {
      handler = (method, args) => true;
      mockChannel();
      final created = await AndroidDatabaseKeyStore().createKeyIfAbsent(dek);
      expect(created, isTrue);
      expect(invoked, ['createKeyIfAbsent']);
      final args = argList.single! as Map<Object?, Object?>;
      expect(args['keyHex'], hasLength(64));
      expect(
        args['keyHex'],
        dek.map((b) => b.toRadixString(16).padLeft(2, '0')).join(),
      );
    });

    test('host sem chave (false) devolve false sem exceção', () async {
      handler = (method, args) => false;
      mockChannel();
      final created = await AndroidDatabaseKeyStore().createKeyIfAbsent(dek);
      expect(created, isFalse);
    });

    test('DEK de tamanho errado nem chega ao host (ArgumentError)', () async {
      mockChannel();
      await expectLater(
        AndroidDatabaseKeyStore().createKeyIfAbsent(List.filled(31, 0)),
        throwsArgumentError,
      );
      expect(invoked, isEmpty);
    });

    test('PlatformException key_store_error vira recovery', () async {
      handler = (method, args) => throw PlatformException(
        code: 'key_store_error',
        message: 'falha DPAPI/Keychain/Keystore',
      );
      mockChannel();
      await expectLater(
        AndroidDatabaseKeyStore().createKeyIfAbsent(dek),
        throwsA(isA<DatabaseKeyRecoveryRequiredException>()),
      );
    });
  });

  group('deleteKey — protocolo', () {
    test('invoca deleteKey sem argumentos', () async {
      mockChannel();
      await AndroidDatabaseKeyStore().deleteKey();
      expect(invoked, ['deleteKey']);
      expect(argList.single, isNull);
    });
  });

  group('NativeDatabaseKeyStore — delega o MESMO contrato', () {
    test('todas as operações passam pelo canal idêntico', () async {
      handler = (method, args) => method == 'readKey' ? '00' * 32 : true;
      mockChannel();
      final store = NativeDatabaseKeyStore();

      expect(await store.readKey(), hasLength(32));
      expect(await store.createKeyIfAbsent(List<int>.filled(32, 1)), isTrue);
      await store.deleteKey();

      expect(invoked, ['readKey', 'createKeyIfAbsent', 'deleteKey']);
      final createArgs = argList[1]! as Map<Object?, Object?>;
      expect(createArgs['keyHex'], hasLength(64));
    });
  });
}
