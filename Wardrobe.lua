-- dBag wardrobe: your character in their gear, with the game's own equipment
-- sets beside them. Pick a set to see it on, Wear it, save what you're wearing
-- as a new one, or delete one. The sets are the game's (C_EquipmentSet), so
-- they're the same ones as in its Equipment Manager.
--
-- Pieces of any set are kept safe like locked items: never sold or mailed
-- (ns.IsLocked in Inventory.lua asks ns.InGearSet).

local _, ns = ...
if ns.off then return end -- dCore is too old: see Init.lua
local L, Logic = ns.L, ns.Logic
local TAG = ns.TAG
local WHITE = "Interface\\Buttons\\WHITE8x8"
local QUESTION = 134400

local W, H, SIDE, TOP, FOOT = 640, 500, 24, 64, 30
local SLOT, GAP = 36, 6
local MODEL_W = 330
local ROW_H, BTN_H = 46, 24
local WEAR_W = 52
-- The game's slot numbers, as its character window lays them out
local LEFT = { 1, 2, 3, 15, 5, 4, 19, 9 }     -- head, neck, shoulder, back, chest, shirt, tabard, wrist
local RIGHT = { 10, 6, 7, 8, 11, 12, 13, 14 } -- hands, waist, legs, feet, rings, trinkets
local BOTTOM = { 16, 17, 18 }                 -- main hand, off hand, ranged

local frame
local rows, slots = {}, {}
local picked          -- the set you're looking at: its id, or nil for what you have on
local inSet = {}      -- { [itemID] = true } for every piece of every set
local known = false   -- inSet has been filled since the sets last changed
local filledAt = 0    -- when, by GetTime()
local FRESH = 1       -- seconds inSet is trusted for: the game may not say when the sets change

local function Sets() return C_EquipmentSet end

-- Whether the game has equipment sets here at all
function ns.GearSetsOn()
    local s = Sets()
    if not (s and s.GetEquipmentSetIDs and s.GetEquipmentSetInfo and s.UseEquipmentSet) then return false end
    return not s.CanUseEquipmentSets or s.CanUseEquipmentSets() and true or false
end

-- { id, name, icon, worn, pieces, away } for each set, by name.
-- away: pieces that are neither on you nor in your bags (the bank, or gone)
local function List()
    local out = {}
    if not ns.GearSetsOn() then return out end
    for _, id in ipairs(Sets().GetEquipmentSetIDs() or {}) do
        local name, icon, _, worn, pieces, on, inBags = Sets().GetEquipmentSetInfo(id)
        if name then
            out[#out + 1] = { id = id, name = name, icon = icon or QUESTION, worn = worn and true or false,
                pieces = pieces or 0, away = Logic.GearAway(pieces, on, inBags) }
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end
ns.GearSets = List

-- A set's pieces: { [slot] = itemID }
local function Pieces(id)
    local s = Sets()
    local ids = s.GetItemIDs and s.GetItemIDs(id) or {}
    local out = {}
    for slot, item in pairs(ids) do
        if type(item) == "number" and item > 1 then out[slot] = item end -- 0 and 1 mean empty and ignored
    end
    return out
end

function ns.InGearSet(itemID)
    -- Never trusted for long, so a sale or a letter always goes by the sets as they are
    -- now, even if the game sent no word of a change
    local now = GetTime()
    if not known or now - filledAt >= FRESH or now < filledAt then
        wipe(inSet)
        known, filledAt = true, now
        if ns.GearSetsOn() then
            for _, id in ipairs(Sets().GetEquipmentSetIDs() or {}) do
                for _, item in pairs(Pieces(id)) do inSet[item] = true end
            end
        end
    end
    return inSet[itemID] == true
end

----------------------------------------------------------------------
-- Your character
----------------------------------------------------------------------
local function Dress()
    local m = frame.model
    if not m then return end
    if m.SetUnit then m:SetUnit("player") end
    if not picked then return end
    if m.Undress then m:Undress() end
    if m.TryOn then for _, item in pairs(Pieces(picked)) do m:TryOn("item:" .. item) end end
end

