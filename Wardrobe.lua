-- dBag armory: your character, full length, in one of the game's own equipment
-- sets, and that set's gear on the shelves of a wardrobe beside them. The arrows
-- go through the sets; the wardrobe's doors shut on one and open on the next.
-- Wear a set, save what you're wearing as a new one, or delete one. The sets are
-- the game's (C_EquipmentSet), the same ones as in its Equipment Manager.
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
local PORTRAIT_W = 200           -- where your character stands
local GAP, BTN_H = 6, 24
local SLOTS = { 1, 2, 3, 15, 5, 4, 19, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 } -- the order pieces are listed in
-- The same on every theme: they say where a piece is
local GREEN, AMBER, RED = { 0.45, 0.85, 0.45 }, { 1, 0.78, 0.3 }, { 1, 0.4, 0.4 }

-- The wardrobe (Media/Wardrobe.tga, with its doors in Media/WardrobeDoors.tga),
-- measured on the picture at the size it's drawn
local CAB_W, CAB_H = 326, 336
local SHELF_X, SHELF_W = 85, 156            -- the inside, left to right
local SHELVES = { 103, 149.5, 197.5, 246.5 } -- the top of each shelf, down from the top
local ICON, PER_ROW = 28, 5                 -- a piece on a shelf: four shelves of five hold every slot
local DOORS = {                             -- left, top, right, bottom
    shutL = { 84.5, 54, 162, 278.5 }, shutR = { 162, 54, 239.5, 278.5 },
    openL = { 19.5, 44.5, 78.5, 279.5 }, openR = { 247.5, 44.5, 306.5, 279.5 },
}
local SWING = 0.3   -- seconds for the doors to open or shut
local TURN = 0.6    -- how far through the shut doors give way to the open ones
local EDGE = 0.12   -- a door seen edge on, as a share of its width

local frame
local icons = {}      -- the showing set's pieces
local picked          -- the set showing: its id
local heading         -- the set the doors are shutting for, until they've shut
local stamp = 0       -- goes up whenever what a set looks like may have changed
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
local function Restamp() stamp = stamp + 1 end -- dress them again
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
-- Your character, in the set that's showing
----------------------------------------------------------------------
local function Paint(c, text)
    return ("|cff%02x%02x%02x%s|r"):format(c[1] * 255, c[2] * 255, c[3] * 255, text)
end

-- Dresses them in a set. Only when it changes: loading them isn't free
local function Dress(set)
    local m = frame.model
    if not m then return end
    local want = set and (set.id .. (set.worn and ":worn" or "") .. ":" .. stamp) or "none:" .. stamp
    if frame.showing == want then return end
    frame.showing = want
    if m.SetUnit then m:SetUnit("player") end
    if not set or set.worn then return end -- as you are
    if m.Undress then m:Undress() end
    if m.TryOn then for _, item in pairs(Pieces(set.id)) do m:TryOn("item:" .. item) end end
end

----------------------------------------------------------------------
-- The wardrobe's doors
----------------------------------------------------------------------
-- door.at runs from 0, shut, to 1, open. The shut doors narrow towards their
-- hinges, then the open ones swing out from them.
local door = { at = 0, to = 0 }

local function DrawDoors()
    local c, at = frame.cab, door.at
    local shut = math.max(0, 1 - at / TURN)            -- how much of the shut doors is left
    local out = math.max(0, (at - TURN) / (1 - TURN))  -- how far the open ones have swung
    for _, side in ipairs({ "L", "R" }) do
        local s, o = c["shut" .. side], c["open" .. side]
        s:SetShown(at < TURN)
        s.wide = math.max(1, s.full * (EDGE + (1 - EDGE) * shut))
        s:SetWidth(s.wide)
        o:SetShown(at >= TURN)
        o.wide = math.max(1, o.full * (EDGE + (1 - EDGE) * out))
        o:SetWidth(o.wide)
    end
    c.inside:SetAlpha(out) -- the gear shows as the doors open
    c.inside:SetShown(out > 0)
end

-- Moves the doors on by a moment. True while they still have somewhere to go
local function StepDoors(elapsed)
    local by = elapsed / SWING
    if door.at < door.to then door.at = math.min(door.to, door.at + by)
    elseif door.at > door.to then door.at = math.max(door.to, door.at - by) end
    if door.at == 0 and door.after then -- shut: change what's inside, and open again
        local after = door.after
        door.after = nil
        after()
        door.to = 1
    end
    DrawDoors()
    return door.at ~= door.to
end

local function Swing(to, after)
    door.to, door.after = to, after
    frame.cab:SetScript("OnUpdate", function(self, elapsed)
        if not StepDoors(elapsed) then self:SetScript("OnUpdate", nil) end
    end)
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

