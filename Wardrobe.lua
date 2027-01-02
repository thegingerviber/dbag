-- dBag armoury: your character stands once for each of the game's own equipment
-- sets, wearing it. Bring a set forward to see its pieces and what's in the bank
-- or missing, Wear it, save what you're wearing as a new one, or delete one.
-- The sets are the game's (C_EquipmentSet), the same ones as in its Equipment
-- Manager.
--
-- Two layouts while Dave chooses between them (dbagDB.armouryLayout): "armoury",
-- three sets side by side and the same size, and "parade", the picked set in
-- the middle, bigger and lit, with its neighbours either side.
--
-- Pieces of any set are kept safe like locked items: never sold or mailed
-- (ns.IsLocked in Inventory.lua asks ns.InGearSet).

local _, ns = ...
if ns.off then return end -- dCore is too old: see Init.lua
local L, Logic = ns.L, ns.Logic
local TAG = ns.TAG
local WHITE = "Interface\\Buttons\\WHITE8x8"
local QUESTION = 134400

local W, H, SIDE, TOP, FOOT = 620, 524, 24, 64, 30
local STAGE_H = 270              -- where your character stands
local PLATE_H = 24               -- a set's name, under them
local ICON, GAP = 30, 6          -- a set's pieces
local BTN_H = 24
local PER_ROW = 10               -- pieces in a row
local SLOTS = { 1, 2, 3, 15, 5, 4, 19, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 } -- the order pieces are listed in
-- The same on every theme: they say where a piece is
local GREEN, AMBER, RED = { 0.45, 0.85, 0.45 }, { 1, 0.78, 0.3 }, { 1, 0.4, 0.4 }

local frame
local stands, icons = {}, {} -- the three places to stand, and the picked set's pieces
local picked          -- the set brought forward: its id
local first = 1       -- the armoury layout: the set on the left, by its place in the list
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
-- Doing things to the sets
----------------------------------------------------------------------
-- The sets may have changed: look again, now and in a moment, since the game
-- doesn't always say when it's done
local function Restamp() for _, s in ipairs(stands) do s.stamp = s.stamp + 1 end end -- dress them all again
local function Changed()
    known = false
    if ns.BumpLook then ns.BumpLook() end
    if ns.Refresh and ns.BagsOpen and ns.BagsOpen() then ns.Refresh() end -- the marks on set pieces
    ns.RefreshWardrobe()
end
local function Did()
    Restamp()
    Changed()
    C_Timer.After(0.3, function() Restamp(); Changed() end)
end

local function Fighting()
    if not InCombatLockdown() then return false end
    print(TAG .. L["You can't change gear in a fight."])
    return true
end

local function Wear(id)
    if not id or Fighting() then return end
    Sets().UseEquipmentSet(id)
    Did()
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
-- Your character, once for each set on show
----------------------------------------------------------------------
local function Layout() return dbagDB.armouryLayout == "parade" and "parade" or "armoury" end

-- Dresses a stand's character in a set. Only when it changes: loading them isn't free
local function Dress(stand, set)
    local m = stand.model
    if not m then return end
    local want = set.id .. (set.worn and ":worn" or "") .. ":" .. stand.stamp
    if stand.showing == want then return end
    stand.showing = want
    if m.SetUnit then m:SetUnit("player") end
    if set.worn then return end -- as you are
    if m.Undress then m:Undress() end
    if m.TryOn then for _, item in pairs(Pieces(set.id)) do m:TryOn("item:" .. item) end end
end

