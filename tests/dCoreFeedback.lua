-- The Help page in the shared settings window (HelpPage, at the end), one for
-- every addon (order and wording picked by Dave, 30 Dec 2026). It shows the
-- address of the web form and a report to paste into it. An addon can't open a
-- browser, or copy for the player: Select highlights the words, and they press Ctrl+C.
--
-- The report always has each addon's version. An addon can add a part of its own:
--   dCore.AddReport({
--       name = "dBag", version = "1.7.0",
--       lines = function() return { "Settings: ...", ... } end  -- or one string
--   })
-- Leave character names out of it. This character's own is taken out here, but
-- not those of alts or other players.
--
--   dCore.OpenFeedback()   opens the page
--   dCore.Report()         the report's words

local dCore = dCore
local ADDRESS = "forever-addons-feedback.netlify.app"
local MOST = 20000 -- letters in a report, so one addon can't flood it
local parts = {}

function dCore.AddReport(o) parts[#parts + 1] = o end

-- Takes out this character's name, whole words only when it's plain letters
local function Nameless(s)
    for _, name in ipairs({ UnitName("player") }) do
        if type(name) == "string" and #name > 1 then
            local find = name:gsub("%p", "%%%0")
            if name:match("^%w+$") then find = "%f[%w]" .. find .. "%f[%W]" end
            s = s:gsub(find, "<me>")
        end
    end
    return s
end
-- The game reads | as the start of a colour or a link
local function Plain(s)
    s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1")
    return (s:gsub("|", "||"))
end

-- dCore and each addon that uses it, with its version: { "dCore 0.6.0", "dBag 1.7.0", ... }
local function Versions()
    local versions, seen = { "dCore " .. dCore.VERSION }, { dCore = true }
    for _, list in ipairs({ dCore.SettingsAddons(), parts }) do
        for _, o in ipairs(list) do
            if not seen[o.name] then
                seen[o.name] = true
                versions[#versions + 1] = o.name .. " " .. tostring(o.version or "?")
            end
        end
    end
    return versions
end

function dCore.Report()
    local out = {}
    out[1] = table.concat(Versions(), ", ")
    local game, build, _, interface = GetBuildInfo()
    out[2] = ("Game %s (%s), interface %s, %s. Level %s %s"):format(tostring(game), tostring(build), tostring(interface),
        GetLocale(), tostring(UnitLevel("player")), tostring((UnitClass("player"))))
    out[3] = ("Theme %s, font %s, %s frame"):format(dCore.LookTheme().id, dCore.LookFont().id, dCore.LookDesign())
    for _, o in ipairs(parts) do
        out[#out + 1] = ""
        out[#out + 1] = "-- " .. o.name
        local ok, lines = pcall(o.lines) -- a broken addon is just when a report is needed
        if not ok then lines = "This part couldn't be made: " .. tostring(lines) end
        if type(lines) == "table" then
            for _, line in ipairs(lines) do out[#out + 1] = tostring(line) end
        else
            out[#out + 1] = tostring(lines)
        end
    end
    local all = Nameless(table.concat(out, "\n"))
    if #all > MOST then all = all:sub(1, MOST) .. "\n(cut short)" end
    return Plain(all)
end

-- A box of words to copy, not to type in: any change is put back
local function CopyBox(parent, many)
    local box = CreateFrame("EditBox", nil, parent)
    box:SetMultiLine(many)
    box:SetAutoFocus(false)
    box:SetFontObject(many and "GameFontHighlightSmall" or "GameFontHighlight")
    box:SetScript("OnTextChanged", function(self, typed)
        if typed then self:SetText(self.words); self:HighlightText() end
    end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    function box:Fill(words) self.words = words; self:SetText(words); self:SetCursorPosition(0) end
    return box
end

-- Called by Settings.lua, which owns the window. width: 572 beside no list, 454 beside one.
-- less: how much shorter the report's box is, so the page fits without scrolling
function dCore.FeedbackPage(page, y, kit, width, less)
    less = less or 0
    local function Say(words, x, down, template, colour)
        local fs = kit:Words(page, template, colour, words)
        fs:SetPoint("TOPLEFT", x, y - down)
        fs:SetWidth(width - x)
        return fs
    end
    local function Step(words, down) return Say(words, 0, down, "GameFontNormal", "accent") end
    -- a hint under a step, which changes while its words are selected
    local function Copying(box, hint, usual, now)
        box:SetScript("OnEditFocusLost", function(self) self:HighlightText(0, 0); hint:SetText(usual) end)
        return function()
            box:SetFocus()
            box:HighlightText()
            hint:SetText(now)
        end
    end

    Say("Found a bug, or got an idea? Tell us about any of the addons in three steps.", 0, 0, "GameFontHighlight", "text")

    Step("1.  Open the feedback page", 32)
    local HOW, HINT = "Click Select, press Ctrl+C, then paste it into your web browser.", "Skip this for an idea. Click Select all, then press Ctrl+C."
    local how = Say(HOW, 18, 50, "GameFontHighlightSmall", "muted")
    local link = CreateFrame("Frame", nil, page)
    link:SetSize(330, 24)
    link:SetPoint("TOPLEFT", 18, y - 70)
    kit:Edged(link, 0.45, 0.5)
    local address = CopyBox(link, false)
    address:SetPoint("TOPLEFT", 10, 0)
    address:SetPoint("BOTTOMRIGHT", -10, 0)
    address:Fill(ADDRESS)
    page.copyLink = kit:Button(page, { label = "Select", width = 90, tip = "Selects the address, ready for Ctrl+C.",
        click = Copying(address, how, HOW, "Now press Ctrl+C, then paste it into your web browser.") })
    page.copyLink:SetPoint("LEFT", link, "RIGHT", 10, 0)

    Step("2.  Copy your report", 110)
    local hint = Say(HINT, 18, 128, "GameFontHighlightSmall", "muted")
    local frame = CreateFrame("Frame", nil, page)
    frame:SetSize(width - 18, 150 - less)
    frame:SetPoint("TOPLEFT", 18, y - 148)
    kit:Edged(frame, 0.45, 0.5)
    local scroll = dCore.ScrollArea(frame)
    scroll:SetPoint("TOPLEFT", 10, -8)
    scroll:SetPoint("BOTTOMRIGHT", -20, 8)
    scroll.bar:SetPoint("TOPRIGHT", -5, -5)
    scroll.bar:SetPoint("BOTTOMRIGHT", -5, 5)
    kit:OnPaint(function(t) scroll.bar:Paint(t) end)
    local report = CopyBox(scroll, true)
    report:SetWidth(width - 48)
    scroll:SetScrollChild(report)
    local function Fresh() report:Fill(dCore.Report()) end
    local Select = Copying(report, hint, HINT, "Now press Ctrl+C.")
    page.copyReport = kit:Button(page, { label = "Select all", width = 100, tip = "Selects the whole report, ready for Ctrl+C.",
        click = function() Fresh(); Select() end })
    page.copyReport:SetPoint("TOPLEFT", 18, y - 306 + less)
    Say("It has versions, settings and recent errors. It leaves out character names.", 130, 312 - less, "GameFontHighlightSmall", "muted")

    Step("3.  Paste the report and say what happened", 346 - less)
    page:SetScript("OnShow", Fresh) -- each visit has the latest errors
    Fresh()
    page.address, page.report, page.how, page.hint = address, report, how, hint -- for the tests
    return y - 360 + less
end

----------------------------------------------------------------------
-- The Help page (picture OK'd by Dave, 31 Dec 2026): the last tab, in place of
-- Feedback / Report an Issue, so what belongs to no one addon has one home.
-- Three boxes: What's New, Feedback / Report an Issue, and Versions. It fits
-- without scrolling, so only the first line of the report shows; Select all
-- still takes the whole of it (Dave: "one line is fine, no one will actually
-- read it"). Called by Settings.lua. width: 572 beside no list, 454 beside one.
----------------------------------------------------------------------
local FIELD_H, PRESS_W = 24, 84
function dCore.HelpPage(page, y, kit, width)
    local narrow = width < 500 -- beside the list there's no room for hints
    local box

    if dCore.ShowNews then
        box = kit:Box(page, 0, y, { title = "What's New", width = width })
        page.news = box:Button({ label = "Update notes", hint = not narrow and "The last few updates of every addon in the suite." or nil,
            button = "Open What's New", tip = "See what changed in recent updates.", click = function() dCore.ShowNews() end })
        page.keep = box:Check({ label = "Show after updates", hint = not narrow and "Opens by itself once after an update, never in a fight." or nil,
            tip = "Untick to stop What's New opening by itself after an update, for every addon in the suite.",
            get = dCore.WantsNews, set = dCore.WantNews })
        if dCore.OnWantNews then dCore.OnWantNews(function() kit:Refresh() end) end -- ticked somewhere else
        y = box:Done()
    end

    -- A row with words to copy and the button that selects them. The hint, where
    -- there's one, changes while they're selected.
    local wide = narrow and 216 or 236
    local function CopyRow(r, many, press, tip, now, fresh)
        local row = box:Row(r, wide + 8 + PRESS_W)
        local words
        local b = kit:Button(row, { label = press, width = PRESS_W, tip = tip, click = function()
            if fresh then fresh() end
            words:SetFocus()
            words:HighlightText()
            if row.hint then row.hint:SetText(now) end
        end })
        b:SetPoint("RIGHT", -11, 0)
        local frame = CreateFrame("Frame", nil, row)
        frame:SetSize(wide, FIELD_H)
        frame:SetPoint("RIGHT", b, "LEFT", -8, 0)
        kit:Edged(frame, 0.45, 0.5)
        if many then -- every line is there to copy, and one shows
            local view = CreateFrame("ScrollFrame", nil, frame)
            view:SetPoint("TOPLEFT", 8, -6)
            view:SetPoint("BOTTOMRIGHT", -8, 6)
            words = CopyBox(view, true)
            words:SetWidth(2000) -- a line never wraps onto the next, which wouldn't show
            view:SetScrollChild(words)
            words:SetScript("OnCursorChanged", function() view:SetVerticalScroll(0); view:SetHorizontalScroll(0) end)
        else
            words = CopyBox(frame, false)
            words:SetFontObject("GameFontHighlightSmall")
            words:SetPoint("TOPLEFT", 8, 0)
            words:SetPoint("BOTTOMRIGHT", -8, 0)
        end
        words:SetScript("OnEditFocusLost", function(self)
            self:HighlightText(0, 0)
            if row.hint then row.hint:SetText(r.hint) end
        end)
        return words, b, row
    end

    box = kit:Box(page, 0, y, { title = "Feedback / Report an Issue", width = width })
    page.address, page.copyLink, page.linkRow = CopyRow(
        { label = narrow and "1.  Web page" or "1.  Open the feedback page", hint = not narrow and "Select, press Ctrl+C, paste in your browser." or nil },
        false, "Select", "Selects the address, ready for Ctrl+C. Then paste it into your web browser.", "Now press Ctrl+C, then paste it in your browser.")
    page.address:Fill(ADDRESS)
    local function Fresh() page.report:Fill(dCore.Report()) end
    page.report, page.copyReport, page.reportRow = CopyRow(
        { label = narrow and "2.  Report" or "2.  Copy your report and paste it there", hint = not narrow and "Skip this for an idea. No character names." or nil },
        true, "Select all", "Selects the whole report, ready for Ctrl+C: versions, settings and recent errors. It leaves out character names.",
        "Now press Ctrl+C, then paste it on the page.", Fresh)
    if narrow then box:Row({ label = "3.  Paste the report and say what happened" }) end
    page.how, page.hint = page.linkRow.hint, page.reportRow.hint
    y = box:Done()

    box = kit:Box(page, 0, y, { title = "Versions", width = width })
    page.versions = box:Row({ label = function() return table.concat(Versions(), ",   ") end }).label
    y = box:Done()

    page:SetScript("OnShow", function() Fresh(); kit:Refresh() end) -- each visit has the latest errors
    Fresh()
    return y + 10
end
