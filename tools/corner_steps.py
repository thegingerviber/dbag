"""Measures each painted corner as two boxes (a wide, short one and a narrow,
tall one) instead of one, so dbag's items and footer can tuck in closer.
Usage: python3 corner_steps.py <cfg.json used for buildframe>
Prints, per corner, [[across, in], [across, in]] in texture pixels."""
import json, sys, numpy as np
from PIL import Image
cfg = json.load(open(sys.argv[1]))
fr = Image.open(cfg["src"]); W, H = fr.size; k = 512 / max(W, H)
a = np.array(fr)[..., 3] > 60; yy, xx = np.mgrid[0:H, 0:W]
L, R, T, B = cfg["inner_orig"]; bo = cfg["bar_outer"]
Lo, Ro, To, Bo = cfg["slices"]
onV = ((xx >= bo[0]-2) & (xx <= L+2)) | ((xx >= R-2) & (xx <= bo[1]+2))
onH = ((yy >= bo[2]-2) & (yy <= T+2)) | ((yy >= B-2) & (yy <= bo[3]+2))
deco = a & ~onV & ~onH & (xx > L+2) & (xx < R-2) & (yy > T+2) & (yy < B-2)
out = {}
for nm, (x0, x1, y0, y1) in {"tl": (0, Lo, 0, To), "tr": (W-Ro, W, 0, To),
                            "bl": (0, Lo, H-Bo, H), "br": (W-Ro, W, H-Bo, H)}.items():
    d = np.zeros_like(deco); d[y0:y1, x0:x1] = deco[y0:y1, x0:x1]
    ys, xs = np.where(d)
    if not len(xs): out[nm] = [[0, 0]]; continue
    across = xs + 1 if "l" in nm else W - xs          # from the picture's side edge
    down = ys + 1 if "t" in nm else H - ys            # from its top / bottom edge
    best = None
    for u1 in sorted(set(down.tolist())):
        a1 = across[down <= u1].max()
        rest = down > u1
        a2 = across[rest].max() if rest.any() else 0
        u2 = down.max() if rest.any() else u1
        if a2 > a1: continue
        area = a1 * u1 + a2 * (u2 - u1)
        if best is None or area < best[0]: best = (area, a1, u1, a2, u2)
    _, a1, u1, a2, u2 = best
    out[nm] = [[round(a1*k), round(u1*k)], [round(a2*k), round(u2*k)]]
print(json.dumps(out))
