#!/usr/bin/env python3
"""Turns the painted backgrounds into Media/<Folder>/BackBags.tga (behind the
bags), BackMail.tga (behind the pouches in Send to alts), and the one
behind Settings, which is in dCore (Media/Backs). List the theme in ns.PAINTED_BACKS (Window.lua) once it has
all three.

Usage: python3 tools/make_backs.py <bags> <mail> <settings> <Media/Folder> [settings brightness]

They are dark and soft, so 512 x 512 is plenty; Hunter's bags and settings are
1024. Hunter's settings picture was made with a brightness of 0.85, because small
text sits right on it; the others were painted dark enough.
"""
import sys
from pathlib import Path
from PIL import Image, ImageEnhance
from make_pouches import save
from shared_art import shared

SIZE = 512


def main(bags, mail, settings, folder, light="1"):
    for source, name, bright in ((bags, "BackBags", 1), (mail, "BackMail", 1), (settings, "BackSettings", float(light))):
        im = Image.open(source).convert("RGB").resize((SIZE, SIZE), Image.LANCZOS)
        im = ImageEnhance.Brightness(im).enhance(bright).convert("RGBA")
        save(im, shared(folder, name) if name == "BackSettings" else Path(folder) / (name + ".tga"))


if __name__ == "__main__":
    main(*sys.argv[1:6])
