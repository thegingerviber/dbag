#!/usr/bin/env python3
"""Turns the painted backgrounds into Media/<Folder>/BackBags.tga (behind the
bags), BackMail.tga (behind the pouches in Send to alts) and BackSettings.tga
(behind Settings). List the theme in ns.PAINTED_BACKS (Window.lua) once it has
all three.

Usage: python3 tools/make_backs.py <bags> <mail> <settings> <Media/Folder>
"""
import sys
from pathlib import Path
from PIL import Image, ImageEnhance
from make_pouches import save

# name, size, brightness (Settings has small text right on the picture)
BACKS = (("BackBags", 1024, 1), ("BackMail", 512, 1), ("BackSettings", 1024, 0.85))


def main(*args):
    for source, (name, size, light) in zip(args[:3], BACKS):
        im = Image.open(source).convert("RGB").resize((size, size), Image.LANCZOS)
        im = ImageEnhance.Brightness(im).enhance(light).convert("RGBA")
        save(im, Path(args[3]) / (name + ".tga"))


if __name__ == "__main__":
    main(*sys.argv[1:5])
