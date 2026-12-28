"""Builds a dbag theme from a ChatGPT frame kit, crest and plate, end to end.
Usage (from the theme's art folder holding kit.png, crest_src.png, plate_src.png):
  python3 kit_theme.py <set id> <Media folder> [title r,g,b]
Measures the kit's parts itself (top-left corner, side ornament, straight bar,
bottom-left corner, bottom clasp, laid out as the frame-kit prompt asks), builds
the frame and strips, writes the theme's block in Art.lua, then picks the outset
and narrowest width with the art tests. Prints what it measured so it can be checked."""
import json, math, os, re, subprocess, sys
import numpy as np
from PIL import Image
from scipy import ndimage
from shared_art import shared
SID, FOLDER = sys.argv[1], sys.argv[2]
TITLE = sys.argv[3] if len(sys.argv) > 3 else "1, 0.86, 0.55"
DBAG = '/home/claude/dbag'; OUT = f'{DBAG}/Media/{FOLDER}/'
os.makedirs(OUT, exist_ok=True)
SCALE = 0.89; W = H = 1250; k = 512 / W; s = k * SCALE
kit = np.array(Image.open('kit.png').convert('RGBA')).astype(float)
A = kit[..., 3] > 100; KH, KW = A.shape

# ---- find the parts
lab, n = ndimage.label(kit[..., 3] > 40)
objs = [(i + 1, sl) for i, sl in enumerate(ndimage.find_objects(lab)) if (lab[sl] == i + 1).sum() > 1500]
bar_id, bar_sl = max(objs, key=lambda o: o[1][1].stop - o[1][1].start)
by0, by1 = bar_sl[0].start, bar_sl[0].stop
def box(ysel, xsel):
    m = np.zeros_like(A)
    for i, sl in objs:
        if i == bar_id: continue
        cy = (sl[0].start + sl[0].stop) / 2; cx = (sl[1].start + sl[1].stop) / 2
        if ysel(cy) and xsel(cx): m |= (lab == i)
    ys, xs = np.where(m); return xs.min(), ys.min(), xs.max() + 1, ys.max() + 1
TLb = box(lambda y: y < by0, lambda x: x < KW / 2); SDb = box(lambda y: y < by0, lambda x: x >= KW / 2)
BLb = box(lambda y: y > by1, lambda x: x < KW / 2); CLb = box(lambda y: y > by1, lambda x: x >= KW / 2)
def spans_cols(x0, x1, y0, y1):
    t, b = [], []
    for x in range(int(x0), int(x1)):
        w = np.where(A[y0:y1, x])[0]
        if len(w): t.append(w.min() + y0); b.append(w.max() + y0)
    return float(np.median(t)), float(np.median(b))
def spans_rows(y0, y1, x0, x1):
    l, r = [], []
    for y in range(int(y0), int(y1)):
        w = np.where(A[y, x0:x1])[0]
        if len(w): l.append(w.min() + x0); r.append(w.max() + x0)
    return float(np.median(l)), float(np.median(r))
WIN = [(0.06, 0.18), (0.16, 0.28), (0.26, 0.38), (0.36, 0.48)]   # along an arm, from its free end
narrow = lambda cands: min(cands, key=lambda p: p[1] - p[0])          # the plain arm is the narrowest
x0, y0, x1, y1 = TLb; w, h = x1 - x0, y1 - y0
tlH = narrow([spans_cols(x1 - b * w, x1 - a * w, y0, y1) for a, b in WIN])
tlV = narrow([spans_rows(y1 - b * h, y1 - a * h, x0, x1) for a, b in WIN])
x0, y0, x1, y1 = BLb; w, h = x1 - x0, y1 - y0
blH = narrow([spans_cols(x1 - b * w, x1 - a * w, y0, y1) for a, b in WIN])
blV = narrow([spans_rows(y0 + a * h, y0 + b * h, x0, x1) for a, b in WIN])
OVR = json.load(open('over.json')) if os.path.exists('over.json') else {}   # hand fixes, e.g. {"tlV": [150, 213]}
tlH, tlV, blH, blV = [tuple(OVR.get(n, v)) for n, v in (('tlH', tlH), ('tlV', tlV), ('blH', blH), ('blV', blV))]
barT = spans_cols(bar_sl[1].start + 100, bar_sl[1].stop - 100, by0 - 5, by1 + 5)
x0, y0, x1, y1 = SDb; h = y1 - y0
sdT = spans_rows(y0 + 2, y0 + 0.08 * h, x0, x1); sdB = spans_rows(y1 - 0.08 * h, y1 - 2, x0, x1)
x0, y0, x1, y1 = CLb; w = x1 - x0
clL = spans_cols(x0 + 2, x0 + 0.06 * w, y0, y1); clR = spans_cols(x1 - 0.06 * w, x1 - 2, y0, y1)
cl = ((clL[0] + clR[0]) / 2, (clL[1] + clR[1]) / 2)
c = lambda p: (p[0] + p[1]) / 2; t = lambda p: p[1] - p[0]
THH = round((t(tlH) + t(blH)) / 2); THV = round((t(tlV) + t(blV)) / 2)
sd = min((sdT, sdB), key=lambda p: abs(t(p) - THV))   # the end that is the bar stub
print('parts TL', TLb, 'side', SDb, 'BL', BLb, 'clasp', CLb, 'bar rows', by0, by1)
print('arms TL H', tlH, 'V', tlV, '| BL H', blH, 'V', blV, '| bar', barT, '| side stub', sd, '| clasp bar', cl)
print('THH', THH, 'THV', THV)

