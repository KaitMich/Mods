-- =============================================================================
-- MegaMod_ClientDaemons.lua  v12
-- CHANGES FROM v10/v11:
--   - Keychain books: 5 XP (was 75), repeatable (no one-time lock), 5-sec
--     timed action with reading animation (was instant context menu).
--   - Skill books: passive +2 XP/min while carried in inventory.
--   - Drug paranoia: cumulative DrugUseCount, panic-based episodes.
--   - Moodle Framework: Stoned, NeedInsulin, LowBloodSugar, CarbCrash,
--     DrugParanoia, Euphoria custom moodles (soft dependency).
--   - CocaLeaves context menu cocaine process REMOVED (vanilla canbewashed
--     + craftRecipe + EvolvedRecipe Stew handles the full chain now).
-- =============================================================================

require "MegaMod/MegaMod_Logger"
require "KaitsDigest/KD_TraitEffects"
require "TimedActions/ISReadKeychainBook"

local CS      = CharacterStat
local statGet = KD_TraitEffects.statGet
local statSet = KD_TraitEffects.statSet

-- =============================================================================
-- Moodle Framework soft dependency
-- If MoodleFramework is installed, we get real custom moodles.
-- If not, these calls silently do nothing.
-- =============================================================================
local MF_available = false
local function moodleSet(name, playerNum, value)
    if not MF_available then return end
    local ok, moodle = pcall(MF.getMoodle, name, playerNum)
    if ok and moodle then
        pcall(moodle.setValue, moodle, value)
    end
end

Events.OnGameStart.Add(function()
    if MF and MF.getMoodle then
        MF_available = true
        MegaMod_Logger.Info("Moodles", "Moodle Framework detected — custom moodles active")
    else
        MegaMod_Logger.Info("Moodles", "Moodle Framework not found — custom moodles disabled")
    end
end)

-- =============================================================================
-- Joint OnEat callbacks
-- Sativa: energizing, discomfort relief
-- Indica: sedating, deeper discomfort relief
-- Both: increment DrugUseCount for paranoia system
-- =============================================================================
function OnEat_Joint_Sativa(food, character, percent)
    if not character then return end
    local cur = statGet(character, CS.DISCOMFORT)
    statSet(character, CS.DISCOMFORT, math.max(0, cur - 0.15))
    -- Set stoned state
    local gt = getGameTime()
    if gt then
        local md = character:getModData()
        md.MegaMod_StonedExpiry = gt:getWorldAgeHours() + 1.0  -- 1hr high
        md.MegaMod_StonedType = "sativa"
        md.MegaMod_DrugUseCount = (md.MegaMod_DrugUseCount or 0) + 1
        checkParanoia(character, md)
    end
end

function OnEat_Joint_Indica(food, character, percent)
    if not character then return end
    local cur = statGet(character, CS.DISCOMFORT)
    statSet(character, CS.DISCOMFORT, math.max(0, cur - 0.20))
    -- Set stoned state
    local gt = getGameTime()
    if gt then
        local md = character:getModData()
        md.MegaMod_StonedExpiry = gt:getWorldAgeHours() + 1.5  -- 1.5hr high
        md.MegaMod_StonedType = "indica"
        md.MegaMod_DrugUseCount = (md.MegaMod_DrugUseCount or 0) + 1
        checkParanoia(character, md)
    end
end

-- =============================================================================
-- Bong OnEat callbacks — stronger + longer high than joints
-- =============================================================================
function OnEat_BongPacked_Sativa(food, character, percent)
    if not character then return end
    local cur = statGet(character, CS.DISCOMFORT)
    statSet(character, CS.DISCOMFORT, math.max(0, cur - 0.25))
    local gt = getGameTime()
    if gt then
        local md = character:getModData()
        md.MegaMod_StonedExpiry = gt:getWorldAgeHours() + 2.0  -- 2hr high (vs 1hr joint)
        md.MegaMod_StonedMaxDur = 2.0
        md.MegaMod_StonedType = "sativa"
        md.MegaMod_DrugUseCount = (md.MegaMod_DrugUseCount or 0) + 1
        checkParanoia(character, md)
    end
end

function OnEat_BongPacked_Indica(food, character, percent)
    if not character then return end
    local cur = statGet(character, CS.DISCOMFORT)
    statSet(character, CS.DISCOMFORT, math.max(0, cur - 0.30))
    local gt = getGameTime()
    if gt then
        local md = character:getModData()
        md.MegaMod_StonedExpiry = gt:getWorldAgeHours() + 3.0  -- 3hr high (vs 1.5hr joint)
        md.MegaMod_StonedMaxDur = 3.0
        md.MegaMod_StonedType = "indica"
        md.MegaMod_DrugUseCount = (md.MegaMod_DrugUseCount or 0) + 1
        checkParanoia(character, md)
    end
