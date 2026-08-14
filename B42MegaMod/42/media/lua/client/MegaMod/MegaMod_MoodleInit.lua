-- =============================================================================
-- MegaMod_MoodleInit.lua  v15
-- FIX from v14: The EveryOneMinute retry loop was never removed after hitting
--   the retry limit, causing "Threshold retry limit reached" to spam the log
--   EVERY MINUTE FOREVER. Additionally, thresholds still never applied because
--   OnCreatePlayer fires before MF internally binds the moodle object.
--
-- v15 APPROACH (confirmed from MoodleFramework B42 Workshop docs):
--   1) MF.createMoodle("Name") at file-load time -- registers the TYPE
--      (no player needed, safe to call top-level)
--   2) Defer setThresholds() to OnPlayerUpdate -- guaranteed player exists
--      AND MF has already bound the moodle object by this point
--   3) One-shot: hook removes itself after all thresholds applied
--   4) NO retry loop, NO EveryOneMinute spam
--
-- Threshold configs (0.5 = HIDDEN in both):
--   BAD-only:  (0.05, 0.15, 0.25, 0.35,  1.1, 1.2, 1.3, 1.4)
--     value <= 0.05 = Bad4, <= 0.15 = Bad3, <= 0.25 = Bad2, <= 0.35 = Bad1
--     0.35-1.0 = hidden; Good thresholds above 1.0 = unreachable
--   GOOD-only: (-0.4, -0.3, -0.2, -0.1,  0.6, 0.7, 0.8, 0.9)
--     Bad thresholds below 0.0 = unreachable
--     0.0-0.6 = hidden; value >= 0.6 = Good1, >= 0.7 = Good2, >= 0.8 = Good3, >= 0.9 = Good4
--
-- VALUE CONVENTION for all daemons:
--   "off"/hidden = 0.5 (neutral zone with both default and custom thresholds)
--   Bad active:  low values (0.05=Bad4, 0.25=Bad3, 0.45=Bad2, 0.65=Bad1)
--   Good active: high values (1.0=Good4, 0.65=Good3, 0.45=Good2, 0.25=Good1)
-- =============================================================================

require "MegaMod/MegaMod_Logger"

-- =========================================================================
-- STEP 1: Safe-require MoodleFramework and register moodle TYPES
-- =========================================================================
local mfOk, mfErr = pcall(require, "MF_ISMoodle")

if not MF or type(MF.createMoodle) ~= "function" then
    MegaMod_Logger.Info("MoodleInit",
        "MoodleFramework not found -- custom moodles disabled")
    if not mfOk then
        MegaMod_Logger.Info("MoodleInit",
            "  (require MF_ISMoodle failed: " .. tostring(mfErr) .. ")")
    end
    return
end

local ALL_MOODLES = {
    { "NeedInsulin",     "bad"  },
    { "LowBloodSugar",  "bad"  },
    { "CarbCrash",       "bad"  },
    { "DrugParanoia",    "bad"  },
    { "Purgatory",       "bad"  },
    { "Euphoria",        "good" },
    { "Stoned",          "good" },
    { "Tripping",        "good" },
}

for _, entry in ipairs(ALL_MOODLES) do
    local name = entry[1]
    local ok, err = pcall(MF.createMoodle, name)
    if ok then
        MegaMod_Logger.Info("MoodleInit", "Registered moodle type: " .. name)
    else
        MegaMod_Logger.Info("MoodleInit",
            "FAILED to register " .. name .. ": " .. tostring(err))
    end
end

MegaMod_Logger.Info("MoodleInit",
    "All " .. #ALL_MOODLES .. " moodle types registered"
    .. " -- thresholds deferred to first OnPlayerUpdate")

-- =========================================================================
-- STEP 2: Lazy one-shot threshold setter via OnPlayerUpdate
-- =========================================================================
local thresholdsApplied = false

local function applyThresholds(player)
    if thresholdsApplied then
        Events.OnPlayerUpdate.Remove(applyThresholds)
        return
    end

    local pNum = player:getPlayerNum()
    local allOk = true

    for _, entry in ipairs(ALL_MOODLES) do
        local name  = entry[1]
        local mtype = entry[2]
        local ok, moodle = pcall(MF.getMoodle, name, pNum)

        if ok and moodle and moodle.setThresholds then
            if mtype == "bad" then
                -- Bad active: 0.0-0.35, Hidden: 0.35-1.0
                pcall(moodle.setThresholds, moodle,
                    0.05, 0.15, 0.25, 0.35,
                    1.1,  1.2,  1.3,  1.4)
            else
                -- Good active: 0.6-1.0, Hidden: 0.0-0.6
                pcall(moodle.setThresholds, moodle,
                    -0.4, -0.3, -0.2, -0.1,
                     0.6,  0.7,  0.8,  0.9)
            end
            MegaMod_Logger.Info("MoodleInit",
                "Thresholds applied: " .. name .. " (" .. mtype .. ")")
        else
            allOk = false
        end
    end

    if allOk then
        thresholdsApplied = true
        Events.OnPlayerUpdate.Remove(applyThresholds)
        MegaMod_Logger.Info("MoodleInit",
            "All thresholds applied -- OnPlayerUpdate hook removed")
    end
end

Events.OnPlayerUpdate.Add(applyThresholds)
