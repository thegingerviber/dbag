-- dbag's decision-making, kept apart from anything that draws or talks to
-- the game, so it can be tested outside WoW (see tests/ and README.md).
--
--   * which section an item belongs in
--   * what a search matches
--   * the moves the category sort makes (stack merges, then placing items)
--   * settings defaults and upgrades from older versions
--
-- Nothing in here calls the WoW API. Whatever game information a function
-- needs is passed in, so the tests can pass in their own.

local _, ns = ...
if ns.off then return end -- dCore is too old: see Init.lua
local Logic = {}
ns.Logic = Logic

----------------------------------------------------------------------
-- Lookup tables
----------------------------------------------------------------------

-- WoW Forever's camping items (campfire kits, tents, crafting stations...),
-- the same list EllesmereUIBags uses, plus the Cozy Sleeping Bag
Logic.CAMP_IDS = {}
for _, id in ipairs({ 279956, 279970, 279990, 279944, 279988, 279955, 279976, 279985, 279987, 279950,
    279949, 279989, 279962, 279964, 279947, 279978, 279941, 279945, 279960, 279948, 279952, 279979,
    279969, 279938, 279973, 279943, 279959, 279981, 279961, 279957, 279974, 279982, 279968, 279940,
    279951, 279967, 279965, 279966, 211527 }) do Logic.CAMP_IDS[id] = true end

-- Profession tools (not recipes, which are found by item class)
Logic.PROF_TOOLS = { [7005] = true, [2901] = true, [5956] = true, [6219] = true, [6256] = true, [6365] = true,
    [6366] = true, [6367] = true, [12225] = true, [19022] = true, [4471] = true, [6218] = true }

-- Where each kind of gear is worn (inventory slot numbers)
Logic.EQUIP_SLOTS = {
    INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 },
    INVTYPE_WEAPON = { 16, 17 }, INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 },
    INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 },
    INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 },
    INVTYPE_RELIC = { 18 }, -- librams, idols and totems
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_BODY = { 4 },
    INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 },
    INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 }, INVTYPE_CLOAK = { 15 },
}

-- When each class learns to hold a weapon in each hand, for telling whether an
-- empty off hand is waiting for one. Anyone already holding two weapons
-- clearly can, whatever this says.
Logic.DUAL_WIELD = { ROGUE = 10, WARRIOR = 20, HUNTER = 20 }
local ONE_HAND_OFF = { INVTYPE_WEAPON = true, INVTYPE_WEAPONOFFHAND = true }

-- The item level a new item has to beat: the lowest of what you're wearing
-- where it would go (0 for an empty slot), or nil if it isn't worn anywhere.
--   worn(slot): the item level and equipLoc of what's in that slot, or nil
--   class, level: yours, e.g. "ROGUE", 24
-- Weapons go by what's in your hands. A two-hander fills both, so a one-hander,
-- shield or off-hand item has to beat that; and a shield, or an off hand
-- that can't hold a weapon, says nothing about a one-hander.
function Logic.WornLevel(equipLoc, worn, class, level)
    local slots = Logic.EQUIP_SLOTS[equipLoc]
    if not slots then return nil end
    local main, mainLoc = worn(16)
    if mainLoc == "INVTYPE_2HWEAPON" and (slots[1] == 17 or slots[2] == 17) then return main end
    local lowest
    for _, slot in ipairs(slots) do
        local lvl, loc = worn(slot)
        local counts = true
        if slot == 17 and equipLoc == "INVTYPE_WEAPON" then
            if lvl then counts = ONE_HAND_OFF[loc] or false
            else counts = (level or 1) >= (Logic.DUAL_WIELD[class] or math.huge) end
        end
        if counts and (not lowest or (lvl or 0) < lowest) then lowest = lvl or 0 end
    end
    return lowest
end

----------------------------------------------------------------------
-- Which section an item goes in
----------------------------------------------------------------------

-- info: the item in the slot (itemID, quality)
-- f:    facts about the item (classID, equipLoc)
-- ctx:  facts about the slot: quest (it's a quest item), inReagentBag, locked (you've locked the item)
function Logic.AutoCategory(info, f, ctx)
    ctx = ctx or {}
    if ctx.quest or f.classID == 12 then return "quest" end
    if f.classID == 6 then return "ammo" end                          -- Projectile
    if Logic.CAMP_IDS[info.itemID] then return "camp" end             -- WoW Forever camping
    if info.quality == 0 and not ctx.locked then return "vendor" end  -- grey junk only
    if ctx.inReagentBag or f.classID == 7 or f.classID == 5 then
        return "reagent"                                              -- in the Reagent Bag, or a crafting material
    end
    if f.classID == 9 or f.classID == 19 or Logic.PROF_TOOLS[info.itemID] then return "prof" end
    if f.equipLoc and Logic.EQUIP_SLOTS[f.equipLoc] then return "equip" end
    if f.classID == 0 then return "cons" end
    -- Auction House (and Mail) are never filled automatically: only items
    -- you put there (drag onto it, its + slot, or Ctrl+click) appear in it
    return "misc"
end

-- An item you've put in a section yourself stays there, as long as that
-- section still exists; otherwise the automatic rules decide
-- When an item is dragged to another category (or back to automatic), the
-- one-stack mark on the slot it came from must go, or the mark would keep
-- that stack in Mail to Alt / Vendor / Auction House. pickup: { bag, slot }.
function Logic.ClearStackMark(slotAssign, pickup, itemID)
    if not (slotAssign and pickup) then return false end
    local key = pickup[1] .. ":" .. pickup[2]
    local mark = slotAssign[key]
    if mark and mark.id == itemID then slotAssign[key] = nil; return true end
    return false
end

-- Sections that take one stack at a time rather than every stack of an item
-- (you auction, mail or sell one stack and keep the rest)
Logic.PER_STACK = { ah = true, mail = true, vendor = true }

function Logic.Categorize(info, f, ctx, assign, sectionExists)
    local cat, locked = assign and assign[info.itemID], ctx and ctx.locked
    -- a locked item never sits in Auction House, Mail to Alt or Vendor
    if cat and sectionExists(cat) and not (locked and Logic.PER_STACK[cat]) then return cat end
    if ctx and not locked and ctx.vendorRule and Logic.VendorByRule(info, f, ctx.vendorRule) then return "vendor" end
    return Logic.AutoCategory(info, f, ctx)
end

-- Gear for the Selling rule: weapons and armour you'd wear. Not bags,
-- quivers, ammo, shirts, tabards, fishing poles or odd ones such as mining picks.
local NOT_GEAR = { INVTYPE_BAG = true, INVTYPE_QUIVER = true, INVTYPE_AMMO = true, INVTYPE_BODY = true,
    INVTYPE_TABARD = true, INVTYPE_NON_EQUIP = true, INVTYPE_NON_EQUIP_IGNORE = true, [""] = true }
function Logic.IsGear(f)
    if not f or not f.equipLoc or NOT_GEAR[f.equipLoc] then return false end
    if f.classID == 2 then return f.subclassID ~= 20 and f.subclassID ~= 14 end -- 20: fishing pole, 14: miscellaneous (tools)
    return f.classID == 4
end

-- The Selling rule: gear at or below a quality, or below an item level, goes
-- to Vendor. rule = { quality = 0..4 or -1 (off), ilvl = number (0 = off) }.
-- Only gear that sells for something.
function Logic.VendorByRule(info, f, rule)
    if not Logic.IsGear(f) or (f.sell or 0) <= 0 then return false end
    if Logic.PROF_TOOLS[info.itemID] then return false end -- a mining pick or skinning knife is a weapon to the game
    local q = info.quality or 1
    if rule.quality and rule.quality >= 0 and q <= rule.quality then return true end
    if rule.ilvl and rule.ilvl > 0 and f.ilvl and f.ilvl < rule.ilvl then return true end
    return false
end

-- The order to sell in: grey junk, then everything else, then gear from the
-- lowest quality up. Buyback only keeps the last 12 sales, so what you'd most
-- want back is sold last. list: { bag, slot, itemID, quality = n, gear = bool }
function Logic.SellOrder(list)
    local out = {}
    for i, e in ipairs(list) do
        local q = e.quality or 1
        out[i] = { e = e, i = i, rank = q == 0 and 0 or (e.gear and 1 + q or 1) }
    end
    table.sort(out, function(a, b)
        if a.rank ~= b.rank then return a.rank < b.rank end
        return a.i < b.i -- otherwise as they were
    end)
    for i, o in ipairs(out) do out[i] = o.e end
    return out
end

-- "Worn Sword, Old Boots and 4 more": as many names as fit on a line
function Logic.NamesLine(names, room)
    local line, used = "", 0
    for i, name in ipairs(names) do
        if i > 1 and (i > 3 or #line + #name + 2 > (room or 50)) then break end
        line, used = (i > 1 and line .. ", " or "") .. name, i
    end
    return line, #names - used
end

-- What to say about the size the bags are really drawn at, when the window
-- wouldn't fit the screen as it should be (wanted: as many columns as the
-- biggest bag has slots): "slots", "columns", "both" or nil
function Logic.FitNote(cols, size, wanted, chosenSize)
    if cols ~= wanted and size ~= chosenSize then return "both" end
    return (size ~= chosenSize and "slots") or (cols ~= wanted and "columns") or nil
end

