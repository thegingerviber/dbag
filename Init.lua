-- dbag: shared namespace, strings, logging and safety helpers.
-- Loaded first (see dbag.toc); every other file reads from `ns`.

local ADDON, ns = ...
-- If dCore is too old for this dBag, dBag stays off: every other file stops at
-- its first line, and dCore tells the player in chat. Raise the number when dBag
-- starts using something newer from dCore.
if not dCore.Needs("dBag", "0.5.0") then
    ns.off = true
    function dbag_OnCompartmentClick() end -- the game's addon menu still lists dBag: do nothing, without an error
    return
end

ns.ADDON   = ADDON
ns.VERSION = (C_AddOns and C_AddOns.GetAddOnMetadata(ADDON, "Version")) or "dev"
ns.SCHEMA  = 4          -- bump when the saved settings change shape
ns.TAG     = "|cffaad372dbag|r: "

----------------------------------------------------------------------
-- Strings. English only for now; a translation fills this table per
-- GetLocale(), and any missing line falls back to the English text.
----------------------------------------------------------------------
ns.L = setmetatable({}, { __index = function(_, key) return key end })

----------------------------------------------------------------------
-- Log: the last 200 lines, kept in memory only (never saved), so
-- /dbag report can show what happened without filling SavedVariables.
----------------------------------------------------------------------
local LOG_MAX = 200
local log, logPos, logCount = {}, 0, 0
ns.errorCount = 0

function ns.Log(level, msg, ...)
    if select("#", ...) > 0 then msg = msg:format(...) end
    logPos = logPos % LOG_MAX + 1
    logCount = math.min(logCount + 1, LOG_MAX)
    log[logPos] = date("%H:%M:%S") .. " [" .. level .. "] " .. msg
    if level == "ERROR" then ns.errorCount = ns.errorCount + 1 end
    if dbagDB and dbagDB.debug then
        print(ns.TAG .. (level == "ERROR" and "|cffff6060" .. msg .. "|r" or msg))
    end
end

function ns.GetLog()
    local out = {}
    for i = logCount - 1, 0, -1 do
        local idx = (logPos - i - 1) % LOG_MAX + 1
        out[#out + 1] = log[idx]
    end
    return out
end

-- Runs fn; on error, logs it under `label` instead of breaking the caller.
-- The first error of each kind is also handed to the game's error handler,
-- so error-catching addons (BugSack/BugGrabber) and the in-game Lua error
-- window see it too. That's where most players look, and what they paste
-- into bug reports. Later repeats only go to dbag's own log, to avoid spam.
local reported = {}
function ns.SafeCall(label, fn, ...)
    local ok, a, b, c = pcall(fn, ...)
    if not ok then
        ns.Log("ERROR", "%s: %s", label, tostring(a))
        if not reported[label] then
            reported[label] = true
            local handler = geterrorhandler and geterrorhandler()
            if handler then
                local msg = ("dBag %s (%s): %s"):format(ns.VERSION or "?", label, tostring(a))
                C_Timer.After(0, function() handler(msg) end) -- outside the caller, so it can't break it
            end
        end
        return nil
    end
    return a, b, c
end

----------------------------------------------------------------------
-- Performance counters, shown by /dbag report and /dbag perf
----------------------------------------------------------------------
ns.stats = {
    refreshes = 0,      -- full redraws
    requests  = 0,      -- redraw requests (events), before coalescing
    totalMs   = 0,
    lastMs    = 0,
    maxMs     = 0,
}
