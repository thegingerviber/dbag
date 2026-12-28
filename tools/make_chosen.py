#!/usr/bin/env python3
"""Draws the edge round a chosen view button (Categories, Bags...): Media/Chosen.tga.

Usage: python3 tools/make_chosen.py <Media folder>
64 x 64, white, tinted by Buttons.lua. The ring is 64 x 44: twice a button's height,
with corners as round as the painted buttons' (tools/strap_buttons.py). Its outer 20
each side keep their shape, and the middle stretches.
"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw

S = 8
im = Image.new("L", (64 * S, 64 * S))
ImageDraw.Draw(im).rounded_rectangle((S // 2, S // 2, 63 * S + S // 2, 43 * S + S // 2), 8 * S, outline=255, width=3 * S)
out = Image.new("RGBA", (64, 64), (255, 255, 255, 0))
out.putalpha(im.resize((64, 64), Image.LANCZOS))
out.save(Path(sys.argv[1]) / "Chosen.tga")
