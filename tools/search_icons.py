#!/usr/bin/env python3
"""Draws each theme's search symbol: a magnifying glass whose lens, handle and mark come
from that theme's own set (cut_icons.py), and a plain one for the Blizzard theme.

Usage: python3 tools/search_icons.py   (needs node with playwright)
Writes them in dCore: Media/Search (32 px) and Media/Symbols/Search.tga (64 px), white, with
brightness as transparency, like the other symbols.
"""
import io
import json
import math
import struct
import subprocess

from pathlib import Path
from shared_art import DCORE, shared
from PIL import Image

W,K="#fff","#000"
C=(39,39)
def ring(ro=36,ri=25): return f'<circle cx=39 cy=39 r={ro} fill={W} /><circle cx=39 cy=39 r={ri} fill={K} />'
def poly(n,r,rot=0): return " ".join(f"{39+r*math.cos(math.radians(rot+360*i/n)):.1f},{39+r*math.sin(math.radians(rot+360*i/n)):.1f}" for i in range(n))
def pring(n,rot,ro=38,ri=27): return f'<polygon points="{poly(n,ro,rot)}" fill={W} /><polygon points="{poly(n,ri,rot)}" fill={K} />'
# handles are drawn pointing right from (0,0) and turned 45 degrees at the lens edge
def h(s): return f'<g transform="translate(62,62) rotate(45)" fill={W}>{s}</g>'
plain=h('<rect x=-4 y=-7 width=50 height=14 rx=6 />')
def star(x,y,r,q=.28): 
    return f'<polygon fill={W} points="'+" ".join(f"{x+(r if i%2==0 else r*q)*math.cos(math.radians(45*i-90)):.1f},{y+(r if i%2==0 else r*q)*math.sin(math.radians(45*i-90)):.1f}" for i in range(8))+'"/>'
