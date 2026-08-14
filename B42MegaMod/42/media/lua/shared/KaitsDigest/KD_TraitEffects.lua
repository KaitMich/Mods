-- =============================================================================
-- KD_TraitEffects.lua  v10
-- B42.14.1 BREAKING CHANGE FIX:
--   The Stats Java class removed all named getter/setter methods in B42.14:
--     s:getHunger(), s:setHunger(), s:getFatigue(), s:setFatigue(),
--     s:getStress(), s:setStress(), s:getBoredom(), s:setBoredom(),
--     s:getThirst(), s:setThirst(), s:getEndurance(), s:setEndurance(),
--     s:getPanic(), s:setPanic(), s:getDiscomfort(), s:setDiscomfort()
--   ALL removed. Calling them throws:
--     "Object tried to call nil in s:getHunger() readable"
--   Confirmed from vanilla ISStatsAndBody.lua (B42.14):
--     player:getStats():get(CharacterStat.HUNGER)
--     player:getStats():set(CharacterStat.HUNGER, value)
--     player:getStats():add(CharacterStat.BOREDOM, delta)
--     player:getStats():remove(CharacterStat.ENDURANCE, delta)
--
--   Also confirmed: BodyDamage:getUnhappynessLevel() / setUnhappynessLevel()
--   are replaced by CharacterStat.UNHAPPINESS via the same stats system.
--
--   IsPlayerReady now validates against the NEW API, not the old one.
-- =============================================================================
require "MegaMod/MegaMod_Logger"

KD_TraitEffects = {}

-- =============================================================================
-- B42.14 STATS API BRIDGE
-- Use these helpers everywhere instead of s:getHunger() etc.
-- =============================================================================
local CS = CharacterStat  -- shorthand; defined by vanilla Java, always available

local function statGet(player, cs)
    local ok, s = pcall(player.getStats, player)
    if not ok or not s then return 0 end
    local ok2, v = pcall(s.get, s, cs)
    return (ok2 and type(v) == "number") and v or 0
end

local function statSet(player, cs, val)
    local ok, s = pcall(player.getStats, player)
    if not ok or not s then return end
    pcall(s.set, s, cs, val)
end

local function statAdd(player, cs, delta)
    local ok, s = pcall(player.getStats, player)
    if not ok or not s then return end
    pcall(s.add, s, cs, delta)
end

local function statRemove(player, cs, delta)
    local ok, s = pcall(player.getStats, player)
    if not ok or not s then return end
    pcall(s.remove, s, cs, delta)
end

local function statClamp(player, cs, delta, minVal, maxVal)
    local cur = statGet(player, cs)
    statSet(player, cs, math.max(minVal, math.min(maxVal, cur + delta)))
end

-- Expose for use in other files
KD_TraitEffects.statGet    = statGet
KD_TraitEffects.statSet    = statSet
KD_TraitEffects.statAdd    = statAdd
KD_TraitEffects.statRemove = statRemove
KD_TraitEffects.statClamp  = statClamp

-- =============================================================================
-- IsPlayerReady — validates against B42.14 CharacterStat API
-- =============================================================================
function KD_TraitEffects.IsPlayerReady(player)
    if not player then return false end
    if type(player.getStats) ~= "function" then return false end
    local ok, s = pcall(player.getStats, player)
    if not ok or not s then return false end
    -- Validate new API: stats:get(CharacterStat.HUNGER) must return a number
    if type(s.get) ~= "function" then return false end
    local ok2, v = pcall(s.get, s, CS.HUNGER)
    if not ok2 or type(v) ~= "number" then return false end
    return true
end

-- =============================================================================
-- ModData init
-- =============================================================================
function KD_TraitEffects.GetModData(player)
    local md = player:getModData()
    if not md.KaitsDigest then
        md.KaitsDigest = {
            InsulinTimer    = 0,
            DiabetesStage   = 0,
            InsulinHealBoost = 0,
            Tapeworm        = { active = false, timer = 0 },
            DietPill        = { active = false, timer = 0, frozenHunger = 0 },
            NauseaMed       = { active = false, timer = 0 },
            LaxativeClear   = { active = false, timer = 0 },
            BingeEater      = { bingeDay = -1, lastWeekChecked = -1 },
            CarbCrash       = { active = false, timer = 0, countdown = 0 },
            LowBloodSugarActive = false,
            LastAteHour     = 0,
        }
    end
    return md.KaitsDigest
end

-- =============================================================================
-- Safe trait check — B42.14: hasTrait(string) removed, must iterate ArrayList
-- =============================================================================
local function hasTrait(player, id)
    if not player then return false end
    local ok, traits = pcall(player.getTraits, player)
    if not ok or not traits then return false end
    local ok2, sz = pcall(traits.size, traits)
    if not ok2 or not sz then return false end
    for i = 0, sz - 1 do
        local ok3, t = pcall(traits.get, traits, i)
        if ok3 and t then
            local ok4, ts = pcall(tostring, t)
            if ok4 and ts == id then return true end
        end
    end
    return false
end
KD_TraitEffects.hasTrait = hasTrait

-- =============================================================================
-- IsSunday / IsBingeDay
-- v14 FIX: IsSunday now uses the actual PZ GregorianCalendar via
--   getGameTime():getCalender():get(7) where 7 = Java Calendar.DAY_OF_WEEK
--   and Sunday = 1 in Java's Calendar constants.
-- This syncs correctly regardless of custom sandbox start dates.
-- Old method (nightsSurvived % 7 == 0) assumed day 0 was always Sunday — wrong
-- because vanilla default start is July 9, 1993 which is a Friday.
-- =============================================================================
function KD_TraitEffects.IsSunday()
    local gt = getGameTime()
    if not gt then return false end
    local ok, cal = pcall(gt.getCalender, gt)
    if not ok or not cal then return false end
    -- Java Calendar.DAY_OF_WEEK = field 7, Sunday = 1
    local ok2, dow = pcall(cal.get, cal, 7)
    if not ok2 or type(dow) ~= "number" then return false end
    return dow == 1
