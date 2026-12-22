"""Cra's icon for Windows, made from its pictures (branding/desktop): apply-desktop.py puts it in chrome.exe, and
scripts/package-windows.sh in the installer.

    windows_icon.py OUT.ico [SIDE.bmp]

SIDE.bmp is the picture beside the installer's last page.
Each size is a bitmap, which every program reads, and the largest a PNG, as in Chromium's own icons."""
import pathlib
import struct
import sys
import zlib

# Cra's Original icon (resources/AppIcon-Original.icon) without its grey ground, as large as fits.
PICTURES = pathlib.Path(__file__).resolve().parent / "branding/desktop"
# Windows' own sizes: title bar and task bar at 100, 150 and 200 %, the desktop, and the large views.
LOGOS = [PICTURES / f"{size}.png" for size in (16, 24, 32, 48, 64, 256)]


def pixels(png: bytes) -> tuple[int, int, bytes]:
    """Width, height and RGBA rows of a PNG with 8 bits a channel and alpha, which the pictures are."""
    if png[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError("not a PNG")
    at, data, head = 8, b"", None
    while at < len(png):
        length, kind = struct.unpack(">I4s", png[at:at + 8])
        body = png[at + 8:at + 8 + length]
        if kind == b"IHDR":
            head = struct.unpack(">IIBBBBB", body)
        elif kind == b"IDAT":
            data += body
        at += 12 + length
    if head is None or head[2:] != (8, 6, 0, 0, 0):
        raise ValueError("a logo must be 8-bit RGBA, not interlaced")
    width, height = head[:2]
    raw, stride = zlib.decompress(data), width * 4
    rows, before = [], bytes(stride)
    for y in range(height):
        line = raw[y * (stride + 1):(y + 1) * (stride + 1)]
        row = bytearray(line[1:])
        for x in range(stride):
            left, up, corner = row[x - 4] if x > 3 else 0, before[x], before[x - 4] if x > 3 else 0
            if line[0] == 1:
                add = left
            elif line[0] == 2:
                add = up
            elif line[0] == 3:
                add = (left + up) // 2
            elif line[0] == 4:
                guess = left + up - corner
                add = min((left, up, corner), key=lambda c: abs(guess - c))
            else:
                add = 0
            row[x] = (row[x] + add) & 255
        before = bytes(row)
        rows.append(before)
    return width, height, b"".join(rows)


def bitmap(png: bytes) -> bytes:
    """A 32-bit bitmap as an icon has it: bottom row first, then a mask of what is seen for programs without alpha."""
    width, height, rgba = pixels(png)
    colour, mask = b"", b""
    for y in reversed(range(height)):
        row = [rgba[i:i + 4] for i in range(y * width * 4, (y + 1) * width * 4, 4)]
        colour += b"".join(bytes((p[2], p[1], p[0], p[3])) for p in row)
        bits = "".join("0" if p[3] else "1" for p in row).ljust((width + 31) // 32 * 32, "0")
        mask += int(bits, 2).to_bytes(len(bits) // 8, "big")
    return struct.pack("<IiiHHIIiiII", 40, width, height * 2, 1, 32, 0, len(colour + mask), 0, 0, 0, 0) + colour + mask


def ico(pngs: list[bytes]) -> bytes:
    images = []
    for png in pngs:
        width, height = struct.unpack(">II", png[16:24])
        images.append((width, height, png if width >= 256 else bitmap(png)))
    out, at = struct.pack("<HHH", 0, 1, len(images)), 6 + 16 * len(images)
    for width, height, data in images:
        out += struct.pack("<BBBBHHII", width & 255, height & 255, 0, 0, 1, 32, len(data), at)
        at += len(data)
    return out + b"".join(data for _, _, data in images)


def cra() -> bytes:
    return ico([logo.read_bytes() for logo in LOGOS])


def product_logos() -> dict[str, bytes]:
    """Chrome's own product logos, by their place in chrome/app/theme: its pages and notifications show them."""
    named = {f"chromium/product_logo_{n}.png": n for n in (16, 24, 48, 64, 128, 256)}
    named |= {f"default_{scale}00_percent/chromium/product_logo_{n}.png": n * scale for scale in (1, 2) for n in (16, 32)}
    return {name: (PICTURES / f"{size}.png").read_bytes() for name, size in named.items()}


def side(width: int = 328, height: int = 628, ground: tuple[int, int, int] = (250, 245, 236)) -> bytes:
    """The largest logo in the middle of a plain ground: a 24-bit bitmap file, twice NSIS's size for sharp screens."""
    size, _, rgba = pixels(LOGOS[-1].read_bytes())
    left, top = (width - size) // 2, (height - size) // 2
    rows = []
    for y in reversed(range(height)):
        row = bytearray(bytes(reversed(ground)) * width)
        if top <= y < top + size:
            for x in range(size):
                *colour, alpha = rgba[((y - top) * size + x) * 4:][:4]
                for n in range(3):
                    row[(left + x) * 3 + 2 - n] = (colour[n] * alpha + ground[n] * (255 - alpha) + 127) // 255
        rows.append(bytes(row).ljust((width * 3 + 3) // 4 * 4, b"\0"))
    data = b"".join(rows)
    return struct.pack("<2sIHHIIiiHHIIiiII", b"BM", 54 + len(data), 0, 0, 54, 40, width, height, 1, 24, 0, len(data), 0, 0, 0, 0) + data


if __name__ == "__main__":
    if len(sys.argv) not in (2, 3):
        sys.exit(__doc__)
    pathlib.Path(sys.argv[1]).write_bytes(cra())
    if len(sys.argv) == 3:
        pathlib.Path(sys.argv[2]).write_bytes(side())