local function SlotTip(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if self.item then GameTooltip:SetHyperlink("item:" .. self.item)
    elseif not picked and GameTooltip.SetInventoryItem and GetInventoryItemID("player", self.slot) then
        GameTooltip:SetInventoryItem("player", self.slot)
    else GameTooltip:Hide() return end
    GameTooltip:Show()
end

local function NewSlot(parent, slot)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(SLOT, SLOT)
    b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    b:SetBackdropColor(0, 0, 0, 0.55)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 2, -2)
    b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.slot = slot
    b:SetScript("OnEnter", SlotTip)
    b:SetScript("OnLeave", GameTooltip_Hide)
    slots[#slots + 1] = b
    return b
end

local function FillSlots(th)
    local pieces = picked and Pieces(picked)
    for _, b in ipairs(slots) do
        local icon
        if pieces then
            b.item = pieces[b.slot]
            icon = b.item and (C_Item.GetItemIconByID and C_Item.GetItemIconByID(b.item) or QUESTION)
        else
            b.item = nil
            icon = GetInventoryItemTexture("player", b.slot)
        end
        b.icon:SetTexture(icon)
        b.icon:SetShown(icon ~= nil)
        b:SetBackdropBorderColor(th.trim[1], th.trim[2], th.trim[3], icon and 0.9 or 0.4)
    end
end

----------------------------------------------------------------------
-- The sets
----------------------------------------------------------------------
local function Fighting()
    if not InCombatLockdown() then return false end
    print(TAG .. L["You can't change gear in a fight."])
    return true
end

-- The sets may have changed: look again, now and in a moment, since the game
-- doesn't always say when it's done
local function Changed()
    known = false
    if ns.BumpLook then ns.BumpLook() end
    if ns.Refresh and ns.BagsOpen and ns.BagsOpen() then ns.Refresh() end -- the marks on set pieces
    ns.RefreshWardrobe()
end
local function Did()
    Changed()
    C_Timer.After(0.3, Changed)
end

local function Wear(id)
    if Fighting() then return end
    Sets().UseEquipmentSet(id)
    Did()
end

local function Row(i)
    local r = rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, frame.list, "BackdropTemplate")
    r:SetHeight(ROW_H)
    r:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(ROW_H - 12, ROW_H - 12)
    r.icon:SetPoint("LEFT", 6, 0)
    r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    r.name = ns.Text(r, "GameFontHighlight")
    r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, -1)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    r.sub = ns.Text(r, "GameFontHighlightSmall")
    r.sub:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 8, 1)
    r.sub:SetJustifyH("LEFT")
    r.sub:SetWordWrap(false)
    r.state = ns.Text(r, "GameFontHighlightSmall")
    r.state:SetPoint("RIGHT", -10, 0)
    r.wear = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
    r.wear:SetSize(WEAR_W, BTN_H)
    r.wear:SetPoint("RIGHT", -8, 0)
    r.wear:SetText(L["Wear"])
    r.wear.face = dCore.ButtonFace(r.wear)
    r.wear:SetScript("OnClick", function() Wear(r.id) end)
    r.name:SetPoint("RIGHT", r.wear, "LEFT", -6, 0)
    r.sub:SetPoint("RIGHT", r.wear, "LEFT", -6, 0)
    r:SetScript("OnClick", function() -- look at it, or back to what you have on
        picked = picked ~= r.id and r.id or nil
        ns.RefreshWardrobe()
    end)
    r:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L["Click to see it on your character."], 1, 1, 1)
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", GameTooltip_Hide)
    rows[i] = r
    return r
end

