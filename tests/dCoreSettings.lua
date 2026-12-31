-- The settings window all of Dave's addons share (layout picked by Dave, 28 Dec
-- 2026: tabs along the top). The first tab is the look they all use, then
-- there's a tab for each addon that's installed, then Feedback (Feedback.lua). With only one installed there
-- are no tabs: "Theme and font" is the first page of that addon's list, and Feedback the last.
--
-- Since Dave's pick of 30 Dec 2026 the tabs are joined to the page below, which
-- is one size for every page and scrolls when a page is longer, and there's a
-- footer with the addon's version and "Reset this page".
--
-- An addon adds itself as it loads:
--   dCore.AddSettings({
--       name = "dBag", version = "1.6.0",
--       pages = { { id =, name =, tip =, build = function(page, y) end }, ... }  -- or a function giving them
--                    build returns the y its page ends at, so the window knows whether to scroll.
--                    reset = function() end (optional) puts that page's settings back: the
--                    footer then has "Reset this page", which asks first and then calls it.
--                    An older dCore ignores it
--       height =     how much room its tallest page needs (used for a page whose build returns nothing)
--       paint =      function(theme): colour its controls (dCore.Controls' kit:Paint)
--       refresh =    function(): re-read its settings (kit:Refresh)
--   and, if it wants them:
--       shown, hidden = functions, when its tab (or the look's) comes and goes
--       place =      function(window): where the window opens, and its scale. Once it's been
--                    dragged it opens where it was left, at full size, and this isn't called
--       foot =       { label =, tip =, click = }: a button under its list of pages
--       call =       function(fn, ...): runs its functions, to catch errors
--       dress =      function(window, opts): draws the window's frame. For an addon
--                    with frames of its own (dBag's Full design); see Dress below
--   })
-- Pages are dCore.SETTINGS_WIDTH wide, and start at the y they're given.
--
--   dCore.Ask({ text =, detail =, yes =, no =, go = function() end })  asks a yes or no
--       question in a small box in the theme, and calls go on yes. For any addon
--
--   dCore.OpenSettings(name, pageId)   dCore.ToggleSettings(name)   dCore.CloseSettings()
--   dCore.SettingsPage()  the tab and page on show, or nil if it's closed
--   dCore.SettingsAddons()  what each addon handed to AddSettings
--   dCore.ResetSettingsPlace()  forgets where the window was dragged to

local dCore = dCore
local WHITE = "Interface\\Buttons\\WHITE8x8"
local W, PAD, NAV_W = 660, 22, 126
local PAGE_W = 454 -- what released addons build their pages for
-- The sheet the pages are on: what shows of a page, the space round it, and the
-- footer under it. A wide page has no list beside it
local VIEW, SHEET_PAD, FOOT_H, END = 356, 8, 36, 12
local SHEET_W, SHEET_H = W - 2 * PAD, VIEW + 2 * SHEET_PAD
local WIDE_X, WIDE_W, BAR_IN = 14, 572, 10
local LOOK = "look" -- the shared page, and its tab
local LOOK_NAME = "Theme and font"
local FEED = "feedback" -- the page in Feedback.lua: the last tab, or the last in the list with one addon
local FEED_NAME = "Help" -- "Feedback / Report an Issue" until the Help page (31 Dec 2026); its id stays "feedback"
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
    local box = kit:Box(page, 0, y, { title = "Look", width = page:GetWidth() })
    box:Dropdown({ wide = 230,
        label = "Theme", hint = #addons > 1 and "This character, in every addon in the suite" or "This character only",
        tip = "Colours and artwork: Blizzard's own look, or a painted one for a class, race or faction. Each character keeps its own.",
        options = Themes, get = function() return dCore.LookTheme().id end, set = function(id) dCore.PickLook({ theme = id }) end,
    })
    local full = false -- dCore only has the slim frame: the full one comes with an addon
    for _, o in ipairs(addons) do full = full or o.dress ~= nil end
    if full then
        local function Plain() return dCore.LookTheme().art == nil end
        box:Dropdown({ wide = 230,
            label = "Frame design", hint = function() return Plain() and "Not used by the Blizzard theme" or "All your characters" end,
            tip = "Full is the big painted frame. Minimalist is a slim border with the crest and title in a header strip.",
            options = { { value = "full", text = "Full" }, { value = "mini", text = "Minimalist" } },
            get = dCore.LookDesign, set = function(id) dCore.PickLook({ design = id }) end, off = Plain,
        })
    end
    box:Dropdown({ wide = 230,
        label = "Font", hint = "All your characters",
        tip = "The lettering, each shown in its own style. Game font follows the game, or an addon that changes its fonts. The first name is for headings, the second for everything else.",
        options = Fonts, get = function() return dCore.LookFont().id end, set = function(id) dCore.PickLook({ font = id }) end, line = ShowInFont,
    })
    return (box:Done())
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
    local close, face = dCore.CloseButton(f) -- drawn by dCore: the game's own may have no picture
    close:SetPoint("CENTER", f, "TOPRIGHT", -26, -25)
    close:SetFrameLevel(f:GetFrameLevel() + 20)
    kit:Tip(close, "Close")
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
-- A yes or no question, in a small box in the theme. One at a time: a new
-- question takes the place of the last. Escape or No closes it.
--   dCore.Ask({ text = the question, detail = a quieter line under it (optional),
--               yes = "Reset", no = "Cancel" (those are the usual words),
--               go = function() end, call = function(fn, ...) to catch errors (optional) })
-- Returns the box.
----------------------------------------------------------------------
local ASK_W = 380
local askKit = dCore.Controls({
    width = ASK_W, labels = 0,
    text = function(parent, template) return text:Text(parent, template) end,
    heading = function(parent, size) return text:Heading(parent, size) end,
})
local ask
local function BuildAsk()
    local f = CreateFrame("Frame", "dCoreAsk", UIParent)
    ask = f
    f:Hide()
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true) -- so a click doesn't land on what's behind
    -- Escape closes it. The game closes every window in that list at once, so
    -- while the question's up, dCore's other windows are taken off the list:
    -- Escape then only cancels the question. They go back a moment after it
    -- closes, once the game has finished going through the list.
    if UISpecialFrames then
        table.insert(UISpecialFrames, "dCoreAsk")
        local OURS = { dCoreSettings = true, dCoreWhatsNew = true }
        f:SetScript("OnShow", function()
            f.held = f.held or {}
            for i = #UISpecialFrames, 1, -1 do
                if OURS[UISpecialFrames[i]] then table.insert(f.held, 1, table.remove(UISpecialFrames, i)) end
            end
        end)
        f:SetScript("OnHide", function()
            local function Back()
                if f:IsShown() then return end -- asked again already
                local held = f.held or {}
                f.held = nil
                for _, name in ipairs(held) do
                    local there = false
                    for _, other in ipairs(UISpecialFrames) do there = there or other == name end
                    if not there then table.insert(UISpecialFrames, name) end
                end
            end
            if C_Timer and C_Timer.After then C_Timer.After(0, Back) else Back() end
        end)
    end
    f.panel = dCore.Panel(f, 1, true) -- solid: what's behind mustn't show through
    f.text = askKit:Words(f, "GameFontHighlight", "text")
    f.text:SetPoint("TOP", 0, -20)
    f.text:SetWidth(ASK_W - 48)
    f.text:SetJustifyH("CENTER")
    f.detail = askKit:Words(f, "GameFontHighlightSmall", "muted")
    f.detail:SetPoint("TOP", f.text, "BOTTOM", 0, -6)
    f.detail:SetWidth(ASK_W - 48)
    f.detail:SetJustifyH("CENTER")
    f.yes = askKit:Button(f, { label = "Reset", width = 100, click = function()
        local o = f.asked
        f:Hide()
        if o.call then o.call(o.go) else o.go() end
    end })
    f.no = askKit:Button(f, { label = "Cancel", width = 100, click = function() f:Hide() end })
    f.yes:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -6, 16)
    f.no:SetPoint("BOTTOMLEFT", f, "BOTTOM", 6, 16)
end
local function PaintAsk()
    local theme = dCore.LookTheme()
    ask.panel:Paint(theme)
    askKit:Paint(theme)
end
function dCore.Ask(o)
    if not ask then BuildAsk() end
    local f = ask
    f.asked = o
    f.text:SetText(o.text)
    f.detail:SetText(o.detail or "")
    f.yes:SetText(o.yes or "Yes")
    f.no:SetText(o.no or "Cancel")
    local tall = math.ceil(f.text:GetStringHeight() or 14) + (o.detail and math.ceil(f.detail:GetStringHeight() or 12) + 6 or 0)
    f:SetSize(ASK_W, 20 + tall + 18 + 24 + 16)
    f:ClearAllPoints()
    if window and window:IsShown() then f:SetPoint("CENTER", window, "CENTER") else f:SetPoint("CENTER", UIParent, "CENTER", 0, 80) end
    PaintAsk()
    f:Show()
    f:Raise()
    return f
end

----------------------------------------------------------------------
-- The window
----------------------------------------------------------------------
local function PagesOf(o)
    if type(o.pages) == "function" then o.pages = o.pages() end
    return o.pages
end

local function FeedPage(page, y)
    if dCore.HelpPage then return dCore.HelpPage(page, y, kit, page:GetWidth()) end
    return dCore.FeedbackPage(page, y, kit, page:GetWidth(), 44)
end

-- How far down a page really goes, where the game can say: an addon's page may
-- put things below the y its build returned
local function Measure(page)
    local top = page.GetTop and page:GetTop()
    if type(top) ~= "number" then return end
    local low = top - page.tall
    local function Reach(...)
        for i = 1, select("#", ...) do
            local part = select(i, ...)
            local bottom = part.IsShown and part:IsShown() and part.GetBottom and part:GetBottom()
            if type(bottom) == "number" and bottom < low then low = bottom end
        end
    end
    Reach(page:GetChildren())
    Reach(page:GetRegions())
    local need = math.ceil(top - low) + 8
    if need > page.tall + 1 and need < 3000 then
        page.tall = need
        page:SetHeight(math.max(VIEW, need))
    end
end

-- A page, on the sheet, in a scroll area of its own. wide: there's no list beside it
local function NewPage(tab, id, def, o, wide)
    local w = wide and WIDE_W or PAGE_W
    local holder = CreateFrame("Frame", nil, window.sheet)
    holder:SetAllPoints()
    local scroll = dCore.ScrollArea(holder)
    scroll:SetPoint("TOPLEFT", wide and WIDE_X or NAV_W + 11, -SHEET_PAD)
    scroll:SetSize(w, VIEW)
    scroll.bar:SetPoint("TOPRIGHT", holder, "TOPRIGHT", -BAR_IN, -SHEET_PAD - 2)
    scroll.bar:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", -BAR_IN, SHEET_PAD + 2)
    kit:OnPaint(function(t) scroll.bar:Paint(t) end)
    local page = CreateFrame("Frame", nil, scroll)
    page:SetSize(w, VIEW)
    scroll:SetScrollChild(page)
    page.tab, page.id, page.holder, page.scroll, page.reset, page.name = tab, id, holder, scroll, def.reset, def.name
    local head = text:Heading(page, 18)
    head:SetPoint("TOPLEFT")
    head:SetText(def.name)
    local line = page:CreateTexture(nil, "ARTWORK")
    line:SetTexture(WHITE)
    line:SetSize(w, 1)
    line:SetPoint("TOPLEFT", 0, -26)
    kit:OnPaint(function(t)
        head:SetTextColor(t.trim[1], t.trim[2], t.trim[3])
        line:SetVertexColor(t.trim[1], t.trim[2], t.trim[3], 0.35)
    end)
    local call = o and o.call
    page.bottom = call and call(def.build, page, -40) or not call and def.build(page, -40) or nil -- how far down it goes
    page.tall = type(page.bottom) == "number" and 8 - page.bottom or o and o.height or VIEW
    page:SetHeight(math.max(VIEW, page.tall))
    return page
end

local Show
local function NavButton(nav, i, tab, def)
    local b = CreateFrame("Button", nil, nav)
    b:SetSize(NAV_W - 1, 26)
    b:SetPoint("TOPLEFT", 0, -6 - (i - 1) * 28)
    b.id = def.id
    local label = text:Text(b, "GameFontHighlight")
    label:SetPoint("LEFT", 12, 0)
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
    local nav = CreateFrame("Frame", nil, window.sheet)
    nav:SetSize(NAV_W, SHEET_H - 2)
    nav:SetPoint("TOPLEFT", 1, -1)
    local edge = nav:CreateTexture(nil, "BORDER") -- between the list and the page
    edge:SetTexture(WHITE)
    edge:SetWidth(1)
    edge:SetPoint("TOPRIGHT")
    edge:SetPoint("BOTTOMRIGHT")
    kit:OnPaint(function(t) edge:SetVertexColor(t.trim[1], t.trim[2], t.trim[3], 0.35) end)
    nav.buttons = {}
    local list = {}
    if #addons == 1 then list[1] = { id = LOOK, name = LOOK_NAME, tip = "How everything looks." } end
    for _, def in ipairs(PagesOf(o)) do list[#list + 1] = def end
    if #addons == 1 and dCore.FeedbackPage then list[#list + 1] = { id = FEED, name = "Help", tip = "Update notes, reporting a bug or an idea, and your versions." } end
    for i, def in ipairs(list) do nav.buttons[def.id] = NavButton(nav, i, o.name, def) end
    if o.foot then
        nav.foot = kit:Button(nav, { label = o.foot.label, tip = o.foot.tip, width = NAV_W - 16,
            click = function() Run(o, o.foot.click) end })
        nav.foot:SetPoint("BOTTOM", 0, 10)
    end
    return nav
end

-- The footer: the version of whatever's on show, and Reset if the page has one
local function Foot()
    local f = window
    local o = f.page and Addon(f.tab)
    f.version:SetText(o and (o.name .. " " .. tostring(o.version or "")) or "dCore " .. dCore.VERSION)
    local reset = f.page and f.page.reset ~= nil
    f.reset:SetShown(reset)
    f.version:ClearAllPoints()
    if reset then f.version:SetPoint("RIGHT", f.reset, "LEFT", -12, 0) else f.version:SetPoint("RIGHT") end
end

local function Paint(theme)
    kit:Paint(theme)
    if window.tabs then window.tabs:Paint(theme) end
    local f, c = window, theme.trim
    f.sheet.back:SetVertexColor(0, 0, 0, theme.art and 0.3 or 0)
    for i, e in ipairs(f.sheet.edges) do
        e:SetVertexColor(c[1], c[2], c[3], theme.art and 0.9 or 0.45)
        if i == 1 then e:SetShown(f.tabs == nil) end -- the tabs stand on a line of their own
    end
    Foot()
    kit:Refresh()
    local o = window.page and Addon(window.tab)
    if o and window.page.id ~= LOOK and window.page.id ~= FEED then
        Run(o, o.paint, theme)
        Run(o, o.refresh)
    end
end

-- Puts everything under the frame's top, which each design and theme leaves in
-- a different place. row: the middle of the tabs' line; top: where the first
-- clear line across the window is
local function Size(row, top)
    local f = window
    local sheetTop = f.tabs and row + 15 or top - 14
    f:SetSize(W, sheetTop + SHEET_H + FOOT_H + END)
    if f.tabs then
        f.tabs:ClearAllPoints()
        f.tabs:SetPoint("LEFT", f, "TOPLEFT", PAD, -row)
    end
    f.top = top
    f.sheet:ClearAllPoints()
    f.sheet:SetPoint("TOPLEFT", PAD, -sheetTop)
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
            f.pages[tab .. id] = NewPage(tab, id, found, o)
        end
    end
    local wide = #addons > 1 -- no list beside the look or Feedback
    if id == LOOK and not f.pages[LOOK] then f.pages[LOOK] = NewPage(tab, LOOK, { name = LOOK_NAME, build = LookPage }, nil, wide) end
    if id == FEED and not f.pages[FEED] then f.pages[FEED] = NewPage(tab, FEED, { name = FEED_NAME, build = FeedPage }, nil, wide) end
    f.tab, f.page = tab, f.pages[(id == LOOK or id == FEED) and id or tab .. id]
    if f.ask then f.ask:Hide() end
    for name, nav in pairs(f.navs) do nav:SetShown(name == tab) end
    for _, page in pairs(f.pages) do
        page.holder:SetShown(page == f.page)
        page:SetShown(page == f.page)
    end
    if f.tabs then f.tabs:SetChosen(tab) end
    local shown = f.page
    if C_Timer and C_Timer.After then C_Timer.After(0, function() Measure(shown) end) end -- once it's laid out
    f.Draw()
    if f:IsShown() then Watch(tab) end
end

local function Build()
    local f = CreateFrame("Frame", "dCoreSettings", UIParent)
    window = f
    f:Hide()
    f.area, f.navs, f.pages, f.on = VIEW, {}, {}, {}
    f:SetSize(W, TOP + SHEET_H + FOOT_H + END)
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
        local scale = self:GetScale() or 1 -- saved as it is at full size, which is how it opens from now on
        dCore.Saved().point = { point = point, rel = rel, x = math.floor(x * scale + 0.5), y = math.floor(y * scale + 0.5) }
    end)
    if UISpecialFrames then table.insert(UISpecialFrames, "dCoreSettings") end -- Escape closes it

    if #addons > 1 then
        local choices = { { id = LOOK, text = LOOK_NAME } }
        for _, o in ipairs(addons) do choices[#choices + 1] = { id = o.name, text = o.name } end
        if dCore.FeedbackPage then choices[#choices + 1] = { id = FEED, text = FEED_NAME } end
        f.tabs = dCore.Choices(f, { choices = choices, pick = function(id) Show(id) end, width = 104, tabs = SHEET_W, sheet = true,
            text = function(parent, template) return text:Text(parent, template) end })
    end

    -- the sheet the pages are on: the chosen tab is joined to its top
    local sheet = CreateFrame("Frame", nil, f)
    sheet:SetSize(SHEET_W, SHEET_H)
    sheet.back = sheet:CreateTexture(nil, "BACKGROUND")
    sheet.back:SetTexture(WHITE)
    sheet.back:SetAllPoints()
    sheet.edges = {}
    for i, p in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local e = sheet:CreateTexture(nil, "BORDER")
        e:SetTexture(WHITE)
        e:SetPoint(p[1])
        e:SetPoint(p[2])
        if i <= 2 then e:SetHeight(1) else e:SetWidth(1) end
        sheet.edges[i] = e
    end
    f.sheet = sheet

    local foot = CreateFrame("Frame", nil, f)
    foot:SetSize(SHEET_W, FOOT_H)
    foot:SetPoint("TOPLEFT", sheet, "BOTTOMLEFT")
    foot:SetFrameLevel(f:GetFrameLevel() + 10)
    kit:Words(foot, "GameFontHighlightSmall", "muted", "Changes apply straight away"):SetPoint("LEFT")
    f.version = kit:Words(foot, "GameFontHighlightSmall", "muted")
    f.reset = kit:Button(foot, { label = "Reset this page", tip = "Puts the settings on this page back to how they came. It asks first.",
        click = function()
            local page, o = f.page, Addon(f.tab)
            if not (page and page.reset) then return end
            f.ask = dCore.Ask({
                text = ("Put everything on %s's %s page back to how it came?"):format(o and o.name or "dCore", page.name),
                detail = "Nothing on any other page changes.", yes = "Reset",
                go = function()
                    Run(o or {}, page.reset)
                    if window:IsShown() then window.Draw() end
                end,
            })
        end })
    f.reset:SetPoint("RIGHT")
    f.foot = foot

    f.Draw, f.dressed = dCore.DressWindow(f, { title = #addons > 1 and "Settings" or addons[1].name .. " Settings", size = Size, paint = Paint })
    f:SetScript("OnHide", function()
        if f.ask then f.ask:Hide() end
        Watch(nil)
    end)
end

local function GoodPoint(p)
    return type(p) == "table" and type(p.point) == "string" and type(p.rel) == "string" and type(p.x) == "number" and type(p.y) == "number"
end

local function Place(o)
    local p = dCore.Saved().point
    window:SetScale(1)
    window:ClearAllPoints()
    window:SetPoint("CENTER")
    -- Once it's been dragged it's the player's: the same place and the same size
    -- whichever addon opens it. An addon's `place` may make it smaller to fit
    -- beside something of its own, so it isn't asked then.
    if GoodPoint(p) then
        window:ClearAllPoints()
        window:SetPoint(p.point, UIParent, p.rel, p.x, p.y)
    elseif o and o.place then
        Run(o, o.place, window)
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

-- Closes it if this addon's settings are up; else goes to them. From the look's
-- tab or Help it goes to them too: those aren't this addon's. (With one addon
-- installed they're pages in its own list, so its button closes the window.)
function dCore.ToggleSettings(name)
    local tab = dCore.SettingsPage()
    if tab and (tab == name or #addons == 1) then return dCore.CloseSettings() end
    dCore.OpenSettings(name)
end

function dCore.SettingsPage()
    if window and window:IsShown() then return window.tab, window.page.id end
end
function dCore.SettingsWindow() return window end -- nil until it's first opened

dCore.OnShared(function()
    text:Apply()
    if ask and ask:IsShown() then PaintAsk() end
    -- an addon's own frame draws itself again, once that addon has the new look
    if window and window:IsShown() and not window.dressed then window.Draw() end
end)
