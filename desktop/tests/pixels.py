#!/usr/bin/env python3
"""pixels.py x y [x y…]: the colours on an X screen, as a JSON list of [red, green, blue]."""
import ctypes
import json
import sys

x11 = ctypes.CDLL("libX11.so.6")
x11.XOpenDisplay.restype = x11.XDefaultRootWindow.restype = x11.XGetImage.restype = ctypes.c_void_p
x11.XGetPixel.restype = ctypes.c_ulong
x11.XDefaultRootWindow.argtypes = [ctypes.c_void_p]
x11.XGetImage.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_int, ctypes.c_int, ctypes.c_uint, ctypes.c_uint, ctypes.c_ulong, ctypes.c_int]
x11.XGetPixel.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_int]
display = x11.XOpenDisplay(None)
if not display:
    sys.exit("no display")
at = [int(n) for n in sys.argv[1:]]
found = []
for x, y in zip(at[::2], at[1::2]):
    image = x11.XGetImage(display, x11.XDefaultRootWindow(display), x, y, 1, 1, 0xFFFFFF, 2)  # ZPixmap
    pixel = x11.XGetPixel(image, 0, 0)
    found.append([pixel >> 16 & 255, pixel >> 8 & 255, pixel & 255])
print(json.dumps(found))
