-- The Feedback / Report an Issue page in the shared settings window, one for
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

function dCore.Report()
    local out, versions, seen = {}, { "dCore " .. dCore.VERSION }, { dCore = true }
    for _, list in ipairs({ dCore.SettingsAddons(), parts }) do
        for _, o in ipairs(list) do
            if not seen[o.name] then
                seen[o.name] = true
                versions[#versions + 1] = o.name .. " " .. tostring(o.version or "?")
            end
        end
    end
    out[1] = table.concat(versions, ", ")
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

-- Called by Settings.lua, which owns the window. width: 616 beside no list, 454 beside one
function dCore.FeedbackPage(page, y, kit, width)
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
    frame:SetSize(width - 18, 150)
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
    page.copyReport:SetPoint("TOPLEFT", 18, y - 306)
    Say("It has versions, settings and recent errors. It leaves out character names.", 130, 312, "GameFontHighlightSmall", "muted")

    Step("3.  Paste the report and say what happened", 346)
    page:SetScript("OnShow", Fresh) -- each visit has the latest errors
    Fresh()
    page.address, page.report, page.how, page.hint = address, report, how, hint -- for the tests
    return y - 360
end
