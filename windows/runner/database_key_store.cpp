// Implementação Windows do cofre de chaves do banco (ADR 0010, F5).
// Veja database_key_store.h para o contrato e as garantias.

#include "database_key_store.h"

#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include <windows.h>
#include <wincrypt.h>
#include <shlobj.h>
#include <objbase.h>

#include <cstdint>
#include <fstream>
#include <map>
#include <sstream>
#include <string>

namespace {

constexpr char kChannelName[] = "remedios_app/database_key_store";
constexpr char kDekDirectory[] = "meus-remedios";  // %APPDATA%\meus-remedios
constexpr char kDekFileName[] = "dek.bin";

// DPAPI: sem LOCAL_MACHINE — proteção escopada no usuário atual.
constexpr DWORD kCryptProtectFlags = 0;

std::string GetAppDataDirectory() {
  char appdata[MAX_PATH] = {0};
  if (SUCCEEDED(SHGetFolderPathA(nullptr, CSIDL_APPDATA, nullptr, 0,
                                 appdata))) {
    return std::string(appdata) + "\\" + kDekDirectory;
  }
  return std::string();
}

std::string GetDekPath() {
  return GetAppDataDirectory() + "\\" + kDekFileName;
}

bool EnsureDekDirectory() {
  const std::string dir = GetAppDataDirectory();
  if (dir.empty()) return false;
  return CreateDirectoryA(dir.c_str(), nullptr) != 0 ||
         GetLastError() == ERROR_ALREADY_EXISTS;
}

// Serialização de operações (docs/security/key-store-concurrency-contract.md):
// mutex nomeado por sessão — atômico até entre múltiplas janelas do app.
class ScopedMutex {
 public:
  explicit ScopedMutex(const std::string& name) {
    std::wstring wide(name.begin(), name.end());
    handle_ = CreateMutexW(nullptr, TRUE, wide.c_str());
    if (handle_ != nullptr) {
      // Tanto para criação nova (já sinalizado dono) quanto paraAlready
      // existente (contenção), espera até 10s e fica dono.
      WaitForSingleObject(handle_, 10000);
    }
  }
  ~ScopedMutex() {
    if (handle_ != nullptr) {
      ReleaseMutex(handle_);
      CloseHandle(handle_);
    }
  }
  bool valid() const { return handle_ != nullptr; }