-- Category order: the order you set, then any category it doesn't mention
-- (a new one in an update) in its usual place at the end. Unknown ids drop out.
function Logic.CategoryOrder(defaults, saved)
    local known, used, out = {}, {}, {}
    for _, id in ipairs(defaults) do known[id] = true end
    for _, id in ipairs(saved or {}) do
        if known[id] and not used[id] then out[#out + 1] = id; used[id] = true end
    end
    for _, id in ipairs(defaults) do
        if not used[id] then out[#out + 1] = id end
    end
    return out
end

-- A name you typed for a category: trimmed and kept short; blank means
-- "use the usual name"
function Logic.CategoryName(text)
    local name = (text or ""):match("^%s*(.-)%s*$")
    if name == "" then return nil end
    return name:sub(1, 24)
end

----------------------------------------------------------------------
-- Search
----------------------------------------------------------------------
-- Every word must match. Besides item names it understands boe, soulbound
-- (bound, bop), upgrade, quality names (junk, grey, common, uncommon/green,
-- rare/blue, epic/purple), section names (gear, ammo, reagents, quest,
-- vendor...) and item level: ilvl>30, ilvl<20, ilvl=25

Logic.QUALITY_WORDS = { poor = 0, junk = 0, grey = 0, gray = 0, common = 1, white = 1, uncommon = 2,
    green = 2, rare = 3, blue = 3, epic = 4, purple = 4, legendary = 5, orange = 5 }
Logic.SECTION_WORDS = { gear = "equip", equipment = "equip", consumables = "cons", consumable = "cons", use = "cons",
    camp = "camp", camping = "camp", ammo = "ammo", quest = "quest", reagents = "reagent", reagent = "reagent",
    auction = "ah", ah = "ah", mail = "mail", professions = "prof", profession = "prof", prof = "prof",
    misc = "misc", miscellaneous = "misc", vendor = "vendor", pinned = "pinned", pin = "pinned" }

-- "Green  BoE" -> { "green", "boe" }
function Logic.SplitWords(text, into)
    local words = into or {}
    for k in pairs(words) do words[k] = nil end
    for word in (text or ""):lower():gmatch("%S+") do words[#words + 1] = word end
    return words
end

-- e: { info = slot info, f = item facts, cat = section }
-- wornLevel(equipLoc): item level of what you're wearing there, or nil
function Logic.WordMatches(word, e, wornLevel)
    local info, f = e.info, e.f
    local q = Logic.QUALITY_WORDS[word]
    if q then return (info.quality or 1) == q end
    if word == "boe" then return f.bindType == 2 and not info.isBound end
    if word == "soulbound" or word == "bound" or word == "bop" then return info.isBound and true or false end
    if word == "upgrade" then
        local worn = f.ilvl and f.equipLoc and Logic.EQUIP_SLOTS[f.equipLoc] and wornLevel and wornLevel(f.equipLoc)
        return worn and f.ilvl > worn or false
    end
    local sec = Logic.SECTION_WORDS[word]
    if sec then return e.cat == sec end
    local op, num = word:match("^ilvl([<>=])(%d+)$")
    if op then
        local lvl, n = f.ilvl or 0, tonumber(num)
        return (op == ">" and lvl > n) or (op == "<" and lvl < n) or (op == "=" and lvl == n)
    end
    local name = info.hyperlink and info.hyperlink:match("%[(.-)%]") or ""
    return name:lower():find(word, 1, true) ~= nil
end

-- filter: a section id chosen in the sidebar, or nil for All items
function Logic.Matches(e, words, filter, wornLevel)
    if filter and e.cat ~= filter then return false end
    for _, word in ipairs(words) do
        if not Logic.WordMatches(word, e, wornLevel) then return false end
    end
    return true
end

----------------------------------------------------------------------
-- Sort planning
----------------------------------------------------------------------
-- slots are { bag, slot } pairs in bag order. Each plan is a list of moves,
-- { from, to }, worked out on a model of the bags so every move is known
-- before any is made.

-- Combines partial stacks of the same item.
-- getInfo(slot) -> { itemID, stackCount } or nil; maxStack(itemID) -> number
function Logic.PlanMerges(slots, getInfo, maxStack)
    local byItem, steps = {}, {}
    for _, s in ipairs(slots) do
        local info = getInfo(s)
        if info and info.itemID then
            local max = maxStack(info.itemID) or 1
            if max > 1 and (info.stackCount or 1) < max then
                byItem[info.itemID] = byItem[info.itemID] or { max = max }
                table.insert(byItem[info.itemID], { slot = s, count = info.stackCount or 1 })
            end
        end
    end
    for _, stacks in pairs(byItem) do
        if #stacks > 1 then
            table.sort(stacks, function(a, b) return a.count > b.count end)
            local t = 1
            for i = 2, #stacks do
                local src = stacks[i]
                while src.count > 0 and t < i do
                    local dst = stacks[t]
                    local room = stacks.max - dst.count
                    if room <= 0 then
                        t = t + 1
                    else
                        steps[#steps + 1] = { src.slot, dst.slot }
                        local moved = math.min(room, src.count)
                        dst.count, src.count = dst.count + moved, src.count - moved
                        if src.count > 0 then t = t + 1 end
                    end
                end
            end
        end
    end
    return steps
end

-- The order items end up in: section, then item type, best quality, name,
-- and full stacks before partial ones
function Logic.SortBefore(a, b)
    if a.rank ~= b.rank then return a.rank < b.rank end
    if a.class ~= b.class then return a.class < b.class end
    if a.sub ~= b.sub then return a.sub < b.sub end
    if a.q ~= b.q then return a.q > b.q end
    if a.name ~= b.name then return a.name < b.name end
    return a.count > b.count
end

-- Moves items into that order, packed from the first slot (so empty slots
-- end up at the end). keyOf(slot) -> sort key (see SortBefore) or nil if empty
function Logic.PlanSort(slots, keyOf)
    local model, pos, items = {}, {}, {}
    for i, s in ipairs(slots) do
        local k = keyOf(s)
        model[i] = k
        if k then pos[k] = i; items[#items + 1] = k end
    end
    table.sort(items, Logic.SortBefore)
    local steps = {}
    for i, k in ipairs(items) do
        local j = pos[k]
        if j ~= i then
            steps[#steps + 1] = { slots[j], slots[i] }
            local other = model[i]
            model[i], model[j] = k, other
            pos[k] = i
            if other then pos[other] = j end
        end
    end
    return steps
end

----------------------------------------------------------------------
-- Item shortcuts: which click does what
----------------------------------------------------------------------
-- The clicks on offer. Shift+click and Shift+right-click are left alone:
-- the game uses them to link items, split stacks and open socketing.
-- (Shift+Alt+click was dropped in v0.27; a saved choice of it falls back
-- to the default below.)
Logic.CLICKS = {
    { id = "ctrl",      text = "Ctrl+click",        button = "LeftButton",  ctrl = true },
    { id = "alt",       text = "Alt+click",         button = "LeftButton",  alt = true },
    { id = "ctrlalt",   text = "Ctrl+Alt+click",    button = "LeftButton",  ctrl = true, alt = true },
    { id = "ctrlright", text = "Ctrl+right-click",  button = "RightButton", ctrl = true },
    { id = "altright",  text = "Alt+right-click",   button = "RightButton", alt = true },
    { id = "off",       text = "Off" },
}
Logic.CLICK_BY_ID = {}
for _, c in ipairs(Logic.CLICKS) do Logic.CLICK_BY_ID[c.id] = c end

-- The shortcut actions, in the order they're shown, and their defaults
-- ("keep" locks an item. "lock" was an older shortcut, cleared when settings load.)
Logic.SHORTCUTS = { "ah", "vendor", "mail", "keep" }
Logic.SHORTCUT_DEFAULTS = { ah = "ctrl", vendor = "alt", mail = "altright", keep = "ctrlright" }

-- Which action (if any) a click sets off. The modifiers must match exactly,
-- so Ctrl+Alt+click never also counts as Ctrl+click.
function Logic.ShortcutFor(keys, mouse, ctrl, alt, shift)
    for _, action in ipairs(Logic.SHORTCUTS) do
        local c = Logic.CLICK_BY_ID[keys[action] or "off"]
        if c and c.button and c.button == mouse and (c.ctrl or false) == (ctrl or false)
            and (c.alt or false) == (alt or false) and (c.shift or false) == (shift or false) then
            return action
        end
    end
end

-- Gives an action a click. Another action already on that click is turned
-- off (two actions can't share one); returns that action, if any.
function Logic.SetShortcut(keys, action, clickId)
    local bumped
    if clickId ~= "off" then
        for _, other in ipairs(Logic.SHORTCUTS) do
            if other ~= action and keys[other] == clickId then keys[other] = "off"; bumped = other end
        end
    end
    keys[action] = clickId
    return bumped
end

-- "Ctrl+click", or nil when the action is off
function Logic.ClickText(keys, action)
    local c = Logic.CLICK_BY_ID[keys[action] or "off"]
    return c and c.button and c.text or nil
end

----------------------------------------------------------------------
-- Viewing your bank and your other characters
----------------------------------------------------------------------

-- What the window shows for a choice of character and Bags/Bank:
-- "live" (the real bags, which you can use) or "saved" (a snapshot from the
-- last time that character had them open: view only)
function Logic.ViewKind(key, myKey, src, bankOpen)
    if key ~= myKey then return "saved" end
    if src == "bank" and not bankOpen then return "saved" end
    return "live"
end

-- Saved bags are kept small: an item is stored as its item string
-- ("item:2589:0:..."), not the whole coloured link, and a count only when
-- it's more than 1.
function Logic.ItemString(link)
    return link and (link:match("|H(item:[^|]+)|h") or link) or nil
end
function Logic.ItemIDOf(s)
    return s and tonumber(s:match("item:(%d+)")) or nil
end

-- One saved slot, in either the current form (an item string, with the count
-- in container.counts) or the older form (a table { l = link, c = count, ... })
function Logic.SavedSlot(container, slot)
    local it = container.items and container.items[slot]
    if not it then return nil end
    if type(it) == "table" then
        return Logic.ItemString(it.l), it.c or 1, it.b and true or false
    end
    return it, (container.counts and container.counts[slot]) or 1,
        (container.bound and container.bound[slot]) and true or false
end

-- How many of each item a list of saved bags holds: { [itemID] = count }
function Logic.CountsIn(containers, into)
    local t = into or {}
    for _, c in ipairs(containers or {}) do
        for slot in pairs(c.items or {}) do
            local s, n = Logic.SavedSlot(c, slot)
            local id = Logic.ItemIDOf(s)
            if id then t[id] = (t[id] or 0) + n end
        end
    end
    return t
end

-- Rebuilds a saved list of bags, reading again only the bags that changed.
-- old: the saved list (each bag carries its id); ids: the bags to save, in
-- order; dirty: { [bagID] = true } for bags that changed; read(bagID): reads
-- one bag (nil if it has no slots). Returns the new list and how many bags
-- were read.
function Logic.RefreshContainers(old, ids, dirty, read)
    local byID = {}
    for _, c in ipairs(old or {}) do if c.id then byID[c.id] = c end end
    local out, reads = {}, 0
    for _, id in ipairs(ids) do
        local c = byID[id]
        if dirty[id] or not c then
            c = read(id)
            reads = reads + 1
        end
        if c then out[#out + 1] = c end
    end
    return out, reads
end

-- The realm part of a character key ("Name-Realm"). WoW Forever can report
-- a blank realm, giving keys like "Name-", so a blank realm is "" (not nil).
function Logic.RealmOf(key)
    return key and key:match("^[^%-]*%-([^#]*)") or ""
end

-- A character's key in dBag's records. WoW Forever allows two characters
-- with the same name on one realm, so the game's own character id (GUID)
-- is added: "Name-Realm#Player-1-0A1B2C3D". Without a GUID: "Name-Realm".
function Logic.CharacterKey(name, realm, guid)
    local key = name .. "-" .. realm
    if guid and guid ~= "" then key = key .. "#" .. guid end
    return key
end

-- Records saved before 1.2.0 used "Name-Realm" only. The first character of
-- that name and class to log in takes the old record over; a same-named
-- character of another class leaves it for its owner. Returns true if moved.
function Logic.AdoptOldRecord(inv, newKey, oldKey, class)
    if newKey == oldKey or inv[newKey] or not inv[oldKey] then return false end
    local old = inv[oldKey]
    if old.class and old.class ~= class then return false end
    inv[newKey], inv[oldKey] = old, nil
    return true
end

-- Slots used and total in a snapshot (a list of bags, each { size, items })
function Logic.SnapshotCounts(bags)
    local used, total = 0, 0
    for _, b in ipairs(bags or {}) do
        total = total + (b.size or 0)
        for _ in pairs(b.items or {}) do used = used + 1 end
    end
    return used, total
end

-- "just now", "5 minutes ago", "2 hours ago", "3 days ago"
function Logic.Ago(seconds)
    if not seconds or seconds < 60 then return "just now" end
    local function n(v, one, many) return v == 1 and ("1 " .. one .. " ago") or (v .. " " .. many .. " ago") end
    if seconds < 3600 then return n(math.floor(seconds / 60), "minute", "minutes") end
    if seconds < 86400 then return n(math.floor(seconds / 3600), "hour", "hours") end
    return n(math.floor(seconds / 86400), "day", "days")
end

----------------------------------------------------------------------
-- Painted themes: keeping dbag's own parts clear of the artwork
----------------------------------------------------------------------
-- Positions here are in the window's units, from its top-left corner, with
-- y growing downwards. A rect is { left, top, right, bottom }.

local function Overlaps(a, b, gap)
    gap = gap or 0
    return a[1] < b[3] + gap and a[3] > b[1] - gap and a[2] < b[4] + gap and a[4] > b[2] - gap
end
Logic.Overlaps = Overlaps

-- Where an anchor point of the painted frame is (the frame reaches `o`
-- past each edge of a w x h window)
local function Anchor(point, w, h, o)
    local x = (point:find("LEFT") and -o) or (point:find("RIGHT") and w + o) or w / 2
    local y = (point:find("TOP") and -o) or (point:find("BOTTOM") and h + o) or h / 2
    return x, y
end

-- Every part of a painted frame: its four bars, its corner pieces (as far
-- as they reach in: Art.lua's `corners`, each one box { across, in } or a
-- list of boxes, e.g. a wide short one and a narrow tall one) and each ornament
-- The accents showing on a theme's top bar for a window w wide: the chosen
-- pair (set.accent), or none if it's off or either accent would come within
-- ACCENT_GAP of the title plate.
local ACCENT_GAP = 6
function Logic.ArtAccents(set, w)
    local pair = set.accents and set.accent and set.accents[set.accent]
    if not pair then return {} end
    local plateHalf = 0
    for _, orn in ipairs(set.ornaments) do
        if orn[1] == "Plate" then plateHalf = orn[6] / 2 end
    end
    local room = w / 2 + set.outset - plateHalf -- from the frame's edge to the plate
    for _, a in ipairs(pair) do
        if math.abs(a[8]) + a[6] / 2 + ACCENT_GAP > room then return {} end
    end
    -- dbag's top comes first (Dave, 17 Dec): no accents where they'd touch it
    -- (guarded: working out the top can ask for the accents again)
    local top
    if set._topK and not set._accentsBusy then
        set._accentsBusy = true
        local ok, t = pcall(Logic.ArtTopRow, set, w, set._topK)
        set._accentsBusy = nil
        if ok then top = t else error(t, 0) end
    end
    if top then
        local k = set._topK
        local keep = {
            { top.rowX, top.rowY - 11, top.rowX + k.rowW, top.rowY + 11 },                            -- tabs
            { w - top.closeOffset - k.buttonsW, top.buttonsY - 11, w - top.closeOffset, top.buttonsY + 11 }, -- buttons
            { k.PADDING, top.headerH, w - k.PADDING, top.headerH + 1 },                                 -- items start
        }
        for _, a in ipairs(pair) do
            local _, uw, uh, _, _, dw, point, x, y = unpack(a)
            local ax, ay = Anchor(point, w, 2000, set.outset)
            local cx, cy, hw, hh = ax + x, ay - y, dw / 2 + k.gap, dw * uh / uw / 2 + k.gap
            for _, r in ipairs(keep) do
                if cx - hw < r[3] and r[1] < cx + hw and cy - hh < r[4] and r[2] < cy + hh then return {} end
            end
        end
    end
    return pair
end

-- noAccents: leave the top-bar accents out
function Logic.ArtParts(set, w, h, noAccents)
    local D, o = set.scale, set.outset
    local il, ir, it, ib = set.inner[1] * D, set.inner[2] * D, set.inner[3] * D, set.inner[4] * D
    local parts = {
        { -o, -o, -o + il, h + o, name = "left bar" },
        { w + o - ir, -o, w + o, h + o, name = "right bar" },
        { -o, -o, w + o, -o + it, name = "top bar" },
        { -o, h + o - ib, w + o, h + o, name = "bottom bar" },
    }
    local names = { tl = "top-left corner", tr = "top-right corner", bl = "bottom-left corner", br = "bottom-right corner" }
    for _, id in ipairs({ "tl", "tr", "bl", "br" }) do
        local boxes = set.corners[id]
        if type(boxes[1]) ~= "table" then boxes = { boxes } end
        for _, b in ipairs(boxes) do
            local across, down = b[1] * D, b[2] * D
            local x0 = id:find("l", 2, true) and -o or w + o - across
            local y0 = id:sub(1, 1) == "t" and -o or h + o - down
            parts[#parts + 1] = { x0, y0, x0 + across, y0 + down, name = names[id] }
        end
    end
    local shown = {}
    for _, orn in ipairs(set.ornaments) do shown[#shown + 1] = orn end
    if not noAccents then
        for _, orn in ipairs(Logic.ArtAccents(set, w)) do shown[#shown + 1] = orn end
    end
    for _, orn in ipairs(shown) do
        local file, uw, uh, _, _, dw, point, x, y = unpack(orn)
        local ax, ay = Anchor(point, w, h, o)
        local cx, cy, hw, hh = ax + x, ay - y, dw / 2, dw * uh / uw / 2
        parts[#parts + 1] = { cx - hw, cy - hh, cx + hw, cy + hh, name = file }
    end
    return parts
end

local function Clear(rect, parts, gap)
    for _, p in ipairs(parts) do
        if Overlaps(rect, p, gap) then return false, p.name end
    end
    return true
end
Logic.ClearOfArt = Clear

-- The top of a painted theme's window, laid out the same on every theme so
-- nothing jumps about when you switch (Dave, 18 Dec): the view tabs, Bags/Bank
-- and character picker (k.rowW wide) on one line with the title-bar buttons
-- (search is one of them), and the items straight under it. The line sits the
-- same distance below the frame's top border, and the tabs and buttons the
-- same distance in from its left and right borders, on every theme, so a
-- frame with thin bars doesn't leave a gap. The title sits on the plate. Too
-- narrow for the line and dbag widens the window (Logic.ArtMinWidth).
-- Returns closeOffset, buttonsY (the line's centre, down from the top),
-- rowX, rowY (= buttonsY) and headerH (where the items and sidebar start: a
-- little lower on frames whose corners hang into them), or nil if it doesn't
-- fit at this width.
-- bottomBand: the room between the frame's bottom border and the items, for
-- the footer, the same on every theme (Logic.ArtLayout).
Logic.ART_TOP = { topGap = 54, leastGap = 34, borderGap = 54, bottomBand = 40 }
-- How far the line's centre is below the top border. Worked out once for each
-- theme, for a line right across the window, so resizing never moves it.
function Logic.ArtTopGap(set, k)
    local F = set.top or Logic.ART_TOP
    if not F.leastGap then return F.topGap end -- the slim frames: under their header strip
    if not set._topGap then
        local w = 1000
        local left = set.inner[1] * set.scale - set.outset + F.borderGap
        local right = w - (set.inner[2] * set.scale - set.outset + F.borderGap)
        local top = set.inner[3] * set.scale - set.outset
        local parts, y = Logic.ArtParts(set, w, 2000, true), F.leastGap
        while y < F.topGap and not Clear({ left, top + y - 11, right, top + y + 11 }, parts, k.gap) do y = y + 1 end
        set._topGap = y
    end
    return set._topGap
end
function Logic.ArtTopRow(set, w, k)
    set._topK = k
    local F, gap = set.top or Logic.ART_TOP, k.gap -- the slim frames keep their own distances
    local left = set.inner[1] * set.scale - set.outset   -- the frame's borders, in from the window's edges
    local right = set.inner[2] * set.scale - set.outset
    local top = set.inner[3] * set.scale - set.outset
    local rowX, off, by = left + F.borderGap, right + F.borderGap, top + Logic.ArtTopGap(set, k)
    if rowX + k.rowW + 8 + k.buttonsW + off > w then return nil end -- the line doesn't fit
    local headerH = by + 11 + 12
    local parts = Logic.ArtParts(set, w, 2000, true) -- accents give way (Logic.ArtAccents)
    if not Clear({ w - off - k.buttonsW, by - 11, w - off, by + 11 }, parts, gap) then return nil end
    if not Clear({ rowX, by - 11, rowX + k.rowW, by + 11 }, parts, gap) then return nil end
    local lowest = headerH + 40
    while not Clear({ k.PADDING, headerH, w - k.PADDING, headerH + 1 }, parts, gap) do -- items start clear
        headerH = headerH + 1
        if headerH > lowest then return nil end
    end
    return { closeOffset = off, buttonsY = by, rowX = rowX, rowY = by, headerH = headerH }
end

-- The top of a window in Blizzard's own frame, w wide. The tabs start beside
-- the round bag picture, close under the title bar, with the buttons at the far
-- end of their row, the X last (Dave, 31 December). Too narrow for that and
-- the tabs go under the picture instead; narrower still, and the buttons go to
-- the title bar as well, so the window never has to grow.
-- Returns rowX, rowY (the tabs' top left corner, down from the window's top),
-- headerH (where the items start) and room (the space between the tabs and the
-- buttons, or nil when the buttons are in the title bar).
Logic.CLOSE_W = 25 -- the X and the gap beside it, counted in k.buttonsW

-- The X on Settings, What's New and the report window: 22, like the bag window's
-- at 100%. Only the bag window's follows Window scale.
Logic.CLOSE_SIZE = 22
Logic.PLAIN_TOP = { rowX = 64, rowY = 32, headerH = 74 }
function Logic.PlainTop(w, k)
    local P = Logic.PLAIN_TOP
    local free = w - k.PADDING - k.rowW - k.buttonsW
    if free - P.rowX >= 8 then return P.rowX, P.rowY, P.headerH, free - P.rowX end
    local room = free - k.PADDING
    return k.PADDING, k.BORDER + k.TITLE_H + 12, k.HEADER_H, room >= 8 and room or nil
end

-- The search bar, opened from its button: it reaches left from the button's
-- right edge. room: the free space left of the button, or nil when nothing's
-- there; pickerW: the character picker beyond it. Too little room and it takes
-- the picker's place, and the envelope's as well if it'd still be too short to
-- type in. Returns its width, and whether it covers the picker and envelope.
Logic.SEARCH_BAR = { width = 172, least = 140, button = 22, letter = 39 }
function Logic.SearchBar(room, pickerW)
    local B = Logic.SEARCH_BAR
    if not room or room - 8 >= B.width - B.button then return B.width, false, false end
    local w = math.min(B.width, B.button + math.max(room, 0) + pickerW)
    if w >= B.least then return w, true, false end
    return math.min(B.width, w + B.letter), true, true
end

-- Where dbag's own parts go in a painted theme, so none of them touches the
-- artwork. k: the window's layout sizes (BORDER, TITLE_H, PADDING, HEADER_H,
-- SIDE_BOTTOM: how far up from the bottom the sidebar and items end) and the
-- room the parts need (buttonsW, footerLeftW, footerRightW, textH, gap). Returns nil and a reason if something can't fit.
--   closeOffset, buttonsY, rowX, rowY, headerH: the top of the window
--                (see Logic.ArtTopRow)
--   footerY:     the footer text's bottom, up from the window's bottom
--   footerLeft, footerRight: the footer text's start, in from each side
--   extraBottom: extra window height, so the items and sidebar end clear of
--                the frame with room for the footer below them
function Logic.ArtLayout(set, w, h, k)
    local gap = k.gap
    local out = Logic.ArtTopRow(set, w, k)
    if not out then return nil, "no room for the title-bar buttons" end
    -- items and sidebar clear of the frame; then the footer, vertically
    -- centred between the top of the frame's bottom bar and the bottom of
    -- the sidebar, each side as far out as it'll go. If it doesn't fit, the
    -- window grows a little and it tries again.
    local barTop = set.inner[4] * set.scale - set.outset -- up from the window's bottom
    -- the same room between the bottom border and the items on every theme:
    -- the window's bottom moves up or down to the frame (more below if the
    -- art needs it)
    local extra = 2 * math.floor((barTop + (set.top or Logic.ART_TOP).bottomBand - k.SIDE_BOTTOM) / 2 + 0.5)
    while extra < 300 do
        -- the extra height opens up below the items, so they stay put while
        -- the frame's bottom moves down
        local content = { k.PADDING, out.headerH, w - k.PADDING, h - k.SIDE_BOTTOM }
        if Clear(content, Logic.ArtParts(set, w, h + extra), gap) then break end
        extra = extra + 2
    end
    while extra < 300 do
        local H = h + extra
        local sideBottom = k.SIDE_BOTTOM + extra -- up from the window's bottom
        local room = sideBottom - barTop
        if room >= k.textH + 2 * gap then
            local fy = math.floor((barTop + sideBottom) / 2 - k.textH / 2 + 0.5)
            local bottom, top = H - fy, H - fy - k.textH
            local hparts = Logic.ArtParts(set, w, H)
            local left, right
            for fx = 8, w / 2 - k.footerLeftW, 2 do
                if Clear({ fx, top, fx + k.footerLeftW, bottom }, hparts, gap) then left = fx; break end
            end
            for fx = 8, w / 2 - k.footerRightW, 2 do
                if Clear({ w - fx - k.footerRightW, top, w - fx, bottom }, hparts, gap) then right = fx; break end
            end
            if left and right then
                out.footerY, out.footerLeft, out.footerRight = fy, left, right
                break
            end
        end
        extra = extra + 2
    end
    if not out.footerY then return nil, "no room for the footer" end
    out.extraBottom = extra
    return out
end

-- A character's name in full. WoW Forever names have two parts, and only the
-- two together are unique, so mail needs both. rec.surname is nil until dBag
-- has seen the character log in since it started saving surnames.
function Logic.FullName(rec, key)
    local first = rec.name or (key and key:match("^[^-]+")) or "?"
    if rec.surname and rec.surname ~= "" then return first .. " " .. rec.surname end
    return first
end

-- Characters you can mail from this one: same realm (the list passed in
-- already is), not yourself, and not the other faction once we know it.
-- By name, so the order never changes under your mouse. chars: { { key, rec } }
-- known: false when their surname hasn't been saved yet.
function Logic.MailAltList(chars, myKey, myFaction)
    local out = {}
    for _, c in ipairs(chars) do
        local r = c.rec or {}
        if c.key ~= myKey and (not r.faction or not myFaction or r.faction == myFaction) then
            out[#out + 1] = { key = c.key, name = Logic.FullName(r, c.key), class = r.class, known = r.surname ~= nil }
        end
    end
    table.sort(out, function(x, y)
        if x.name ~= y.name then return x.name < y.name end
        return x.key < y.key
    end)
    return out
end

-- Splits that list for choosing from: the few mailed most recently, latest
-- first, then everyone else by name. recent: full name -> when
function Logic.RecentAlts(alts, recent, most)
    local first, rest = {}, {}
    recent = recent or {}
    for _, a in ipairs(alts) do if recent[a.name] then first[#first + 1] = a end end
    table.sort(first, function(x, y)
        if recent[x.name] ~= recent[y.name] then return recent[x.name] > recent[y.name] end
        return x.name < y.name
    end)
    local top = {}
    while #first > most do first[#first] = nil end
    for _, a in ipairs(first) do top[a] = true end
    for _, a in ipairs(alts) do if not top[a] then rest[#rest + 1] = a end end
    return first, rest
end

-- The alts whose name or class has every word typed
function Logic.FindAlts(alts, text)
    local out = {}
    for _, a in ipairs(alts) do
        local hay, hit = (a.name .. " " .. (a.class or "")):lower(), true
        for word in text:lower():gmatch("%S+") do hit = hit and hay:find(word, 1, true) ~= nil end
        if hit then out[#out + 1] = a end
    end
    return out
end

-- The same alts' names, most recently mailed first
function Logic.MailAlts(chars, myKey, myFaction, recent)
    recent = recent or {}
    local out = {}
    for i, a in ipairs(Logic.MailAltList(chars, myKey, myFaction)) do out[i] = a.name end
    table.sort(out, function(x, y)
        local rx, ry = recent[x] or 0, recent[y] or 0
        if rx ~= ry then return rx > ry end
        return x < y
    end)
    return out
end

-- Picking items for alts. marks: "bag:slot" -> { id, to, who }, this
-- character's own; who is the alt's key. A click puts the stack on that alt's
-- list, moves it there from another alt's, or takes it off again.
-- Returns true when it's now on the list.
function Logic.PickMail(marks, slotKey, itemID, who)
    local m = marks[slotKey]
    if m and m.id == itemID and m.to == "mail" and m.who == who then
        marks[slotKey] = nil
        return false
    end
    marks[slotKey] = { id = itemID, to = "mail", who = who }
    return true
end

-- Who a slot's item is waiting for: an alt's key, "" (nobody picked yet) or nil
function Logic.MailWho(marks, assign, slotKey, itemID)
    local m = marks[slotKey]
    if m and m.id == itemID then
        if m.to == "mail" then return m.who or "" end
        return nil
    end
    if assign and assign[itemID] == "mail" then return "" end
    return nil
end

function Logic.TakeOffMail(marks, assign, slotKey, itemID)
    local m = marks[slotKey]
    if m and m.id == itemID and m.to == "mail" then marks[slotKey] = nil
    elseif assign and assign[itemID] == "mail" then assign[itemID] = nil end
end

-- What's waiting, one group per alt in the alts' order, each { id, name,
-- class, known, items }. Items with no alt picked go to the "always send to"
-- name from settings, or into a last group with none = true.
-- gold: { [alt's key] = copper they asked for } (Requests.lua), which gives
-- that alt's group a .gold even when no items are waiting for them.
function Logic.GroupMail(entries, alts, always, gold)
    local byKey, out = {}, {}
    local list = {}
    for _, a in ipairs(alts) do
        local g = { id = a.key, name = a.name, class = a.class, known = a.known, items = {} }
        list[#list + 1], byKey[a.key] = g, g
    end
    local rest
    always = (always or ""):match("^%s*(.-)%s*$")
    if always ~= "" then
        for _, g in ipairs(list) do
            if g.name:lower() == always:lower() then rest = g break end
        end
        rest = rest or { id = "name:" .. always, name = always, known = true, items = {} }
    else
        rest = { id = "none", none = true, items = {} }
    end
    if not byKey[rest.id] then list[#list + 1] = rest end
    for _, e in ipairs(entries) do
        local g = byKey[e.who] or rest
        g.items[#g.items + 1] = e
    end
    for _, g in ipairs(list) do
        local want = gold and not g.none and gold[g.id]
        if want and want > 0 then g.gold = want end
        if #g.items > 0 or g.gold then out[#out + 1] = g end
    end
    return out
end

-- Gold an alt asked for: how much of it can go on a letter now, in copper.
-- Never more than they asked for, and the postage has to be paid too. nil
-- when there's nothing to send.
function Logic.GoldToSend(want, money, postage)
    local n = math.min(want or 0, (money or 0) - (postage or 0))
    return n > 0 and n or nil
end

-- Gold that was put on a letter: did it leave? out: { n = copper, had = your
-- gold before, low = the least you've had since }. Anything gained afterwards
-- doesn't hide it, because low is kept as your gold changes.
function Logic.GoldWent(out) return out.low <= out.had - out.n end

-- Your gold requests that are waiting, oldest first: { who, r }. hidden: the
-- ones put off until you next log on, by who asked
function Logic.GoldList(requests, hidden)
    local out = {}
    for who, r in pairs(requests or {}) do
        if not (hidden and hidden[who]) and (r.want or 0) > 0 then out[#out + 1] = { who = who, r = r } end
    end
    table.sort(out, function(a, b)
        if a.r.at ~= b.r.at then return a.r.at < b.r.at end
        return a.who < b.who
    end)
    return out
end

-- How much is waiting: stacks with someone to go to, how many alts that is,
-- and stacks nobody has been chosen for
function Logic.MailWaiting(groups)
    local stacks, alts, nobody = 0, 0, 0
    for _, g in ipairs(groups) do
        if g.none then nobody = nobody + #g.items
        elseif #g.items > 0 then stacks, alts = stacks + #g.items, alts + 1 end
    end
    return stacks, alts, nobody
end

----------------------------------------------------------------------
-- Finding items on your other characters, and asking for them
----------------------------------------------------------------------
-- What makes two stacks the same item: the item id, and for gear with a random
-- ending ("of the Monkey") that too. Takes a link or an item string.
function Logic.ItemKey(link)
    local s = Logic.ItemString(link)
    local id = Logic.ItemIDOf(s)
    if not id then return nil end
    local n, suffix = 0, nil
    for field in (s .. ":"):gmatch("([^:]*):") do
        n = n + 1
        if n == 8 then suffix = tonumber(field) break end
    end
    return suffix and suffix ~= 0 and id .. ":" .. suffix or tostring(id)
end

-- Everything that matches a search in your bank and on your other characters.
-- chars: { { key, rec } }, you first; mine: which of your own to look in, "bank"
-- or "bags" (the one you can't see).
-- look(container, slot, rec): what's there when it matches the search, as
-- { name, icon, quality, itemID, link, count, bound, item = its Logic.ItemKey }, or nil.
-- Returns { key, id, name, icon, quality, link, total, holders } by name, each
-- holder { key, rec, me, bags, bank, free }. free: how many aren't soulbound.
function Logic.FindElsewhere(chars, myKey, mine, look)
    local byKey, out = {}, {}
    for _, c in ipairs(chars) do
        for _, src in ipairs({ "bags", "bank" }) do
            if c.key ~= myKey or src == mine then
                for _, bag in ipairs(src == "bank" and c.rec.snapBank or src == "bags" and c.rec.snapBags or {}) do
                    for slot = 1, bag.size or 0 do
                        local it = look(bag, slot, c.rec)
                        if it then
                            local k = it.item or Logic.ItemKey(it.link)
                            local g = byKey[k]
                            if not g then
                                g = { key = k, id = it.itemID, name = it.name, icon = it.icon, quality = it.quality,
                                    link = it.link, total = 0, holders = {} }
                                byKey[k], out[#out + 1] = g, g
                            end
                            local h = g.holders[#g.holders]
                            if not h or h.key ~= c.key then
                                h = { key = c.key, rec = c.rec, me = c.key == myKey, bags = 0, bank = 0, free = 0 }
                                g.holders[#g.holders + 1] = h
                            end
                            h[src] = h[src] + it.count
                            if not it.bound then h.free = h.free + it.count end
                            g.total = g.total + it.count
                        end
                    end
                end
            end
        end
    end
    table.sort(out, function(a, b)
        if a.name ~= b.name then return a.name < b.name end
        return a.key < b.key
    end)
    return out
end

-- Totals for the line at the bottom: how many items, on how many other
-- characters, and whether some are your own
function Logic.ElsewhereTotals(found)
    local n, chars, seen, mine = 0, 0, {}, false
    for _, g in ipairs(found) do
        n = n + g.total
        for _, h in ipairs(g.holders) do
            if h.me then mine = true
            elseif not seen[h.key] then seen[h.key] = true; chars = chars + 1 end
        end
    end
    return n, chars, mine
end

-- Gold on your other characters, for "Who's got it?": one entry shaped like an
-- item's, richest first, or nil when none of them has any. free: the copper
-- that can be asked for, which leaves them the postage. characters: ns.Characters()
Logic.GOLD_POSTAGE = 30 -- copper, for a letter with nothing on it but gold
function Logic.GoldElsewhere(characters, myKey)
    local g = { key = "gold", gold = true, total = 0, holders = {} }
    for _, c in ipairs(characters) do
        local copper = c.rec.gold or 0
        if c.key ~= myKey and copper > 0 then
            g.holders[#g.holders + 1] = { key = c.key, rec = c.rec, me = false, bags = 0, bank = 0,
                gold = copper, free = math.max(copper - Logic.GOLD_POSTAGE, 0) }
            g.total = g.total + copper
        end
    end
    if #g.holders == 0 then return nil end
    table.sort(g.holders, function(a, b)
        if a.gold ~= b.gold then return a.gold > b.gold end
        return a.key < b.key
    end)
    return g
end

-- Can this character be asked to post an item to you? Returns true, or false and
-- why not: "me", "faction", "bound" or "locked". canPost: { [alt's key] = true }
function Logic.CanAsk(holder, itemID, canPost)
    if holder.me then return false, "me" end
    if not canPost[holder.key] then return false, "faction" end
    if holder.free <= 0 then return false, "bound" end
    if holder.rec.locked and holder.rec.locked[itemID] then return false, "locked" end
    return true
end

-- What you've been asked to post, brought up to date with what's in your bags.
-- requests: item key -> { who = the asker's key, id, name, at, seen }
-- marks: this character's marks    slots: { { key = "bag:slot", item, id, count, bound } }
-- bank: your saved bank            ok(request): can it still go to them?
-- settled: false while the bags are still loading, so nothing is given up on
-- Stacks nobody has a plan for go on the asker's list, as if you'd picked them.
-- Take one off again and the request ends: the rest is up to you. It also ends
-- once there's nothing left to send. Returns true if anything changed.
-- r.want: how many they asked for (nil for all of them). Those marks carry n, how
-- many to take from that stack: Mail.lua splits it when you press Send now.
function Logic.ApplyRequests(requests, marks, slots, bank, ok, settled)
    local changed = false
    for item, r in pairs(requests) do
        local seen, now, ready, over = r.seen or {}, {}, 0, not ok(r)
        local left = r.want or math.huge
        local free = {} -- stacks nobody has a plan for
        for _, s in ipairs(over and {} or slots) do
            if s.item == item and not s.bound then
                local m = marks[s.key]
                if m and m.id ~= s.id then m = nil end -- left behind by something else
                local theirs = m ~= nil and m.to == "mail" and m.who == r.who
                if seen[s.key] and not theirs then over = true break end
                if theirs then
                    -- without n, it's a whole stack you picked yourself, or they want them all
                    local n = (r.want and m.n) and math.min(s.count, left) or s.count
                    if n > 0 then
                        if m.n and m.n ~= n then m.n, changed = n, true end
                        now[s.key], ready, left = true, ready + n, math.max(left - n, 0)
                    else
                        marks[s.key], changed = nil, true
                    end
                elseif not m then
                    free[#free + 1] = s
                end
            end
        end
        while not over and left > 0 and #free > 0 do
            local at = r.want and Logic.StackFor(free, left) or 1
            local s = table.remove(free, at)
            local n = math.min(s.count, left)
            marks[s.key] = { id = s.id, to = "mail", who = r.who, n = r.want and n or nil }
            now[s.key], ready, left, changed = true, ready + n, left - n, true
        end
        local banked = 0
        for _, bag in ipairs(bank or {}) do
            for slot = 1, bag.size or 0 do
                local str, n, bound = Logic.SavedSlot(bag, slot)
                if str and not bound and Logic.ItemKey(str) == item then banked = banked + n end
            end
        end
        banked = math.min(banked, left)
        if over or (settled and ready + banked == 0) then
            requests[item], changed = nil, true
        else
            r.seen, r.ready, r.banked = now, ready, banked
        end
    end
    return changed
end

-- Which stack to take next when they want `left` more, so as few as possible need
-- splitting: one that's exactly right, or the biggest that fits, or the smallest
function Logic.StackFor(stacks, left)
    local best
    for i, s in ipairs(stacks) do
        local b = best and stacks[best]
        if not b then best = i
        elseif s.count <= left then
            if b.count > left or s.count > b.count then best = i end
        elseif b.count > left and s.count < b.count then best = i end
    end
    return best
end

-- Gold, silver and copper as typed, in copper
function Logic.Copper(gold, silver, copper)
    return (tonumber(gold) or 0) * 10000 + (tonumber(silver) or 0) * 100 + (tonumber(copper) or 0)
end
-- And back again: gold, silver, copper
function Logic.Coins(copper)
    return math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
end

-- An amount someone typed or stepped to, out of `most`: nil means all of them
function Logic.AskAmount(n, most)
    n = math.floor(tonumber(n) or most)
    if n >= most then return nil end
    return math.max(n, 1)
end

-- The requests to show, oldest first
function Logic.RequestList(requests, hidden)
    local out = {}
    for item, r in pairs(requests or {}) do
        if not hidden[item] and r.ready then out[#out + 1] = { item = item, r = r } end
    end
    table.sort(out, function(a, b)
        if a.r.at ~= b.r.at then return a.r.at < b.r.at end
        return a.item < b.item
    end)
    return out
end

function Logic.Letters(stacks, max) return math.ceil(stacks / (max or 12)) end

-- Free space, split the way a player thinks about it: ordinary bag space
-- for loot, and each special bag (quiver, ammo pouch, reagent bag...) on its
-- own. bags: list of { id, size, used, general = true/false, name, icon }
function Logic.SpaceSummary(bags)
    local out = { free = 0, used = 0, total = 0, specials = {} }
    for _, b in ipairs(bags) do
        local size, used = b.size or 0, math.min(b.used or 0, b.size or 0)
        if size > 0 then
            if b.general then
                out.total, out.used = out.total + size, out.used + used
            else
                out.specials[#out.specials + 1] = { id = b.id, name = b.name, icon = b.icon,
                    total = size, used = used, free = size - used }
            end
        end
    end
    out.free = out.total - out.used
    return out
end

-- Footer bar warning: nearly out of loot space (in slots, or a tenth of the bags)
function Logic.SpaceLow(free, total)
    return total > 0 and (free <= 2 or free <= total * 0.1)
end

-- Vendor ammo in Classic, for the "Ammo to buy" choice. kind: arrow or bullet.
Logic.AMMO_LIST = {
    { id = 2512, name = "Rough Arrow", kind = "arrow", level = 1 },
    { id = 2515, name = "Sharp Arrow", kind = "arrow", level = 10 },
    { id = 3030, name = "Razor Arrow", kind = "arrow", level = 25 },
    { id = 11285, name = "Jagged Arrow", kind = "arrow", level = 40 },
    { id = 2516, name = "Light Shot", kind = "bullet", level = 1 },
    { id = 2519, name = "Heavy Shot", kind = "bullet", level = 10 },
    { id = 3033, name = "Solid Shot", kind = "bullet", level = 25 },
    { id = 11284, name = "Accurate Slugs", kind = "bullet", level = 40 },
}

-- The classes that can use bows, guns and crossbows
Logic.AMMO_CLASSES = { HUNTER = true, WARRIOR = true, ROGUE = true }

-- Which ammo to buy from this vendor, or nil. The settings are shared by all your
-- characters, so ammo that doesn't suit the one you're on is never bought.
--   choice:  "current" or an item id
--   sold:    { [itemID] = true } what this vendor sells
--   have:    { [itemID] = count } ammo in your bags
--   kind:    "arrow" / "bullet" for your ranged weapon, or nil
--   level:   your level
--   about:   { [itemID] = { kind, level } } for the ammo this vendor sells
-- "current" means the ammo you carry most of; with none, the best ammo
-- this vendor sells for your weapon that you're high enough level for.
function Logic.ChooseAmmo(choice, sold, have, kind, level, about)
    if choice ~= "current" then
        local a = about and about[choice]
        if not (sold[choice] and a and a.kind == kind and (a.level or 1) <= level) then return nil end
        return choice
    end
    local best, most = nil, 0
    for id, n in pairs(have) do
        local a = about and about[id]
        local fits = not (a and kind) or a.kind == kind -- not arrows you're carrying for someone else
        if sold[id] and fits and n > most then best, most = id, n end
    end
    if best then return best end
    local pick, pickLevel = nil, -1
    for _, a in ipairs(Logic.AMMO_LIST) do
        if sold[a.id] and a.kind == kind and a.level <= level and a.level > pickLevel then
            pick, pickLevel = a.id, a.level
        end
    end
    return pick
end

-- How many to buy. keep: "fill" (fill the quiver or ammo pouch) or a number.
-- have: how many you carry; roomSpecial: room for it in quivers/pouches;
-- roomAll: room anywhere in your bags; stack: its stack size.
function Logic.AmmoToBuy(keep, have, roomSpecial, roomAll, stack)
    local want
    if keep == "fill" then
        want = roomSpecial > 0 and roomSpecial or math.max(0, stack - have)
    else
        want = math.max(0, (tonumber(keep) or 0) - have)
    end
    return math.max(0, math.min(want, roomAll))
end

-- What a /dbag command asks for. Returns an action and the rest of the line
-- (lowercase). Bare /dbag opens the settings (KAN-51); /dbag bags opens bags.
local SLASH = {
    [""] = "settings", config = "settings", settings = "settings", options = "settings",
    post = "post", mail = "post",
    bags = "bags", open = "bags", show = "bags",
    view = "view", theme = "theme", cols = "cols", reset = "reset", lock = "lock",
    clear = "clear", clearall = "clearall", minimap = "minimap",
    changes = "changes", new = "changes",
    debug = "diagnostics", report = "diagnostics", perf = "diagnostics",
}
function Logic.SlashAction(msg)
    local cmd, rest = tostring(msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd, rest = cmd:lower(), rest:lower()
    local action = SLASH[cmd] or "help"
    if action == "view" and not (rest == "categories" or rest == "onebag" or rest == "bags") then action = "help" end
    if action == "cols" and not tonumber(rest) then action = "help" end
    if action == "clear" and rest == "" then action = "help" end
    if action == "diagnostics" then rest = cmd end
    return action, rest
end

-- Auto-size (KAN-52): the slot size and scale that suit this
-- screen and what's in the bags. need = {
--   counts   = items in each section shown, e.g. { 12, 30, 4 }; plus = 1
--              when each section also shows its "+" slot
--   views    = (optional) several of { counts, plus, perSection }, one per
--              view (Categories, One Bag, By Bag): the window must fit the
--              tallest, as they share the columns and slot size
--   columns  = the window's columns (the biggest bag's slots)
--   roomW, roomH = the screen's room, in window units at 100% scale
--   chromeW  = the window's width besides its item grid
--   chromeH  = its height besides the top (header) and the item grid
--   headerH  = the top's height; topFor(w) = headerH, counted for a painted
--              theme
--   perSection = height each section adds besides its rows (heading, gaps)
--   spacing  = gap between slots;  sideH = the sidebar's height below the top
--   artMinW  = a painted theme's narrowest window
-- }
-- Nothing in it depends on the window's current size, so asking again gives
-- the same answer. Aims for a window no taller than 80% of the screen and no
-- wider than 90%, with the biggest slots that fit (up to 40). If even 28px
-- slots won't fit, it turns the scale down.
Logic.AUTOSIZE = { fillW = 0.9, fillH = 0.8, minSize = 28, maxSize = 40 }
function Logic.WindowSizeFor(need, cols, size)
    local sp = need.spacing or 4
    local w = (need.chromeW or 0) + cols * (size + sp) - sp
    w = math.max(w, need.artMinW or 0)
    local header = need.headerH or 0
    if need.topFor then header = need.topFor(w) end
    local grid = 0
    for _, v in ipairs(need.views or { need }) do
        local plus, per, gh = v.plus or need.plus or 0, v.perSection or need.perSection or 0, 0
        for _, n in ipairs(v.counts or {}) do
            local slots = n + plus
            if slots > 0 then gh = gh + per + math.ceil(slots / cols) * (size + sp) - sp end
        end
        grid = math.max(grid, gh)
    end
    local h = header + (need.chromeH or 0) + grid
    local side = need.sideH and need.sideH > 0 and (header + need.sideH) or 0
    return w, math.max(h, side)
end
function Logic.RecommendWindow(need)
    local A, cols = Logic.AUTOSIZE, need.columns
    local maxW, maxH = (need.roomW or 1024) * A.fillW, (need.roomH or 768) * A.fillH
    for size = A.maxSize, A.minSize, -1 do
        local w, h = Logic.WindowSizeFor(need, cols, size)
        if w <= maxW and h <= maxH then return { slotSize = size, scale = 1 } end
    end
    local w, h = Logic.WindowSizeFor(need, cols, A.minSize)
    local scale = math.min(maxW / w, maxH / h, 1)
    return { slotSize = A.minSize, scale = math.max(0.6, math.floor(scale * 20) / 20) } -- the Window scale slider's steps
end

-- How to buy qty ammo: whole stacks first (200, 200, 200...), then whatever
-- is left as the last purchase. Returns the list of purchase sizes.
function Logic.AmmoPurchases(qty, stack)
    stack = math.max(1, math.floor(tonumber(stack) or 200))
    local list, left = {}, math.max(0, math.floor(tonumber(qty) or 0))
    while left > 0 do
        local n = math.min(left, stack)
        list[#list + 1] = n
        left = left - n
    end
    return list
end

-- The window is as wide as the character's biggest bag (Dave, 29 December): one
-- column for each of its slots, so By Bag shows every bag on one row. sizes:
-- the slots in each bag. FALLBACK is for when the game hasn't said yet.
Logic.COLUMNS = { least = 6, most = 36, fallback = 20 }
function Logic.WidestBag(sizes)
    local C, most = Logic.COLUMNS, 0
    for _, n in ipairs(sizes) do most = math.max(most, n) end
    if most == 0 then return C.fallback end
    return math.max(C.least, math.min(C.most, most))
end
-- ...but never wider than the screen: how many of them fit in room, the width
-- left for the item grid
function Logic.FitColumns(wanted, room, size, spacing)
    return math.max(math.min(Logic.COLUMNS.least, wanted), math.min(wanted, math.floor((room + spacing) / (size + spacing))))
end
-- Too tall for the screen? Given the height just drawn (h) and the room there
-- (maxH), the smaller slot size to try next (never below minSize), or nil when
-- it fits or can't do better.
function Logic.FitSlots(size, h, maxH, minSize)
    if h <= maxH or size <= minSize then return nil end
    return math.max(minSize, math.min(size - 1, math.floor(size * maxH / h)))
end

-- Version numbers ("1.2.0") compared part by part, so 1.10 comes after 1.9
function Logic.VersionLess(a, b)
    local pa, pb = {}, {}
    for n in tostring(a):gmatch("%d+") do pa[#pa + 1] = tonumber(n) end
    for n in tostring(b):gmatch("%d+") do pb[#pb + 1] = tonumber(n) end
    for i = 1, math.max(#pa, #pb) do
        local x, y = pa[i] or 0, pb[i] or 0
        if x ~= y then return x < y end
    end
    return false
end

-- Takes character names out of text that's going in a report. names: { [name] = what
-- to put there instead }. A name counts only as a whole word when it's plain letters,
-- so an alt called Art doesn't spoil "Artisan". The longest goes first: "Alda Smith", then "Alda".
function Logic.Nameless(text, names)
    local list = {}
    for name in pairs(names) do if #name > 1 then list[#list + 1] = name end end
    table.sort(list, function(a, b) if #a ~= #b then return #a > #b end return a < b end)
    for _, name in ipairs(list) do
        local find = name:gsub("%p", "%%%0")
        if name:find("^%w") then find = "%f[%w]" .. find end
        if name:find("%w$") then find = find .. "%f[%W]" end
        local put = names[name]
        text = text:gsub(find, function() return put end)
    end
    return (text:gsub("Player%-%d+%-%x+", "<id>")) -- the game's own number for a character
end

-- The log lines worth reporting: the newest `most`, and any error before those
function Logic.LogForReport(lines, most)
    local out = {}
    for i, line in ipairs(lines) do
        if i > #lines - most or line:find("[ERROR]", 1, true) then out[#out + 1] = line end
    end
    return out
end

-- Ammo by kind, for the Ammo heading and the low-ammo warning. Projectile
-- items: subclass 2 is arrows, 3 is bullets; anything else counts as rounds.
function Logic.AmmoKind(subclassID)
    return (subclassID == 2 and "arrows") or (subclassID == 3 and "bullets") or "rounds"
end

-- { arrows = n, bullets = n, rounds = n } -> list of { count, kind }, biggest first
function Logic.AmmoParts(counts)
    local out = {}
    for _, kind in ipairs({ "arrows", "bullets", "rounds" }) do
        local n = counts[kind] or 0
        if n > 0 then out[#out + 1] = { n, kind } end
    end
    table.sort(out, function(x, y) return x[1] > y[1] end)
    return out
end

-- How far in from each window edge (left, right, top, bottom) the dark panel
-- starts under a painted frame: the usual border, or less where a bar's inner
-- edge sits closer to the edge, so the panel always tucks under the bar
function Logic.ArtFill(set, border)
    local out = {}
    for i = 1, 4 do
        local barInner = set.inner[i] * set.scale - set.outset -- in from the window edge
        out[i] = math.min(border, math.floor(barInner) - 3)
    end
    return out
end

-- Where the settings window's tabs go under a painted frame drawn at `size`: as
-- high as the theme's art allows, so there's no gap. w: the window's width; pad:
-- in from its sides; tabsW: the tabs' width. Returns the middle of their line
-- (the close button is on it too), and where the pages start below.
function Logic.ArtTabsRow(set, size, w, pad, tabsW)
    local parts, gap = Logic.ArtParts(set, w / size, 2000), 1 / size
    local function Free(x0, y0, x1, y1) return Clear({ x0 / size, y0 / size, x1 / size, y1 / size }, parts, gap) end
    local row = 22
    while row < 90 and not (Free(pad, row - 12, pad + tabsW, row + 12) and Free(w - pad - 28, row - 12, w - pad - 4, row + 12)) do row = row + 1 end
    local top = row + 22
    while top < 120 and not Free(pad, top, w - pad, top + 20) do top = top + 1 end
    return row, top
end

-- The narrowest window a painted theme fits without its ornaments crowding
-- dbag's parts (dbag widens the window to this when needed)
function Logic.ArtMinWidth(set, h, k)
    for w = 400, 2000, 10 do
        if Logic.ArtLayout(set, w, h, k) then return w end
    end
    return 2000
end

-- The Window settings page, back to how dBag ships it (the Reset window to
-- defaults button). Everything else (theme, categories, pins, sorting...) is
-- left as it is. The window's position is put back separately.
-- Opening the bags at a vendor, the Auction House and a mailbox was one tick
-- (openAtVendor) until the settings pages had a tick for each. The two new ones
-- stay unsaved, and follow the old tick, until the player changes any of the
-- three: so nothing changes for a player who never touches them, or whose
-- dCore still shows the one tick.
Logic.OPEN_KEYS = { vendor = "openAtVendor", ah = "openAtAH", mail = "openAtMail" }
function Logic.OpensAt(db, place)
    -- the bank: always while dBag shows it, as there's no other window for it
    if place == "bank" then return (db.useBank or db.openAtBank == true) and true or false end
    local v = db[Logic.OPEN_KEYS[place]]
    if v == nil then v = db.openAtVendor end
    return v and true or false
end
function Logic.SetOpensAt(db, place, on)
    on = on and true or false
    if place == "bank" then db.openAtBank = on; return end
    local was = db.openAtVendor and true or false
    for _, key in pairs(Logic.OPEN_KEYS) do
        if db[key] == nil then db[key] = was end
    end
    db[Logic.OPEN_KEYS[place]] = on
end

-- A coin on what Auto-sell will sell at the next vendor: anything in Vendor,
-- while Auto-sell is on and Vendor isn't hidden (a hidden one sells nothing)
function Logic.ShowsCoin(db, cat, locked)
    return (db.junkCoin and db.autoSell and cat == "vendor" and not locked and not db.catHidden.vendor) and true or false
end

-- What Auto-repair does at a vendor: "repair", "short" (not enough gold, so
-- nothing is repaired) or nil (nothing is damaged, or this vendor can't).
-- cost, canRepair: the game's GetRepairAllCost(). money: the player's copper.
function Logic.RepairPlan(cost, canRepair, money)
    if not canRepair or type(cost) ~= "number" or cost <= 0 then return nil end
    return (money or 0) >= cost and "repair" or "short"
end

-- Each settings page's own settings, for its "Reset this page". The Bag window
-- page has ResetWindow, with its Undo; Categories has its own two buttons.
Logic.PAGE_KEYS = {
    General = { "openAtVendor", "openAtAH", "openAtMail", "openAtBank", "closeOnPlace", "useBank", "debug" },
    Icons = { "showIlvl", "showUpgrade", "showBoe", "newGlow", "junkCoin" },
    Vendor = { "autoRepair", "autoSell", "vendorGearQuality", "vendorGearIlvl" },
    Characters = { "mailTo", "showCounts" },
    Ammo = { "ammoWarn", "ammoBuy", "ammoBuyID", "ammoKeep" },
}
function Logic.ResetPage(db, defaults, page)
    for _, k in ipairs(Logic.PAGE_KEYS[page] or {}) do db[k] = defaults[k] end
    if page == "Shortcuts" then
        for _, action in ipairs(Logic.SHORTCUTS) do db.keys[action] = Logic.SHORTCUT_DEFAULTS[action] end
    end
end

Logic.WINDOW_KEYS = { "slotSize", "headerSize", "scale", "bgAlpha", "locked", "point" }
function Logic.ResetWindow(db, defaults)
    for _, k in ipairs(Logic.WINDOW_KEYS) do db[k] = defaults[k] end
end

-- The Window page's settings as they are now, for its Undo button
function Logic.WindowSnapshot(db)
    local s = {}
    for _, k in ipairs(Logic.WINDOW_KEYS) do
        local v = db[k]
        if type(v) == "table" then v = { unpack(v) } end
        s[k] = v
    end
    return s
end

-- Which settings page to open on: the last one used, saved by its section's
-- name. Some classes have no Ammo page, so a page's number isn't the
-- same for every character. A number saved by versions before 1.5.4 matches
-- nothing (the pages have moved since), so it opens on the first page.
function Logic.PageIndex(pages, saved)
    for i, page in ipairs(pages) do
        if page.section == saved then return i end
    end
    return 1
end

----------------------------------------------------------------------
-- Settings
----------------------------------------------------------------------
local function Copy(t)
    if type(t) ~= "table" then return t end
    local c = {}
    for k, v in pairs(t) do c[k] = Copy(v) end
    return c
end

-- Fills in missing settings, removes ones that are no longer used and
-- upgrades older values. Returns the schema the settings came from.
function Logic.MigrateSettings(db, defaults, schema, themeExists)
    for k, v in pairs(defaults) do
        if db[k] == nil then db[k] = Copy(v) end
    end
    local from = db.schema or 1
    db.model, db.noModel = nil, nil                    -- the rifle (removed in v0.6)
    db.ahPost, db.ahUndercut, db.ahDuration = nil, nil, nil -- the old Post button
    db.headingFont = nil                               -- headings always use the clean font now
    db.hidden, db.shortcutHint = nil, nil              -- every section always shows; hints follow the shortcuts
    if from < 4 and db.columns == 12 then db.columns = 14 end -- room for the filter row
    -- item shortcuts: one on/off switch became a choice of click per action
    if type(db.keys) ~= "table" then db.keys = Copy(Logic.SHORTCUT_DEFAULTS) end
    for _, action in ipairs(Logic.SHORTCUTS) do
        if not Logic.CLICK_BY_ID[db.keys[action] or ""] then
            -- a new action gets its usual click, unless you already use that click for another
            local click, taken = Logic.SHORTCUT_DEFAULTS[action], false
            for _, other in ipairs(Logic.SHORTCUTS) do
                if other ~= action and db.keys[other] == click then taken = true end
            end
            db.keys[action] = taken and "off" or click
        end
    end
    if db.shortcuts == false then
        for _, action in ipairs(Logic.SHORTCUTS) do db.keys[action] = "off" end
    end
    db.shortcuts = nil
    db.keys.lock, db.lockedSlots = nil, nil            -- the lock-slot shortcut (removed in 1.1.0)
    if type(db.scale) == "number" and db.scale > 1.25 then db.scale = 1.25 end -- Window scale tops out at 125% (1.2.0)
    if not themeExists(db.theme) then db.theme = defaults.theme end
    db.schema = schema
    return from
end

-- Where a w by h window fits on a screen without covering others. Rectangles are
-- { left, bottom, width, height }. wanted: places to try first, best first; then it
-- tries around each of the others. With no clear place, the one that covers least.
function Logic.FreeSpot(w, h, screenW, screenH, gap, wanted, others)
    local best, least
    local function Try(x, y)
        x = math.max(0, math.min(x, screenW - w))
        y = math.max(0, math.min(y, screenH - h))
        local covers = 0
        for _, o in ipairs(others) do
            local across = math.min(x + w, o[1] + o[3]) - math.max(x, o[1])
            local up = math.min(y + h, o[2] + o[4]) - math.max(y, o[2])
            if across > 0 and up > 0 then covers = covers + across * up end
        end
        if not least or covers < least then best, least = { x, y }, covers end
    end
    for _, p in ipairs(wanted) do Try(p[1], p[2]) end
    for _, o in ipairs(others) do
        local top = o[2] + o[4]
        Try(o[1] - gap - w, top - h)
        Try(o[1] + o[3] + gap, top - h)
        Try(o[1], o[2] - gap - h)
        Try(o[1], top + gap)
    end
    return best[1], best[2], least
end

----------------------------------------------------------------------
-- Gear sets (Wardrobe.lua)
----------------------------------------------------------------------
-- Pieces of a set that are neither on you nor in your bags
function Logic.GearAway(pieces, on, inBags)
    return math.max((pieces or 0) - (on or 0) - (inBags or 0), 0)
end
-- The line under a set's name
function Logic.GearLine(pieces, away, L)
    local line = (pieces == 1 and L["1 piece"] or L["%d pieces"]:format(pieces))
    if away > 0 then line = line .. " \194\183 " .. L["%d not in your bags"]:format(away) end
    return line
end

-- Where each piece of a set is. pieces: { [slot] = itemID }; order: the slots in
-- the order to list them; equipped, bags, bank: { [itemID] = how many } (Inventory.lua).
-- Returns { { slot, item, where = "here" | "bank" | "missing" }, ... } and how many of each.
function Logic.GearWhere(pieces, order, equipped, bags, bank)
    local out, n = {}, { here = 0, bank = 0, missing = 0 }
    for _, slot in ipairs(order) do
        local item = pieces[slot]
        if item then
            local where = ((equipped[item] or 0) > 0 or (bags[item] or 0) > 0) and "here"
                or (bank[item] or 0) > 0 and "bank" or "missing"
            out[#out + 1] = { slot = slot, item = item, where = where }
            n[where] = n[where] + 1
        end
    end
    return out, n
end

-- Which sets stand where: { left, middle, right } as places in the list, nil for nobody.
-- parade: the picked one in the middle with its neighbours, going round at the ends.
-- armoury: three in a row from `first`, which moves only as far as it must to show the picked one.
-- Second value: the armoury's new `first`.
function Logic.GearStands(count, picked, layout, first)
    if count == 0 then return {}, 1 end
    if layout == "parade" then
        if count == 1 then return { nil, 1, nil }, 1 end
        local left = (picked - 2) % count + 1
        local right = picked % count + 1
        if count == 2 then return { left, picked, nil }, 1 end
        return { left, picked, right }, 1
    end
    first = math.max(1, math.min(first or 1, math.max(count - 2, 1)))
    if picked < first then first = picked elseif picked > first + 2 then first = picked - 2 end
    local out = {}
    for i = 1, 3 do out[i] = first + i - 1 <= count and first + i - 1 or nil end
    return out, first
end
