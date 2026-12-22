// What an update is checked with before it is installed (docs/desktop-updates.md).
#pragma once
#include <stddef.h>
#include <stdint.h>

// 1 when `signature` (64 bytes) is `key`'s (32 bytes), an Ed25519 public key, for the message.
int cra_signature_verify(const uint8_t *signature, const uint8_t *message, size_t length, const uint8_t *key);

// The SHA-256 of a file read in pieces.
typedef struct {
  uint32_t state[8];
  uint64_t length;
  uint8_t block[64];
} cra_sha256;
void cra_sha256_start(cra_sha256 *hash);
void cra_sha256_add(cra_sha256 *hash, const uint8_t *data, size_t length);
void cra_sha256_end(cra_sha256 *hash, uint8_t digest[32]);