local function BuildStand(stage, i)
    local s = CreateFrame("Button", nil, stage)
    s.place = i
    s.stamp = 0
    local ok, m = pcall(CreateFrame, "DressUpModel", nil, s)
    if ok and m then
        m:SetPoint("TOPLEFT")
        m:SetPoint("BOTTOMRIGHT", 0, PLATE_H + 4)
        s.model = m
        -- drag to turn them round; a click without a drag picks the set
        local from, facing, moved
        m:EnableMouse(true)
        m:SetScript("OnMouseDown", function(self)
            from, facing, moved = GetCursorPosition(), self.GetFacing and self:GetFacing() or 0, false
            self:SetScript("OnUpdate", function(me)
                local dx = GetCursorPosition() - from
                if math.abs(dx) > 4 then moved = true end
                if moved and me.SetFacing then me:SetFacing(facing + dx / 80) end
            end)
        end)
        m:SetScript("OnMouseUp", function(self)
            self:SetScript("OnUpdate", nil)
            if not moved and s.set then ns.PickGearSet(s.set.id) end
        end)
        m:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
    end
    s.plate = CreateFrame("Button", nil, s, "BackdropTemplate")
    s.plate:SetHeight(PLATE_H)
    s.plate:SetPoint("BOTTOMLEFT", 8, 0)
    s.plate:SetPoint("BOTTOMRIGHT", -8, 0)
    s.plate:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    s.name = ns.Text(s.plate, "GameFontHighlight")
    s.name:SetPoint("CENTER")
    s.name:SetWordWrap(false)
    s.worn = ns.Text(s, "GameFontHighlightSmall")
    s.worn:SetPoint("BOTTOM", s.plate, "TOP", 0, 2)
    s.worn:SetText(L["Wearing"])
    s.worn:SetTextColor(GREEN[1], GREEN[2], GREEN[3])
    local function Pick() if s.set then ns.PickGearSet(s.set.id) end end
    s:SetScript("OnClick", Pick)
    s.plate:SetScript("OnClick", Pick)
    stands[i] = s
    return s
end

-- Puts the three stands where the layout has them
local function PlaceStands(stage, layout)
    local w = stage:GetWidth()
    local third = math.floor((w - 2 * 28) / 3) -- less the arrows
    for i, s in ipairs(stands) do
        local big = layout == "parade" and i == 2
        local small = layout == "parade" and i ~= 2
        local sw = small and third - 30 or third
        local sh = small and STAGE_H - 70 or big and STAGE_H - 8 or STAGE_H - 36
        s:ClearAllPoints()
        s:SetSize(sw, sh)
        s:SetPoint("BOTTOM", stage, "BOTTOM", (i - 2) * third, 6)
        s:SetAlpha(small and 0.8 or 1)
    end
    stage.third = third
end

-- The light behind the one brought forward
local function Light(stage, place)
    stage.light:SetShown(place ~= nil)
    if not place then return end
    stage.light:ClearAllPoints()
    stage.light:SetPoint("TOP", (place - 2) * stage.third, -2)
    stage.light:SetPoint("BOTTOM", (place - 2) * stage.third, 2)
    stage.light:SetWidth(stage.third + 8)
end

----------------------------------------------------------------------
-- Filling the window
----------------------------------------------------------------------
local function Place(list, id)
    for i, s in ipairs(list) do if s.id == id then return i end end
end

local function PieceTip(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetHyperlink("item:" .. self.item)
    if self.where == "bank" then GameTooltip:AddLine(L["In the bank."], AMBER[1], AMBER[2], AMBER[3])
    elseif self.where == "missing" then GameTooltip:AddLine(L["Missing."], RED[1], RED[2], RED[3]) end
    GameTooltip:Show()
end

local function Piece(i)
    local b = icons[i]
    if b then return b end
    b = CreateFrame("Button", nil, frame.detail, "BackdropTemplate")
    b:SetSize(ICON, ICON)
    b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    b:SetBackdropColor(0, 0, 0, 0.55)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 2, -2)
    b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.flag = b:CreateTexture(nil, "OVERLAY") -- a corner of colour: in the bank, or missing
    b.flag:SetSize(9, 9)
    b.flag:SetPoint("TOPRIGHT", -1, -1)
    b:SetPoint("TOPLEFT", 10 + ((i - 1) % PER_ROW) * (ICON + 4), -32 - math.floor((i - 1) / PER_ROW) * (ICON + 4))
    b:SetScript("OnEnter", PieceTip)
    b:SetScript("OnLeave", GameTooltip_Hide)
    icons[i] = b
    return b
end

