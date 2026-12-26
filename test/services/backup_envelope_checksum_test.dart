import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_app_flutter/services/backup_crypto_service.dart';
import 'package:remedios_app_flutter/services/backup_service.dart';

/// Regressão da Onda 1 (avaliação pós-3.5.0): integridade criptográfica do
/// conteúdo do backup. Backups novos carregam checksum SHA-256 do conteúdo;
/// arquivos corrompidos ou editados são rejeitados ANTES de qualquer
/// alteração no banco. Backups antigos (sem checksum) continuam aceitos.
void main() {
  BackupEnvelope buildEnvelope({DateTime? exportedAt}) {
    return BackupEnvelope(
      formatVersion: BackupEnvelope.currentFormatVersion,
      schemaVersion: BackupEnvelope.maxSchemaVersion,
      exportedAt: exportedAt ?? DateTime.utc(2026, 12, 20, 10, 30),
      tables: {
        'treatments': [
          {
            'id': 'treat-1',
            'name': 'Amoxicilina',
            'dosage': '500mg',
            'doseTimes': [
              {'hour': 8, 'minute': 0},
            ],
            'weekdays': const <int>[],
            'stock': 14,
            'refillThreshold': 4,
            'isArchived': false,
          },
        ],
        'dose_events': [
          {
            'id': 'dose-1',
            'treatment_id': 'treat-1',
            'scheduled_at': '2026-12-20T08:00:00.000Z',
            'status': 'taken',
          },
        ],
        'doctors': const <Map<String, dynamic>>[],
      },
    );
  }

  Map<String, dynamic> roundTripJson(BackupEnvelope envelope) =>
      jsonDecode(jsonEncode(envelope.toJson())) as Map<String, dynamic>;

  group('checksum — exportação', () {
    test('toJson declara o checksum do conteúdo das tabelas', () {
      final json = buildEnvelope().toJson();
      final declared = json['checksum'];
      expect(declared, isA<String>());
      expect(declared, BackupEnvelope.computeChecksum(buildEnvelope().tables));
      // 64 hex = SHA-256 em hex.
      expect((declared as String).length, 64);
    });

    test('checksum cobre SÓ o conteúdo: mesmo conteúdo + outro carimbo = '
        'mesmo checksum', () {
      final first = buildEnvelope(
        exportedAt: DateTime.utc(2026, 12, 20, 10, 30),
      ).toJson();
      final second = buildEnvelope(
        exportedAt: DateTime.utc(2027, 1, 5, 22, 0),
      ).toJson();
      expect(first['checksum'], second['checksum']);
    });

    test('conteúdo diferente gera checksum diferente', () {
      final first = buildEnvelope().toJson();
      final other = buildEnvelope();
      other.tables['treatments']!.first['name'] = 'Dipirona';
      expect(
        first['checksum'],
        isNot(BackupEnvelope.computeChecksum(other.tables)),
      );
    });
  });

  group('checksum — leitura', () {
    test('round-trip JSON preserva o checksum e restaura', () {
      final json = roundTripJson(buildEnvelope());
      final parsed = BackupEnvelope.fromJson(json);
      expect(parsed.checksum, isNotNull);
      expect(parsed.checksum, BackupEnvelope.computeChecksum(parsed.tables));
      expect(parsed.tables['treatments']!.first['name'], 'Amoxicilina');
    });

    test('arquivo corrompido (linha editada no JSON) é rejeitado', () {
      final json = roundTripJson(buildEnvelope());
      (json['tables'] as Map)['treatments'][0]['name'] = 'Editado';
      expect(
        () => BackupEnvelope.fromJson(json),
        throwsA(
          isA<BackupFormatException>().having(
            (e) => e.message,
            'message',
            contains('checksum'),
          ),
        ),
      );
    });

    test('arquivo com checksum trocado manualmente é rejeitado', () {
      final json = roundTripJson(buildEnvelope());
      json['checksum'] = 'f' * 64;
      expect(
        () => BackupEnvelope.fromJson(json),
        throwsA(isA<BackupFormatException>()),
      );
    });

    test('backup ANTIGO sem checksum continua aceito (compatibilidade)', () {
      final json = roundTripJson(buildEnvelope());
      json.remove('checksum');
      final parsed = BackupEnvelope.fromJson(json);
      expect(parsed.checksum, isNull);
      expect(parsed.tables['treatments']!.length, 1);
      expect(parsed.tables['dose_events']!.length, 1);
    });
  });

  group('checksum — backup criptografado', () {
    test('envelope criptografado preserva e valida o checksum', () async {
      final encrypted = await BackupCryptoService.instance.encrypt(
        buildEnvelope().toJson(),
        'senha-segura-123',
      );
      expect(BackupCryptoService.instance.isEncrypted(encrypted), isTrue);

      final decrypted = await BackupCryptoService.instance.decrypt(
        encrypted,
        'senha-segura-123',
      );
      final parsed = BackupEnvelope.fromJson(decrypted);
      expect(parsed.checksum, isNotNull);
      expect(parsed.checksum, BackupEnvelope.computeChecksum(parsed.tables));
    });

    test(
      'criptografado com payload adulterado NÃO descriptografa (MAC)',
      () async {
        // Defesa em profundidade: o checksum protege o JSON em claro; no
        // envelope criptografado quem protege primeiro é o MAC do AES-GCM.
        final encrypted = await BackupCryptoService.instance.encrypt(
          buildEnvelope().toJson(),
          'senha-segura-123',
        );
        // Inverte um byte do ciphertext — o MAC deve falhar ANTES de qualquer
        // parse de conteúdo (a mensagem de erro NÃO revela dados).
        final ciphertext = base64Decode(encrypted['ciphertext'] as String);
        ciphertext[0] = ciphertext[0] ^ 0xFF;
        encrypted['ciphertext'] = base64Encode(ciphertext);
        await expectLater(
          BackupCryptoService.instance.decrypt(encrypted, 'senha-segura-123'),
          throwsA(isA<BackupCryptoException>()),
        );
      },
    );
  });

  group('summarize — prévia de restauração', () {
    test('conta o conteúdo sem tocar no banco', () {
      final envelope = buildEnvelope();
      final summary = BackupService.summarize(envelope);
      expect(summary.treatments, 1);
      expect(summary.doseEvents, 1);
      expect(summary.doctors, 0);
      expect(summary.hasUserProfile, isFalse);
      expect(summary.describe(), contains('1 tratamentos'));
      expect(summary.describe(), contains('1 doses'));
    });
  });
}
