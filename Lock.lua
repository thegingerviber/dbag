-- dBag: locking items, so dBag never sells or mails them. A lock covers every
-- copy of an item, on the character that set it (ns.Locks, Inventory.lua).
-- Ctrl+right-click locks or unlocks (it can be changed on the Shortcuts page), or
-- "Choose items to lock" in Settings > Selling, where you click them in your bags.
--
-- What stays out of Vendor, Auction House and Mail to Alt is decided in
-- Logic.Categorize. Here: the padlock, the list of what's locked, and covers.
-- Right-clicking an item at a vendor sells it, and that's Blizzard's protected
-- code, which dBag never changes. So a locked item has a cover of dBag's own on
-- top while a vendor's open, which takes the click instead. The same covers are
-- used for choosing.

local ADDON, ns = ...
if ns.off then return end -- dCore is too old: see Init.lua
local L, TAG, Logic = ns.L, ns.TAG, ns.Logic
local C_Container, C_Item, C_Timer = C_Container, C_Item, C_Timer
local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
local WHITE = "Interface\\Buttons\\WHITE8x8"
local GOLD = { 1, 0.82, 0 } -- means "locked", so it's the same in every theme

local choosing = false
local covers = {}

----------------------------------------------------------------------
-- The padlock on an item's corner
----------------------------------------------------------------------
local Badge = {}
function Badge:SetShown(on) for _, t in ipairs(self.parts) do t:SetShown(on and true or false) end end
function Badge:SetAlpha(a) for _, t in ipairs(self.parts) do t:SetAlpha(a) end end