local function Fill()
    local th = ns.Theme()
    local list = List()
    local still = false
    for _, s in ipairs(list) do still = still or s.id == picked end
    if not still then picked = nil end
    local ink = dCore.Ink(th)
    for i, s in ipairs(list) do
        local r = Row(i)
        r.id = s.id
        r.icon:SetTexture(s.icon)
        r.name:SetText(s.name)
        r.name:SetTextColor(th.text[1], th.text[2], th.text[3])
        r.sub:SetText(Logic.GearLine(s.pieces, s.away, L))
        r.sub:SetTextColor(th.muted[1], th.muted[2], th.muted[3])
        r.state:SetShown(s.worn)
        r.state:SetText(L["Wearing"])
        r.state:SetTextColor(0.45, 0.85, 0.45) -- the same green on every theme: it's a state
        r.wear:SetShown(not s.worn)
        r.wear.face:Paint(th)
        local on = s.id == picked
        r:SetBackdropColor(ink[1], ink[2], ink[3], on and 0.16 or 0.05)
        r:SetBackdropBorderColor(th.trim[1], th.trim[2], th.trim[3], on and 0.9 or 0.35)
        r:SetPoint("TOPLEFT", 0, -(i - 1) * (ROW_H + GAP))
        r:SetPoint("RIGHT")
        r:Show()
    end
    for i = #list + 1, #rows do rows[i]:Hide() end
    frame.none:SetShown(#list == 0)
    frame.none:SetTextColor(th.muted[1], th.muted[2], th.muted[3])
    frame.list:SetHeight(math.max(#list * (ROW_H + GAP), 1))
    local room = frame.scroll:GetHeight()
    frame.scroll:GetScript("OnScrollRangeChanged")(frame.scroll, nil, math.max(#list * (ROW_H + GAP) - GAP - room, 0))
    frame.save:SetEnabled(picked ~= nil)
    frame.delete:SetEnabled(picked ~= nil)
    for _, b in ipairs({ frame.new, frame.save, frame.delete }) do b.face:Paint(th) end
    frame.modelBox:SetBackdropBorderColor(th.trim[1], th.trim[2], th.trim[3], 0.6)
    frame.scroll.bar:Paint(th)
    FillSlots(th)
    Dress()
end

function ns.RefreshWardrobe()
    if frame and frame:IsShown() then ns.SafeCall("wardrobe", Fill) end
end

local function SetName(id)
    local name = Sets().GetEquipmentSetInfo(id)
    return name or "?"
end

StaticPopupDialogs["DBAG_NEW_GEAR_SET"] = {
    text = L["Name the set you're wearing:"],
    button1 = SAVE or L["Save"], button2 = CANCEL or L["Cancel"],
    hasEditBox = true, maxLetters = 16,
    OnAccept = function(self) ns.NewGearSet((self.editBox or self.EditBox):GetText()) end,
    EditBoxOnEnterPressed = function(self)
        ns.NewGearSet(self:GetText())
        self:GetParent():Hide()
    end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}
StaticPopupDialogs["DBAG_SAVE_GEAR_SET"] = {
    text = L["Save what you're wearing as %s?"],
    button1 = YES, button2 = NO,
    OnAccept = function(_, id) Sets().SaveEquipmentSet(id); Did() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}
StaticPopupDialogs["DBAG_DELETE_GEAR_SET"] = {
    text = L["Delete the set %s? Your gear stays where it is."],
    button1 = YES, button2 = NO,
    OnAccept = function(_, id) Sets().DeleteEquipmentSet(id); Did() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

-- Saves what you're wearing under a new name. The picture is your chest piece's,
-- or your weapon's
function ns.NewGearSet(name)
    name = (name or ""):match("^%s*(.-)%s*$")
    if name == "" then return false end
    for _, s in ipairs(List()) do
        if s.name == name then print(TAG .. L["You already have a set called %s."]:format(name)) return false end
    end
    local icon = GetInventoryItemTexture("player", 5) or GetInventoryItemTexture("player", 16) or QUESTION
    Sets().CreateEquipmentSet(name, icon)
    Did()
    return true
end

local function Ask(which)
    if not picked then return end
    local popup = StaticPopup_Show(which, SetName(picked))
    if popup then popup.data = picked end
end

----------------------------------------------------------------------
-- The window
----------------------------------------------------------------------
local function FootButton(f, text, tip, click)
    local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    b:SetHeight(BTN_H)
    b:SetText(text)
    b.face = dCore.ButtonFace(b)
    b:SetScript("OnClick", click)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(tip, 1, 1, 1)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    return b
end

local function BuildModel(box)
    local ok, m = pcall(CreateFrame, "DressUpModel", nil, box)
    if not ok or not m then return nil end
    m:SetPoint("TOPLEFT", SLOT + 2 * GAP, -GAP)
    m:SetPoint("BOTTOMRIGHT", -(SLOT + 2 * GAP), SLOT + 2 * GAP)
    -- drag to turn them round
    local from, facing
    m:EnableMouse(true)
    m:SetScript("OnMouseDown", function(self)
        from, facing = GetCursorPosition(), self.GetFacing and self:GetFacing() or 0
        self:SetScript("OnUpdate", function(me)
            if from and me.SetFacing then me:SetFacing(facing + (GetCursorPosition() - from) / 80) end
        end)
    end)
    m:SetScript("OnMouseUp", function(self) from = nil; self:SetScript("OnUpdate", nil) end)
    m:SetScript("OnHide", function(self) from = nil; self:SetScript("OnUpdate", nil) end)
    return m
end

local function Build()
    local f = CreateFrame("Frame", "dbagWardrobeFrame", UIParent)
    f:SetSize(W, H)
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) if not dbagDB.locked then self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, rp, x, y = self:GetPoint()
        dbagDB.wardrobePoint = { p, rp, x, y }
    end)
    local at = dbagDB.wardrobePoint
    if at then f:SetPoint(at[1], UIParent, at[2], at[3], at[4]) else f:SetPoint("CENTER") end
    f:Hide()
    table.insert(UISpecialFrames, "dbagWardrobeFrame") -- Escape closes it

    local box = CreateFrame("Frame", nil, f, "BackdropTemplate")
    box:SetPoint("TOPLEFT", SIDE, -TOP)
    box:SetSize(MODEL_W, H - TOP - FOOT)
    box:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    box:SetBackdropColor(0, 0, 0, 0.45)
    f.modelBox = box
    f.model = BuildModel(box)
    for i, slot in ipairs(LEFT) do NewSlot(box, slot):SetPoint("TOPLEFT", GAP, -GAP - (i - 1) * (SLOT + GAP)) end
    for i, slot in ipairs(RIGHT) do NewSlot(box, slot):SetPoint("TOPRIGHT", -GAP, -GAP - (i - 1) * (SLOT + GAP)) end
    for i, slot in ipairs(BOTTOM) do
        NewSlot(box, slot):SetPoint("BOTTOM", (i - 2) * (SLOT + GAP), GAP)
    end

    local right = W - 2 * SIDE - MODEL_W - 12
    local listW = right - 14 -- less the scroll bar
    f.scroll = ns.SlimScroll(f)
    f.scroll:SetPoint("TOPLEFT", box, "TOPRIGHT", 12, 0)
    f.scroll:SetSize(listW, H - TOP - FOOT - BTN_H - 10)
    f.scroll.bar:SetPoint("TOPLEFT", f.scroll, "TOPRIGHT", 5, 0)
    f.scroll.bar:SetPoint("BOTTOMLEFT", f.scroll, "BOTTOMRIGHT", 5, 0)
    f.list = CreateFrame("Frame", nil, f.scroll)
    f.list:SetSize(listW, 1)
    f.scroll:SetScrollChild(f.list)
    f.none = ns.Text(f.list, "GameFontHighlight")
    f.none:SetPoint("TOPLEFT")
    f.none:SetWidth(listW)
    f.none:SetJustifyH("LEFT")
    f.none:SetSpacing(3)
    f.none:SetText(L["No sets yet. Put your gear on and click New set."])

    -- three buttons, all the same size
    local bw = math.floor((right - 2 * GAP) / 3)
    f.new = FootButton(f, L["New set"], L["Saves what you're wearing as a new set."], function()
        if ns.GearSetsOn() then StaticPopup_Show("DBAG_NEW_GEAR_SET") end
    end)
    f.save = FootButton(f, L["Save"], L["Updates the picked set to what you're wearing."], function() Ask("DBAG_SAVE_GEAR_SET") end)
    f.delete = FootButton(f, L["Delete"], L["Deletes the picked set."], function() Ask("DBAG_DELETE_GEAR_SET") end)
    f.new:SetPoint("BOTTOMLEFT", box, "BOTTOMRIGHT", 12, 0)
    f.save:SetPoint("LEFT", f.new, "RIGHT", GAP, 0)
    f.delete:SetPoint("LEFT", f.save, "RIGHT", GAP, 0)
    for _, b in ipairs({ f.new, f.save, f.delete }) do b:SetWidth(bw) end

    f.rows, f.slots = rows, slots
    ns.DressWindow(f, { title = L["%s's Wardrobe"]:format(UnitName("player") or ""), back = "BackSettings", paint = function() Fill() end })
    return f
end

function ns.ToggleWardrobe()
    if not ns.GearSetsOn() then
        print(TAG .. L["Gear sets aren't available on this character yet."])
        return
    end
    frame = frame or Build()
    frame:SetShown(not frame:IsShown())
    picked = nil
    ns.RefreshWardrobe()
end
function ns.WardrobeFrame() return frame end

-- The sets or your gear have changed
local watch = CreateFrame("Frame")
for _, event in ipairs({ "EQUIPMENT_SETS_CHANGED", "EQUIPMENT_SWAP_FINISHED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_ENTERING_WORLD" }) do
    pcall(watch.RegisterEvent, watch, event) -- not every one may exist on Forever
end
watch:SetScript("OnEvent", function() ns.SafeCall("wardrobe", Changed) end)
