-- What's New: one small window for the update notes of every addon that uses
-- dCore, as one list with a section for each (layout picked by Dave, 30 Dec
-- 2026). It opens once after an update, with only the addons that changed since
-- the player last looked, and never in a fight.
--
-- Each addon ships its own notes and hands them over as it loads, so new notes
-- never need a new dCore. An older dCore doesn't have this, so check first:
--   if dCore.AddNews then
--       dCore.AddNews({
--           name = "dBag", version = ns.VERSION,
--           notes = { { version = "1.7.0", date = "December 2026", notes = { "...", ... } }, ... }, -- any order
--           seen =    function() return the version whose notes were last seen, or nil end
--           saw =     function(version): save that. The addon keeps it, not dCore
--       and, if it wants them:
--           fresh =   function(): true on a brand-new install, which gets `welcome` in place of notes
--           welcome = { "...", ... }
--           wanted =  function(): false if the player had turned off notes in the addon's own setting,
--                     from before this window. Only asked until there's a choice here
--       })
--   end
-- seen, saw, fresh and wanted run a few seconds after login, not before.
--
--   dCore.ShowNews(name)  the last few releases of every addon, that one first
--   dCore.WantsNews()     does it open by itself after an update?
--   dCore.WantNews(on)    changes that, for every addon
--   dCore.OnWantNews(fn)  fn(on) runs whenever that choice changes, wherever it was
--                         changed, so an addon's own tick can stay in step. A dCore
--                         from before this doesn't have it, so check first

local ADDON = ...
local dCore = dCore

local W, PAD, GAP = 460, 24, 6     -- window width, edge padding, space between notes
local TOP, FOOT = 66, 58           -- the notes start and end this far in
local MAX_BODY = 340               -- taller than this and they scroll
local MIN_H, MIN_H_FULL = 200, 360 -- the big painted frames need room for their ornaments
local BODY_W = W - PAD * 2 - 20
local RECENT = 3                   -- releases of each addon, when it's opened by hand

-- dCore's own notes, newest first
dCore.NOTES = {
    {
        version = "0.6.0", date = "December 2026",
        notes = {
            "What's New: Update notes from the suite now come in one window, with a section for each addon.",
            "Feedback / Report an Issue: A new page in the settings window for any issues or feedback, no account or name needed.",
            "Settings tabs: New look on the Blizzard theme.",
        },
    },
    {
        version = "0.5.0", date = "December 2026",
        notes = {
            "First release: the shared look for dBag and other future addons.",
            "Themes: 20 painted themes for every class, race and faction, plus Blizzard's own look.",
            "One settings window: a tab for each addon you have, and one for the theme, frame design and font they all use.",
        },
    },
}

local sources, window = {}, nil

