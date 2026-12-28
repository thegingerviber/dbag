#!/usr/bin/env python3
"""Makes the mail pouches in the Send to alts window (MailPost.lua) from every
theme's own header band and side clasp (in dCore): Media/<Folder>/Pouch.tga, plus
Media/Pouch.tga for the Blizzard theme, a PouchStrap.tga beside each, and Media/PouchEdge.tga, the line and the
glow along an open flap, white so the game can tint them.

Usage: python3 tools/make_pouches.py <Media folder>

Sizes below are what the game shows, in MailPost.lua too; the pictures are K
times that. Pouch.tga is 512 x 256, and each part starts 3 in from the left:
    closed  y 2     W x CLOSED
    flap    y 96    W x FLAP      an open pouch's top, over its body
    body    y 178   W x BODY      its sides stretch; the bottom BASE keep their shape
PouchStrap.tga is 32 x 64: the strap that hangs over an open pouch's edge.
PouchEdge.tga is 512 x 256: the line at y 2 and the glow at y 102, both W x EDGE.
"""
import struct
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter
from shared_art import shared

W, CLOSED, FLAP, BODY, BASE, EDGE = 298, 52, 46, 44, 16, 58
K = 506 / W
SS = 3                      # drawn this much bigger, then shrunk smooth
TAG = (8, 6, 156, 0)        # the name tag: left, top, right (its bottom depends on the pouch)
STRAP_X, STRAP_H = 252, 34  # the fastening: its middle, and how tall
STITCHED = {"Hunter"}
BRIGHT = 72                 # the strongest colour of a pouch's cloth, before its light and shade
SOFT = 120                  # as in strap_buttons.py: brighter trim shouts


def grid(h):
    s = K * SS
    y, x = np.mgrid[0:round(h * s), 0:round(W * s)]
    return (x + 0.5) / s, (y + 0.5) / s


def box(x, y, l, t, r, b, radius):
    """How far inside a rounded box each point is (negative outside)."""
    qx = np.abs(x - (l + r) / 2) - (r - l) / 2 + radius
    qy = np.abs(y - (t + b) / 2) - (b - t) / 2 + radius
    return radius - np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) - np.minimum(np.maximum(qx, qy), 0)


def smooth(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def closed_flap(x):
    return 25 + 8 * smooth(np.minimum(x, W - x) / 62)


def open_flap(x):
    return 39 + 5 * smooth(np.minimum(x, W - x) / 80)


def step(d, w=0.35):
    return np.clip(d / w + 0.5, 0, 1)


class Theme:
    def __init__(self, folder, trim=None, clasp=None, stitched=False):
        band = np.asarray(Image.open(shared(folder, "MiniHeader")).convert("RGB")).astype(np.float32)[:80]
        plain = band[18:62]
        # tiled both ways, every other one mirrored, so no seam shows
        row = np.concatenate([plain, plain[:, ::-1]], 1)
        self.cloth = np.concatenate([row, row[::-1]], 0)
        rows = np.median(band[:14], axis=1)
        light = rows @ np.array([0.299, 0.587, 0.114])
        t = np.array(trim, np.float32) if trim else rows[light.argmax()]
        lum = t @ np.array([0.299, 0.587, 0.114])
        self.trim = t * ((SOFT + (lum - SOFT) * 0.4) / lum if lum > SOFT else 1)
        self.stitched = stitched
        art = Image.open(shared(clasp or folder, "MiniClaspSide")).convert("RGBA")
        self.clasp = art.crop(art.getbbox())

    def fill(self, x, y, k):
        ch, cw = self.cloth.shape[:2]
        c = self.cloth[(y * K).astype(int) % ch, (x * K * 0.9).astype(int) % cw]
        # lift very dark materials a little, or the pouch disappears into the window
        lum = np.median(self.cloth @ np.array([0.299, 0.587, 0.114]))
        lift = 1 + 0.75 * max(0, 1 - lum / 55)
        # and hold bright cloth to about its own header's brightness, so it doesn't shout
        peak = np.median(self.cloth.reshape(-1, 3), axis=0).max()
        lift = min(lift, max(BRIGHT / peak, 0.72))
        return c * lift * k[..., None]


def over(px, a, colour, cover):
    """Paints colour (an array, or one colour) over px where cover says."""
    cover = cover[..., None]
    na = a[..., None]
    out = na * (1 - cover) + cover
    px[:] = np.where(out > 0, (px * na * (1 - cover) + colour * cover) / np.maximum(out, 1e-6), 0)
    a[:] = out[..., 0]


def rim(px, a, th, d):
    """A dark outline, then a line of trim, just inside a shape's edge."""
    over(px, a, th.trim * 0.18, step(d) * step(1.0 - d))
    over(px, a, th.trim * 0.8, step(d - 1.0) * step(2.1 - d))


def stitch(px, a, th, d, along, where):
    if th.stitched:
        dash = step(0.5 - np.abs(d - 4.2)) * (np.mod(along, 5.6) < 3.6)
        over(px, a, np.minimum(th.trim * 1.25, 255), dash * where * 0.9)


def tag(px, a, th, x, y, bottom):
    d = box(x, y, TAG[0], TAG[1], TAG[2], bottom, 6)
    over(px, a, np.zeros(3), np.clip((d + 2.5) / 2.5, 0, 1) * 0.35)
    over(px, a, th.fill(x + 40, y, np.full(x.shape, 0.5)), step(d))
    over(px, a, th.trim * 0.7, step(d) * step(1.0 - d))


def closed(th):
    x, y = grid(CLOSED)
    px, a = np.zeros(x.shape + (3,)), np.zeros(x.shape)
    d = box(x, y, 0, 0, W, CLOSED, 8)
    under = y - closed_flap(x)                       # below the flap's edge
    over(px, a, th.fill(x, y + 9, 1.0 - 0.3 * smooth((y - 34) / 18)), step(d))
    over(px, a, np.zeros(3), step(d) * np.clip(1 - under / 5, 0, 1) * 0.6)
    flap = step(d) * step(-under)
    over(px, a, th.fill(x, y, 1.38 - 0.012 * y + 0.12 * smooth(1 - y / 5)), flap)
    over(px, a, th.trim * 0.18, flap * step(under + 0.9))
    over(px, a, th.trim * 0.8, flap * step(under + 2.0) * step(-0.9 - under))
    stitch(px, a, th, -under, x, flap)
    rim(px, a, th, d)
    tag(px, a, th, x, y, CLOSED - 6)
    return px, a


def flap(th):
    x, y = grid(FLAP)
    px, a = np.zeros(x.shape + (3,)), np.zeros(x.shape)
    under = y - open_flap(x)
    d = np.minimum(box(x, y, 0, 0, W, FLAP + 20, 8), -under)
    over(px, a, th.fill(x, y, 1.45 - 0.010 * y + 0.12 * smooth(1 - y / 5)), step(d))
    stitch(px, a, th, -under, x, step(d))
    rim(px, a, th, d)
    tag(px, a, th, x, y, 37)
    return px, a


def body(th):
    x, y = grid(BODY)
    px, a = np.zeros(x.shape + (3,)), np.zeros(x.shape)
    d = box(x, y, 3, -30, W - 3, BODY, 9)
    over(px, a, th.fill(x, np.minimum(y, BODY - BASE), np.full(x.shape, 1.05)), step(d))
    stitch(px, a, th, d, np.where(y > BODY - 9, x, 0), step(d) * (y > BODY - 6))
    rim(px, a, th, d)
    inner = box(x, y, 9, -30, W - 9, BODY - 7, 6)
    over(px, a, np.median(th.cloth.reshape(-1, 3), axis=0) * 0.26, step(inner))
    over(px, a, th.trim * 0.12, step(inner) * step(1.2 - inner))
    return px, a


def picture(drawn, h):
    px, a = drawn
    im = Image.fromarray(np.dstack([np.clip(px, 0, 255), a * 255]).astype(np.uint8), "RGBA")
    # shrink with the colour spread under the see-through parts, so edges stay clean
    pm = np.asarray(im).astype(np.float32)
    pm[..., :3] *= pm[..., 3:] / 255
    size = (506, round(h * K))
    parts = [np.asarray(Image.fromarray(pm[..., i]).resize(size, Image.LANCZOS)) for i in range(4)]
    al = np.clip(parts[3], 0, 255)
    rgb = np.dstack(parts[:3]) * 255 / np.maximum(al, 1)[..., None]
    return Image.fromarray(np.dstack([np.clip(rgb, 0, 255), al]).astype(np.uint8), "RGBA")


def save(im, path):
    r, g, b, a = im.transpose(Image.FLIP_TOP_BOTTOM).split()
    head = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, im.width, im.height, 32, 8)
    path.write_bytes(head + Image.merge("RGBA", (b, g, r, a)).tobytes())


