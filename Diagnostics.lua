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

function ns.Diagnostics(cmd)
    if cmd == "debug" then
        dbagDB.debug = not dbagDB.debug
        print(TAG .. (dbagDB.debug and L["debug messages on. Errors and events will print in chat."] or L["debug messages off."]))
    elseif cmd == "perf" then
        local st, kb = ns.stats, MemoryKB()
        print(TAG .. L["memory %s · %d redraws from %d requests · last %.2f ms · slowest %.2f ms"]:format(
            kb and ("%.0f KB"):format(kb) or "?", st.refreshes, st.requests, st.lastMs, st.maxMs))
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
