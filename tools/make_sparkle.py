"""Draws the glow and the sparkle for items picked for an alt (MailPick.lua):
white, tinted in game. Run: python3 tools/make_sparkle.py"""
import math
import os
from PIL import Image

MEDIA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Media")
N, SS = 64, 4


def draw(alpha):
    """alpha(x, y) for x, y from -1 to 1 across the picture, smoothed."""
    im = Image.new("L", (N * SS, N * SS))
    im.putdata([
        round(255 * max(0, min(1, alpha((x + .5) / N / SS * 2 - 1, (y + .5) / N / SS * 2 - 1))))
        for y in range(N * SS) for x in range(N * SS)
    ])
    out = Image.new("RGBA", (N, N), (255, 255, 255, 0))
    out.putalpha(im.resize((N, N), Image.LANCZOS))
    return out


# The icon's edge is at EDGE; the glow is brightest there and fades both ways
EDGE = 37 / 47


def glow(x, y):
    # distance from the edge of a square with slightly rounded corners
    r = 0.08
    qx, qy = abs(x) - EDGE + r, abs(y) - EDGE + r
    d = math.hypot(max(qx, 0), max(qy, 0)) + min(max(qx, qy), 0) - r
    if d > 0:
        return max(0, 1 - d / (1 - EDGE)) ** 2
    return max(0, 1 + d / 0.42) ** 2.2


def sparkle(x, y):
    x, y = abs(x), abs(y)
    d = math.hypot(x, y)
    rays = 0.035 / (x * y * 14 + 0.035) * max(0, 1 - d) ** 1.3
    return rays + max(0, 1 - d / 0.3) ** 1.5


draw(glow).save(os.path.join(MEDIA, "PickGlow.tga"))
draw(sparkle).save(os.path.join(MEDIA, "Sparkle.tga"))
