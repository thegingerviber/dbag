#!/usr/bin/env python3
"""Cuts a painted scroll bar (the track on the left and the handle on the right,
on pure green) into Media/<Folder>/Scroll.tga for ns.SlimScroll (Window.lua).
List the theme in ns.PAINTED_BARS there once it has one.

Usage: python3 tools/make_scroll.py <picture> <track end> <handle end> <Media/Folder> [strength]
The ends are how much of each part's top and bottom must never stretch, in the
picture's own pixels. A strength below 1 makes the colours duller and darker.

Scroll.tga is 64 x 256. The handle is centred in x 2-30, y 2-98, with ends of 16;
the track in x 34-62, y 2-254, with ends of 24. K of its pixels are one on screen.
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageEnhance, ImageFilter
from make_pouches import save

WIDE, K = 14, 12 / 7        # how wide the handle is on screen
CELL = 28


def parts(path):
    """The track and the handle, cut out of the green."""
    a = np.asarray(Image.open(path).convert("RGB")).astype(int)
    other = np.maximum(a[..., 0], a[..., 2])
    green = a[..., 1] - other
    alpha = np.where(green < 60, 255, np.clip((200 - green) * 255 // 140, 0, 255))
    # take the green tinge off the edges only: leaves and teal inside are meant to be green
    edge = np.asarray(Image.fromarray((green > 60).astype(np.uint8) * 255).filter(ImageFilter.MaxFilter(9))) > 0
    a[..., 1] = np.where(edge, np.minimum(a[..., 1], other), a[..., 1])
    a = np.dstack([a, alpha]).astype(np.uint8)
    cols = np.where((alpha > 128).any(0))[0]
    gap = np.argmax(np.diff(cols))
    middle = (cols[gap] + cols[gap + 1]) // 2
    for half in (a[:, :middle], a[:, middle:]):
        box = Image.fromarray(((half[..., 3] > 60) * 255).astype(np.uint8)).getbbox()
        yield Image.fromarray(half).crop(box)


def fit(im, scale, end, tall, to):
    """im at this scale, tall high, its ends made exactly `to` high."""
    w = min(round(im.width * scale), CELL)
    out = Image.new("RGBA", (CELL, tall))
    x = (CELL - w) // 2
    smooth = Image.LANCZOS
    out.paste(im.crop((0, 0, im.width, end)).resize((w, to), smooth), (x, 0))
    out.paste(im.crop((0, im.height - end, im.width, im.height)).resize((w, to), smooth), (x, tall - to))
    room = tall - 2 * to
    keep = min(im.height - 2 * end, round(room / scale))
    out.paste(im.crop((0, end, im.width, end + keep)).resize((w, room), smooth), (x, to))
    return out


def main(picture, track_end, handle_end, folder, strength="1"):
    track, handle = parts(picture)
    scale = WIDE * K / handle.width
    out = Image.new("RGBA", (64, 256))
    out.paste(fit(handle, scale, int(handle_end), 96, 16), (2, 2))
    out.paste(fit(track, scale, int(track_end), 252, 24), (34, 2))
    if float(strength) < 1:
        alpha = out.getchannel("A")
        out = ImageEnhance.Color(out.convert("RGB")).enhance(float(strength))
        out = ImageEnhance.Brightness(out).enhance(float(strength)).convert("RGBA")
        out.putalpha(alpha)
    save(out, Path(folder) / "Scroll.tga")


if __name__ == "__main__":
    main(*sys.argv[1:6])
