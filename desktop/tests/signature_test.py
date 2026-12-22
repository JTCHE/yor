#!/usr/bin/env python3
"""signature_test.py <library>: desktop/signature against RFC 8032's vectors, OpenSSL's signatures and hashlib.

The keys are the RFC's published ones, or made here and thrown away."""
import ctypes
import hashlib
import os
import subprocess
import sys
import tempfile

lib = ctypes.CDLL(sys.argv[1])
lib.cra_signature_verify.argtypes = [ctypes.c_char_p, ctypes.c_char_p, ctypes.c_size_t, ctypes.c_char_p]


def good(signature, message, key):
    return lib.cra_signature_verify(signature, message, len(message), key) == 1


# RFC 8032, 7.1: tests 1, 2 and 3.
for key, message, signature in [
    ("d75a980182b10ab7d54bfed3c964073a0ee172f3daa62325af021a68f707511a", "",
     "e5564300c360ac729086e2cc806e828a84877f1eb8e5d974d873e065224901555fb8821590a33bacc61e39701cf9b46bd25bf5f0595bbe24655141438e7a100b"),
    ("3d4017c3e843895a92b70aa74d1b7ebc9c982ccf2ec4968cc0cd55f12af4660c", "72",
     "92a009a9f0d4cab8720e820b5f642540a2b27b5416503f8fb3762223ebdb69da085ac1e43e15996e458f3613d0f11d8c387b2eaeb4302aeeb00d291612bb0c00"),
    ("fc51cd8e6218a1a38da47ed00230f0580816ed13ba3303ac5deb911548908025", "af82",
     "6291d657deec24024827e69c3abe01a30ce548a284743a445e3680d7db5ac3ac18ff9b538d16f290ae67f760984dc6594a7c15e9716ed28dc027beceea1ec40a"),
]:
    key, message, signature = map(bytes.fromhex, (key, message, signature))
    assert good(signature, message, key), "the RFC's signature"
    assert not good(signature, message + b"x", key), "another message"
    for bit in range(0, 512, 37):
        wrong = bytearray(signature)
        wrong[bit // 8] ^= 1 << bit % 8
        assert not good(bytes(wrong), message, key), "another signature"
    assert not good(signature, message, bytes(32)), "no key"

# As scripts/update-key.sh signs.
with tempfile.TemporaryDirectory() as at:
    run = lambda *a: subprocess.run(["openssl", *a], cwd=at, check=True, capture_output=True).stdout
    run("genpkey", "-algorithm", "ed25519", "-out", "key")
    key = run("pkey", "-in", "key", "-pubout", "-outform", "DER")[-32:]
    message = os.urandom(3000)
    open(f"{at}/list", "wb").write(message)
    run("pkeyutl", "-sign", "-inkey", "key", "-rawin", "-in", "list", "-out", "sig")
    signature = open(f"{at}/sig", "rb").read()
    assert good(signature, message, key) and not good(signature, message[:-1], key), "OpenSSL's signature"

for length in [0, 1, 55, 56, 63, 64, 65, 119, 120, 1000, 100_001]:
    data, state, out = os.urandom(length), ctypes.create_string_buffer(256), ctypes.create_string_buffer(32)
    lib.cra_sha256_start(state)
    at = 0
    while at < length:
        some = data[at:at + 1 + at % 97]
        lib.cra_sha256_add(state, some, ctypes.c_size_t(len(some)))
        at += len(some)
    lib.cra_sha256_end(state, out)
    assert out.raw == hashlib.sha256(data).digest(), f"SHA-256 of {length} bytes"
print("signatures: ok")