end

-- =============================================================================
-- Drug Paranoia System
-- Each drug use increments DrugUseCount. Each use rolls for paranoia.
-- Chance = DrugUseCount * 2 / 1000  (0.2% at 1 use, 10% at 50, 20% at 100)
-- Episode: panic spike + phantom zombie sound, lasts 5-10 minutes.
-- =============================================================================
function checkParanoia(player, md)
    local count = md.MegaMod_DrugUseCount or 0
    local roll = ZombRand(1000)
    if roll < (count * 2) then
        -- Trigger paranoia episode
        local gt = getGameTime()
        if gt then
            local duration = 5.0 / 60.0 + ZombRand(5) / 60.0  -- 5-10 game minutes in hours
            md.MegaMod_ParanoiaExpiry = gt:getWorldAgeHours() + duration
            -- Immediate panic spike
            if KD_TraitEffects.IsPlayerReady(player) then
                statSet(player, CS.PANIC, math.min(100, statGet(player, CS.PANIC) + 60))
                statSet(player, CS.STRESS, math.min(1.0, statGet(player, CS.STRESS) + 0.3))
            end
            -- Phantom zombie sound
            pcall(function()
                player:getEmitter():playSoundImpl("ZombieVoice", nil)
            end)
            MegaMod_Logger.Info("Paranoia", "Episode triggered (DrugUseCount=" .. count .. ", roll=" .. roll .. ")")
        end
    end
end

-- =============================================================================
-- Stoned moodle daemon — tracks joint/bong high duration
-- =============================================================================
local function monitorStoned()
    local p = getSpecificPlayer(0)
    if not p or p:isDead() then return end
    local md = p:getModData()
    if not md.MegaMod_StonedExpiry then
        moodleSet("Stoned", 0, 0.5)
        return
    end
    local gt = getGameTime()
    if not gt then return end
    local remaining = md.MegaMod_StonedExpiry - gt:getWorldAgeHours()
    if remaining > 0 then
        -- Scale moodle: peaks at start (high=Good4), fades as it wears off
        -- Good zone: 0.6-1.0, Hidden below 0.6
        -- maxDur adapts to source: joints are shorter, bong hits are longer
        local maxDur = md.MegaMod_StonedMaxDur or ((md.MegaMod_StonedType == "indica") and 1.5 or 1.0)
        local intensity = math.min(1.0, remaining / maxDur)
        -- Map 0.0-1.0 to 0.65-1.0 so even fading high shows Good1
        local moodleVal = 0.65 + (intensity * 0.35)
        moodleSet("Stoned", 0, moodleVal)
        -- Ongoing effects: noticeable mood boost while stoned, scaled by intensity
        if KD_TraitEffects.IsPlayerReady(p) then
            if md.MegaMod_StonedType == "sativa" then
                -- Sativa: energizing — stress/boredom/unhappiness drop, slight fatigue reduction
                statSet(p, CS.STRESS,      math.max(0, statGet(p, CS.STRESS) - 0.03 * intensity))
                statSet(p, CS.BOREDOM,     math.max(0, statGet(p, CS.BOREDOM) - 8 * intensity))
                statSet(p, CS.UNHAPPINESS, math.max(0, statGet(p, CS.UNHAPPINESS) - 6 * intensity))
                statSet(p, CS.FATIGUE,     math.max(0, statGet(p, CS.FATIGUE) - 0.005 * intensity))
            else
                -- Indica: sedating — deeper boredom/stress/unhappiness relief, fatigue increase
                statSet(p, CS.STRESS,      math.max(0, statGet(p, CS.STRESS) - 0.04 * intensity))
                statSet(p, CS.BOREDOM,     math.max(0, statGet(p, CS.BOREDOM) - 12 * intensity))
                statSet(p, CS.UNHAPPINESS, math.max(0, statGet(p, CS.UNHAPPINESS) - 8 * intensity))
                statSet(p, CS.FATIGUE,     math.min(1.0, statGet(p, CS.FATIGUE) + 0.008 * intensity))
            end
        end
    else
        md.MegaMod_StonedExpiry = nil
        md.MegaMod_StonedType = nil
        md.MegaMod_StonedMaxDur = nil
        moodleSet("Stoned", 0, 0.5)
    end
