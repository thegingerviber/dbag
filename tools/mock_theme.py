#!/usr/bin/env python3
"""Mock up the top of a painted theme's window, as Art.lua places it, to
check art changes before installing them.

usage: mock_theme.py <set id> <out.png> [window width] [Media folder override]
                     [--orn Name,dx,dy,width] ...

The frame's top corners, top bar and every ornament anchored to TOP, LEFT or
RIGHT are drawn on a plain dark window. --orn overrides one ornament's x and
y offsets and width (for trying a placement before writing it in Art.lua).
The window's middle is marked with a thin line so centring can be judged.
"""
import re
import sys
from PIL import Image, ImageDraw
from shared_art import shared

DBAG = '/home/claude/dbag'
args = [a for a in sys.argv[1:]]
over = {}
while '--orn' in args:
    i = args.index('--orn')
    name, dx, dy, w = args[i + 1].split(',')
    over[name] = (float(dx), float(dy), float(w))
    del args[i:i + 2]
sid, out = args[0], args[1]
WIN_W = int(args[2]) if len(args) > 2 else 800
src = open(f'{DBAG}/Art.lua').read()
blk = re.search(r'\n    %s = \{(.*?)\n    \},' % sid, src, re.S).group(1)
folder = args[3] if len(args) > 3 else re.search(r'folder = "(\w+)"', blk).group(1)
frame = [int(v) for v in re.search(r'frame = \{([^}]*)\}', blk).group(1).split(',')]
D = float(re.search(r'scale = ([\d.]+)', blk).group(1))
outset = float(re.search(r'outset = ([\d.]+)', blk).group(1))
orns = re.findall(r'\{ "(\w+)",\s*(\d+),\s*(\d+),\s*(\d+),\s*(\d+),\s*(\d+), "(\w+)",\s*(-?[\d.]+),\s*(-?[\d.]+),\s*(\d+) \}', blk)

M = f'{DBAG}/Media/{folder}/'
TW, TH, PW, PH, SL, SR, ST, SB = frame
ART_W = WIN_W + 2 * outset
TOP_ROOM = 170                       # canvas space above the frame's top
CW, CH = int(ART_W) + 60, TOP_ROOM + 330
ox, oy = 30, TOP_ROOM                # the art frame's top-left on the canvas
img = Image.new('RGBA', (CW, CH), (24, 24, 28, 255))
dr = ImageDraw.Draw(img)
# the window itself
dr.rectangle([ox + outset, oy + outset, ox + outset + WIN_W, CH], fill=(36, 32, 30, 255))

fr = Image.open(M + 'Frame.tga').convert('RGBA').crop((0, 0, PW, PH))
def paste(im, x, y):
    img.alpha_composite(im, (int(round(x)), int(round(y))))
L, R, T = SL * D, SR * D, ST * D
# top bar: the frame's middle top strip, stretched
mid = fr.crop((SL, 0, PW - SR, ST)).resize((max(1, int(ART_W - L - R)), int(T)))
paste(mid, ox + L, oy)
paste(fr.crop((0, 0, SL, ST)).resize((int(L), int(T))), ox, oy)
paste(fr.crop((PW - SR, 0, PW, ST)).resize((int(R), int(T))), ox + ART_W - R, oy)
# side bars, a little way down
side_h = CH - oy - T
paste(fr.crop((0, ST, SL, PH - SB)).resize((int(L), int(side_h))), ox, oy + T)
paste(fr.crop((PW - SR, ST, PW, PH - SB)).resize((int(R), int(side_h))), ox + ART_W - R, oy + T)

for name, uw, uh, fw, fh, dw, point, x, y, sub in sorted(orns, key=lambda o: int(o[9])):
    uw, uh, dw, x, y = int(uw), int(uh), float(dw), float(x), float(y)
    if name in over:
        x, y, dw = over[name]
    if point not in ('TOP', 'LEFT', 'RIGHT'):
        continue
    im = Image.open(shared(folder, name) if name == 'Crest' else M + name + '.tga').convert('RGBA').crop((0, 0, uw, uh))
    h = dw * uh / uw
    im = im.resize((int(round(dw)), int(round(h))))
    if point == 'TOP':
        cx, cy = ox + ART_W / 2 + x, oy - y
    elif point == 'LEFT':
        cx, cy = ox + x, oy + (CH - oy) * 0.55 - y
    else:
        cx, cy = ox + ART_W + x, oy + (CH - oy) * 0.55 - y
    paste(im, cx - dw / 2, cy - h / 2)

dr.line([(ox + ART_W / 2, 0), (ox + ART_W / 2, 18)], fill=(255, 80, 80, 255), width=1)
img.convert('RGB').save(out)
print(out, img.size)
