#!/usr/bin/env python3
"""Cuts button icon sheets (4 x 2, white on black) into each theme's Media/<Folder>/Icons.tga.

Usage: python3 tools/cut_icons.py <folder of sheets> <Media folder>
Order: sort, locked, unlocked, settings / close, letter, done, sell. The letter comes
from envelope.png instead: Dave wants it plain, the same on every theme.
Icons.tga is 128 x 64: the same grid in 32px cells, white, with brightness as transparency.
"""
import struct
import sys
from pathlib import Path
from PIL import Image, ImageDraw

FOLDERS = {"hunter": "Hunter", "rogue": "Rogue", "paladin": "Paladin", "warrior": "Warrior", "priest": "Priest",
           "mage": "Mage", "warlock": "Warlock", "shaman": "Shaman", "druid": "Druid",
           "horde": "FactionHorde", "alliance": "FactionAlliance", "stormwind": "Stormwind", "ironforge": "Ironforge",
           "gnomeregan": "Gnomeregan", "kaldorei": "Kaldorei", "horde-orc": "Horde", "mulgore": "Mulgore",
           "forsaken": "Forsaken", "zandalari": "Zandalari", "skyborne": "Skyborne"}
COGS = {"rogue": "ironforge", "warrior": "stormwind"}  # drew a lockpick and a hammer for settings: these sheets' cogs instead
CELL, FIT = 32, 30


def tidy(name, sheet):
    """Three icons that turned to mush when small."""
    d = ImageDraw.Draw(sheet)
    if name == "druid":  # the cog's leaf cut into its rim: a round hole instead
        d.ellipse((1236, 182, 1452, 398), fill=255)
        d.ellipse((1282, 228, 1406, 352), fill=0)
    if name == "warlock":  # the coin's horned eye read as a moustache: a plain slit eye
        d.ellipse((1180, 602, 1478, 900), fill=255)
        eye = Image.new("L", sheet.size, 0)
        a, b = Image.new("L", sheet.size, 0), Image.new("L", sheet.size, 0)
        ImageDraw.Draw(a).ellipse((1329 - 170, 752 - 85, 1329 + 170, 752 + 255), fill=255)
        ImageDraw.Draw(b).ellipse((1329 - 170, 752 - 255, 1329 + 170, 752 + 85), fill=255)
        eye.paste(a, (0, 0), b)
        sheet.paste(0, (0, 0), eye)
        d.ellipse((1303, 680, 1355, 824), fill=255)
    if name == "horde-orc":  # the coin's two tusks read as a goblet: one broad fang
        d.ellipse((1178, 601, 1499, 922), fill=255)
        d.polygon((1258, 690, 1419, 690, 1395, 790, 1338, 868, 1282, 790), fill=0)
    return sheet


def trimmed(cell):
    icon = cell.crop(cell.point(lambda v: 255 if v > 60 else 0).getbbox())
    k = FIT / max(icon.size)
    return icon.resize((max(1, round(icon.width * k)), max(1, round(icon.height * k))), Image.LANCZOS)


def main(src, media):
    letter = trimmed(Image.open(Path(src) / "envelope.png").convert("L"))
    for name, folder in FOLDERS.items():
        sheet = tidy(name, Image.open(Path(src) / f"{name}.png").convert("L"))
        w, h = sheet.width // 4, sheet.height // 2
        out = Image.new("L", (CELL * 4, CELL * 2), 0)
        if name in COGS:
            cog = (3 * w, 0, 4 * w, h)
            sheet.paste(Image.open(Path(src) / f"{COGS[name]}.png").convert("L").crop(cog), cog)
        for i in range(8):
            cell = sheet.crop((i % 4 * w, i // 4 * h, (i % 4 + 1) * w, (i // 4 + 1) * h))
            icon = letter if i == 5 else trimmed(cell)
            out.paste(icon, (i % 4 * CELL + (CELL - icon.width) // 2, i // 4 * CELL + (CELL - icon.height) // 2))
        data = b"".join(bytes((255, 255, 255, a)) for a in out.transpose(Image.FLIP_TOP_BOTTOM).tobytes())
        head = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, out.width, out.height, 32, 8)  # bottom row first, like the other art
        (Path(media) / folder / "Icons.tga").write_bytes(head + data)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