-- A piece on a shelf
local function Piece(i)
    local b = icons[i]
    if b then return b end
    b = CreateFrame("Button", nil, frame.cab.inside, "BackdropTemplate")
    b:SetSize(ICON, ICON)
    b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    b:SetBackdropColor(0, 0, 0, 0.55)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 1, -1)
    b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.flag = b:CreateTexture(nil, "OVERLAY") -- a corner of colour: in the bank, or missing
    b.flag:SetSize(8, 8)
    b.flag:SetPoint("TOPRIGHT", -1, -1)
    local row, col = math.floor((i - 1) / PER_ROW), (i - 1) % PER_ROW
    local gap = (SHELF_W - PER_ROW * ICON) / (PER_ROW + 1)
    b:SetPoint("BOTTOMLEFT", frame.cab, "TOPLEFT", SHELF_X + gap + col * (ICON + gap), -SHELVES[row + 1] + 1)
    b:SetScript("OnEnter", PieceTip)
    b:SetScript("OnLeave", GameTooltip_Hide)
    icons[i] = b
    return b
end

local function Fill()
    local th = ns.Theme()
    local ink = dCore.Ink(th)
    local list = List()
    -- the one showing: still there, or the one you're wearing, or the first
    local at = picked and Place(list, picked)
    if not at then
        for i, s in ipairs(list) do if s.worn then at = i break end end
        at = at or (#list > 0 and 1 or nil)
        picked = at and list[at].id or nil
    end
    local set = at and list[at]
    frame.plate:SetBackdropColor(ink[1], ink[2], ink[3], 0.22)
    frame.plate:SetBackdropBorderColor(th.trim[1], th.trim[2], th.trim[3], 1)
    frame.name:SetText(set and set.name or L["No sets yet"])
    frame.name:SetTextColor(th.text[1], th.text[2], th.text[3])
    frame.prev:SetShown(#list > 1)
    frame.nxt:SetShown(#list > 1)
    frame.portrait:SetBackdropBorderColor(th.trim[1], th.trim[2], th.trim[3], 0.6)
    frame.worn:SetShown(set ~= nil and set.worn)
    Dress(set)

    -- its pieces on the shelves, and where they are
    local rec = ns.MyRecord() or {}
    local pieces, n = {}, { here = 0, bank = 0, missing = 0 }
    if set then pieces, n = Logic.GearWhere(Pieces(set.id), SLOTS, rec.equipped or {}, rec.bags or {}, rec.bank or {}) end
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
    local lines = { Paint(GREEN, L["%d with you"]:format(n.here)) }
    if n.bank > 0 then lines[#lines + 1] = Paint(AMBER, L["%d in the bank"]:format(n.bank)) end
    if n.missing > 0 then lines[#lines + 1] = Paint(RED, L["%d missing"]:format(n.missing)) end
    frame.counts:SetText(set and table.concat(lines, "    ") or L["Put your gear on and click New set."])
    frame.counts:SetTextColor(th.muted[1], th.muted[2], th.muted[3])

    frame.wear:SetEnabled(set ~= nil and not set.worn)
    frame.save:SetEnabled(set ~= nil)
    frame.delete:SetEnabled(set ~= nil)
    for _, b in ipairs({ frame.wear, frame.new, frame.save, frame.delete, frame.prev, frame.nxt }) do b.face:Paint(th) end
end

function ns.RefreshWardrobe()
    if frame and frame:IsShown() then ns.SafeCall("wardrobe", Fill) end
end

-- Shows a set: the doors shut on the old one and open on the new
function ns.PickGearSet(id)
    if not (frame and frame:IsShown()) or door.at == 0 or (id == picked and not heading) then
        picked, heading = id, nil
        ns.RefreshWardrobe()
        if frame and frame:IsShown() then Swing(1) end
        return
    end
    heading = id
    Swing(0, function()
        picked, heading = heading or picked, nil
        ns.RefreshWardrobe()
    end)
end

-- The arrows: the next set along, or the one before, going round
local function Step(by)
    local list = List()
    if #list < 2 then return end
    local from = heading or picked -- a second click goes on from where the first was heading
    local at = ((from and Place(list, from) or 1) + by - 1) % #list + 1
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

-- A door: a strip of the doors picture, fixed at its hinge
local function Door(cab, col, rect, hinge)
    local t = cab:CreateTexture(nil, "ARTWORK", nil, 2)
    t:SetTexture("Interface\\AddOns\\dbag\\Media\\WardrobeDoors")
    t:SetTexCoord(col / 4, (col + 1) / 4, 0, 1)
    t.full = rect[3] - rect[1]
    t:SetSize(t.full, rect[4] - rect[2])
    if hinge == "LEFT" then t:SetPoint("TOPLEFT", cab, "TOPLEFT", rect[1], -rect[2])
    else t:SetPoint("TOPRIGHT", cab, "TOPLEFT", rect[3], -rect[2]) end
    return t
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
    dbagDB.armouryLayout = nil -- from a test build
    local inner = W - 2 * SIDE

    -- the arrows at the edges, and the set's name between them
    f.prev = TextButton(f, "<", L["The set before."], function() Step(-1) end)
    f.nxt = TextButton(f, ">", L["The next set."], function() Step(1) end)
    f.prev:SetSize(BTN_H, BTN_H)
    f.nxt:SetSize(BTN_H, BTN_H)
    f.prev:SetPoint("TOPLEFT", SIDE, -TOP)
    f.nxt:SetPoint("TOPRIGHT", -SIDE, -TOP)
    f.plate = CreateFrame("Frame", nil, f, "BackdropTemplate")
    f.plate:SetSize(180, BTN_H)
    f.plate:SetPoint("TOP", 0, -TOP)
    f.plate:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    f.name = ns.Text(f.plate, "GameFontHighlight")
    f.name:SetPoint("CENTER")
    f.name:SetWordWrap(false)

    -- your character, full length, down the left
    local top = TOP + BTN_H + 10
    local tall = H - top - FOOT - BTN_H - 10
    local portrait = CreateFrame("Frame", nil, f, "BackdropTemplate")
    portrait:SetPoint("TOPLEFT", SIDE, -top)
    portrait:SetSize(PORTRAIT_W, tall)
    portrait:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    portrait:SetBackdropColor(0, 0, 0, 0.45)
    f.portrait = portrait
    local ok, m = pcall(CreateFrame, "DressUpModel", nil, portrait)
    if ok and m then
        m:SetPoint("TOPLEFT", 2, -2)
        m:SetPoint("BOTTOMRIGHT", -2, 2)
        f.model = m
        -- drag to turn them round
        local from, facing
        m:EnableMouse(true)
        m:SetScript("OnMouseDown", function(self)
            from, facing = GetCursorPosition(), self.GetFacing and self:GetFacing() or 0
            self:SetScript("OnUpdate", function(me)
                if me.SetFacing then me:SetFacing(facing + (GetCursorPosition() - from) / 80) end
            end)
        end)
        m:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)
        m:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
    end
    local over = CreateFrame("Frame", nil, portrait) -- above the character, so their feet don't cover it
    over:SetAllPoints()
    over:SetFrameLevel(portrait:GetFrameLevel() + 5)
    f.worn = ns.Text(over, "GameFontHighlightSmall")
    f.worn:SetPoint("BOTTOM", 0, 8)
    f.worn:SetText(L["Wearing"])
    f.worn:SetTextColor(GREEN[1], GREEN[2], GREEN[3])

    -- the wardrobe, with the set's gear on its shelves; click it to shut or open the doors
    local cab = CreateFrame("Button", nil, f)
    cab:SetSize(CAB_W, CAB_H)
    cab:SetPoint("TOP", f, "TOPLEFT", SIDE + PORTRAIT_W + (inner - PORTRAIT_W) / 2, -top)
    cab.body = cab:CreateTexture(nil, "ARTWORK", nil, 1)
    cab.body:SetAllPoints()
    cab.body:SetTexture("Interface\\AddOns\\dbag\\Media\\Wardrobe")
    cab.shutL = Door(cab, 0, DOORS.shutL, "LEFT")
    cab.shutR = Door(cab, 1, DOORS.shutR, "RIGHT")
    cab.openL = Door(cab, 2, DOORS.openL, "RIGHT")
    cab.openR = Door(cab, 3, DOORS.openR, "LEFT")
    cab.inside = CreateFrame("Frame", nil, cab)
    cab.inside:SetAllPoints()
    cab:SetScript("OnClick", function()
        if heading then return end -- they're shutting for the next set: let them
        Swing(door.to == 1 and 0 or 1)
    end)
    cab:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
    cab.Step = function(_, elapsed) return StepDoors(elapsed) end -- for the tests
    cab.door = door
    f.cab = cab
    f.counts = ns.Text(f, "GameFontHighlight")
    f.counts:SetPoint("TOP", cab, "BOTTOM", 0, -4)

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

    f.pieces = icons
    ns.DressWindow(f, { title = L["%s's Armory"]:format(UnitName("player") or ""), back = "BackSettings", paint = function() Fill() end })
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
    picked, heading = nil, nil
    ns.RefreshWardrobe()
    if frame:IsShown() then -- the doors start shut and swing open
        door.at, door.after = 0, nil
        DrawDoors()
        Swing(1)
    end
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
