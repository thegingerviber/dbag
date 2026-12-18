local ADDON, ns = ...
local L = ns.L

----------------------------------------------------------------------
-- What's New: a small window, shown once after each update, saying what
-- changed. A brand-new install gets a short welcome instead. Nothing is
-- fetched online: the notes ship with the addon, and dBag remembers the
-- last version each account has seen (dbagDB.seenVersion).
----------------------------------------------------------------------

-- Newest first. Keep each version to a handful of short lines.
ns.CHANGELOG = {
    {
        version = "1.3.0", date = "December 2026",
        notes = {
            "The artwork has been remade, two new styles under Factions. New characters will start with their class as the default theme. This can be changed in the settings. Fixed: themes not saving when you change characters",
            "Customise your categories in settings: hide the ones you don't want, rename them, change their colours and drag them into whatever order suits you.",
            "All new item quality setting to manage what goes straight to Vendor",
            "Automatic ammo restock: dBag tops up your arrows or bullets at any vendor that sells them. Switch it on in Settings > Ammo.",
            "/dbag now opens settings (/dbag bags opens your bags)",
            "The new Auto-size button in Settings > Window fits the window to your screen, but you still have control",
        },
    },
    {
        version = "1.2.0", date = "December 2026",
        notes = {
            "Customise your categories in settings: hide the ones you don't want, rename them, change their colours and drag them into whatever order suits you.",
            "Hidden a category? Anything that would go there lands in Miscellaneous instead.",
            "Old gear can now go straight to Vendor, based on its quality or item level.",
        },
    },
    {
        version = "1.1.0", date = "December 2026",
        notes = {
            "Hello! dBag now tells you what's new after each update. Untick the box below to turn it off.",
            "Settings have a fresh look, with pages down the left.",
            "Mail to Alt: click your alt's name at a mailbox, or pick one alt to always send to. New shortcut: Alt+right-click.",
            "Auction House, Vendor and Mail to Alt now move one stack, not every stack.",
            "One Bag only shows empty slots that can take loot. Quiver and reagent bag space is in the footer.",
            "Fixed: splitting stacks, the bank jumping around, and the backpack button not opening your bags.",
        },
    },
    {
        version = "1.0.0", date = "December 2026",
        notes = {
            "dBag is live! One tidy bag window with colour-coded categories.",
            "Your bank and alts' bags, viewable from anywhere.",
            "20 painted themes, one for every class and race.",
        },
    },
}

local WELCOME = {
    "Open your bags with your usual bag key. Type /dbag for settings.",
    "Drag an item onto a category on the left to move it there.",
    "Themes and everything else live behind the cog, top right.",
}

local W, PAD, GAP = 420, 18, 6        -- window width, edge padding, line gap
local MAX_BODY = 300                  -- taller than this and the notes scroll
local frame

local function Tip(widget, title, text)
    widget:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title, 1, 1, 1)
        GameTooltip:AddLine(text, nil, nil, nil, true)
        GameTooltip:Show()
    end)
    widget:SetScript("OnLeave", GameTooltip_Hide)
end

local function Build()
    local f = CreateFrame("Frame", "dbagWhatsNewFrame", UIParent, "BackdropTemplate")
    f:SetWidth(W)
    f:SetPoint("CENTER", 0, 80)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 2 })
    table.insert(UISpecialFrames, "dbagWhatsNewFrame") -- Escape closes it
    f:Hide()

    f.title = f:CreateFontString(nil, "OVERLAY")
    f.title:SetFont(ns.HEADING_FONT, 18, "")
    f.title:SetPoint("TOPLEFT", PAD, -PAD)
    f.title:SetPoint("RIGHT", -36, 0)
    f.title:SetJustifyH("LEFT")

    local x = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    x:SetPoint("TOPRIGHT", -4, -4)

    -- the notes, in a scroll area that only scrolls when it needs to
    f.scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    f.scroll:SetPoint("TOPLEFT", PAD, -50)
    f.body = CreateFrame("Frame", nil, f.scroll)
    f.body:SetWidth(W - PAD * 2 - 24)
    f.scroll:SetScrollChild(f.body)
    f.lines = {}

    f.close = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.close:SetSize(90, 22)
    f.close:SetPoint("BOTTOMRIGHT", -PAD, PAD - 4)
    f.close:SetText(CLOSE or L["Close"])
    f.close:SetScript("OnClick", function() f:Hide() end)
    Tip(f.close, L["Close"], L["Close this window. /dbag changes brings it back."])
    x:SetScript("OnClick", function() f:Hide() end)

    f.keep = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    f.keep:SetSize(24, 24)
    f.keep:SetPoint("BOTTOMLEFT", PAD - 4, PAD - 3)
    f.keepLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.keepLabel:SetPoint("LEFT", f.keep, "RIGHT", 2, 1)
    f.keepLabel:SetText(L["Show after each update"])
    f.keep:SetScript("OnClick", function(self) dbagDB.showNotes = self:GetChecked() and true or false end)
    Tip(f.keep, L["Show after each update"], L["Untick to stop this window popping up. Also in Settings › Troubleshooting."])
    return f
