#!/usr/bin/env python3
"""film.py <folder> <x> <y> <width> <height>: that part of an X display again and again, until it is ended, each as
<folder>/<milliseconds>.ppm: what a gesture looks like on its way."""
import ctypes
import pathlib
import sys
import time

folder, box = pathlib.Path(sys.argv[1]), [int(n) for n in sys.argv[2:6]]
folder.mkdir(parents=True, exist_ok=True)
sys.argv, sys.stdin = sys.argv[:1], open("/dev/null", encoding="utf-8")
from real_keys import display, x11  # noqa: E402

left, top, width, height = box
root, start = x11.XDefaultRootWindow(display), time.monotonic()
x11.XFree.argtypes = [ctypes.c_void_p]
while True:
    at = time.monotonic()
    image = x11.XGetImage(display, root, left, top, width, height, 0xFFFFFFFF, 2)
    data = ctypes.string_at(image.contents.data, image.contents.bytes_per_line * height)
    x11.XFree(ctypes.cast(image.contents.data, ctypes.c_void_p))
    x11.XFree(ctypes.cast(image, ctypes.c_void_p))
    rgb = bytearray(width * height * 3)
    rgb[0::3], rgb[1::3], rgb[2::3] = data[2::4], data[1::4], data[0::4]
    (folder / f"{round((at - start) * 1000):06d}.ppm").write_bytes(b"P6 %d %d 255\n" % (width, height) + rgb)
    time.sleep(max(0, 0.033 - (time.monotonic() - at)))