def strap(im, c, at):
    """Fastens the strap c onto a picture, with a little shadow behind it."""
    shadow = Image.new("RGBA", im.size)
    shadow.paste((0, 0, 0, 150), (at[0] + 1, at[1] + 2), c.getchannel("A"))
    im.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(1.5)))
    im.alpha_composite(c, at)


def pouch(th, path):
    out = Image.new("RGBA", (512, 256))
    shut = picture(closed(th), CLOSED)
    c = th.clasp
    h = round(STRAP_H * K)
    c = c.resize((max(1, round(c.width * h / c.height)), h), Image.LANCZOS)
    strap(shut, c, (round(STRAP_X * K - c.width / 2), round((CLOSED - STRAP_H - 3) * K)))
    hanging = Image.new("RGBA", (32, 64))
    assert c.width <= 28, (path, c.width)
    strap(hanging, c, (16 - c.width // 2, 32 - h // 2))
    save(hanging, path.with_name("PouchStrap.tga"))
    out.paste(shut, (3, 2))
    out.paste(picture(flap(th), FLAP), (3, 96))
    out.paste(picture(body(th), BODY), (3, 178))
    save(out, path)


def edge(path):
    x, y = grid(EDGE)
    d = np.abs(y - open_flap(x) + 0.9)
    inside = step(box(x, y, 0, 0, W, EDGE + 20, 8))
    line = (np.full(x.shape + (3,), 255.0), step(0.7 - d) * inside * 0.9)
    glow = (np.full(x.shape + (3,), 255.0), np.clip(1 - d / 10, 0, 1) ** 2 * np.clip(np.minimum(x, W - x) / 8, 0, 1))
    out = Image.new("RGBA", (512, 256), (255, 255, 255, 0))
    out.paste(picture(line, EDGE), (3, 2))
    out.paste(picture(glow, EDGE), (3, 102))
    save(out, path)


def main(media):
    media = Path(media)
    for source in sorted(media.glob("*/Frame.tga")):
        folder = source.parent
        pouch(Theme(folder, stitched=folder.name in STITCHED), folder / "Pouch.tga")
    # the Blizzard theme: plain brown leather, gold trim and a buckle
    pouch(Theme(media / "Horde", trim=(200, 160, 70), clasp=media / "Rogue"), media / "Pouch.tga")
    edge(media / "PouchEdge.tga")


if __name__ == "__main__":
    main(sys.argv[1])
