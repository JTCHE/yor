#!/usr/bin/env python3
"""A native messaging host for extension_windows_test.mjs: says back what it is told, and who it was started for."""
import json
import struct
import sys

size = struct.unpack("=I", sys.stdin.buffer.read(4))[0]
told = json.loads(sys.stdin.buffer.read(size))
said = json.dumps({"heard": told["say"], "from": sys.argv[1]}).encode()
sys.stdout.buffer.write(struct.pack("=I", len(said)) + said)
sys.stdout.buffer.flush()
