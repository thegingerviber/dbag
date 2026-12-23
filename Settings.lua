-- dbag settings window. Opens from the gear in the title bar, a right-click
-- on the minimap button, /dbag config, or Options > AddOns > dbag.

local ADDON, ns = ...
local L = ns.L
local panel

local PAD, COL_W, COL_GAP, ROW = 22, 290, 18, 30
-- The settings window lays each page out as one wide column: labels on the
-- left, controls lined up on the right, a short hint under each tick box.
-- Blizzard's Options > AddOns pages keep the compact two-column layout.
-- These are set before a page is built.
local wide, skipHeading = false, false
local LABEL_W, NAV_W, WIN_W, WIN_H = 170, 140, 660, 504
local WHITE = "Interface\\Buttons\\WHITE8x8"
local Logic = ns.Logic

local refreshers = {}  -- re-read every control from the saved settings on show
local painters = {}    -- re-colour the window when the theme changes

----------------------------------------------------------------------
-- Small widgets, styled to match the bag window
----------------------------------------------------------------------
local function Heading(parent, text, x, y)
    if skipHeading then skipHeading = false; return y end -- the page's own title already says it
    local fs = parent:CreateFontString(nil, "OVERLAY")
    ns.Heading(fs, 16)
    fs:SetPoint("TOPLEFT", x, y)
    fs:SetText(text)
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", x, y - 22)
    line:SetWidth(COL_W - 10)
    painters[#painters + 1] = function(t)
        fs:SetTextColor(unpack(t.trim))
        line:SetColorTexture(t.trim[1], t.trim[2], t.trim[3], 0.35)
    end
    return y - 32
end

-- Plain-words tooltips for controls built without one, looked up by label
local TIPS = {
    [L["Mail to Alt sends to"]] = L["Where items you put in Mail to Alt go when you haven't picked an alt for them. Leave it on Ask each time to pick an alt yourself, with the letter button in your bags."],
    [L["Sell gear of quality"]] = L["Weapons and armour of this quality or lower go to Vendor by themselves. Only gear: cloth, herbs and other trade goods are never moved. Anything you've moved by hand stays put. With Auto-sell on, these sell as soon as you open a vendor."],
    [L["Sell gear below item level"]] = L["Weapons and armour below this item level go to Vendor by themselves. Only gear, and anything you've moved by hand stays put. With Auto-sell on, these sell as soon as you open a vendor."],
    [L["Ammo to buy"]] = L["What I'm using now keeps buying the ammo you already carry. With none, it picks the best this vendor sells for your weapon and level."],
    [L["Keep"]] = L["How much to top up to. Fill my quiver / pouch fills it to the brim (or one stack, with no quiver). It never buys more than fits in your bags."],
    [L["Theme"]] = L["The look of dBag's windows: Blizzard's own, or a painted frame for a class or race. Each character keeps its own."],
    [L["Frame design"]] = L["Full is the big painted frame. Minimalist is a slim border with the crest and title in a header strip. For all your characters. The Blizzard theme doesn't use it."],
    [L["Font"]] = L["The lettering in dBag's windows. Game font follows the game, or an addon that changes its fonts. The first name is for headings, the second for everything else."],
    [L["Opens in"]] = L["Which view the bags open in. You can switch any time with the tabs at the top."],
    [L["Show minimap button"]] = L["A dBag button on the minimap: left-click opens your bags, right-click opens these settings."],
    [L["Low ammo warning"]] = L["Warns you on screen when your arrows or bullets drop below this. Set to Off for no warning."],
    [L["Columns"]] = L["How many slots wide the bag window is."],
    [L["Slot size"]] = L["How big each item slot is."],
    [L["Section heading size"]] = L["The text size of the category headings."],
    [L["Window scale"]] = L["Makes the whole bag window bigger or smaller, on top of the game's UI scale."],
    [L["Background opacity"]] = L["How see-through the window's background is."],
    [L["Lock window position"]] = L["Stops the window being dragged by accident. Also the padlock on the title bar."],
    [L["Reset window to defaults"]] = L["Puts this page back as dBag comes: 14 columns, 37px slots, 13pt headings, 100% scale, 97% opacity, unlocked, and the window back in its usual place. Your theme, categories, pins and other settings stay as they are."],
    [L["Auto-size window"]] = L["Picks the columns, slot size and scale that suit your screen and what's in your bags: the biggest slots that fit, no taller than most of the screen. You can still change each one above afterwards."],
    [L["Show item level on gear"]] = L["Shows the item level in the corner of armour and weapons."],
    [L["Show BoE label on unbound gear"]] = L["Marks gear that isn't bound to you yet, so you know it can be sold or traded."],
    [L["Show empty slots after each section"]] = L["Fills each category's row with empty slots, so the sections line up."],
    [L["Reset manual sorting"]] = L["Sends every item you've moved by hand back to its usual category."],
    [L["Open bags at vendors and the Auction House"]] = L["Opens the bag window when you talk to a vendor, the Auction House or a mailbox."],
    [L["Move to Auction House"]] = L["The click that moves a stack into the Auction House category, or back out. Just that stack: the rest of the item stays put."],
    [L["Move to Vendor"]] = L["The click that moves a stack into the Vendor category, or back out. Just that stack: the rest of the item stays put."],
    [L["Move to Mail to Alt"]] = L["The click that moves a stack into Mail to Alt, or back out. Just that stack: the rest of the item stays put."],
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

local function Check(parent, label, x, y, get, set, tip)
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
    local hint = wide and (tip or TIPS[label])
    if hint then
        local h = ns.Text(cb, "GameFontHighlightSmall")
        h:SetPoint("TOPLEFT", fs, "BOTTOMLEFT", 0, -3)
        h:SetWidth(COL_W - 40)
        h:SetJustifyH("LEFT")
        h:SetSpacing(2)
        h:SetText(hint)
        painters[#painters + 1] = function(t) h:SetTextColor(t.muted[1], t.muted[2], t.muted[3]) end
        return y - ROW - math.ceil(ns.TallestText(h)) - 2
    end
    return y - ROW + 4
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
    s:SetSize(COL_W - 14, 14)
    s:SetPoint("TOPLEFT", x, y - 20)
    if wide then
        s:SetSize(COL_W - LABEL_W - 110, 14) -- leaves room for the value ("below 200") at the end
        s:SetPoint("TOPLEFT", x + LABEL_W, y)
    end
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
    return wide and y - 34 or y - 50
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

local function Button(parent, label, x, y, w, onClick, tip)
    if wide then
        local b = FlatButton(parent, label)
        b:SetPoint("TOPLEFT", x, y)
        b:SetScript("OnClick", onClick)
        AddTip(b, label, tip)
        return b
    end
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w, 22)
    b:SetPoint("TOPLEFT", x, y)
    b:SetText(label)
    b:SetScript("OnClick", onClick)
    AddTip(b, label, tip)
    return b
end


-- A dropdown list. Uses the game's own dropdown (WowStyle1DropdownTemplate);
-- if this client doesn't have it, falls back to a button that cycles choices.
local lastDropdown -- the control the last Dropdown call made, for greying it out
local function Dropdown(parent, label, x, y, options, get, set)
    local fs = ns.Text(parent, "GameFontHighlight")
    fs:SetPoint("TOPLEFT", x, y)
    fs:SetText(label)
    local function TextFor(v)
        for _, o in ipairs(options) do if o.value == v then return o.text end end
        return tostring(v)
    end
    local ok, dd = pcall(CreateFrame, "DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
    if wide then fs:SetPoint("TOPLEFT", x, y - 6) end
    if ok and dd and dd.SetupMenu then
        dd:SetPoint("TOPLEFT", x - 2, y - 18)
        dd:SetWidth(COL_W - 12)
        if wide then
            dd:SetPoint("TOPLEFT", x + LABEL_W - 2, y)
            dd:SetWidth(COL_W - LABEL_W - 12)
        end
        dd:SetupMenu(function(_, root)
            for _, o in ipairs(options) do
                if o.header then
                    if root.CreateDivider then root:CreateDivider() end
                    if root.CreateTitle then root:CreateTitle(o.header) end
                else
                    root:CreateRadio(o.text, function() return get() == o.value end, function()
                        set(o.value)
                        for _, r in ipairs(refreshers) do r() end
                    end)
                end
            end
        end)
        refreshers[#refreshers + 1] = function() if dd.GenerateMenu then dd:GenerateMenu() end end
        AddTip(dd, label)
        lastDropdown = dd
    else
        local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
        b:SetPoint("TOPLEFT", x, y - 18)
        b:SetSize(COL_W - 14, 24)
        if wide then
            b:SetPoint("TOPLEFT", x + LABEL_W, y)
            b:SetSize(COL_W - LABEL_W - 14, 24)
        end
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
    return wide and y - 36 or y - 54
end

----------------------------------------------------------------------
-- The window
----------------------------------------------------------------------
----------------------------------------------------------------------
-- The settings, in sections. Each section draws itself at (x, y) in any
-- frame and returns the y below it, so the same controls are laid out in
-- dbag's own window and on the pages in Options > AddOns > dbag.
----------------------------------------------------------------------
local function DB(key) return function() return dbagDB[key] end end
local function Set(key, after)
    return function(v) dbagDB[key] = v; if after then after() end; ns.Refresh() end
end

local Sections = {}

function Sections.Look(p, x, y)
    y = Heading(p, L["Look"], x, y)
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
    end)
    y = Dropdown(p, L["Frame design"], x, y, {
        { value = "full", text = L["Full"] }, { value = "mini", text = L["Minimalist"] },
    }, DB("frameDesign"), function(v)
        dbagDB.frameDesign = v
        ns.ApplyTheme()
        ns.Refresh()
    end)
    local designDD = lastDropdown
    refreshers[#refreshers + 1] = function() -- greyed out on the Blizzard look, which has no painted frame
        local on = ns.Theme().art ~= nil
        if designDD.SetEnabled then designDD:SetEnabled(on) end
        designDD:SetAlpha(on and 1 or 0.45)
    end
    local fontOptions, group = {}, nil
    for _, f in ipairs(ns.FONTS) do
        if f.group and f.group ~= group then group = f.group; fontOptions[#fontOptions + 1] = { header = L[group] } end
        fontOptions[#fontOptions + 1] = { value = f.id, text = f.name }
    end
    y = Dropdown(p, L["Font"], x, y, fontOptions, function() return ns.Font().id end, function(v)
        dbagDB.font = v
        ns.ApplyFonts()
    end)
    local viewOptions = {}
    for _, v in ipairs(ns.VIEWS) do viewOptions[#viewOptions + 1] = { value = v.id, text = v.label } end
    y = Dropdown(p, L["Opens in"], x, y, viewOptions, DB("view"), function(v) ns.SetView(v) end)
    y = Check(p, L["Show the category sidebar"], x, y, DB("sidebar"), Set("sidebar"),
        L["Lists every category with its colour dot and item count, down the left of the bag. Click one to show only that category."])
    y = Check(p, L["Show minimap button"], x, y,
        function() return not dbagDB.minimap.hide end, function(v) ns.SetMinimapShown(v) end)
    return y
end

function Sections.Characters(p, x, y)
    y = Heading(p, L["Characters, bank and mail"], x, y)
    y = Check(p, L["Item counts from your characters in tooltips"], x, y, DB("showCounts"), Set("showCounts"),
        L["Shows how many of an item each of your characters on this realm has, in bags, bank and equipped. A character is added the first time you log in on them with dBag. Hover your gold in dBag's footer for gold on every character."])
    y = Check(p, L["Show the bank in dBag"], x, y, DB("useBank"), function(v)
        dbagDB.useBank = v
        print(ns.TAG .. L["takes effect after /reload."])
    end, L["At a banker, the bank opens in this window. Turn off to use Blizzard's bank window (after /reload)."])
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
    mailLabel:SetPoint("TOPLEFT", x, wide and y - 4 or y + 6)
    mailLabel:SetText(L["or type a name"])
    local mailBox = CreateFrame("EditBox", nil, p, "InputBoxTemplate")
    mailBox:SetSize(130, 20)
    mailBox:SetAutoFocus(false)
    mailBox:SetMaxLetters(48)
    mailBox:SetPoint("LEFT", mailLabel, "RIGHT", 12, 0)
    if wide then mailBox:ClearAllPoints(); mailBox:SetPoint("TOPLEFT", x + LABEL_W + 6, y) end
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
    return y - 30
end

function Sections.Window(p, x, y)
    y = Heading(p, L["Window"], x, y)
    y = Slider(p, L["Columns"], x, y, 6, 24, 1, tostring, DB("columns"), Set("columns"))
    y = Slider(p, L["Slot size"], x, y, 28, 48, 1, function(v) return v .. "px" end, DB("slotSize"), Set("slotSize"))
    y = Slider(p, L["Section heading size"], x, y, 10, 22, 1, function(v) return v .. "pt" end, DB("headerSize"), Set("headerSize"))
    y = Slider(p, L["Window scale"], x, y, 0.6, 1.25, 0.05, function(v) return math.floor(v * 100 + 0.5) .. "%" end,
        DB("scale"), Set("scale", ns.ApplyLook))
    y = Slider(p, L["Background opacity"], x, y, 0.3, 1, 0.05, function(v) return math.floor(v * 100 + 0.5) .. "%" end,
        DB("bgAlpha"), Set("bgAlpha", ns.ApplyTheme))
    y = Check(p, L["Lock window position"], x, y, DB("locked"), Set("locked", ns.UpdateLockIcon))
    -- (Reset position went: this puts the window back in its place too)
    Button(p, L["Reset window to defaults"], x, y - 2, 190, function()
        ns.ResetWindow()
        for _, r in ipairs(refreshers) do r() end -- the sliders and tick box show the new values
    end)
    y = y - 36
    -- Auto-size (KAN-52): what suits this screen and what's in the bags
    local rec = ns.Text(p, "GameFontHighlightSmall")
    rec:SetPoint("TOPLEFT", x, y - 4)
    rec:SetWidth(COL_W - 10)
    rec:SetJustifyH("LEFT")
    local function ShowRecommendation()
        local r = ns.WindowRecommendation and ns.WindowRecommendation()
        if not r then
            rec:SetText(L["Recommended for your screen: open your bags once, then come back here."])
            return
        end
        rec:SetText(L["Recommended for your screen: %d columns, %dpx slots, %d%% scale"]:format(
            r.columns, r.slotSize, math.floor(r.scale * 100 + 0.5)))
    end
    refreshers[#refreshers + 1] = ShowRecommendation
    ShowRecommendation()
    y = y - 22
    Button(p, L["Auto-size window"], x, y - 2, 150, function()
        if not (ns.AutoSizeWindow and ns.AutoSizeWindow()) then
            print(ns.TAG .. L["open your bags once first, so dBag can see what's in them."])
        end
        for _, r in ipairs(refreshers) do r() end
    end)
    return y - 36
end

function Sections.Icons(p, x, y)
    y = Heading(p, L["Item icons"], x, y)
    y = Check(p, L["Show item level on gear"], x, y, DB("showIlvl"), Set("showIlvl"))
    y = Check(p, L["Show upgrade arrows"], x, y, DB("showUpgrade"), Set("showUpgrade"),
        L["A green arrow on gear with a higher item level than what you're wearing in that slot."])
    y = Check(p, L["Show BoE label on unbound gear"], x, y, DB("showBoe"), Set("showBoe"))
    y = Check(p, L["Show empty slots after each section"], x, y, DB("showEmptySlots"), Set("showEmptySlots"))
    y = Check(p, L["Highlight new items"], x, y, DB("newGlow"), Set("newGlow"),
        L["Blizzard's glow on items you just picked up. Hovering an item clears it."])
    return y
end

function Sections.Shortcuts(p, x, y)
    y = Heading(p, L["Item shortcuts"], x, y)
    -- a choice of click for each action; picking one that's in use turns
    -- the other action off, so two never share a click
    local clickOptions = {}
    for _, c in ipairs(Logic.CLICKS) do clickOptions[#clickOptions + 1] = { value = c.id, text = L[c.text] } end
    local actionNames = { ah = L["Move to Auction House"], vendor = L["Move to Vendor"], mail = L["Move to Mail to Alt"] }
    for _, action in ipairs(Logic.SHORTCUTS) do
        y = Dropdown(p, actionNames[action], x, y, clickOptions,
            function() return dbagDB.keys[action] end,
            function(v)
                local bumped = Logic.SetShortcut(dbagDB.keys, action, v)
                if bumped then
                    print(ns.TAG .. L["%s now does \"%s\", so \"%s\" is off."]
                        :format(L[Logic.CLICK_BY_ID[v].text], actionNames[action], actionNames[bumped]))
                end
                ns.Refresh()
            end) + 6
    end
    local keys = ns.Text(p, "GameFontHighlightSmall")
    keys:SetPoint("TOPLEFT", x + 2, y + 2)
    keys:SetWidth(COL_W - 14)
    keys:SetJustifyH("LEFT")
    keys:SetSpacing(3)
    keys:SetText(L["Click the same way again to undo."] .. "\n" .. L["Paused while the Auction House is open."]
        .. "\n" .. L["Shift+click stays free for linking and splitting stacks."])
    painters[#painters + 1] = function(t) keys:SetTextColor(t.muted[1], t.muted[2], t.muted[3]) end
    return y - math.ceil(keys:GetStringHeight()) - 12
end

function Sections.Vendor(p, x, y)
    y = Heading(p, L["Selling"], x, y)
    y = Check(p, L["Open bags at vendors and the Auction House"], x, y, DB("openAtVendor"), Set("openAtVendor"))
    y = Check(p, L["Auto-sell the Vendor section"], x, y, DB("autoSell"), Set("autoSell"),
        L["When ticked, sells your Vendor section (up to 12 items) as you open a vendor: grey junk and anything you put there. When unticked, dBag sells nothing until you press Sell. (Other addons may have their own junk selling.)"])
    -- gear you'd always sell: by quality, or below an item level
    local qualities = { { value = -1, text = L["Off"] } }
    for q = 0, 3 do
        local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
        local name = _G["ITEM_QUALITY" .. q .. "_DESC"] or tostring(q)
        qualities[#qualities + 1] = { value = q, text = (c and c.hex or "") .. name .. (c and "|r" or "") .. L[" or lower"] }
    end
    y = Dropdown(p, L["Sell gear of quality"], x, y, qualities, DB("vendorGearQuality"),
        function(v) dbagDB.vendorGearQuality = v; ns.Refresh() end)
    y = Slider(p, L["Sell gear below item level"], x, y, 0, 60, 1,
        function(v) return v == 0 and L["Off"] or L["below %d"]:format(v) end, DB("vendorGearIlvl"),
        function(v) dbagDB.vendorGearIlvl = v; ns.Refresh() end)
    return y
end

-- Hunters only: arrows and bullets
local function IsHunter() return select(2, UnitClass("player")) == "HUNTER" end
-- classes that can use bows, guns and crossbows
local AMMO_CLASSES = { HUNTER = true, WARRIOR = true, ROGUE = true }
local function UsesAmmo() return AMMO_CLASSES[select(2, UnitClass("player"))] or false end

function Sections.Ammo(p, x, y)
    if not UsesAmmo() then return y end
    y = Heading(p, L["Ammo"], x, y)
    if IsHunter() then
        y = Slider(p, L["Low ammo warning"], x, y, 0, 1000, 50,
            function(v) return v == 0 and L["Off"] or L["below %d"]:format(v) end, DB("ammoWarn"), Set("ammoWarn"))
        Button(p, L["Test warning"], x, y + 4, 110, function() ns.TestAmmoWarning() end,
            L["Shows the low ammo warning now, with its sound, so you know what to look out for."])
        y = y - 34
    end
    y = Check(p, L["Buy ammo at vendors"], x, y, DB("ammoBuy"), function(v) dbagDB.ammoBuy = v; for _, r in ipairs(refreshers) do r() end end,
        L["Tops you up whenever you talk to a vendor who sells your ammo. Says in chat what it bought."])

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
            if dd then
                if dd.SetEnabled then dd:SetEnabled(dbagDB.ammoBuy) end
                dd:SetAlpha(dbagDB.ammoBuy and 1 or 0.45)
            end
        end
    end
    return y
end

function Sections.Camping(p, x, y)
    y = Heading(p, L["Camping"], x, y)
    y = Check(p, L["Close bags when placing a camp item"], x, y, DB("closeOnPlace"), Set("closeOnPlace"),
        L["Using a sleeping bag, campfire, tent or crafting station from dBag closes the window, so it isn't in the way while you place it. (While placing, the game sends clicks to the world, even over windows.)"])
    return y
end

-- Categories: show or hide, colour, name and order
function Sections.Categories(p, x, y)
    y = Heading(p, L["Categories"], x, y)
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
    -- Tooltip only (no hint line under it): the settings window has no room
    -- to spare below the category list.
    local w = wide
    wide = false
    y = Check(p, L["Hide empty sections"], x, y, DB("hideEmpty"), Set("hideEmpty"),
        L["To move an item into a hidden section, drop it on the section's name in the sidebar. With the sidebar off, empty sections appear while you hold an item."])
    wide = w
    Button(p, L["Reset categories"], x, y - 2, 150, function() StaticPopup_Show("DBAG_RESET_CATEGORIES") end,
        L["Puts every category's colour, name, order and visibility back to how dBag came."])
    Button(p, L["Reset manual sorting"], x + 156, y - 2, 170, function() StaticPopup_Show("DBAG_CLEAR_ASSIGN") end)
    return y - 38
end

function Sections.Troubleshooting(p, x, y)
    y = Heading(p, L["Troubleshooting"], x, y)
    y = Check(p, L["Debug messages in chat"], x, y, DB("debug"), function(v) dbagDB.debug = v end,
        L["Prints errors and what dBag is doing. Leave off for normal play."])
    y = Check(p, L["Show what's new after updates"], x, y, DB("showNotes"), function(v) dbagDB.showNotes = v end,
        L["After each update, a short note pops up once to say what's changed."])
    Button(p, L["Troubleshooting report"], x, y - 2, 160, function() ns.Diagnostics("report") end,
        L["A copyable report of your settings and recent errors, for bug reports."])
    Button(p, L["What's new"], x + 166, y - 2, 110, function() ns.ShowWhatsNew(true) end,
        L["See what changed in recent updates."])
    return y - 36
end

local function RefreshAll()
    for _, r in ipairs(refreshers) do r() end
    for _, pt in ipairs(painters) do pt(ns.Theme()) end
end

-- The window's pages, in the order listed down the left
local WINDOW_PAGES = {
    { name = L["Look"], sections = { "Look" } },
    { name = L["Window"], sections = { "Window" } },
    { name = L["Item icons"], sections = { "Icons" } },
    { name = L["Categories"], sections = { "Categories" } },
    { name = L["Shortcuts"], sections = { "Shortcuts" } },
    { name = L["Ammo"], sections = { "Ammo" }, ammoOnly = true },
    { name = L["Mail and bank"], sections = { "Characters" } },
    { name = L["Selling"], sections = { "Vendor" } },
    { name = L["Camping"], sections = { "Camping" } },
    { name = L["Help"], sections = { "Troubleshooting" } },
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

    local CONTENT_X = PAD + NAV_W + 22
    local pages, navButtons, current = {}, {}, nil
    local function ShowPage(i)
        current = i
        dbagDB.settingsPage = WINDOW_PAGES[i].sections[1] -- by name: page numbers differ between classes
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
            wide, COL_W = true, WIN_W - CONTENT_X - PAD
            skipHeading = true -- the first section's heading: the page title stands in for it
            local y = -40
            for _, section in ipairs(def.sections) do y = Sections[section](f, 0, y) - 10 end
            wide, skipHeading, COL_W = false, false, 290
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
    ns.DressWindow(panel, { title = L["dBag Settings"], edge = 4 })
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

StaticPopupDialogs["DBAG_CLEAR_ASSIGN"] = {
    text = L["Put every item you've dragged into a section back to automatic sorting?"],
    button1 = YES, button2 = NO,
    OnAccept = function() wipe(dbagDB.assign); wipe(ns.Marks()); ns.Refresh() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

function ns.ToggleSettings()
    if not panel then Build() end
    panel:SetShown(not panel:IsShown())
end

----------------------------------------------------------------------
-- Options > AddOns > dbag: the same settings on Blizzard's pages, with
-- sub-pages like other addons (Auctionator and the like)
----------------------------------------------------------------------
local PAGES = {
    { name = "dBag", left = { "Look" }, right = { "Characters", "Ammo" }, open = true },
    { name = L["Window and icons"], left = { "Window" }, right = { "Icons" } },
    { name = L["Selling, camping and shortcuts"], left = { "Vendor", "Camping" }, right = { "Shortcuts" } },
    { name = L["Categories"], left = { "Categories" } },
    { name = L["Troubleshooting"], left = { "Troubleshooting" } },
}

local function BuildPage(page)
    local canvas = CreateFrame("Frame")
    canvas:Hide()
    local built = false
    canvas:SetScript("OnShow", function(self)
        if not built then -- built the first time it's opened
            built = true
            local title = self:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
            title:SetPoint("TOPLEFT", 16, -16)
            title:SetText(page.name == "dBag" and L["dBag: look and characters"] or page.name)
            if page.open then
                local b = CreateFrame("Button", nil, self, "UIPanelButtonTemplate")
                b:SetSize(210, 24)
                b:SetPoint("TOPRIGHT", -16, -12)
                b:SetText(L["Open the dBag settings window"])
                b:SetScript("OnClick", function()
                    if SettingsPanel then HideUIPanel(SettingsPanel) end
                    ns.ToggleSettings()
                end)
            end
            wide, skipHeading, COL_W = false, false, 290
            for col, list in ipairs({ page.left or {}, page.right or {} }) do
                local x, y = 16 + (col - 1) * (COL_W + COL_GAP), -56
                for _, section in ipairs(list) do y = Sections[section](self, x, y) - 8 end
            end
        end
        RefreshAll()
    end)
    return canvas
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function()
    if not (Settings and Settings.RegisterCanvasLayoutCategory) then return end
    local ok, err = pcall(function()
        local main = Settings.RegisterCanvasLayoutCategory(BuildPage(PAGES[1]), "dBag")
        for i = 2, #PAGES do
            if Settings.RegisterCanvasLayoutSubcategory then
                Settings.RegisterCanvasLayoutSubcategory(main, BuildPage(PAGES[i]), PAGES[i].name)
            end
        end
        Settings.RegisterAddOnCategory(main)
    end)
    if not ok then ns.Log("ERROR", "Options page failed: %s", tostring(err)) end
end)