end

-- One line of text in the body, reused between showings
local function Line(f, i)
    local fs = f.lines[i]
    if not fs then
        fs = f.body:CreateFontString(nil, "OVERLAY")
        fs:SetWidth(f.body:GetWidth())
        fs:SetJustifyH("LEFT")
        f.lines[i] = fs
    end
    fs:Show()
    return fs
end

-- kind: "welcome" or "notes"; entries: changelog entries, newest first
local function Fill(kind, entries)
    frame = frame or Build()
    local f, C = frame, ns.Theme()
    f:SetBackdropColor(C.panel[1], C.panel[2], C.panel[3], 0.98)
    f:SetBackdropBorderColor(unpack(C.trim))
    f.title:SetTextColor(unpack(C.accent))
    for _, fs in ipairs(f.lines) do fs:Hide() end

    local i, y = 0, 0
    local function Add(text, font, color, gapAbove)
        i = i + 1
        local fs = Line(f, i)
        fs:SetFontObject(font)
        fs:SetTextColor(unpack(color))
        fs:SetText(text)
        y = y - (gapAbove or 0)
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", 0, y)
        y = y - fs:GetStringHeight() - GAP
    end

    if kind == "welcome" then
        f.title:SetText(L["Welcome to dBag"])
        for _, text in ipairs(WELCOME) do Add("• " .. text, GameFontHighlight, C.text) end
        f.keep:Hide(); f.keepLabel:Hide()
    else
        f.title:SetText(L["What's new in dBag %s"]:format(entries[1].version))
        for n, entry in ipairs(entries) do
            if #entries > 1 or n > 1 then
                Add(L["Version %s"]:format(entry.version), GameFontNormal, C.accent, n > 1 and 8 or 0)
            end
            Add(entry.date, GameFontDisableSmall, C.muted)
            if n == 1 then Add(L["New in this update"], GameFontNormal, C.accent, 4) end
            for _, text in ipairs(entry.notes) do Add("• " .. text, GameFontHighlight, C.text) end
        end
        f.keep:SetChecked(dbagDB.showNotes ~= false)
        f.keep:Show(); f.keepLabel:Show()
    end

    local bodyH = -y
    f.body:SetHeight(bodyH)
    local shown = math.min(bodyH, MAX_BODY)
    f.scroll:SetSize(f.body:GetWidth() + (bodyH > MAX_BODY and 24 or 0), shown)
    f.scroll.ScrollBar:SetShown(bodyH > MAX_BODY)
    f:SetHeight(50 + shown + 50)
    f:Show()
    f:Raise()
end

-- From the slash command or the settings button: the last few releases
function ns.ShowWhatsNew()
    local recent = {}
    for n = 1, math.min(3, #ns.CHANGELOG) do recent[n] = ns.CHANGELOG[n] end
    Fill("notes", recent)
end

-- At login: once per update, never in combat, a moment after loading so it
-- doesn't land in the middle of other addons' start-up messages
local function Check()
    local kind, missed = ns.Logic.WhatsNew(ns.CHANGELOG, dbagDB.seenVersion, ns.VERSION, ns.firstRun)
    dbagDB.seenVersion = ns.VERSION
    if kind == "welcome" then
        Fill("welcome")
    elseif kind == "notes" and dbagDB.showNotes ~= false then
        Fill("notes", missed)
    end
end

local watcher = CreateFrame("Frame")
watcher:RegisterEvent("PLAYER_LOGIN")
watcher:SetScript("OnEvent", function(self, event)
    if event == "PLAYER_LOGIN" then
        C_Timer.After(4, function()
            if InCombatLockdown() then
                self:RegisterEvent("PLAYER_REGEN_ENABLED")
            else
                ns.SafeCall("what's new", Check)
            end
        end)
    elseif event == "PLAYER_REGEN_ENABLED" then
        self:UnregisterEvent("PLAYER_REGEN_ENABLED")
        ns.SafeCall("what's new", Check)
    end
end)
