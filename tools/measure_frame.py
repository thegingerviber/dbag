"""Measures a painted frame's bars, for its ART_SETS entry in Art.lua.

Usage: python3 tools/measure_frame.py Media/<Folder>/Frame.tga

Prints `inner = { left, right, top, bottom }`: how far in from each edge of
the picture the frame's bars reach (texture pixels), measured along the
middle of each edge where the bars are plain. Everything inside that is the
window's open area. The corners are covered by the slice sizes.
"""
import sys
from PIL import Image
import numpy as np

im = Image.open(sys.argv[1]).convert("RGBA")
a = np.array(im)[..., 3]
# the picture sits in the top-left of the texture; find its extent
ys, xs = np.where(a > 8)
h, w = ys.max() + 1, xs.max() + 1
a = a[:h, :w]
solid = a > 100

def inner(line):
    """first transparent pixel after the bar, coming in from the start"""
    on = np.where(line)[0]
    if len(on) == 0:
        return 0
    i = on[0]
    while i < len(line) and line[i]:
        i += 1
    return i

mid_y, mid_x = h // 2, w // 2
band = range(-20, 21, 5)  # a few lines around the middle, take the deepest
left = max(inner(solid[mid_y + d, :]) for d in band)
right = max(inner(solid[mid_y + d, ::-1]) for d in band)
top = max(inner(solid[:, mid_x + d]) for d in band)
bottom = max(inner(solid[::-1, mid_x + d]) for d in band)
print(f"picture {w}x{h}")
print(f"inner = {{ {left}, {right}, {top}, {bottom} }}")

# How far each corner piece reaches into the window's open area: the box,
# from that corner of the picture, holding every opaque pixel of the corner
# piece that lies inside the bars. Give the slice sizes from ART_SETS:
#   python3 tools/measure_frame.py Media/<Folder>/Frame.tga L R T B
if len(sys.argv) >= 6:
    SL, SR, ST, SB = (int(v) for v in sys.argv[2:6])
    def reach(region, flipx, flipy, bx, by):
        r = region[::-1] if flipy else region
        r = r[:, ::-1] if flipx else r
        r = r.copy()
        r[:by, :] = False  # the bar along this edge (top or bottom) isn't the corner piece
        r[:, :bx] = False  # nor is the bar along the side
        ys, xs = np.where(r)
        if len(ys) == 0:
            return bx, by
        return max(int(xs.max()) + 1, bx), max(int(ys.max()) + 1, by)
    tl = reach(solid[:ST, :SL], False, False, left, top)
    tr = reach(solid[:ST, w - SR:], True, False, right, top)
    bl = reach(solid[h - SB:, :SL], False, True, left, bottom)
    br = reach(solid[h - SB:, w - SR:], True, True, right, bottom)
    print("corners = { tl = { %d, %d }, tr = { %d, %d }, bl = { %d, %d }, br = { %d, %d } }" % (*tl, *tr, *bl, *br))
