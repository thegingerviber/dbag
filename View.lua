-- dbag: seeing your bank and your other characters.
--
--   * Tab row: a Bags | Bank switch and a character picker (whose items
--     you're looking at). The picker lists every character on this realm
--     with level, gold and when their bank was last saved.
--   * Sidebar: "Other characters" under the filters, one click each.
--   * Banner: when the window shows a saved snapshot instead of live bags,
--     says whose it is, when it was saved, and that it's view only.
--
-- Your own bags are always live. Your bank is live at a banker and saved
-- otherwise. Another character's bags and bank are what dbag saved the last
-- time they were logged in (and, for the bank, at a banker). Saved views
-- use simple look-only item buttons: you can hover and link items, not use
-- or move them.

local _, ns = ...
local L, Logic = ns.L, ns.Logic
local MEDIA = "Interface\\AddOns\\dbag\\Media\\"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local SIDE_ROW = 24 -- matches the sidebar's filter rows

local main, seg, picker, menu, banner, sideList

local function ClassColor(class)
    local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if c then return c.r, c.g, c.b end
    return 1, 1, 1
end

-- What's showing now: character key and "bags" or "bank"
local function Current()
    local s = ns.GetSnapshot()
    if s then return s.key, s.src end
    return ns.MyKey(), ns.Source()
end

----------------------------------------------------------------------
-- Switching what's shown
----------------------------------------------------------------------
function ns.ShowView(key, src)
    key = key or ns.MyKey()
    if menu then menu:Hide() end
    if Logic.ViewKind(key, ns.MyKey(), src, ns.IsBankOpen()) == "live" then
        ns.SetSource(src)
        return
    end
    local rec = ns.CharacterRecord(key) or {}
    local bags = src == "bank" and rec.snapBank or rec.snapBags
    ns.SetSnapshot({ key = key, src = src, rec = rec, bags = bags or {},
        at = src == "bank" and rec.snapBankAt or rec.snapBagsAt })
end

----------------------------------------------------------------------
-- Look-only item buttons for saved views
----------------------------------------------------------------------
local ghosts, ghostUsed = {}, 0

local function NewGhost()
    local g = CreateFrame("Button", nil, main)
    g:SetSize(37, 37)
    g:SetFrameLevel(main:GetFrameLevel() + 9)
    g:RegisterForClicks("LeftButtonUp")
    g.empty = g:CreateTexture(nil, "BACKGROUND")
    g.empty:SetAllPoints()
    g.empty:SetTexture("Interface\\PaperDoll\\UI-Backpack-EmptySlot")
    g.icon = g:CreateTexture(nil, "ARTWORK")
    g.icon:SetAllPoints()
    g.border = g:CreateTexture(nil, "OVERLAY", nil, 1)
    g.border:SetAllPoints()
    g.border:SetTexture("Interface\\Common\\WhiteIconFrame")
    g.count = g:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    g.count:SetPoint("BOTTOMRIGHT", -2, 2)
    g.ring = g:CreateTexture(nil, "OVERLAY", nil, 3)
    g.ring:SetTexture(MEDIA .. "Dot")
    g.ring:SetVertexColor(0, 0, 0, 1)
    g.ring:SetSize(12, 12)
    g.ring:SetPoint("TOPLEFT", -2, 2)
    g.dot = g:CreateTexture(nil, "OVERLAY", nil, 4)
    g.dot:SetTexture(MEDIA .. "Dot")
    g.dot:SetSize(9, 9)
    g.dot:SetPoint("CENTER", g.ring)
    g.lock = ns.LockBadge(g)
    g:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    g:SetScript("OnEnter", function(self)
        if not self.link then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink(self.link)
        GameTooltip:Show()
    end)
    g:SetScript("OnLeave", GameTooltip_Hide)
    g:SetScript("OnClick", function(self) -- Shift+click links the item in chat, as usual
        if self.link and HandleModifiedItemClick then HandleModifiedItemClick(self.link) end
    end)
    return g
end

function ns.GhostButton()
    ghostUsed = ghostUsed + 1
    local g = ghosts[ghostUsed]
    if not g then g = NewGhost(); ghosts[ghostUsed] = g end
    return g
end

function ns.HideGhosts()
    for i = 1, ghostUsed do ghosts[i]:Hide() end
    ghostUsed = 0
end

-- e: the slot (e.info is nil for an empty one); col: section colour for the dot, or nil
function ns.UpdateGhost(g, e, col)
    local info = e.info
    g.link = info and info.hyperlink
    g.lock:SetShown(e.locked)
    g.icon:SetShown(info ~= nil)
    g.border:SetShown(info ~= nil)
    g.count:SetShown(info ~= nil and (info.stackCount or 1) > 1)
    if info then
        g.icon:SetTexture(info.iconFileID or 134400) -- question mark until the icon is known
        local q = info.quality or 1
        local r, gg, b = C_Item.GetItemQualityColor(q)
        g.border:SetVertexColor(r, gg, b)
        g.border:SetShown(q >= 2)
        g.count:SetText(info.stackCount or "")
    end
    local dot = info ~= nil and col and true or false -- col is nil or false when no dot is wanted
    g.dot:SetShown(dot)
    g.ring:SetShown(dot)
    if col then g.dot:SetVertexColor(col[1], col[2], col[3], 1) end
end

----------------------------------------------------------------------
-- Tab row: Bags | Bank switch and the character picker
----------------------------------------------------------------------
local function Pill(parent, text, onClick)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetHeight(24) -- the same as the view tabs
    b:SetBackdrop({ bgFile = WHITE })
    b.text = ns.Text(b, "GameFontHighlightSmall")
    b.text:SetPoint("CENTER")
    b.text:SetText(text)
    function b:FitText() self:SetWidth(math.max(44, self.text:GetStringWidth() + 20)) end
    b:FitText()
    ns.OnFont(function() b:FitText() end)
    b.wash = ns.FlatHighlight(b)
    b:SetScript("OnClick", onClick)
    return b
end

local function BuildSwitch()
    seg = CreateFrame("Frame", nil, main, "BackdropTemplate")
    seg:SetFrameLevel(main:GetFrameLevel() + 17)
    seg:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    seg:SetPoint("LEFT", main.tabBox, "RIGHT", 18, 0)
    main.viewSwitch = seg
    seg.bags = Pill(seg, L["Bags"], function() local key = Current(); ns.ShowView(key, "bags") end)
    seg.bank = Pill(seg, L["Bank"], function() local key = Current(); ns.ShowView(key, "bank") end)
    seg.bank:SetScript("OnEnter", function(self)
        local rec = ns.CharacterRecord(Current()) or {}
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L["Bank"], 1, 1, 1)
        if ns.IsBankOpen() and Current() == ns.MyKey() then
            GameTooltip:AddLine(L["Your bank, live: move items in and out."], nil, nil, nil, true)
        elseif rec.snapBankAt then
            GameTooltip:AddLine(L["The bank as it was %s (view only). Talk to a banker to use it."]:format(Logic.Ago(time() - rec.snapBankAt)), nil, nil, nil, true)
        else
            GameTooltip:AddLine(L["Not seen yet: visit a banker on this character once and the bank will show here any time."], nil, nil, nil, true)
        end
        GameTooltip:Show()
    end)
    seg.bank:SetScript("OnLeave", GameTooltip_Hide)
    for _, b in ipairs({ seg.bags, seg.bank }) do ns.ButtonFace(b, { text = b.text, choice = true }) end
    function seg:Fit() -- as tall as the view tabs' box. On painted themes, two straps like the tabs
        local art = ns.ButtonArt(ns.Theme()) ~= nil
        self.bags:SetHeight(art and 22 or 24)
        self.bank:SetHeight(art and 22 or 24)
        self.bags:SetPoint("LEFT", art and 0 or 2, 0)
        self.bank:SetPoint("LEFT", self.bags, "RIGHT", art and 3 or 2, 0)
        self:SetSize(self.bags:GetWidth() + self.bank:GetWidth() + (art and 3 or 6), 30)
    end
    seg:Fit()
    ns.OnFont(function() seg:Fit() end)

    picker = CreateFrame("Button", nil, main, "BackdropTemplate")
    picker:SetFrameLevel(main:GetFrameLevel() + 17)
    picker:SetHeight(30) -- as tall as the view tabs' box
    picker:SetPoint("LEFT", seg, "RIGHT", 8, 0)
    main.charPicker = picker
    picker:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    picker.dot = picker:CreateTexture(nil, "ARTWORK")
    picker.dot:SetTexture(MEDIA .. "Dot")
    picker.dot:SetSize(8, 8)
    picker.dot:SetPoint("LEFT", 9, 0)
    picker.text = ns.Text(picker, "GameFontHighlightSmall")
    picker.text:SetPoint("LEFT", picker.dot, "RIGHT", 6, 0)
    picker.arrow = picker:CreateTexture(nil, "ARTWORK")
    picker.arrow:SetTexture("Interface\\Buttons\\Arrow-Down-Up") -- the game's small down arrow
    picker.arrow:SetSize(12, 12)
    picker.arrow:SetPoint("RIGHT", -6, -2)
    ns.ButtonFace(picker, { text = picker.text })
    picker.wash = ns.FlatHighlight(picker)
    picker:SetScript("OnClick", function()
        if menu:IsShown() then menu:Hide() else ns.OpenCharacterMenu() end
    end)
