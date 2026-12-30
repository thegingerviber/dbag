-- dbag troubleshooting: /dbag report, /dbag debug, /dbag perf,
-- a one-time warning when another bag addon is running, and logging
-- of blocked actions that name dbag.

local ADDON, ns = ...
if ns.off then return end -- dCore is too old: see Init.lua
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
-- Report text. With a dCore that has a Feedback page, dBag's part goes in the
-- report there. An older one has no such page, so dBag shows its own window.
-- Players post these in public, so no character names.
----------------------------------------------------------------------
-- Every name dBag knows, and what the report says instead
local function Names()
    local names = {}
    local function Add(name, put) if type(name) == "string" and name ~= "" then names[name] = put end end
    local function Both(first, last, put)
        Add(first, put); Add(last, put)
        if first and last then Add(first .. " " .. last, put) end
    end
    for _, rec in pairs(dbagInventory or {}) do
        if type(rec) == "table" then Both(rec.name, rec.surname, "<alt>") end
    end
    for name in pairs(dbagDB.mailRecent or {}) do Add(name, "<alt>") end
    Add(dbagDB.mailTo, "<alt>")
    local first, last = UnitName("player")
    Both(first, last, "<me>")
    return names
end

-- Not listed with the settings: an alt's name, and the look, which is dCore's now
local NOT_LISTED = { mailTo = true, theme = true, font = true, frameDesign = true }