end

function KD_TraitEffects.IsBingeDay(player, gf)
    local gt = getGameTime()
    if not gt then return false end
    local day = gt:getNightsSurvived()
    local wk  = math.floor(day / 7)
    if not gf.BingeEater then
        gf.BingeEater = { bingeDay = -1, lastWeekChecked = -1 }
    end
    if gf.BingeEater.lastWeekChecked ~= wk then
        gf.BingeEater.bingeDay = ZombRand(7)
        gf.BingeEater.lastWeekChecked = wk
    end
    return (day % 7) == gf.BingeEater.bingeDay
end

-- =============================================================================
-- Hunger rate multiplier
-- =============================================================================
function KD_TraitEffects.GetHungerRateMultiplier(player, gf)
    if gf.DietPill and gf.DietPill.active then return 0 end
    if hasTrait(player, "kaitsmm:religiousfaster") and KD_TraitEffects.IsSunday() then return 0 end
    local m = 1.0
    if hasTrait(player, "kaitsmm:bingeeater") and KD_TraitEffects.IsBingeDay(player, gf) then
        m = m * 3.0
    end
    return m
end

-- =============================================================================
-- UpdateDiabetes — B42.14: uses CharacterStat.DISCOMFORT via statClamp
-- =============================================================================
function KD_TraitEffects.UpdateDiabetes(player, gf, dh)
    if not hasTrait(player, "kaitsmm:diabetes") then return end
    gf.InsulinTimer = gf.InsulinTimer + dh
    if gf.InsulinHealBoost > 0 then
        gf.InsulinHealBoost = gf.InsulinHealBoost - dh
        local bd = player:getBodyDamage()
        if bd then
            pcall(bd.AddGeneralHealth, bd, 0.5 * dh)
        end
    end
    local t = gf.InsulinTimer
    if t < 8 then
        gf.DiabetesStage = 0
    elseif t < 16 then
        gf.DiabetesStage = 1
        statClamp(player, CS.DISCOMFORT, 0.2 * dh, 0, 100)
    elseif t < 24 then
        gf.DiabetesStage = 2
        statClamp(player, CS.DISCOMFORT, 0.5 * dh, 0, 100)
    else
        gf.DiabetesStage = 3
        statClamp(player, CS.DISCOMFORT, 1.0 * dh, 0, 100)
        local bd = player:getBodyDamage()
        if bd then
            pcall(bd.ReduceGeneralHealth, bd, 2.2 * dh)
        end
    end
end

-- =============================================================================
-- UpdateDietPill — B42.14: hunger freeze via CharacterStat.HUNGER
-- =============================================================================
function KD_TraitEffects.UpdateDietPill(player, gf, dh)
    if not gf.DietPill or not gf.DietPill.active then return end
    gf.DietPill.timer = gf.DietPill.timer - dh
    if gf.DietPill.timer <= 0 then
        gf.DietPill.active  = false
        gf.DietPill.timer   = 0
    else
        statSet(player, CS.HUNGER, gf.DietPill.frozenHunger)
    end
end

-- =============================================================================
-- UpdateNauseaMed / UpdateLaxativeClear
-- =============================================================================
function KD_TraitEffects.UpdateNauseaMed(player, gf, dh)
    if not gf.NauseaMed or not gf.NauseaMed.active then return end
    gf.NauseaMed.timer = gf.NauseaMed.timer - dh
    if gf.NauseaMed.timer <= 0 then
        gf.NauseaMed.active = false
        gf.NauseaMed.timer  = 0
    else
        -- Actively suppress food sickness every tick while shield is up
        local ok, s = pcall(player.getStats, player)
        if ok and s then
            local ok2, v = pcall(s.get, s, CharacterStat.FOOD_SICKNESS)
            if ok2 and type(v) == "number" and v > 0 then
                pcall(s.set, s, CharacterStat.FOOD_SICKNESS, 0)
            end
        end
    end
end

function KD_TraitEffects.UpdateLaxativeClear(player, gf, dh)
    if not gf.LaxativeClear or not gf.LaxativeClear.active then return end
    gf.LaxativeClear.timer = gf.LaxativeClear.timer - dh
    if gf.LaxativeClear.timer <= 0 then
        gf.LaxativeClear.active = false
        gf.LaxativeClear.timer  = 0
    end
end

-- =============================================================================
-- UpdateTapeworm
-- =============================================================================
function KD_TraitEffects.UpdateTapeworm(player, gf, dh)
    if not gf.Tapeworm or not gf.Tapeworm.active then return end
    gf.Tapeworm.timer = gf.Tapeworm.timer - dh
    if gf.Tapeworm.timer <= 0 then
        gf.Tapeworm.active = false
        gf.Tapeworm.timer  = 0
        return
    end
    local okN, n = pcall(player.getNutrition, player)
    if not okN or not n then return end
    local okC, cal = pcall(n.getCalories, n)
    if okC and cal then
        pcall(n.setCalories, n, cal - 119.0 * dh)
    end
    local okW, w = pcall(n.getWeight, n)
    if okW and w and w < 60 then
        local bd = player:getBodyDamage()
        if bd then
            pcall(bd.ReduceGeneralHealth, bd, 3.0 * dh)
        end
    end
end