end

----------------------------------------------------------------------
-- The character menu
----------------------------------------------------------------------
local menuRows = {}

local function MenuRow(i)
    local r = menuRows[i]
    if r then return r end
    r = CreateFrame("Button", nil, menu)
    r:SetHeight(36)
    r:SetPoint("TOPLEFT", 6, -24 - (i - 1) * 38)
    r:SetPoint("TOPRIGHT", -6, -24 - (i - 1) * 38)
    r.bg = r:CreateTexture(nil, "BACKGROUND")
    r.bg:SetAllPoints()
    r.dot = r:CreateTexture(nil, "ARTWORK")
    r.dot:SetTexture(MEDIA .. "Dot")
    r.dot:SetSize(9, 9)
    r.dot:SetPoint("LEFT", 8, 0)
    r.name = ns.Text(r, "GameFontNormal")
    r.name:SetPoint("TOPLEFT", r.dot, "TOPRIGHT", 8, 9)
    r.info = ns.Text(r, "GameFontHighlightSmall")
    r.info:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
    r.bank = Pill(r, L["Bank"], function() ns.ShowView(r.key, "bank") end)
    r.bank:SetPoint("RIGHT", -4, 0)
    r.bags = Pill(r, L["Bags"], function() ns.ShowView(r.key, "bags") end)
    r.bags:SetPoint("RIGHT", r.bank, "LEFT", -4, 0)
    r.forget = CreateFrame("Button", nil, r)
    r.forget:SetSize(16, 16)
    r.forget:SetPoint("RIGHT", r.bags, "LEFT", -6, 0)
    r.forget.x = ns.Text(r.forget, "GameFontDisableSmall")
    r.forget.x:SetPoint("CENTER")
    r.forget.x:SetText("x")
    r.forget:SetScript("OnEnter", function(self)
        ns.UseFont(self.x, "GameFontHighlightSmall")
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L["Forget this character"])
        GameTooltip:AddLine(L["Removes their saved bags, bank and gold from dBag (for a character you've deleted or no longer play). Logging in on them adds them again."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    r.forget:SetScript("OnLeave", function(self) ns.UseFont(self.x, "GameFontDisableSmall"); GameTooltip_Hide() end)
    r.forget:SetScript("OnClick", function()
        local rec = ns.CharacterRecord(r.key) or {}
        StaticPopup_Show("DBAG_FORGET_CHARACTER", Logic.FullName(rec, r.key), nil, r.key)
    end)
    -- gold sits on the name line, and the details line stops short of the
    -- buttons, so nothing overlaps
    r.gold = ns.Text(r, "GameFontHighlightSmall")
    r.gold:SetPoint("LEFT", r.name, "RIGHT", 10, 0)
    r.info:SetPoint("RIGHT", r.forget, "LEFT", -6, 0)
    r.info:SetJustifyH("LEFT")
    r.info:SetWordWrap(false)
    ns.FlatHighlight(r)
    r:SetScript("OnClick", function() ns.ShowView(r.key, "bags") end)
    menuRows[i] = r
    return r
end

local function BuildMenu()
    menu = CreateFrame("Frame", nil, main, "BackdropTemplate")
    menu:SetFrameLevel(main:GetFrameLevel() + 40)
    menu:SetWidth(440)
    menu:SetPoint("TOPLEFT", picker, "BOTTOMLEFT", 0, -4)
    menu:SetClampedToScreen(true) -- never cut off, even if the window is half off screen
    -- a click anywhere outside the list (or its button) closes it
    menu:SetScript("OnShow", function(self) pcall(self.RegisterEvent, self, "GLOBAL_MOUSE_DOWN") end)
    menu:SetScript("OnHide", function(self) self:UnregisterAllEvents() end)
    menu:SetScript("OnEvent", function(self)
        if not self:IsMouseOver() and not picker:IsMouseOver() then self:Hide() end
    end)
    menu:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    menu:EnableMouse(true)
    menu.title = ns.Text(menu, "GameFontNormalSmall")
    menu.title:SetPoint("TOPLEFT", 12, -8)
    menu.title:SetText(L["Characters on this realm"])
    menu.foot = ns.Text(menu, "GameFontHighlightSmall")
    menu.foot:SetPoint("BOTTOMLEFT", 12, 8)
    menu.foot:SetPoint("BOTTOMRIGHT", -12, 8)
    menu.foot:SetJustifyH("LEFT")
    menu:Hide()
    main:HookScript("OnHide", function() menu:Hide() end)
end

StaticPopupDialogs["DBAG_FORGET_CHARACTER"] = {
    text = L["Forget %s? Their saved bags, bank and gold are removed from dBag. Logging in on them adds them again."],
    button1 = YES, button2 = NO,
    OnAccept = function(_, key)
        if ns.ForgetCharacter(key) then
            local current = Current()
            if current == key then ns.ShowView(ns.MyKey(), "bags") end
            if menu:IsShown() then ns.OpenCharacterMenu() end
            ns.PaintViews()
            ns.Refresh()
        end
    end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

function ns.OpenCharacterMenu()
    local th = ns.Theme()
    local list, now, total = ns.Characters(), time(), 0
    local current = Current()
    for i, c in ipairs(list) do
        local r, rec = MenuRow(i), c.rec
        r.key = c.key
        local cr, cg, cb = ClassColor(rec.class)
        r.dot:SetVertexColor(cr, cg, cb)
        r.name:SetText(Logic.FullName(rec, c.key))
        r.name:SetTextColor(cr, cg, cb)
        local seen = rec.snapBankAt and L["bank saved %s"]:format(Logic.Ago(now - rec.snapBankAt))
            or L["bank not saved yet"]
        if c.key == ns.MyKey() then seen = L["you"] .. " · " .. seen end
        r.info:SetText(L["Level %s"]:format(rec.level or "?") .. " · " .. seen)
        r.info:SetTextColor(th.muted[1], th.muted[2], th.muted[3])
        r.gold:SetText(GetMoneyString(rec.gold or 0, true))
        r.forget:SetShown(c.key ~= ns.MyKey())
        r.bg:SetColorTexture(th.trim[1], th.trim[2], th.trim[3], c.key == current and 0.22 or 0)
        for _, p in ipairs({ r.bags, r.bank }) do
            p:SetBackdropColor(th.trim[1], th.trim[2], th.trim[3], 0.25)
            p.text:SetTextColor(th.text[1], th.text[2], th.text[3])
        end
        r:Show()
        total = total + (rec.gold or 0)
    end
    for i = #list + 1, #menuRows do menuRows[i]:Hide() end
    menu.foot:SetText(L["Total %s · log on to a character (and visit their bank) to update it"]
        :format(GetMoneyString(total, true)))
    menu.foot:SetTextColor(th.muted[1], th.muted[2], th.muted[3])
    menu.title:SetTextColor(th.muted[1], th.muted[2], th.muted[3])
    menu:SetBackdropColor(th.panel[1] * 0.7, th.panel[2] * 0.7, th.panel[3] * 0.7, 0.98)
    menu:SetBackdropBorderColor(th.trim[1], th.trim[2], th.trim[3], 1)
    menu:SetHeight(24 + #list * 38 + 16 + menu.foot:GetStringHeight())
    -- Open where it fits: to the left if it would run off the right of the
    -- screen, upwards if it would run off the bottom (bags in a corner)
    local scale = menu:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local screenW = UIParent:GetWidth() / scale
    local left, bottom = picker:GetLeft() or 0, picker:GetBottom() or 0
    local toLeft = left + menu:GetWidth() > screenW
    local up = bottom - 4 - menu:GetHeight() < 0
    menu:ClearAllPoints()
    menu:SetPoint((up and "BOTTOM" or "TOP") .. (toLeft and "RIGHT" or "LEFT"), picker,
        (up and "TOP" or "BOTTOM") .. (toLeft and "RIGHT" or "LEFT"), 0, up and 4 or -4)
    menu:Show()
end

----------------------------------------------------------------------
-- "View only" banner
----------------------------------------------------------------------
local function BuildBanner()
    banner = CreateFrame("Frame", nil, main, "BackdropTemplate")
    banner:SetHeight(24)
    banner:SetFrameLevel(main:GetFrameLevel() + 12)
    banner:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    banner.text = ns.Text(banner, "GameFontHighlightSmall")
    banner.text:SetPoint("LEFT", 10, 0)
    banner.back = CreateFrame("Button", nil, banner)
    banner.back:SetHeight(20)
    banner.back:SetPoint("RIGHT", -8, 0)
    banner.back.text = ns.Text(banner.back, "GameFontNormalSmall")
    banner.back.text:SetPoint("RIGHT")
    banner.back.text:SetText(L["Back to my bags"])
    local function FitBack() banner.back:SetWidth(banner.back.text:GetStringWidth() + 4) end
    FitBack()
    ns.OnFont(FitBack)
    banner.back:SetScript("OnClick", function() ns.ShowView(ns.MyKey(), ns.IsBankOpen() and "bank" or "bags") end)
    banner.back:SetScript("OnEnter", function(self) self.text:SetTextColor(1, 1, 1) end)
    banner.back:SetScript("OnLeave", function(self) self.text:SetTextColor(1, 0.82, 0) end)
    -- shown in the middle of the window when there's nothing saved to show
    banner.empty = ns.Text(banner, "GameFontHighlight")
    banner.empty:SetPoint("TOP", banner, "BOTTOM", 0, -40)
    banner.empty:SetWidth(360)
    banner.empty:SetSpacing(4)
    banner.empty:Hide()
    banner:Hide()
    main.banner = banner -- Core places it above the sections
end

----------------------------------------------------------------------
-- Bank bags strip (live bank only): your bank bag slots, and a button to
-- buy the next one. On WoW Forever each bank bag slot is a "bank tab" you
-- buy; buying goes through Blizzard's own purchase button (laid over ours,
-- as EllesmereUIBags does), which shows Blizzard's confirmation, because
-- addons can't spend gold themselves.
----------------------------------------------------------------------
local bankBar
local bagSlots = {}
local BANK_BAGS -- the container that holds the bank's bag slots

local function PickupBankBag(self)
    if self.bought and BANK_BAGS then C_Container.PickupContainerItem(BANK_BAGS, self.bagSlot) end
end

local function BagSlot(i)
    local b = bagSlots[i]
    if b then return b end
    b = CreateFrame("Button", nil, bankBar)
    b:SetSize(24, 24)
    b:SetPoint("LEFT", bankBar.label, "RIGHT", 8 + (i - 1) * 27, 0)
    b:RegisterForClicks("LeftButtonUp")
    b:RegisterForDrag("LeftButton")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b:SetScript("OnClick", PickupBankBag)
    b:SetScript("OnDragStart", PickupBankBag)
    b:SetScript("OnReceiveDrag", PickupBankBag)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        if self.hasBag then
            GameTooltip:SetBagItem(BANK_BAGS, self.bagSlot)
        elseif self.bought then
            GameTooltip:SetText(L["Empty bank bag slot"])
            GameTooltip:AddLine(L["Drag a bag here to add it to your bank."], 1, 1, 1, true)
        else
            GameTooltip:SetText(L["Bank bag slot not bought yet"])
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    bagSlots[i] = b
    return b
end

local function BuildBankBar()
    if not (C_Bank and C_Bank.FetchMaxNumBankTabs and Enum.BankType) then return end
    BANK_BAGS = Enum.BagIndex and (Enum.BagIndex.Characterbanktab or Enum.BagIndex.CharacterBankTab)
    bankBar = CreateFrame("Frame", nil, main, "BackdropTemplate")
    bankBar:SetHeight(30)
    bankBar:SetFrameLevel(main:GetFrameLevel() + 12)
    bankBar:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    bankBar.label = ns.Text(bankBar, "GameFontNormalSmall")
    bankBar.label:SetPoint("LEFT", 10, 0)
    bankBar.label:SetText(L["Bank bags"])
    bankBar.buy = Pill(bankBar, L["Buy a bank bag slot"], function() end)
    bankBar.buy:SetPoint("RIGHT", -6, 0)
    bankBar.buy:EnableMouse(false) -- the click goes to Blizzard's button over it
    local ok, secure = pcall(CreateFrame, "Button", nil, bankBar, "BankPanelPurchaseButtonScriptTemplate")
    if ok and secure then
        secure:SetAttribute("overrideBankType", Enum.BankType.Character)
        secure:SetAllPoints(bankBar.buy)
        secure:SetFrameLevel(bankBar.buy:GetFrameLevel() + 5)
        secure:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText(L["Buy the next bank bag slot"])
            GameTooltip:AddLine(L["Blizzard asks you to confirm the price before anything is bought."], 1, 1, 1, true)
            GameTooltip:Show()
        end)
        secure:SetScript("OnLeave", GameTooltip_Hide)
        bankBar.secure = secure
    else
        ns.Log("ERROR", "bank purchase button unavailable: %s", tostring(secure))
    end
    bankBar:Hide()
    main.bankBar = bankBar -- Core places it above the sections
end

-- Shows and fills the strip when the live bank is showing; returns whether it shows
function ns.UpdateBankBar()
    if not bankBar then return false end
    local live = not ns.GetSnapshot() and ns.Source() == "bank" and ns.IsBankOpen()
    if not live then bankBar:Hide(); return false end
    bankBar:Show()
    local th = ns.Theme()
    local Char = Enum.BankType.Character
    local maxTabs = C_Bank.FetchMaxNumBankTabs(Char) or 1
    local bought = C_Bank.FetchPurchasedBankTabData(Char) or {}
    local n = 0
    for bagSlot = 2, maxTabs do -- slot 1 is the bank itself
        n = n + 1
        local b = BagSlot(n)
        b.bagSlot = bagSlot
        b.bought = bought[bagSlot] ~= nil
        local info = b.bought and BANK_BAGS and C_Container.GetContainerItemInfo(BANK_BAGS, bagSlot)
        b.hasBag = info and true or false
        b.icon:SetTexture(info and info.iconFileID or "Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag")
        b.icon:SetDesaturated(not b.bought)
        b.icon:SetAlpha(b.bought and 1 or 0.35)
        b:Show()
    end
    for i = n + 1, #bagSlots do bagSlots[i]:Hide() end
    local canBuy = C_Bank.CanPurchaseBankTab and C_Bank.CanPurchaseBankTab(Char)
    local next = canBuy and C_Bank.FetchNextPurchasableBankTabData and C_Bank.FetchNextPurchasableBankTabData(Char)
    if next then
        bankBar.buy.text:SetText(next.tabCost == 0 and L["Open a free bank slot"]
            or L["Buy a bank bag slot (%s)"]:format(GetMoneyString(next.tabCost, true)))
        bankBar.buy:SetWidth(bankBar.buy.text:GetStringWidth() + 20)
    end
    bankBar.buy:SetShown(next ~= nil)
    if bankBar.secure and not InCombatLockdown() then bankBar.secure:SetShown(next ~= nil) end
    bankBar.buy:SetBackdropColor(th.trim[1], th.trim[2], th.trim[3], 0.35)
    bankBar.buy.text:SetTextColor(th.text[1], th.text[2], th.text[3])
    bankBar.label:SetTextColor(th.muted[1], th.muted[2], th.muted[3])
    bankBar:SetBackdropColor(0, 0, 0, 0.3)
    bankBar:SetBackdropBorderColor(th.trim[1], th.trim[2], th.trim[3], 0.35)
    return true
end

----------------------------------------------------------------------
-- Sidebar: other characters
----------------------------------------------------------------------
local sideRows = {}
local shownOthers = 0

local function BuildSideList()
    local side = main.side
    if not side then return end
    sideList = CreateFrame("Frame", nil, side)
    sideList:SetPoint("TOPLEFT", 4, -4 - (#ns.SECTIONS + 1) * SIDE_ROW - 8)
    sideList:SetPoint("TOPRIGHT", -4, -4 - (#ns.SECTIONS + 1) * SIDE_ROW - 8)
    sideList:SetHeight(1)
    side.others = sideList -- Core moves it up when categories are hidden
    sideList.line = sideList:CreateTexture(nil, "ARTWORK")
    sideList.line:SetHeight(1)
    sideList.line:SetPoint("TOPLEFT")
    sideList.line:SetPoint("TOPRIGHT")
    sideList.title = ns.Text(sideList, "GameFontNormalSmall")
    sideList.title:SetPoint("TOPLEFT", 6, -7)
    sideList.title:SetText(L["Other characters"])
    -- shown while no other character has been seen yet
    sideList.empty = ns.Text(sideList, "GameFontDisableSmall")
    sideList.empty:SetPoint("TOPLEFT", 8, -24)
    sideList.empty:SetPoint("TOPRIGHT", -6, -24)
    sideList.empty:SetJustifyH("LEFT")
    sideList.empty:SetSpacing(2)
    sideList.empty:SetText(L["Log in on your other characters once and they'll appear here."])
end

local function SideRow(i)
    local r = sideRows[i]
    if r then return r end
    r = CreateFrame("Button", nil, sideList)
    r:SetHeight(SIDE_ROW - 2)
    r:SetPoint("TOPLEFT", 0, -22 - (i - 1) * SIDE_ROW)
    r:SetPoint("TOPRIGHT", 0, -22 - (i - 1) * SIDE_ROW)
    r.dot = r:CreateTexture(nil, "ARTWORK")
    r.dot:SetTexture(MEDIA .. "Dot")
    r.dot:SetSize(8, 8)
    r.dot:SetPoint("LEFT", 11, 0)
    r.name = ns.Text(r, "GameFontHighlightSmall")
    r.name:SetPoint("LEFT", r.dot, "RIGHT", 8, 0)
    r.name:SetPoint("RIGHT", -2, 0) -- a long full name is cut short; the tooltip has it all
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    ns.FlatHighlight(r)
    r.bg = r:CreateTexture(nil, "BACKGROUND") -- lit while you hold an item (ns.GlowAlts)
    r.bg:SetAllPoints()
    r.bg:Hide()
    -- drop an item on an alt to send it to them (MailPick.lua); a plain click shows their bags
    r:SetScript("OnReceiveDrag", function() ns.DropOnAlt(r.key) end)
    r:SetScript("OnClick", function() if not ns.DropOnAlt(r.key) then ns.ShowView(r.key, "bags") end end)
    r:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.name:GetText())
        GameTooltip:AddLine(L["Click to see their bags. Their bank is in the character menu."], 1, 1, 1, true)
        if self.canPost then GameTooltip:AddLine(L["Drag an item here to send it to them."], 0.5, 0.85, 1, true) end
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", GameTooltip_Hide)
    sideRows[i] = r
    return r
end

local function PaintSideList(th)
    if not sideList then return end
    local current, n = Current(), 0
    local post = {}
    for _, a in ipairs(ns.MailAltList()) do post[a.key] = true end
    for _, c in ipairs(ns.Characters()) do
        if c.key ~= current then
            n = n + 1
            local r = SideRow(n)
            r.key, r.canPost = c.key, post[c.key]
            local cr, cg, cb = ClassColor(c.rec.class)
            r.dot:SetVertexColor(cr, cg, cb)
            r.bg:SetColorTexture(cr, cg, cb, 0.18)
            r.name:SetText(Logic.FullName(c.rec, c.key) .. (c.key == ns.MyKey() and (" (" .. L["you"] .. ")") or ""))
            r.name:SetTextColor(cr, cg, cb)
            r:Show()
        end
    end
    for i = n + 1, #sideRows do sideRows[i]:Hide() end
    shownOthers = n
    sideList.empty:SetShown(n == 0)
    sideList:Show()
    sideList.line:SetColorTexture(th.trim[1], th.trim[2], th.trim[3], 0.3)
    sideList.title:SetTextColor(th.muted[1], th.muted[2], th.muted[3])
end

-- While you hold an item, the alts you can send it to glow in their colour
function ns.GlowAlts(on)
    for _, r in ipairs(sideRows) do r.bg:SetShown(on and r.canPost or false) end
end

-- Extra sidebar height the list needs (Core makes the window tall enough)
function ns.SideExtraHeight()
    return 30 + math.max(shownOthers, 2) * SIDE_ROW -- room for the note when there's nobody yet
end

----------------------------------------------------------------------
-- Painting
----------------------------------------------------------------------
function ns.PaintViews()
    if not seg then return end
    local th = ns.Theme()
    local key, src = Current()
    local art = ns.ButtonArt(th) ~= nil -- themed straps, like the view tabs
    seg:Fit()
    for id, b in pairs({ bags = seg.bags, bank = seg.bank }) do
        local on = src == id
        b:SetBackdropColor(th.trim[1], th.trim[2], th.trim[3], on and not art and 1 or 0)
        b.wash:SetShown(not art)
        if art then b:SetChosen(on)
        elseif on then b.text:SetTextColor(0.07, 0.05, 0.03) else b.text:SetTextColor(th.text[1], th.text[2], th.text[3], ns.UNSELECTED_ALPHA) end
        ns.SoftShadow(b.text, on)
    end
    seg:SetBackdropColor(0, 0, 0, art and 0 or 0.45)
    seg:SetBackdropBorderColor(th.trim[1], th.trim[2], th.trim[3], art and 0 or 0.55)

    local rec = ns.CharacterRecord(key) or {}
    local cr, cg, cb = ClassColor(rec.class or select(2, UnitClass("player")))
    picker.dot:SetVertexColor(cr, cg, cb)
    picker.text:SetText(rec.name or UnitName("player"))
    local ink = art and ns.ButtonInk(th) or { cr, cg, cb } -- on a strap, the dot has the class colour
    picker.text:SetTextColor(ink[1], ink[2], ink[3])
    picker.arrow:SetDesaturated(art)
    if art then picker.arrow:SetVertexColor(ink[1], ink[2], ink[3]) else picker.arrow:SetVertexColor(1, 1, 1) end
    picker.wash:SetShown(not art)
    main.pickerGap = art and 16 or 8
    picker:SetPoint("LEFT", seg, "RIGHT", main.pickerGap, 0)
    picker:SetSize(picker.text:GetStringWidth() + 44, art and 22 or 30)
    picker:SetBackdropColor(0, 0, 0, art and 0 or 0.45)
    picker:SetBackdropBorderColor(th.trim[1], th.trim[2], th.trim[3], art and 0 or 0.8)

    local s = ns.GetSnapshot()
    if s then
        local who = ("|cff%02x%02x%02x%s|r"):format(cr * 255, cg * 255, cb * 255, rec.name or "?")
        local what = s.src == "bank" and L["bank"] or L["bags"]
        local when = s.at and L["saved %s"]:format(Logic.Ago(time() - s.at)) or L["nothing saved yet"]
        local text = L["%s's %s · %s · view only"]:format(who, what, when)
        banner.empty:SetShown(not s.at)
        if not s.at then
            -- never seen: say exactly how to fill it in
            banner.empty:SetText(s.src == "bank"
                and L["dBag hasn't seen %s's bank yet.\nVisit a banker on %s once and it'll show here from then on."]:format(who, who)
                or L["dBag hasn't seen %s's bags yet.\nLog in on %s once and they'll show here from then on."]:format(who, who))
            banner.empty:SetTextColor(th.muted[1], th.muted[2], th.muted[3])
        elseif s.src == "bank" and s.key == ns.MyKey() then
            -- your own bank: say how to get the live one (moving items, bank bags, buying slots)
            text = text .. " · " .. L["talk to a banker to use it"]
        end
        banner.text:SetText(text)
        banner.text:SetTextColor(th.text[1], th.text[2], th.text[3])
        banner:SetBackdropColor(0.31, 0.76, 0.97, 0.12)
        banner:SetBackdropBorderColor(0.31, 0.76, 0.97, 0.45)
        banner.back.text:SetTextColor(1, 0.82, 0)
    end
    PaintSideList(th)
end

function ns.BuildViews(m)
    main = m
    BuildSwitch()
    BuildMenu()
    BuildBanner()
    BuildBankBar()
    BuildSideList()
    -- bank tabs bought or changed: redraw
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "BANK_TABS_CHANGED", "BANK_TAB_SETTINGS_UPDATED", "PLAYERBANKBAGSLOTS_CHANGED" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    ev:SetScript("OnEvent", function() if main:IsShown() then ns.Refresh() end end)
    ns.PaintViews()
end
