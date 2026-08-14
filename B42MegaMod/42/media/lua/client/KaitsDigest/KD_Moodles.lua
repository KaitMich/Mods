-- =============================================================================
-- KD_Moodles.lua  v15
-- v15 FIX: All moodleSet values corrected for MoodleFramework convention:
--   BAD moodles: LOW values = more severe (0.05=Bad4, 0.65=Bad1), 0.5=hidden
--   GOOD moodles: HIGH values = more severe (1.0=Good4, 0.25=Good1), 0.5=hidden
--   Previous versions used HIGH values for Bad severity which mapped to the
--   Good zone with default thresholds, making Bad moodles invisible.
-- Low Blood Sugar: DIABETIC ONLY. Custom "LowBloodSugar" moodle via MoodleFramework.
-- Carb Crash: DIABETIC + BINGE EATER ONLY. Custom "CarbCrash" moodle.
-- Need Insulin: DIABETIC ONLY. Custom "NeedInsulin" moodle driven by diabetes stage.
-- =============================================================================
require "KaitsDigest/KD_TraitEffects"
require "MegaMod/MegaMod_Logger"

KD_Moodles = {}

local statGet    = KD_TraitEffects.statGet
local statSet    = KD_TraitEffects.statSet
local statClamp  = KD_TraitEffects.statClamp
local CS         = CharacterStat

-- Soft MoodleFramework dependency
local function moodleSet(name, playerNum, value)
    if not MF or not MF.getMoodle then return end
    local ok, moodle = pcall(MF.getMoodle, name, playerNum)
    if ok and moodle then pcall(moodle.setValue, moodle, value) end
end

-- =============================================================================
-- UpdateNeedInsulin — driven by DiabetesStage from KD_TraitEffects
-- =============================================================================
function KD_Moodles.UpdateNeedInsulin(player, gf, dh)
    if not KD_TraitEffects.hasTrait(player, "kaitsmm:diabetes") then
        moodleSet("NeedInsulin", 0, 0.5)
        return
    end
    local stage = gf.DiabetesStage or 0
    if stage == 0 then
        moodleSet("NeedInsulin", 0, 0.5)    -- hidden
    elseif stage == 1 then
        moodleSet("NeedInsulin", 0, 0.3)    -- Bad1 (mild)
    elseif stage == 2 then
        moodleSet("NeedInsulin", 0, 0.2)    -- Bad3 (severe)
    else
        moodleSet("NeedInsulin", 0, 0.05)   -- Bad4 (maximum)
    end
end

-- =============================================================================
-- UpdateLowBloodSugar
-- DIABETIC ONLY. Triggers when hunger > 0.25.
-- Uses custom "LowBloodSugar" moodle.
-- Effects: +0.003 discomfort/hr, -0.02 endurance/hr
-- =============================================================================
function KD_Moodles.UpdateLowBloodSugar(player, gf, dh)
    if not KD_TraitEffects.IsPlayerReady(player) then return end
    if not KD_TraitEffects.hasTrait(player, "kaitsmm:diabetes") then
        gf.LowBloodSugarActive = false
        moodleSet("LowBloodSugar", 0, 0.5)
    end
    local hunger = statGet(player, CS.HUNGER)
    if hunger > 0.25 then
        if not gf.LowBloodSugarActive then
            MegaMod_Logger.Info("GF", "Low Blood Sugar activated (hunger=" .. string.format("%.2f", hunger) .. ")")
        end
        gf.LowBloodSugarActive = true
        statClamp(player, CS.DISCOMFORT, 0.5 * dh, 0, 100)
        statClamp(player, CS.ENDURANCE, -0.02 * dh, 0, 1.0)
        -- Scale moodle by hunger severity: higher hunger = lower value = more severe
        -- Bad zone: 0.0-0.35, Hidden above 0.35
        local severity = math.min(1.0, (hunger - 0.25) / 0.5)
        local moodleVal = 0.3 - (severity * 0.3)   -- 0.3(Bad1) -> 0.0(Bad4)
        moodleSet("LowBloodSugar", 0, moodleVal)
    else
        if gf.LowBloodSugarActive then
            MegaMod_Logger.Info("GF", "Low Blood Sugar cleared")
        end
        gf.LowBloodSugarActive = false
        moodleSet("LowBloodSugar", 0, 0.5)
    end
end

-- =============================================================================
-- TriggerCarbCrashCountdown
-- =============================================================================
function KD_Moodles.TriggerCarbCrashCountdown(player, gf)
    local hasDiabetes = KD_TraitEffects.hasTrait(player, "kaitsmm:diabetes")
    local hasBinge    = KD_TraitEffects.hasTrait(player, "kaitsmm:bingeeater")
    if not hasDiabetes and not hasBinge then return end
    if not gf.CarbCrash then
        gf.CarbCrash = { active = false, timer = 0, countdown = 0 }
    end
    if not gf.CarbCrash.active and gf.CarbCrash.countdown <= 0 then
        gf.CarbCrash.countdown = 0.75
        MegaMod_Logger.Info("GF", "Carb Crash countdown started (0.75 hr delay)")
    end
end

-- =============================================================================
-- UpdateCarbCrash — uses custom "CarbCrash" moodle
-- =============================================================================
function KD_Moodles.UpdateCarbCrash(player, gf, dh)
    if not gf.CarbCrash then
        moodleSet("CarbCrash", 0, 0.5)
        return
    end
    if not KD_TraitEffects.IsPlayerReady(player) then return end
    if gf.CarbCrash.countdown > 0 then
        gf.CarbCrash.countdown = gf.CarbCrash.countdown - dh
        if gf.CarbCrash.countdown <= 0 then
            local dur = 1.5
            if KD_TraitEffects.hasTrait(player, "kaitsmm:steelstomach") then
                dur = 0.75
            elseif KD_TraitEffects.hasTrait(player, "kaitsmm:diabetes") then
                dur = 2.5
            end
            gf.CarbCrash.active = true
            gf.CarbCrash.timer  = dur
            MegaMod_Logger.Info("GF", "Carb Crash ACTIVE - duration " .. dur .. " hrs")
        end
    end
    if gf.CarbCrash.active then
        gf.CarbCrash.timer = gf.CarbCrash.timer - dh
        if gf.CarbCrash.timer <= 0 then
            gf.CarbCrash.active = false
            gf.CarbCrash.timer  = 0
            moodleSet("CarbCrash", 0, 0.5)
            MegaMod_Logger.Info("GF", "Carb Crash ended")
        else
            local cur = statGet(player, CS.FATIGUE)
            statSet(player, CS.FATIGUE, math.min(1.0, cur + 0.04 * dh))
            -- Scale moodle by remaining time: more time left = more severe = lower value
            -- Bad zone: 0.0-0.35, Hidden above 0.35
            local maxDur = 2.5
            local ratio = math.min(1.0, gf.CarbCrash.timer / maxDur)
            local moodleVal = 0.3 - (ratio * 0.3)  -- 0.3(Bad1) -> 0.0(Bad4)
            moodleSet("CarbCrash", 0, moodleVal)
        end
    else
        moodleSet("CarbCrash", 0, 0.5)
    end
end