function dCore.AddNews(o) sources[#sources + 1] = o end

function dCore.WantsNews() return dCore.Saved().news ~= false end

-- One addon's mistake mustn't stop the others: the game still hears of it
local function Ask(fn, ...)
    if not fn then return nil end
    local ok, answer = pcall(fn, ...)
    if ok then return answer end
    if geterrorhandler then geterrorhandler()(answer) end
end

local listeners = {}
function dCore.OnWantNews(fn) listeners[#listeners + 1] = fn end
function dCore.WantNews(on)
    local was = dCore.WantsNews()
    on = on and true or false
    dCore.Saved().news = on
    if on == was then return end
    for _, fn in ipairs(listeners) do Ask(fn, on) end
end

-- Alphabetical, with dCore last and `first` (a name) first
local function InOrder(first)
    local out = {}
    for _, o in ipairs(sources) do out[#out + 1] = o end
    local function Rank(o) return o.name == first and 0 or o.name == ADDON and 2 or 1 end
    table.sort(out, function(a, b)
        local x, y = Rank(a), Rank(b)
        if x ~= y then return x < y end
        return a.name:lower() < b.name:lower()
    end)
    return out
end

-- An addon's notes for releases newer than `seen` (nil: all of them), up to the
-- version it's on, newest first
local function Releases(o, seen)
    local out = {}
    for _, entry in ipairs(o.notes or {}) do
        if dCore.AtLeast(o.version, entry.version) and not (seen and dCore.AtLeast(seen, entry.version)) then out[#out + 1] = entry end
    end
    table.sort(out, function(a, b) return a.version ~= b.version and dCore.AtLeast(a.version, b.version) end)
    return out
end

----------------------------------------------------------------------
-- The window
----------------------------------------------------------------------
local text = dCore.TextKit(function() return dCore.LookFont().id end)
local kit = dCore.Controls({
    width = BODY_W, labels = 0,
    text = function(parent, template) return text:Text(parent, template) end,
    heading = function(parent, size) return text:Heading(parent, size) end,
})

-- Writes the sections, reusing the lines from last time, and fits the window
local function Layout()
    local f, theme = window, dCore.LookTheme()
    local used, y = {}, 0
    for _, pool in pairs(f.pools) do for _, r in ipairs(pool) do r:Hide() end end
    local function Next(kind, make)
        local pool = f.pools[kind] or {}
        f.pools[kind], used[kind] = pool, (used[kind] or 0) + 1
        local r = pool[used[kind]]
        if not r then r = make(); pool[used[kind]] = r end
        r:ClearAllPoints()
        r:Show()
        return r
    end
    local function Put(words, template, colour, point, x, w)
        local fs = Next(template, function()
            if template == "heading" then return text:Heading(f.body, 16) end
            return text:Text(f.body, template)
        end)
        fs:SetWidth(w)
        fs:SetJustifyH(point == "TOPRIGHT" and "RIGHT" or "LEFT")
        fs:SetSpacing(2)
        fs:SetText(words)
        fs:SetTextColor(colour[1], colour[2], colour[3])
        fs:SetPoint(point, x, y)
        return fs:GetStringHeight()
    end
    for n, section in ipairs(f.sections) do
        if n > 1 then y = y - 10 end
        for i, entry in ipairs(section.entries) do
            local when = entry.version and "Version " .. entry.version
            if when and entry.date then when = when .. "  -  " .. entry.date end
            if i == 1 then
                if when then Put(when, "GameFontDisableSmall", theme.muted, "TOPRIGHT", 0, BODY_W * 0.6) end
                y = y - Put(section.title, "heading", theme.accent, "TOPLEFT", 0, BODY_W * (when and 0.4 or 1)) - 5
                local rule = Next("rule", function()
                    local t = f.body:CreateTexture(nil, "ARTWORK")
                    t:SetTexture("Interface\\Buttons\\WHITE8x8")
                    t:SetSize(BODY_W, 1)
                    return t
                end)
                rule:SetPoint("TOPLEFT", 0, y)
                rule:SetVertexColor(theme.trim[1], theme.trim[2], theme.trim[3], 0.35)
                y = y - 9
            else
                y = y - 6 -- an earlier release of the same addon
                y = y - Put(when, "GameFontDisableSmall", theme.muted, "TOPLEFT", 0, BODY_W) - 5
            end
            for _, note in ipairs(entry.notes) do
                Put("•", "GameFontHighlight", theme.accent, "TOPLEFT", 0, 12)
                y = y - Put(note, "GameFontHighlight", theme.text, "TOPLEFT", 12, BODY_W - 12) - GAP
            end
        end
    end
    local tall = math.max(1, math.ceil(-y))
    local full = f.dressed and theme.art and dCore.LookDesign() == "full"
    local shown = math.max(math.min(tall, MAX_BODY), (full and MIN_H_FULL or MIN_H) - TOP - FOOT)
    f.body:SetSize(BODY_W, tall)
    f.scroll:SetSize(BODY_W, shown)
    f:SetSize(W, TOP + shown + FOOT)
end

local function Build()
    local f = CreateFrame("Frame", "dCoreWhatsNew", UIParent)
    window = f
    f:Hide()
    f.pools, f.sections = {}, {}
    f:SetSize(W, MIN_H)
    f:SetPoint("CENTER", 0, 80)
    f:SetFrameStrata("FULLSCREEN_DIALOG") -- above the settings window it can be opened from
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    if UISpecialFrames then table.insert(UISpecialFrames, "dCoreWhatsNew") end -- Escape closes it

    f.scroll = dCore.ScrollArea(f)
    f.scroll:SetPoint("TOPLEFT", PAD, -TOP)
    f.scroll.bar:SetPoint("TOPLEFT", f.scroll, "TOPRIGHT", 12, 0)
    f.scroll.bar:SetPoint("BOTTOMLEFT", f.scroll, "BOTTOMRIGHT", 12, 0)
    f.body = CreateFrame("Frame", nil, f.scroll)
    f.body:SetSize(BODY_W, 1)
    f.scroll:SetScrollChild(f.body)
    kit:OnPaint(function(t) f.scroll.bar:Paint(t) end)

    f.done = kit:Button(f, { label = "Close", tip = "Close this window. You can open it again from an addon's settings.", width = 90,
        click = function() f:Hide() end })
    f.done:SetPoint("BOTTOMRIGHT", -PAD, 22)
    f.keep = kit:Tick(f, { get = dCore.WantsNews, set = dCore.WantNews, width = 170 })
    f.keep:SetPoint("BOTTOMLEFT", PAD, 24)
    kit:Words(f.keep, "GameFontHighlightSmall", "text", "Show after updates"):SetPoint("LEFT", 25, 0)
    dCore.OnWantNews(function() kit:Refresh() end)
    kit:Tip(f.keep, "Show after updates", "Untick to stop this window opening by itself after an update, for every addon in the suite.")

    f.Draw, f.dressed = dCore.DressWindow(f, { title = "What's New", paint = function(t)
        Layout()
        kit:Paint(t)
        kit:Refresh()
    end })
end

local function Open(sections)
    if not window then Build() end
    window.sections = sections
    Layout() -- its size first: the frame is drawn to fit
    window.scroll.bar:SetValue(0)
    window:Show()
    window.Draw()
    window:Raise()
end

function dCore.ShowNews(name)
    local sections = {}
    for _, o in ipairs(InOrder(name)) do
        local entries = Releases(o)
        for i = #entries, RECENT + 1, -1 do entries[i] = nil end
        if #entries > 0 then sections[#sections + 1] = { title = o.name, entries = entries } end
    end
    if #sections > 0 then Open(sections) end
end
function dCore.NewsWindow() return window end -- nil until it's first opened

dCore.OnShared(function()
    text:Apply()
    if window and window:IsShown() then
        Layout()
        if not window.dressed then window.Draw() end -- an addon's own frame draws itself again
    end
end)

----------------------------------------------------------------------
-- After login: what's changed since the player last looked. It's marked as
-- seen even when they don't want the window, so turning that on later doesn't
-- bring up old news.
----------------------------------------------------------------------
local function Check()
    local db, sections = dCore.Saved(), {}
    if db.news == nil then
        for _, o in ipairs(sources) do if Ask(o.wanted) == false then dCore.WantNews(false) end end
    end
    for _, o in ipairs(InOrder()) do
        local seen, entries, title = Ask(o.seen), {}, o.name
        if o.welcome and Ask(o.fresh) then
            entries, title = { { notes = o.welcome } }, "Welcome to " .. o.name
        elseif seen then
            entries = Releases(o, seen)
        end
        if #entries > 0 then sections[#sections + 1] = { title = title, entries = entries, welcome = entries[1].notes == o.welcome } end
        if seen ~= o.version then Ask(o.saw, o.version) end
    end
    if not dCore.WantsNews() then -- a welcome isn't an update
        for i = #sections, 1, -1 do if not sections[i].welcome then table.remove(sections, i) end end
    end
    if #sections > 0 then Open(sections) end
end

local before -- did dCore have saved settings before this login? 0.5.0 didn't note what had been seen
dCore.AddNews({
    name = ADDON, version = dCore.VERSION, notes = dCore.NOTES,
    seen = function() return dCore.Saved().newsSeen or before and "0.5.0" or nil end,
    saw = function(version) dCore.Saved().newsSeen = version end,
})

local watcher = CreateFrame("Frame")
watcher:RegisterEvent("ADDON_LOADED")
watcher:RegisterEvent("PLAYER_LOGIN")
watcher:SetScript("OnEvent", function(self, event, name)
    if event == "ADDON_LOADED" then
        if name ~= ADDON then return end
        self:UnregisterEvent("ADDON_LOADED")
        before = type(dCoreDB) == "table"
    elseif event == "PLAYER_LOGIN" then
        -- a moment later, clear of other addons' start-up messages
        C_Timer.After(4, function()
            if InCombatLockdown() then self:RegisterEvent("PLAYER_REGEN_ENABLED") else Check() end
        end)
    else
        self:UnregisterEvent("PLAYER_REGEN_ENABLED")
        Check()
    end
end)
