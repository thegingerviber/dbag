#!/usr/bin/env python3
"""Turns the painted backgrounds into Media/<Folder>/BackBags.tga (behind the
bags) and BackMail.tga (behind the pouches in Send to alts). List the theme in
ns.PAINTED_BACKS (Window.lua) once it has both.

Usage: python3 tools/make_backs.py <bags picture> <mail picture> <Media/Folder>
"""
import sys
from pathlib import Path
from PIL import Image
from make_pouches import save

SIZES = {"BackBags": 1024, "BackMail": 512}


def main(bags, mail, folder):
    for source, (name, size) in zip((bags, mail), SIZES.items()):
        im = Image.open(source).convert("RGBA").resize((size, size), Image.LANCZOS)
        im.putalpha(255)
        save(im, Path(folder) / (name + ".tga"))


if __name__ == "__main__":
    main(*sys.argv[1:4])
