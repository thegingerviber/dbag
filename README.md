# dBag

Hunter-themed bags for World of Warcraft: Forever. One window with every category as its own section, three views (Categories, One Bag, By Bag), a category sort, the bank, item counts across your characters, and six themes including the painted Hunter's Pack.

## Files

| File | What it does |
|---|---|
| `Init.lua` | Namespace, logging, error handling, performance counters |
| `tests/dCore.lua`, `tests/dCore-media.txt` | A copy of the dCore addon's code, and a list of its pictures and fonts, for the tests only. dBag needs dCore itself in game. After dCore changes, run `tools/update-dcore.sh ../dcore` |
| `Theme.lua` | Picks and applies the theme; category colours; says which pictures come from dCore (`ns.ArtFile`) |
| `Logic.lua` | Sorting rules, search keywords, sort planning, settings upgrades. No WoW API calls, so it can be tested outside the game |
| `Art.lua` | Painted themes: each one's artwork, frame slicing and ornament layout |
| `Buttons.lua` | Makes dCore's buttons follow dBag's theme |
| `Inventory.lua` | Item counts and gold across your characters, low-ammo warning |
| `Core.lua` | The bag window, views, item buttons, events, slash commands |
| `Sort.lua` | Carries out the category sort, one move at a time |
| `Mail.lua` | Post for your alts: what's waiting, and sending it |
| `MailPick.lua` | Picking items for alts in the bags |
| `MailPost.lua` | The Send to alts window: choosing an alt, your picks, and Send now at a mailbox |
| `Settings.lua` | The settings window |
| `Diagnostics.lua` | `/dbag report`, debug messages, conflict warnings |

## Tests

Two kinds of check, both run by `./run-tests.sh`:

- **luacheck** (static checks): misspelt or accidental globals, unused variables, and names used before they exist. Settings are in `.luacheckrc`, including the list of WoW API names dbag uses; add new ones there.
- **busted** (unit tests in `tests/`): the logic in `Logic.lua`, with the game replaced by small stand-ins:
  - `categories_spec.lua`: which section each kind of item goes in
  - `search_spec.lua`: names, quality words, BoE/soulbound, upgrades, sections, item level
  - `sort_spec.lua`: section order, items packed left, special bags, locked slots, stack merging
  - `settings_spec.lua`: defaults and upgrades from older versions

Setup (once):

```sh
luarocks --lua-version=5.1 install luacheck
luarocks --lua-version=5.1 install busted
```

Then run `./run-tests.sh` from this folder. On GitHub, `.github/workflows/tests.yml` runs the same checks on every push.

GitHub can't see the dcore repo, so there the tests only check that dCore has each picture, at the right size. With the dcore repo next to this one they also check what's in them (button contrast, gaps in the Minimalist bars).

What can't be tested this way is anything on screen: layout, clicks, the bank, frame layering. Check those in the game.

## Adding a painted theme

1. Clean the pictures (transparent, trimmed) and save them as power-of-two TGA files in `Media/<Folder>/`. The ones other addons can use too go in the dcore repo's `Media` instead: the crest, the Minimalist frame, buttons, symbols, scroll bar and Settings background. The scripts in `tools` look for that repo next to this one, or where `DCORE` says.
2. Measure the frame: `python3 tools/measure_frame.py Media/<Folder>/Frame.tga L R T B` (the slice sizes) prints its `inner` and `corners`.
3. Add an `ART_SETS` entry in `Art.lua` (folder, frame, scale, outset, inner, corners, ornaments) and a palette in the dcore repo's `dCore.lua` with `art = "<key>"`.
4. Run `./run-tests.sh`. `tests/art_spec.lua` checks the new theme at many window sizes: the title-bar buttons, footer, items and sidebar must never touch the frame or an ornament. It also prints the theme's `minWidth` if the stated one is wrong.

## Troubleshooting

`/dbag report` opens dCore's Feedback page, whose report includes dBag's settings and recent log, without character names. With dCore 0.5.0 it opens dBag's own window instead. Errors also go to the game's error handler, so BugSack shows them.

## Releasing

`.pkgmeta` lists the development files (tests, configs, this README) left out of the release zip.
