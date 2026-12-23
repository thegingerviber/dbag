#!/usr/bin/env python3
"""Cuts a painted button sheet into a theme's Media/<Folder>/Buttons.tga.

Usage: python3 tools/cut_buttons.py <sheet.png> <end width in the sheet> <Media/Folder>
The sheet is 1536 x 1024 on pure green: a long blank button above a square one.
Buttons.tga is 256 x 128: the long one at (4, 4) 248 x 48, the square one at (4, 64) 48 x 48.
Prints `cap`, the width of the long one's fixed ends, for ns.BUTTON_ART in Buttons.lua.
"""
import struct
import sys
from pathlib import Path
import numpy as np
from PIL import Image

W, H = 248, 48


def cut(sheet, box):
    a = np.asarray(sheet.crop(box)).astype(np.int32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    other = np.maximum(r, b)
    alpha = np.clip(255 - np.clip(g - other - 20, 0, None) * 255 // 150, 0, 255)
    out = np.dstack([r, np.minimum(g, other), b, alpha]).astype(np.uint8)
    out[alpha == 0] = 0
    im = Image.fromarray(out, "RGBA")
    return im.crop(im.getchannel("A").point(lambda v: 255 if v > 128 else 0).getbbox())


def small(im, size):  # colour weighted by transparency, so edges don't pick up a dark or green fringe
    return im.convert("RGBa").resize(size, Image.LANCZOS).convert("RGBA")


def main(src, end, folder):
    sheet = Image.open(src).convert("RGB")
    split = sheet.height * 42 // 100
    long, square = cut(sheet, (0, 0, sheet.width, split)), cut(sheet, (0, split, sheet.width, sheet.height))
    cap = round(end * H / long.height)
    out = Image.new("RGBA", (256, 128))
    out.paste(small(long.crop((0, 0, end, long.height)), (cap, H)), (4, 4))
    out.paste(small(long.crop((end, 0, long.width - end, long.height)), (W - 2 * cap, H)), (4 + cap, 4))
    out.paste(small(long.crop((long.width - end, 0, long.width, long.height)), (cap, H)), (4 + W - cap, 4))
    out.paste(small(square, (H, H)), (4, 64))
    r, g, b, a = out.transpose(Image.FLIP_TOP_BOTTOM).split()
    data = Image.merge("RGBA", (b, g, r, a)).tobytes()
    head = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, 256, 128, 32, 8)
    (Path(folder) / "Buttons.tga").write_bytes(head + data)
    print("cap =", cap)


if __name__ == "__main__":
    main(sys.argv[1], int(sys.argv[2]), sys.argv[3])
