-- The settings window all of Dave's addons share (layout picked by Dave, 28 Dec
-- 2026: tabs along the top). The first tab is the look they all use, then
-- there's a tab for each addon that's installed, then Feedback (Feedback.lua). With only one installed there
-- are no tabs: "Theme and font" is the first page of that addon's list, and Feedback the last.
--
-- An addon adds itself as it loads:
--   dCore.AddSettings({
--       name = "dBag", version = "1.6.0",
--       pages = { { id =, name =, tip =, build = function(page, y) end }, ... }  -- or a function giving them
--       height =     how much room its tallest page needs
--       paint =      function(theme): colour its controls (dCore.Controls' kit:Paint)
--       refresh =    function(): re-read its settings (kit:Refresh)
--   and, if it wants them:
--       shown, hidden = functions, when its tab (or the look's) comes and goes
--       place =      function(window): where the window opens, and its scale. Once it's been
--                    dragged it opens where it was left
--       foot =       { label =, tip =, click = }: a button under its list of pages
--       call =       function(fn, ...): runs its functions, to catch errors
--       dress =      function(window, opts): draws the window's frame. For an addon
--                    with frames of its own (dBag's Full design); see Dress below
--   })
-- Pages are dCore.SETTINGS_WIDTH wide, and start at the y they're given.
--
--   dCore.OpenSettings(name, pageId)   dCore.ToggleSettings(name)   dCore.CloseSettings()
--   dCore.SettingsPage()  the tab and page on show, or nil if it's closed
--   dCore.SettingsAddons()  what each addon handed to AddSettings
--   dCore.ResetSettingsPlace()  forgets where the window was dragged to

local dCore = dCore
local WHITE = "Interface\\Buttons\\WHITE8x8"
local W, PAD, NAV_W, GAP = 660, 22, 140, 22
local PAGE_W = W - 2 * PAD - NAV_W - GAP
local LOOK = "look" -- the shared page, and its tab
local LOOK_NAME = "Theme and font"
local FEED = "feedback" -- the page in Feedback.lua: the last tab, or the last in the list with one addon
local FEED_NAME, FEED_H = "Feedback / Report an Issue", 408
dCore.SETTINGS_WIDTH = PAGE_W

local addons, window = {}, nil
function dCore.AddSettings(o) addons[#addons + 1] = o end
function dCore.SettingsAddons() return addons end

local text = dCore.TextKit(function() return dCore.LookFont().id end)
local kit = dCore.Controls({
    width = PAGE_W, labels = 170,
    text = function(parent, template) return text:Text(parent, template) end,
    heading = function(parent, size) return text:Heading(parent, size) end,
})

local function Run(o, fn, ...)
    if not fn then return end
    if o.call then return o.call(fn, ...) end
    return fn(...)
end
local function Addon(name)
    for _, o in ipairs(addons) do if o.name == name then return o end end
end

----------------------------------------------------------------------
-- The look's page
----------------------------------------------------------------------
local function Themes()
    local out = {}
    for _, group in ipairs({ "Standard", "Factions", "Classes", "Races" }) do
        local members = {}
        for _, t in ipairs(dCore.THEMES) do if t.group == group then members[#members + 1] = t end end
        table.sort(members, function(a, b) return a.name < b.name end)
        if group ~= "Standard" and #members > 0 then out[#out + 1] = { header = group } end
        for _, t in ipairs(members) do out[#out + 1] = { value = t.id, text = t.name } end
    end
    return out
end

local function Fonts()
    local out, group = {}, nil
    for _, f in ipairs(dCore.FONTS) do
        if f.group and f.group ~= group then group = f.group; out[#out + 1] = { header = group } end
        out[#out + 1] = { value = f.id, text = f.name, font = f }
    end
    return out
end

-- Draws a line of the Font list in the font it names. A pair such as
-- "Philosopher + Fira Sans" shows each name in its own font. Returns the width
-- and height the line needs; if anything's missing, it stays as the game drew it.
local samples = {}
local function Sample(path, name, size)
    if not (path and CreateFont) then return nil end
    if samples[path] == nil then
        local f = CreateFont("dCoreFontSample" .. name)
        f:CopyFontObject(GameFontHighlight)
        samples[path] = f:SetFont(path, size, "") ~= false and f or false
    end
    return samples[path] or nil
end
local function ShowInFont(line, option)
    local font, fs = option.font, line.fontString
    if not (font and fs) then return end
    local size = 13 + (font.grow or 0)
    local head, body = Sample(font.head, font.id .. "Head", size), Sample(font.body, font.id .. "Body", size)
    if not head then return end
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

local function LookPage(page, y)
    y = kit:Dropdown(page, 0, y, {
        label = "Theme", hint = #addons > 1 and "This character, in every addon" or "This character only",
        tip = "Colours and artwork: Blizzard's own look, or a painted one for a class, race or faction. Each character keeps its own.",
        options = Themes, get = function() return dCore.LookTheme().id end, set = function(id) dCore.PickLook({ theme = id }) end,
    })
    local full = false -- dCore only has the slim frame: the full one comes with an addon
    for _, o in ipairs(addons) do full = full or o.dress ~= nil end
    if full then
        local function Plain() return dCore.LookTheme().art == nil end
        y = kit:Dropdown(page, 0, y, {
            label = "Frame design", hint = function() return Plain() and "Not used by the Blizzard theme" or "All your characters" end,
            tip = "Full is the big painted frame. Minimalist is a slim border with the crest and title in a header strip.",
            options = { { value = "full", text = "Full" }, { value = "mini", text = "Minimalist" } },
            get = dCore.LookDesign, set = function(id) dCore.PickLook({ design = id }) end, off = Plain,
        })
    end
    return kit:Dropdown(page, 0, y, {
        label = "Font", hint = "All your characters",
        tip = "The lettering, each shown in its own style. Game font follows the game, or an addon that changes its fonts. The first name is for headings, the second for everything else.",
        options = Fonts, get = function() return dCore.LookFont().id end, set = function(id) dCore.PickLook({ font = id }) end, line = ShowInFont,
    })
end

----------------------------------------------------------------------
-- The window's frame. An addon's own dress(window, opts) does the same job:
--   opts.title          the words for the title
--   opts.size(row, top) (only for a window with tabs) call first: row is the middle of the tabs' line and top is
--                       where the pages start, both down from the window's top
--   opts.paint(theme)   call last, every time it's drawn
-- It draws the title and a close button too, and again when the look changes.
-- Returns a function that draws it now.
----------------------------------------------------------------------
-- The row and top under the slim frame's header strip, and under a plain title
local ROW, TOP, PLAIN_ROW, PLAIN_TOP = 62, 86, 58, 82

local function Dress(f, opts)
    local back = f:CreateTexture(nil, "BACKGROUND", nil, -8)
    back:SetAllPoints()
    local plain, slim = dCore.Panel(f, 1, false), dCore.SlimFrame(f)
    local title = text:Heading(f, 20)
    title:SetText(opts.title)
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetSize(24, 24)
    close:SetPoint("CENTER", f, "TOPRIGHT", -26, -25)
    close:SetFrameLevel(f:GetFrameLevel() + 20)
    close:SetScript("OnClick", function() f:Hide() end)
    kit:Tip(close, "Close")
    local face = dCore.ButtonFace(close, "Close")
    f.close = close
    return function()
        local theme = dCore.LookTheme()
        if opts.size and theme.art then opts.size(ROW, TOP) elseif opts.size then opts.size(PLAIN_ROW, PLAIN_TOP) end
        plain:Paint(theme)
        local painted = slim:Paint(theme)
        plain:SetShown(not painted)
        back:SetShown(painted)
        if painted then dCore.Back(back, theme, f:GetWidth(), f:GetHeight(), 1) end
        local c = painted and dCore.StripInk(theme) or theme.text
        title:SetTextColor(c[1], c[2], c[3])
        title:ClearAllPoints()
        title:SetPoint("LEFT", f, "TOPLEFT", painted and dCore.SLIM.titleX or PAD, -25)
        face:Paint(theme)
        opts.paint(theme)
    end
end

-- Draws a window's frame with whichever addon has its own, or the one above.
-- Returns the function that draws it now, and true if an addon's own is used
-- (which draws itself again when the look changes).
function dCore.DressWindow(f, opts)
    local dress, own = Dress, false
    for _, o in ipairs(addons) do if o.dress then dress, own = o.dress, true end end
    return dress(f, opts), own
end

----------------------------------------------------------------------
-- The window
----------------------------------------------------------------------
local function PagesOf(o)
    if type(o.pages) == "function" then o.pages = o.pages() end
    return o.pages
end

local function FeedPage(page, y)
    local width = #addons > 1 and W - 2 * PAD or PAGE_W
    page:SetWidth(width)
    return dCore.FeedbackPage(page, y, kit, width)
end

local function NewPage(tab, id, name, build, call)
    local page = CreateFrame("Frame", nil, window)
    page:SetSize(PAGE_W, window.area)
    page.tab, page.id = tab, id
    local head = text:Heading(page, 18)
    head:SetPoint("TOPLEFT")
    head:SetText(name)
    local line = page:CreateTexture(nil, "ARTWORK")
    line:SetTexture(WHITE)
    line:SetSize(PAGE_W, 1)
    line:SetPoint("TOPLEFT", 0, -26)
    kit:OnPaint(function(t)
        head:SetTextColor(t.trim[1], t.trim[2], t.trim[3])
        line:SetVertexColor(t.trim[1], t.trim[2], t.trim[3], 0.35)
    end)
    page.bottom = call and call(build, page, -40) or not call and build(page, -40) or nil -- for the tests: how far down it goes
    return page
end

local Show
local function NavButton(nav, i, tab, def)
    local b = CreateFrame("Button", nil, nav)
    b:SetSize(NAV_W - 2, 26)
    b:SetPoint("TOPLEFT", 1, -6 - (i - 1) * 28)
    b.id = def.id
    local label = text:Text(b, "GameFontHighlight")
    label:SetPoint("LEFT", 14, 0)
    label:SetText(def.name)
    local fill = b:CreateTexture(nil, "BACKGROUND")
    fill:SetTexture(WHITE)
    fill:SetAllPoints()
    local bar = b:CreateTexture(nil, "ARTWORK")
    bar:SetTexture(WHITE)
    bar:SetPoint("TOPLEFT")
    bar:SetPoint("BOTTOMLEFT")
    bar:SetWidth(3)
    local shine = b:CreateTexture(nil, "HIGHLIGHT")
    shine:SetTexture(WHITE)
    shine:SetAllPoints()
    shine:SetVertexColor(1, 1, 1, 0.06)
    b:SetScript("OnClick", function() Show(tab, def.id) end)
    if def.tip then kit:Tip(b, def.name, def.tip) end
    function b.Paint(t)
        local on = window.page and window.page.id == def.id
        fill:SetShown(on)
        bar:SetShown(on)
        fill:SetVertexColor(t.accent[1], t.accent[2], t.accent[3], 0.18)
        bar:SetVertexColor(t.accent[1], t.accent[2], t.accent[3], 1)
        local c = on and { 1, 1, 1 } or t.muted
        label:SetTextColor(c[1], c[2], c[3])
    end
    kit:OnPaint(b.Paint)
    return b
end

-- An addon's list of pages, down the left
local function NewNav(o)
    local nav = CreateFrame("Frame", nil, window)
    nav:SetSize(NAV_W, window.area)
    kit:Edged(nav, 0.25, 0.35)
    nav.buttons = {}
    local list = {}
    if #addons == 1 then list[1] = { id = LOOK, name = LOOK_NAME, tip = "How everything looks." } end
    for _, def in ipairs(PagesOf(o)) do list[#list + 1] = def end
    if #addons == 1 and dCore.FeedbackPage then list[#list + 1] = { id = FEED, name = "Feedback", tip = "Report a bug, or tell us your idea." } end
    for i, def in ipairs(list) do nav.buttons[def.id] = NavButton(nav, i, o.name, def) end
    kit:Words(nav, "GameFontHighlightSmall", "muted", "v" .. (o.version or "")):SetPoint("BOTTOMLEFT", 10, 8)
    if o.foot then
        nav.foot = kit:Button(nav, { label = o.foot.label, tip = o.foot.tip, width = NAV_W - 20,
            click = function() Run(o, o.foot.click) end })
        nav.foot:SetPoint("BOTTOM", 0, 32)
    end
    return nav
end

local function Paint(theme)
    kit:Paint(theme)
    if window.tabs then window.tabs:Paint(theme) end
    kit:Refresh()
    local o = window.page and Addon(window.tab)
    if o and window.page.id ~= LOOK and window.page.id ~= FEED then
        Run(o, o.paint, theme)
        Run(o, o.refresh)
    end
end

-- Puts everything under the frame's top, which each design and theme leaves in
-- a different place
local function Size(row, top)
    local f = window
    f:SetSize(W, top + f.area + PAD)
    f.line:ClearAllPoints()
    f.line:SetPoint("LEFT", f, "TOPLEFT", PAD + (f.tabs and 0 or 2), -row)
    f.top = top
    for _, nav in pairs(f.navs) do nav:ClearAllPoints(); nav:SetPoint("TOPLEFT", PAD, -top) end
    for _, page in pairs(f.pages) do
        page:ClearAllPoints()
        page:SetPoint("TOPLEFT", (page.tab == LOOK or page.tab == FEED) and PAD or PAD + NAV_W + GAP, -top)
    end
end

-- Tells each addon when its settings, or the look they share, come and go
local function Watch(tab)
    for _, o in ipairs(addons) do
        local on = tab ~= nil and (tab == o.name or tab == LOOK)
        if on ~= (window.on[o.name] or false) then
            window.on[o.name] = on
            Run(o, on and o.shown or o.hidden)
        end
    end
end

function Show(tab, id)
    local f, o = window, Addon(tab)
    if not o then
        tab = tab == FEED and dCore.FeedbackPage and FEED or LOOK
        id = tab
    end
    if o then
        local saved = dCore.Saved()
        if type(saved.pages) ~= "table" then saved.pages = {} end
        local want, found = id or saved.pages[tab], nil
        for _, def in ipairs(PagesOf(o)) do if def.id == want then found = def end end
        if #addons == 1 and (want == LOOK or want == FEED and dCore.FeedbackPage) then id = want
        else found = found or o.pages[1]; id = found.id end
        saved.pages[tab] = id
        if not f.navs[tab] then f.navs[tab] = NewNav(o) end
        if id ~= LOOK and id ~= FEED and not f.pages[tab .. id] then
            f.pages[tab .. id] = NewPage(tab, id, found.name, found.build, o.call)
        end
    end
    if id == LOOK and not f.pages[LOOK] then f.pages[LOOK] = NewPage(tab, LOOK, LOOK_NAME, LookPage) end
    if id == FEED and not f.pages[FEED] then f.pages[FEED] = NewPage(tab, FEED, FEED_NAME, FeedPage) end
    f.tab, f.page = tab, f.pages[(id == LOOK or id == FEED) and id or tab .. id]
    for name, nav in pairs(f.navs) do nav:SetShown(name == tab) end
    for _, page in pairs(f.pages) do page:SetShown(page == f.page) end
    if f.tabs then f.tabs:SetChosen(tab) end
    f.Draw()
    if f:IsShown() then Watch(tab) end
end

local function Build()
    local f = CreateFrame("Frame", "dCoreSettings", UIParent)
    window = f
    f:Hide()
    f.area, f.navs, f.pages, f.on = dCore.FeedbackPage and FEED_H or 0, {}, {}, {}
    for _, o in ipairs(addons) do f.area = math.max(f.area, o.height or 0) end
    f:SetSize(W, TOP + f.area + PAD)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, rel, x, y = self:GetPoint(1)
        dCore.Saved().point = { point = point, rel = rel, x = math.floor(x + 0.5), y = math.floor(y + 0.5) }
    end)
    if UISpecialFrames then table.insert(UISpecialFrames, "dCoreSettings") end -- Escape closes it

    if #addons > 1 then
        local choices = { { id = LOOK, text = LOOK_NAME } }
        for _, o in ipairs(addons) do choices[#choices + 1] = { id = o.name, text = o.name } end
        if dCore.FeedbackPage then choices[#choices + 1] = { id = FEED, text = FEED_NAME } end
        f.tabs = dCore.Choices(f, { choices = choices, pick = function(id) Show(id) end, width = 104, tabs = W - 2 * PAD,
            text = function(parent, template) return text:Text(parent, template) end })
        f.line = f.tabs
    else
        f.line = kit:Words(f, "GameFontHighlightSmall", "accent", "Changes apply straight away")
    end

    f.Draw, f.dressed = dCore.DressWindow(f, { title = #addons > 1 and "Settings" or addons[1].name .. " Settings", size = Size, paint = Paint })
    f:SetScript("OnHide", function() Watch(nil) end)
end

local function GoodPoint(p)
    return type(p) == "table" and type(p.point) == "string" and type(p.rel) == "string" and type(p.x) == "number" and type(p.y) == "number"
end

local function Place(o)
    local p = dCore.Saved().point
    window:SetScale(1)
    window:ClearAllPoints()
    window:SetPoint("CENTER")
    if o and o.place then Run(o, o.place, window) end
    if GoodPoint(p) then
        window:ClearAllPoints()
        window:SetPoint(p.point, UIParent, p.rel, p.x, p.y)
    end
end

function dCore.OpenSettings(name, id)
    if #addons == 0 then return end
    if not window then Build() end
    local o = #addons == 1 and addons[1] or Addon(name)
    local open = window:IsShown()
    if name == FEED then id = FEED end
    Show(o and o.name or name == FEED and FEED or LOOK, id)
    if open then return end
    Place(o)
    window:Show()
    Watch(window.tab)
end

function dCore.OpenFeedback() dCore.OpenSettings(FEED) end

function dCore.ResetSettingsPlace()
    dCore.Saved().point = nil
    if window and window:IsShown() then Place(Addon(window.tab)) end
end

function dCore.CloseSettings()
    if window then window:Hide() end
end

-- Closes it if this addon's settings are up; else goes to them
function dCore.ToggleSettings(name)
    local tab = dCore.SettingsPage()
    if tab and (tab == name or tab == LOOK) then return dCore.CloseSettings() end
    dCore.OpenSettings(name)
end

function dCore.SettingsPage()
    if window and window:IsShown() then return window.tab, window.page.id end
end
function dCore.SettingsWindow() return window end -- nil until it's first opened

dCore.OnShared(function()
    text:Apply()
    -- an addon's own frame draws itself again, once that addon has the new look
    if window and window:IsShown() and not window.dressed then window.Draw() end
end)