end
Events.EveryOneMinute.Add(monitorStoned)

-- =============================================================================
-- Paranoia moodle daemon
-- =============================================================================
local function monitorParanoia()
    local p = getSpecificPlayer(0)
    if not p or p:isDead() then return end
    local md = p:getModData()
    if not md.MegaMod_ParanoiaExpiry then
        moodleSet("DrugParanoia", 0, 0.5)
        return
    end
    local gt = getGameTime()
    if not gt then return end
    if gt:getWorldAgeHours() < md.MegaMod_ParanoiaExpiry then
        moodleSet("DrugParanoia", 0, 0.15)  -- Bad3 (severe paranoia)
        -- Keep panic elevated during episode
        if KD_TraitEffects.IsPlayerReady(p) then
            statSet(p, CS.PANIC, math.min(100, statGet(p, CS.PANIC) + 1))
        end
        -- Random phantom sounds
        if ZombRand(10) == 0 then
            pcall(function()
                p:getEmitter():playSoundImpl("ZombieVoice", nil)
            end)
        end
    else
        md.MegaMod_ParanoiaExpiry = nil
        moodleSet("DrugParanoia", 0, 0.5)
    end
end
Events.EveryOneMinute.Add(monitorParanoia)

-- =============================================================================
-- Orange Kick 2hr continued fatigue buff daemon
-- =============================================================================
local function monitorOrangeKick()
    local p = getSpecificPlayer(0)
    if not p or p:isDead() then return end
    local md = p:getModData()
    if not md or not md.OrangeKickExpiry then return end
    local gt = getGameTime()
    if not gt then return end
    if gt:getWorldAgeHours() < md.OrangeKickExpiry then
        if not KD_TraitEffects.IsPlayerReady(p) then return end
        local cur = statGet(p, CS.FATIGUE)
        statSet(p, CS.FATIGUE, math.max(0, cur - 0.008))
    else
        md.OrangeKickExpiry = nil
    end
end
Events.EveryOneMinute.Add(monitorOrangeKick)

-- =============================================================================
-- OLD LSD 72hr trip daemon — REMOVED in v13
-- Replaced by LSD_Effects.lua with dual Tripping/Purgatory daemon system.
-- Legacy LSD_Blotter context menu also moved to LSD_Effects.lua for save compat.
-- =============================================================================

-- =============================================================================
-- Cocaine 2hr euphoria daemon
-- =============================================================================
local function monitorCocaine()
    local p = getSpecificPlayer(0)
    if not p or p:isDead() then return end
    local md = p:getModData()
    if not md or not md.CocaineExpiry then return end
    local gt = getGameTime()
    if gt and gt:getWorldAgeHours() < md.CocaineExpiry then
        if not KD_TraitEffects.IsPlayerReady(p) then return end
        -- Full euphoria: zero all negatives, max endurance, push fatigue down
        statSet(p, CS.DISCOMFORT,  0)
        statSet(p, CS.STRESS,     0)
        statSet(p, CS.BOREDOM,    0)
        statSet(p, CS.UNHAPPINESS,0)
        statSet(p, CS.PANIC,      0)
        statSet(p, CS.FATIGUE,    math.max(0, statGet(p, CS.FATIGUE) - 0.02))
        statSet(p, CS.ENDURANCE,  1.0)
        -- Cocaine dehydrates: slowly increase thirst every tick
        statSet(p, CS.THIRST, math.min(1.0, statGet(p, CS.THIRST) + 0.005))
        moodleSet("Euphoria", 0, 1.0)
    else
        md.CocaineExpiry = nil
        moodleSet("Euphoria", 0, 0.5)
    end
end
Events.EveryOneMinute.Add(monitorCocaine)

-- =============================================================================
-- Skill Books: passive +2 XP/min while carried in inventory
-- =============================================================================
local sBooks = {
    ["Base.GrandmasSecretRecipes"] = "Cooking",
    ["Base.TenderLoinAndCare"]     = "Husbandry",
}

local function monitorSkillBooks()
    local p = getSpecificPlayer(0)
    if not p or p:isDead() then return end
    local inv = p:getInventory()
    if not inv then return end
    for itemID, perkName in pairs(sBooks) do
        local has = inv:getFirstTypeEval(itemID, function(x) return true end)
        if has then
            local pk = Perks.FromString(perkName)
            if pk then
                p:getXp():AddXP(pk, 2)
            end
        end
    end
end
Events.EveryOneMinute.Add(monitorSkillBooks)