function ns.LockBadge(parent)
    local b = { parts = {}, SetShown = Badge.SetShown, SetAlpha = Badge.SetAlpha }
    local function Part(file, size, level, r, g, bl)
        local t = parent:CreateTexture(nil, "OVERLAY", nil, level)
        t:SetTexture(MEDIA .. file)
        t:SetSize(size, size)
        t:SetVertexColor(r, g, bl)
        b.parts[#b.parts + 1] = t
        return t
    end
    local ring = Part("Dot", 19, 5, GOLD[1], GOLD[2], GOLD[3])
    ring:SetPoint("TOPRIGHT", 5, 5)
    Part("Dot", 17, 6, 0.08, 0.06, 0.04):SetPoint("CENTER", ring)
    local lock = Part("Dot", 11, 7, GOLD[1], GOLD[2], GOLD[3])
    lock:SetPoint("CENTER", ring)
    dCore.PlainSymbol(lock, "Lock")
    b:SetShown(false)
    return b
end

----------------------------------------------------------------------
-- Locking and unlocking
----------------------------------------------------------------------
local function Changed()
    -- after the click has finished, as for the other shortcuts (ns.ToggleAssign)
    C_Timer.After(0, function()
        ns.RefreshAfterAssign()
        if ns.RefreshPost then ns.RefreshPost() end
        if ns.LocksChanged then ns.LocksChanged() end -- the list in Settings
    end)
end

function ns.SetLocked(itemID, on)
    local locks = ns.Locks()
    locks[itemID] = on and true or nil
    if on then -- it's no longer waiting to be sold or posted
        local marks = ns.Marks()
        for key, m in pairs(marks) do if m.id == itemID then marks[key] = nil end end
    end
    Changed()
end

function ns.ToggleLock(itemID)
    if ns.InGearSet and ns.InGearSet(itemID) and not ns.Locks()[itemID] then
        print(TAG .. L["%s is in a gear set, so it's already safe."]:format(C_Item.GetItemNameByID(itemID) or L["Item"]))
        return
    end
    local on = not ns.IsLocked(itemID)
    ns.SetLocked(itemID, on)
    print(TAG .. (on and L["%s is locked. dBag won't sell or mail it."] or L["%s is unlocked."])
        :format(C_Item.GetItemNameByID(itemID) or L["Item"]))
end

function ns.UnlockAll()
    wipe(ns.Locks())
    Changed()
end

-- Said when you try to put a locked item in Vendor, Auction House or Mail to Alt
function ns.SayLocked(itemID)
    if ns.InGearSet and ns.InGearSet(itemID) and not ns.Locks()[itemID] then
        print(TAG .. L["%s is in a gear set. Take it out of the set first."]:format(C_Item.GetItemNameByID(itemID) or L["Item"]))
        return
    end
    print(TAG .. L["%s is locked. Unlock it first."]:format(C_Item.GetItemNameByID(itemID) or L["Item"]))
end

-- What's locked, by name: { id, name, icon, quality }. Second value: true when the
-- game hasn't sent some of the names yet.
function ns.LockedList()
    local out, waiting = {}, false
    for id in pairs(ns.Locks()) do
        local name, _, quality, _, _, _, _, _, _, icon = C_Item.GetItemInfo(id)
        waiting = waiting or not name
        out[#out + 1] = { id = id, name = name or C_Item.GetItemNameByID(id) or L["Item %d"]:format(id),
            quality = quality or 1, icon = icon or C_Item.GetItemIconByID and C_Item.GetItemIconByID(id) }
    end
    table.sort(out, function(a, b)
        if a.name ~= b.name then return a.name < b.name end
        return a.id < b.id
    end)
    return out, waiting
end

-- The lines a locked item's tooltip gets. hint: say how to unlock it
function ns.LockedLines(tooltip, hint)
    tooltip:AddLine(" ")
    tooltip:AddLine(L["Locked: dBag won't sell or mail it"], GOLD[1], GOLD[2], GOLD[3])
    local click = Logic.ClickText(dbagDB.keys, "keep")
    if hint and click then
        local a = ns.Theme().accent
        tooltip:AddLine(L["dBag: %s to unlock"]:format(click), a[1], a[2], a[3])
    end
end

----------------------------------------------------------------------
-- The covers
----------------------------------------------------------------------
local function ItemIn(c) return C_Container.GetContainerItemInfo(c.bag, c.slot) end

local function CoverTip(self)
    local info = ItemIn(self)
    if not info then return GameTooltip:Hide() end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if info.hyperlink then GameTooltip:SetHyperlink(info.hyperlink) end
    if choosing then
        GameTooltip:AddLine(ns.IsLocked(info.itemID) and L["Click to unlock it."] or L["Click to lock it."], 0.5, 0.85, 1, true)
    else
        ns.LockedLines(GameTooltip, true)
    end
    GameTooltip:Show()
end

local function CoverClick(self, mouse)
    local info = ItemIn(self)
    if not info then return end
    if choosing then
        if mouse ~= "LeftButton" then return end
        ns.SetLocked(info.itemID, not ns.IsLocked(info.itemID))
        CoverTip(self)
    elseif Logic.ShortcutFor(dbagDB.keys, mouse, IsControlKeyDown(), IsAltKeyDown(), IsShiftKeyDown()) == "keep" then
        GameTooltip:Hide()
        ns.ToggleLock(info.itemID)
    end
end

local function Cover(key)
    local c = covers[key]
    if c then return c end
    c = CreateFrame("Button", nil, ns.bagWindow)
    c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    c.shade = c:CreateTexture(nil, "ARTWORK")
    c.shade:SetAllPoints()
    c.shade:SetColorTexture(0, 0, 0, 0.6)
    c.edges = {}
    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local t = c:CreateTexture(nil, "OVERLAY", nil, 4)
        t:SetColorTexture(GOLD[1], GOLD[2], GOLD[3])
        if side == "TOP" or side == "BOTTOM" then
            t:SetHeight(2)
            t:SetPoint(side .. "LEFT")
            t:SetPoint(side .. "RIGHT")
        else
            t:SetWidth(2)
            t:SetPoint("TOP" .. side)
            t:SetPoint("BOTTOM" .. side)
        end
        c.edges[#c.edges + 1] = t
    end
    c.glow = c:CreateTexture(nil, "OVERLAY", nil, 3)
    c.glow:SetTexture(MEDIA .. "PickGlow")
    c.glow:SetBlendMode("ADD")
    c.glow:SetSize(47, 47)
    c.glow:SetPoint("CENTER")
    c.glow:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.45)
    c.lock = ns.LockBadge(c)
    c:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    c:SetScript("OnClick", CoverClick)
    c:SetScript("OnEnter", CoverTip)
    c:SetScript("OnLeave", GameTooltip_Hide)
    covers[key] = c
    return c
end

-- Called for each item as the bags are drawn. b: Blizzard's button; e: its entry
function ns.CoverLocked(b, e)
    if not e.info or not (choosing or (ns.atVendor and e.locked)) then return end
    local c = Cover(e.bag .. ":" .. e.slot)
    c.bag, c.slot = e.bag, e.slot
    c:SetFrameLevel(ns.bagWindow:GetFrameLevel() + 11) -- above the item buttons (+9), below the sidebar (+12)
    c:SetScale(b:GetScale())
    c:ClearAllPoints()
    c:SetAllPoints(b)
    c.shade:SetShown(not choosing)
    for _, t in ipairs(c.edges) do t:SetShown(choosing and e.locked) end
    c.glow:SetShown(choosing and e.locked)
    c.lock:SetShown(e.locked)
    c.lock:SetAlpha(b:GetAlpha() or 1) -- faint when a search has dimmed the item
    c:Show()
end

function ns.HideLockCovers()
    for _, c in pairs(covers) do c:Hide() end
end

----------------------------------------------------------------------
-- Choosing items to lock, from Settings
----------------------------------------------------------------------
function ns.Locking() return choosing end

function ns.StartLocking()
    if choosing then return end
    if InCombatLockdown() then print(TAG .. L["not in combat."]) return end
    if ns.bagWindow:IsShown() then ns.SetSource(ns.Source()) -- your own, not an alt's
    else ns.ShowBags() end
    choosing = true
    ns.HideElsewhere()
    ns.Refresh()
end

-- done: you pressed Done, so go back to Settings, where you came from
function ns.StopLocking(done)
    if not choosing then return end
    choosing = false
    ns.HideLockCovers()
    GameTooltip:Hide()
    ns.Refresh()
    ns.SearchChanged() -- "Who's got it?" can have its place back
    if done then ns.OpenSettings() end
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_REGEN_DISABLED") -- a fight's starting: give the items back
f:SetScript("OnEvent", function() ns.StopLocking() end)

----------------------------------------------------------------------
-- The strip across the top of your bags. While you're choosing it says so, with
-- Done; otherwise it says what an alt has asked you to post (Requests.lua).
----------------------------------------------------------------------
local strip
local function BuildStrip(main)
    strip = CreateFrame("Button", nil, main, "BackdropTemplate")
    strip:SetHeight(24)
    strip:SetFrameLevel(main:GetFrameLevel() + 12)
    strip:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    strip.link = CreateFrame("Button", nil, strip)
    strip.link:SetHeight(20)
    strip.link:SetPoint("RIGHT", -8, 0)
    strip.link:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    strip.link.text = ns.Text(strip.link, "GameFontNormalSmall")
    strip.link.text:SetPoint("RIGHT")
    strip.link.text:SetTextColor(1, 0.82, 0)
    strip.text = ns.Text(strip, "GameFontHighlightSmall")
    strip.text:SetPoint("LEFT", 10, 0)
    strip.text:SetPoint("RIGHT", strip.link, "LEFT", -10, 0)
    strip.text:SetJustifyH("LEFT")
    strip.text:SetWordWrap(false)
    -- the whole line, in case it's cut short
    strip:SetScript("OnEnter", function(self) if self.say.tip then self.say.tip(self) end end)
    strip:SetScript("OnLeave", GameTooltip_Hide)
    strip.link:SetScript("OnClick", function(_, mouse)
        GameTooltip:Hide()
        strip.say.click(mouse)
    end)
    strip.link:SetScript("OnEnter", function(self)
        self.text:SetTextColor(1, 1, 1)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(strip.say.link, 1, 1, 1)
        GameTooltip:AddLine(strip.say.linkTip, nil, nil, nil, true)
        GameTooltip:Show()
    end)
    strip.link:SetScript("OnLeave", function(self)
        self.text:SetTextColor(1, 0.82, 0)
        GameTooltip:Hide()
    end)
end

local CHOOSING = { text = L["Click items to lock or unlock them."], link = L["Done"],
    linkTip = L["Goes back to Settings. Your locks are already saved."], colour = GOLD,
    click = function() ns.StopLocking(true) end }

-- Fills the strip as the bags are drawn. Returns it, or nil when there's nothing to say
function ns.UpdateStrip(main)
    local say
    if ns.GetSnapshot() then say = nil -- somebody else's bags have a banner of their own
    elseif choosing then say = CHOOSING
    else say = ns.RequestStrip() end
    if not say then
        if strip then strip:Hide() end
        return nil
    end
    if not strip then BuildStrip(main) end
    strip.say = say
    local th, c = ns.Theme(), say.colour
    strip:SetBackdropColor(c[1], c[2], c[3], 0.12)
    strip:SetBackdropBorderColor(c[1], c[2], c[3], 0.45)
    strip.link.text:SetText(say.link)
    strip.link:SetWidth(strip.link.text:GetStringWidth() + 4)
    strip.text:SetText(say.text)
    strip.text:SetTextColor(th.text[1], th.text[2], th.text[3])
    strip:Show()
    return strip
end
