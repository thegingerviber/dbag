#!/usr/bin/env python3
"""Makes a theme's Media/<Folder>/Buttons.tga from its own header band, so the
buttons are cut from the same cloth: same material, same trim, at the same size.

Usage: python3 tools/strap_buttons.py <Media/Folder> <stitches across the band>
Reads MiniHeader.tga (its top 80 rows are the band, and it repeats every 256).
Buttons.tga is 256 x 128, laid out as in tools/cut_buttons.py. The stitches come
out PERIOD apart, which goes in ns.BUTTON_ART as `period`, with cap = CAP.
"""
import sys
from pathlib import Path
import struct
import numpy as np
from PIL import Image, ImageDraw

W, H, BAND, KEEP, PERIOD, CAP, ROUND = 248, 48, 80, 15, 10, 34, 9


def strap(band, width, height):
    """The band's own top edge, the same mirrored below, and less plain leather between."""
    middle = band.crop((0, KEEP, band.width, BAND - KEEP)).crop((0, 8, band.width, 8 + height - 2 * KEEP))
    out = Image.new("RGB", (width, height))
    for x in range(0, width, band.width):
        out.paste(band.crop((0, 0, band.width, KEEP)), (x, 0))
        out.paste(middle, (x, KEEP))
        out.paste(band.crop((0, 0, band.width, KEEP)).transpose(Image.FLIP_TOP_BOTTOM), (x, height - KEEP))
    return out


def finish(im):
    """Rounds the corners and carries the band's dark-to-light edge round the ends."""
    w, h = im.size
    px = np.asarray(im).astype(np.float32)
    edge = px[:6].mean(axis=1)  # the band's edge, row by row: outline, then rolled leather
    y, x = np.mgrid[0:h, 0:w] + 0.5
    dx = np.maximum(ROUND - np.minimum(x, w - x), 0)
    dy = np.maximum(ROUND - np.minimum(y, h - y), 0)
    corner = (dx > 0) & (dy > 0)
    inside = np.where(corner, ROUND - np.hypot(dx, dy), np.minimum(x, w - x))  # how far in from the ends
    row = np.clip(inside, 0, 5).astype(int)
    near = inside < 6
    px[near] = edge[row[near]]
    scale = 4
    mask = Image.new("L", (w * scale, h * scale))
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, w * scale - 1, h * scale - 1), ROUND * scale, fill=255)
    out = Image.fromarray(np.clip(px, 0, 255).astype(np.uint8)).convert("RGBA")
    out.putalpha(mask.resize((w, h), Image.LANCZOS))
    return out


def main(folder, stitches):
    band = Image.open(Path(folder) / "MiniHeader.tga").convert("RGB").crop((0, 0, 256, BAND))
    band = band.resize((stitches * PERIOD, BAND), Image.LANCZOS)
    out = Image.new("RGBA", (256, 128))
    long, square = finish(strap(band, W, H)), finish(strap(band, H, H))
    out.paste(long, (4, 4))
    out.paste(square, (4, 64))
    r, g, b, a = out.transpose(Image.FLIP_TOP_BOTTOM).split()
    data = Image.merge("RGBA", (b, g, r, a)).tobytes()
    head = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, 256, 128, 32, 8)
    (Path(folder) / "Buttons.tga").write_bytes(head + data)


if __name__ == "__main__":
    main(sys.argv[1], int(sys.argv[2]))
