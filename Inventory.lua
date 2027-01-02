-- dbag character inventory: an account-wide record of what each of your
-- characters carries, used for item counts in tooltips, gold across your
-- characters, and the hunter low-ammo warning.
--
-- Light by design: bags are recorded at most once a second after they
-- change, the bank only while it's open, and nothing runs otherwise.

local ADDON, ns = ...
if ns.off then return end -- dCore is too old: see Init.lua
local L, Log, TAG = ns.L, ns.Log, ns.TAG
local C_Container, C_Item, C_Timer = C_Container, C_Item, C_Timer
local GetInfo = C_Container.GetContainerItemInfo

local myKey, rec
local bankOpen = false

----------------------------------------------------------------------
-- Which containers count as bags and as bank
----------------------------------------------------------------------
local function BagIDs()
    local t = {}
    for bag = 0, (NUM_BAG_SLOTS or 4) do t[#t + 1] = bag end
    local reagent = Enum.BagIndex and Enum.BagIndex.ReagentBag
    if reagent and reagent > (NUM_BAG_SLOTS or 4) then t[#t + 1] = reagent end
    local keyring = Enum.BagIndex and Enum.BagIndex.Keyring
    if keyring then t[#t + 1] = keyring end
    return t
end

-- WoW Forever's bank: CharacterBankTab_1..9 (the bank itself plus its bag slots)
local bankIDs
function ns.BankBagIDs()
    if not bankIDs then
        bankIDs = {}
        for i = 1, 9 do
            local id = Enum.BagIndex and Enum.BagIndex["CharacterBankTab_" .. i]
            if id then bankIDs[#bankIDs + 1] = id end
        end
        if #bankIDs == 0 and Enum.BagIndex and Enum.BagIndex.Bank then
            bankIDs[1] = Enum.BagIndex.Bank -- older bank layout
        end
    end
    return bankIDs
end

ns.BagIDs = function() -- the bags you carry, without the keyring
    local t, keyring = {}, Enum.BagIndex and Enum.BagIndex.Keyring
    for _, bag in ipairs(BagIDs()) do if bag ~= keyring then t[#t + 1] = bag end end
    return t
end

function ns.IsBankBag(bag)
    for i, id in ipairs(ns.BankBagIDs()) do if id == bag then return i end end
end

-- A slot-by-slot copy of one bag, so it can be shown later from anywhere
-- (your bank away from a banker, or an alt's bags and bank). Kept small, as
-- EllesmereUIBags does: each item as its item string, a count only above 1,
-- and which slots are soulbound. Nil for a bag with no slots.
local Logic = ns.Logic
local function ReadContainer(bag)
    local n = C_Container.GetContainerNumSlots(bag)
    local keyring = Enum.BagIndex and Enum.BagIndex.Keyring
    if bag == keyring and GetKeyRingSize then n = math.min(GetKeyRingSize() or n, n) end
    if n <= 0 then return nil end
    local name, icon
    if ns.BagNameAndIcon then name, icon = ns.BagNameAndIcon(bag) end
    local _, family = C_Container.GetContainerNumFreeSlots(bag)
    local c = { id = bag, name = name, icon = icon, size = n, items = {}, counts = {}, bound = {},
        reagent = (bag == (Enum.BagIndex and Enum.BagIndex.ReagentBag)) or nil,
        special = (bag ~= 0 and family and family ~= 0) or nil }
    for slot = 1, n do
        local info = GetInfo(bag, slot)
        if info and info.itemID then
            c.items[slot] = Logic.ItemString(info.hyperlink) or ("item:" .. info.itemID)
            if (info.stackCount or 1) > 1 then c.counts[slot] = info.stackCount end
            if info.isBound then c.bound[slot] = true end
        end
    end
    return c
end

-- Bags that changed since they were last saved (BAG_UPDATE says which)
local dirty = {}

-- Characters on this realm, you first, then by name: { key, rec } pairs
function ns.Characters()
    local list = {}
    for key, r in pairs(dbagInventory or {}) do
        if Logic.RealmOf(key) == Logic.RealmOf(myKey) then list[#list + 1] = { key = key, rec = r } end
    end
    table.sort(list, function(a, b)
        if (a.key == myKey) ~= (b.key == myKey) then return a.key == myKey end
        return (a.rec.name or a.key) < (b.rec.name or b.key)
    end)
    return list
end
function ns.MyKey() return myKey end
function ns.MyRecord() return rec end

-- Removes a character you no longer play from dbag's records (not yourself)
function ns.ForgetCharacter(key)
    if not key or key == myKey or not dbagInventory then return false end
    dbagInventory[key] = nil
    return true
end
function ns.CharacterRecord(key) return dbagInventory and dbagInventory[key] end

----------------------------------------------------------------------
-- Recording
----------------------------------------------------------------------
local ammoWarned = false

-- This character's marked stacks (Mail to Alt, Vendor, Auction House):
-- "bag:slot" -> { id = itemID, to = section, who = alt's key for mail }.
-- Kept per character: a bag slot means something different on each of them.
local noMarks = {} -- before login
function ns.Marks() return rec and rec.marks or noMarks end

-- The items you've locked, so dBag never sells or mails them (Lock.lua):
-- { [itemID] = true }, for this character. Every copy of the item is locked.
local noLocks = {} -- before login
function ns.Locks() return rec and rec.locked or noLocks end
-- A piece of one of your gear sets counts as locked too (Wardrobe.lua)
function ns.IsLocked(itemID)
    return itemID ~= nil and (ns.Locks()[itemID] == true or (ns.InGearSet ~= nil and ns.InGearSet(itemID)))
end

-- Forever's UnitName gives the surname second (elsewhere that's the realm)
local function SaveName()
    local first, last = UnitName("player")
    if first then rec.name, rec.surname = first, last or "" end
end

-- The warning itself: a raid-warning style message mid-screen, its sound,
-- and a line in chat. preview: shown from the settings' Test button.
local function ShowAmmoWarning(ammo, word, preview)
    local msg = L["Low on ammo: %d %s left"]:format(ammo, word)
    if RaidNotice_AddMessage and RaidWarningFrame then
        RaidNotice_AddMessage(RaidWarningFrame, msg, ChatTypeInfo and ChatTypeInfo.RAID_WARNING or { r = 1, g = 0.5, b = 0 })
    end
    if SOUNDKIT and SOUNDKIT.RAID_WARNING then PlaySound(SOUNDKIT.RAID_WARNING) end
    print(TAG .. msg .. (preview and (" " .. L["(just a test)"]) or ""))
end

function ns.TestAmmoWarning()
    local limit = dbagDB and dbagDB.ammoWarn or 0
    ShowAmmoWarning(limit > 0 and math.max(0, limit - 1) or 199, L["arrows"], true)
end

local function CheckAmmo()
    if select(2, UnitClass("player")) ~= "HUNTER" then return end
    local limit = dbagDB and dbagDB.ammoWarn or 0
    if limit <= 0 then return end
    local counts = { arrows = 0, bullets = 0, rounds = 0 }
    for _, bag in ipairs(BagIDs()) do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local info = GetInfo(bag, slot)
            if info and info.itemID then
                local _, _, _, _, _, classID, subclassID = C_Item.GetItemInfoInstant(info.itemID)
                if classID == 6 then
                    local kind = Logic.AmmoKind(subclassID)
                    counts[kind] = counts[kind] + (info.stackCount or 1)
                end
            end
        end
    end
    local ammo = counts.arrows + counts.bullets + counts.rounds
    if ammo < limit and not ammoWarned then
        ammoWarned = true
        -- named by what's in the bags when it's all one kind
        local word = (ammo == counts.arrows and ammo > 0 and L["arrows"])
            or (ammo == counts.bullets and ammo > 0 and L["bullets"]) or L["rounds"]
        ShowAmmoWarning(ammo, word)
        Log("INFO", "ammo warning at %d rounds", ammo)
    elseif ammo >= limit then
        ammoWarned = false -- warn again next time it runs low
    end
end

local function RecordBags()
    if not rec then return end
    local ids = BagIDs()
    rec.snapBags = Logic.RefreshContainers(rec.snapBags, ids, dirty, ReadContainer)
    for _, id in ipairs(ids) do dirty[id] = nil end
    rec.bags = Logic.CountsIn(rec.snapBags, wipe(rec.bags or {}))
    wipe(rec.equipped)
    for slot = 1, 19 do
        local id = GetInventoryItemID("player", slot)
        if id then rec.equipped[id] = (rec.equipped[id] or 0) + 1 end
    end
    rec.gold = GetMoney()
    rec.level = UnitLevel("player")
    rec.updated = time()
    rec.snapBagsAt = time()
    ns.SafeCall("ammo check", CheckAmmo)
end

local function RecordBank()
    if rec and bankOpen then
        local ids = ns.BankBagIDs()
        rec.snapBank = Logic.RefreshContainers(rec.snapBank, ids, dirty, ReadContainer)
        for _, id in ipairs(ids) do dirty[id] = nil end
        rec.bank = Logic.CountsIn(rec.snapBank, wipe(rec.bank or {}))
        rec.snapBankAt = time()
    end
end

local pending
local function Soon(fn)
    if pending then return end
    pending = true
    C_Timer.After(1, function() pending = false; ns.SafeCall("record", fn) end)
end

----------------------------------------------------------------------
-- Tooltip: how many of this item each character has
----------------------------------------------------------------------
local function ClassColor(class, text)
    local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    return c and ("|c" .. (c.colorStr or "ffffffff") .. text .. "|r") or text
end

-- Same realm as the character you're playing (compared by their saved keys,
-- since WoW Forever can report a blank realm name)
local function SameRealm(key)
    return Logic.RealmOf(key) == Logic.RealmOf(myKey)
end

local function AddCounts(tooltip, itemID)
    if not (dbagInventory and itemID and dbagDB and dbagDB.showCounts) then return end
    local rows, total = {}, 0
    for key, r in pairs(dbagInventory) do
        if SameRealm(key) then
            local b, k, e = r.bags[itemID] or 0, r.bank[itemID] or 0, r.equipped[itemID] or 0
            local n = b + k + e
            if n > 0 then
                local parts = {}
                if b > 0 then parts[#parts + 1] = L["Bags %d"]:format(b) end
                if k > 0 then parts[#parts + 1] = L["Bank %d"]:format(k) end
                if e > 0 then parts[#parts + 1] = L["Equipped %d"]:format(e) end
                rows[#rows + 1] = { name = ClassColor(r.class, Logic.FullName(r)), n = n, detail = table.concat(parts, ", ") }
                total = total + n
            end
        end
    end
    if #rows == 0 then return end
    table.sort(rows, function(a, c) return a.n > c.n end)
    tooltip:AddLine(" ")
    for _, row in ipairs(rows) do
        tooltip:AddDoubleLine(row.name .. ": " .. row.n, row.detail, 1, 1, 1, 0.75, 0.75, 0.75)
    end
    if #rows > 1 then tooltip:AddDoubleLine(L["Total"], total, 1, 0.82, 0, 1, 0.82, 0) end
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
        if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
        ns.SafeCall("tooltip counts", AddCounts, tooltip, data and data.id)
    end)
end

-- Gold on every character on this realm (hover the gold in dbag's footer)
function ns.GoldTooltip(owner)
    if not dbagInventory then return end
    GameTooltip:SetOwner(owner, "ANCHOR_TOP")
    GameTooltip:SetText(L["Gold on this realm"])
    local rows, total = {}, 0
    for key, r in pairs(dbagInventory) do
        if SameRealm(key) and (r.gold or 0) > 0 then
            rows[#rows + 1] = r
            total = total + r.gold
        end
    end
    table.sort(rows, function(a, c) return (a.gold or 0) > (c.gold or 0) end)
    for _, r in ipairs(rows) do
        GameTooltip:AddDoubleLine(ClassColor(r.class, Logic.FullName(r)), GetMoneyString(r.gold, true), 1, 1, 1, 1, 1, 1)
    end
    if #rows > 1 then GameTooltip:AddDoubleLine(L["Total"], GetMoneyString(total, true), 1, 0.82, 0, 1, 1, 1) end
    GameTooltip:AddLine(L["Click to ask an alt for gold."], 0.5, 0.85, 1)
    GameTooltip:Show()
end

----------------------------------------------------------------------
-- Events (always on, but each one is cheap)
----------------------------------------------------------------------
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function(_, event, arg)
    if event == "BAG_UPDATE" then -- note which bag changed; it's saved shortly after
        if arg then dirty[arg] = true end
        return
    end
    if event == "PLAYER_LOGIN" then
        dbagInventory = dbagInventory or {}
        local name, realm = (UnitName("player")), GetRealmName()
        local class = select(2, UnitClass("player"))
        -- keyed by the game's character id too: Forever allows two characters
        -- with the same name on one realm (see Logic.CharacterKey)
        myKey = Logic.CharacterKey(name, realm, UnitGUID and UnitGUID("player"))
        local known = dbagInventory[myKey] ~= nil
            or Logic.AdoptOldRecord(dbagInventory, myKey, name .. "-" .. realm, class)
        rec = dbagInventory[myKey] or {}
        rec.class = class
        SaveName()
        rec.marks, rec.locked = rec.marks or {}, rec.locked or {}
        -- marks were shared by every character before 1.6.0: whoever logs in
        -- first takes them; any that don't fit their bags drop out by themselves
        if dbagDB and dbagDB.slotAssign then
            for k, m in pairs(dbagDB.slotAssign) do rec.marks[k] = rec.marks[k] or m end
            dbagDB.slotAssign = nil
        end
        -- the look is dCore's now: hand over what was picked here before 1.7.0
        -- (a character's own theme, or before 1.2.0 the one for them all). A new
        -- character has nothing to hand over, and starts on its class's theme.
        local old = dbagDB or {}
        if rec.theme == nil then rec.theme = known and old.theme or false end -- false: nothing to hand over, next time either
        local look = { theme = rec.theme, design = old.frameDesign, font = old.font ~= "game" and old.font or nil }
        rec.faction = UnitFactionGroup("player")
        rec.bags, rec.bank, rec.equipped = rec.bags or {}, rec.bank or {}, rec.equipped or {}
        dbagInventory[myKey] = rec
        for _, e in ipairs({ "BAG_UPDATE", "BAG_UPDATE_DELAYED", "PLAYER_MONEY", "PLAYER_EQUIPMENT_CHANGED",
            "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "PLAYERBANKSLOTS_CHANGED" }) do
            f:RegisterEvent(e)
        end
        ns.SafeCall("look", dCore.BringLook, look)
        ns.SafeCall("record", RecordBags)
    elseif event == "PLAYER_MONEY" then
        if rec then rec.gold = GetMoney() end
    elseif event == "BANKFRAME_OPENED" then
        bankOpen = true
        for _, id in ipairs(ns.BankBagIDs()) do dirty[id] = true end -- read the whole bank once per visit
        C_Timer.After(0.5, function() ns.SafeCall("record bank", RecordBank) end)
    elseif event == "BANKFRAME_CLOSED" then
        RecordBank()
        bankOpen = false
    elseif event == "PLAYERBANKSLOTS_CHANGED" then
        local first = ns.BankBagIDs()[1]
        if first then dirty[first] = true end
        Soon(RecordBank)
    else -- bags or equipment changed
        Soon(function() RecordBags(); RecordBank() end)
    end
end)
