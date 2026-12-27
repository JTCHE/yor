#!/usr/bin/env python3
"""real_keys.py: presses real keys and moves the real pointer of an X display (XTEST), which pass through the whole
browser as a person's do; the DevTools protocol's skip the browser's own shortcuts. One command a line on stdin, "ok" back:
    tap Control_L+Shift_L+t     down Control_L     up Control_L     click 300 200     move 300 200
    keep: remembers the screen     changed 300 200 400 300: where in that box it is another since, as "x y width height", "" for nowhere
    press 300 200     release 300 200     menu 300 200 (the right button)     wheel 300 200 (the middle one)     drag 300 200 500 400 (pressed, moved, held)     scroll 300 200 5 (that many notches down, up when less than 0)
    glide 300 200 500 400 60 8: from there to there in 60 steps, one every 8 ms"""
import ctypes
import ctypes.util
import sys
import time

x11, xtst = ctypes.CDLL("libX11.so.6"), ctypes.CDLL("libXtst.so.6")
x11.XOpenDisplay.restype = ctypes.c_void_p
x11.XStringToKeysym.restype = ctypes.c_ulong
x11.XKeysymToKeycode.argtypes = [ctypes.c_void_p, ctypes.c_ulong]
x11.XSync.argtypes = [ctypes.c_void_p, ctypes.c_int]
xtst.XTestFakeKeyEvent.argtypes = [ctypes.c_void_p, ctypes.c_uint, ctypes.c_int, ctypes.c_ulong]
xtst.XTestFakeButtonEvent.argtypes = [ctypes.c_void_p, ctypes.c_uint, ctypes.c_int, ctypes.c_ulong]
xtst.XTestFakeMotionEvent.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_ulong]


class Image(ctypes.Structure):
    _fields_ = [("width", ctypes.c_int), ("height", ctypes.c_int), ("xoffset", ctypes.c_int), ("format", ctypes.c_int), ("data", ctypes.POINTER(ctypes.c_char)),
                ("byte_order", ctypes.c_int), ("bitmap_unit", ctypes.c_int), ("bitmap_bit_order", ctypes.c_int), ("bitmap_pad", ctypes.c_int), ("depth", ctypes.c_int),
                ("bytes_per_line", ctypes.c_int), ("bits_per_pixel", ctypes.c_int)]


x11.XDefaultRootWindow.argtypes, x11.XDefaultRootWindow.restype = [ctypes.c_void_p], ctypes.c_ulong
x11.XGetImage.restype = ctypes.POINTER(Image)
x11.XGetImage.argtypes = [ctypes.c_void_p, ctypes.c_ulong, ctypes.c_int, ctypes.c_int, ctypes.c_uint, ctypes.c_uint, ctypes.c_ulong, ctypes.c_int]
x11.XDisplayWidth.argtypes = x11.XDisplayHeight.argtypes = [ctypes.c_void_p, ctypes.c_int]
display = x11.XOpenDisplay(None)
if not display:
    sys.exit("no display")


def key(name: str, down: bool) -> None:
    code = x11.XKeysymToKeycode(display, x11.XStringToKeysym(name.encode()))
    if not code:
        sys.exit(f"no key {name}")
    xtst.XTestFakeKeyEvent(display, code, down, 0)
    x11.XSync(display, 0)
    time.sleep(0.02)


def move(x: int, y: int) -> None:
    xtst.XTestFakeMotionEvent(display, -1, x, y, 0)
    x11.XSync(display, 0)
    time.sleep(0.03)


def button(number: int, down: bool) -> None:
    xtst.XTestFakeButtonEvent(display, number, down, 0)
    x11.XSync(display, 0)
    time.sleep(0.03)


def screen() -> list[bytes]:
    """The screen's rows, 4 bytes a pixel."""
    width, height = x11.XDisplayWidth(display, 0), x11.XDisplayHeight(display, 0)
    # ZPixmap, every plane. A few pictures a test: they go with the process.
    image = x11.XGetImage(display, x11.XDefaultRootWindow(display), 0, 0, width, height, 0xFFFFFFFF, 2).contents
    data = ctypes.string_at(image.data, image.bytes_per_line * height)
    return [data[y * image.bytes_per_line:y * image.bytes_per_line + width * 4] for y in range(height)]


kept: list[bytes] = []
for line in sys.stdin:
    verb, *rest = line.split()
    if verb == "keep":
        kept = screen()
    elif verb == "changed":
        left, top, width, height = (int(n) for n in rest)
        rows = range(max(top, 0), min(top + height, len(kept)))
        now, xs, ys = screen(), [], []
        for y in rows:
            was, new = (r[y][max(left, 0) * 4:(left + width) * 4] for r in (kept, now))
            if was != new:
                other = [i for i in range(0, len(new), 4) if was[i:i + 3] != new[i:i + 3]]
                if other:
                    ys.append(y)
                    xs += [max(left, 0) + other[0] // 4, max(left, 0) + other[-1] // 4]
        print(f"{min(xs)} {min(ys)} {max(xs) - min(xs) + 1} {max(ys) - min(ys) + 1}" if ys else "", flush=True)
        continue
    elif verb == "tap":
        names = rest[0].split("+")
        for name in names:
            key(name, True)
        for name in reversed(names):
            key(name, False)
    elif verb in ("down", "up"):
        key(rest[0], verb == "down")
    elif verb == "glide":
        x0, y0, x1, y1, steps, every = (int(n) for n in rest)
        for i in range(1, steps + 1):
            xtst.XTestFakeMotionEvent(display, -1, round(x0 + (x1 - x0) * i / steps), round(y0 + (y1 - y0) * i / steps), 0)
            x11.XSync(display, 0)
            time.sleep(every / 1000)
    else:
        at = [int(n) for n in rest]
        move(*at[:2])
        for _ in range(abs(at[2]) if verb == "scroll" else 0):
            button(5 if at[2] > 0 else 4, True)
            button(5 if at[2] > 0 else 4, False)
        if verb in ("click", "press", "drag", "menu", "wheel"):
            button({"menu": 3, "wheel": 2}.get(verb, 1), True)
        if verb == "drag":
            for i in range(1, 13):
                move(*(round(a + (b - a) * i / 12) for a, b in zip(at[:2], at[2:])))
        if verb in ("click", "release", "menu", "wheel"):
            button({"menu": 3, "wheel": 2}.get(verb, 1), False)
    print("ok", flush=True)