-- =============================================================================
-- HIDDEN THREATS — proximity scanner (unchanged from v10)
-- =============================================================================
local ptick = 0
local function proxAmbush(player)
    if not player or player:isDead() then return end
    ptick = ptick + 1
    if ptick < 30 then return end
    ptick = 0
    local cell = player:getCell()
    if not cell then return end
    local px, py, pz = player:getX(), player:getY(), player:getZ()
    local zl = cell:getZombieList()
    if not zl then return end
    for i = 0, zl:size() - 1 do
        local z = zl:get(i)
        if z and not z:isDead() and z:isKnockedDown() and z:getZ() == pz then
            local dx = z:getX() - px
            local dy = z:getY() - py
            if (dx * dx + dy * dy) < 16.0 then
                z:setTarget(player)
                z:setKnockedDown(false)
            end
        end
    end
end
Events.OnPlayerUpdate.Add(proxAmbush)

-- =============================================================================
-- KEYCHAIN BOOKS — 5 XP, repeatable, 5-second timed reading action
-- =============================================================================
local kcBooks = {
    ["Base.KeychainBook_Cooking"]      = "Cooking",
    ["Base.KeychainBook_Carpentry"]    = "Woodwork",
    ["Base.KeychainBook_Farming"]      = "Farming",
    ["Base.KeychainBook_Fishing"]      = "Fishing",
    ["Base.KeychainBook_Foraging"]     = "PlantScavenging",
    ["Base.KeychainBook_Electrical"]   = "Electricity",
    ["Base.KeychainBook_Mechanics"]    = "Mechanics",
    ["Base.KeychainBook_Metalworking"] = "MetalWelding",
    ["Base.KeychainBook_Tailoring"]    = "Tailoring",
    ["Base.KeychainBook_FirstAid"]     = "Doctor",
}

-- =============================================================================
-- CONTEXT MENUS
-- =============================================================================
local function addMenus(pi, ctx, items)
    if not items then return end
    for i = 1, #items do
        local ti = items[i]
        if not instanceof(ti, "InventoryItem") then
            if ti and ti.items then ti = ti.items[1] else ti = nil end
        end
        if ti and ti.getFullType then
            local ft = ti:getFullType()

            -- Cocaine: stimulant via context menu
            if ft == "Base.CocainePowder" then
                ctx:addOption("Use Cocaine", pi, function(capturedPi)
                    local pp = getSpecificPlayer(capturedPi)
                    if not pp then return end
                    local inv = pp:getInventory()
                    local cocaine = inv:getFirstTypeEval("Base.CocainePowder", function(it) return not it:isEquipped() end)
                    if not cocaine then return end
                    local gt = getGameTime()
                    if gt then
                        local md = pp:getModData()
                        md.CocaineExpiry = gt:getWorldAgeHours() + 2.0
                        md.MegaMod_DrugUseCount = (md.MegaMod_DrugUseCount or 0) + 1
                        checkParanoia(pp, md)
                    end
                    if KD_TraitEffects.IsPlayerReady(pp) then
                        statSet(pp, CS.FATIGUE,      0)
                        statSet(pp, CS.STRESS,       0)
                        statSet(pp, CS.BOREDOM,      0)
                        statSet(pp, CS.UNHAPPINESS,  0)
                        statSet(pp, CS.PANIC,        0)
                        statSet(pp, CS.DISCOMFORT,   0)
                        statSet(pp, CS.ENDURANCE,    1.0)
                        statSet(pp, CS.THIRST,       math.min(1.0, statGet(pp, CS.THIRST) + 0.50))
                    end
                    inv:DoRemoveItem(cocaine)
                    MegaMod_Logger.Info("Cocaine", "Used — full euphoria, 2hr daemon active")
                end, pi)

            end

            -- OLD LSD_Blotter context menu removed in v13 — now in LSD_Effects.lua

            -- Keychain books: 5 XP, repeatable, timed action
            local kp = kcBooks[ft]
            if kp then
                ctx:addOption("Study Quick Guide (" .. kp .. ")", pi, function(capturedPi)
                    local pp = getSpecificPlayer(capturedPi)
                    if not pp then return end
                    local item = pp:getInventory():getFirstTypeEval(ft, function(x) return not x:isEquipped() end)
                    if not item then return end
                    ISTimedActionQueue.add(ISReadKeychainBook:new(pp, item, kp))
                end, pi)
            end
        end
    end
end
Events.OnFillInventoryObjectContextMenu.Add(addMenus)