diamond=f'<polygon fill={W} points="39,22 49,39 39,56 29,39"/>'
crescent=f'<circle cx=39 cy=39 r=16 fill={W} /><circle cx=46 cy=35 r=13.5 fill={K} />'
crown=f'<path fill={W} d="M24 50V30l8 8 7-13 7 13 8-8v20z"/>'
bolt=f'<polygon fill={W} points="43,18 28,42 38,42 34,60 50,35 40,35"/>'
drop=f'<path fill={W} d="M39 20c3 9 13 14 13 24a13 13 0 0 1-26 0c0-10 10-15 13-24z"/>'
bone='<rect x=-4 y=-5.5 width=40 height=11 /><circle cx=39 cy=-7 r=9 /><circle cx=39 cy=7 r=9 />'
sword='<rect x=-4 y=-5 width=14 height=10 /><rect x=8 y=-16 width=10 height=32 rx=3 /><rect x=16 y=-6 width=22 height=12 /><circle cx=42 cy=0 r=9 />'
leafh='<path d="M-4 -4H8C16 -17 34 -15 48 0 34 15 16 17 8 4H-4z"/>'
feather='<path d="M-4 -4H6C14 -14 30 -17 50 -10L42 -3 48 0 40 5 43 9C28 15 14 12 6 4H-4z"/>'
ball='<rect x=-4 y=-5.5 width=40 height=11 /><circle cx=39 cy=0 r=11 />'
hammer='<rect x=-4 y=-5.5 width=34 height=11 /><rect x=28 y=-17 width=17 height=34 rx=2 />'
D={
"Hunter":ring()+f'<g fill={W}><rect x=36 y=12 width=6 height=17 /><rect x=36 y=49 width=6 height=17 /><rect x=12 y=36 width=17 height=6 /><rect x=49 y=36 width=17 height=6 /></g>'+h('<path d="M-4 -6H18C28 -6 33 -13 36 -24 44 -18 46 -9 42 -2 48 2 52 8 52 18 42 16 34 12 28 6H-4z"/>'),
"Rogue":ring()+diamond+h('<path d="M-4 -5H4V-15H12V-8H30L54 0 30 8H12V15H4V5H-4z"/>'),
"Paladin":ring()+star(39,39,21)+h(hammer),
"Warrior":pring(8,22.5)+h(sword),
"Priest":ring()+drop+h(ball),
"Mage":pring(6,30,39,28)+star(39,39,21)+h('<rect x=-4 y=-5 width=26 height=10 /><polygon points="18,0 34,-13 52,0 34,13"/>'),
"Warlock":f'<path fill={W} d="M10 28C2 20 0 10 3 0 10 9 18 11 28 10zM68 28C76 20 78 10 75 0 68 9 60 11 50 10z"/>'+f'<circle cx=39 cy=42 r=34 fill={W} /><circle cx=39 cy=42 r=24 fill={K} /><ellipse cx=39 cy=42 rx=6.5 ry=17 fill={W} />'+h('<path d="M-4 -6H20C32 -6 40 -10 50 -18 50 0 38 9 22 7L-4 6z"/>'),
"Shaman":ring()+bolt+h('<path d="M-4 -6H20L16 4 52 0 24 13 27 5H-4z"/>'),
"Druid":ring()+f'<path fill={W} d="M25 53C23 34 33 24 54 24 55 44 45 55 25 53z"/>'+f'<path stroke={K} stroke-width=3.5 d="M23 55L46 32"/>'+h('<path d="M-4 -6H12L20 -18 29 -15 23 -6H48V6H34L28 15 20 12 23 6H-4z"/>'),
"FactionAlliance":ring()+crown+h(sword),
"FactionHorde":ring()+f'<path fill={W} d="M26 25C39 22 53 31 52 57 42 54 28 45 26 25z"/>'+h(bone),
"Stormwind":f'<g fill={W}><rect x=12 y=0 width=13 height=16 /><rect x=32.5 y=-2 width=13 height=14 /><rect x=53 y=0 width=13 height=16 /></g>'+f'<circle cx=39 cy=41 r=34 fill={W} /><circle cx=39 cy=41 r=23 fill={K} />'+plain,
"Ironforge":pring(8,22.5)+diamond+h(hammer),
"Gnomeregan":f'<g fill={W}>'+"".join(f'<rect x=32 y=-1 width=14 height=16 transform="rotate({45*i} 39 39)"/>' for i in range(8))+'</g>'+f'<circle cx=39 cy=39 r=32 fill={W} /><circle cx=39 cy=39 r=22 fill={K} />'+h('<path d="M-4 -6H24C26 -15 36 -20 46 -16L38 -5V5L46 16C36 20 26 15 24 6H-4z"/>'),
"Kaldorei":ring()+crescent+h(leafh),
"Horde":ring()+f'<path fill={W} d="M25 28H53L45 46 39 57 33 46z"/>'+h('<rect x=-4 y=-5.5 width=54 height=11 /><path d="M20 -5C16 -12 14 -18 15 -24 26 -18 40 -18 48 -24 48 -16 46 -10 42 -5zM20 5C16 12 14 18 15 24 26 18 40 18 48 24 48 16 46 10 42 5z"/>'),
"Mulgore":ring()+f'<path fill={W} d="M20 27C22 36 27 37 32 37L35 58H43L46 37C51 37 56 36 58 27 54 32 49 32 45 31H33C29 32 24 32 20 27z"/>'+h(feather),
"Forsaken":ring()+f'<path fill={W} d="M39 21c-12 0-18 8-18 17 0 6 3 9 7 11v8h22v-8c4-2 7-5 7-11 0-9-6-17-18-17z"/>'+f'<circle cx=32 cy=39 r=5 fill={K} /><circle cx=46 cy=39 r=5 fill={K} />'+h(bone),
"Zandalari":ring()+f'<path fill={W} d="M16 37l8-8 8 8 7-8 7 8 8-8 8 8v9l-8-8-8 8-7-8-7 8-8-8-8 8z"/>'+h('<path d="M-4 -7H20C34 -7 44 -13 50 -24 56 -4 42 9 22 8L-4 7z"/>'),
"Skyborne":ring()+f'<polygon fill={W} points="39,18 47,39 39,60 31,39"/>'+h(feather),
}
D[""] = ring() + plain

JS = """const { chromium } = require('playwright'), d = JSON.parse(require('fs').readFileSync(0));
(async () => { const b = await chromium.launch(), p = await b.newPage({ viewport: { width: 320, height: 320 } }), o = {};
for (const k in d) { await p.setContent('<body style="margin:0;background:#000">' + d[k]); o[k] = (await p.screenshot()).toString('base64') }
await b.close(); console.log(JSON.stringify(o)) })()"""


def save(png, path, size):
    import base64
    im = Image.open(io.BytesIO(base64.b64decode(png))).convert("L")
    c = im.crop(im.point(lambda v: 255 if v > 60 else 0).getbbox())
    k = size * 30 / 32 / max(c.size)
    c = c.resize((round(c.width * k), round(c.height * k)), Image.LANCZOS)
    out = Image.new("L", (size, size), 0)
    out.paste(c, ((size - c.width) // 2, (size - c.height) // 2))
    data = b"".join(bytes((255, 255, 255, a)) for a in out.transpose(Image.FLIP_TOP_BOTTOM).tobytes())
    path.write_bytes(struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, size, size, 32, 8) + data)


if __name__ == "__main__":
    svgs = {k: f'<svg xmlns="http://www.w3.org/2000/svg" width=320 height=320 viewBox="-4 -6 114 114">{v}</svg>' for k, v in D.items()}
    pngs = json.loads(subprocess.run(["node", "-e", JS], input=json.dumps(svgs), capture_output=True, text=True, check=True).stdout)
    for name, png in pngs.items():
        save(png, shared(name, "Search") if name else DCORE / "Media" / "Symbols" / "Search.tga", 32 if name else 64)
