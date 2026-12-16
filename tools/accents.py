#!/usr/bin/env python3
"""Cut a 2-rows-of-3 accents sheet into Media TGAs and write the set's
accents block in Art.lua.

usage: accents.py <sheet.png> <setid> <Folder> <Name1,...,Name6> <pairs> [size]
  pairs: e.g. "a=1:6,b=2:3,c=4:5" (left:right, 1-based in reading order)
  size:  how big against the bar (1 = the accent's pole as thick as the bar), default 0.75

Each accent sits on its own bit of pole; the pole is matched to the theme's
top bar (read from EdgeTop.tga), its ends faded so it melts into the bar, and
the accent is placed just inside the corner.
"""
import sys, re
import numpy as np
from PIL import Image

DBAG = '/home/claude/dbag'
sheet, sid, folder, names, pairs = sys.argv[1:6]
size = float(sys.argv[6]) if len(sys.argv) > 6 else 0.75
names = names.split(',')
src = open(f'{DBAG}/Art.lua').read()
blk = re.search(r'\n    %s = \{(.*?)\n    \},' % sid, src, re.S)
B = blk.group(1)
scale = float(re.search(r'scale = ([\d.]+)', B).group(1))
tlpart = re.search(r'tl = (\{.*?\}), *tr', B, re.S).group(1)
boxes = re.findall(r'\{ *(\d+), *(\d+) *\}', tlpart)
# one box: its width; two (a wide short one and a narrow tall one): the narrow one plus a margin
across = int(boxes[0][0]) if len(boxes) == 1 else min(int(b[0]) for b in boxes) + 30
across *= scale

# the top bar: rows of EdgeTop.tga that are drawn
et = np.array(Image.open(f'{DBAG}/Media/{folder}/EdgeTop.tga').convert('RGBA'))[:, :, 3] > 40
rows = np.where(et[:, et.shape[1] // 2])[0]
barC, barT = (rows.min() + rows.max() + 1) / 2 * scale, (rows.max() - rows.min() + 1) * scale

im = Image.open(sheet).convert('RGBA')
a = np.array(im)[:, :, 3] > 40
def runs(idx, gap=5):
    out, s, p = [], idx[0], idx[0]
    for i in idx[1:]:
        if i > p + gap: out.append((s, p)); s = i
        p = i
    out.append((s, p)); return out
cells = []
for y0, y1 in runs(np.where(a.any(1))[0], 20):
    for x0, x1 in runs(np.where(a[y0:y1 + 1].any(0))[0], 20):
        cells.append((x0, y0, x1 + 1, y1 + 1))
assert len(cells) == 6, f'found {len(cells)} accents, want 6'

info = {}
for n, b in zip(names, cells):
    c = im.crop(b); A = np.array(c)[:, :, 3] > 40
    ends = np.where(A[:, 6])[0]; p0, p1 = ends.min(), ends.max()  # the pole at the left end
    off = A.copy(); off[max(0, p0 - 2):p1 + 3, :] = False
    xs = np.where(off.any(0))[0]; x0, x1 = max(0, xs.min() - 4), min(c.width, xs.max() + 4)
    arr = np.array(c.crop((x0, 0, x1, c.height))).astype(float)
    w = arr.shape[1]; ramp = np.clip(np.minimum(np.arange(w), w - 1 - np.arange(w)) / 12, 0, 1)
    band = np.zeros(arr.shape[0]); band[max(0, p0 - 2):p1 + 3] = 1
    arr[:, :, 3] *= 1 - band[:, None] * (1 - ramp[None, :])
    t = Image.fromarray(arr.astype('uint8'))
    S = barT / (p1 - p0 + 1) * size
    f = min(1, 256 / t.width, 256 / t.height)
    t2 = t.resize((round(t.width * f), round(t.height * f)), Image.LANCZOS)
    can = Image.new('RGBA', (256, 256)); can.paste(t2, (0, 0)); can.save(f'{DBAG}/Media/{folder}/{n}.tga')
    dw = round(t.width * S); dh = t.height * S; pc = (p0 + p1) / 2
    info[n] = (t2.width, t2.height, dw, round(-(barC + dh / 2 - pc * S), 1))

GAP = 14
def entry(n, side):
    uw, uh, dw, y = info[n]; x = round(across + GAP + dw / 2)
    pt, xx = ('TOPLEFT', x) if side == 'l' else ('TOPRIGHT', -x)
    return '{ "%s", %d, %d, 256, 256, %d, "%s", %d, %s, 1 }' % (n, uw, uh, dw, pt, xx, y)
lines = ['        -- small trophies on the top bar, a pair chosen with /dbag accents;',
         '        -- hidden when the window is too narrow for them (Logic.ArtAccents)',
         '        accents = {']
for kv in pairs.split(','):
    k, lr = kv.split('='); l, r = (names[int(i) - 1] for i in lr.split(':'))
    lines.append('            %s = { %s,\n                %s },' % (k, entry(l, 'l'), entry(r, 'r')))
lines.append('        },')
new = '\n'.join(lines) + '\n'
B2 = re.sub(r'        -- small trophies on the top bar.*?\n        \},\n', '', B, flags=re.S)
B2 = B2.replace('        ornaments = {', new + '        ornaments = {', 1)
src = src[:blk.start(1)] + B2 + src[blk.end(1):]
open(f'{DBAG}/Art.lua', 'w').write(src)
print('bar centre %.1f thick %.1f corner %.1f' % (barC, barT, across)); print(new)
