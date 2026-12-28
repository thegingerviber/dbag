-- dbag settings window. Opens from the gear in the title bar, a right-click
-- on the minimap button, /dbag config, or the button in Options > AddOns > dBag.

local ADDON, ns = ...
local L = ns.L
local panel

local PAD, ROW = 22, 30
-- Each page is one wide column: labels on the left, controls lined up on the
-- right, a short hint under some controls. The full explanation of each one
-- is in its tooltip.
local LABEL_W, NAV_W, WIN_W, WIN_H = 170, 140, 660, 624
local CONTENT_X = PAD + NAV_W + 22
local COL_W = WIN_W - CONTENT_X - PAD
local WHITE = "Interface\\Buttons\\WHITE8x8"
local Logic = ns.Logic

local refreshers = {}  -- re-read every control from the saved settings on show
local painters = {}    -- re-colour the window when the theme changes

----------------------------------------------------------------------
-- Small widgets, styled to match the bag window
----------------------------------------------------------------------
local function Heading(parent, text, x, y)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    ns.Heading(fs, 14)
    fs:SetPoint("TOPLEFT", x, y)
    fs:SetText(text)
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", x, y - 20)
    line:SetWidth(COL_W - 12)
    painters[#painters + 1] = function(t)
        fs:SetTextColor(unpack(t.trim))
        line:SetColorTexture(t.trim[1], t.trim[2], t.trim[3], 0.35)
    end
    return y - 32
end

-- Small muted text under a control
local function Hint(parent, text, x, y, w)
    local h = ns.Text(parent, "GameFontHighlightSmall")
    h:SetPoint("TOPLEFT", x, y)
    h:SetWidth(w)
    h:SetJustifyH("LEFT")
    h:SetSpacing(2)
    h:SetText(text)
    painters[#painters + 1] = function(t) h:SetTextColor(t.muted[1], t.muted[2], t.muted[3]) end
    return h
end

-- A box for something the player should notice, on the page rather than in
-- chat: lines of text, which can be set to stand out. box:Say(line, text, loud)
local LOUD = { 1, 0.7, 0.28 }
local function NoteBox(parent, x, y, w, lines)
    local box = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    box:SetPoint("TOPLEFT", x, y)
    box:SetSize(w, lines * 17 + 14)
    box:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    box.lines, box.loud = {}, {}
    for i = 1, lines do
        local fs = ns.Text(box, i == 1 and "GameFontHighlight" or "GameFontHighlightSmall")
        fs:SetPoint("TOPLEFT", 10, -8 - (i - 1) * 17)
        fs:SetWidth(w - 20)
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(false)
        box.lines[i] = fs
    end
    local function Paint(t)
        box:SetBackdropColor(0, 0, 0, 0.35)
        box:SetBackdropBorderColor(t.trim[1], t.trim[2], t.trim[3], 0.35)
        for i, fs in ipairs(box.lines) do
            local c = box.loud[i] and LOUD or (i == 1 and t.text or t.muted)
            fs:SetTextColor(c[1], c[2], c[3])
        end
    end
    painters[#painters + 1] = Paint
    function box:Say(i, text, loud)
        self.lines[i]:SetText(text or "")
        self.loud[i] = loud or false
        Paint(ns.Theme())
    end
    return box
end

-- Plain-words tooltips for controls built without one, looked up by label
local TIPS = {
    [L["Mail to Alt sends to"]] = L["Where items you put in Mail to Alt go when you haven't picked an alt for them. Leave it on Ask each time to pick an alt yourself, with the envelope button at the top of your bags."],
    [L["This quality"]] = L["Weapons and armour of this quality or lower go to Vendor by themselves. Only gear: cloth, herbs and other trade goods are never moved. Anything you've moved by hand stays put. With Auto-sell to Vendor on, these sell as soon as you open a vendor."],
    [L["Below item level"]] = L["Weapons and armour below this item level go to Vendor by themselves. Only gear, and anything you've moved by hand stays put. With Auto-sell to Vendor on, these sell as soon as you open a vendor."],
    [L["Ammo to buy"]] = L["What I'm using now keeps buying the ammo you already carry. With none, it picks the best this vendor sells for your weapon and level. If you pick one yourself, it's only bought when it fits your weapon and level."],
    [L["Keep"]] = L["How much to top up to. Fill my quiver / pouch fills it to the brim (or one stack, with no quiver). It never buys more than fits in your bags."],
    [L["Theme"]] = L["The look of dBag's windows: Blizzard's own, or a painted frame for a class or race. Each character keeps its own."],
    [L["Frame design"]] = L["Full is the big painted frame. Minimalist is a slim border with the crest and title in a header strip. For all your characters. The Blizzard theme doesn't use it."],
    [L["Font"]] = L["The lettering in dBag's windows, each shown in its own style. Game font follows the game, or an addon that changes its fonts. The first name is for headings, the second for everything else."],
    [L["Show minimap button"]] = L["A dBag button on the minimap: left-click opens your bags, right-click opens these settings."],
    [L["Low ammo warning"]] = L["Warns you on screen when your arrows or bullets drop below this. Set to Off for no warning."],
    [L["Columns"]] = L["How many slots wide the bag window is."],
    [L["Slot size"]] = L["How big each item slot is."],
    [L["Section heading size"]] = L["The text size of the category headings."],
    [L["Window scale"]] = L["Makes the whole bag window bigger or smaller, on top of the game's UI scale."],
    [L["Background opacity"]] = L["How see-through the window's background is."],
    [L["Lock window position"]] = L["Stops the window being dragged by accident. Also the padlock on the title bar."],
    [L["Reset to defaults"]] = L["Puts this page back as dBag comes: 14 columns, 37px slots, 13pt headings, 100% scale, 97% opacity, unlocked, and the window back in its usual place. Your theme, categories, pins and other settings stay as they are. Undo takes it back."],
    [L["Undo"]] = L["Puts this page and the window back as they were before the last Auto-size or Reset. It lasts until you log out or reload."],
    [L["Auto-size window"]] = L["Picks the columns, slot size and scale that suit your screen and what's in your bags: the biggest slots that fit, no taller than most of the screen. You can still change each one above afterwards, or press Undo."],
    [L["Show item level on gear"]] = L["Shows the item level in the corner of armour and weapons."],
    [L["Show BoE label on unbound gear"]] = L["Marks gear that isn't bound to you yet, so you know it can be sold or traded."],
    [L["Show empty slots after each section"]] = L["Fills each category's row with empty slots, so the sections line up."],
    [L["Reset manual sorting"]] = L["Sends every item you've moved by hand back to its usual category."],
    [L["Open bags at vendors, the Auction House and mailboxes"]] = L["Opens the bag window when you talk to a vendor, the Auction House or a mailbox."],
    [L["Move to Auction House"]] = L["The click that moves a stack into the Auction House category, or back out. Just that stack: the rest of the item stays put."],
    [L["Move to Vendor"]] = L["The click that moves a stack into the Vendor category, or back out. Just that stack: the rest of the item stays put."],
    [L["Lock or unlock"]] = L["The click that locks an item, or unlocks it. dBag never sells or mails a locked item. Every copy on this character is locked."],
    [L["Move to Mail to Alt"]] = L["The click that sends one stack to an alt. It shows a short list of your alts to choose from, unless Mail to Alt always goes to one name."],
}

local function AddTip(widget, label, tip)
    tip = tip or TIPS[label]
    if not tip then return end
    widget:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(label, 1, 1, 1)
        GameTooltip:AddLine(tip, nil, nil, nil, true)
        GameTooltip:Show()
    end)
    widget:HookScript("OnLeave", GameTooltip_Hide)
end

local function Check(parent, label, x, y, get, set, tip, hint)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    cb:SetPoint("TOPLEFT", x - 3, y + 2)
    local fs = ns.Text(cb, "GameFontHighlight")
    fs:SetPoint("LEFT", cb, "RIGHT", 4, 1)
    fs:SetWidth(COL_W - 40)
    fs:SetJustifyH("LEFT")
    fs:SetText(label)
    cb:SetHitRectInsets(0, -(COL_W - 40), 0, 0)
    cb:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end)
    AddTip(cb, label, tip)
    refreshers[#refreshers + 1] = function() cb:SetChecked(get()) end
    if hint then
        local h = Hint(cb, hint, 0, 0, COL_W - 40)
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", fs, "BOTTOMLEFT", 0, -3)
        return y - ROW - math.ceil(ns.TallestText(h)) - 2
    end
    return y - ROW + 2
end

local function Slider(parent, label, x, y, minV, maxV, step, fmt, get, set)
    local fs = ns.Text(parent, "GameFontHighlight")
    fs:SetPoint("TOPLEFT", x, y)
    fs:SetText(label)
    local val = ns.Text(parent, "GameFontNormal")
    val:SetPoint("TOPRIGHT", parent, "TOPLEFT", x + COL_W - 14, y)
    val:SetJustifyH("RIGHT")

    local s = CreateFrame("Slider", nil, parent, "BackdropTemplate")
    s:SetOrientation("HORIZONTAL")
    s:SetSize(COL_W - LABEL_W - 110, 14) -- leaves room for the value ("below 200") at the end
    s:SetPoint("TOPLEFT", x + LABEL_W, y)
    s:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    s:SetBackdropColor(0, 0, 0, 0.6)
    s:SetThumbTexture(WHITE)
    local thumb = s:GetThumbTexture()
    thumb:SetSize(10, 18)
    s:SetMinMaxValues(minV, maxV)
    s:SetValueStep(step)
    s:SetObeyStepOnDrag(true)
    -- No mouse wheel: scrolling with the pointer over a slider changed it
    -- without the player noticing, and one of these decides what gets sold.
    s:SetScript("OnValueChanged", function(self, v)
        v = math.floor(v / step + 0.5) * step
        val:SetText(fmt(v))
        if not self.silent then set(v) end
    end)
    refreshers[#refreshers + 1] = function()
        s.silent = true
        s:SetValue(get())
        val:SetText(fmt(get()))
        s.silent = false
    end
    painters[#painters + 1] = function(t)
        s:SetBackdropBorderColor(t.trim[1], t.trim[2], t.trim[3], 0.35)
        thumb:SetVertexColor(unpack(t.trim))
    end
    AddTip(s, label)
    return y - 32
end

local function FlatButton(parent, label, w)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    local fs = ns.Text(b, "GameFontHighlightSmall")
    fs:SetPoint("CENTER")
    b:SetFontString(fs)
    b:SetText(label)
    local function Fit() b:SetSize(w or math.ceil(fs:GetStringWidth()) + 28, 24) end
    Fit()
    ns.OnFont(Fit)
    b:SetPushedTextOffset(1, -1)
    b:SetMotionScriptsWhileDisabled(true) -- its tooltip still explains it when greyed out
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetPoint("TOPLEFT", 1, -1)
    hl:SetPoint("BOTTOMRIGHT", -1, 1)
    hl:SetColorTexture(1, 1, 1, 0.08)
    painters[#painters + 1] = function(t)
        b:SetBackdropColor(0, 0, 0, 0.35)
        b:SetBackdropBorderColor(t.trim[1], t.trim[2], t.trim[3], 0.6)
    end
    return b
end

local function Button(parent, label, x, y, onClick, tip)
    local b = FlatButton(parent, label)
    b:SetPoint("TOPLEFT", x, y)
    b:SetScript("OnClick", onClick)
    AddTip(b, label, tip)
    return b
end

-- Greys a control out, or brings it back
local function Enable(widget, on)
    if widget.SetEnabled then widget:SetEnabled(on) end
    widget:SetAlpha(on and 1 or 0.45)
end

-- Draws a line of the Font list in the font it names. A pair such as
-- "Philosopher + Fira Sans" shows each name in its own font. Returns the
-- width and height the line needs; if anything's missing, the line stays as
-- the game drew it.
local function ShowInFont(line, font)
    local fs = line.fontString
    local head, body = ns.FontSamples(font)
    if not (fs and head) then return end
    local first, second = font.name:match("^(.-) (%+ .+)$")
    if not (second and body and line.AttachFontString) then first, second = font.name, nil end
    fs:SetFontObject(head)
    fs:SetText(first)
    local w = math.ceil(fs:GetUnboundedStringWidth()) + 1
    fs:SetWidth(w)
    if second then
        local more = line:AttachFontString()
        more:SetFontObject(body)
        more:SetPoint("LEFT", fs, "RIGHT", 4, 0)
        more:SetText(second)
        w = w + 4 + math.ceil(more:GetUnboundedStringWidth())
    end
    return w + 40, 20 -- 40: the round marker and the space either side
end

-- A dropdown list. Uses the game's own dropdown (WowStyle1DropdownTemplate);
-- if this client doesn't have it, falls back to a button that cycles choices.
local lastDropdown, lastHint -- what the last Dropdown call made, for greying it out or rewording its hint
local function Dropdown(parent, label, x, y, options, get, set, hint)
    local fs = ns.Text(parent, "GameFontHighlight")
    fs:SetPoint("TOPLEFT", x, y - 6)
    fs:SetText(label)
    local function TextFor(v)
        for _, o in ipairs(options) do if o.value == v then return o.text end end
        return tostring(v)
    end
    local ok, dd = pcall(CreateFrame, "DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
    if ok and dd and dd.SetupMenu then
        dd:SetPoint("TOPLEFT", x + LABEL_W - 2, y)
        dd:SetWidth(COL_W - LABEL_W - 12)
        dd:SetupMenu(function(_, root)
            for _, o in ipairs(options) do
                if o.header then
                    if root.CreateDivider then root:CreateDivider() end
                    if root.CreateTitle then root:CreateTitle(o.header) end
                else
                    local radio = root:CreateRadio(o.text, function() return get() == o.value end, function()
                        set(o.value)
                        for _, r in ipairs(refreshers) do r() end
                    end)
                    if o.font and radio and radio.AddInitializer then
                        radio:AddInitializer(function(b) return ShowInFont(b, o.font) end)
                    end
                end
            end
        end)
        refreshers[#refreshers + 1] = function() if dd.GenerateMenu then dd:GenerateMenu() end end
        AddTip(dd, label)
        lastDropdown = dd
    else
        local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
        b:SetPoint("TOPLEFT", x + LABEL_W, y)
        b:SetSize(COL_W - LABEL_W - 14, 24)
        ns.ButtonFace(b)
        b:SetScript("OnClick", function()
            local cur = get()
            local choices = {}
            for _, o in ipairs(options) do if not o.header then choices[#choices + 1] = o end end
            for i, o in ipairs(choices) do
                if o.value == cur then set(choices[i % #choices + 1].value) break end
            end
            for _, r in ipairs(refreshers) do r() end
        end)
        refreshers[#refreshers + 1] = function() b:SetText(TextFor(get()) .. "  >") end
        AddTip(b, label)
        lastDropdown = b
    end
    if hint then
        lastHint = Hint(parent, hint, x + LABEL_W, y - 29, COL_W - LABEL_W - 12)
        return y - 54
    end
    return y - 36
end

----------------------------------------------------------------------
-- The settings, in sections. Each section draws itself at (x, y) in its
-- page and returns the y below it.
----------------------------------------------------------------------
local function DB(key) return function() return dbagDB[key] end end
local function Set(key, after)
    return function(v)
        dbagDB[key] = v
        if after then after() end
        ns.Refresh()
        -- with the bags closed there's no redraw to wait for
        if ns.OnRedraw and not (ns.BagsOpen and ns.BagsOpen()) then ns.OnRedraw() end
    end
end

local Sections = {}
local function RefreshAll()
    for _, r in ipairs(refreshers) do r() end
    for _, pt in ipairs(painters) do pt(ns.Theme()) end
end
local statuses = {} -- section -> re-reads what its page says about your bags (see ns.OnRedraw)

function Sections.Look(p, x, y)
    local themeOptions = {}
    -- grouped: the standard look, then factions, classes, races, each A to Z
    for _, group in ipairs({ "Standard", "Factions", "Classes", "Races" }) do
        local members = {}
        for _, th in ipairs(ns.THEMES) do if th.group == group then members[#members + 1] = th end end
        table.sort(members, function(a, b) return a.name < b.name end)
        if #members > 0 and group ~= "Standard" then themeOptions[#themeOptions + 1] = { header = L[group] } end
        for _, th in ipairs(members) do themeOptions[#themeOptions + 1] = { value = th.id, text = th.name } end
    end
    y = Dropdown(p, L["Theme"], x, y, themeOptions, function() return ns.ThemeID() end, function(v)
        ns.SaveTheme(v) -- this character only
        ns.ApplyTheme()
        for _, pt in ipairs(painters) do pt(ns.Theme()) end
    end, L["This character only"])
    y = Dropdown(p, L["Frame design"], x, y, {
        { value = "full", text = L["Full"] }, { value = "mini", text = L["Minimalist"] },
    }, DB("frameDesign"), function(v)
        dbagDB.frameDesign = v
        ns.ApplyTheme()
        ns.Refresh()
    end, L["All your characters"])
    local designDD, designHint = lastDropdown, lastHint
    refreshers[#refreshers + 1] = function() -- greyed out on the Blizzard look, which has no painted frame
        local on = ns.Theme().art ~= nil
        Enable(designDD, on)
        designHint:SetText(on and L["All your characters"] or L["Not used by the Blizzard theme"])
    end
    local fontOptions, group = {}, nil
    for _, f in ipairs(ns.FONTS) do
        if f.group and f.group ~= group then group = f.group; fontOptions[#fontOptions + 1] = { header = L[group] } end
        fontOptions[#fontOptions + 1] = { value = f.id, text = L[f.name], font = f }
    end
    y = Dropdown(p, L["Font"], x, y, fontOptions, function() return ns.Font().id end, function(v)
        dbagDB.font = v
        ns.ApplyFonts()
    end, L["All your characters"])
    return Check(p, L["Show the category sidebar"], x, y - 4, DB("sidebar"), Set("sidebar"),
        L["Lists every category with its colour dot and item count, down the left of the bag. Click one to show only that category."],
        L["Lists your categories down the left of the bag."])
end

-- What the bank option was at login: it only changes over on a reload
local bankAtLogin
local ReloadGame = ReloadUI or (C_UI and C_UI.Reload)

function Sections.Characters(p, x, y)
    y = Check(p, L["Item counts from your characters in tooltips"], x, y, DB("showCounts"), Set("showCounts"),
        L["Shows how many of an item each of your characters on this realm has, in bags, bank and equipped. A character is added the first time you log in on them with dBag. Hover your gold in dBag's footer for gold on every character."],
        L["Shows how many each character has in bags, bank and equipped."])
    local rest, reload = CreateFrame("Frame", nil, p), nil -- everything below, which moves down to make room for the reload box
    local function ShowReload()
        local needed = bankAtLogin ~= nil and dbagDB.useBank ~= bankAtLogin
        reload:SetShown(needed)
        rest:ClearAllPoints()
        rest:SetPoint("TOPLEFT", x, reload.top - (needed and 46 or 0))
    end
    y = Check(p, L["Show the bank in dBag"], x, y, DB("useBank"), function(v)
        dbagDB.useBank = v
        ShowReload()
    end, L["At a banker, the bank opens in this window. Turn off to use Blizzard's bank window. Needs a reload."],
        L["Turn off to use Blizzard's bank window."])
    reload = NoteBox(p, x + 25, y, COL_W - 37, 1)
    reload.top = y
    reload:SetHeight(38)
    reload.lines[1]:SetPoint("TOPLEFT", 10, -12)
    reload:Say(1, ReloadGame and L["Needs a reload to take effect."] or L["Type /reload for this to take effect."], true)
    if ReloadGame then
        local b = Button(reload, L["Reload now"], 0, 0, function() ReloadGame() end,
            L["Reloads the game's windows. It takes a few seconds and you stay logged in."])
        b:ClearAllPoints()
        b:SetPoint("RIGHT", -7, 0)
        reload.lines[1]:SetWidth(COL_W - 170)
    end
    rest:SetSize(COL_W, 80)
    refreshers[#refreshers + 1] = ShowReload
    ShowReload()
    local bottom = y
    p, x, y = rest, 0, 0
    -- Mail to Alt: ask each time (a button per alt at the mailbox), or always one alt
    local mailOptions = {}
    local function FillMailOptions()
        wipe(mailOptions)
        mailOptions[1] = { value = "", text = L["Ask each time"] }
        local seen = {}
        for _, name in ipairs(ns.MailAlts and ns.MailAlts() or {}) do
            mailOptions[#mailOptions + 1] = { value = name, text = name }; seen[name] = true
        end
        local typed = dbagDB.mailTo or ""
        if typed ~= "" and not seen[typed] then mailOptions[#mailOptions + 1] = { value = typed, text = typed } end
    end
    FillMailOptions()
    refreshers[#refreshers + 1] = FillMailOptions -- runs before the dropdown's own refresher
    y = Dropdown(p, L["Mail to Alt sends to"], x, y, mailOptions, function() return dbagDB.mailTo or "" end,
        function(v) dbagDB.mailTo = v; ns.Refresh() end)
    local mailLabel = ns.Text(p, "GameFontHighlightSmall")
    mailLabel:SetPoint("TOPLEFT", x, y - 4)
    mailLabel:SetText(L["or type a name"])
    local mailBox = CreateFrame("EditBox", nil, p, "InputBoxTemplate")
    mailBox:SetSize(130, 20)
    mailBox:SetAutoFocus(false)
    mailBox:SetMaxLetters(48)
    mailBox:SetPoint("TOPLEFT", x + LABEL_W + 6, y)
    Hint(p, L["press Enter to save"], x + LABEL_W + 146, y - 4, 130)
    local function SaveMail(self)
        local v = (self:GetText() or ""):match("^%s*(.-)%s*$")
        self:ClearFocus()
        if v == "" then return end
        dbagDB.mailTo = v
        self:SetText("")
        for _, r in ipairs(refreshers) do r() end
        ns.Refresh()
    end
    mailBox:SetScript("OnEnterPressed", SaveMail)
    -- Only Enter saves. Clicking away drops what was typed: half a name could
    -- be a real player, and the letter would go to them.
    mailBox:SetScript("OnEditFocusLost", function(self) self:SetText("") end)
    mailBox:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
    AddTip(mailBox, L["or type a name"], L["Type the whole name, then press Enter to save it. For an alt dBag hasn't seen yet: log in on them once with dBag and they'll be in the list."])
    return bottom + y - 30
end

function Sections.Window(p, x, y)
    -- the size really drawn, which can be smaller than the sliders say. Always
    -- there, so the sliders don't jump about while one is being dragged.
    local note = NoteBox(p, x, y + 2, COL_W - 12, 2)
    statuses.Window = function()
        local cols, size = nil, nil
        if ns.ShownSize then cols, size = ns.ShownSize() end
        if not cols then
            note:Say(1, L["Open your bags to see how this fits your screen."])
            note:Say(2, "")
            return
        end
        local kind = Logic.FitNote(cols, size, dbagDB.columns, dbagDB.slotSize)
        if not kind then
            note:Say(1, L["Your bags fit the screen at this size."])
            note:Say(2, L["Showing %d columns of %dpx slots."]:format(cols, size))
            return
        end
        local chose
        if kind == "slots" then
            note:Say(1, L["Showing %dpx slots so the window fits your screen."]:format(size), true)
            chose = L["You chose %dpx."]:format(dbagDB.slotSize)
        elseif kind == "columns" then
            note:Say(1, L["Showing %d columns so the window fits your screen."]:format(cols), true)
            chose = L["You chose %d."]:format(dbagDB.columns)
        else
            note:Say(1, L["Showing %d columns of %dpx slots to fit your screen."]:format(cols, size), true)
            chose = L["You chose %d of %dpx."]:format(dbagDB.columns, dbagDB.slotSize)
        end
        note:Say(2, chose .. " " .. ((dbagDB.view == "categories" and not dbagDB.hideEmpty)
            and L["To make room, lower the scale or hide empty sections."] or L["To make room, lower the scale."]))
    end
    y = y - 62
    y = Slider(p, L["Columns"], x, y, 6, 24, 1, tostring, DB("columns"), Set("columns"))
    y = Slider(p, L["Slot size"], x, y, 28, 48, 1, function(v) return v .. "px" end, DB("slotSize"), Set("slotSize"))
    y = Slider(p, L["Section heading size"], x, y, 10, 22, 1, function(v) return v .. "pt" end, DB("headerSize"), Set("headerSize"))
    y = Slider(p, L["Window scale"], x, y, 0.6, 1.25, 0.05, function(v) return math.floor(v * 100 + 0.5) .. "%" end,
        DB("scale"), Set("scale", ns.ApplyLook))
    y = Slider(p, L["Background opacity"], x, y, 0.3, 1, 0.05, function(v) return math.floor(v * 100 + 0.5) .. "%" end,
        DB("bgAlpha"), Set("bgAlpha", ns.ApplyTheme))
    y = Check(p, L["Lock window position"], x, y, DB("locked"), Set("locked", ns.UpdateLockIcon),
        nil, L["Stops the window being dragged by accident."])
    -- Auto-size (KAN-52): what suits this screen and what's in the bags
    local rec = Hint(p, "", x, y - 4, COL_W - 12)
    local function ShowRecommendation()
        local r = ns.WindowRecommendation and ns.WindowRecommendation()
        rec:SetText(r and L["Suggested for your screen: %d columns, %dpx slots, %d%% scale"]:format(
            r.columns, r.slotSize, math.floor(r.scale * 100 + 0.5)) or L["Open your bags once for a suggested size."])
        return r ~= nil
    end
    y = y - 22
    local auto = Button(p, L["Auto-size window"], x, y, function() ns.AutoSizeWindow(); RefreshAll() end)
    local reset = Button(p, L["Reset to defaults"], 0, 0, function() ns.ResetWindow(); RefreshAll() end)
    reset:ClearAllPoints()
    reset:SetPoint("LEFT", auto, "RIGHT", 8, 0)
    local undo = Button(p, L["Undo"], 0, 0, function() ns.UndoWindow(); RefreshAll() end)
    undo:ClearAllPoints()
    undo:SetPoint("LEFT", reset, "RIGHT", 8, 0)
    local sayFit = statuses.Window
    statuses.Window = function()
        sayFit()
        Enable(auto, ShowRecommendation())
        Enable(undo, ns.CanUndoWindow ~= nil and ns.CanUndoWindow())
    end
    refreshers[#refreshers + 1] = statuses.Window
    return y - 34
end

function Sections.Icons(p, x, y)
    y = Check(p, L["Show item level on gear"], x, y, DB("showIlvl"), Set("showIlvl"),
        nil, L["In the corner of armour and weapons."])
    y = Check(p, L["Show upgrade arrows"], x, y, DB("showUpgrade"), Set("showUpgrade"),
        L["A green arrow on gear with a higher item level than what you're wearing in that slot."],
        L["Marks gear with a higher item level than you're wearing."])
    y = Check(p, L["Show BoE label on unbound gear"], x, y, DB("showBoe"), Set("showBoe"),
        nil, L["Marks gear you could still sell or trade."])
    y = Check(p, L["Show empty slots after each section"], x, y, DB("showEmptySlots"), Set("showEmptySlots"),
        nil, L["Fills each category's row, so the sections line up."])
    y = Check(p, L["Highlight new items"], x, y, DB("newGlow"), Set("newGlow"),
        L["Blizzard's glow on items you just picked up. Hovering an item clears it."],
        L["Hovering an item clears its glow."])
    return y
end

function Sections.Shortcuts(p, x, y)
    -- the notes at the bottom move down when there's a clash to point out
    local clash, notes, top
    local function ShowClash(text)
        clash:SetShown(text ~= nil)
        clash:Say(1, text, true)
        notes:ClearAllPoints()
        notes:SetPoint("TOPLEFT", x, top - (text and 42 or 0))
    end
    -- a choice of click for each action; picking one that's in use turns
    -- the other action off, so two never share a click
    local clickOptions = {}
    for _, c in ipairs(Logic.CLICKS) do clickOptions[#clickOptions + 1] = { value = c.id, text = L[c.text] } end
    local actionNames = { ah = L["Move to Auction House"], vendor = L["Move to Vendor"], mail = L["Move to Mail to Alt"],
        keep = L["Lock or unlock"] }
    for _, action in ipairs(Logic.SHORTCUTS) do
        y = Dropdown(p, actionNames[action], x, y, clickOptions,
            function() return dbagDB.keys[action] end,
            function(v)
                local bumped = Logic.SetShortcut(dbagDB.keys, action, v)
                ShowClash(bumped and L["%s now does %s, so %s is off."]
                    :format(L[Logic.CLICK_BY_ID[v].text], actionNames[action], actionNames[bumped]) or nil)
                ns.Refresh()
            end)
    end
    top = y - 4
    clash = NoteBox(p, x, top, COL_W - 12, 1)
    notes = Hint(p, L["Click the same way again to undo."] .. "\n" .. L["Paused while the Auction House is open."]
        .. "\n" .. L["Shift+click stays free for linking and splitting stacks."], x, top, COL_W - 12)
    notes:SetSpacing(3)
    ShowClash(nil)
    p:HookScript("OnHide", function() ShowClash(nil) end) -- old news next time
    return top - 42 - math.ceil(notes:GetStringHeight())
end

-- The items this character has locked (Lock.lua), with a way to unlock each one
local LOCK_ROWS, LOCK_ROW = 4, 24
local function LockedItems(p, x, y)
    y = Heading(p, L["Locked items"], x, y)
    Hint(p, L["dBag never sells or mails these. This character only."], x, y, COL_W - 12)
    y = y - 20
    local box = CreateFrame("Frame", nil, p, "BackdropTemplate")
    box:SetPoint("TOPLEFT", x, y)
    box:SetSize(COL_W - 12, LOCK_ROWS * LOCK_ROW + 8)
    box:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    box:SetBackdropColor(0, 0, 0, 0.35)
    local rowW = COL_W - 12 - 8 - 16 -- less the scroll bar
    local scroll = ns.SlimScroll(box)
    scroll:SetPoint("TOPLEFT", 4, -4)
    scroll:SetSize(rowW, LOCK_ROWS * LOCK_ROW)
    scroll.bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 4, 0)
    scroll.bar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 4, 0)
    local list = CreateFrame("Frame", nil, scroll)
    list:SetSize(rowW, 1)
    scroll:SetScrollChild(list)
    local empty = Hint(box, "", 10, -10, COL_W - 40)
    painters[#painters + 1] = function(t)
        box:SetBackdropBorderColor(t.trim[1], t.trim[2], t.trim[3], 0.35)
        scroll.bar:Paint(t)
    end
    local rows, all, Fill, again = {}, nil, nil, 0
    local function Row(i)
        local r = rows[i]
        if r then return r end
        r = CreateFrame("Frame", nil, list)
        r:SetSize(rowW, LOCK_ROW)
        r:SetPoint("TOPLEFT", 0, -(i - 1) * LOCK_ROW)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(18, 18)
        r.icon:SetPoint("LEFT", 6, 0)
        r.unlock = FlatButton(r, L["Unlock"])
        r.unlock:SetHeight(20)
        r.unlock:SetPoint("RIGHT", -2, 0)
        r.unlock:SetScript("OnClick", function() GameTooltip:Hide(); ns.SetLocked(r.id, false) end)
        AddTip(r.unlock, L["Unlock"], L["dBag can sell and mail it again."])
        r.name = ns.Text(r, "GameFontHighlight")
        r.name:SetPoint("LEFT", 32, 0)
        r.name:SetPoint("RIGHT", r.unlock, "LEFT", -8, 0)
        r.name:SetJustifyH("LEFT")
        r.name:SetWordWrap(false)
        rows[i] = r
        return r
    end
    function Fill()
        local locked, waiting = ns.LockedList()
        for i, it in ipairs(locked) do
            local r = Row(i)
            r.id = it.id
            r.icon:SetTexture(it.icon or 134400) -- a question mark
            r.name:SetText(it.name)
            local cr, cg, cb = C_Item.GetItemQualityColor(it.quality)
            r.name:SetTextColor(cr, cg, cb)
            r:Show()
        end
        for i = #locked + 1, #rows do rows[i]:Hide() end
        empty:SetText(L["Nothing's locked yet."])
        empty:SetShown(#locked == 0)
        list:SetHeight(math.max(#locked * LOCK_ROW, 1))
        scroll:GetScript("OnScrollRangeChanged")(scroll, nil, math.max((#locked - LOCK_ROWS) * LOCK_ROW, 0)) -- the game only says so a moment later
        Enable(all, #locked > 0)
        if waiting and again < 10 then -- names the game hasn't sent yet
            again = again + 1
            C_Timer.After(0.5, function() if box:IsVisible() then Fill() end end)
        elseif not waiting then
            again = 0
        end
    end
    y = y - LOCK_ROWS * LOCK_ROW - 16
    local choose = Button(p, L["Choose items to lock"], x, y, function()
        ns.StartLocking()
        if ns.Locking() then ns.ToggleSettings() end -- out of the way; Done brings it back
    end, L["Opens your bags so you can click the items to lock."])
    all = Button(p, L["Unlock all"], 0, 0, function() StaticPopup_Show("DBAG_UNLOCK_ALL") end,
        L["Unlocks everything in this list."])
    all:ClearAllPoints()
    all:SetPoint("LEFT", choose, "RIGHT", 8, 0)
    refreshers[#refreshers + 1] = Fill
    ns.LocksChanged = function() if box:IsVisible() then Fill() end end
    y = y - 30
    local how = Hint(p, "", x, y, COL_W - 12)
    refreshers[#refreshers + 1] = function()
        local click = Logic.ClickText(dbagDB.keys, "keep")
        how:SetText(click and L["You can also %s an item in your bags. Change that on the Shortcuts page."]:format(click)
            or L["You can set a click for this on the Shortcuts page."])
    end
    return y - 28
end

function Sections.Vendor(p, x, y)
    y = Check(p, L["Auto-sell to Vendor"], x, y, DB("autoSell"), function(v)
        dbagDB.autoSell = v
        statuses.Vendor()
        ns.Refresh()
    end, L["When ticked, sells your whole Vendor section as you open a vendor. Grey junk goes first and gear last, because the vendor's Buyback tab only keeps your latest 12 sales. When unticked, dBag sells nothing until you press Sell. (Other addons may have their own junk selling.)"],
        L["Sells everything in Vendor as you open a vendor: grey junk and anything you put there."])
    y = Heading(p, L["Gear that goes to Vendor by itself"], x, y - 8)
    -- gear you'd always sell: by quality, or below an item level
    local qualities = { { value = -1, text = L["Off"] } }
    for q = 0, 3 do
        local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
        local name = _G["ITEM_QUALITY" .. q .. "_DESC"] or tostring(q)
        qualities[#qualities + 1] = { value = q, text = (c and c.hex or "") .. name .. (c and "|r" or "") .. L[" or lower"] }
    end
    y = Dropdown(p, L["This quality"], x, y, qualities, DB("vendorGearQuality"),
        function(v) dbagDB.vendorGearQuality = v; ns.Refresh() end) - 4
    y = Slider(p, L["Below item level"], x, y, 0, 60, 1,
        function(v) return v == 0 and L["Off"] or L["below %d"]:format(v) end, DB("vendorGearIlvl"),
        function(v) dbagDB.vendorGearIlvl = v; statuses.Vendor(); ns.Refresh() end)
    local h = Hint(p, L["Gear that fits either rule goes to Vendor. Anything you've moved by hand or locked stays put."], x, y, COL_W - 12)
    y = y - math.ceil(ns.TallestText(h)) - 12
    -- what the rules pick out right now, before anything is sold
    local note = NoteBox(p, x, y, COL_W - 12, 3)
    statuses.Vendor = function()
        local on = dbagDB.vendorGearQuality >= 0 or dbagDB.vendorGearIlvl > 0
        note:SetShown(on)
        if not on then return end
        local names = ns.VendorMatches and ns.VendorMatches() or {}
        if #names == 0 then
            note:Say(1, L["Nothing in your bags matches."]); note:Say(2, ""); note:Say(3, "")
            return
        end
        note:Say(1, #names == 1 and L["1 item in your bags matches"] or L["%d items in your bags match"]:format(#names))
        local line, more = Logic.NamesLine(names)
        note:Say(2, more > 0 and L["%s and %d more"]:format(line, more) or line)
        if dbagDB.catHidden.vendor then
            note:Say(3, L["The Vendor category is hidden, so they won't be sold."])
        elseif dbagDB.autoSell then
            note:Say(3, #names == 1 and L["Auto-sell is on, so this sells at your next vendor."]
                or L["Auto-sell is on, so these sell at your next vendor."], true)
        else
            note:Say(3, L["In Vendor until you press Sell."])
        end
    end
    refreshers[#refreshers + 1] = statuses.Vendor
    return LockedItems(p, x, y - 80)
end

-- Hunters only: arrows and bullets
local function IsHunter() return select(2, UnitClass("player")) == "HUNTER" end
local function UsesAmmo() return Logic.AMMO_CLASSES[select(2, UnitClass("player"))] or false end

function Sections.Ammo(p, x, y)
    if not UsesAmmo() then return y end
    if IsHunter() then
        y = Slider(p, L["Low ammo warning"], x, y, 0, 1000, 50,
            function(v) return v == 0 and L["Off"] or L["below %d"]:format(v) end, DB("ammoWarn"), Set("ammoWarn"))
        Button(p, L["Test warning"], x, y + 4, function() ns.TestAmmoWarning() end,
            L["Shows the low ammo warning now, with its sound, so you know what to look out for."])
        y = y - 34
    end
    y = Check(p, L["Buy ammo at vendors"], x, y, DB("ammoBuy"), function(v) dbagDB.ammoBuy = v; for _, r in ipairs(refreshers) do r() end end,
        L["Tops you up whenever you talk to a vendor who sells your ammo. Says in chat what it bought."],
        L["Tops you up at any vendor who sells your ammo."])

    -- only ammo this game has: Classic's vendor ammo that exists here, plus
    -- any you've seen on sale. Rebuilt each time settings open.
    local ammo = {}
    local function FillAmmo()
        wipe(ammo)
        ammo[1] = { value = "current", text = L["What I'm using now"] }
        local group -- grouped: Arrows, then Bullets (the list comes sorted that way)
        for _, a in ipairs(ns.AmmoChoices()) do
            if a.kind ~= group then
                group = a.kind
                ammo[#ammo + 1] = { header = a.kind == "arrow" and L["Arrows"] or L["Bullets"] }
            end
            ammo[#ammo + 1] = { value = a.id, text = L["%s (level %d)"]:format(a.name, a.level) }
        end
    end
    FillAmmo()
    refreshers[#refreshers + 1] = FillAmmo -- before the dropdown's own refresher
    y = Dropdown(p, L["Ammo to buy"], x, y, ammo, DB("ammoBuyID"), Set("ammoBuyID"))
    local buyDD = lastDropdown
    local keep = { { value = "fill", text = L["Fill my quiver / pouch"] } }
    for _, n in ipairs({ 1000, 2000, 3000, 4000 }) do keep[#keep + 1] = { value = n, text = BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n) } end
    y = Dropdown(p, L["Keep"], x, y, keep, DB("ammoKeep"), Set("ammoKeep"))
    local keepDD = lastDropdown
    -- greyed out until "Buy ammo at vendors" is ticked
    refreshers[#refreshers + 1] = function()
        for _, dd in ipairs({ buyDD, keepDD }) do
            if dd then Enable(dd, dbagDB.ammoBuy) end
        end
    end
    return y
end

function Sections.General(p, x, y)
    y = Check(p, L["Open bags at vendors, the Auction House and mailboxes"], x, y, DB("openAtVendor"), Set("openAtVendor"))
    y = Check(p, L["Close bags when placing a camp item"], x, y, DB("closeOnPlace"), Set("closeOnPlace"),
        L["Using a sleeping bag, campfire, tent or crafting station from dBag closes the window, so it isn't in the way while you place it. (While placing, the game sends clicks to the world, even over windows.)"],
        L["So the window isn't in the way while you place it."])
    y = Check(p, L["Show minimap button"], x, y,
        function() return not dbagDB.minimap.hide end, function(v) ns.SetMinimapShown(v) end,
        nil, L["Left-click opens your bags, right-click opens settings."])
    y = Check(p, L["Show what's new after updates"], x, y, DB("showNotes"), function(v) dbagDB.showNotes = v end,
        L["After each update, a short note pops up once to say what's changed."])
    y = Heading(p, L["Help"], x, y - 10)
    local new = Button(p, L["What's new"], x, y, function() ns.ShowWhatsNew(true) end,
        L["See what changed in recent updates."])
    local report = Button(p, L["Troubleshooting report"], 0, 0, function() ns.Diagnostics("report") end,
        L["A copyable report of your settings and recent errors, for bug reports."])
    report:ClearAllPoints()
    report:SetPoint("LEFT", new, "RIGHT", 8, 0)
    return Check(p, L["Debug messages in chat"], x, y - 38, DB("debug"), function(v) dbagDB.debug = v end,
        L["Prints errors and what dBag is doing. Leave off for normal play."],
        L["For tracking down a problem. Leave off for normal play."])
end

-- Categories: show or hide, colour, name and order
function Sections.Categories(p, x, y)
    local ROW_H = 26
    local list = CreateFrame("Frame", nil, p)
    list:SetPoint("TOPLEFT", x, y)
    list:SetSize(COL_W, ROW_H * #ns.SECTIONS)
    local rows = {}
    local Layout, StartDrag, EndDrag

    local function Order()
        local ids = {}
        for i, def in ipairs(ns.SECTIONS) do ids[i] = def.id end
        return ids
    end
    local function PickColour(id, row)
        local before = dbagDB.catColor[id]
        local c = ns.CAT_COLOR[id]
        local function Use(r, g, b)
            dbagDB.catColor[id] = r and { r, g, b } or nil
            ns.ApplyCategoryPrefs()
            row:Paint()
        end
        local info = {
            r = c[1], g = c[2], b = c[3], hasOpacity = false,
            swatchFunc = function() Use(ColorPickerFrame:GetColorRGB()) end,
            cancelFunc = function()
                if before then Use(before[1], before[2], before[3]) else Use(nil) end
            end,
        }
        local picker = ColorPickerFrame
        picker:SetFrameStrata("FULLSCREEN_DIALOG")
        if picker.SetupColorPickerAndShow then
            picker:SetupColorPickerAndShow(info)
        else -- older colour picker
            picker.func, picker.cancelFunc = info.swatchFunc, info.cancelFunc -- luacheck: ignore 122
            picker.hasOpacity, picker.previousValues = false, { c[1], c[2], c[3] } -- luacheck: ignore 122
            picker:SetColorRGB(c[1], c[2], c[3])
            ShowUIPanel(picker)
        end
    end

    -- Dragging a row: it follows the mouse, a gold line shows where it'll
    -- land, and letting go there moves it. Escape, or letting go outside the
    -- list, puts it back.
    local dropLine = list:CreateTexture(nil, "OVERLAY")
    dropLine:SetHeight(2)
    dropLine:Hide()
    painters[#painters + 1] = function(t) dropLine:SetColorTexture(t.trim[1], t.trim[2], t.trim[3], 1) end
    local dragId, grabY, dropAt
    local function CursorOffset() -- pixels down from the top of the list
        local _, cy = GetCursorPosition()
        return list:GetTop() - cy / list:GetEffectiveScale()
    end
    local function Inside()
        local cx = GetCursorPosition() / list:GetEffectiveScale()
        local off = CursorOffset()
        return cx >= list:GetLeft() - 20 and cx <= list:GetRight() + 20 and off >= -ROW_H and off <= list:GetHeight() + ROW_H
    end
    function StartDrag(id)
        local ids = Order()
        for i, v in ipairs(ids) do if v == id then grabY = CursorOffset() - (i - 1) * ROW_H end end
        dragId = id
        local row = rows[id]
        row:SetAlpha(0.7)
        row:SetFrameLevel(list:GetFrameLevel() + 10)
        list:EnableKeyboard(true)
        list:SetScript("OnUpdate", function()
            local off = CursorOffset()
            local n = #ns.SECTIONS
            local top = math.max(0, math.min(off - grabY, (n - 1) * ROW_H))
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -top)
            dropAt = math.max(1, math.min(n + 1, math.floor(off / ROW_H + 0.5) + 1))
            dropLine:ClearAllPoints()
            dropLine:SetPoint("TOPLEFT", 0, -(dropAt - 1) * ROW_H + 1)
            dropLine:SetPoint("TOPRIGHT", 0, -(dropAt - 1) * ROW_H + 1)
            dropLine:SetShown(Inside())
        end)
    end
    function EndDrag(drop)
        if not dragId then return end
        local id = dragId
        dragId = nil
        list:SetScript("OnUpdate", nil)
        list:EnableKeyboard(false)
        dropLine:Hide()
        rows[id]:SetAlpha(1)
        rows[id]:SetFrameLevel(list:GetFrameLevel() + 1)
        if drop and dropAt and Inside() then
            local ids, from = Order(), nil
            for i, v in ipairs(ids) do if v == id then from = i end end
            table.remove(ids, from)
            table.insert(ids, dropAt > from and dropAt - 1 or dropAt, id)
            dbagDB.catOrder = ids
            ns.ApplyCategoryPrefs()
        end
        Layout()
    end
    list:SetScript("OnKeyDown", function(self, key)
        if key == "ESCAPE" and dragId then
            self:SetPropagateKeyboardInput(false)
            EndDrag(false)
        else
            self:SetPropagateKeyboardInput(true)
        end
    end)

    for _, def in ipairs(ns.SECTIONS) do
        local id = def.id
        local row = CreateFrame("Frame", nil, list)
        row:SetSize(COL_W, ROW_H - 2)
        local hl = row:CreateTexture(nil, "BACKGROUND")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.05)
        hl:Hide()
        row:SetScript("OnEnter", function() hl:Show() end)
        row:SetScript("OnLeave", function() hl:Hide() end)

        -- show / hide
        local cb = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
        cb:SetSize(24, 24)
        cb:SetPoint("LEFT", 19, 0)
        cb:SetScript("OnClick", function(self)
            dbagDB.catHidden[id] = (not self:GetChecked()) or nil
            ns.ApplyCategoryPrefs()
            row:Paint()
        end)
        if id == "misc" then
            cb:Disable()
            AddTip(cb, L["Show"], L["Miscellaneous holds everything that doesn't fit elsewhere, and the items of hidden categories, so it's always shown."])
        else
            AddTip(cb, L["Show"], L["Untick to hide this category. Its items show in Miscellaneous instead."])
        end

        -- colour swatch
        local sw = CreateFrame("Button", nil, row, "BackdropTemplate")
        sw:SetSize(18, 18)
        sw:SetPoint("LEFT", 52, 0)
        sw:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
        local swHl = sw:CreateTexture(nil, "HIGHLIGHT")
        swHl:SetAllPoints()
        swHl:SetColorTexture(1, 1, 1, 0.25)
        sw:SetScript("OnClick", function() PickColour(id, row) end)
        AddTip(sw, L["Colour"], L["Click to pick this category's colour: its heading, sidebar dot and tint."])

        -- icon and name
        local icon = row:CreateTexture(nil, "ARTWORK")
        icon:SetSize(18, 18)
        icon:SetPoint("LEFT", 80, 0)
        icon:SetTexture(def.icon)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        local box = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
        box:SetSize(230, 20)
        box:SetPoint("LEFT", 112, 0)
        box:SetAutoFocus(false)
        box:SetMaxLetters(24)
        local function SaveName(self)
            self:ClearFocus()
            local name = Logic.CategoryName(self:GetText())
            if name == ns.DEFAULT_CAT_TITLE[id] then name = nil end
            dbagDB.catName[id] = name
            ns.ApplyCategoryPrefs()
            self:SetText(def.title)
        end
        box:SetScript("OnEnterPressed", SaveName)
        box:SetScript("OnEditFocusLost", SaveName)
        box:SetScript("OnEscapePressed", function(self) self:SetText(def.title); self:ClearFocus() end)
        ns.UseBoxFont(box)
        AddTip(box, L["Name"], L["Click to rename this category. Clear it to go back to the usual name."])

        -- drag handle: three short lines; hold and drag to reorder
        local grip = CreateFrame("Button", nil, row)
        grip:SetSize(18, ROW_H - 2)
        grip:SetPoint("LEFT", 0, 0)
        grip.lines = {}
        for k = 1, 3 do
            local ln = grip:CreateTexture(nil, "ARTWORK")
            ln:SetSize(12, 2)
            ln:SetPoint("CENTER", 0, 5 - (k - 1) * 5)
            ln:SetColorTexture(1, 1, 1, 1)
            grip.lines[k] = ln
        end
        local function Tint(a) for _, ln in ipairs(grip.lines) do ln:SetAlpha(a) end end
        Tint(0.45)
        grip:SetScript("OnEnter", function(self)
            Tint(1)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(L["Drag to reorder"], 1, 1, 1)
            GameTooltip:AddLine(L["Changes where this category sits in the bag window and the sidebar."], nil, nil, nil, true)
            GameTooltip:Show()
        end)
        grip:SetScript("OnLeave", function() Tint(0.45); GameTooltip:Hide() end)
        grip:SetScript("OnMouseDown", function(_, button) if button == "LeftButton" then StartDrag(id) end end)
        grip:SetScript("OnMouseUp", function(_, button) if button == "LeftButton" then EndDrag(true) end end)

        function row:Paint()
            local col = ns.CAT_COLOR[id]
            sw:SetBackdropColor(col[1], col[2], col[3], 1)
            sw:SetBackdropBorderColor(0, 0, 0, 1)
            cb:SetChecked(not dbagDB.catHidden[id])
            if not box:HasFocus() then box:SetText(def.title) end
            local hidden = dbagDB.catHidden[id]
            icon:SetDesaturated(hidden and true or false)
            box:SetAlpha(hidden and 0.5 or 1)
        end
        rows[id] = row
    end

    Layout = function()
        for i, def in ipairs(ns.SECTIONS) do
            local row = rows[def.id]
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
            row:Paint()
        end
    end
    refreshers[#refreshers + 1] = Layout
    Layout()
    y = y - ROW_H * #ns.SECTIONS - 2
    -- no hint line: the page has no room to spare below the category list
    y = Check(p, L["Hide empty sections"], x, y, DB("hideEmpty"), Set("hideEmpty"),
        L["To move an item into a hidden section, drop it on the section's name in the sidebar. With the sidebar off, empty sections appear while you hold an item."])
    local reset = Button(p, L["Reset categories"], x, y - 2, function() StaticPopup_Show("DBAG_RESET_CATEGORIES") end,
        L["Puts every category's colour, name, order and visibility back to how dBag came."])
    local clear = Button(p, L["Reset manual sorting"], 0, 0, function() StaticPopup_Show("DBAG_CLEAR_ASSIGN") end)
    clear:ClearAllPoints()
    clear:SetPoint("LEFT", reset, "RIGHT", 8, 0)
    return y - 38
end

-- The window's pages, in the order listed down the left
local WINDOW_PAGES = {
    { name = L["General"], section = "General" },
    { name = L["Theme"], section = "Look" },
    { name = L["Window"], section = "Window" },
    { name = L["Item icons"], section = "Icons" },
    { name = L["Categories"], section = "Categories" },
    { name = L["Shortcuts"], section = "Shortcuts" },
    { name = L["Ammo"], section = "Ammo", ammoOnly = true },
    { name = L["Mail and bank"], section = "Characters" },
    { name = L["Selling"], section = "Vendor" },
}

local function Build()
    for i = #WINDOW_PAGES, 1, -1 do -- the Ammo page: only classes that use bows and guns
        if WINDOW_PAGES[i].ammoOnly and not UsesAmmo() then table.remove(WINDOW_PAGES, i) end
    end
    panel = CreateFrame("Frame", "dbagSettingsFrame", UIParent)
    panel:SetSize(WIN_W, WIN_H)
    panel:SetPoint("CENTER")
    panel:SetFrameStrata("DIALOG")
    panel:SetClampedToScreen(true)
    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", panel.StartMoving)
    panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
    table.insert(UISpecialFrames, "dbagSettingsFrame")

    local sub = ns.Text(panel, "GameFontNormalSmall")
    sub:SetPoint("TOPLEFT", PAD + 2, -54)
    sub:SetText(L["Changes apply straight away"])

    -- the page list down the left
    local nav = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    nav:SetPoint("TOPLEFT", PAD, -74)
    nav:SetPoint("BOTTOMLEFT", PAD, PAD)
    nav:SetWidth(NAV_W)
    nav:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    local version = ns.Text(nav, "GameFontHighlightSmall")
    version:SetPoint("BOTTOMLEFT", 10, 8)
    version:SetText("v" .. (ns.VERSION or ""))

    local pages, navButtons, current = {}, {}, nil
    local function ShowPage(i)
        current = i
        dbagDB.settingsPage = WINDOW_PAGES[i].section -- by name: page numbers differ between classes
        if not pages[i] then -- built the first time it's opened
            local def = WINDOW_PAGES[i]
            local f = CreateFrame("Frame", nil, panel)
            f:SetPoint("TOPLEFT", CONTENT_X, -74)
            f:SetPoint("BOTTOMRIGHT", -PAD, PAD)
            local head = f:CreateFontString(nil, "OVERLAY")
            ns.Heading(head, 18)
            head:SetPoint("TOPLEFT", 0, 0)
            head:SetText(def.name)
            local line = f:CreateTexture(nil, "ARTWORK")
            line:SetHeight(1)
            line:SetPoint("TOPLEFT", 0, -26)
            line:SetPoint("TOPRIGHT", 0, -26)
            painters[#painters + 1] = function(t)
                head:SetTextColor(unpack(t.trim))
                line:SetColorTexture(t.trim[1], t.trim[2], t.trim[3], 0.35)
            end
            Sections[def.section](f, 0, -40)
            pages[i] = f
        end
        for k, f in pairs(pages) do f:SetShown(k == i) end
        for _, b in ipairs(navButtons) do b:Paint() end
        RefreshAll()
    end
    for i, def in ipairs(WINDOW_PAGES) do
        local b = CreateFrame("Button", nil, nav)
        b:SetSize(NAV_W - 2, 26)
        b:SetPoint("TOPLEFT", 1, -6 - (i - 1) * 28)
        local fs = ns.Text(b, "GameFontHighlight")
        fs:SetPoint("LEFT", 14, 0)
        fs:SetText(def.name)
        b.navName = def.name
        local sel = b:CreateTexture(nil, "BACKGROUND")
        sel:SetAllPoints()
        local bar = b:CreateTexture(nil, "ARTWORK")
        bar:SetPoint("TOPLEFT")
        bar:SetPoint("BOTTOMLEFT")
        bar:SetWidth(3)
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.06)
        function b:Paint()
            local t, on = ns.Theme(), current == i
            sel:SetColorTexture(t.accent[1], t.accent[2], t.accent[3], on and 0.18 or 0)
            bar:SetColorTexture(t.accent[1], t.accent[2], t.accent[3], 1)
            bar:SetShown(on)
            if on then fs:SetTextColor(1, 1, 1) else fs:SetTextColor(t.muted[1], t.muted[2], t.muted[3]) end
        end
        b:SetScript("OnClick", function() ShowPage(i) end)
        navButtons[i] = b
    end

    painters[#painters + 1] = function(t)
        sub:SetTextColor(unpack(t.accent))
        nav:SetBackdropColor(0, 0, 0, 0.25)
        nav:SetBackdropBorderColor(t.trim[1], t.trim[2], t.trim[3], 0.35)
        version:SetTextColor(t.muted[1], t.muted[2], t.muted[3])
        for _, b in ipairs(navButtons) do b:Paint() end
    end

    panel:SetScript("OnShow", function()
        ShowPage(Logic.PageIndex(WINDOW_PAGES, dbagDB.settingsPage))
    end)
    ns.DressWindow(panel, { title = L["dBag Settings"], back = "BackSettings", edge = 4 })
    panel:Hide()
end

StaticPopupDialogs["DBAG_RESET_CATEGORIES"] = {
    text = L["Put every category's colour, name, order and visibility back to normal?"],
    button1 = YES, button2 = NO,
    OnAccept = function()
        wipe(dbagDB.catOrder); wipe(dbagDB.catColor); wipe(dbagDB.catName); wipe(dbagDB.catHidden)
        ns.ApplyCategoryPrefs()
        RefreshAll()
    end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

StaticPopupDialogs["DBAG_UNLOCK_ALL"] = {
    text = L["Unlock every item on this character? dBag can sell and mail them again."],
    button1 = YES, button2 = NO,
    OnAccept = function() ns.UnlockAll() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

StaticPopupDialogs["DBAG_CLEAR_ASSIGN"] = {
    text = L["Put every item you've dragged into a section back to automatic sorting?"],
    button1 = YES, button2 = NO,
    OnAccept = function() wipe(dbagDB.assign); wipe(ns.Marks()); ns.Refresh() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

-- The bags were redrawn: the open page may have something new to say about them
function ns.OnRedraw()
    if not (panel and panel:IsShown()) then return end
    local say = statuses[dbagDB.settingsPage]
    if say then say() end
end

-- Back to the page you were on
function ns.OpenSettings()
    if not (panel and panel:IsShown()) then ns.ToggleSettings() end
end

function ns.ToggleSettings()
    if not panel then Build() end
    panel:SetShown(not panel:IsShown())
end

----------------------------------------------------------------------
-- Options > AddOns > dBag: just a way in. The settings live in one place.
----------------------------------------------------------------------
local function OptionsPage()
    local page = CreateFrame("Frame")
    page:Hide()
    local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("dBag")
    local text = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("TOPLEFT", 16, -46)
    text:SetText(L["dBag's settings have their own window. You can also open it by typing /dbag."])
    local b = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
    b:SetSize(180, 24)
    b:SetPoint("TOPLEFT", 16, -72)
    b:SetText(L["Open dBag settings"])
    b:SetScript("OnClick", function()
        if SettingsPanel then HideUIPanel(SettingsPanel) end
        if not (panel and panel:IsShown()) then ns.ToggleSettings() end
    end)
    AddTip(b, L["Open dBag settings"], L["Closes this window and opens dBag's own settings."])
    return page
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function()
    bankAtLogin = dbagDB.useBank
    if not (Settings and Settings.RegisterCanvasLayoutCategory) then return end
    local ok, err = pcall(function()
        Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(OptionsPage(), "dBag"))
    end)
    if not ok then ns.Log("ERROR", "Options page failed: %s", tostring(err)) end
end)
