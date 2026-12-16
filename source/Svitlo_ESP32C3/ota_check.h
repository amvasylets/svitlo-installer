// Перевірка файлу ota.txt для самооновлення. Без Arduino — щоб той самий код перевіряв тест на комп'ютері (tools/test_ota.cpp).
// ota.txt — 4 рядки: версія, розмір svitlo.bin, його SHA-256, підпис перших трьох рядків (ECDSA P-256, hex).
// Секретний ключ підпису — лише у власника плат, у репозиторії його немає (див. tools/sign.mjs).
#pragma once
#include <stdio.h>
#include <string.h>
#include <mbedtls/pk.h>
#include <mbedtls/sha256.h>

static const char OTA_PUBKEY[] =
  "-----BEGIN PUBLIC KEY-----\n"
  "MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEABAeK+fEopMmV09+VOupa8FmnSid\n"
  "2xTPRo5hO1Hssa+s8fwgZKfW3mEH8iwHuyaGjTaevKRmPFdgYt4xbvRJEg==\n"
  "-----END PUBLIC KEY-----\n";

struct OtaInfo { char ver[16]; unsigned long size; char sha[65]; char sig[161]; };

inline void toHex(const unsigned char *d, size_t n, char *out) { for (size_t i = 0; i < n; i++) snprintf(out + i * 2, 3, "%02x", d[i]); }

inline bool otaParse(const char *txt, OtaInfo &o) {
  memset(&o, 0, sizeof(o));
  return sscanf(txt, "%15[0-9.]\n%lu\n%64[0-9a-f]\n%160[0-9a-f]", o.ver, &o.size, o.sha, o.sig) == 4 && strlen(o.sha) == 64 && o.size > 0;
}
inline bool otaSigned(const OtaInfo &o, const char *pub = OTA_PUBKEY) {
  char msg[128]; unsigned char h[32], sig[80]; size_t n = strlen(o.sig) / 2;
  for (size_t i = 0; i < n; i++) { unsigned b; if (sscanf(o.sig + i * 2, "%2x", &b) != 1) return false; sig[i] = b; }
  int len = snprintf(msg, sizeof(msg), "%s\n%lu\n%s\n", o.ver, o.size, o.sha);
  if (mbedtls_sha256((const unsigned char *)msg, len, h, 0) != 0) return false;
  mbedtls_pk_context pk; mbedtls_pk_init(&pk);
  bool ok = mbedtls_pk_parse_public_key(&pk, (const unsigned char *)pub, strlen(pub) + 1) == 0
         && mbedtls_pk_verify(&pk, MBEDTLS_MD_SHA256, h, sizeof(h), sig, n) == 0;
  mbedtls_pk_free(&pk);
  return ok;
}
inline bool otaNewer(const char *a, const char *b) {          // a новіша за b
  int x[3] = {0, 0, 0}, y[3] = {0, 0, 0};
  sscanf(a, "%d.%d.%d", &x[0], &x[1], &x[2]); sscanf(b, "%d.%d.%d", &y[0], &y[1], &y[2]);
  for (int i = 0; i < 3; i++) if (x[i] != y[i]) return x[i] > y[i];
  return false;
}