local function ReportLines()
    local out = {}
    local function add(fmt, ...) out[#out + 1] = select("#", ...) > 0 and fmt:format(...) or fmt end
    local st = ns.stats
    local others = {}
    for _, name in ipairs(OTHER_BAG_ADDONS) do if IsLoaded(name) then others[#others + 1] = name end end
    add("Other bag addons running: %s", #others > 0 and table.concat(others, ", ") or "none")
    local kb = MemoryKB()
    add("Memory: %s", kb and ("%.0f KB"):format(kb) or "unknown")
    add("Redraws: %d (from %d requests)", st.refreshes, st.requests)
    add("Redraw time: last %.2f ms, average %.2f ms, slowest %.2f ms",
        st.lastMs, st.refreshes > 0 and st.totalMs / st.refreshes or 0, st.maxMs)
    add("Item buttons: %d, cached items: %d", ns.ButtonCount(), ns.CacheSize())
    add("")
    add("Settings")
    local keys = {}
    for k, v in pairs(dbagDB) do if type(v) ~= "table" and not NOT_LISTED[k] then keys[#keys + 1] = k end end
    table.sort(keys)
    for _, k in ipairs(keys) do add("%s = %s", k, tostring(dbagDB[k])) end
    local marked, chars = 0, 0
    for _ in pairs(ns.Marks()) do marked = marked + 1 end
    for _ in pairs(dbagInventory or {}) do chars = chars + 1 end
    add("Marked stacks: %d   Characters recorded: %d   Showing: %s   Mail to: %s", marked, chars,
        ns.GetSnapshot() and "another character" or ns.Source(), (dbagDB.mailTo or "") ~= "" and "set" or "not set")
    add("")
    add("Log (%d errors this session)", ns.errorCount)
    local lines, names = ns.Logic.LogForReport(ns.GetLog(), 40), Names()
    if #lines == 0 then add("(empty)") end
    for _, line in ipairs(lines) do out[#out + 1] = ns.Logic.Nameless(line, names) end
    return out
end

if dCore.AddReport then dCore.AddReport({ name = "dBag", version = ns.VERSION, lines = ReportLines }) end

-- dBag's own window has to say what dCore's page would
local function BuildReport()
    local version, build, _, toc = GetBuildInfo()
    return table.concat({
        ("dBag %s, dCore %s"):format(ns.VERSION, tostring(dCore.VERSION)),
        ("Game %s build %s, interface %s, locale %s"):format(version, build, tostring(toc), GetLocale()),
        ("Character: level %d %s"):format(UnitLevel("player"), (select(2, UnitClass("player")))),
        ("Theme: %s"):format(ns.Theme().id),
        "",
        table.concat(ReportLines(), "\n"),
    }, "\n")
end

----------------------------------------------------------------------
-- Report window, for a dCore with no Feedback page: a read-only text box you can select and copy
----------------------------------------------------------------------
local reportFrame

local function ShowReport()
    if not reportFrame then
        local f = CreateFrame("Frame", "dbagReportFrame", UIParent)
        f:SetSize(560, 460)
        f:SetPoint("CENTER")
        f:SetFrameStrata("FULLSCREEN_DIALOG") -- above the settings window it's opened from
        f:SetToplevel(true)
        f:SetMovable(true)
        f:EnableMouse(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        table.insert(UISpecialFrames, "dbagReportFrame")

        local hint = ns.Text(f, "GameFontNormalSmall")
        hint:SetPoint("TOPLEFT", 24, -54)
        hint:SetText(L["Click the text, press Ctrl+A then Ctrl+C to copy it"])

        local inset = CreateFrame("Frame", nil, f, "BackdropTemplate")
        inset:SetPoint("TOPLEFT", 22, -74)
        inset:SetPoint("BOTTOMRIGHT", -22, 56)
        inset:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
        inset:SetBackdropColor(0, 0, 0, 0.3)
        local scroll = ns.SlimScroll(inset)
        scroll:SetPoint("TOPLEFT", 10, -8)
        scroll:SetPoint("BOTTOMRIGHT", -20, 8)
        scroll.bar:SetPoint("TOPRIGHT", -4, -4)
        scroll.bar:SetPoint("BOTTOMRIGHT", -4, 4)
        local box = CreateFrame("EditBox", nil, scroll)
        box:SetMultiLine(true)
        box:SetAutoFocus(false)
        ns.UseFont(box, ChatFontNormal)
        box:SetWidth(486)
        box:SetScript("OnEscapePressed", function() f:Hide() end)
        box:SetScript("OnTextChanged", function(self, user) if user then self:SetText(f.text) end end) -- read-only
        scroll:SetScrollChild(box)
        f.box = box

        local refresh = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        refresh:SetSize(110, 22)
        refresh:SetPoint("BOTTOMLEFT", 24, 23)
        refresh:SetText(L["Refresh"])
        ns.ButtonFace(refresh)
        refresh:SetScript("OnClick", function() f.text = BuildReport(); box:SetText(f.text) end)
        refresh:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(L["Refresh"], 1, 1, 1)
            GameTooltip:AddLine(L["Makes the report again, with anything that's happened since."], nil, nil, nil, true)
            GameTooltip:Show()
        end)
        refresh:SetScript("OnLeave", GameTooltip_Hide)
        ns.DressWindow(f, { title = L["Troubleshooting"], paint = function(t)
            hint:SetTextColor(unpack(t.accent))
            inset:SetBackdropBorderColor(t.trim[1], t.trim[2], t.trim[3], 0.35)
            scroll.bar:Paint(t)
        end })
        reportFrame = f
    end
    reportFrame.text = BuildReport()
    reportFrame.box:SetText(reportFrame.text)
    reportFrame:Show()
    reportFrame:Raise()
    reportFrame.box:SetFocus()
    reportFrame.box:HighlightText()
end

function ns.Diagnostics(cmd)
    if cmd == "debug" then
        dbagDB.debug = not dbagDB.debug
        print(TAG .. (dbagDB.debug and L["debug messages on. Errors and events will print in chat."] or L["debug messages off."]))
    elseif cmd == "perf" then
        local st, kb = ns.stats, MemoryKB()
        print(TAG .. L["memory %s · %d redraws from %d requests · last %.2f ms · slowest %.2f ms"]:format(
            kb and ("%.0f KB"):format(kb) or "?", st.refreshes, st.requests, st.lastMs, st.maxMs))
    elseif dCore.OpenFeedback then
        dCore.OpenFeedback()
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
                print(TAG .. L["%s is also running and will fight dBag over your bags. Turn one of them off in the AddOns list."]:format(name))
                Log("WARN", "other bag addon loaded: %s", name)
            end
        end
    elseif addon == ADDON then
        Log("ERROR", "%s: %s", event, tostring(func))
    end
end)
