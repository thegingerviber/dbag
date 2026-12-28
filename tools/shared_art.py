"""Where the pictures shared with Dave's other addons are: in the dcore repo,
next to this one (or wherever DCORE says). Run tools/update-dcore.sh after
changing one."""
import os
from pathlib import Path

DCORE = Path(os.environ.get("DCORE") or Path(__file__).resolve().parents[2] / "dcore")
SLIM = {"Crest": "crest", "MiniFrame": "frame", "MiniHeader": "header", "MiniEtch": "etch", "MiniClasp": "clasp",
        "MiniClaspSide": "claspside", "MiniTop": "top", "MiniBottom": "bottom", "MiniLeft": "left", "MiniRight": "right"}
KINDS = {"Buttons": "Buttons", "Icons": "Icons", "Search": "Search", "Scroll": "Scroll", "BackSettings": "Backs"}


def shared(folder, name):
    """The file for one of a theme's shared pictures; folder is its folder in dBag's Media."""
    theme = Path(folder).name.lower()
    if name in SLIM:
        return DCORE / "Media" / "Slim" / f"{theme}-{SLIM[name]}.tga"
    return DCORE / "Media" / KINDS[name] / f"{theme}.tga"
