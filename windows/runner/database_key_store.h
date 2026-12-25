// Copyright 2026 Meus Remédios. COFRE DE CHAVES DO BANCO (Windows).
//
// Implementa o contrato do canal `remedios_app/database_key_store`
// (mesmo protocolo do Android/iOS/macOS):
//
//   readKey()                 -> String? (hex, 64 chars) ou null
//   createKeyIfAbsent(keyHex) -> bool (compare-and-set atômico)
//   deleteKey()               -> void
//
// A DEK de 32 bytes (256 bits) é gerada no lado Dart (CSPRNG) e entregue em
// hex. Aqui ela é protegida com DPAPI — CryptProtectData sem
// CRYPTPROTECT_LOCAL_MACHINE (escopo usuário-atual): só o mesmo usuário, na
// mesma máquina, consegue abrir o envelope. O blob DPAPI é a própria
// envelope (autenticado e cifrado internamente pelo Windows; função de
// proteção AES-GCM + HMAC no PBLOB) e fica em
// `%APPDATA%\meus-remedios\dek.bin`, herdando a ACL do perfil do usuário.
//
// Concorrência: mutex nomeado por sessão serializa as operações
// (contrato docs/security/key-store-concurrency-contract.md); escrita em
// arquivo temporário + MoveFileEx atômico. Falha segura: envelope
// incompleto/corrompido => erro `key_recovery_required` — NUNCA recria chave
// sobre envelope existente.
#ifndef FLUTTER_DATABASE_KEY_STORE_H_
#define FLUTTER_DATABASE_KEY_STORE_H_

#include <flutter/binary_messenger.h>
#include <flutter/method_channel.h>

#include <string>

// Registra o canal `remedios_app/database_key_store` no engine (o mensageiro
// vive pelo processo — o canal é criado uma vez por janela).
void RegisterDatabaseKeyStoreChannel(flutter::BinaryMessenger* messenger);

#endif  // FLUTTER_DATABASE_KEY_STORE_H_
