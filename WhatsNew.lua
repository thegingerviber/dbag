local ADDON, ns = ...
if ns.off then return end -- dCore is too old: see Init.lua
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
        version = "1.7.0", date = "December 2026",
        notes = {
            "dBag now needs dCore, a free addon with its themes and fonts. Installing by hand? Keep both up to date. Restart WoW fully after updating.",
            "Lock items: Ctrl+right-click an item and dBag won't sell or mail it. The full list is in Settings > Selling.",
            "Search is now a button on your bags. It also finds things in your bank and on your other characters.",
            "Post to me: click the envelope next to something an alt has, choose how many, and it's ready to send when you log on to them.",
            "Your bags are now as wide as your biggest bag. Too big? Lower the scale in Settings > Window.",
            "Settings have a new window, and the tabs and character picker match your painted theme. Your theme, frame design and font carry over.",
        },
    },
    {
        version = "1.6.1", date = "December 2026",
        notes = {
            "Fixed: ammo restock only buys arrows or bullets your class, level and weapon can use.",
            "Fixed: selling rules leave mining picks, skinning knives and blacksmith hammers alone.",
            "Fixed: upgrade arrows compare ranged, one-hand and off-hand items with the right slot.",
            "Fixed: librams, idols and totems show in Equipment.",
            "Fixed: all your items show after a /reload during a fight.",
        },
    },
    {
        version = "1.6.0", date = "December 2026",
        notes = {
            "Send to alts: revamped with new artwork and one-click posting. Look for the envelope button on your bags.",
            "Quick send: Alt+right-click an item to pick an alt, or drag it onto their name.",
            "New look: painted backgrounds, buttons and scroll bars for every painted theme.",
            "Surnames: alts now show their full name. Log in on each one once to add it.",
            "Selling: clears your whole Vendor section in one go, junk first and gear last.",
            "Settings: tidier pages, a preview of what gear will sell, and fonts shown in their own style.",
        },
    },
    {
        version = "1.5.3", date = "December 2026",
        notes = {
            "New minimalist design for every painted theme: a slim border with your crest and title in a header strip. Prefer the big frames? They're still the default. Switch in Settings > Theme > Frame design.",
            "Pick your font! There are five new ones plus the game's own. Find them in Settings > Theme > Font.",
            "Settings and What's New now match your theme, and the scroll bar no longer sits over the edge.",
        },
    },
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

local W, PAD, GAP = 460, 24, 6        -- window width, edge padding, line gap
local TOP, FOOT = 66, 58              -- the notes start and end this far in
local MAX_BODY = 306                  -- taller than this and the notes scroll
local MIN_H, MIN_H_FULL = 250, 360    -- short notes still leave room for the frame's ornaments
local frame
local Layout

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
    local f = CreateFrame("Frame", "dbagWhatsNewFrame", UIParent)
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
    table.insert(UISpecialFrames, "dbagWhatsNewFrame") -- Escape closes it
    f:Hide()

    -- the notes, in a scroll area that only scrolls when it needs to
    f.scroll = ns.SlimScroll(f)
    f.scroll:SetPoint("TOPLEFT", PAD, -TOP)
    f.scroll.bar:SetPoint("TOPLEFT", f.scroll, "TOPRIGHT", 12, 0)
    f.scroll.bar:SetPoint("BOTTOMLEFT", f.scroll, "BOTTOMRIGHT", 12, 0)
    f.body = CreateFrame("Frame", nil, f.scroll)
    f.body:SetWidth(W - PAD * 2 - 20)
    f.scroll:SetScrollChild(f.body)
    f.lines, f.rules = {}, {}

    f.close = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.close:SetSize(90, 22)
    f.close:SetPoint("BOTTOMRIGHT", -PAD, 23)
    f.close:SetText(CLOSE or L["Close"])
    ns.ButtonFace(f.close)
    f.close:SetScript("OnClick", function() f:Hide() end)
    Tip(f.close, L["Close"], L["Close this window. /dbag changes brings it back."])

    f.keep = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    f.keep:SetSize(24, 24)
    f.keep:SetPoint("BOTTOMLEFT", PAD - 4, 22)
    f.keepLabel = ns.Text(f, "GameFontHighlightSmall")
    f.keepLabel:SetPoint("LEFT", f.keep, "RIGHT", 2, 1)
    f.keepLabel:SetText(L["Show after each update"])
    f.keep:SetScript("OnClick", function(self) dbagDB.showNotes = self:GetChecked() and true or false end)
    Tip(f.keep, L["Show after each update"], L["Untick to stop this window popping up. Also in Settings › General."])
    f.look = { title = "", paint = function(t) Layout(f, t) end }
    ns.DressWindow(f, f.look)
    return f
