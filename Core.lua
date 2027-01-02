-- dbag v0.10 — hunter-themed bags for WoW Forever (Interface 16001)
--
-- Resource rules this file follows:
--   * While the bags are closed, dbag listens only to the few events that
--     can open them. Bag events are registered on show, dropped on hide.
--   * Bursts of events become one redraw (RequestRefresh, next frame).
--   * Item facts that never change for a link are looked up once and cached.
--   * Working tables are reused between redraws; no OnUpdate unless dragging.

local ADDON, ns = ...
if ns.off then return end -- dCore is too old: see Init.lua
local L, Log, SafeCall, TAG = ns.L, ns.Log, ns.SafeCall, ns.TAG
local Logic = ns.Logic -- sorting rules, search and settings upgrades (Logic.lua)

local C_Container, C_Item, C_Timer = C_Container, C_Item, C_Timer
local GetContainerItemInfo = C_Container.GetContainerItemInfo
local GetContainerNumSlots = C_Container.GetContainerNumSlots
local GetItemInfoInstant = C_Item.GetItemInfoInstant
local ipairs, pairs, wipe, select, math, debugprofilestop = ipairs, pairs, wipe, select, math, debugprofilestop

local WHITE = "Interface\\Buttons\\WHITE8x8"
local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local BACKPACK_ICON = "Interface\\Buttons\\Button-Backpack-Up" -- the default Backpack's portrait
local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"

-- Layout
local BORDER = 10                     -- solid metal band
local PADDING = BORDER + 12           -- band + breathing room
local SPACING = 4
local TITLE_H = 34
local HEADER_H = BORDER + TITLE_H + 60 -- title bar, then the tabs/search row
local headerH = HEADER_H                -- where the items start; lower in a painted theme with the tabs up top
local lastTopNote
local SECTION_H, SECTION_GAP, HEAD_GAP = 22, 5, 3 -- SECTION_H follows the heading size setting
local FOOTER_H = 36
local SIDEBAR_W, SIDE_GAP, SIDE_ROW = 136, 10, 24
local ARMORY_H = 24 -- the Armory button at the foot of the sidebar

local defaults = {
    schema = ns.SCHEMA,
    theme = "hunterpack", -- before 1.2.0. The theme, frame design and font are saved by dCore now
    view = "categories",
    columns = 14, -- before 1.7.0. The window follows the biggest bag now; kept for going back
    slotSize = 37, headerSize = 13, scale = 1, bgAlpha = 0.97,
    point = nil, locked = false,
    showIlvl = true, showUpgrade = true, showBoe = true,
    hideEmpty = true, openAtVendor = true, autoSell = false, autoRepair = false,
    showNotes = true, -- update notes, with a dCore too old to have the setting (dCore.WantsNews)
    showEmptySlots = true, -- item shortcuts live in `keys` (Logic.SHORTCUT_DEFAULTS)
    closeOnPlace = true,   -- close the bags after using a camp item, so placing it isn't blocked
    newGlow = false,                          -- Blizzard's "new item" glow
    junkCoin = true,                          -- a coin on what Auto-sell will sell
    -- openAtAH, openAtMail and openAtBank have no value here: see Logic.OpensAt
    sidebar = true,                           -- category list down the left
    showCounts = true,                        -- item counts from your characters in tooltips
    ammoWarn = 200,                           -- hunter low-ammo warning (0 = off)
    ammoBuy = false, ammoBuyID = "current", ammoKeep = "fill", -- ammo restock at vendors (off)
    useBank = true,                           -- show the bank in dbag instead of Blizzard's window
    mailTo = "",                              -- the alt the Mail section sends to
    debug = false,
    assign = {},
    catOrder = {}, catColor = {}, catName = {}, catHidden = {}, -- your category order, colours, names, hidden ones
    vendorGearQuality = -1, vendorGearIlvl = 0,                  -- Selling rule for gear (off)
    minimap = { angle = 200, hide = false },
}

ns.DEFAULTS = defaults -- for a settings page's "Reset this page"

local SECTIONS = {
    { id = "pinned", title = L["Pinned"],        short = L["Pinned"], icon = "Interface\\Icons\\Ability_Hunter_EagleEye" },
    { id = "equip",  title = L["Equipment"],     short = L["Gear"],   icon = "Interface\\Icons\\INV_Weapon_Rifle_01" },
    { id = "cons",   title = L["Consumables"],   short = L["Use"],    icon = "Interface\\Icons\\INV_Potion_54" },
    { id = "camp",   title = L["Camp Items"],    short = L["Camp"],   icon = 135805 },
    { id = "ammo",   title = L["Ammo"],          short = L["Ammo"],   icon = "Interface\\Icons\\INV_Ammo_Bullet_01" },
    { id = "quest",  title = L["Quest Items"],   short = L["Quest"],  icon = "Interface\\Icons\\INV_Misc_Note_01" },
    { id = "reagent", title = L["Reagents"],     short = L["Reag"],   icon = "Interface\\Icons\\INV_Misc_LeatherScrap_02" },
    { id = "ah",     title = L["Auction House"], short = L["Trade"],  icon = "Interface\\Icons\\INV_Misc_Coin_01" },
    { id = "mail",   title = L["Mail to Alt"],   short = L["Mail"],   icon = "Interface\\Icons\\INV_Letter_15" },
    { id = "prof",   title = L["Professions"],   short = L["Prof"],   icon = "Interface\\Icons\\INV_Misc_Note_06" },
    { id = "misc",   title = L["Miscellaneous"], short = L["Misc"],   icon = "Interface\\Icons\\INV_Misc_Gear_01" },
    { id = "vendor", title = L["Vendor"],        short = L["Junk"],   icon = "Interface\\Icons\\INV_Misc_Bag_10" },
}
local SECTION_BY_ID = {}
for _, def in ipairs(SECTIONS) do SECTION_BY_ID[def.id] = def end


local main
local holders, buttons = {}, {}
local catSections, bagSections = {}, {}
local searchText, filter = "", nil  -- filter: nil (All) or a section id
local vendorList, ahList = {}, {}
ns.GetVendorList = function() return vendorList end
local ahOpen = false

----------------------------------------------------------------------
-- Settings
----------------------------------------------------------------------
local function InitDB()
    ns.firstRun = dbagDB == nil -- a brand-new install: greet rather than list changes
    dbagDB = dbagDB or {}
    local from = Logic.MigrateSettings(dbagDB, defaults, ns.SCHEMA, function(id) return ns.THEME_BY_ID[id] ~= nil end)
    if from ~= ns.SCHEMA then Log("INFO", "settings upgraded from schema %d to %d", from, ns.SCHEMA) end
end

----------------------------------------------------------------------
-- Small drawing helpers
----------------------------------------------------------------------
local ALL_COLOR = { 1, 1, 1 } -- "All items" in the sidebar; no category uses white

-- A smooth round dot, tinted with SetVertexColor. (Solid colours drawn
-- through the round mask came out far too bright, so similar colours
-- looked the same.)
local function Disc(tex, r, g, b)
    tex:SetTexture(MEDIA .. "Dot")
    tex:SetVertexColor(r or 1, g or 1, b or 1, 1)
    return tex
end

local function Circle(tex)
    local mask = tex:GetParent():CreateMaskTexture()
    mask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(tex)
    tex:AddMaskTexture(mask)
    return tex
end

local function Gradient(tex, orientation, r, g, b, a1, a2)
    tex:SetColorTexture(1, 1, 1, 1)
    tex:SetGradient(orientation, CreateColor(r, g, b, a1), CreateColor(r, g, b, a2))
end

-- Four textures forming a rectangle outline `inset` px inside parent
local function Outline(parent, inset, thick, layer, sub)
    local t = {}
    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local tex = parent:CreateTexture(nil, layer or "BORDER", nil, sub or 0)
        tex:SetTexture(WHITE)
        if side == "TOP" or side == "BOTTOM" then
            tex:SetPoint(side .. "LEFT", inset, side == "TOP" and -inset or inset)
            tex:SetPoint(side .. "RIGHT", -inset, side == "TOP" and -inset or inset)
            tex:SetHeight(thick)
        else
            tex:SetPoint("TOP" .. side, side == "LEFT" and inset or -inset, -inset)
            tex:SetPoint("BOTTOM" .. side, side == "LEFT" and inset or -inset, inset)
            tex:SetWidth(thick)
        end
        t[side] = tex
    end
    return t
end

local function SetOutlineColor(o, r, g, b, a)
    for _, tex in pairs(o) do tex:SetVertexColor(r, g, b, a or 1) end
end

-- A quiet hover highlight for text buttons: a faint flat wash. Blizzard's
-- MouseHilight glow smears blue over text, which made labels look blurry.
function ns.FlatHighlight(btn)
    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)
    return hl
end

local function TooltipOn(frame, title, body)
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(type(title) == "function" and title() or title)
        if body then GameTooltip:AddLine(body, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", GameTooltip_Hide)
end

----------------------------------------------------------------------
-- Item facts (cached per link) and sorting into sections
----------------------------------------------------------------------
local factCache = {}
local function Facts(link)
    local f = factCache[link]
    if f then return f end
    local itemID, _, _, equipLoc, _, classID, subclassID = GetItemInfoInstant(link)
    local sell, _, _, bindType = select(11, C_Item.GetItemInfo(link))
    f = { itemID = itemID, equipLoc = equipLoc, classID = classID, subclassID = subclassID,
        sell = sell or 0, bindType = bindType, ilvl = C_Item.GetDetailedItemLevelInfo(link) }
    if sell then factCache[link] = f end
    return f
end


local EQUIP_SLOTS = Logic.EQUIP_SLOTS

-- What's worn in a slot: its item level and where it goes, or nil
local function WornIn(slot)
    local link = GetInventoryItemLink("player", slot)
    if not link then return nil end
    return C_Item.GetDetailedItemLevelInfo(link) or 0, (select(4, GetItemInfoInstant(link)))
end

local wornCache = {}
local function WornLevel(equipLoc)
    local v = wornCache[equipLoc]
    if v ~= nil then return v or nil end
    v = Logic.WornLevel(equipLoc, WornIn, select(2, UnitClass("player")), UnitLevel("player"))
    wornCache[equipLoc] = v or false
    return v
end

-- The rules themselves are in Logic.lua; this gathers the game facts they need
local function SectionExists(id) return SECTION_BY_ID[id] ~= nil end
-- A hidden category's items show in Miscellaneous (which can't be hidden)
local function Shown(cat)
    if cat ~= "misc" and dbagDB.catHidden[cat] then return "misc" end
    return cat
end
local vendorRule = {}
local function VendorRule()
    vendorRule.quality, vendorRule.ilvl = dbagDB.vendorGearQuality or -1, dbagDB.vendorGearIlvl or 0
    return vendorRule
end
local function Categorize(bag, slot, info, f)
    local key = bag .. ":" .. slot
    local sa = ns.Marks()[key]
    if sa and not (sa.id == info.itemID and SectionExists(sa.to)) then
        ns.Marks()[key], sa = nil, nil -- a different item is here now: the mark was for the old one
    end
    -- while you pick items for alts, everything stays where it was when you started
    if ns.Picking() then sa = ns.MarkBeforePicking(key, info.itemID) end
    local locked = ns.IsLocked(info.itemID)
    if sa and not (locked and Logic.PER_STACK[sa.to]) then return Shown(sa.to) end
    local q = C_Container.GetContainerItemQuestInfo(bag, slot)
    local reagentBag = Enum.BagIndex and Enum.BagIndex.ReagentBag
    local ctx = { quest = q and (q.isQuestItem or q.questID) and true or false,
        inReagentBag = reagentBag ~= nil and bag == reagentBag, vendorRule = VendorRule(), locked = locked }
    return Shown(Logic.Categorize(info, f, ctx, dbagDB.assign, SectionExists))
end

local function Money(copper) return GetMoneyString(math.floor(copper or 0), true) end

local function CursorItemID()
    local kind, itemID = GetCursorInfo()
    if kind == "item" then return itemID end
end