# ---- helpers
def trim(c):
    ys, xs = np.where(c[..., 3] > 30); return c[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
def rs(c, f):
    return np.array(Image.fromarray(c.clip(0, 255).astype(np.uint8)).resize(
        (max(1, round(c.shape[1] * f)), max(1, round(c.shape[0] * f))), Image.LANCZOS)).astype(float)
def over(dst, src, x, y):
    h, w = src.shape[:2]
    x0, y0 = max(x, 0), max(y, 0); x1, y1 = min(x + w, dst.shape[1]), min(y + h, dst.shape[0])
    if x1 <= x0 or y1 <= y0: return
    s_ = src[y0 - y:y1 - y, x0 - x:x1 - x]; d = dst[y0:y1, x0:x1]
    sa = s_[..., 3:] / 255; da = d[..., 3:] / 255; oa = sa + da * (1 - sa)
    rgb = (s_[..., :3] * sa + d[..., :3] * da * (1 - sa)) / np.maximum(oa, 1e-6)
    dst[y0:y1, x0:x1] = np.concatenate([rgb, oa * 255], 2)

# ---- corners: keep the kit's own scale; arms line up with the bars
X0, Y0, X1, Y1 = TLb; tl = kit[Y0:Y1, X0:X1].copy(); tl[..., 3] *= (lab[Y0:Y1, X0:X1] != bar_id)
X0b, Y0b, X1b, Y1b = BLb; bl = kit[Y0b:Y1b, X0b:X1b].copy()
CW, CH = tl.shape[1], tl.shape[0]; BW, BH = bl.shape[1], bl.shape[0]
LEFTX, TOPY = round(c(tlV) - X0), round(c(tlH) - Y0)
BLX = LEFTX - round(c(blV) - X0b); BOTY = round(Y1b - c(blH))
# ---- seamless bar tile from the middle of the kit's bar
bt, bb = int(barT[0]) - 4, int(barT[1]) + 5
bar = kit[bt:bb, bar_sl[1].start + 40:bar_sl[1].stop - 40]
P, OV = min(220, (bar.shape[1] - 80) // 3), 30; bx = (bar.shape[1] - P - OV) // 2
tt = bar[:, bx:bx + P].copy()
for i in range(OV):
    a_ = i / OV; tt[:, i] = a_ * bar[:, bx + i] + (1 - a_) * bar[:, bx + P + i]
IRON0, IRON = barT[0] - bt, t(barT)
def tile(th):
    f = th / IRON; z = rs(tt, f); return z, round(IRON0 * f), z.shape[1]
ht, hoff, Ph = tile(THH); vt, voff, Pv = tile(THV)
need = max(2 * max(CW, BLX + BW) + Ph + 40, CH + BH + Pv + 40)
if need > W:   # big corners: a bigger canvas, same size on screen
    W = H = int(math.ceil(need / 10.0) * 10); SCALE = round(0.89 * W / 1250, 3); k = 512 / W; s = k * SCALE
free_h, free_v = W - 2 * max(CW, BLX + BW), H - CH - BH
assert free_h > Ph + 4 and free_v > Pv + 4, ('canvas too small', free_h, Ph, free_v, Pv)
canvas = np.zeros((H, W, 4)); E = 30
hb = np.concatenate([ht] * (W // Ph + 2), 1)
vb = np.concatenate([vt] * (H // Pv + 2), 1).transpose(1, 0, 2)[:, ::-1]
over(canvas, hb[:, :W - 2 * (CW - E)], CW - E, TOPY - THH // 2 - hoff)
bx0 = BLX + BW - E; over(canvas, hb[:, :W - 2 * bx0], bx0, H - BOTY - THH // 2 - hoff)
vlen = H - (CH - E) - (BH - E)
over(canvas, vb[:vlen], LEFTX - THV // 2 - (vb.shape[1] - voff - THV), CH - E)
over(canvas, vb[:vlen, ::-1], W - LEFTX - THV + THV // 2 - voff, CH - E)
over(canvas, tl, 0, 0); over(canvas, tl[:, ::-1], W - CW, 0)
over(canvas, bl, BLX, H - BH); over(canvas, bl[:, ::-1], W - BLX - BW, H - BH)
Image.fromarray(canvas.clip(0, 255).astype(np.uint8)).save('frame_full.png')
M = 8; L = max(CW, BLX + BW) + 1
cfg = {"src": "frame_full.png", "out": OUT, "result": "frame_out.json", "scale": SCALE,
  "slices": [L, L, CH + 1, BH + 1],
  "strips": {"period": Ph, "overlap": 1, "top": CW + 2, "bottom": BLX + BW + 2, "left": CH + 2, "right": CH + 2},
  "inner_orig": [LEFTX + THV // 2 + M, W - LEFTX - THV // 2 - M, TOPY + THH // 2 + M, H - BOTY - THH // 2 - M],
  "bar_outer": [LEFTX - THV // 2 - M, W - LEFTX + THV // 2 + M, TOPY - THH // 2 - M, H - BOTY + THH // 2 + M]}
json.dump(cfg, open('cfg.json', 'w'))
subprocess.run(['python3', '/home/claude/tools/buildframe.py', 'cfg.json'], check=True, capture_output=True)
res = json.load(open('frame_out.json'))
for name, which in (("EdgeLeft", 0), ("EdgeRight", 1)):   # side strips at their own repeat
    part = canvas[CH + 2:CH + 2 + Pv, :L] if which == 0 else canvas[CH + 2:CH + 2 + Pv, W - L:]
    im = Image.fromarray(part.clip(0, 255).astype(np.uint8)).resize((round(L * k), 64), Image.LANCZOS)
    cimg = Image.new('RGBA', (256, 64)); cimg.paste(im, (0, 0)); cimg.save(OUT + name + '.tga')
def piece(cimg, fade, along, f):
    cimg = cimg.copy()
    for i in range(fade):
        a_ = (i + 1) / (fade + 1)
        if along == 'v': cimg[i, :, 3] *= a_; cimg[-1 - i, :, 3] *= a_
        else: cimg[:, i, 3] *= a_; cimg[:, -1 - i, 3] *= a_
    cimg = trim(cimg)
    return Image.fromarray(cimg.clip(0, 255).astype(np.uint8)).resize(
        (round(cimg.shape[1] * f * k), round(cimg.shape[0] * f * k)), Image.LANCZOS)
def save(im, name):
    cw = 1 << (im.width - 1).bit_length(); ch = 1 << (im.height - 1).bit_length()
    cimg = Image.new('RGBA', (cw, ch)); cimg.paste(im, (0, 0)); cimg.save(OUT + name + '.tga'); return cw, ch
orns = []
x0, y0, x1, y1 = SDb; fl = THV / t(sd)
q = kit[y0:y1, x0:x1]; qc = (x0 + x1) / 2 - c(sd)
if 'sideScale' in OVR: fl, qc = OVR['sideScale'], 0.0   # no upright stub: keep the kit's scale, centre it on the bar
im = piece(q, 0, 'v', fl)
if qc > 4: im = im.transpose(Image.FLIP_LEFT_RIGHT); qc = -qc     # bulk hangs outward
off = round((LEFTX + qc * fl) * s)
cw, ch = save(im, 'SideLeft'); orns.append(["SideLeft", im.width, im.height, cw, ch, round(im.width * SCALE), "LEFT", off, 0, 1])
cw, ch = save(im.transpose(Image.FLIP_LEFT_RIGHT), 'SideRight'); orns.append(["SideRight", im.width, im.height, cw, ch, round(im.width * SCALE), "RIGHT", -off, 0, 1])
x0, y0, x1, y1 = CLb; fc = THH / t(cl)
im = piece(kit[y0:y1, x0:x1], 8, 'h', fc)
dy = ((y0 + y1) / 2 - c(cl)) * fc
cw, ch = save(im, 'Gem'); orns.append(["Gem", im.width, im.height, cw, ch, round(im.width * SCALE), "BOTTOM", 0, round((BOTY - dy) * s), 1])
res["pieces"] = orns; json.dump(res, open('frame_out.json', 'w'))
# ---- crest and plate
def tex(src, fw, fh, out):
    im = Image.open(src).convert('RGBA'); im = im.crop(im.getbbox())
    h = round(im.size[1] * fw / im.size[0]); im = im.resize((fw, h), Image.LANCZOS)
    cimg = Image.new('RGBA', (fw, fh)); cimg.paste(im, (0, 0)); cimg.save(out); return h
chh = tex('crest_src.png', 256, 256, shared(FOLDER, 'Crest')); phh = tex('plate_src.png', 512, 256, OUT + 'Plate.tga')
# ---- corners as two boxes
steps = json.loads(subprocess.run(['python3', '/home/claude/tools/corner_steps.py', 'cfg.json'], check=True, capture_output=True, text=True).stdout)
# ---- Art.lua block
f, inn, tiles = res["frame"], res["inner"], res["tiles"]
Phk, Pvk = round(Ph * k, 1), round(Pv * k, 1)
cs = lambda nm: "{ { %d, %d }, { %d, %d } }" % tuple(steps[nm][0] + steps[nm][1])
orn = "".join('\n            { %-12s %3d, %3d, %3d, %3d, %3d, %-11s %4d, %4d, %d },' % ('"%s",' % o[0], o[1], o[2], o[3], o[4], o[5], '"%s",' % o[6], o[7], o[8], o[9]) for o in orns)
def block(outset, minw):
    return f'''
    {SID} = {{
        folder = "{FOLDER}",
        frame = {{ {", ".join(map(str, f))} }},
        scale = {SCALE}, outset = {outset},
        inner = {{ {", ".join(map(str, inn))} }},
        corners = {{ -- a wide, short box and a narrow, tall one (tools/corner_steps.py)
            tl = {cs("tl")}, tr = {cs("tr")},
            bl = {cs("bl")}, br = {cs("br")},
        }},
        minWidth = {minw},
        grip = {{ "Plate", "Crest" }},
        title = {{ {TITLE} }},
        titleY = 0,
        tiles = {{ -- plain bars repeat; the corner pieces stay whole
            top = {{ "EdgeTop", {Phk}, {tiles["top"]}, 256 }}, bottom = {{ "EdgeBottom", {Phk}, {tiles["bottom"]}, 256 }},
            left = {{ "EdgeLeft", {Pvk}, {tiles["left"]}, 256 }}, right = {{ "EdgeRight", {Pvk}, {tiles["right"]}, 256 }},
        }},
        ornaments = {{{orn}
            {{ "Crest",  256, {chh}, 256, 256, 215, "TOP",        0,   56, 3 }},
            {{ "Plate",  512, {phh}, 512, 256, 420, "TOP",        0,  -22, 2 }},
        }},'''
p = f'{DBAG}/Art.lua'; src = open(p).read()
i = src.index(f"\n    {SID} = {{"); j = src.index("\n    },", i)
def write(outset, minw):
    s2 = open(p).read(); i = s2.index(f"\n    {SID} = {{"); j = s2.index("\n    },", i)
    open(p, 'w').write(s2[:i] + block(outset, minw) + s2[j:])
LUA = '''local ns = {} assert(loadfile("Logic.lua"))("dbag", ns) assert(loadfile("Art.lua"))("dbag", ns)
local K = { BORDER = 10, TITLE_H = 34, PADDING = 22, HEADER_H = 104, SIDE_BOTTOM = 44, buttonsW = 97, footerLeftW = 230, footerRightW = 130, textH = 12, gap = 3 }
local l = ns.Logic.ArtLayout(ns.ART_SETS["%s"], 900, 700, K) print(l and l.extraBottom or "nil")''' % SID
o = max(0, math.floor(inn[0] * SCALE) - 2)
while True:
    write(o, 420)
    r = subprocess.run(['lua', '-e', LUA], cwd=DBAG, capture_output=True, text=True).stdout.strip()
    if r != 'nil': break
    o += 2
    assert o < 200, 'no outset fits'
out = subprocess.run(['busted', 'tests/art_spec.lua'], cwd=DBAG, capture_output=True, text=True).stdout
m = re.search(r'%s states its narrowest window correctly \(minWidth = (\d+)\)' % SID, out)
if m: write(o, int(m.group(1)))
print('outset', o, 'extra', r, 'minWidth', m.group(1) if m else 420, 'tiles', Phk, Pvk, 'corners', steps)