end

-- Writes the notes into the window; again whenever the theme or font changes
function Layout(f, C)
    for _, fs in ipairs(f.lines) do fs:Hide() end
    for _, r in ipairs(f.rules) do r:Hide() end
    local width, used, y = f.body:GetWidth(), 0, 0
    -- one piece of text, reused between showings
    local function Put(text, font, color, point, x, w)
        used = used + 1
        local fs = f.lines[used]
        if not fs then
            fs = f.body:CreateFontString(nil, "OVERLAY")
            f.lines[used] = fs
        end
        ns.UseFont(fs, font)
        fs:SetTextColor(unpack(color))
        fs:SetSpacing(2)
        fs:SetWidth(w)
        fs:SetJustifyH(point == "TOPRIGHT" and "RIGHT" or "LEFT")
        fs:SetText(text)
        fs:ClearAllPoints()
        fs:SetPoint(point, x, y)
        fs:Show()
        return fs:GetStringHeight()
    end
    local function Notes(notes)
        for _, text in ipairs(notes) do
            Put("•", GameFontHighlight, C.accent, "TOPLEFT", 0, 12)
            y = y - Put(text, GameFontHighlight, C.text, "TOPLEFT", 12, width - 12) - GAP
        end
    end

    if f.kind == "welcome" then
        Notes(WELCOME)
    else
        for n, entry in ipairs(f.entries) do
            if n > 1 then y = y - 8 end
            Put(entry.date, GameFontDisableSmall, C.muted, "TOPRIGHT", 0, width / 2)
            y = y - Put(L["Version %s"]:format(entry.version), GameFontNormal, C.accent, "TOPLEFT", 0, width / 2) - 5
            local rule = f.rules[n]
            if not rule then
                rule = f.body:CreateTexture(nil, "ARTWORK")
                rule:SetHeight(1)
                f.rules[n] = rule
            end
            rule:ClearAllPoints()
            rule:SetPoint("TOPLEFT", 0, y)
            rule:SetPoint("TOPRIGHT", 0, y)
            rule:SetColorTexture(C.trim[1], C.trim[2], C.trim[3], 0.35)
            rule:Show()
            y = y - 9
            Notes(entry.notes)
        end
        f.keep:SetChecked(dbagDB.showNotes ~= false)
    end
    f.keep:SetShown(f.kind ~= "welcome")
    f.keepLabel:SetShown(f.kind ~= "welcome")
    f.keepLabel:SetTextColor(unpack(C.text))
    f.scroll.bar:Paint(C)

    local bodyH = math.ceil(-y)
    f.body:SetHeight(bodyH)
    local full = f.art and not f.art.set.mini
    local shown = math.max(math.min(bodyH, MAX_BODY), (full and MIN_H_FULL or MIN_H) - TOP - FOOT)
    f.scroll:SetSize(f.body:GetWidth(), shown)
    f:SetHeight(TOP + shown + FOOT)
end

-- kind: "welcome" or "notes"; entries: changelog entries, newest first
local function Fill(kind, entries)
    frame = frame or Build()
    frame.kind, frame.entries = kind, entries
    frame.look.title = kind == "welcome" and L["Welcome to dBag"] or L["What's New"]
    frame.scroll.bar:SetValue(0)
    if frame:IsShown() then frame.Dress() else frame:Show() end
    frame:Raise()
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
