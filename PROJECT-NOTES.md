# dBag project notes

Read this at the start of any work on dBag, and update it at the end. It holds what's particular to dBag; how we work in general lives in the skills. This repo is public, so never put passwords, keys or private details here.

Last updated: 29 December 2026

## What it is
One bag window for World of Warcraft: Forever, with each category as its own section. Three views (Categories, One Bag, By Bag), plus sorting, search, the bank, other characters' bags, selling, mailing to alts, ammo restock and painted themes.

- Shown as **dBag**. The folder, saved settings and `/dbag` command stay lowercase.
- Kept separate from other addons, including Auctionator.
- `README.md` lists what each file does and how to add a painted theme.

## Where things stand
- **Released version:** 1.7.0 (30 December 2026), which needs dCore 0.5.0. The way back is 1.6.1. Before it, 1.6.1 (29 December 2026): fixes for ammo, the Selling rules, upgrade arrows, relics and /reload in a fight. Checked in game by Dave, except relics (no character to try them on). It doesn't need dCore. The way back is 1.6.0 (24 December). Phase: **Release**, done
- Dave wants the version number raised only for a release, not for test builds
- **Themed buttons:** Dave found flat ones and ChatGPT's bright painted ones stood out too much, so every painted theme's buttons are cut from its own header band: run `tools/strap_buttons.py Media` after changing or adding a theme's header strip (dCore's `Media/Slim`). The symbols on them are ChatGPT's: a 4 x 2 sheet, `tools/cut_icons.py`
- **The "Send to alts" window** (MailPost.lua): it sits beside the bags while you pick and beside the mail window at a mailbox. Each alt has a mail pouch ("Parcels", which Dave picked on 23 December from five ChatGPT designs); the chosen one is open, and at a mailbox so is every pouch with something in it, each with Send now. Clicking the open pouch closes it. The window is one fixed size and scrolls; recently used alts come first. More than four alts: it starts with three and a "Show more" button. More than nine: a search box. The pouches are made from each theme's own header and clasp: run `tools/make_pouches.py Media` after changing or adding a theme. Painted scroll bars (in dCore, tools/make_scroll.py): all 20 painted themes, each a strap and sleeve like Hunter's leather one. Painted backgrounds (ns.PAINTED_BACKS in Window.lua, tools/make_backs.py): all 20 painted themes, 512x512 except Hunter's older 1024 ones. Hunter has Campfire night behind the bags, Mail desk in Send to alts and Trail map (15% darker, for the small text) in Settings; the others follow the same three scenes
- **Built on branch `search-and-locking` (on top of `gear-and-ammo-fixes`), not released.** Approved by Dave from mockups, 28 December. Phase: **Full build**. Tested outside the game only:
  - **Locked items** (Lock.lua): Ctrl+right-click, or Settings > Selling. A lock is per item id and per character (`rec.locked`). The shortcut's saved name is `keep`, because `keys.lock` is an old one that's cleared at every login. Locked items are left out of Vendor, Auction House and Mail to Alt in `Logic.Categorize` and `ns.MailWho`. At a vendor a cover sits over each one, because dBag can't stop Blizzard's own right-click selling
  - **Who's got it?** (Elsewhere.lua; called Found elsewhere until Dave renamed it, 30 December): opens beside the bags with every search of 2 letters or more, and stays open, saying so when nothing matches (it used to hide, and Dave found it came and went while typing, 28 December). It reads the saved bags only. If Send to alts is open where it would go, it opens beside that instead (`Logic.FreeSpot`), clear of the bags when there's room (Dave, 30 December). Windows must be hidden before their `OnHide` is set: a new frame counts as shown, so `Hide()` runs it. That made the first search of a session close itself
  - **Post to me** (Requests.lua): the request is saved on the character who has the item (`rec.requests`), and `Logic.ApplyRequests` turns it into ordinary Mail to Alt marks when you log on to them. Taking a stack off ends the request
  - **View buttons** (Dave's OK on the picture, 28 December): Categories, One Bag, By Bag, Bags, Bank and the character picker are straps like the title-bar buttons on painted themes (`dCore.Choices` and `dCore.Picker`). The chosen one is lit with a gold edge. The Blizzard theme keeps the old strip
  - **How many** (Requests.lua, Dave's ask, 28 December): the envelope opens the amount under the row, the tick asks and the X backs out. Nothing's asked for before the tick; afterwards the row says "Asked for 5" and its X takes it back (Dave's pick B from the picture, 30 December: a gold tick that cancelled made no sense and stood out). The X and tick are each theme's own `Close` and `Done` symbols from dCore; it has no tick for Blizzard's theme, so that one's `Media/Tick.tga`. The request keeps `want` (nil = all) and its marks keep `n`. Mail.lua splits the stack into a free ordinary bag slot when you press Send now. `C_Container.SplitContainerItem` from an addon isn't confirmed on Forever yet
  - **Search button** (`dCore.SearchButton`, set up by `BuildSearch` in Core.lua, Dave's OK on the picture, 28 December): search is a button left of the envelope that opens into a bar in the same row, so the search row is gone and the items start higher (`Logic.ArtTopRow`; the Orc and Zandalari full frames start a little lower, clear of their corners). Escape, the magnifying glass, its X, or a click elsewhere while it's empty closes it. `Logic.SearchBar` decides what it covers in a narrow window. Each theme's symbol is in dCore's `Media/Search`, drawn by `tools/search_icons.py`. The narrowest full-frame windows are 20 to 30 wider, for the extra button
- **Update notes (branch `shared-whats-new`; Dave passed it in game, 30 December; not released):** they open in dCore's What's New window, one for every addon. dBag keeps its notes, its welcome lines and `dbagDB.seenVersion` (`WhatsNew.lua`). `dCore.Needs` stays at 0.5.0, which has no such window: there it's one line in chat, dBag's own `showNotes` tick, and no "What's new" button. **dCore must be released with the window before a dBag that uses it.** `OLD_DCORE=1 busted` runs every test with 0.5.0 as released (`tests/fixtures/dcore-0.5.0`)
- **Feedback page (branch `shared-feedback`, on top of `shared-whats-new`, 30 December, tested outside the game only, not released):** dBag adds its settings and log to the report on dCore's page (`dCore.AddReport`), and `/dbag report` and Settings open that page. With dCore 0.5.0 they open dBag's own window
- **Close buttons (branch `own-close-button`, on top of `shared-feedback`, 30 December, tested outside the game only):** Dave found the close button missing on Blizzard's theme. `ns.DressWindow` no longer uses the game's `UIPanelCloseButton`: it's `dCore.CloseButton`, or the same made from `dCore.IconButton` with dCore 0.5.0. It was the bag window Dave meant ("its missing from dbag"): on Blizzard's theme that used the X of the game's own frame, which is now hidden, with dBag's red X in its place. Why the game's went missing isn't known; EllesmereUI's Blizzard skin is the guess. Dave passed that on 31 December and asked for two changes, made on the same branch and tested outside the game only: on Blizzard's theme the X is the last button in the row, after the cog (`Logic.PlainTop` counts it), and in the title bar's corner only when the window's too narrow for the row; and the X on Settings, What's New and the report window is the same size on screen as the bag window's, and at first followed Window scale. Dave then settled it (31 December): "if we're not resizing the window then dont adjust anything on those pages", so that X is a fixed 22 and only the bag window's follows Window scale
- **1.8.0 (31 December 2026):** the shared What's New window, the Feedback report and dBag's own close buttons, with the notes Dave approved that day. `dCore.Needs` stays at 0.5.0: with an older dCore than 0.6.0 dBag falls back to a chat line and its own report window
- **Tooltips (Dave's standing rule, 1 January 2027):** one short line, only what's necessary, for existing and new tooltips. Keep anything the player would lose out by not knowing (own gold, what gets sold). 48 were shortened on branch `auto-repair`; the before-and-after list is in `/mnt/project-files/dbag-auto-repair/tooltips-before-after.md`.
- **Auto-repair (built 1 January 2027 on branch `auto-repair`, not released; Dave said yes to the mock-up and chose the page name "Vendors"):** a tick at the top of the Vendors page (was "Selling and locking"; its id is still `Vendor`), in a box now titled "At a vendor". `autoRepair` starts off for everyone, as it spends gold, and "Reset this page" unticks it. At a vendor dBag sells first (Auto-sell), waits 0.5s for the gold, then `ns.AutoRepair` (Selling.lua) reads `GetRepairAllCost` and calls `RepairAllItems()` with the player's own gold, never the guild's; then the ammo restock. Chat says what it cost; if gold is short nothing is repaired and chat says so (`Logic.RepairPlan`); nothing damaged, nothing said, which also covers another addon having repaired first. Neither game function is confirmed by dBag on Forever yet (EllesmereUI on Dave's PC repairs with them), so the stand-in has them only when a test asks and dBag copes without. With dCore 0.5.0 or 0.6.0 the old Selling page is untouched, so the tick isn't there. No version change and no update notes yet.
- **Settings pages as boxes of rows (1.9.0; Dave passed it in game on 31 December and approved its notes that day):** `SettingsBoxes.lua` has the eight pages for a dCore with `kit.Box` (dCore branch `settings-layout-b`): General, Bag window, Item labels, Categories, Selling and locking, Mail and alts, Click shortcuts, Ammo, with the old page ids so the window reopens where it was. With dCore 0.5.0 or 0.6.0 `Settings.lua` builds 1.8.0's pages, which must stay exactly as they are (lead chat) until that path is dropped. Both share the category list and locked list (`CategoryList`, `LockList`) and the tooltips. New settings: a tick each for opening the bags at vendors, the Auction House and mailboxes (`openAtAH` and `openAtMail` stay unsaved and follow `openAtVendor` until one of the three is changed: `Logic.OpensAt`), the bank (`openAtBank`: always on while dBag shows the bank, else it opens the bags beside Blizzard's bank window), and a coin on what Auto-sell will sell (`junkCoin`, on; `Logic.ShowsCoin`). "Reset this page" is `Logic.ResetPage`; Categories has none. The three big resets ask through `dCore.Ask`. What's New, its tick and the report button aren't on these pages: dCore's Help tab has them. `tests/dCore*.lua` are now that dCore branch (34439d6); 0.6.0 as released is in `tests/fixtures/dcore-0.6.0` (`OLD_DCORE=0.6.0 busted`). Pictures of the real pages: the tools in `/mnt/project-files/dbag-settings-pages/tools` (`mid2.lua`)
- **In progress:** collapsible sections, and the shrinking squares fix. Phase: **Concept**, not started
- **Shared look (branch `dcore-dependency`):** dBag needs the dCore addon, 0.5.0 or later. From dCore: themes, fonts, painted buttons, symbols, scroll bars, Settings backgrounds, crests and the Minimalist frame's pictures (290 files, 61 MB, which were exact copies). Still dBag's own: the full frames, mail pouches, bag and mail backgrounds, and its full frame code. All the button code is dCore's too, since Dave asked for every addon to share it (28 December): `dCore.ButtonFace`, `IconButton`, `Choices`, `Picker`, `Amount` and `SearchButton`. Change a button there, never here. The settings window and the theme, frame design and font are dCore's, shared by every addon (28 December): Settings.lua only has dBag's own pages, and `dress` there draws the Full frame. `Logic.ArtTabsRow` works out how high its tabs can go on each theme. Old picks are handed to dCore at login (Inventory.lua) and left in place. Not tried in game yet, so not on main
- **Version check (branch `dcore-version-check`, on top of `settings-on-dcore`, 29 December):** `Init.lua` asks `dCore.Needs("dBag", "0.5.0")` first. If dCore is older, `ns.off` is set, every other file stops at its first line, saved settings stay as they are, and dCore tells the player in chat. Raise that number whenever dBag uses something newer from dCore, and start every new file with `if ns.off then return end` (`tests/version_spec.lua` checks). A dCore from before the check existed was never public. Checked in game by Dave on 29 December with a build asking for dCore 99.0.0
- **Before releasing 1.7.0:** The version and Dave's approved notes are in (29 December), on branch `dcore-version-check` only. If it goes out in January, change the date in `WhatsNew.lua`. dCore 0.5.0 must be approved and downloadable on CurseForge first (its page gave a 404 on 29 December). `.pkgmeta` names it as a required dependency, by its page's name `dcore-forever`: check that name against the live page. The update notes must say dCore is needed, and that WoW needs a full restart
- **Settings from 1.6.1** carry over: tested with a file 1.6.1 saved in game (`tests/fixtures/settings-1.6.1.lua`, names made up). `GetRealmName()` gives an empty name on Forever, so characters are saved as `Name-#Player-...`

## Collapsible sections: agreed with Dave, 22 December
- Empty sections fold to their heading by themselves, and open when an item lands in them.
- Clicking a heading folds or opens any section. One that Dave folds himself stays shut.
- Items can still be dropped on a folded heading.
- Folded sections are remembered after logging out.
- Plain Blizzard look for the concept, no theme styling.

Still to agree with Dave:
- The smallest size item squares may shrink to.
- Whether the window should scroll when it's too tall, and how the scroll bar looks.
- How folding works with Hide empty sections. That setting is on by default and removes empty sections completely, so players wouldn't see them fold.

## Known bugs
**Item squares shrink when Window scale reaches 100%** (Major, found 22 December in 1.3.0)
- **Steps:** turn off Hide empty sections with several sections empty, press Auto-size, set Slot size to 37, then raise Window scale to 100%.
- **What happens:** the squares grow at each step, then shrink at 100%.
- **Cause (from the code, and it fits what Dave saw):** two features fight. `Logic.RecommendWindow` (Auto-size) had saved 28px slots at 75%. At 100% the window is too tall for the screen, so `Logic.FitSlots` (then `FitStep`) shrinks the slots, down to 24px.
- An empty section still takes a heading and a full row, about 67px at the default size.
- **Suspected, not seen in game:** when the sidebar is what makes the window too tall, shrinking the slots can't help, but `FitSlots` does it anyway.
- **Workaround, confirmed by Dave:** turn on Hide empty sections, then set 37px and 100%.

## Running the checks
`./run-tests.sh` runs luacheck and busted (setup is in `README.md`). GitHub runs them on every push.

- `Logic.lua` makes no game calls, so put new decisions there and test them.
- `tests/forever.lua` stands in for the game. It only holds functions confirmed to exist in Forever. Add one only after it's been seen working in game.
- Layout, clicks, the bank and frame layering need checking in game.
- `/dbag report` gives a report to copy, with version, settings and recent log. Reports are posted in public: keep character names out of anything logged or listed (`Diagnostics.lua` also takes out every name dBag knows).

## Quirks
- Never give an edit box its own `GetFontObject()`: it copies itself without end and WoW closes with STACK_OVERFLOW. Use `ns.UseBoxFont`. `tests/fonts_spec.lua` checks for it.
- WoW saves crash reports in its `Errors` folder. They include the Lua stack, so read them first.
- dBag needs the dCore addon (`## Dependencies` in the .toc). `tests/dCore.lua` and `tests/dCore-media.txt` are for the tests only; change dCore in its own repo, never here, then run `tools/update-dcore.sh ../dcore`.
- Replacing a shared picture in dCore changes it in dBag too. dCore's `make-slim.py` and `make-borders.py` copied from dBag's `Mini...` files, which are now only in dCore: use dBag 1.6.0 or earlier if they're ever needed again.
- Sending mail: we used to think addons can't send in Forever. Other addons report that they can, if the letter is given about 0.3s to settle before `SendMail` and about 1s passes before the next. 1.6.0 does that, and falls back to the player pressing Send. Dave confirmed it in game on 23 December.
- `UnitName("player")` gives the first name and then the surname. Mail needs both. dBag saves the surname at login (`rec.surname`); nil means not seen since 1.6.0.
- Marked stacks (mail, vendor, auction) are saved per character in `rec.marks`; read them with `ns.Marks()`.
- Item buttons are protected, so picking items for alts puts dBag's own covers on top and never changes the buttons.
- Lua allows a function at most 60 outside variables. The redraw in `Core.lua` is split up because of this.
- Bag buttons are protected, so the window can't be freely changed in combat.
- Blizzard's item buttons keep a fixed frame level, so dBag sets it itself or clicks go to the wrong thing.
- Settings are shared by every character, so anything a class, level or weapon can't use has to be checked where it's used, not only hidden in Settings.
- The game counts mining picks, skinning knives and blacksmith hammers as weapons (`Logic.PROF_TOOLS`).
- Librams, idols, totems, bows, guns and wands are all worn in slot 18.
- All three views share the same columns and slot size. The columns are the slots of the character's biggest bag (`Logic.WidestBag`), at the bank and for other characters too (Dave, 29 December). There's no setting: a narrow screen gets fewer (`Logic.FitColumns`), a short one gets smaller slots, and players can lower the scale. `dbagDB.columns` is only kept for going back to 1.6.1.
- The width of the tabs row follows the character's name, so long names can change the layout.
- `SendMail`, `GetSendMailPrice`, `SetSendMailMoney`, `SetSendMailCOD`, `HasSendMailItem`, `GetMerchantItemID`, `C_Item.GetItemFamily`, `C_Item.DoesItemExistByID`, `MenuUtil` and `UnitGUID` aren't confirmed in Forever. dBag must work without them.

## Past bugs to recheck
**Window and layout**
- [ ] WoW loads with dBag on, with each font chosen (the search box once crashed the game at login)
- [ ] The window draws on every painted theme (a calculation error once stopped it drawing)
- [ ] No endless loop on any theme, with short and long character names (Horde and Alliance did this)
- [ ] Picking up an item doesn't make the window jump or bring back every empty section
- [ ] In a narrow window the open search bar takes the character picker's place, and the picker comes back when it closes
- [ ] Auto-size gives the same answer when pressed twice, and in every view
- [ ] Buttons change with the theme straight away, and turn red again on the Blizzard theme
- [ ] The panel reaches the frame on every side, with no gap showing the world behind (Druid)

**Settings**
- [ ] The mouse wheel over a slider changes nothing (it could change what Auto-sell sells)
- [ ] Settings reopen on the same page after switching between a class with the Ammo page and one without
- [ ] A half-typed Mail to Alt name isn't saved by clicking away

- [ ] Undo on the Window page brings back the size from before Auto-size or Reset
- [ ] The Font list shows each font in its own lettering, and other dropdowns keep the normal one afterwards

**Items**
- [ ] Auto-sell empties a Vendor section of more than 12 items, and stops if the vendor window closes
- [ ] A split stack dropped in Categories stays split
- [ ] A stack dragged out of Mail to Alt, Vendor or Auction House moves out
- [ ] Items already in Mail to Alt stay there when you start picking again
- [ ] With a specific arrow or bullet picked, a class, level or weapon that can't use it buys none
- [ ] The gear Selling rules leave mining picks, skinning knives and blacksmith hammers alone
- [ ] Upgrade arrows: bows, guns and wands against the ranged slot, one-handers never against a shield, off-hand items against a two-hander
- [ ] Librams, idols and totems are in Equipment, with an item level
- [ ] /reload in a fight, let it end, then open the bags in the next fight: every item shows
- [ ] Marking one stack for mail, vendor or auction doesn't mark every stack of that item

- [ ] A locked item can't be sold by right-clicking it in dBag at a vendor, and Ctrl+right-click never sells, uses or attaches anything

**Opening, characters and mail**
- [ ] Blizzard's backpack button opens dBag every time
- [ ] The bank doesn't jump around
- [ ] Each character keeps its own theme when switching
- [ ] Two characters with the same name don't overwrite each other
- [ ] Send now posts to the right alt, when several share a first name
- [ ] The mailbox window shrinks and grows from its top edge, and stays where it was dragged
- [ ] The Send to alts window opens beside the bags on whichever side has room
- [ ] Send now works with an unsent letter already open
- [ ] Marks survive logging in on another character and back
- [ ] Asking for part of a stack posts exactly that many, and the rest stays in the bags
- [ ] A stack taken off a Post to me request isn't picked again, after a sort, a /reload or logging back in

## Decisions
- Feedback comes through CurseForge comments only. The in-game links were removed on 3 December.
- `/dbag` opens settings and `/dbag bags` opens the bags.
- On painted themes, the buttons (search is one) and tabs stay in the same place on every theme. The Blizzard theme has the buttons at the end of the tabs row too, with only the X left in its corner (Dave, 29 December). The row starts beside the round bag picture, close under the title bar, so there's little empty space (Dave's pick A from the picture, 29 December). A narrower window puts the tabs under the picture, then the buttons back in the title bar (`Logic.PlainTop`), so nobody's window grows.
- Names are centred on their plates, and heads rest on top of the plate.
- With the sidebar showing, items are dropped on its category names to reach hidden sections.

- Selling runs in batches of 12 with a pause until Vendor is empty: grey junk first, gear last, because Buyback keeps 12.
- Settings pages: General first. Theme and font are on dCore's shared page. Blizzard's Options page is only a button.

## Releasing
1. Bump `## Version` in `dbag.toc`.
2. Add that version to `CHANGELOG.md` and `WhatsNew.lua` (in-game notes). Dave approves the wording before every upload. Style (Dave, 24 December): a `### version` heading, one line saying which game version it is for, then bullets as **Topic:** what it does, and **Fix.** what is right now. New things first, fixes last.
3. Merge to `main`, and wait a few seconds before the next step, or the release can start on the old code.
4. After Dave says yes to the upload, run **Release to CurseForge** in GitHub Actions with the same version. Pushing any tag also starts an upload.
5. Once it's live, refresh the CurseForge overview's wording and pictures if the look or a feature changed. Show Dave first.

`.pkgmeta` lists the files left out of the download, including this one.

## Asking an alt for gold (branch ask-for-gold, January 2027, not released)
- Dave chose it inside "Who's got it?" (card, 2 Jan 2027). Click your gold in the bags' footer, or search "gold": a Gold entry heads the list with each other character's gold, and the same envelope, amount (whole gold), tick and X as items.
- The request is saved on the holder's record, apart from item requests: `rec.goldRequests[asker's key] = { who, want (copper), at }`. Item requests are dropped when no items match, so gold can't share that table.
- On the holder: the strip and the chat line say who wants how much; at a mailbox their pouch in Send to alts has Send now even with no items. The gold goes on the first letter (or one of its own) with `SetSendMailMoney`, never more than asked and never more than the character has after postage. What couldn't be paid stays asked for.
- If dBag can't send, the gold is put in Blizzard's own boxes (`MoneyInputFrame_SetCopper(SendMailMoney, ...)`), because Blizzard's Send reads them.
- Not yet seen in game: `SetSendMailMoney` working (it exists: Dave's /dump, 1 Jan 2027), and the money boxes. The stand-in only has them when a test asks (`opts.sendMoney`, `opts.moneyBoxes`).
- Never twice: the gold is noted on the request (`r.out = { n, had, low, at }`) before the letter goes, and counted as sent only when this character's gold has dropped by it (`low` follows PLAYER_MONEY, so gold picked up afterwards doesn't hide it). A missed answer (mailbox closed, stray error, no answer) leaves it noted: it isn't offered again for 3 seconds, and pressing Send now again settles it first. MAIL_FAILED puts it straight back. Logging in with one still noted and no drop in gold ends the request, as there's no telling.
