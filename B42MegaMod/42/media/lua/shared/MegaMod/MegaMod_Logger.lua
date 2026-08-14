--[[
    MegaMod_Logger.lua
    Shared error tracking and session logging for B42 Mega Mod.
    All output goes to DebugLog.txt via print().
    To extract your full error log from any session run:
        grep "\[MEGAMOD\]" DebugLog.txt
]]

MegaMod_Logger = {}

-- Build version tag - update this each test session so you can tell runs apart
MegaMod_Logger.SESSION_TAG = "v2.0-build-" .. tostring(os.time and os.time() or "unknown")

-- Deduplication table: tracks error signatures already seen this session
local _seen = {}

-- Error counters per system
local _counts = {
    GF       = 0,
    Drawing  = 0,
    Daemons  = 0,
    Items    = 0,
    Unknown  = 0,
    TOTAL    = 0,
}

-- Internal: write a structured line to DebugLog
local function _write(level, system, msg)
    print(string.format("[MEGAMOD][%s][%s] %s", level, system, tostring(msg)))
end

-- Log an informational message (no dedup)
function MegaMod_Logger.Info(system, msg)
    _write("INFO", system or "General", msg)
end

-- Log an error with deduplication
-- system: "GF" | "Drawing" | "Daemons" | "Items" | string
-- context: where it happened, e.g. "EveryOneMinute" or "UpdateLowBloodSugar"
-- err: the error string from pcall
function MegaMod_Logger.Error(system, context, err)
    local sig = (system or "?") .. "|" .. (context or "?") .. "|" .. tostring(err):sub(1, 80)
    if _seen[sig] then
        _seen[sig] = _seen[sig] + 1
        -- Only re-log every 100 occurrences to show it's still happening
        if _seen[sig] % 100 ~= 0 then return end
        _write("ERROR", system, string.format("[x%d repeats] %s @ %s", _seen[sig], tostring(err), context))
        return
    end
    _seen[sig] = 1
    _counts[system] = (_counts[system] or 0) + 1
    _counts.TOTAL = _counts.TOTAL + 1
    _write("ERROR", system, string.format("%s @ %s", tostring(err), context))
end

-- Wrap a function call in pcall and log any error
-- Usage: MegaMod_Logger.Try("GF", "UpdateDiabetes", myFunc, arg1, arg2)
function MegaMod_Logger.Try(system, context, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then
        MegaMod_Logger.Error(system, context, err)
    end
    return ok
end

-- Dump session summary - call this periodically or on game exit
function MegaMod_Logger.Summary()
    _write("SUMMARY", "Session", string.format(
        "TAG=%s | GF=%d Drawing=%d Daemons=%d Items=%d Unknown=%d TOTAL=%d",
        MegaMod_Logger.SESSION_TAG,
        _counts.GF, _counts.Drawing, _counts.Daemons,
        _counts.Items, _counts.Unknown, _counts.TOTAL
    ))
end

-- Write session header on game start
function MegaMod_Logger.SessionStart()
    _write("SESSION", "Start", "==============================")
    _write("SESSION", "Start", "B42 Mega Mod session begin: " .. MegaMod_Logger.SESSION_TAG)
    _write("SESSION", "Start", "To extract this log: grep \"[MEGAMOD]\" DebugLog.txt")
    _write("SESSION", "Start", "==============================")
end

-- Dump summary every 10 minutes while playing
local _summaryTick = 0
local function _periodicSummary()
    _summaryTick = _summaryTick + 1
    if _summaryTick % 6 == 0 then  -- every 60 min (6 x EveryTenMinutes)
        if _counts.TOTAL > 0 then
            MegaMod_Logger.Summary()
        end
    end
end
Events.EveryTenMinutes.Add(_periodicSummary)

Events.OnGameStart.Add(function()
    MegaMod_Logger.SessionStart()
end)