 private:
  HANDLE handle_ = nullptr;
};

std::string MakeMutexName() {
  DWORD session = 0;
  ProcessIdToSessionId(GetCurrentProcessId(), &session);
  std::ostringstream oss;
  oss << "meus-remedios-db-key-store-" << session;
  return oss.str();
}

// ── DPAPI ────────────────────────────────────────────────────────────────

// Protege [plain] com DPAPI (usuário atual). Vazio => falha.
std::string Protect(const std::string& plain) {
  DATA_BLOB input;
  input.pbData = reinterpret_cast<BYTE*>(const_cast<char*>(plain.data()));
  input.cbData = static_cast<DWORD>(plain.size());
  DATA_BLOB output = {};
  if (!CryptProtectData(&input, L"Meus Remédios — chave do banco", nullptr,
                        nullptr, nullptr, kCryptProtectFlags, &output)) {
    return std::string();
  }
  std::string cipher(reinterpret_cast<char*>(output.pbData), output.cbData);
  LocalFree(output.pbData);
  return cipher;
}

// Retira a proteção DPAPI de [cipher]. Vazio => falha (blob inválido, outro
// usuário ou outra máquina) — traduzida em key_recovery_required.
std::string Unprotect(const std::string& cipher) {
  DATA_BLOB input;
  input.pbData = reinterpret_cast<BYTE*>(const_cast<char*>(cipher.data()));
  input.cbData = static_cast<DWORD>(cipher.size());
  DATA_BLOB output = {};
  if (!CryptUnprotectData(&input, nullptr, nullptr, nullptr, nullptr,
                          kCryptProtectFlags, &output)) {
    return std::string();
  }
  std::string plain(reinterpret_cast<char*>(output.pbData), output.cbData);
  LocalFree(output.pbData);
  return plain;
}

// ── Leitura/escrita atômica do envelope ─────────────────────────────────

bool WriteFileAtomically(const std::string& path, const std::string& bytes) {
  const std::string tmp = path + ".tmp";
  {
    std::ofstream stream(tmp, std::ios::binary | std::ios::trunc);
    if (!stream.is_open()) return false;
    stream.write(bytes.data(), static_cast<std::streamsize>(bytes.size()));
    if (!stream.good()) return false;
  }
  if (!MoveFileExA(tmp.c_str(), path.c_str(),
                   MOVEFILE_REPLACE_EXISTING | MOVEFILE_WRITE_THROUGH)) {
    DeleteFileA(tmp.c_str());
    return false;
  }
  return true;
}

std::string ReadFileBytes(const std::string& path) {
  std::ifstream stream(path, std::ios::binary);
  if (!stream.is_open()) return std::string();
  std::ostringstream oss;
  oss << stream.rdbuf();
  return oss.str();
}

// ── Hex ──────────────────────────────────────────────────────────────────

bool HexDigit(char c, int& out) {
  if (c >= '0' && c <= '9') { out = c - '0'; return true; }
  if (c >= 'a' && c <= 'f') { out = c - 'a' + 10; return true; }
  if (c >= 'A' && c <= 'F') { out = c - 'A' + 10; return true; }
  return false;
}

// Hex (64 chars) => bytes (32). String vazia => inválido.
std::string HexToBytes(const std::string& hex) {
  if (hex.size() != 64) return std::string();
  std::string bytes;
  bytes.reserve(32);
  for (size_t i = 0; i < 64; i += 2) {
    int hi = 0, lo = 0;
    if (!HexDigit(hex[i], hi) || !HexDigit(hex[i + 1], lo)) {
      return std::string();
    }
    bytes.push_back(static_cast<char>((hi << 4) | lo));
  }
  return bytes;
}

std::string BytesToHex(const std::string& bytes) {
  static const char kDigits[] = "0123456789abcdef";
  std::string hex;
  hex.reserve(bytes.size() * 2);
  for (unsigned char b : bytes) {
    hex.push_back(kDigits[b >> 4]);
    hex.push_back(kDigits[b & 0x0F]);
  }
  return hex;
}

// ── Operações do cofre ───────────────────────────────────────────────────

// readKey: devolve a DEK em hex, ou string vazia quando não há chave.
// [error] recebe "key_recovery_required" quando o envelope existe mas não
// abre — nunca apaga, nunca recria.
std::string ReadDek(const std::string& path, std::string& error) {
  ScopedMutex lock(MakeMutexName());
  if (!lock.valid()) {
    error = "key_store_error";
    return std::string();
  }
  const std::string envelope = ReadFileBytes(path);
  if (envelope.empty()) {
    return std::string();  // sem chave (instalação nova) — não é erro.
  }
  const std::string dek = Unprotect(envelope);
  if (dek.size() != 32) {
    // Envelope corrompido ou protegido por outro usuário: recovery.
    error = "key_recovery_required";
    return std::string();
  }
  return BytesToHex(dek);
}

// createKeyIfAbsent: grava a DEK protegida se (e somente se) ainda não
// houver envelope. Devolve false quando já existia (compare-and-set).
bool CreateDekIfAbsent(const std::string& path, const std::string& key_hex,
                       std::string& error) {
  ScopedMutex lock(MakeMutexName());
  if (!lock.valid()) {
    error = "key_store_error";
    return false;
  }
  const std::string dek = HexToBytes(key_hex);
  if (dek.size() != 32) {
    error = "invalid_argument";
    return false;
  }
  if (ReadFileBytes(path).empty()) {
    const std::string envelope = Protect(dek);
    if (envelope.empty() || !EnsureDekDirectory() ||
        !WriteFileAtomically(path, envelope)) {
      error = "key_store_error";
      return false;
    }
    return true;
  }
  return false;  // já existia — nunca sobrescreve.
}

void DeleteDek(const std::string& path) {
  ScopedMutex lock(MakeMutexName());
  DeleteFileA(path.c_str());
}

}  // namespace

void RegisterDatabaseKeyStoreChannel(flutter::BinaryMessenger* messenger) {
  // O canal vive pelo processo (static + posse do messenger): registrado
  // uma vez na criação da janela.
  static flutter::MethodChannel<flutter::EncodableValue>* channel =
      new flutter::MethodChannel<flutter::EncodableValue>(
          messenger, kChannelName,
          &flutter::StandardMethodCodec::GetInstance());

  channel->SetMethodCallHandler(
      [](const flutter::MethodCall<flutter::EncodableValue>& call,
         std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
             result) {
        const std::string dek_path = GetDekPath();

        if (call.method_name().compare("readKey") == 0) {
          std::string error;
          std::string hex = ReadDek(dek_path, error);
          if (!error.empty()) {
            result->Error(error, "A chave do banco não pôde ser recuperada.");
            return;
          }
          if (hex.empty()) {
            // Sem chave (instalação nova): resposta de sucesso SEM valor —
            // null no lado Dart.
            result->Success();
            return;
          }
          result->Success(flutter::EncodableValue(hex));
          return;
        }

        if (call.method_name().compare("createKeyIfAbsent") == 0) {
          const auto* args =
              std::get_if<flutter::EncodableMap>(call.arguments());
          if (args == nullptr) {
            result->Error("invalid_argument", "Argumentos ausentes.");
            return;
          }
          const auto found = args->find(flutter::EncodableValue("keyHex"));
          if (found == args->end()) {
            result->Error("invalid_argument", "keyHex ausente.");
            return;
          }
          const auto* key_hex = std::get_if<std::string>(&found->second);
          if (key_hex == nullptr) {
            result->Error("invalid_argument", "keyHex deve ser string.");
            return;
          }
          std::string error;
          const bool created = CreateDekIfAbsent(dek_path, *key_hex, error);
          if (!error.empty()) {
            result->Error(error,
                          "Não foi possível proteger a chave do banco.");
            return;
          }
          result->Success(flutter::EncodableValue(created));
          return;
        }

        if (call.method_name().compare("deleteKey") == 0) {
          DeleteDek(dek_path);
          result->Success();
          return;
        }

        result->Error("unimplemented", "Método não implementado.");
      });
}