local function Fill()
    local th = ns.Theme()
    local ink = dCore.Ink(th)
    local list = List()
    local layout = Layout()
    -- the one brought forward: still there, or the one you're wearing, or the first
    local at = picked and Place(list, picked)
    if not at then
        for i, s in ipairs(list) do if s.worn then at = i break end end
        at = at or (#list > 0 and 1 or nil)
        picked = at and list[at].id or nil
    end
    local who
    who, first = Logic.GearStands(#list, at or 1, layout, first)
    PlaceStands(frame.stage, layout)
    local lit
    for i, s in ipairs(stands) do
        local set = who[i] and list[who[i]]
        s.set = set
        s:SetShown(set ~= nil)
        if set then
            local on = set.id == picked
            if on then lit = i end
            s.name:SetText(set.name)
            s.name:SetTextColor(th.text[1], th.text[2], th.text[3])
            s.worn:SetShown(set.worn)
            s.plate:SetBackdropColor(ink[1], ink[2], ink[3], on and 0.22 or 0.06)
            s.plate:SetBackdropBorderColor(th.trim[1], th.trim[2], th.trim[3], on and 1 or 0.4)
            Dress(s, set)
        end
    end
    Light(frame.stage, lit)
    frame.stage.lit = lit
    local many = layout == "parade" and #list > 1 or #list > 3
    frame.prev:SetShown(many)
    frame.nxt:SetShown(many)
    frame.stage:SetBackdropBorderColor(th.trim[1], th.trim[2], th.trim[3], 0.6)
    frame.stage.light:SetColorTexture(ink[1], ink[2], ink[3], 0.10)
    frame.none:SetShown(#list == 0)
    frame.none:SetTextColor(th.muted[1], th.muted[2], th.muted[3])

    -- the picked set's pieces, and where they are
    local set = at and list[at]
    local rec = ns.MyRecord() or {}
    local pieces, n = {}, { here = 0, bank = 0, missing = 0 }
    if set then pieces, n = Logic.GearWhere(Pieces(set.id), SLOTS, rec.equipped or {}, rec.bags or {}, rec.bank or {}) end
    frame.detail:SetShown(set ~= nil)
    frame.detail:SetBackdropBorderColor(th.trim[1], th.trim[2], th.trim[3], 0.6)
    frame.detail.name:SetText(set and set.name or "")
    frame.detail.name:SetTextColor(th.text[1], th.text[2], th.text[3])
    for i, p in ipairs(pieces) do
        local b = Piece(i)
        b.item, b.where = p.item, p.where
        b.icon:SetTexture(C_Item.GetItemIconByID and C_Item.GetItemIconByID(p.item) or QUESTION)
        b.icon:SetDesaturated(p.where == "missing")
        b.icon:SetAlpha(p.where == "missing" and 0.45 or 1)
        local c = p.where == "bank" and AMBER or p.where == "missing" and RED or th.trim
        b:SetBackdropBorderColor(c[1], c[2], c[3], 1)
        b.flag:SetShown(p.where ~= "here")
        b.flag:SetColorTexture(c[1], c[2], c[3], 1)
        b:Show()
    end
    for i = #pieces + 1, #icons do icons[i]:Hide() end
    local lines = frame.detail.lines
    lines[1]:SetText(L["%d on you or in your bags"]:format(n.here))
    lines[2]:SetText(L["%d in the bank"]:format(n.bank))
    lines[3]:SetText(L["%d missing"]:format(n.missing))
    lines[2]:SetShown(n.bank > 0)
    lines[3]:SetShown(n.missing > 0)
    lines[3]:ClearAllPoints()
    lines[3]:SetPoint("TOPLEFT", n.bank > 0 and lines[2] or lines[1], "BOTTOMLEFT", 0, -6)

    frame.wear:SetText(L["Wear"])
    frame.wear:SetEnabled(set ~= nil and not set.worn)
    frame.save:SetEnabled(set ~= nil)
    frame.delete:SetEnabled(set ~= nil)
    for _, b in ipairs({ frame.wear, frame.new, frame.save, frame.delete, frame.prev, frame.nxt, frame.swap }) do b.face:Paint(th) end
    frame.swap:SetText(layout == "parade" and L["Show as Armoury"] or L["Show as Parade"])
end

function ns.RefreshWardrobe()
    if frame and frame:IsShown() then ns.SafeCall("wardrobe", Fill) end
end

-- Brings a set forward
function ns.PickGearSet(id)
    picked = id
    ns.RefreshWardrobe()
end

-- The arrows: the next set along, or the one before
local function Step(by)
    local list = List()
    if #list == 0 then return end
    local at = (picked and Place(list, picked) or 1) + by
    if Layout() == "parade" then at = (at - 1) % #list + 1 else at = math.max(1, math.min(at, #list)) end
    ns.PickGearSet(list[at].id)
end

----------------------------------------------------------------------
-- The window
----------------------------------------------------------------------
local function TextButton(parent, text, tip, click)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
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
    local inner = W - 2 * SIDE

    local stage = CreateFrame("Frame", nil, f, "BackdropTemplate")
    stage:SetPoint("TOPLEFT", SIDE, -TOP)
    stage:SetSize(inner, STAGE_H)
    stage:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    stage:SetBackdropColor(0, 0, 0, 0.45)
    stage.light = stage:CreateTexture(nil, "BACKGROUND", nil, 1) -- behind the one in the middle
    f.stage = stage
    for i = 1, 3 do BuildStand(stage, i) end
    f.prev = TextButton(stage, "<", L["The set before."], function() Step(-1) end)
    f.nxt = TextButton(stage, ">", L["The next set."], function() Step(1) end)
    f.prev:SetSize(BTN_H, BTN_H)
    f.nxt:SetSize(BTN_H, BTN_H)
    f.prev:SetPoint("LEFT", 4, 0)
    f.nxt:SetPoint("RIGHT", -4, 0)
    f.none = ns.Text(stage, "GameFontHighlight")
    f.none:SetPoint("CENTER")
    f.none:SetText(L["No sets yet. Put your gear on and click New set."])

    local detail = CreateFrame("Frame", nil, f, "BackdropTemplate")
    detail:SetPoint("TOPLEFT", stage, "BOTTOMLEFT", 0, -10)
    detail:SetSize(inner, H - TOP - FOOT - STAGE_H - BTN_H - 20)
    detail:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    detail:SetBackdropColor(0, 0, 0, 0.45)
    detail.name = detail:CreateFontString(nil, "OVERLAY")
    ns.Heading(detail.name, 15)
    detail.name:SetPoint("TOPLEFT", 10, -9)
    detail.lines = {}
    for i, c in ipairs({ GREEN, AMBER, RED }) do
        local t = ns.Text(detail, "GameFontHighlight")
        t:SetTextColor(c[1], c[2], c[3])
        if i == 1 then t:SetPoint("TOPLEFT", 10 + PER_ROW * (ICON + 4) + 14, -34)
        else t:SetPoint("TOPLEFT", detail.lines[i - 1], "BOTTOMLEFT", 0, -6) end
        detail.lines[i] = t
    end
    f.detail = detail
    -- which layout: only while Dave chooses between the two
    f.swap = TextButton(detail, "", L["Changes how the sets are laid out."], function()
        dbagDB.armouryLayout = Layout() == "parade" and "armoury" or "parade"
        Restamp() -- they've moved
        ns.RefreshWardrobe()
    end)
    f.swap:SetWidth(130)
    f.swap:SetPoint("TOPRIGHT", -8, -6)

    -- four buttons, all the same size
    local bw = math.floor((inner - 3 * GAP) / 4)
    f.wear = TextButton(f, L["Wear"], L["Puts this set on."], function() Wear(picked) end)
    f.new = TextButton(f, L["New set"], L["Saves what you're wearing as a new set."], function()
        if ns.GearSetsOn() then StaticPopup_Show("DBAG_NEW_GEAR_SET") end
    end)
    f.save = TextButton(f, L["Save"], L["Updates this set to what you're wearing."], function() Ask("DBAG_SAVE_GEAR_SET") end)
    f.delete = TextButton(f, L["Delete"], L["Deletes this set."], function() Ask("DBAG_DELETE_GEAR_SET") end)
    f.wear:SetPoint("BOTTOMLEFT", SIDE, FOOT)
    f.new:SetPoint("LEFT", f.wear, "RIGHT", GAP, 0)
    f.save:SetPoint("LEFT", f.new, "RIGHT", GAP, 0)
    f.delete:SetPoint("LEFT", f.save, "RIGHT", GAP, 0)
    for _, b in ipairs({ f.wear, f.new, f.save, f.delete }) do b:SetWidth(bw) end

    f.stands, f.pieces = stands, icons
    ns.DressWindow(f, { title = L["%s's Armoury"]:format(UnitName("player") or ""), back = "BackSettings", paint = function() Fill() end })
    return f
end

function ns.ToggleWardrobe()
    if not ns.GearSetsOn() then
        print(TAG .. L["Gear sets aren't available on this character yet."])
        return
    end
    frame = frame or Build()
    frame:SetShown(not frame:IsShown())
    Restamp() -- a model may forget its gear while hidden
    picked = nil
    ns.RefreshWardrobe()
end
function ns.WardrobeFrame() return frame end

-- The sets or your gear have changed
local watch = CreateFrame("Frame")
for _, event in ipairs({ "EQUIPMENT_SETS_CHANGED", "EQUIPMENT_SWAP_FINISHED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_ENTERING_WORLD" }) do
    pcall(watch.RegisterEvent, watch, event) -- not every one may exist on Forever
end
watch:SetScript("OnEvent", function()
    Restamp() -- what a set looks like may have changed
    ns.SafeCall("wardrobe", Changed)
end)
