"""ground.py <rrggbb>: paints the desktop one colour, as a wallpaper program does. A compositor (xcompmgr) draws the pixmap named
by _XROOTPMAP_ID, and a plain grey without one: `xsetroot -solid` leaves none."""
import ctypes
import sys
import time

x = ctypes.CDLL("libX11.so.6")
ulong, pointer = ctypes.c_ulong, ctypes.c_void_p
x.XOpenDisplay.restype = pointer
x.XDefaultRootWindow.restype = x.XCreatePixmap.restype = x.XInternAtom.restype = ulong
x.XDefaultGC.restype = pointer
x.XDefaultRootWindow.argtypes = [pointer]
x.XInternAtom.argtypes = [pointer, ctypes.c_char_p, ctypes.c_int]
x.XCreatePixmap.argtypes = [pointer, ulong, ctypes.c_uint, ctypes.c_uint, ctypes.c_uint]
x.XDefaultGC.argtypes = [pointer, ctypes.c_int]
x.XSetForeground.argtypes = [pointer, pointer, ulong]
x.XFillRectangle.argtypes = [pointer, ulong, pointer, ctypes.c_int, ctypes.c_int, ctypes.c_uint, ctypes.c_uint]
x.XChangeProperty.argtypes = [pointer, ulong, ulong, ulong, ctypes.c_int, ctypes.c_int, pointer, ctypes.c_int]
x.XSetCloseDownMode.argtypes = [pointer, ctypes.c_int]
x.XDefaultDepth.argtypes = x.XDisplayWidth.argtypes = x.XDisplayHeight.argtypes = [pointer, ctypes.c_int]
x.XCloseDisplay.argtypes = [pointer]
x.XCreateSimpleWindow.restype = ulong
x.XCreateSimpleWindow.argtypes = [pointer, ulong, ctypes.c_int, ctypes.c_int, ctypes.c_uint, ctypes.c_uint, ctypes.c_uint, ulong, ulong]
x.XChangeWindowAttributes.argtypes = [pointer, ulong, ulong, pointer]
x.XMapRaised.argtypes = x.XDestroyWindow.argtypes = [pointer, ulong]
x.XSync.argtypes = [pointer, ctypes.c_int]


class Attributes(ctypes.Structure):
    """XSetWindowAttributes."""
    _fields_ = [("background_pixmap", ulong), ("background_pixel", ulong), ("border_pixmap", ulong), ("border_pixel", ulong), ("bit_gravity", ctypes.c_int),
                ("win_gravity", ctypes.c_int), ("backing_store", ctypes.c_int), ("backing_planes", ulong), ("backing_pixel", ulong), ("save_under", ctypes.c_int),
                ("event_mask", ctypes.c_long), ("do_not_propagate_mask", ctypes.c_long), ("override_redirect", ctypes.c_int), ("colormap", ulong), ("cursor", ulong)]


display = x.XOpenDisplay(None)
root, gc = x.XDefaultRootWindow(display), x.XDefaultGC(display, 0)
size = x.XDisplayWidth(display, 0), x.XDisplayHeight(display, 0)
pixmap = x.XCreatePixmap(display, root, *size, x.XDefaultDepth(display, 0))
x.XSetForeground(display, gc, int(sys.argv[1], 16))
x.XFillRectangle(display, pixmap, gc, 0, 0, *size)
x.XSetCloseDownMode(display, 1)  # RetainPermanent: the pixmap outlives this program
x.XChangeProperty(display, root, x.XInternAtom(display, b"_XROOTPMAP_ID", 0), 20, 32, 0, ctypes.byref(ulong(pixmap)), 1)  # 20: PIXMAP
# The compositor repaints where the desktop itself shows. A window over everything that comes and goes has it repaint under the others too.
x.XSync(display, 0)
time.sleep(0.1)
cover = x.XCreateSimpleWindow(display, root, 0, 0, *size, 0, 0, 0)
x.XChangeWindowAttributes(display, cover, 1 << 9, ctypes.byref(Attributes(override_redirect=1)))
x.XMapRaised(display, cover)
x.XSync(display, 0)
time.sleep(0.1)
x.XDestroyWindow(display, cover)
x.XCloseDisplay(display)
