#!/usr/bin/env python3
"""Put two accents from a 2-rows-of-3 accents sheet on a theme's left and right
bars, in place of its side ornaments (SideLeft.tga / SideRight.tga).

usage: side_accents.py <sheet.png> <setid> <Folder> <left n> <right n> [size]
  n: 1-6 in reading order; size: against the bar (1 = pole as thick as the bar)

Each accent is turned upright so what hung below its bit of pole now hangs
outward, away from the window; its pole is lined up on the side bar.
"""
import sys, re
import numpy as np
from PIL import Image

DBAG = '/home/claude/dbag'
sheet, sid, folder, ln, rn = sys.argv[1:6]
size = float(sys.argv[6]) if len(sys.argv) > 6 else 1.0
SLACK = float(sys.argv[7]) if len(sys.argv) > 7 else 0  # how far it may reach in past the bar
src = open(f'{DBAG}/Art.lua').read()
blk = re.search(r'\n    %s = \{(.*?)\n    \},' % sid, src, re.S)
B = blk.group(1)
scale = float(re.search(r'scale = ([\d.]+)', B).group(1))

def bar(edge):  # centre (from the frame's outer edge) and thickness of a side bar, in units
    e = np.array(Image.open(f'{DBAG}/Media/{folder}/{edge}.tga').convert('RGBA'))[:, :, 3] > 40
    cols = np.where(e[e.shape[0] // 2])[0]
    c, t = (cols.min() + cols.max() + 1) / 2, cols.max() - cols.min() + 1
    return c * scale, t * scale, e.shape[1]
lc, lt, _ = bar('EdgeLeft')
rcol, rt, rw = bar('EdgeRight')

im = Image.open(sheet).convert('RGBA'); a = np.array(im)[:, :, 3] > 40
def runs(idx, gap=20):
    out, s, p = [], idx[0], idx[0]
    for i in idx[1:]:
        if i > p + gap: out.append((s, p)); s = i
        p = i
    out.append((s, p)); return out
cells = []
for y0, y1 in runs(np.where(a.any(1))[0]):
    for x0, x1 in runs(np.where(a[y0:y1 + 1].any(0))[0]):
        cells.append((x0, y0, x1 + 1, y1 + 1))
assert len(cells) == 6, len(cells)

def cut(n):
    c = im.crop(cells[n - 1]); A = np.array(c)[:, :, 3] > 40
    ends = np.where(A[:, 6])[0]; p0, p1 = ends.min(), ends.max()
    off = A.copy(); off[max(0, p0 - 2):p1 + 3, :] = False
    xs = np.where(off.any(0))[0]; ys = np.where(A.any(1))[0]
    x0, x1 = max(0, xs.min() - 4), min(c.width, xs.max() + 4)
    arr = np.array(c.crop((x0, ys.min(), x1, ys.max() + 1))).astype(float)
    w = arr.shape[1]; ramp = np.clip(np.minimum(np.arange(w), w - 1 - np.arange(w)) / 12, 0, 1)
    band = np.zeros(arr.shape[0]); band[max(0, p0 - 2 - ys.min()):p1 + 3 - ys.min()] = 1
    arr[:, :, 3] *= 1 - band[:, None] * (1 - ramp[None, :])
    return Image.fromarray(arr.astype('uint8')), (p0 + p1) / 2 - ys.min(), p1 - p0 + 1

entries = {}
for side, n in (('Left', int(ln)), ('Right', int(rn))):
    t, pc, pt = cut(n)
    H = t.height
    if side == 'Left':
        t = t.rotate(-90, expand=True); pole = H - 1 - pc      # below -> outward (left)
    else:
        t = t.rotate(90, expand=True); pole = pc               # below -> outward (right)
    S = (lt if side == 'Left' else rt) / pt * size
    f = min(1, 256 / t.width, 256 / t.height)
    t2 = t.resize((round(t.width * f), round(t.height * f)), Image.LANCZOS)
    can = Image.new('RGBA', (256, 256)); can.paste(t2, (0, 0))
    can.save(f'{DBAG}/Media/{folder}/Side{side}.tga')
    dw = round(t.width * S); off = (t.width / 2 - pole) * S   # image centre right of the pole
    # never reach in past the bar's inner edge: whatever pokes inward pushes it all out
    cols = np.where((np.array(t)[:, :, 3] > 40).any(0))[0]
    halfBar = (lt if side == 'Left' else rt) / 2
    inward = ((cols.max() + 1 - pole) if side == 'Left' else (pole - cols.min())) * S
    push = max(0, inward - halfBar - SLACK)
    off += -push if side == 'Left' else push
    if side == 'Left':
        x = lc + off; pt_, xx = 'LEFT', round(x, 1)
    else:
        used = int(re.search(r'right = \{ "EdgeRight", [\d.]+, (\d+)', B).group(1))
        barFromRight = used * scale - rcol                       # bar centre in from the right edge
        x = -barFromRight + off; pt_, xx = 'RIGHT', round(x, 1)
    entries[side] = '{ "Side%s", %d, %d, 256, 256, %d, "%s", %s, 0, 1 }' % (side, t2.width, t2.height, dw, pt_, xx)

for side in ('Left', 'Right'):
    B = re.sub(r'\{ "Side%s",[^}]*\}' % side, entries[side], B, count=1)
src = src[:blk.start(1)] + B + src[blk.end(1):]
open(f'{DBAG}/Art.lua', 'w').write(src)
print(entries)
