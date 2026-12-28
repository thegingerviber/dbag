#!/usr/bin/env python3
"""Cuts every theme's buttons from its own header band, so they're the same
material with the same trim at the same size: dCore's Media/Buttons.

Usage: python3 tools/strap_buttons.py <Media folder>
Reads each theme's MiniHeader, in dCore too (its top 80 rows are the band; it repeats every 256).
Each file is 256 x 128: a long button at (4, 4) 248 x 48, whose outer CAP
pixels are its ends, and a square one at (4, 64) 48 x 48. Buttons.lua holds the
same numbers.
"""
import struct
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from shared_art import shared

W, H, BAND, KEEP, ROUND, EDGE = 248, 48, 80, 15, 9, 6
STITCHED = {"Hunter": (26, 10)}  # stitches across the band, and how far apart they come out (Buttons.lua's STITCH)
RIVETED = {"Gnomeregan": ((38, 58), (22, 38))}  # a run of trim without a rivet, and one rivet
SOFT = 120  # trim brighter than this is toned down: at button size it shouts


def tone(im):
    px = np.asarray(im).astype(np.float32)
    light = px @ np.array([0.299, 0.587, 0.114], np.float32)
    k = np.where(light > SOFT, (SOFT + (light - SOFT) * 0.4) / np.maximum(light, 1), 1)
    return Image.fromarray((px * k[..., None]).astype(np.uint8))


def strap(band, width, height, rivets):
    """The band's own top edge, the same mirrored below, and less plain material between."""
    top = Image.new("RGB", (width, KEEP))
    if rivets:
        (a, b), (c, d) = rivets
        plain = band.crop((a, 0, b, KEEP))
        for i, x in enumerate(range(0, width, b - a)):
            top.paste(plain.transpose(Image.FLIP_LEFT_RIGHT) if i % 2 else plain, (x, 0))
        for x in (8, width - 8 - (d - c)):
            top.paste(band.crop((c, 0, d, KEEP)), (x, 0))
    else:
        top.paste(band.crop((0, 0, width, KEEP)), (0, 0))
    out = Image.new("RGB", (width, height))
    out.paste(top, (0, 0))
    out.paste(band.crop((0, KEEP + 8, width, 8 + height - KEEP)), (0, KEEP))
    out.paste(top.transpose(Image.FLIP_TOP_BOTTOM), (0, height - KEEP))
    return out


def finish(im):
    """Rounds the corners and carries the band's dark-to-light edge round the ends."""
    w, h = im.size
    px = np.asarray(im).astype(np.float32)
    edge = np.median(px[:EDGE], axis=1)  # the band's edge, row by row: outline, then trim
    y, x = np.mgrid[0:h, 0:w] + 0.5
    dx = np.maximum(ROUND - np.minimum(x, w - x), 0)
    dy = np.maximum(ROUND - np.minimum(y, h - y), 0)
    corner = (dx > 0) & (dy > 0)
    inside = np.where(corner, ROUND - np.hypot(dx, dy), np.minimum(x, w - x))  # how far in from the ends
    near = inside < EDGE
    px[near] = edge[np.clip(inside, 0, EDGE - 1).astype(int)[near]]
    scale = 4
    mask = Image.new("L", (w * scale, h * scale))
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, w * scale - 1, h * scale - 1), ROUND * scale, fill=255)
    out = Image.fromarray(np.clip(px, 0, 255).astype(np.uint8)).convert("RGBA")
    out.putalpha(mask.resize((w, h), Image.LANCZOS))
    return out


def main(media):
    for frame in sorted(Path(media).glob("*/Frame.tga")):
        name = frame.parent.name
        source = shared(name, "MiniHeader")
        band = Image.open(source).convert("RGB").crop((0, 0, 256, BAND))
        if name in STITCHED:
            count, apart = STITCHED[name]
            band = band.resize((count * apart, BAND), Image.LANCZOS)
        else:
            band = tone(band)
        out = Image.new("RGBA", (256, 128))
        out.paste(finish(strap(band, W, H, RIVETED.get(name))), (4, 4))
        out.paste(finish(strap(band, H, H, RIVETED.get(name))), (4, 64))
        r, g, b, a = out.transpose(Image.FLIP_TOP_BOTTOM).split()
        data = Image.merge("RGBA", (b, g, r, a)).tobytes()
        head = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, 256, 128, 32, 8)
        shared(name, "Buttons").write_bytes(head + data)


if __name__ == "__main__":
    main(sys.argv[1])
