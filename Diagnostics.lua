-- dbag troubleshooting: /dbag report, /dbag debug, /dbag perf,
-- a one-time warning when another bag addon is running, and logging
-- of blocked actions that name dbag.

local ADDON, ns = ...
local L, Log, TAG = ns.L, ns.Log, ns.TAG

local OTHER_BAG_ADDONS = { "EllesmereUIBags", "Baganator", "Bagnon", "AdiBags", "BetterBags", "ArkInventory", "ForeverBags" }

local function IsLoaded(name)
    return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(name)
end

local function MemoryKB()
    local ok, kb = pcall(function()
        UpdateAddOnMemoryUsage()
        return GetAddOnMemoryUsage(ADDON)
    end)
    return ok and kb or nil
end

----------------------------------------------------------------------
-- Report text
----------------------------------------------------------------------
local function BuildReport()
    local out = {}
    local function add(fmt, ...) out[#out + 1] = select("#", ...) > 0 and fmt:format(...) or fmt end
    local version, build, _, toc = GetBuildInfo()
    local st = ns.stats

    add("dbag %s (settings schema %d)", ns.VERSION, dbagDB and dbagDB.schema or 0)
    add("Game %s build %s, interface %s, locale %s", version, build, tostring(toc), GetLocale())
    add("Character: level %d %s", UnitLevel("player"), select(2, UnitClass("player")))
    add("")
    add("-- Other addons")
    local others = {}
    for _, name in ipairs(OTHER_BAG_ADDONS) do if IsLoaded(name) then others[#others + 1] = name end end
    add("Other bag addons running: %s", #others > 0 and table.concat(others, ", ") or "none")
    add("")
    add("-- Performance")
    local kb = MemoryKB()
    add("Memory: %s", kb and ("%.0f KB"):format(kb) or "unknown")
    add("Redraws: %d (from %d requests)", st.refreshes, st.requests)
    add("Redraw time: last %.2f ms, average %.2f ms, slowest %.2f ms",
        st.lastMs, st.refreshes > 0 and st.totalMs / st.refreshes or 0, st.maxMs)
    add("Item buttons: %d, cached items: %d", ns.ButtonCount(), ns.CacheSize())
    add("")
    add("-- Settings")
    local keys = {}
    for k, v in pairs(dbagDB) do if type(v) ~= "table" then keys[#keys + 1] = k end end
    table.sort(keys)
    for _, k in ipairs(keys) do add("%s = %s", k, tostring(dbagDB[k])) end
    local assigned = 0
    for _ in pairs(dbagDB.assign) do assigned = assigned + 1 end
    local locked, chars = 0, 0
    for _ in pairs(dbagDB.lockedSlots or {}) do locked = locked + 1 end
    for _ in pairs(dbagInventory or {}) do chars = chars + 1 end
    add("Locked slots: %d   Characters recorded: %d   Showing: %s   Mail to: %s", locked, chars,
        ns.Source and ns.Source() or "?", (dbagDB.mailTo ~= "" and dbagDB.mailTo) or "-")
    add("")
    add("-- Log (%d errors this session)", ns.errorCount)
    local lines = ns.GetLog()
    if #lines == 0 then add("(empty)") end
    for i = math.max(1, #lines - 40), #lines do add(lines[i]) end
    return table.concat(out, "\n")
end

----------------------------------------------------------------------
-- Report window: a read-only text box you can select and copy
----------------------------------------------------------------------
local reportFrame

local function ShowReport()
    if not reportFrame then
        local C = ns.Theme()
        local f = CreateFrame("Frame", "dbagReportFrame", UIParent, "BackdropTemplate")
        f:SetSize(560, 460)
        f:SetPoint("CENTER")
        f:SetFrameStrata("FULLSCREEN_DIALOG") -- above the settings window it's opened from
        f:SetToplevel(true)
        f:SetMovable(true)
        f:EnableMouse(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 2 })
        f:SetBackdropColor(C.panel[1], C.panel[2], C.panel[3], 0.98)
        f:SetBackdropBorderColor(unpack(C.trim))
        table.insert(UISpecialFrames, "dbagReportFrame")

        local title = f:CreateFontString(nil, "OVERLAY")
        title:SetFont(ns.HEADING_FONT, 20, "")
        title:SetTextColor(unpack(C.text))
        title:SetPoint("TOPLEFT", 18, -16)
        title:SetText(L["dbag Troubleshooting Report"])
        local hint = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        hint:SetTextColor(unpack(C.accent))
        hint:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
        hint:SetText(L["Click the text, press Ctrl+A then Ctrl+C to copy it"])
        local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", -4, -4)
        close:SetScript("OnClick", function() f:Hide() end)

        local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 18, -60)
        scroll:SetPoint("BOTTOMRIGHT", -36, 46)
        local box = CreateFrame("EditBox", nil, scroll)
        box:SetMultiLine(true)
        box:SetAutoFocus(false)
        box:SetFontObject(ChatFontNormal)
        box:SetWidth(500)
        box:SetScript("OnEscapePressed", function() f:Hide() end)
        box:SetScript("OnTextChanged", function(self, user) if user then self:SetText(f.text) end end) -- read-only
        scroll:SetScrollChild(box)
        f.box = box

        local refresh = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        refresh:SetSize(110, 22)
        refresh:SetPoint("BOTTOMLEFT", 18, 14)
        refresh:SetText(L["Refresh"])
        refresh:SetScript("OnClick", function() f.text = BuildReport(); box:SetText(f.text) end)
        reportFrame = f
    end
    reportFrame.text = BuildReport()
    reportFrame.box:SetText(reportFrame.text)
    reportFrame:Show()
    reportFrame:Raise()
    reportFrame.box:SetFocus()
    reportFrame.box:HighlightText()
end

----------------------------------------------------------------------
-- Feedback: WoW can't open web pages, so this builds a link to a
-- ready-filled GitHub issue for the player to copy into their browser
----------------------------------------------------------------------
local ISSUES = "https://github.com/thegingerviber/dbag/issues/new"
local feedbackFrame

-- The short version of the report that goes into every link
local function Summary()
    local version, build = GetBuildInfo()
    local others = {}
    for _, name in ipairs(OTHER_BAG_ADDONS) do if IsLoaded(name) then others[#others + 1] = name end end
    local out = {
        "**Details** (added by dbag)",
        ("- dbag %s · game %s (%s) · %s"):format(ns.VERSION, version, build, GetLocale()),
        ("- %s, level %d · theme %s · view %s"):format(select(2, UnitClass("player")), UnitLevel("player"),
            tostring(dbagDB.theme), tostring(dbagDB.view)),
        ("- Other bag addons: %s"):format(#others > 0 and table.concat(others, ", ") or "none"),
    }
    local lines = ns.GetLog()
    if ns.errorCount > 0 and #lines > 0 then
        out[#out + 1] = ""
        out[#out + 1] = ("**Recent log** (%d errors this session)"):format(ns.errorCount)
        out[#out + 1] = "```"
        for i = #lines, math.max(1, #lines - 15), -1 do out[#out + 1] = lines[i] end -- newest first
        out[#out + 1] = "```"
    end
    return table.concat(out, "\n")
end

local function ShowFeedback(kind)
    if not feedbackFrame then
        local C = ns.Theme()
        local f = CreateFrame("Frame", "dbagFeedbackFrame", UIParent, "BackdropTemplate")
        f:SetSize(560, 440)
        f:SetPoint("CENTER")
        f:SetFrameStrata("FULLSCREEN_DIALOG")
        f:SetToplevel(true)
        f:SetMovable(true)
        f:EnableMouse(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 2 })
        f:SetBackdropColor(C.panel[1], C.panel[2], C.panel[3], 0.98)
        f:SetBackdropBorderColor(unpack(C.trim))
        table.insert(UISpecialFrames, "dbagFeedbackFrame")

        local title = f:CreateFontString(nil, "OVERLAY")
        title:SetFont(ns.HEADING_FONT, 20, "")
        title:SetTextColor(unpack(C.text))
        title:SetPoint("TOPLEFT", 18, -16)
        f.heading = title
        local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", -4, -4)
        close:SetScript("OnClick", function() f:Hide() end)

        local function Label(text, y)
            local l = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            l:SetTextColor(unpack(C.accent))
            l:SetPoint("TOPLEFT", 18, y)
            l:SetText(text)
            return l
        end
        local function Box(multi)
            local b = CreateFrame("EditBox", nil, f, "BackdropTemplate")
            b:SetAutoFocus(false)
            b:SetFontObject(ChatFontNormal)
            b:SetTextInsets(6, 6, 4, 4)
            b:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
            b:SetBackdropColor(0, 0, 0, 0.5)
            b:SetBackdropBorderColor(C.trim[1], C.trim[2], C.trim[3], 0.6)
            b:SetMultiLine(multi)
            b:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
            return b
        end

        -- bug or idea
        f.kinds = {}
        for i, k in ipairs({ { "bug", L["Report a bug"] }, { "idea", L["Suggest an idea"] } }) do
            local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
            b:SetSize(150, 22)
            b:SetPoint("TOPLEFT", 18 + (i - 1) * 158, -48)
            b:SetText(k[2])
            b:SetScript("OnClick", function() f:SetKind(k[1]) end)
            f.kinds[k[1]] = b
        end

        Label(L["Title"], -82)
        f.titleBox = Box(false)
        f.titleBox:SetPoint("TOPLEFT", 18, -100)
        f.titleBox:SetSize(524, 26)
        f.titleBox:SetMaxLetters(120)

        f.textLabel = Label("", -136)
        f.textBox = Box(true)
        f.textBox:SetPoint("TOPLEFT", 18, -154)
        f.textBox:SetSize(524, 130)
        f.textBox:SetMaxLetters(1500)
        -- the whole box takes the click, not just the line of text
        local catcher = CreateFrame("Button", nil, f)
        catcher:SetAllPoints(f.textBox)
        catcher:SetFrameLevel(f.textBox:GetFrameLevel() - 1)
        catcher:SetScript("OnClick", function() f.textBox:SetFocus() end)
        f.titleBox:SetScript("OnTabPressed", function() f.textBox:SetFocus() end)

        Label(L["Your link"], -296)
        local hint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        hint:SetPoint("TOPLEFT", 18, -314)
        hint:SetWidth(524)
        hint:SetJustifyH("LEFT")
        hint:SetText(L["Click the link, press Ctrl+C, then paste it into your web browser. It opens a GitHub page with all this filled in, plus your dbag version and any recent errors. Sign in to GitHub (free) and press Create."])
        f.linkBox = Box(false)
        f.linkBox:SetPoint("TOPLEFT", 18, -362)
        f.linkBox:SetSize(524, 26)
        f.linkBox:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
        f.linkBox:SetScript("OnMouseUp", function(self) self:HighlightText() end)
        f.linkBox:SetScript("OnTextChanged", function(self, user) if user then self:SetText(f.link or "") ; self:HighlightText() end end)

        local note = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        note:SetPoint("TOPLEFT", 18, -396)
        note:SetWidth(524)
        note:SetJustifyH("LEFT")
        note:SetText(L["Nothing is sent from the game: the link only works when you open it yourself."])

        function f:Update()
            local t = self.titleBox:GetText()
            if t == "" then t = self.kind == "bug" and L["Bug report"] or L["Idea"] end
            local said = self.textBox:GetText()
            if said == "" then said = self.kind == "bug" and L["(describe what happened)"] or L["(describe your idea)"] end
            local body = (self.kind == "bug" and "**What happened**\n" or "**The idea**\n") .. said .. "\n\n" .. Summary()
            self.link = ns.Logic.IssueURL(ISSUES, self.kind == "bug" and "bug" or "enhancement", t, body)
            self.linkBox:SetText(self.link)
            self.linkBox:SetCursorPosition(0)
        end
        function f:SetKind(k)
            self.kind = k
            self.heading:SetText(k == "bug" and L["Report a bug"] or L["Suggest an idea"])
            self.textLabel:SetText(k == "bug" and L["What happened? What did you expect?"] or L["What would you like dbag to do?"])
            for id, b in pairs(self.kinds) do b:SetEnabled(id ~= k) end
            self:Update()
        end
        f.titleBox:SetScript("OnTextChanged", function() f:Update() end)
        f.textBox:SetScript("OnTextChanged", function() f:Update() end)
        feedbackFrame = f
    end
    feedbackFrame:SetKind(kind == "idea" and "idea" or "bug")
    feedbackFrame:Show()
    feedbackFrame:Raise()
    feedbackFrame.titleBox:SetFocus()
end
ns.ShowFeedback = ShowFeedback

function ns.Diagnostics(cmd)
    if cmd == "debug" then
        dbagDB.debug = not dbagDB.debug
        print(TAG .. (dbagDB.debug and L["debug messages on. Errors and events will print in chat."] or L["debug messages off."]))
    elseif cmd == "perf" then
        local st, kb = ns.stats, MemoryKB()
        print(TAG .. L["memory %s · %d redraws from %d requests · last %.2f ms · slowest %.2f ms"]:format(
            kb and ("%.0f KB"):format(kb) or "?", st.refreshes, st.requests, st.lastMs, st.maxMs))
    elseif cmd == "bug" or cmd == "idea" then
        ShowFeedback(cmd)
    else
        ShowReport()
    end
end

----------------------------------------------------------------------
-- Login checks, and blocked actions that name dbag
----------------------------------------------------------------------
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("ADDON_ACTION_BLOCKED")
f:RegisterEvent("ADDON_ACTION_FORBIDDEN")
f:SetScript("OnEvent", function(_, event, addon, func)
    if event == "PLAYER_LOGIN" then
        for _, name in ipairs(OTHER_BAG_ADDONS) do
            if IsLoaded(name) then
                print(TAG .. L["%s is also running and will fight dbag over your bags. Turn one of them off in the AddOns list."]:format(name))
                Log("WARN", "other bag addon loaded: %s", name)
            end
        end
    elseif addon == ADDON then
        Log("ERROR", "%s: %s", event, tostring(func))
    end
end)
