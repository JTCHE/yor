#include "cra_signature.h"

#include <stdlib.h>
#include <string.h>

// TweetNaCl 20140427 (tweetnacl.cr.yp.to), public domain, as published: tweetnacl.h and tweetnacl.c, whose suffix here only
// keeps SwiftPM from compiling it alone. Of it, only the check of a signature is used: nothing here makes keys or signs.
#include "tweetnacl.inc"

void randombytes(unsigned char *bytes, unsigned long long length) {
  (void)bytes, (void)length;
  abort();
}

int cra_signature_verify(const uint8_t *signature, const uint8_t *message, size_t length, const uint8_t *key) {
  // The list of a release's files: a few lines.
  if (length > 1 << 20) return 0;
  const size_t whole = length + crypto_sign_BYTES;
  unsigned char *in = malloc(whole), *out = malloc(whole);
  unsigned long long opened = 0;
  int good = 0;
  if (in && out) {
    memcpy(in, signature, crypto_sign_BYTES);
    if (length) memcpy(in + crypto_sign_BYTES, message, length);
    good = crypto_sign_open(out, &opened, in, whole, key) == 0 && opened == length;
  }
  free(in);
  free(out);
  return good;
}

static const uint32_t kRound[64] = {
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be,
    0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa,
    0x5cb0a9dc, 0x76f988da, 0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967, 0x27b70a85,
    0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3,
    0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070, 0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f,
    0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2};

static uint32_t turn(uint32_t x, int n) { return x >> n | x << (32 - n); }

static void take(uint32_t state[8], const uint8_t *block) {
  uint32_t w[64], v[8];
  for (int i = 0; i < 16; i++) w[i] = (uint32_t)block[i * 4] << 24 | (uint32_t)block[i * 4 + 1] << 16 | (uint32_t)block[i * 4 + 2] << 8 | block[i * 4 + 3];
  for (int i = 16; i < 64; i++) {
    const uint32_t a = w[i - 15], b = w[i - 2];
    w[i] = w[i - 16] + (turn(a, 7) ^ turn(a, 18) ^ a >> 3) + w[i - 7] + (turn(b, 17) ^ turn(b, 19) ^ b >> 10);
  }
  memcpy(v, state, sizeof v);
  for (int i = 0; i < 64; i++) {
    const uint32_t one = v[7] + (turn(v[4], 6) ^ turn(v[4], 11) ^ turn(v[4], 25)) + ((v[4] & v[5]) ^ (~v[4] & v[6])) + kRound[i] + w[i];
    const uint32_t two = (turn(v[0], 2) ^ turn(v[0], 13) ^ turn(v[0], 22)) + ((v[0] & v[1]) ^ (v[0] & v[2]) ^ (v[1] & v[2]));
    memmove(v + 1, v, 7 * sizeof *v);
    v[4] += one;
    v[0] = one + two;
  }
  for (int i = 0; i < 8; i++) state[i] += v[i];
}

void cra_sha256_start(cra_sha256 *hash) {
  static const uint32_t start[8] = {0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19};
  memset(hash, 0, sizeof *hash);
  memcpy(hash->state, start, sizeof start);
}

void cra_sha256_add(cra_sha256 *hash, const uint8_t *data, size_t length) {
  size_t held = hash->length % 64;
  hash->length += length;
  while (length) {
    if (!held && length >= 64) {
      take(hash->state, data);
      data += 64, length -= 64;
      continue;
    }
    const size_t some = length < 64 - held ? length : 64 - held;
    memcpy(hash->block + held, data, some);
    held += some, data += some, length -= some;
    if (held == 64) take(hash->state, hash->block), held = 0;
  }
}

void cra_sha256_end(cra_sha256 *hash, uint8_t digest[32]) {
  const uint64_t bits = hash->length * 8;
  const uint8_t one = 0x80, none = 0;
  uint8_t size[8];
  for (int i = 0; i < 8; i++) size[i] = (uint8_t)(bits >> (56 - 8 * i));
  cra_sha256_add(hash, &one, 1);
  while (hash->length % 64 != 56) cra_sha256_add(hash, &none, 1);
  cra_sha256_add(hash, size, 8);
  for (int i = 0; i < 32; i++) digest[i] = (uint8_t)(hash->state[i / 4] >> (24 - 8 * (i % 4)));
}
