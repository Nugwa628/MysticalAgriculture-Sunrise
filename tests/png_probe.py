#!/usr/bin/env python3
"""Read pixels of a `shot` PNG for tests/ingame-ma-2.sh (docs/slices/ma-2.md §4.3). Stdlib only; run with `python3 -I`.

  png_probe.py size FILE                   -> "W H"
  png_probe.py mean FILE X0 Y0 X1 Y1       -> "R G B", the mean of the box [X0, X1) x [Y0, Y1), integers
  png_probe.py bar FILE X0 Y0 X1 Y1        -> how many pixels of the box are durability-bar coloured (G >= 128, G - B >= 64)
  png_probe.py --self-test                 -> encodes synthetic PNGs with every row filter, decodes them, checks the readouts

Exit 0 on success, 1 on a self-test mismatch, 2 on a usage or decode error.
"""
import struct
import sys
import zlib

SIGNATURE = b"\x89PNG\r\n\x1a\n"
CHANNELS = {2: 3, 6: 4}


def fail(message):
    print("png_probe: " + message, file=sys.stderr)
    sys.exit(2)


def paeth(a, b, c):
    p = a + b - c
    pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
    if pa <= pb and pa <= pc:
        return a
    return b if pb <= pc else c


def decode(data):
    """(width, height, rows): rows of RGB tuples from 8-bit RGB or RGBA non-interlaced PNG bytes."""
    if not data.startswith(SIGNATURE):
        fail("not a PNG")
    pos, ihdr, idat = 8, None, []
    while pos + 8 <= len(data):
        length, kind = struct.unpack(">I4s", data[pos:pos + 8])
        body = data[pos + 8:pos + 8 + length]
        pos += 12 + length
        if kind == b"IHDR":
            ihdr = struct.unpack(">IIBBBBB", body)
        elif kind == b"IDAT":
            idat.append(body)
        elif kind == b"IEND":
            break
    if ihdr is None:
        fail("no IHDR")
    width, height, depth, colour, _, _, interlace = ihdr
    if depth != 8 or colour not in CHANNELS or interlace != 0:
        fail("unsupported PNG: depth %d, colour type %d, interlace %d" % (depth, colour, interlace))
    bpp = CHANNELS[colour]
    raw = zlib.decompress(b"".join(idat))
    stride = width * bpp
    if len(raw) != height * (stride + 1):
        fail("IDAT holds %d bytes, want %d" % (len(raw), height * (stride + 1)))
    rows, prev = [], bytearray(stride)
    for y in range(height):
        start = y * (stride + 1)
        kind, line = raw[start], bytearray(raw[start + 1:start + 1 + stride])
        for i in range(stride):
            left = line[i - bpp] if i >= bpp else 0
            up = prev[i]
            corner = prev[i - bpp] if i >= bpp else 0
            if kind == 1:
                line[i] = (line[i] + left) & 0xFF
            elif kind == 2:
                line[i] = (line[i] + up) & 0xFF
            elif kind == 3:
                line[i] = (line[i] + ((left + up) >> 1)) & 0xFF
            elif kind == 4:
                line[i] = (line[i] + paeth(left, up, corner)) & 0xFF
            elif kind != 0:
                fail("row %d has filter type %d" % (y, kind))
        rows.append([tuple(line[x * bpp:x * bpp + 3]) for x in range(width)])
        prev = line
    return width, height, rows


def box(rows, width, height, x0, y0, x1, y1):
    x0, x1 = max(0, x0), min(width, x1)
    y0, y1 = max(0, y0), min(height, y1)
    if x0 >= x1 or y0 >= y1:
        fail("empty box after clamping to %dx%d" % (width, height))
    return [rows[y][x] for y in range(y0, y1) for x in range(x0, x1)]


def mean(pixels):
    n = len(pixels)
    return tuple(round(sum(p[c] for p in pixels) / n) for c in range(3))


def is_bar(p):
    return p[1] >= 128 and p[1] - p[2] >= 64


def encode(width, height, pixel, colour):
    """PNG bytes for pixel(x, y) -> (r, g, b); row y uses filter y % 5, so the decoder meets every filter type."""
    bpp = CHANNELS[colour]
    raw, prev = bytearray(), bytearray(width * bpp)
    for y in range(height):
        line = bytearray()
        for x in range(width):
            line += bytes(pixel(x, y)) + (b"\xff" if bpp == 4 else b"")
        kind = y % 5
        out = bytearray()
        for i in range(len(line)):
            left = line[i - bpp] if i >= bpp else 0
            up, corner = prev[i], (prev[i - bpp] if i >= bpp else 0)
            predictor = [0, left, up, (left + up) >> 1, paeth(left, up, corner)][kind]
            out.append((line[i] - predictor) & 0xFF)
        raw += bytes([kind]) + out
        prev = line

    def chunk(kind, body):
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body) & 0xFFFFFFFF)

    head = struct.pack(">IIBBBBB", width, height, 8, colour, 0, 0, 0)
    return SIGNATURE + chunk(b"IHDR", head) + chunk(b"IDAT", zlib.compress(bytes(raw))) + chunk(b"IEND", b"")


def self_test():
    def pixel(x, y):
        if x < 10:
            return (150, 100, 60)
        if y >= 8:
            return (250, 245, 0)
        return ((x * 37 + y * 11) % 256, (x * 13 + y * 7) % 256, (x * 5 + y * 29) % 256)

    problems = []
    for colour in (2, 6):
        width, height, rows = decode(encode(20, 10, pixel, colour))
        if (width, height) != (20, 10):
            problems.append("colour %d: size %dx%d" % (colour, width, height))
        bad = [(x, y) for y in range(height) for x in range(width) if rows[y][x] != pixel(x, y)]
        if bad:
            problems.append("colour %d: %d pixels decode wrong, first %s" % (colour, len(bad), bad[0]))
        if mean(box(rows, width, height, 0, 0, 10, 10)) != (150, 100, 60):
            problems.append("colour %d: mean of the flat box" % colour)
        bars = sum(is_bar(p) for p in box(rows, width, height, 10, 8, 20, 10))
        if bars != 20:
            problems.append("colour %d: %d bar pixels in the yellow strip, want 20" % (colour, bars))
        if sum(is_bar(p) for p in box(rows, width, height, 0, 0, 10, 10)) != 0:
            problems.append("colour %d: bar pixels in the brown box" % colour)
    for problem in problems:
        print("png_probe self-test: " + problem, file=sys.stderr)
    if problems:
        sys.exit(1)
    print("png_probe self-test ok")


def main(argv):
    if argv[:1] == ["--self-test"]:
        self_test()
        return
    if len(argv) < 2 or argv[0] not in ("size", "mean", "bar"):
        fail("usage: size FILE | mean FILE X0 Y0 X1 Y1 | bar FILE X0 Y0 X1 Y1 | --self-test")
    try:
        with open(argv[1], "rb") as f:
            width, height, rows = decode(f.read())
    except OSError as e:
        fail(str(e))
    if argv[0] == "size":
        print(width, height)
        return
    if len(argv) != 6:
        fail(argv[0] + " needs FILE X0 Y0 X1 Y1")
    try:
        x0, y0, x1, y1 = (int(v) for v in argv[2:6])
    except ValueError:
        fail("the box is four integers")
    pixels = box(rows, width, height, x0, y0, x1, y1)
    if argv[0] == "mean":
        print(*mean(pixels))
    else:
        print(sum(is_bar(p) for p in pixels))


if __name__ == "__main__":
    main(sys.argv[1:])