-- Backpack, the four bag slots, the Reagent Bag slot (reagents such as
-- leather and cloth go there first), then the keyring.
local bagList = {}
local source, bankOpen = "bags", false -- the bank shows in this window while you're at it
-- A saved snapshot being shown instead of live bags (your bank away from a
-- banker, or another character's bags or bank: View.lua). View only.
--   { bags = <list of saved bags>, rec = <that character's record>, src = "bags"|"bank", at = <time saved> }
local snap
local SNAP_BAG = 1000 -- saved bags are numbered from here, clear of real bag numbers

-- The keyring reports every slot it could ever have; only show the ones
-- you've unlocked (as Blizzard's keyring and EllesmereUIBags do)
local function SlotCount(bag)
    local n = GetContainerNumSlots(bag)
    local keyring = Enum.BagIndex and Enum.BagIndex.Keyring
    if bag == keyring and GetKeyRingSize then n = math.min(GetKeyRingSize() or n, n) end
    return n
end

local function GetBagList()
    wipe(bagList)
    if snap then
        for i in ipairs(snap.bags) do bagList[#bagList + 1] = SNAP_BAG + i end
        return bagList
    end
    if source == "bank" then
        for _, bag in ipairs(ns.BankBagIDs()) do
            if GetContainerNumSlots(bag) > 0 then bagList[#bagList + 1] = bag end
        end
        return bagList
    end
    for bag = 0, (NUM_BAG_SLOTS or 4) do bagList[#bagList + 1] = bag end
    local reagent = Enum.BagIndex and Enum.BagIndex.ReagentBag
    if reagent and reagent > (NUM_BAG_SLOTS or 4) and GetContainerNumSlots(reagent) > 0 then
        bagList[#bagList + 1] = reagent
    end
    local keyring = Enum.BagIndex and Enum.BagIndex.Keyring
    if keyring and SlotCount(keyring) > 0 then bagList[#bagList + 1] = keyring end
    return bagList
end

-- General bags of what's showing, for the category sort
function ns.SortBagIDs()
    local t = {}
    if snap then return t end -- a saved view can't be sorted
    for _, bag in ipairs(GetBagList()) do
        local _, family = C_Container.GetContainerNumFreeSlots(bag)
        if bag >= 0 and (bag == 0 or family == 0) and bag ~= (Enum.BagIndex and Enum.BagIndex.ReagentBag) then
            t[#t + 1] = bag
        end
    end
    return t
end
-- Special bags of what's showing (ammo pouch, quiver, Reagent Bag, keyring...):
-- the sort tidies each of these on its own
function ns.SpecialBagIDs()
    local general, t = {}, {}
    for _, bag in ipairs(ns.SortBagIDs()) do general[bag] = true end
    for _, bag in ipairs(GetBagList()) do
        if not general[bag] and SlotCount(bag) > 0 then t[#t + 1] = bag end
    end
    return t
end
ns.IsSlotLocked = function(bag, slot)
    local key = bag .. ":" .. slot
    return ns.Marks()[key] and true or false -- stacks marked for mail or vendor stay put
end

local function BagNameAndIcon(bag)
    if snap and bag > SNAP_BAG then
        local b = snap.bags[bag - SNAP_BAG] or {}
        return b.name or (L["Bag"] .. " " .. (bag - SNAP_BAG)), b.icon or "Interface\\Icons\\INV_Misc_Bag_08"
    end
    if bag == 0 then return BACKPACK_TOOLTIP or L["Backpack"], BACKPACK_ICON end
    local bankIndex = ns.IsBankBag(bag)
    if bankIndex then
        if bankIndex == 1 then return L["Bank"], "Interface\\Icons\\INV_Misc_Bag_10_Blue" end
        local invID = C_Container.ContainerIDToInventoryID and C_Container.ContainerIDToInventoryID(bag)
        return C_Container.GetBagName(bag) or L["Bank bag %d"]:format(bankIndex - 1),
            invID and GetInventoryItemTexture("player", invID) or "Interface\\Icons\\INV_Misc_Bag_08"
    end
    local keyring = Enum.BagIndex and Enum.BagIndex.Keyring
    if bag == keyring then return KEYRING or L["Keyring"], "Interface\\Icons\\INV_Misc_Key_14" end
    local invID = C_Container.ContainerIDToInventoryID and C_Container.ContainerIDToInventoryID(bag)
    return C_Container.GetBagName(bag) or (L["Bag"] .. " " .. bag),
        invID and GetInventoryItemTexture("player", invID) or "Interface\\Icons\\INV_Misc_Bag_08"
end

ns.BagNameAndIcon = BagNameAndIcon

----------------------------------------------------------------------
-- Item buttons (Blizzard's own template)
----------------------------------------------------------------------
local RequestRefresh

local function GetHolder(bag)
    if not holders[bag] then
        local h = CreateFrame("Frame", nil, main)
        h:SetID(bag)
        h:SetAllPoints(main)
        h:SetFrameLevel(main:GetFrameLevel() + 6)
        holders[bag] = h
        buttons[bag] = {}
    end
    return holders[bag]
end

function ns.ToggleAssign(bag, slot, target, choose)
    local info = GetContainerItemInfo(bag, slot)
    if not (info and info.itemID) then return end
    if target == "keep" then ns.ToggleLock(info.itemID) return end
    if ns.IsLocked(info.itemID) then ns.SayLocked(info.itemID) return end
    local key = bag .. ":" .. slot
    local sa = ns.Marks()[key]
    -- a soulbound item can't be posted, so it never goes in; one that's in already can come out
    if target == "mail" and info.isBound and not (sa and sa.id == info.itemID and sa.to == "mail")
        and dbagDB.assign[info.itemID] ~= "mail" then
        print(TAG .. L["Soulbound, so it can't be posted."])
        return
    end
    if target == "mail" and ns.AskWho and ns.AskWho(bag, slot, info, choose) then return end -- the list of alts takes it from here
    local name = C_Item.GetItemNameByID(info.itemID) or L["Item"]
    if Logic.PER_STACK[target] and dbagDB.assign[info.itemID] ~= target then
        -- Mail to Alt and Vendor take this one stack, not every stack of the item
        if sa and sa.id == info.itemID and sa.to == target then
            ns.Marks()[key] = nil
            print(TAG .. L["%s is back to automatic sorting."]:format(name))
        else
            ns.Marks()[key] = { id = info.itemID, to = target }
            print(TAG .. L["this stack of %s now shows in %s."]:format(name, SECTION_BY_ID[target].title))
        end
    elseif dbagDB.assign[info.itemID] == target then
        dbagDB.assign[info.itemID] = nil
        print(TAG .. L["%s is back to automatic sorting."]:format(name))
    else
        dbagDB.assign[info.itemID] = target
        print(TAG .. L["%s now shows in %s."]:format(name, SECTION_BY_ID[target].title))
    end
    -- Redraw after the click has finished: redrawing during it hides and moves
    -- the clicked button, which cuts off Blizzard's own click handling (and
    -- addons that listen to it, such as auction addons' selling shortcuts)
    C_Timer.After(0, function()
        if ns.RefreshAfterAssign then ns.RefreshAfterAssign() else RequestRefresh() end
    end)
end

-- IMPORTANT (WoW Forever / modern UI): these item buttons are Blizzard-secure.
-- dbag must never write its own keys onto them or replace their scripts,
-- or the game blocks "use" items (ADDON_ACTION_FORBIDDEN). So:
--   * dbag's extras (item level, BoE, dots) live in `overlay`, keyed by button
--   * clicks are watched with HookScript (PreClick), never SetScript
--   * buttons are only created out of combat (see WarmButtons)
local overlay = setmetatable({}, { __mode = "k" })
local pendingCombat = false

-- Ctrl+click is also the game's dressing-room shortcut. When dbag uses a
-- Ctrl+click itself, it closes the dressing room the click opened (unless
-- it was already open)
local ctrlShortcut, dressUpWasOpen = false, false

local function GetButton(bag, slot)
    local holder = GetHolder(bag)
    local b = buttons[bag][slot]
    if b then return b end
    if InCombatLockdown() then pendingCombat = true; return nil end -- created in combat = blocked forever
    local name = ("dbagItem_%s_%d"):format(bag < 0 and "K" .. -bag or bag, slot)
    b = CreateFrame("ItemButton", name, holder, "ContainerFrameItemButtonTemplate")
    b:SetID(slot)
    b:Hide() -- stays hidden until a redraw places it
    -- WoW Forever's template doesn't do this itself: without it right-click
    -- (use / equip) and dragging are ignored. EllesmereUIBags does the same.
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    local o = {}
    o.bg = b:CreateTexture(nil, "BACKGROUND", nil, -1)
    o.bg:SetAllPoints()
    o.bg:SetTexture("Interface\\PaperDoll\\UI-Backpack-EmptySlot")
    o.ilvl = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    o.ilvl:SetPoint("TOPLEFT", 2, -2)
    o.boe = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    o.boe:SetPoint("BOTTOMLEFT", 2, 2)
    o.boe:SetText("BoE")
    o.boe:SetTextColor(0.4, 0.8, 1)
    o.coin = b:CreateTexture(nil, "OVERLAY", nil, 2) -- in the BoE label's corner, and instead of it
    o.coin:SetSize(13, 13)
    o.coin:SetPoint("BOTTOMLEFT", 2, 2)
    o.coin:SetTexture("Interface\\MoneyFrame\\UI-GoldIcon")
    o.coin:Hide()
    o.up = b:CreateTexture(nil, "OVERLAY", nil, 2)
    o.up:SetSize(14, 14)
    o.up:SetPoint("TOPRIGHT", -1, -1)
    if not pcall(o.up.SetAtlas, o.up, "bags-greenarrow") then
        o.up:SetColorTexture(0.2, 0.9, 0.2, 0.9)
        o.up:SetSize(6, 6)
    end
    -- category colour dot (One Bag and By Bag views)
    o.dotRing = Disc(b:CreateTexture(nil, "OVERLAY", nil, 3), 0, 0, 0)
    o.dotRing:SetSize(11, 11)
    o.dotRing:SetPoint("TOPLEFT", -3, 3)
    o.dot = Disc(b:CreateTexture(nil, "OVERLAY", nil, 4))
    o.dot:SetSize(8, 8)
    o.dot:SetPoint("CENTER", o.dotRing)
    -- whose post it's in: lit up in their class colour, with their class icon
    o.mail = ns.ItemHighlight(b)
    o.lock = ns.LockBadge(b)
    overlay[b] = o

    -- Shortcuts run before Blizzard's own click handling, which stays untouched.
    -- (Ctrl+click on gear may also open the dressing room: that's Blizzard's.)
    b:HookScript("PreClick", function(self, mouse)
        if CursorHasItem() then return end
        -- At the Auction House, modified clicks belong to whatever auction
        -- addon you use, so dbag's shortcuts pause there
        if ahOpen then return end
        -- which click does what is chosen in settings (Logic.ShortcutFor)
        local ctrl = IsControlKeyDown()
        local action = Logic.ShortcutFor(dbagDB.keys, mouse, ctrl, IsAltKeyDown(), IsShiftKeyDown())
        -- the Mail to Alt click with Shift held as well: choose who, not the alt you last picked
        local choose = false
        if not action and IsShiftKeyDown() and Logic.ShortcutFor(dbagDB.keys, mouse, ctrl, IsAltKeyDown(), false) == "mail" then
            action, choose = "mail", true
        end
        if not action then return end
        if ctrl and mouse == "LeftButton" then
            ctrlShortcut, dressUpWasOpen = true, DressUpFrame and DressUpFrame:IsShown() or false
        end
        ns.ToggleAssign(self:GetParent():GetID(), self:GetID(), action, choose)
    end)
    b:HookScript("PostClick", function(_, mouse)
        -- Using a camp item (sleeping bag, campfire, tent...) starts placing
        -- it, and while placing, the game sends clicks to the world even over
        -- addon windows. So dbag closes and leaves the spot clear.
        if dbagDB.closeOnPlace and mouse == "RightButton" and not IsModifierKeyDown() and not InCombatLockdown() then
            local info = GetContainerItemInfo(bag, slot)
            if info and Logic.CAMP_IDS[info.itemID] then
                C_Timer.After(0, function() if not InCombatLockdown() then main:Hide() end end)
            end
        end
        if not ctrlShortcut then return end
        ctrlShortcut = false
        if not dressUpWasOpen and DressUpFrame and DressUpFrame:IsShown() then HideUIPanel(DressUpFrame) end
    end)
    b:HookScript("OnEnter", function(self)
        local ov = overlay[self]
        if not (ov and ov.hasItem) then return end
        if dbagDB.newGlow and C_NewItems then
            -- (each button belongs to one bag slot, so bag and slot are this button's)
            if C_NewItems.IsNewItem(bag, slot) then
                C_NewItems.RemoveNewItem(bag, slot)
                if self.NewItemTexture then self.NewItemTexture:Hide() end
            end
        end
    end)
    buttons[bag][slot] = b
    return b
end

-- Builds a button for every bag slot ahead of time, out of combat, so
-- opening your bags mid-fight never has to create one.
local function WarmButtons()
    if not main or snap then return end
    if InCombatLockdown() then pendingCombat = true; return end -- after a /reload mid-fight: made when the fight ends
    for _, bag in ipairs(GetBagList()) do
        for slot = 1, SlotCount(bag) do GetButton(bag, slot) end
    end
end

-- Search (the keyword rules are in Logic.lua)
local searchWords = {}
local function Matches(e)
    return Logic.Matches(e, searchWords, filter, WornLevel)
end

-- Blizzard's item buttons carry a "new item" glow that the default bags
-- switch on and off themselves. dbag must do the same, or the glow stays
-- on (empty slots, and every item after a reload).
local function UpdateNewGlow(b, e)
    local isNew = dbagDB.newGlow and e.info and C_NewItems and C_NewItems.IsNewItem(e.bag, e.slot)
    if b.NewItemTexture then
        if isNew then
            local atlas = NEW_ITEM_ATLAS_BY_QUALITY and NEW_ITEM_ATLAS_BY_QUALITY[e.info.quality or 1]
            if atlas then b.NewItemTexture:SetAtlas(atlas) end
            b.NewItemTexture:Show()
        else
            b.NewItemTexture:Hide()
        end
    end
    if b.BattlepayItemTexture then b.BattlepayItemTexture:Hide() end
    for _, key in ipairs({ "flashAnim", "newitemglowAnim" }) do
        local anim = b[key]
        if anim then
            if isNew then if not anim:IsPlaying() then anim:Play() end else anim:Stop() end
        end
    end
end

-- Use the button's own methods (as EllesmereUIBags does on Forever) rather
-- than the old global helpers, which store values on the button themselves.
local function SetTexture_(b, t)
    if b.SetItemButtonTexture then b:SetItemButtonTexture(t) else SetItemButtonTexture(b, t) end
end
local function SetCount_(b, n)
    if b.SetItemButtonCount then b:SetItemButtonCount(n) else SetItemButtonCount(b, n) end
end
local function SetQuality_(b, q, link)
    if b.SetItemButtonQuality then b:SetItemButtonQuality(q, link) else SetItemButtonQuality(b, q, link) end
end

-- Bumped whenever something other than the item itself could change how a
-- button looks (settings, gear you're wearing); see the skip check below
local lookStamp = 0
ns.BumpLook = function() lookStamp = lookStamp + 1 end

local function UpdateButton(b, e, showDot)
    local info, f = e.info, e.f
    local o = overlay[b]
    o.hasItem = info ~= nil
    -- Skip the work if this button already shows exactly this: same item,
    -- count, lock, binding and section, same view, filter and search
    local who = info and ns.MailWho(e.bag, e.slot, info.itemID)
    local key = (info and (info.hyperlink .. "|" .. (info.stackCount or 1) .. "|" .. tostring(info.isLocked)
        .. "|" .. tostring(info.isBound) .. "|" .. tostring(e.cat)) or "empty")
        .. "|" .. tostring(showDot) .. "|" .. tostring(filter) .. "|" .. searchText .. "|" .. lookStamp .. "|" .. tostring(who) .. "|" .. tostring(e.locked)

    if o.key == key then return end
    o.key = key
    o.mail:Set(who)
    o.lock:SetShown(e.locked)
    SafeCall("new glow", UpdateNewGlow, b, e)
    if not info then
        SetTexture_(b, nil)
        SetCount_(b, 0)
        SetItemButtonDesaturated(b, false)
        SetQuality_(b, nil)
        o.ilvl:Hide(); o.up:Hide(); o.boe:Hide(); o.coin:Hide()
        o.dot:Hide(); o.dotRing:Hide()
        b:SetAlpha(filter and 0.5 or 1)
        return
    end
    SetTexture_(b, info.iconFileID)
    SetCount_(b, info.stackCount or 0)
    SetItemButtonDesaturated(b, info.isLocked)
    SetQuality_(b, info.quality, info.hyperlink)

    local cd = b.Cooldown or _G[b:GetName() .. "Cooldown"]
    if cd and CooldownFrame_Set then
        local start, duration, enable = C_Container.GetContainerItemCooldown(e.bag, e.slot)
        CooldownFrame_Set(cd, start or 0, duration or 0, enable)
    end

    local isGear = (f.classID == 2 or f.classID == 4) and f.equipLoc and EQUIP_SLOTS[f.equipLoc]
    local ilvl = isGear and (info.quality or 0) >= 1 and f.ilvl
    if ilvl and ilvl > 1 and dbagDB.showIlvl then
        o.ilvl:SetText(ilvl)
        local r, g, bl = C_Item.GetItemQualityColor(info.quality or 1)
        o.ilvl:SetTextColor(r, g, bl)
        o.ilvl:Show()
    else
        o.ilvl:Hide()
    end
    local worn = ilvl and dbagDB.showUpgrade and WornLevel(f.equipLoc)
    o.up:SetShown(worn and ilvl > worn and not e.locked and C_Item.IsUsableItem(info.itemID) ~= false or false)
    -- "BoE" only for gear that really binds when equipped and hasn't bound yet
    local boe = dbagDB.showBoe and isGear and f.bindType == 2 and not info.isBound
    if boe and C_Item.IsBound and ItemLocation then
        local ok, bound = pcall(C_Item.IsBound, ItemLocation:CreateFromBagAndSlot(e.bag, e.slot))
        if ok and bound then boe = false end
    end
    -- only what's in your bags sells: not the bank, nor another character's things
    local coin = not snap and e.bag >= 0 and e.bag <= (NUM_BAG_SLOTS or 4) and Logic.ShowsCoin(dbagDB, e.cat, e.locked)
    o.coin:SetShown(coin)
    o.boe:SetShown(boe and not coin and true or false)

    local col = showDot and ns.CAT_COLOR[e.cat]
    if col then o.dot:SetVertexColor(col[1], col[2], col[3], 1) end
    o.dot:SetShown(col and true or false)
    o.dotRing:SetShown(col and true or false)
    b:SetAlpha(Matches(e) and 1 or 0.2)
end

----------------------------------------------------------------------
-- Section headers: coloured stripe, round badge with the game icon
----------------------------------------------------------------------
local function AssignCursorItem(sectionId)
    local itemID = CursorItemID()
    if not itemID then return false end
    -- a stack you just split: put it down in a free slot rather than moving
    -- the item to this category (which would drop it back on its stack)
    if ns.PlaceSplit and ns.PlaceSplit(itemID) then return true end
    if Logic.PER_STACK[sectionId] and ns.IsLocked(itemID) then
        ClearCursor()
        ns.SayLocked(itemID)
        return true
    end
    if sectionId == "mail" and ns.lastPickup and C_Container.GetContainerItemID(ns.lastPickup[1], ns.lastPickup[2]) == itemID then
        local held = GetContainerItemInfo(ns.lastPickup[1], ns.lastPickup[2])
        if held and held.isBound then
            ClearCursor()
            print(TAG .. L["Soulbound, so it can't be posted."])
            return true
        end
    end
    -- Mail to Alt and Vendor: just the stack you picked up, which goes back in its slot
    if Logic.PER_STACK[sectionId] and ns.lastPickup and C_Container.GetContainerItemID(ns.lastPickup[1], ns.lastPickup[2]) == itemID then
        local bag, slot = ns.lastPickup[1], ns.lastPickup[2]
        ClearCursor()
        ns.Marks()[bag .. ":" .. slot] = { id = itemID, to = sectionId }
        print(TAG .. L["this stack of %s now shows in %s."]:format(C_Item.GetItemNameByID(itemID) or L["Item"], SECTION_BY_ID[sectionId].title))
        ns.RefreshAfterAssign()
        return true
    end
    dbagDB.assign[itemID] = sectionId
    Logic.ClearStackMark(ns.Marks(), ns.lastPickup, itemID) -- it's leaving Mail to Alt etc.
    ClearCursor()
    print(TAG .. L["%s now shows in %s."]:format(C_Item.GetItemNameByID(itemID) or L["Item"], SECTION_BY_ID[sectionId].title))
    ns.RefreshAfterAssign()
    return true
end

-- opts.assign: dropping items here assigns them; opts.plus: show a + slot
local function CreateSection(id, opts)
    local f = CreateFrame("Frame", nil, main)
    f:SetFrameLevel(main:GetFrameLevel() + 2)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function() if not dbagDB.locked then main:StartMoving() end end)
    f:SetScript("OnDragStop", function() main:GetScript("OnDragStop")(main) end)
    if opts.assign then
        f:SetScript("OnReceiveDrag", function() AssignCursorItem(id) end)
        f:SetScript("OnMouseUp", function() AssignCursorItem(id) end)
    end

    f.drop = f:CreateTexture(nil, "BACKGROUND")
    f.drop:SetPoint("TOPLEFT", -4, 2)
    f.drop:SetPoint("BOTTOMRIGHT", 4, -2)
    f.drop:Hide()

    -- header stripe and left bar
    f.stripe = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    f.stripe:SetPoint("TOPLEFT", 0, 0)
    f.stripe:SetPoint("TOPRIGHT", 0, 0)
    f.stripe:SetHeight(SECTION_H)
    f.bar = f:CreateTexture(nil, "BORDER")
    f.bar:SetPoint("TOPLEFT", 0, 0)
    f.bar:SetSize(3, SECTION_H)

    f.badgeBack = Disc(f:CreateTexture(nil, "ARTWORK", nil, 0), 0, 0, 0)
    f.badgeBack:SetSize(20, 20)
    f.badgeBack:SetPoint("LEFT", f, "TOPLEFT", 5, -SECTION_H / 2)
    f.badgeRing = Disc(f:CreateTexture(nil, "ARTWORK", nil, 1))
    f.badgeRing:SetSize(18, 18)
    f.badgeRing:SetPoint("CENTER", f.badgeBack)
    f.icon = Circle(f:CreateTexture(nil, "ARTWORK", nil, 2))
    f.icon:SetSize(15, 15)
    f.icon:SetPoint("CENTER", f.badgeBack)

    f.title = f:CreateFontString(nil, "OVERLAY")
    ns.Heading(f.title, 13)
    f.title:SetShadowColor(0, 0, 0, 1)
    f.title:SetShadowOffset(1, -1)
    f.title:SetPoint("LEFT", f.badgeBack, "RIGHT", 7, 0)
    f.count = ns.Text(f, "GameFontHighlightSmall")
    f.count:SetPoint("LEFT", f.title, "RIGHT", 6, 0)
    f.extra = ns.Text(f, "GameFontHighlightSmall")
    f.extra:SetPoint("RIGHT", f, "TOPRIGHT", -6, -SECTION_H / 2)

    if id == "vendor" then
        local sell = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        sell:SetSize(78, 20)
        sell:SetPoint("RIGHT", f, "TOPRIGHT", -4, -SECTION_H / 2)
        sell:SetText(L["Sell"])
        sell:SetScript("OnClick", function() ns.SellVendor() end)
        ns.ButtonFace(sell, { symbol = "Sell" })
        f.extra:ClearAllPoints()
        f.extra:SetPoint("RIGHT", sell, "LEFT", -8, 0)
        f.sell = sell
    end

    if opts.plus then
        local plus = CreateFrame("Button", nil, f, "BackdropTemplate")
        plus:SetFrameLevel(f:GetFrameLevel() + 1)
        plus:RegisterForClicks("LeftButtonUp")
        plus:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
        plus:SetBackdropColor(0, 0, 0, 0.35)
        plus.label = ns.Text(plus, "GameFontHighlightLarge")
        plus.label:SetPoint("CENTER", 0, 1)
        plus.label:SetText("+")
        plus:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
        plus:SetScript("OnClick", function() AssignCursorItem(id) end)
        plus:SetScript("OnReceiveDrag", function() AssignCursorItem(id) end)
        TooltipOn(plus, function() return L["Add to %s"]:format(SECTION_BY_ID[id].title) end,
            L["Drag an item here to keep it in this section."])
        f.plus = plus
    end
    f.empty = {}

    -- colours: `color` is the category colour (or the theme accent for bags)
    function f:Paint(color, iconPath, title)
        local t = ns.Theme()
        -- skip repainting a header that already looks right (most redraws)
        local key = t.id .. "|" .. tostring(iconPath) .. "|" .. title .. "|" .. color[1] .. color[2] .. color[3]
            .. "|" .. SECTION_H .. "|" .. (dbagDB.headerSize or 13)
        if self.paintKey == key then return end
        self.paintKey = key
        -- heading size (set in settings): the header grows with its text
        local hs, mid = dbagDB.headerSize or 13, -SECTION_H / 2
        ns.Heading(self.title, hs)
        self.stripe:SetHeight(SECTION_H)
        self.bar:SetSize(3, SECTION_H)
        self.badgeBack:SetSize(SECTION_H - 2, SECTION_H - 2)
        self.badgeBack:SetPoint("LEFT", self, "TOPLEFT", 5, mid)
        self.badgeRing:SetSize(SECTION_H - 4, SECTION_H - 4)
        self.icon:SetSize(SECTION_H - 7, SECTION_H - 7)
        local right = self.sell or self.send
        if right then right:SetPoint("RIGHT", self, "TOPRIGHT", -4, mid)
        else self.extra:SetPoint("RIGHT", self, "TOPRIGHT", -6, mid) end
        Gradient(self.stripe, "HORIZONTAL", color[1], color[2], color[3], 0.22, 0.02)
        self.bar:SetColorTexture(color[1], color[2], color[3], 1)
        self.badgeRing:SetVertexColor(color[1], color[2], color[3], 1)
        if not self.icon:SetTexture(iconPath) then self.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark") end
        self.title:SetText(title)
        -- light text with a dark shadow reads on every stripe colour; the
        -- category colour stays on the badge ring, the left bar and the stripe
        self.title:SetTextColor(t.text[1], t.text[2], t.text[3])
        self.count:SetTextColor(t.muted[1], t.muted[2], t.muted[3])
        self.extra:SetTextColor(t.muted[1], t.muted[2], t.muted[3])
        self.drop:SetColorTexture(color[1], color[2], color[3], 0.08)
        if self.plus then
            self.plus:SetBackdropBorderColor(color[1], color[2], color[3], 0.7)
            self.plus.label:SetTextColor(t.muted[1], t.muted[2], t.muted[3])
        end
    end
    return f
end

local function GetCatSection(id)
    if not catSections[id] then catSections[id] = CreateSection(id, { assign = true, plus = true }) end
    return catSections[id]
end

local function GetBagSection(bag)
    if not bagSections[bag] then bagSections[bag] = CreateSection("bag" .. bag, {}) end
    return bagSections[bag]
end

----------------------------------------------------------------------
-- Redraw. Entries and lists below are reused between redraws.
----------------------------------------------------------------------
local pool, poolUsed = {}, 0
local groups, perBag, allSlots, oneList = {}, {}, {}, {}
for _, def in ipairs(SECTIONS) do groups[def.id] = {} end

local function Entry(bag, slot, info, f, cat)
    poolUsed = poolUsed + 1
    local e = pool[poolUsed]
    if not e then e = {}; pool[poolUsed] = e end
    e.bag, e.slot, e.info, e.f, e.cat = bag, slot, info, f, cat
    e.locked = info ~= nil and (snap and (snap.rec.locked or {})[info.itemID] == true or not snap and ns.IsLocked(info.itemID))
    return e
end

local cols, size, rowH -- set at the start of each redraw
local drawn = {}       -- the last redraw's real columns and slot size
-- Fitting on screen: the smaller slot size to try next (from FinishLayout),
-- and the height of the last layout
local fitNext, fitLastH = nil, 0
local scan = {} -- totals from the last bag scan, shared by the pieces below
local ArtOverhang -- defined with FinishLayout
local contentX = PADDING -- where the item grid starts (moves right when the sidebar shows)
local needRetry, retries = false, 0

local function Place(frame, i, top, scale)
    scale = scale or 1 -- a scaled frame reads its offsets in its own, scaled units
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", main, "TOPLEFT",
        (contentX + ((i - 1) % cols) * rowH) / scale, (top - math.floor((i - 1) / cols) * rowH) / scale)
end

-- Blizzard's item button is drawn for 37 pixels: stretched, its icon grows
-- but its border and glow layers don't, leaving a ghost frame round the icon.
-- So it keeps its own size and the whole button is scaled instead.
local BUTTON_SIZE = 37

-- Draws a run of item buttons starting at `top`; returns rows used
local function DrawItems(list, top, showDot)
    for i, e in ipairs(list) do
        if snap then
            local g = ns.GhostButton()
            local scale = size / BUTTON_SIZE
            g:SetScale(scale)
            Place(g, i, top, scale)
            ns.UpdateGhost(g, e, showDot and ns.CAT_COLOR[e.cat])
            g:SetAlpha((not e.info or Matches(e)) and 1 or 0.2)
            if not e.info then g:SetAlpha(filter and 0.5 or 1) end
            g:Show()
        end
        local b = not snap and GetButton(e.bag, e.slot)
        if b then
        -- Blizzard's item button has a fixed frame level (10) that doesn't follow
        -- its window, so a window in the HIGH strata (levels start near 100) sat
        -- on top of it and took the clicks. Keep each button just above the
        -- section drop zones (+2) and below the sidebar and tabs (+12).
        b:SetFrameLevel(main:GetFrameLevel() + 9)
        local scale = size / BUTTON_SIZE
        b:SetSize(BUTTON_SIZE, BUTTON_SIZE)
        b:SetScale(scale)
        Place(b, i, top, scale)
        UpdateButton(b, e, showDot)
        b:Show()
        if ns.Picking() then ns.CoverForPicking(b, e) else ns.CoverLocked(b, e) end
        end
    end
    return math.ceil(#list / cols)
end

local function ShowSection(sec, y, rows)
    local h = SECTION_H + HEAD_GAP + rows * rowH - SPACING
    sec:ClearAllPoints()
    sec:SetPoint("TOPLEFT", main, "TOPLEFT", contentX, y)
    sec:SetPoint("TOPRIGHT", main, "TOPRIGHT", -PADDING, y)
    sec:SetHeight(h)
    sec:Show()
    return y - h - SECTION_GAP
end

-- The redraw is split into pieces: Lua allows a function at most 60
-- outside variables, and one big redraw function went over that limit.
local fullHeight = {} -- window height per view with no filter on

-- Pin the window by its top-left corner, so when its height changes it grows
-- or shrinks at the bottom and the tabs, sidebar and search stay put.
local pinnedOnce = false -- the first redraw re-pins the saved spot onto whole pixels
local function PinTop(force)
    local p, _, rp = main:GetPoint()
    if not force and pinnedOnce and p == "TOPLEFT" and rp == "BOTTOMLEFT" then return end
    pinnedOnce = true
    local l, t = main:GetLeft(), main:GetTop()
    if not (l and t) then return end
    -- land on whole screen pixels: text placed between pixels is drawn blurred
    if PixelUtil and PixelUtil.GetNearestPixelSize then
        local scale = main:GetEffectiveScale()
        l, t = PixelUtil.GetNearestPixelSize(l, scale), PixelUtil.GetNearestPixelSize(t, scale)
    end
    main:ClearAllPoints()
    main:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l, t)
    dbagDB.point = { "TOPLEFT", "BOTTOMLEFT", l, t }
end

-- The details of a saved item, looked up once per slot (cleared with the
-- snapshot). Saved bags keep only item strings, so the name (for search),
-- quality and icon come from the game; until it has them, the slot is
-- looked up again on a later redraw.
local snapInfo = setmetatable({}, { __mode = "k" })
local function SnapItemInfo(container, slot)
    local cache = snapInfo[container]
    if not cache then cache = {}; snapInfo[container] = cache end
    local info = cache[slot]
    if info then return info end
    local str, count, bound = Logic.SavedSlot(container, slot)
    if not str then return nil end
    local id = Logic.ItemIDOf(str)
    local _, link, quality, _, _, _, _, _, _, icon = C_Item.GetItemInfo(str)
    info = { itemID = id, hyperlink = link or str, stackCount = count, isBound = bound,
        quality = quality, iconFileID = icon or (id and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) }
    if link then cache[slot] = info end
    return info, link ~= nil
end

-- One saved slot for "Who's got it?" (Elsewhere.lua), if it matches the search:
-- as Logic.FindElsewhere wants it. Second value: true when the game hasn't sent
-- the item's details yet, so it's worth looking again.
local savedEntry = {}
-- any: whatever the search says
function ns.SearchSaved(container, slot, rec, any)
    local info, known = SnapItemInfo(container, slot)
    if not info then return nil end
    if known == false then return nil, true end
    local e = savedEntry
    e.info, e.f = info, Facts(info.hyperlink)
    e.cat = Shown(Logic.Categorize(info, e.f, { inReagentBag = container.reagent, vendorRule = VendorRule(),
        locked = rec.locked and rec.locked[info.itemID] }, dbagDB.assign, SectionExists))
    if not any and not Logic.Matches(e, searchWords, filter, WornLevel) then return nil end
    return { itemID = info.itemID, item = Logic.ItemKey((Logic.SavedSlot(container, slot))), link = info.hyperlink, name = info.hyperlink:match("%[(.-)%]") or "?",
        icon = info.iconFileID, quality = info.quality, count = info.stackCount or 1, bound = info.isBound }
end
function ns.SearchText() return searchText end
function ns.FilterTitle() return filter and SECTION_BY_ID[filter] and SECTION_BY_ID[filter].title or nil end

-- Fills the same lists as ScanBags, from a saved snapshot
local function ScanSnapshot()
    local ammo, vendorValue = { arrows = 0, bullets = 0, rounds = 0 }, 0
    for i, b in ipairs(snap.bags) do
        local bag = SNAP_BAG + i
        perBag[bag] = perBag[bag] or {}
        local list = perBag[bag]
        for slot = 1, b.size or 0 do
            local info, known = SnapItemInfo(b, slot)
            if known == false then needRetry = true end
            local e
            if info then
                local f = Facts(info.hyperlink)
                local cat = Shown(Logic.Categorize(info, f, { inReagentBag = b.reagent, vendorRule = VendorRule(),
                    locked = snap.rec.locked and snap.rec.locked[info.itemID] }, dbagDB.assign, SectionExists))
                e = Entry(bag, slot, info, f, cat)
                local g = groups[cat]
                g[#g + 1] = e
                local count = info.stackCount or 1
                if f.classID == 6 then
                    local kind = Logic.AmmoKind(f.subclassID)
                    ammo[kind] = ammo[kind] + count
                end
                if cat == "vendor" then vendorValue = vendorValue + (f.sell or 0) * count end
            else
                e = Entry(bag, slot, nil, nil, nil)
            end
            list[#list + 1] = e
            allSlots[#allSlots + 1] = e
        end
    end
    local used, total = Logic.SnapshotCounts(snap.bags)
    scan.free, scan.total, scan.ammo = total - used, total, ammo
    scan.vendorValue, scan.dragging = vendorValue, false
end

-- Free space per bag after a scan: ordinary bags count as loot space,
-- special bags (quiver, ammo pouch, reagent bag...) are kept apart
local spaceBags, generalBag = {}, {}
local LOW_SPACE = { 0.9, 0.25, 0.2 } -- footer bar when nearly full (the number shows it too)
local function ComputeSpace()
    local reagent = Enum.BagIndex and Enum.BagIndex.ReagentBag
    local keyring = Enum.BagIndex and Enum.BagIndex.Keyring
    wipe(spaceBags); wipe(generalBag)
    for _, bag in ipairs(bagList) do
        local list, used = perBag[bag] or {}, 0
        for _, e in ipairs(list) do if e.info then used = used + 1 end end
        -- ordinary space: any bag that takes any item (the backpack and the
        -- bank's own slots always do), but not the Reagent Bag or keyring
        local isGeneral
        if not snap then
            local _, family = C_Container.GetContainerNumFreeSlots(bag)
            isGeneral = (bag == 0 or bag == (Enum.BagIndex and Enum.BagIndex.Bank or -1) or family == 0) and bag ~= reagent and bag ~= keyring
        else
            local b = snap.bags[bag - SNAP_BAG] or {}
            isGeneral = not (b.special or b.reagent)
        end
        generalBag[bag] = isGeneral and true or nil
        local name, icon = BagNameAndIcon(bag)
        spaceBags[#spaceBags + 1] = { id = bag, size = #list, used = used, general = isGeneral, name = name, icon = icon }
    end
    scan.space = Logic.SpaceSummary(spaceBags)
end

-- Splitting a stack leaves the split part on the cursor. The Categories view
-- has no real empty slots to drop it in, so dropping it anywhere on a section
-- puts it in the first free slot of an ordinary bag.
local splitItem
hooksecurefunc(C_Container, "PickupContainerItem", function(bag, slot)
    if CursorHasItem() then ns.lastPickup = { bag, slot } end
end)
if C_Container.SplitContainerItem then
    hooksecurefunc(C_Container, "SplitContainerItem", function(bag, slot)
        splitItem = C_Container.GetContainerItemID(bag, slot)
    end)
end
local cursorWatch = CreateFrame("Frame")
pcall(cursorWatch.RegisterEvent, cursorWatch, "CURSOR_CHANGED")
cursorWatch:SetScript("OnEvent", function() if not CursorHasItem() then splitItem = nil end end)

function ns.PlaceSplit(itemID)
    if not splitItem or splitItem ~= itemID or snap then return false end
    splitItem = nil
    for _, bag in ipairs(bagList) do
        if generalBag[bag] then
            for slot = 1, SlotCount(bag) do
                if not C_Container.GetContainerItemInfo(bag, slot) then
                    C_Container.PickupContainerItem(bag, slot)
                    return true
                end
            end
        end
    end
    print(TAG .. L["no free bag space for that split, so it went back on its stack."])
    ClearCursor()
    return true
end

-- Footer tooltip: how full each special bag is (loot space is the footer number)
function ns.SpaceTooltip(owner)
    local sp = scan.space
    if not sp or (#sp.specials == 0 and not main.fitted) then return end
    GameTooltip:SetOwner(owner, "ANCHOR_TOP")
    GameTooltip:SetText(L["Bag space"], 1, 1, 1)
    if main.fitted then
        GameTooltip:AddLine(L["Fitted to your screen: %d columns, %dpx slots (your setting: %dpx)."]
            :format(cols, size, dbagDB.slotSize), 0.6, 0.8, 1, true)
    end
    for _, b in ipairs(sp.specials) do
        GameTooltip:AddDoubleLine(("|T%s:14:14:0:0|t %s"):format(b.icon or 134400, b.name or ""),
            L["%d of %d free"]:format(b.free, b.total), nil, nil, nil, 1, 1, 1)
    end
    GameTooltip:Show()
end

local function ScanBags()
    for _, bb in pairs(buttons) do for _, b in pairs(bb) do b:Hide() end end
    for _, s in pairs(catSections) do s:Hide() end
    for _, s in pairs(bagSections) do s:Hide() end
    for _, g in pairs(groups) do wipe(g) end
    for _, g in pairs(perBag) do wipe(g) end
    wipe(allSlots); wipe(wornCache); wipe(vendorList); wipe(ahList)
    poolUsed = 0
    if ns.HideGhosts then ns.HideGhosts() end
    ns.HidePickCovers()
    ns.HideLockCovers()
    if snap then needRetry = false; GetBagList(); ScanSnapshot(); ComputeSpace(); return end

    local dragging = CursorItemID() ~= nil
    local free, total, ammo, vendorValue = 0, 0, { arrows = 0, bullets = 0, rounds = 0 }, 0
    needRetry = false

    for _, bag in ipairs(GetBagList()) do
        local numSlots = SlotCount(bag)
        perBag[bag] = perBag[bag] or {}
        local list = perBag[bag]
        for slot = 1, numSlots do
            local info = GetContainerItemInfo(bag, slot)
            -- A just-looted item can arrive before its details: the slot has an
            -- item but no link yet. Fill the link in if we can, ask the game for
            -- the details, and look again shortly so it never stays hidden.
            if info and not info.hyperlink then
                info.hyperlink = C_Container.GetContainerItemLink(bag, slot)
                if info.itemID and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(info.itemID) end
                if not info.hyperlink and info.itemID then
                    info.hyperlink = "item:" .. info.itemID
                end
                needRetry = true
            end
            local e
            if info and info.hyperlink then
                local f = Facts(info.hyperlink)
                local ok, cat = pcall(Categorize, bag, slot, info, f)
                if not ok then Log("ERROR", "sorting %s failed: %s", info.hyperlink, tostring(cat)); cat = "misc" end
                e = Entry(bag, slot, info, f, cat)
                local g = groups[cat]
                g[#g + 1] = e
                local count = info.stackCount or 1
                if f.classID == 6 then
                    local kind = Logic.AmmoKind(f.subclassID)
                    ammo[kind] = ammo[kind] + count
                end
                if cat == "vendor" then
                    vendorValue = vendorValue + f.sell * count
                    if f.sell > 0 and not info.isLocked then vendorList[#vendorList + 1] = { bag, slot, info.itemID, quality = info.quality, gear = Logic.IsGear(f) } end
                end
            else
                e = Entry(bag, slot, nil, nil, nil)
                ns.Marks()[bag .. ":" .. slot] = nil -- the marked stack has gone (sold, mailed, moved)
            end
            list[#list + 1] = e
            allSlots[#allSlots + 1] = e
        end
        if bag >= 0 then
            free = free + (C_Container.GetContainerNumFreeSlots(bag) or 0)
            total = total + numSlots
        end
    end
    scan.free, scan.total, scan.ammo = free, total, ammo
    scan.vendorValue, scan.dragging = vendorValue, dragging
    ComputeSpace()
end

local function DrawCategorySection(def, y)
    local dragging, ammo = scan.dragging, scan.ammo
    local vendorValue = scan.vendorValue
    local items = groups[def.id]
    local filtered = filter and filter ~= def.id
    -- Picking up an item used to bring back every hidden empty section,
    -- which pushed everything (and the window) around. With the sidebar
    -- showing, its category names are the drop targets instead.
    local reveal = dragging and not dbagDB.sidebar
    if not (filtered or dbagDB.catHidden[def.id] or (#items == 0 and not reveal and dbagDB.hideEmpty and filter ~= def.id)) then
        local sec = GetCatSection(def.id)
        sec:Paint(ns.CAT_COLOR[def.id], def.icon, def.title)
        sec.count:SetText("(" .. #items .. ")")
        sec.drop:SetShown(dragging and not snap)
        if def.id == "ammo" then
            local words = { arrows = L["%s arrows"], bullets = L["%s bullets"], rounds = L["%s rounds"] }
            local parts = {}
            for _, part in ipairs(Logic.AmmoParts(ammo)) do
                parts[#parts + 1] = words[part[2]]:format(BreakUpLargeNumbers(part[1]))
            end
            sec.extra:SetText(table.concat(parts, " · "))
        elseif def.id == "vendor" then
            sec.extra:SetText(#items > 0 and (L["Sells for "] .. Money(vendorValue)) or "")
            sec.sell:SetEnabled(not snap and MerchantFrame and MerchantFrame:IsShown() and #vendorList > 0)
        else
            sec.extra:SetText("")
        end

        local top = y - SECTION_H - HEAD_GAP
        local n = #items
        DrawItems(items, top, false)
        -- the + slot (drop an item here) takes the place after the items,
        -- except in a saved view, where nothing can be put in
        local plusSlot = snap and 0 or 1
        local rows = math.max(1, math.ceil((n + plusSlot) / cols))
        sec.plus:SetSize(size, size)
        Place(sec.plus, n + 1, top)
        sec.plus:SetShown(not snap)
        local fill = dbagDB.showEmptySlots and (rows * cols - n - plusSlot) or 0
        for k = 1, math.max(fill, #sec.empty) do
            local tex = sec.empty[k]
            if k <= fill then
                if not tex then
                    tex = sec:CreateTexture(nil, "BACKGROUND", nil, 2)
                    tex:SetTexture("Interface\\PaperDoll\\UI-Backpack-EmptySlot")
                    tex:SetVertexColor(1, 1, 1, 0.35)
                    sec.empty[k] = tex
                end
                tex:SetSize(size, size)
                Place(tex, n + plusSlot + k, top)
                tex:Show()
            elseif tex then
                tex:Hide()
            end
        end
        y = ShowSection(sec, y, rows)
    end
    return y
end

-- Painted themes: dbag's own parts never touch the artwork. Logic.ArtLayout
-- works out, from the art's measurements, where the title-bar buttons and
-- footer can go, and how much taller the window needs to be so the items
-- end clear of the frame; too narrow a window is widened to the theme's
-- minimum. The tests check every theme at many window sizes.
local ART_K = { BORDER = BORDER, TITLE_H = TITLE_H, PADDING = PADDING, HEADER_H = HEADER_H,
    SIDE_BOTTOM = FOOTER_H + 8, buttonsW = 161, footerLeftW = 230, footerRightW = 130, textH = 12, gap = 3,
    rowW = 540 } -- the view tabs, Bags/Bank and character picker together
-- The tabs row in its usual place, below the title bar. In Blizzard's frame
-- the buttons sit at the end of that row, as on painted themes, the X last
-- (Logic.PlainTop, for a window w wide). Too narrow, and they're all in the title bar.
local TOOLBAR_Y = -(BORDER + TITLE_H + 12)
local function PlaceToolbar(w)
    if not main.tabBox then return end
    local native = main.native and main.native:IsShown() and main.native
    local rowX, rowY, room = PADDING, -TOOLBAR_Y, nil
    if native then
        local _
        rowX, rowY, _, room = Logic.PlainTop(w, ART_K)
    end
    main.tabBox:ClearAllPoints()
    main.tabBox:SetPoint("TOPLEFT", rowX, -rowY)
    scan.barRoom = room -- nil: the buttons are in the title bar, away from the tabs
    if native then
        local close = main.closeButton
        close:ClearAllPoints()
        if room then close:SetPoint("RIGHT", main, "TOPRIGHT", -PADDING, -rowY - 15) -- half the tabs' height
        elseif native.CloseButton then close:SetPoint("CENTER", native.CloseButton, "CENTER") -- where the game's X would be
        else close:SetPoint("TOPRIGHT", -3, -1) end
    end
    main.gear:ClearAllPoints() -- the other buttons follow the cog, which follows the X
    main.gear:SetPoint("RIGHT", main.closeButton, "LEFT", -3, 0)
end
local artCache = setmetatable({}, { __mode = "k" }) -- per theme: minimum width, and layouts by size
local function ArtMinW(set)
    local c = artCache[set]
    if not c then c = { minW = set.minWidth or Logic.ArtMinWidth(set, 800, ART_K) }; artCache[set] = c end
    return c.minW, c
end
local function PlaceForArt(set, w, h)
    local _, c = ArtMinW(set)
    w = math.max(w, c.minW)
    local key = w .. "x" .. h
    local lay = c[key]
    if lay == nil then lay = Logic.ArtLayout(set, w, h, ART_K) or false; c[key] = lay end
    if not lay then PlaceToolbar(w); return w, h end -- only with a very long tabs row; keep the usual places
    -- the same places on every painted theme (Logic.ART_TOP), so nothing
    -- moves when you switch
    main.closeButton:ClearAllPoints()
    main.closeButton:SetPoint("RIGHT", main, "TOPRIGHT", -lay.closeOffset, -lay.buttonsY)
    main.tabBox:ClearAllPoints()
    main.tabBox:SetPoint("LEFT", main, "TOPLEFT", lay.rowX, -lay.rowY)
    scan.barRoom = w - lay.closeOffset - ART_K.buttonsW - lay.rowX - ART_K.rowW
    main.usedText:ClearAllPoints()
    main.usedText:SetPoint("BOTTOMLEFT", lay.footerLeft, lay.footerY)
    main.money:ClearAllPoints()
    main.money:SetPoint("BOTTOMRIGHT", -lay.footerRight, lay.footerY)
    if main.side then main.side:SetPoint("BOTTOMLEFT", PADDING, ART_K.SIDE_BOTTOM + lay.extraBottom) end
    return w, h + lay.extraBottom
end

-- How far a painted frame's art (crests, banners, quivers) reaches beyond
-- the window on each side. The window must leave room for it on screen,
-- both when fitting and when it's kept on screen while dragged.
local noOverhang = { left = 0, right = 0, top = 0, bottom = 0 }
local overhangs = {}
ArtOverhang = function()
    local art = main.art
    if not art then main:SetClampRectInsets(-24, 0, 24, 0); return noOverhang end
    local o = overhangs[art]
    local L0, R0, T0, B0 = main:GetLeft(), main:GetRight(), main:GetTop(), main:GetBottom()
    if not o and L0 then
        o = { left = 0, right = 0, top = 0, bottom = 0 }
        for _, r in ipairs({ art:GetRegions() }) do
            if r:IsShown() and r:GetLeft() then
                o.left = math.max(o.left, L0 - r:GetLeft())
                o.right = math.max(o.right, r:GetRight() - R0)
                o.top = math.max(o.top, r:GetTop() - T0)
                o.bottom = math.max(o.bottom, B0 - r:GetBottom())
            end
        end
        for k, v in pairs(o) do o[k] = math.ceil(v) end
        overhangs[art] = o
    end
    o = o or noOverhang
    main:SetClampRectInsets(-math.max(24, o.left), o.right, math.max(24, o.top), -o.bottom)
    return o
end

-- The room on screen for the window, in its own units
local function ScreenRoom()
    local ui, me, over = UIParent:GetEffectiveScale(), main:GetEffectiveScale(), ArtOverhang()
    return UIParent:GetWidth() * ui / me - 16 - over.left - over.right,
        UIParent:GetHeight() * ui / me - 16 - over.top - over.bottom, over
end

-- As many columns as this character's biggest bag has slots. The same whatever
-- is showing (the bank, another character), so the window doesn't jump about.
local bagSizes = {}
local function WantedColumns()
    wipe(bagSizes)
    for bag = 0, (NUM_BAG_SLOTS or 4) do bagSizes[#bagSizes + 1] = GetContainerNumSlots(bag) or 0 end
    local reagent = Enum.BagIndex and Enum.BagIndex.ReagentBag
    if reagent then bagSizes[#bagSizes + 1] = GetContainerNumSlots(reagent) or 0 end
    return Logic.WidestBag(bagSizes)
end

-- The Armory button: at the foot of the list, or beside the free space when the list is hidden
local function PlaceArmory()
    local b = main.wardrobe
    if not b then return end
    b:SetShown(ns.GearSetsOn ~= nil and ns.GearSetsOn())
    if not b:IsShown() then return end
    b:ClearAllPoints()
    if dbagDB.sidebar and main.side then
        b:SetWidth(SIDEBAR_W - 12)
        b:SetPoint("BOTTOM", main.side, "BOTTOM", 0, 6)
    else
        b:SetWidth(90)
        b:SetPoint("LEFT", main.specialText, "RIGHT", 12, 0)
    end
    b.face:Paint(ns.Theme())
end

local function FinishLayout(y)
    local sideH = dbagDB.sidebar and (headerH + (#SECTIONS + 1) * SIDE_ROW + 16 + FOOTER_H + BORDER
        + (ns.SideExtraHeight and ns.SideExtraHeight() or 0)
        + (ns.GearSetsOn and ns.GearSetsOn() and ARMORY_H + 8 or 0)) or 0
    -- While a filter is on, keep the height the window had showing everything,
    -- so the sidebar and tabs don't jump about; only the sections shrink.
    local h = math.max(-y + FOOTER_H + BORDER, sideH)
    local view = dbagDB.view
    if filter then
        h = math.max(h, fullHeight[view] or 0)
    else
        fullHeight[view] = h
    end
    local w = contentX + cols * rowH - SPACING + PADDING
    local plainH = h
    if main.art then w, h = PlaceForArt(main.art.set, w, h) else PlaceToolbar(w) end
    -- too tall for the screen? Work out smaller slots for Refresh to try
    -- instead. The window is sized either way.
    local _, maxH, over = ScreenRoom()
    fitNext, fitLastH = Logic.FitSlots(size, h, maxH, 24), h
    -- what Auto-size needs: the window besides its item grid, and the room
    -- on screen at 100% scale (KAN-52)
    -- Nothing here depends on the window's current size or view, so asking
    -- again gives the same answer. All three views share the columns and
    -- slot size, so it sizes for the tallest of them.
    local cat, perBagN, oneN = {}, {}, 0
    for _, def in ipairs(SECTIONS) do -- Categories, as DrawCategorySection shows them
        local n = #groups[def.id]
        if not (dbagDB.catHidden[def.id] or (n == 0 and dbagDB.hideEmpty)) then cat[#cat + 1] = n end
    end
    for _, bag in ipairs(bagList) do -- By Bag: every slot of each bag
        local list = perBag[bag]
        if list and #list > 0 then perBagN[#perBagN + 1] = #list end
    end
    for _, e in ipairs(allSlots) do -- One Bag: items, then the general bags' empty slots
        if e.info or generalBag[e.bag] then oneN = oneN + 1 end
    end
    scan.fit = {
        columns = scan.columns,
        views = { { counts = cat, plus = 1 }, { counts = perBagN, plus = 0 },
            { counts = { oneN }, plus = 0, perSection = 2 * SPACING - SECTION_GAP } }, -- One Bag has no heading
        spacing = SPACING,
        perSection = SECTION_H + HEAD_GAP + SECTION_GAP,
        chromeW = contentX + PADDING, chromeH = FOOTER_H + BORDER + (h - plainH),
        headerH = HEADER_H, topFor = ns.TopFor,
        sideH = sideH > 0 and (sideH - headerH) or 0,
        artMinW = main.art and (ArtMinW(main.art.set)) or 0,
        roomW = UIParent:GetWidth() - 16 - over.left - over.right,
        roomH = UIParent:GetHeight() - 16 - over.top - over.bottom,
    }
    main:SetSize(w, h)
    PinTop()
    ns.FitSearchBar()
    -- sidebar counts
    if main.side then
        main.side:SetShown(dbagDB.sidebar)
        PlaceArmory()
        local all = 0
        for _, def in ipairs(SECTIONS) do
            local n = #groups[def.id]
            all = all + n
            main.side.rows[def.id].count:SetText(n > 0 and n or "")
        end
        main.side.rows.all.count:SetText(all)
        for _, row in pairs(main.side.rows) do row:Paint() end
        if ns.GlowAlts then ns.GlowAlts(scan.dragging and not snap) end
    end
    -- footer: free loot space, then each special bag's free slots by its icon
    local sp = scan.space
    if sp then
        main.usedText:SetText(L["%d free"]:format(sp.free))
        main.usedBar:SetMinMaxValues(0, math.max(sp.total, 1))
        main.usedBar:SetValue(sp.used)
        local low = Logic.SpaceLow(sp.free, sp.total)
        local c = low and LOW_SPACE or ns.Theme().accent
        main.usedBar:SetStatusBarColor(c[1], c[2], c[3])
        local parts = {}
        for _, b in ipairs(sp.specials) do
            parts[#parts + 1] = ("|T%s:16:16:0:0|t %d"):format(b.icon or 134400, b.free)
        end
        main.specialText:SetText(table.concat(parts, "  "))
    end
    main.money:SetText(Money(snap and snap.rec.gold or GetMoney()))

    WarmButtons() -- top up the button pool for empty slots and new bags (no-op in combat)
    if needRetry and retries < 10 then
        retries = retries + 1
        Log("INFO", "an item's details hadn't loaded yet; redrawing again shortly")
        C_Timer.After(0.5, RequestRefresh)
    elseif not needRetry then
        retries = 0
    end
end

local function Refresh()
    if not main or not main:IsShown() then return end
    local t0 = debugprofilestop()
    local view = dbagDB.view
    ScanBags()
    size, scan.columns = dbagDB.slotSize, WantedColumns()
    local fitTries, prevH = 0, math.huge
    repeat -- lays out once; again with smaller slots if it ran off the screen
    SECTION_H = math.max(22, (dbagDB.headerSize or 13) + 9)
    rowH = size + SPACING
    contentX = PADDING + (dbagDB.sidebar and (SIDEBAR_W + SIDE_GAP) or 0)
    cols = Logic.FitColumns(scan.columns, (ScreenRoom()) - contentX - PADDING, size, SPACING)
    headerH = HEADER_H
    -- how wide the tabs, Bags/Bank and character picker really are (the
    -- picker follows the character's name); a change means working the
    -- painted tops out again
    if main.tabBox then
        local sw, pw = main.viewSwitch and main.viewSwitch:GetWidth() or 0, main.charPicker and main.charPicker:GetWidth() or 0
        local rowW = math.ceil((main.tabBox:GetWidth() + 18 + sw + (main.pickerGap or 8) + pw) / 10) * 10
        if rowW ~= ART_K.rowW then
            ART_K.rowW = rowW
            for _, s in pairs(ns.ART_SETS or {}) do s._topK = nil end
            for s in pairs(artCache) do artCache[s] = nil end
        end
    end
    local artTop -- a painted theme's top: the same places on every theme (Logic.ArtTopRow)
    if main.art then
        local set = main.art.set
        local tw = math.max(contentX + cols * rowH - SPACING + PADDING, (ArtMinW(set)))
        artTop = Logic.ArtTopRow(set, tw, ART_K)
        -- note it in the report (/dbag report) when the top changes
        local note = ("%s: window %d wide, tabs row %d, %s"):format(tostring(set.folder) .. (set.mini and " (minimalist)" or ""), tw, ART_K.rowW,
            artTop and ("items from " .. artTop.headerH)
                or "no room for the usual top at this width")
        if note ~= lastTopNote then lastTopNote = note; Log("INFO", "%s", note) end
    end
    if artTop then headerH = artTop.headerH
    elseif not main.art then headerH = ns.TopFor(contentX + cols * rowH - SPACING + PADDING) end
    ns.PaintMailCount()
    if main.side then main.side:SetPoint("TOPLEFT", PADDING, -headerH) end
    local y = -headerH
    if main.banner then -- "view only" banner above the sections, for saved views
        main.banner:ClearAllPoints()
        main.banner:SetPoint("TOPLEFT", main, "TOPLEFT", contentX, y)
        main.banner:SetPoint("TOPRIGHT", main, "TOPRIGHT", -PADDING, y)
        main.banner:SetShown(snap ~= nil)
        if snap then y = y - main.banner:GetHeight() - SECTION_GAP end
    end
    if main.bankBar and ns.UpdateBankBar and ns.UpdateBankBar() then -- bank bag slots, at the bank
        main.bankBar:ClearAllPoints()
        main.bankBar:SetPoint("TOPLEFT", main, "TOPLEFT", contentX, y)
        main.bankBar:SetPoint("TOPRIGHT", main, "TOPRIGHT", -PADDING, y)
        y = y - main.bankBar:GetHeight() - SECTION_GAP
    end
    local strip = ns.UpdateStrip(main) -- what an alt has asked for, or choosing items to lock
    if strip then
        strip:ClearAllPoints()
        strip:SetPoint("TOPLEFT", main, "TOPLEFT", contentX, y)
        strip:SetPoint("TOPRIGHT", main, "TOPRIGHT", -PADDING, y)
        y = y - strip:GetHeight() - SECTION_GAP
    end
    local t = ns.Theme()

    if view == "onebag" then
        -- Items first (in bag order), then every empty slot: special bags
        -- (quiver, Reagent Bag) keep their own empty slots, which would
        -- otherwise show up as gaps between your items
        -- Your items, then only the free space in your ordinary bags: a
        -- special bag's empty slots (quiver, ammo pouch, reagent bag) can't
        -- take loot, so they're left out here and counted in the footer
        wipe(oneList)
        for _, e in ipairs(allSlots) do if e.info then oneList[#oneList + 1] = e end end
        for _, e in ipairs(allSlots) do if not e.info and generalBag[e.bag] then oneList[#oneList + 1] = e end end
        y = y - DrawItems(oneList, y, true) * rowH - SECTION_GAP + SPACING

    elseif view == "bags" then
        for _, bag in ipairs(bagList) do
            local list = perBag[bag]
            if #list > 0 then
                local sec = GetBagSection(bag)
                local name, icon = BagNameAndIcon(bag)
                sec:Paint(t.accent, icon, name)
                local used = 0
                for _, e in ipairs(list) do if e.info then used = used + 1 end end
                sec.count:SetText(L["%d / %d slots"]:format(used, #list))
                sec.extra:SetText("")
                local rows = DrawItems(list, y - SECTION_H - HEAD_GAP, true)
                y = ShowSection(sec, y, rows)
            end
        end

    else -- categories
        for _, def in ipairs(SECTIONS) do
            y = DrawCategorySection(def, y)
        end
    end
    FinishLayout(y)
    fitTries = fitTries + 1
    local again = fitNext ~= nil and fitTries < 8 and fitLastH < prevH
    if again then prevH, size = fitLastH, fitNext end
    until not again
    main.fitted = size ~= dbagDB.slotSize or cols ~= scan.columns
    -- what was drawn, and for which settings (ns.ShownSize)
    drawn.cols, drawn.size, drawn.wanted = cols, size, scan.columns
    drawn.forSize, drawn.forScale = dbagDB.slotSize, dbagDB.scale
    if ns.OnRedraw then ns.OnRedraw() end

    local st, ms = ns.stats, debugprofilestop() - t0
    st.refreshes, st.lastMs, st.totalMs = st.refreshes + 1, ms, st.totalMs + ms
    if ms > st.maxMs then st.maxMs = ms end
end

local pending = false
function RequestRefresh()
    ns.stats.requests = ns.stats.requests + 1
    if pending or not (main and main:IsShown()) then return end
    pending = true
    C_Timer.After(0, function()
        pending = false
        SafeCall("redraw", Refresh)
    end)
end

-- After you move an item between sections: redraw now, and again once the
-- game has finished returning the item to its slot (it's briefly locked)
local function RefreshAfterAssign()
    SafeCall("redraw", Refresh)
    C_Timer.After(0.15, RequestRefresh)
    C_Timer.After(0.5, RequestRefresh)
end
ns.RefreshAfterAssign = RefreshAfterAssign

-- Selling (ns.SellVendor) and the "is this slot unchanged" check
-- (ns.StillThere) live in Selling.lua, where they're tested on their own.

----------------------------------------------------------------------
-- Minimap button and addon compartment
----------------------------------------------------------------------
local function PlaceMinimapButton(btn)
    local a = math.rad(dbagDB.minimap.angle)
    btn:ClearAllPoints()
    btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * 80, math.sin(a) * 80)
end

local function MinimapDragUpdate(self)
    local mx, my = Minimap:GetCenter()
    local cx, cy = GetCursorPosition()
    local s = Minimap:GetEffectiveScale()
    dbagDB.minimap.angle = math.deg(math.atan2(cy / s - my, cx / s - mx))
    PlaceMinimapButton(self)
end

local function CreateMinimapButton()
    if not Minimap then return end
    local btn = CreateFrame("Button", "dbagMinimapButton", Minimap)
    btn:SetSize(31, 31)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)
    btn:RegisterForClicks("AnyUp")
    btn:RegisterForDrag("LeftButton")
    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(20, 20)
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetPoint("TOPLEFT", 7, -5)
    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetSize(17, 17)
    icon:SetTexture("Interface\\Icons\\INV_Misc_Bag_10")
    icon:SetPoint("TOPLEFT", 7, -6)
    local border = btn:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetPoint("TOPLEFT")
    btn:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" then ns.ToggleSettings() else main:SetShown(not main:IsShown()) end
    end)
    btn:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", MinimapDragUpdate) end)
    btn:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("dBag")
        GameTooltip:AddLine(L["Left-click: open bags"], 1, 1, 1)
        GameTooltip:AddLine(L["Right-click: settings"], 1, 1, 1)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", GameTooltip_Hide)
    PlaceMinimapButton(btn)
    btn:SetShown(not dbagDB.minimap.hide)
end

function dbag_OnCompartmentClick() -- global: named in the .toc
    if main then main:SetShown(not main:IsShown()) end
end

----------------------------------------------------------------------
-- The window: solid bevelled metal band, studs, bag portrait, title bar
----------------------------------------------------------------------
-- The title-bar buttons (sort, lock, cog, close): filled with the theme's
-- colour, or red with a yellow symbol like Blizzard's own on the Blizzard theme
-- width: for one longer than the rest
local function GoldIcon(button, symbol, width)
    if not button.face then
        button.face = dCore.IconButton(button, symbol, width)
        ns.Themed(function(th) button.face:Paint(th) end)
    end
    button.face:SetSymbol(symbol)
end

ns.GoldIcon = GoldIcon

-- The same button with a coin purse on it, for asking for or sending gold.
-- dCore has no purse, so the art is dBag's own (Media\\PurseLetter: a purse, a slash, an envelope), coloured like the rest.
function ns.PurseIcon(button, width)
    GoldIcon(button, "Letter", width)
    ns.Themed(function()
        button.face.icon:SetTexture("Interface\\AddOns\\dbag\\Media\\PurseLetter")
        button.face.icon:SetTexCoord(0, 1, 0, 1)
        button.face.icon:SetSize(28, 14)
    end)
end
ns.LETTER_W = 36 -- the envelope, here and in Who's got it?: a whole number of stitches on the Hunter art

local function UpdateLockIcon()
    GoldIcon(main.lock, dbagDB.locked and "Lock" or "Unlock")
end

local function ApplyLook()
    main:SetScale(dbagDB.scale or 1)
    ns.ApplyTheme()
end

local VIEWS = {
    { id = "categories", text = L["Categories"] },
    { id = "onebag",     text = L["One Bag"] },
    { id = "bags",       text = L["By Bag"] },
}

local function SetView(id)
    dbagDB.view = id
    Log("INFO", "view: %s", id)
    main.tabBox:SetChosen(id)
    SafeCall("redraw", Refresh)
end

local function SetFilter(id)
    if filter == id then id = nil end   -- clicking the active one goes back to All
    filter = id
    Log("INFO", "filter: %s", tostring(id or "all"))
    ns.SearchChanged()
    SafeCall("redraw", Refresh)
end

-- Search: a button with the others that opens into a bar in the same row
-- (dCore.SearchButton)
function ns.CloseSearch() main.find:Close() end
-- The bar's width, and what it covers when the window's narrow
function ns.FitSearchBar()
    local open, picker = main.searchBar:IsShown(), main.charPicker
    local w, overPicker, overLetter = Logic.SearchBar(scan.barRoom, picker and picker:GetWidth() or 0)
    main.searchBar:SetWidth(w)
    main.searchBar:ClearAllPoints()
    main.searchBar:SetPoint("RIGHT", open and overLetter and main.sendToAlts or main.searchButton, "RIGHT")
    main.sendToAlts:SetShown(not (open and overLetter))
    if picker then picker:SetShown(not (open and overPicker)) end
end
local function BuildSearch(beside)
    local find = dCore.SearchButton(main.chrome, {
        width = Logic.SEARCH_BAR.width,
        words = { search = L["Search"], about = L["Looks in these bags, your bank and your other characters."], close = L["Close search"] },
        changed = function(text)
            searchText = text:lower()
            Logic.SplitWords(searchText, searchWords)
            RequestRefresh()
            ns.SearchChanged()
        end,
        toggled = function() ns.FitSearchBar() end,
        box = function(box)
            ns.UseBoxFont(box)
            if box.Instructions then ns.UseBoxFont(box.Instructions) end
            box:HookScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
                GameTooltip:SetText(L["Search"])
                GameTooltip:AddLine(L["Item names, plus: boe, soulbound, upgrade, junk, common, green, blue, epic, a category name, or ilvl>30."], 1, 1, 1, true)
                GameTooltip:AddLine(L["Also looks in your bank and on your other characters."], 0.5, 0.85, 1, true)
                GameTooltip:Show()
            end)
            box:HookScript("OnLeave", GameTooltip_Hide)
        end,
    })
    find.button:SetPoint("RIGHT", beside, "LEFT", -3, 0)
    main.find, main.searchButton, main.searchBar, main.search = find, find.button, find.bar, find.box
    ns.Themed(function(th) find:Paint(th) end)
end

local BAG_EVENTS = { "BAG_UPDATE_DELAYED", "ITEM_LOCK_CHANGED", "BAG_UPDATE_COOLDOWN", "PLAYER_MONEY",
    "GET_ITEM_INFO_RECEIVED", "ITEM_DATA_LOAD_RESULT", "QUEST_LOG_UPDATE", "CURSOR_CHANGED", "PLAYER_EQUIPMENT_CHANGED",
    "PLAYERBANKSLOTS_CHANGED", "BAG_CONTAINER_UPDATE", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }

local function CreateMainFrame()
    main = CreateFrame("Frame", "dbagFrame", UIParent)
    main:SetFrameStrata("HIGH")
    main:SetClampedToScreen(true)
    main:SetClampRectInsets(-24, 0, 24, 0) -- keep the portrait on screen
    main:SetMovable(true)
    main:EnableMouse(true)
    main:RegisterForDrag("LeftButton")
    main:SetScript("OnDragStart", function(self) if not dbagDB.locked then self:StartMoving() end end)
    main:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        PinTop(true) -- save where you put it, pinned by the top-left corner
    end)

    -- Background
    local bg = main:CreateTexture(nil, "BACKGROUND", nil, -8)
    bg:SetPoint("TOPLEFT", BORDER, -BORDER)
    bg:SetPoint("BOTTOMRIGHT", -BORDER, BORDER)
    local shade = main:CreateTexture(nil, "BACKGROUND", nil, -7)
    shade:SetAllPoints(bg)

    -- Solid metal band: light on top/left, dark on bottom/right
    local band = Outline(main, 0, BORDER, "BORDER", 0)
    local outer = Outline(main, -2, 2, "BORDER", 1)           -- black edge outside
    local inner = Outline(main, BORDER, 2, "BORDER", 1)       -- black edge inside
    local glint = Outline(main, BORDER + 2, 1, "BORDER", 2)   -- thin light line inside

    -- Gold studs on the corners
    local studs = {}
    for _, c in ipairs({ { "TOPLEFT", 5, -5 }, { "TOPRIGHT", -5, -5 }, { "BOTTOMLEFT", 5, 5 }, { "BOTTOMRIGHT", -5, 5 } }) do -- centred on the metal band's corners
        local back = Circle(main:CreateTexture(nil, "OVERLAY", nil, 1))
        back:SetSize(20, 20)
        back:SetPoint("CENTER", main, c[1], c[2], c[3])
        back:SetColorTexture(0, 0, 0, 1)
        local stud = Circle(main:CreateTexture(nil, "OVERLAY", nil, 2))
        stud:SetSize(16, 16)
        stud:SetPoint("CENTER", back)
        studs[#studs + 1] = stud
        studs.backs = studs.backs or {}
        studs.backs[#studs.backs + 1] = back
    end

    -- Title bar
    local titleBg = main:CreateTexture(nil, "BACKGROUND", nil, -6)
    titleBg:SetPoint("TOPLEFT", BORDER, -BORDER)
    titleBg:SetPoint("TOPRIGHT", -BORDER, -BORDER)
    titleBg:SetHeight(TITLE_H)
    local titleLine = main:CreateTexture(nil, "BORDER", nil, 3)
    titleLine:SetPoint("TOPLEFT", titleBg, "BOTTOMLEFT")
    titleLine:SetPoint("TOPRIGHT", titleBg, "BOTTOMRIGHT")
    titleLine:SetHeight(2)
    local titleShadow = main:CreateTexture(nil, "BORDER", nil, 3)
    titleShadow:SetPoint("TOPLEFT", titleLine, "BOTTOMLEFT")
    titleShadow:SetPoint("TOPRIGHT", titleLine, "BOTTOMRIGHT")
    titleShadow:SetHeight(1)
    titleShadow:SetColorTexture(0, 0, 0, 1)

    main.title = main:CreateFontString(nil, "OVERLAY")
    ns.Heading(main.title, 17)
    main.title:SetPoint("LEFT", titleBg, "LEFT", 58, 0)

    -- Controls that must sit above everything, including Blizzard's window
    -- frame in the Blizzard theme (its border and title bar are drawn at a
    -- high frame level, which hid the cog and the text on the window itself)
    local chrome = CreateFrame("Frame", nil, main)
    chrome:SetAllPoints()
    chrome:SetFrameLevel(main:GetFrameLevel() + 20)
    main.chrome = chrome

    -- close button: the same red button as the sort, lock and cog beside it
    local close = CreateFrame("Button", nil, main)
    GoldIcon(close, "Close")
    close:SetPoint("RIGHT", titleBg, "RIGHT", -8, 0)
    close:SetFrameLevel(main:GetFrameLevel() + 16)
    close:SetScript("OnClick", function() ns.NoteUserClosed(); main:Hide() end)
    close:RegisterForClicks("LeftButtonUp", "LeftButtonDown") -- placing an item can swallow the button-up
    local gear = CreateFrame("Button", nil, chrome)
    gear:SetSize(20, 20)
    gear:SetPoint("RIGHT", close, "LEFT", -3, 0)
    GoldIcon(gear, "Gear")
    gear:SetScript("OnClick", function() ns.ToggleSettings() end)
    main.gear = gear

    -- Window lock, beside the cog
    local lock = CreateFrame("Button", nil, chrome)
    lock:SetSize(20, 20)
    lock:SetPoint("RIGHT", gear, "LEFT", -3, 0)
    lock:SetScript("OnClick", function() dbagDB.locked = not dbagDB.locked; UpdateLockIcon() end)
    TooltipOn(lock, function() return dbagDB.locked and L["Window locked (click to unlock)"] or L["Lock window position"] end)
    main.lock = lock
    UpdateLockIcon()

    TooltipOn(gear, L["dBag settings"])

    -- Bag portrait, top left (the default Backpack's own image)
    local portrait = CreateFrame("Frame", nil, main)
    portrait:SetSize(70, 70)
    portrait:SetPoint("CENTER", main, "TOPLEFT", 14, -14)
    portrait:SetFrameLevel(main:GetFrameLevel() + 30)
    local pBlack = Circle(portrait:CreateTexture(nil, "BACKGROUND"))
    pBlack:SetSize(76, 76)
    pBlack:SetPoint("CENTER")
    pBlack:SetColorTexture(0, 0, 0, 1)
    local pRing = Circle(portrait:CreateTexture(nil, "BORDER"))
    pRing:SetSize(70, 70)
    pRing:SetPoint("CENTER")
    local pIcon = Circle(portrait:CreateTexture(nil, "ARTWORK"))
    pIcon:SetSize(62, 62)
    pIcon:SetPoint("CENTER")
    pIcon:SetTexture(BACKPACK_ICON)
    pIcon:SetTexCoord(0.14, 0.86, 0.14, 0.86) -- crop the button's own pale rim

    -- Row 1: the view tabs
    local rowY = TOOLBAR_Y
    local tabBox = dCore.Choices(main, { choices = VIEWS, width = 82, joined = true, text = ns.Text, pick = SetView })
    main.tabBox, main.tabs = tabBox, {}
    tabBox:SetPoint("TOPLEFT", PADDING, rowY)
    tabBox:SetFrameLevel(main:GetFrameLevel() + 17) -- above sections, item buttons and the painted frame's ornaments
    for i, v in ipairs(VIEWS) do main.tabs[i] = tabBox.buttons[v.id] end
    tabBox:SetChosen(dbagDB.view)

    ns.BuildMailPick(main)

    -- beside the lock and cog, the same size as them
    local sort = CreateFrame("Button", nil, main.chrome)
    sort:SetPoint("RIGHT", main.lock, "LEFT", -3, 0)
    GoldIcon(sort, "SortArrows")
    sort:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    sort:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" then              -- Blizzard's own Clean Up
            if source == "bank" and C_Container.SortBankBags then C_Container.SortBankBags()
            elseif C_Container.SortBags then C_Container.SortBags() end
        else
            ns.SortByCategory()
        end
    end)
    TooltipOn(sort, L["Sort into categories"],
        L["Tidies your bags into section order. Right-click for Blizzard's Clean Up."])

    -- pick items for your alts (MailPick.lua): the only button for it, so it's longer
    local send = CreateFrame("Button", nil, main.chrome)
    send:SetPoint("RIGHT", sort, "LEFT", -3, 0)
    GoldIcon(send, "Letter", ns.LETTER_W)
    send:SetScript("OnClick", function() ns.SendToAlts() end)
    send.count = send:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall") -- stacks waiting
    send.count:SetPoint("BOTTOMRIGHT", 1, -1)
    main.sendToAlts = send
    TooltipOn(send, L["Send to alts"], L["Pick items to post to your other characters."])
    main.sortButton = sort
    BuildSearch(send)


    -- Sidebar: every category with its colour dot and item count. Doubles as
    -- the key for the dots on items; click one to show only that category.
    local side = CreateFrame("Frame", nil, main, "BackdropTemplate")
    side:SetPoint("TOPLEFT", PADDING, -HEADER_H)
    side:SetPoint("BOTTOMLEFT", PADDING, FOOTER_H + 8)
    side:SetWidth(SIDEBAR_W)
    side:SetFrameLevel(main:GetFrameLevel() + 12)
    side:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    side:SetBackdropColor(0, 0, 0, 0.35)
    side.rows = {}
    -- your gear sets (Wardrobe.lua), where the game has them: at the foot of the
    -- list, or beside the free space when the list is hidden (PlaceArmory)
    local wardrobe = CreateFrame("Button", nil, main.chrome, "UIPanelButtonTemplate")
    wardrobe:SetSize(SIDEBAR_W - 12, ARMORY_H)
    wardrobe:SetFrameLevel(side:GetFrameLevel() + 2)
    wardrobe:SetText(L["Armory"])
    wardrobe.face = dCore.ButtonFace(wardrobe)
    ns.Themed(function() wardrobe.face:Paint(ns.Theme()) end)
    wardrobe:SetScript("OnClick", function() ns.ToggleWardrobe() end)
    TooltipOn(wardrobe, L["Armory"], L["Your gear sets."])
    wardrobe:SetShown(ns.GearSetsOn ~= nil and ns.GearSetsOn())
    main.wardrobe = wardrobe
    local defs = { { id = "all", title = L["All items"] } }
    for _, def in ipairs(SECTIONS) do defs[#defs + 1] = def end
    for i, def in ipairs(defs) do
        local row = CreateFrame("Button", nil, side)
        row:SetPoint("TOPLEFT", 4, -4 - (i - 1) * SIDE_ROW)
        row:SetPoint("TOPRIGHT", -4, -4 - (i - 1) * SIDE_ROW)
        row:SetHeight(SIDE_ROW - 2)
        row:RegisterForClicks("LeftButtonUp")
        row.bg = row:CreateTexture(nil, "BACKGROUND")
        row.bg:SetAllPoints()
        row.bar = row:CreateTexture(nil, "BORDER")
        row.bar:SetPoint("TOPLEFT")
        row.bar:SetPoint("BOTTOMLEFT")
        row.bar:SetWidth(3)
        row.ring = Disc(row:CreateTexture(nil, "ARTWORK", nil, 1), 0, 0, 0)
        row.ring:SetSize(12, 12)
        row.ring:SetPoint("LEFT", 9, 0)
        row.dot = Disc(row:CreateTexture(nil, "ARTWORK", nil, 2))
        row.dot:SetSize(9, 9)
        row.dot:SetPoint("CENTER", row.ring)
        row.label = ns.Text(row, "GameFontHighlightSmall")
        row.label:SetPoint("LEFT", row.ring, "RIGHT", 7, 0)
        row.label:SetText(def.title)
        row.count = ns.Text(row, "GameFontHighlightSmall")
        row.count:SetPoint("RIGHT", -6, 0)
        ns.FlatHighlight(row)
        local id = def.id ~= "all" and def.id or nil
        -- drop an item on a category to move it there (any view); dropping
        -- on "All items" puts it back to automatic sorting. A plain click filters.
        local function Drop()
            local itemID = CursorItemID()
            if not itemID then return false end
            if id then return AssignCursorItem(id) end
            dbagDB.assign[itemID] = nil
            Logic.ClearStackMark(ns.Marks(), ns.lastPickup, itemID)
            ClearCursor()
            print(TAG .. L["%s is back to automatic sorting."]:format(C_Item.GetItemNameByID(itemID) or L["Item"]))
            ns.RefreshAfterAssign()
            return true
        end
        row:SetScript("OnReceiveDrag", Drop)
        row:SetScript("OnClick", function() if not Drop() then SetFilter(id) end end)
        function row:Paint()
            local th = ns.Theme()
            local col = id and ns.CAT_COLOR[id] or ALL_COLOR
            local on = filter == id
            self.dot:SetVertexColor(col[1], col[2], col[3], 1)
            -- while you hold an item, every category glows faintly as somewhere to drop it
            local held = scan.dragging and not snap
            self.bg:SetColorTexture(col[1], col[2], col[3], on and 0.30 or held and 0.12 or 0)
            self.bar:SetColorTexture(col[1], col[2], col[3], on and 1 or 0)
            if on then self.label:SetTextColor(col[1], col[2], col[3])
            else self.label:SetTextColor(th.text[1], th.text[2], th.text[3]) end
            self.count:SetTextColor(th.muted[1], th.muted[2], th.muted[3])
        end
        side.rows[def.id] = row
    end
    main.side = side

    -- Footer: slots used, gold, lock
    local footLine = main:CreateTexture(nil, "BORDER", nil, 3)
    footLine:SetHeight(1)
    footLine:SetPoint("BOTTOMLEFT", PADDING, FOOTER_H)
    footLine:SetPoint("BOTTOMRIGHT", -PADDING, FOOTER_H)
    main.usedText = ns.Text(chrome, "GameFontHighlightSmall")
    main.usedText:SetShadowColor(0, 0, 0, 1)
    main.usedText:SetShadowOffset(1, -1)
    main.usedText:SetPoint("BOTTOMLEFT", PADDING, BORDER + 9)
    -- how full your bags are, beside the count
    main.usedBar = CreateFrame("StatusBar", nil, chrome)
    main.usedBar:SetSize(60, 6)
    main.usedBar:SetPoint("LEFT", main.usedText, "RIGHT", 8, 0)
    main.usedBar:SetStatusBarTexture(WHITE)
    local usedBg = main.usedBar:CreateTexture(nil, "BACKGROUND")
    usedBg:SetAllPoints()
    usedBg:SetColorTexture(0, 0, 0, 0.6)
    main.specialText = ns.Text(chrome, "GameFontHighlightSmall")
    main.specialText:SetShadowColor(0, 0, 0, 1)
    main.specialText:SetShadowOffset(1, -1)
    main.specialText:SetPoint("LEFT", main.usedBar, "RIGHT", 8, 0)
    -- hover anywhere on the space readout for the full breakdown
    local spaceHover = CreateFrame("Frame", nil, chrome)
    spaceHover:SetPoint("TOPLEFT", main.usedText, "TOPLEFT", -4, 4)
    spaceHover:SetPoint("BOTTOMRIGHT", main.specialText, "BOTTOMRIGHT", 4, -4)
    spaceHover:SetScript("OnEnter", function(self) ns.SpaceTooltip(self) end)
    spaceHover:SetScript("OnLeave", GameTooltip_Hide)
    main.money = ns.Text(chrome, "GameFontHighlightSmall")
    main.money:SetShadowColor(0, 0, 0, 1)
    main.money:SetShadowOffset(1, -1)
    main.money:SetPoint("BOTTOMRIGHT", -PADDING, BORDER + 9)
    local moneyHover = CreateFrame("Frame", nil, chrome)
    moneyHover:SetPoint("TOPLEFT", main.money, "TOPLEFT", -4, 4)
    moneyHover:SetPoint("BOTTOMRIGHT", main.money, "BOTTOMRIGHT", 4, -4)
    moneyHover:SetScript("OnEnter", function(self) if ns.GoldTooltip then ns.GoldTooltip(self) end end)
    moneyHover:SetScript("OnLeave", GameTooltip_Hide)
    main.moneyHover = moneyHover
    moneyHover:SetScript("OnMouseUp", function() -- ask an alt for some (Elsewhere.lua)
        GameTooltip:Hide()
        if ns.ShowGold then ns.ShowGold() end
    end)

    -- The "Blizzard" theme: the game's own window frame (border, title bar,
    -- close button and round portrait) in place of dbag's metal band
    local native
    for _, template in ipairs({ "PortraitFrameTemplate", "ButtonFrameTemplate" }) do
        local ok, f = pcall(CreateFrame, "Frame", nil, main, template)
        if ok and f then native = f; break end
    end
    if native then
        native:SetAllPoints(main)
        native:SetFrameLevel(main:GetFrameLevel() + 1)
        native:EnableMouse(false) -- let drags and drops reach the window underneath
        -- The game's X isn't used: it went missing for Dave (30 December), most likely
        -- hidden or restyled by another addon. dBag's own red one takes its place.
        if native.CloseButton then native.CloseButton:Hide() end
        if native.SetPortraitToAsset then
            pcall(native.SetPortraitToAsset, native, BACKPACK_ICON)
        elseif native.PortraitContainer and native.PortraitContainer.portrait then
            native.PortraitContainer.portrait:SetTexture(BACKPACK_ICON)
        end
        -- Blizzard's rock background moves onto the window itself, under the
        -- sidebar and sections; left on its own frame it drew over them and
        -- washed their colours out
        native.backdropParts = {}
        for _, key in ipairs({ "Bg", "TopTileStreaks" }) do
            local tex = native[key]
            if tex and tex.SetParent then
                tex:SetParent(main)
                tex:SetDrawLayer("BACKGROUND", -7)
                native.backdropParts[#native.backdropParts + 1] = tex
            end
        end
        native:Hide()
        main.native = native
    end
    -- painted themes' frames (Art.lua), each built the first time it's chosen
    main.arts = {}
    main.closeButton = close
    local custom = { bg, shade, titleBg, titleLine, titleShadow, main.title, close, portrait }
    for _, o in ipairs({ band, outer, inner, glint }) do for _, tex in pairs(o) do custom[#custom + 1] = tex end end
    for _, st in ipairs(studs) do custom[#custom + 1] = st end
    for _, st in ipairs(studs.backs) do custom[#custom + 1] = st end

    -- Everything that follows the theme
    ns.Themed(function(th)
        local useNative = th.native and native and true or false
        -- a painted theme: build its frame the first time, show only that one
        local art
        if th.art and ns.BuildArtFrame then
            local key = ns.ArtKey(th.art) -- the full or minimalist frame
            art = main.arts[key]
            if not art then
                local ok, built = pcall(ns.BuildArtFrame, main, key)
                if ok and built then main.arts[key] = built; art = built
                else Log("ERROR", "painted frame %s failed: %s", tostring(key), tostring(built)) end
            end
        end
        for _, a in pairs(main.arts) do a:SetShown(a == art) end
        main.art = art
        local useArt = art ~= nil
        for _, region in ipairs(custom) do region:SetShown(not useNative and not useArt) end
        -- the dark panel reaches under a painted frame's bars on every side,
        -- so no strip of the world shows between them
        local fill = useArt and Logic.ArtFill(art.set, BORDER) or { BORDER, BORDER, BORDER, BORDER }
        bg:ClearAllPoints()
        bg:SetPoint("TOPLEFT", fill[1], -fill[3])
        bg:SetPoint("BOTTOMRIGHT", -fill[2], fill[4])
        if useArt then -- the dark panel and close button stay, the close button above the art
            bg:Show(); close:Show()
            close:SetFrameLevel(main:GetFrameLevel() + 16)
            if ns.UpdateTitle then ns.UpdateTitle() end -- a newly built frame gets the title
        end
        -- the usual places for the close button, footer and sidebar; in a
        -- painted theme each redraw moves them clear of the art (PlaceForArt)
        close:ClearAllPoints()
        close:SetPoint("RIGHT", titleBg, "RIGHT", -8, 0)
        main.usedText:ClearAllPoints()
        main.usedText:SetPoint("BOTTOMLEFT", PADDING, BORDER + 9)
        main.money:ClearAllPoints()
        main.money:SetPoint("BOTTOMRIGHT", -PADDING, BORDER + 9)
        if main.side then main.side:SetPoint("BOTTOMLEFT", PADDING, FOOTER_H + 8) end
        if native then
            native:SetShown(useNative)
            for _, tex in ipairs(native.backdropParts) do tex:SetShown(useNative) end
        end
        -- the tabs and buttons, above the frame; each redraw places them
        -- again for the window's new width (FinishLayout)
        PlaceToolbar(main:GetWidth())
        local top = main:GetFrameLevel() + 20
        if useNative then
            for _, part in ipairs({ native.NineSlice, native.TitleContainer, native.PortraitContainer, native.CloseButton }) do
                if part and part.GetFrameLevel then top = math.max(top, part:GetFrameLevel() + 5) end
            end
        end
        if useNative then -- dBag's own X, above the frame; PlaceToolbar puts it at the end of the buttons
            close:Show()
            close:SetFrameLevel(top)
        end
        chrome:SetFrameLevel(top)
        ns.PaintBack(bg, "BackBags", th, dbagDB.bgAlpha or 0.97)
        Gradient(shade, "VERTICAL", 0, 0, 0, 0.30, 0)
        band.TOP:SetVertexColor(unpack(th.trim)); band.LEFT:SetVertexColor(unpack(th.trim))
        band.BOTTOM:SetVertexColor(unpack(th.dark)); band.RIGHT:SetVertexColor(unpack(th.dark))
        SetOutlineColor(outer, 0, 0, 0, 1)
        SetOutlineColor(inner, 0, 0, 0, 1)
        SetOutlineColor(glint, th.trim[1], th.trim[2], th.trim[3], 0.5)
        for _, s in ipairs(studs) do
            s:SetColorTexture(1, 1, 1, 1)
            s:SetGradient("VERTICAL", CreateColor(0.48, 0.33, 0.09, 1), CreateColor(1, 0.92, 0.66, 1))
        end
        Gradient(titleBg, "VERTICAL", th.trim[1], th.trim[2], th.trim[3], 0.05, 0.25)
        titleLine:SetColorTexture(unpack(th.trim))
        main.title:SetTextColor(unpack(th.text))
        pRing:SetColorTexture(unpack(th.trim))
        tabBox:Paint(th)
        side:SetBackdropBorderColor(th.trim[1], th.trim[2], th.trim[3], 0.35)
        for _, row in pairs(side.rows) do row:Paint() end
        main.usedText:SetTextColor(unpack(th.muted))
        main.usedBar:SetStatusBarColor(unpack(th.accent))
        footLine:SetColorTexture(th.trim[1], th.trim[2], th.trim[3], 0.35)
        -- painted frames draw their own bottom bar; the line would cut through the footer text
        footLine:SetShown(main.art == nil)
        if ns.PaintViews then ns.PaintViews() end
        RequestRefresh()
    end)

    main:HookScript("OnSizeChanged", function() ns.FitBack(bg) end)

    local pt = dbagDB.point
    if pt then main:SetPoint(pt[1], UIParent, pt[2], pt[3], pt[4])
    else main:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -80, 120) end

    main:SetScript("OnShow", function(self)
        PlaySound(SOUNDKIT.IG_BACKPACK_OPEN)
        -- opening the bags shows your own, live (the bank too, at a banker)
        snap = nil
        source = bankOpen and "bank" or "bags"
        if ns.PaintViews then ns.PaintViews() end
        for _, e in ipairs(BAG_EVENTS) do ns.eventFrame:RegisterEvent(e) end
        ns.UpdateTitle()
        SafeCall("redraw", Refresh)
    end)
    main:SetScript("OnHide", function(self)
        PlaySound(SOUNDKIT.IG_BACKPACK_CLOSE)
        for _, e in ipairs(BAG_EVENTS) do ns.eventFrame:UnregisterEvent(e) end
        -- closing the window at the bank ends the bank visit, like Blizzard's
        if bankOpen then
            if C_PlayerInteractionManager and Enum.PlayerInteractionType then
                pcall(C_PlayerInteractionManager.ClearInteraction, Enum.PlayerInteractionType.Banker)
            elseif CloseBankFrame then
                pcall(CloseBankFrame)
            end
        end
        ns.CloseSearch()
        ns.StopPicking()
        ns.StopLocking()
        ns.HideElsewhere()
        if ns.SyncBlizzardClosed then ns.SyncBlizzardClosed() end
    end)

    table.insert(UISpecialFrames, "dbagFrame")
    main:SetSize(600, 400)
    ApplyLook()
    main:Hide()
end

----------------------------------------------------------------------
-- Take over from Blizzard's bags (post-hooks only, so no taint)
----------------------------------------------------------------------
local hiddenParent = CreateFrame("Frame")
hiddenParent:Hide()

-- Blizzard's bank window: reparented to a hidden frame (as EllesmereUIBags
-- does). Never Hide() it or SetScript on it: that ends the bank visit or
-- breaks Blizzard's secure bank actions.
local function HideBlizzardBank()
    if dbagDB.useBank and BankFrame then BankFrame:SetParent(hiddenParent) end
end

local function HideBlizzardBags()
    if ContainerFrameCombinedBags then ContainerFrameCombinedBags:SetParent(hiddenParent) end
    for i = 1, (NUM_CONTAINER_FRAMES or 13) do
        local f = _G["ContainerFrame" .. i]
        if f then f:SetParent(hiddenParent) end
    end
end

local function Show()   main:Show() end
ns.ShowBags = Show
local function Hide()   main:Hide() end
local function Toggle() main:SetShown(not main:IsShown()) end

-- One key press can run several of Blizzard's bag functions (B runs
-- ToggleAllBags, which calls OpenAllBags). All calls in one frame are
-- collected and settled once: any toggle flips the state from before the
-- press; otherwise the last open/close wins.
--
-- After you close the window yourself (its X, or Escape), automatic "open"
-- requests are ignored for a moment, and while you're placing something
-- (a sleeping bag or camp item): the game can keep asking the bags to open
-- then, which reopened the window as fast as you closed it.
local baseline, sawToggle, lastWish
local asked = {} -- what was asked this frame, for one debug line
local userClosedAt = 0
ns.NoteUserClosed = function() userClosedAt = GetTime() end
local function Settle()
    local show
    local toggled = sawToggle -- a toggle is a key press (B): always obeyed
    if toggled then show = not baseline else show = lastWish end
    baseline, sawToggle, lastWish = nil, false, nil
    -- one line per click or key press: what was asked, and what dBag did
    Log("DEBUG", "bags asked to %s: %s", table.concat(asked, " + "),
        show == nil and "no change" or toggled and "toggle wins" or (show and "show" or "hide"))
    wipe(asked)
    if show and not toggled and not main:IsShown() then
        local placing = SpellIsTargeting and SpellIsTargeting()
        if placing or GetTime() - userClosedAt < 2 then
            Log("DEBUG", "ignored an automatic open (%s)", placing and "placing something" or "you just closed the window")
            return
        end
    end
    if show ~= nil and show ~= main:IsShown() then main:SetShown(show) end
end
local function Wish(kind)
    asked[#asked + 1] = kind
    if baseline == nil then
        baseline = main:IsShown()
        C_Timer.After(0, Settle)
    end
    if kind == "toggle" then sawToggle = true else lastWish = (kind == "show") end
end

local function HookBagFunctions()
    local function H(name, kind)
        if _G[name] then hooksecurefunc(name, function() Wish(kind) end) end
    end
    H("OpenAllBags", "show");    H("CloseAllBags", "hide");   H("ToggleAllBags", "toggle")
    H("OpenBackpack", "show");   H("CloseBackpack", "hide");  H("ToggleBackpack", "toggle")
    if ToggleBag then hooksecurefunc("ToggleBag", function(id) if id ~= 0 then Wish("toggle") end end) end
    -- The backpack and bag buttons on Blizzard's bar: a click is always a
    -- toggle. What Blizzard calls behind the click depends on whether it
    -- thinks its own (hidden) backpack is open, which can be out of step with
    -- dBag, so a click could come through as "close" and never open dBag.
    -- A click with an item on the cursor puts the item in that bag instead.
    local function ClickToggles(btn)
        if btn and btn.HookScript then
            btn:HookScript("PreClick", function() if not CursorHasItem() then Wish("toggle") end end)
        end
    end
    ClickToggles(MainMenuBarBackpackButton)
    for i = 0, 3 do ClickToggles(_G["CharacterBag" .. i .. "Slot"]) end
end

-- Blizzard's bag windows live hidden under dBag but keep their own open or
-- closed state. When dBag closes, close them too, so Blizzard's idea of
-- "open" matches what you see. (Not in combat: they hold protected buttons.)
local function SyncBlizzardClosed()
    if InCombatLockdown() then return end
    if ContainerFrameCombinedBags and ContainerFrameCombinedBags:IsShown() then ContainerFrameCombinedBags:Hide() end
    for i = 1, (NUM_CONTAINER_FRAMES or 13) do
        local f = _G["ContainerFrame" .. i]
        if f and f:IsShown() then f:Hide() end
    end
end
ns.SyncBlizzardClosed = SyncBlizzardClosed

----------------------------------------------------------------------
-- Events
----------------------------------------------------------------------
local handlers = {}

function handlers.ADDON_LOADED(self, name)
    if name ~= ADDON then return end
    self:UnregisterEvent("ADDON_LOADED")
    InitDB()
    CreateMainFrame()
    if ns.BuildViews then SafeCall("bank and alts views", ns.BuildViews, main) end
    SafeCall("category order and colours", ns.ApplyCategoryPrefs)
    SafeCall("minimap button", CreateMinimapButton)
    HideBlizzardBags()
    SafeCall("hide Blizzard bank", HideBlizzardBank)
    HookBagFunctions()
    self:RegisterEvent("MERCHANT_SHOW")
    self:RegisterEvent("MERCHANT_CLOSED")
    self:RegisterEvent("PLAYER_LOGIN")
    self:RegisterEvent("PLAYER_ENTERING_WORLD")
    self:RegisterEvent("PLAYER_REGEN_ENABLED")
    self:RegisterEvent("BANKFRAME_OPENED")
    self:RegisterEvent("BANKFRAME_CLOSED")
    self:RegisterEvent("AUCTION_HOUSE_SHOW")
    self:RegisterEvent("AUCTION_HOUSE_CLOSED")
    Log("INFO", "dbag %s loaded", ns.VERSION)
end

function handlers.MERCHANT_SHOW()
    ns.atVendor = true -- locked items are covered (Lock.lua)
    if Logic.OpensAt(dbagDB, "vendor") or dbagDB.autoSell then Show() end
    RequestRefresh()
    -- after any selling, and once the vendor's list has loaded
    local function BuyAmmo()
        if ns.AutoBuyAmmo then C_Timer.After(0.5, function() SafeCall("ammo restock", ns.AutoBuyAmmo) end) end
    end
    -- selling comes first, so the junk helps to pay for the repair
    local function Repair()
        if dbagDB.autoRepair then SafeCall("auto-repair", ns.AutoRepair) end
        BuyAmmo()
    end
    C_Timer.After(0.3, function()
        if not dbagDB.autoSell then return Repair() end
        if not (MerchantFrame and MerchantFrame:IsShown()) then return end -- walked away already
        -- the gold from the sales takes a moment to arrive
        SafeCall("auto-sell", ns.SellVendor, function() C_Timer.After(0.5, Repair) end)
    end)
end

-- The earliest your bags can be read. After a /reload in a fight, the game may
-- still allow new buttons now but not a moment later.
function handlers.PLAYER_LOGIN()
    SafeCall("warm buttons", WarmButtons)
end

function handlers.PLAYER_ENTERING_WORLD()
    SafeCall("warm buttons", WarmButtons)
end

function handlers.PLAYER_REGEN_ENABLED()
    if pendingCombat then
        pendingCombat = false
        SafeCall("warm buttons", WarmButtons)
        RequestRefresh()
    end
end

-- Small, targeted handlers: each event updates only what it changes, so a
-- busy moment (questing, other addons asking about items) doesn't redraw
-- the whole window over and over.
function handlers.PLAYER_EQUIPMENT_CHANGED()
    lookStamp = lookStamp + 1 -- upgrade arrows compare against what you wear
    RequestRefresh()
end

-- a new UI scale or screen size: fit the window to the screen again
function handlers.UI_SCALE_CHANGED() RequestRefresh() end
handlers.DISPLAY_SIZE_CHANGED = handlers.UI_SCALE_CHANGED

function handlers.PLAYER_MONEY()
    if main:IsShown() then main.money:SetText(Money(GetMoney())) end
end

function handlers.ITEM_LOCK_CHANGED(_, bag, slot)
    local b = bag and slot and buttons[bag] and buttons[bag][slot]
    if not b then return end -- an equipped item, or a slot with no button yet
    local info = GetContainerItemInfo(bag, slot)
    SetItemButtonDesaturated(b, info and info.isLocked)
end

function handlers.BAG_UPDATE_COOLDOWN()
    if not CooldownFrame_Set then return end
    for bag, bb in pairs(buttons) do
        for slot, b in pairs(bb) do
            if b:IsShown() then
                local cd = b.Cooldown or _G[b:GetName() .. "Cooldown"]
                if cd then
                    local start, duration, enable = C_Container.GetContainerItemCooldown(bag, slot)
                    CooldownFrame_Set(cd, start or 0, duration or 0, enable)
                end
            end
        end
    end
end

local wasDragging = false
function handlers.CURSOR_CHANGED()
    -- only matters when you pick up or put down an item (drop zones appear)
    local dragging = CursorItemID() ~= nil
    if dragging ~= wasDragging then
        wasDragging = dragging
        RequestRefresh()
    end
end

-- Fires whenever ANY addon asks about ANY item; only redraw if dbag is
-- waiting on details for something in your bags
function handlers.GET_ITEM_INFO_RECEIVED()
    if needRetry then RequestRefresh() end
end
handlers.ITEM_DATA_LOAD_RESULT = handlers.GET_ITEM_INFO_RECEIVED

-- Quest addons trigger this constantly; at most one redraw every 2 seconds
local questTimer
function handlers.QUEST_LOG_UPDATE()
    if questTimer then return end
    questTimer = C_Timer.NewTimer(2, function() questTimer = nil; RequestRefresh() end)
end

local openedByBank, besideBank = false, false
function handlers.BANKFRAME_OPENED()
    if not dbagDB.useBank then -- Blizzard's bank window: the bags beside it, if asked for
        if Logic.OpensAt(dbagDB, "bank") then besideBank = true; Show() end
        return
    end
    bankOpen = true
    openedByBank = not main:IsShown()
    snap = nil
    ns.SetSource("bank")
    main:Show()
    C_Timer.After(0.5, RequestRefresh) -- bank contents arrive a moment later
end

function handlers.BANKFRAME_CLOSED()
    if besideBank then besideBank = false; Hide() end
    if not bankOpen then return end
    bankOpen = false
    if not snap then ns.SetSource("bags") end
    if openedByBank then main:Hide() end
end

function handlers.MERCHANT_CLOSED()
    ns.atVendor = false
    RequestRefresh()
    if Logic.OpensAt(dbagDB, "vendor") then Hide() end
end

function handlers.AUCTION_HOUSE_SHOW()
    ahOpen = true
    if Logic.OpensAt(dbagDB, "ah") then Show() end
    RequestRefresh()
end

function handlers.AUCTION_HOUSE_CLOSED()
    ahOpen = false
    if Logic.OpensAt(dbagDB, "ah") then Hide() end
end


local eventFrame = CreateFrame("Frame")
ns.eventFrame = eventFrame
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:SetScript("OnEvent", function(self, event, ...)
    local h = handlers[event]
    if h then h(self, ...) else RequestRefresh() end
end)

----------------------------------------------------------------------
-- Slash commands
----------------------------------------------------------------------
local function Help()
    print(TAG .. "dBag " .. ns.VERSION)
    print("  /dbag — " .. L["settings window"] .. " · /dbag bags — " .. L["open or close your bags"])
    print("  /dbag view categories | onebag | bags · /dbag theme <name>")
    print("  " .. L["Ctrl+click an item: Auction House · Alt+click: Vendor (again to undo)"])
    print("  " .. L["Ctrl+right-click an item: lock it, so dBag won't sell or mail it"])
    print("  /dbag post — " .. L["pick items for your alts"])
    print("  /dbag lock · /dbag reset (" .. L["window position"] .. ")")
    print("  /dbag clear <" .. L["item name"] .. "> · /dbag clearall")
    print("  /dbag changes — " .. L["what's new in this version"])
    print("  /dbag report — " .. L["copyable troubleshooting report"] .. " · /dbag debug · /dbag perf")
end

SLASH_DBAG1 = "/dbag"
SlashCmdList.DBAG = function(msg)
    local action, rest = Logic.SlashAction(msg)
    if action == "settings" then
        ns.ToggleSettings()
    elseif action == "bags" then
        Toggle()
    elseif action == "post" then
        main:Show(); ns.StartPicking()
    elseif action == "view" then
        main:Show(); SetView(rest)
    elseif action == "theme" then
        for _, th in ipairs(ns.THEMES) do
            if th.id == rest or th.name:lower() == rest then ns.SetTheme(th.id) return end
        end
        local names = {}
        for _, th in ipairs(ns.THEMES) do names[#names + 1] = th.id end
        print(TAG .. L["themes: "] .. table.concat(names, ", "))
    elseif action == "cols" then
        print(TAG .. L["the window is now as wide as your biggest bag. To make it smaller, lower the window scale or slot size in Settings > Window."])
    elseif action == "reset" then
        ns.ResetPosition()
    elseif action == "lock" then
        dbagDB.locked = not dbagDB.locked
        UpdateLockIcon()
        print(TAG .. (dbagDB.locked and L["window locked."] or L["window unlocked."]))
    elseif action == "clear" then
        local n = 0
        for id in pairs(dbagDB.assign) do
            local name = C_Item.GetItemNameByID(id)
            if name and name:lower() == rest then dbagDB.assign[id] = nil; n = n + 1 end
        end
        print(TAG .. (n > 0 and L["sorting reset for %s."] or L["no saved section for %s."]):format(rest))
        RequestRefresh()
    elseif action == "clearall" then
        wipe(dbagDB.assign)
        wipe(ns.Marks())
        RequestRefresh()
    elseif action == "minimap" then
        ns.SetMinimapShown(dbagDB.minimap.hide)
    elseif action == "changes" then
        ns.ShowWhatsNew()
    elseif action == "diagnostics" then
        ns.Diagnostics(rest)
    else
        Help()
    end
end

----------------------------------------------------------------------
-- Shared with Settings.lua and Diagnostics.lua
----------------------------------------------------------------------
ns.SECTIONS, ns.VIEWS = SECTIONS, VIEWS
ns.UpdateTitle = function()
    local src = snap and snap.src or source
    local who = snap and snap.rec.name or UnitName("player")
    local text = (src == "bank" and L["%s's Bank"] or L["%s's Bags"]):format(who)
    main.title:SetText(text)
    for _, a in pairs(main.arts or {}) do
        a.title:SetText(text)
        if a.Fit then a.Fit() end -- the etching beside a slim frame's title
    end
    if main.native and main.native.SetTitle then main.native:SetTitle(text) end
end
ns.SetSource = function(id)
    if id == "bank" and not bankOpen then id = "bags" end
    ns.StopPicking()
    ns.StopLocking()
    source = id
    snap = nil
    if ns.PaintViews then ns.PaintViews() end
    ns.UpdateTitle()
    lookStamp = lookStamp + 1
    SafeCall("warm buttons", WarmButtons)
    if main:IsShown() then SafeCall("redraw", Refresh) end
    ns.SearchChanged()
end
ns.Source = function() return source end
ns.IsBankOpen = function() return bankOpen end
ns.GetSnapshot = function() return snap end
-- Shows a saved snapshot (see the `snap` note at the top)
ns.SetSnapshot = function(s)
    ns.StopPicking()
    ns.StopLocking()
    snap = s
    wipe(snapInfo)
    lookStamp = lookStamp + 1
    if ns.PaintViews then ns.PaintViews() end
    ns.UpdateTitle()
    if main:IsShown() then SafeCall("redraw", Refresh) end
end
ns.SectionRank = {}
for i, def in ipairs(SECTIONS) do ns.SectionRank[def.id] = i end

-- Your category order, names and colours (Settings > Categories), laid over
-- the usual ones. Called at login and whenever you change one.
local DEFAULT_ORDER, DEFAULT_TITLE, DEFAULT_COLOR = {}, {}, {}
for i, def in ipairs(SECTIONS) do
    DEFAULT_ORDER[i], DEFAULT_TITLE[def.id], DEFAULT_COLOR[def.id] = def.id, def.title, ns.CAT_COLOR[def.id]
end
ns.DEFAULT_CAT_TITLE, ns.DEFAULT_CAT_COLOR = DEFAULT_TITLE, DEFAULT_COLOR

local function LayoutSidebar()
    local side = main and main.side
    if not side then return end
    local i = 1 -- row 0 is "All items"
    for _, def in ipairs(SECTIONS) do
        local row = side.rows[def.id]
        row.label:SetText(def.title)
        row:SetShown(not dbagDB.catHidden[def.id])
        if row:IsShown() then
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 4, -4 - i * SIDE_ROW)
            row:SetPoint("TOPRIGHT", -4, -4 - i * SIDE_ROW)
            i = i + 1
        end
    end
    if side.others then -- the other characters list sits under the last row
        side.others:ClearAllPoints()
        side.others:SetPoint("TOPLEFT", 4, -4 - i * SIDE_ROW - 8)
        side.others:SetPoint("TOPRIGHT", -4, -4 - i * SIDE_ROW - 8)
    end
end
ns.LayoutSidebar = LayoutSidebar

function ns.ApplyCategoryPrefs()
    local order = Logic.CategoryOrder(DEFAULT_ORDER, dbagDB.catOrder)
    for i, id in ipairs(order) do SECTIONS[i] = SECTION_BY_ID[id] end
    for i, def in ipairs(SECTIONS) do
        ns.SectionRank[def.id] = i
        def.title = dbagDB.catName[def.id] or DEFAULT_TITLE[def.id]
        local c = dbagDB.catColor[def.id]
        ns.CAT_COLOR[def.id] = c and { c[1], c[2], c[3] } or DEFAULT_COLOR[def.id]
    end
    if filter and dbagDB.catHidden[filter] then filter = nil end
    LayoutSidebar()
    if main and main:IsShown() then ns.Refresh() end
end
ns.CategoryOf = function(bag, slot, info)
    local f = Facts(info.hyperlink)
    return Categorize(bag, slot, info, f), f
end
ns.Refresh = function() lookStamp = lookStamp + 1; RequestRefresh() end
ns.RequestRefresh = function() RequestRefresh() end
ns.SortStateChanged = function(on)
    if main and main.sortButton then
        main.sortButton:SetEnabled(not on)
        main.sortButton:SetAlpha(on and 0.45 or 1)
    end
    if on then print(TAG .. L["sorting your bags..."]) end
end
ns.ApplyLook = function() ApplyLook() end
ns.UpdateLockIcon = function() UpdateLockIcon() end
ns.SetView = function(id) SetView(id) end
ns.SetTheme = function(id)
    dCore.PickLook({ theme = id })
    print(TAG .. L["theme: %s"]:format(ns.Theme().name))
end
ns.CacheSize = function() local n = 0 for _ in pairs(factCache) do n = n + 1 end return n end
ns.ButtonCount = function() local n = 0 for _, t in pairs(buttons) do for _ in pairs(t) do n = n + 1 end end return n end
ns.BagsOpen = function() return main ~= nil and main:IsShown() end
-- Undo for Auto-size and Reset: the Window settings from just before
local undo
ns.CanUndoWindow = function() return undo ~= nil end
ns.UndoWindow = function()
    if not undo then return end
    for _, k in ipairs(Logic.WINDOW_KEYS) do dbagDB[k] = undo[k] end
    undo = nil
    local pt = dbagDB.point
    if pt then
        main:ClearAllPoints()
        main:SetPoint(pt[1], UIParent, pt[2], pt[3], pt[4])
    else
        ns.ResetPosition()
    end
    ApplyLook()
    UpdateLockIcon()
    ns.Refresh()
end
-- The columns and slot size the bags are really drawn at, and the columns the
-- biggest bag asks for: they differ when the window wouldn't fit the screen.
-- nil when the
-- bags haven't been drawn since the settings last changed.
ns.ShownSize = function()
    if drawn.forSize ~= dbagDB.slotSize or drawn.forScale ~= dbagDB.scale then return nil end
    return drawn.cols, drawn.size, drawn.wanted
end
-- Is this item still in the Vendor section? (checked before each sale)
ns.InVendor = function(bag, slot, info)
    return info.hyperlink ~= nil and Categorize(bag, slot, info, Facts(info.hyperlink)) == "vendor"
end
-- Names of the gear in your bags that the Selling rules send to Vendor,
-- leaving out anything placed by hand
ns.VendorMatches = function()
    local names = {}
    for bag = 0, NUM_BAG_SLOTS or 4 do
        for slot = 1, GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local f = info and info.hyperlink and Facts(info.hyperlink)
            if f and not ns.IsLocked(info.itemID) and not dbagDB.assign[info.itemID] and not ns.Marks()[bag .. ":" .. slot]
                and Logic.VendorByRule(info, f, VendorRule()) then
                names[#names + 1] = info.hyperlink:match("%[(.-)%]") or C_Item.GetItemNameByID(info.itemID) or "?"
            end
        end
    end
    return names
end
ns.ResetWindow = function()
    undo = Logic.WindowSnapshot(dbagDB)
    Logic.ResetWindow(dbagDB, defaults)
    ns.ResetPosition()
    ApplyLook()
    ns.ApplyTheme()
    UpdateLockIcon()
    RequestRefresh()
end
-- The height of the window's top at a given width, down to the items (also
-- for Auto-size)
ns.TopFor = function(w)
    if main.native and main.native:IsShown() then return (select(3, Logic.PlainTop(w, ART_K))) end
    local t = main.art and Logic.ArtTopRow(main.art.set, w, ART_K)
    return t and t.headerH or HEADER_H
end
-- Auto-size (KAN-52): what suits this screen and these bags, from the last
-- time the window was drawn (nil before it's been opened)
ns.WindowRecommendation = function()
    return scan.fit and Logic.RecommendWindow(scan.fit)
end
ns.AutoSizeWindow = function()
    local r = ns.WindowRecommendation()
    if not r then return nil end
    undo = Logic.WindowSnapshot(dbagDB)
    dbagDB.slotSize, dbagDB.scale = r.slotSize, r.scale
    ApplyLook()
    RequestRefresh()
    return r
end
ns.ResetPosition = function()
    dbagDB.point = nil
    main:ClearAllPoints()
    main:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -80, 120)
end
ns.SetMinimapShown = function(show)
    dbagDB.minimap.hide = not show
    local mb = _G.dbagMinimapButton
    if mb then mb:SetShown(show) end
end

----------------------------------------------------------------------
-- Shortcut hints in item tooltips. Uses the game's tooltip hook, which
-- runs every time an item tooltip is built, so the lines survive
-- Blizzard's constant tooltip refreshes and sit alongside other addons'.
----------------------------------------------------------------------
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip)
        if tooltip ~= GameTooltip or not (dbagDB and dbagDB.keys) then return end
        local ahKey, vendorKey = Logic.ClickText(dbagDB.keys, "ah"), Logic.ClickText(dbagDB.keys, "vendor")
        local mailKey, keepKey = Logic.ClickText(dbagDB.keys, "mail"), Logic.ClickText(dbagDB.keys, "keep")
        local owner = tooltip:GetOwner()
        local o = owner and overlay[owner]
        if not (o and o.hasItem) then return end
        local info = GetContainerItemInfo(owner:GetParent():GetID(), owner:GetID())
        if info and ns.IsLocked(info.itemID) then return ns.LockedLines(tooltip, not ahOpen) end
        if not (ahKey or vendorKey or mailKey or keepKey) then return end
        local sa = ns.Marks()[owner:GetParent():GetID() .. ":" .. owner:GetID()]
        local assigned = info and (sa and sa.id == info.itemID and sa.to or dbagDB.assign[info.itemID])
        if ahOpen then return end -- shortcuts pause at the Auction House; nothing to add
        local a = ns.Theme().accent
        tooltip:AddLine(" ")
        if ahKey then
            tooltip:AddLine((assigned == "ah" and L["dBag: %s to put back to automatic sorting"]
                or L["dBag: %s to move to Auction House"]):format(ahKey), a[1], a[2], a[3])
        end
        if vendorKey then
            tooltip:AddLine((assigned == "vendor" and L["dBag: %s to put back to automatic sorting"]
                or L["dBag: %s to move to Vendor"]):format(vendorKey), a[1], a[2], a[3])
        end
        if mailKey and not (info and info.isBound and assigned ~= "mail") then -- soulbound: nothing to offer
            local asks = info and not info.isBound and ns.AsksWho and ns.AsksWho()
            tooltip:AddLine((asks and (assigned == "mail" and L["%s to change who it's for"] or L["%s to send to an alt"])
                or assigned == "mail" and L["%s to take out of Mail to Alt"]
                or L["%s to Mail to Alt"]):format(mailKey), a[1], a[2], a[3])
        end
        if keepKey then tooltip:AddLine(L["%s to lock"]:format(keepKey), a[1], a[2], a[3]) end
    end)
end
