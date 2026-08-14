require "MegaMod/MegaMod_Logger"
require "KaitsDigest/KD_TraitEffects"
require "KaitsDigest/KD_ItemEffects"
require "KaitsDigest/KD_Moodles"
require "MegaMod/MegaMod_MoodleInit"

-- =============================================================================
-- KD_Main.lua  v13
-- v13 FIXES:
--   s:getHunger(), s:setHunger() — both removed from Stats in B42.14.
--   ALL stat reads/writes now use CharacterStat enum bridge from KD_TraitEffects:
--     statGet(player, CharacterStat.HUNGER)
--     statSet(player, CharacterStat.HUNGER, value)
--   This applies to EveryOneMinute's carb crash hunger check and
--   OnPlayerUpdate's hunger rate multiplier logic.
--
--   NOTE on worldmap-annotations coroutine crash (now fixed):
--   The previous "Object tried to call nil in s:getHunger()" error in
--   worldmap-annotations.lua was NOT a worldmap bug — it was Stats.getHunger
--   no longer existing on the Stats object in B42.14. The worldmap coroutine
--   was the *context* of the crash (the active coroutine at the time), not
--   the cause. Removing all s:getHunger() calls from this mod resolves it.
-- =============================================================================

local CS      = CharacterStat
local statGet = KD_TraitEffects.statGet
local statSet = KD_TraitEffects.statSet

local function OnCreatePlayer(pi)
    local p = getSpecificPlayer(pi)
    if p then
        KD_TraitEffects.GetModData(p)
        MegaMod_Logger.Info("GF", "KaitsDigest v10 loaded for playerIndex=" .. tostring(pi))
    end
end
Events.OnCreatePlayer.Add(OnCreatePlayer)

local function EveryOneMinute()
    local p = getSpecificPlayer(0)
    if not p or p:isDead() then return end
    if not KD_TraitEffects.IsPlayerReady(p) then return end
    local gf = KD_TraitEffects.GetModData(p)
    local dh = 1.0 / 60.0
    KD_TraitEffects.UpdateDiabetes(p, gf, dh)
    KD_TraitEffects.UpdateDietPill(p, gf, dh)
    KD_TraitEffects.UpdateNauseaMed(p, gf, dh)
    KD_TraitEffects.UpdateLaxativeClear(p, gf, dh)
    KD_Moodles.UpdateLowBloodSugar(p, gf, dh)
    KD_Moodles.UpdateCarbCrash(p, gf, dh)
    KD_Moodles.UpdateNeedInsulin(p, gf, dh)

    local md = p:getModData()
    if md.KD_JustAte then
        md.KD_JustAte = nil
        -- B42.14: use CharacterStat.HUNGER via bridge
        local hunger = statGet(p, CS.HUNGER)
        if hunger < 0.02 then
            KD_Moodles.TriggerCarbCrashCountdown(p, gf)
        end
        KD_ItemEffects.ApplyPostEatTraits(p, gf, md.KD_LastEatItem)
        md.KD_LastEatItem = nil
    end
end
Events.EveryOneMinute.Add(EveryOneMinute)

local function EveryTenMinutes()
    local p = getSpecificPlayer(0)
    if not p or p:isDead() then return end
    if not KD_TraitEffects.IsPlayerReady(p) then return end
    KD_TraitEffects.UpdateTapeworm(p, KD_TraitEffects.GetModData(p), 10.0 / 60.0)
end
Events.EveryTenMinutes.Add(EveryTenMinutes)

local function OnPlayerUpdate(player)
    if not player or player:isDead() then return end
    local okN, pNum = pcall(player.getPlayerNum, player)
    if not okN or pNum ~= 0 then return end
    if not KD_TraitEffects.IsPlayerReady(player) then return end
    local gf = KD_TraitEffects.GetModData(player)
    local m  = KD_TraitEffects.GetHungerRateMultiplier(player, gf)
    -- B42.14 FIX: use statGet/statSet (CharacterStat.HUNGER) — old s:getHunger()
    -- methods no longer exist and will throw "Object tried to call nil".
    if m == 0 then
        if gf.DietPill and gf.DietPill.active then
            statSet(player, CS.HUNGER, gf.DietPill.frozenHunger)
        else
            local h = statGet(player, CS.HUNGER)
            if h and h > 0 then
                statSet(player, CS.HUNGER, math.max(0.0, h - 0.00032))
            end
        end
    elseif m ~= 1.0 then
        local h = statGet(player, CS.HUNGER)
        if h then
            statSet(player, CS.HUNGER, math.min(1.0, math.max(0.0, h + (m - 1.0) * 0.00032)))
        end
    end
end
Events.OnPlayerUpdate.Add(OnPlayerUpdate)

Events.OnGameStart.Add(function()
    MegaMod_Logger.Info("GF", "KaitsDigest v10 active — B42.14 CharacterStat API (hasTrait iterator + stat bridge)")
end)
