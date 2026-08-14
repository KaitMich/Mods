-- =============================================================================
-- KD_ItemEffects.lua  v14
-- v14: Lactose Intolerant now DAIRY ONLY (lookup table of ~22 vanilla dairy IDs).
--      ISEatFoodAction.start hooked to capture item type before consumption.
-- B42.14.1 FIX: All stat access now uses CharacterStat enum bridge.
--   s:getHunger(), s:setHunger(), s:getBoredom(), s:setBoredom(),
--   s:getDiscomfort(), s:setDiscomfort() — ALL removed in B42.14.
--   bd:getUnhappynessLevel() / setUnhappynessLevel() replaced by
--   CharacterStat.UNHAPPINESS via player:getStats():get/set/add.
-- =============================================================================
require "KaitsDigest/KD_TraitEffects"
require "MegaMod/MegaMod_Logger"

KD_ItemEffects = {}

local statGet    = KD_TraitEffects.statGet
local statSet    = KD_TraitEffects.statSet
local statAdd    = KD_TraitEffects.statAdd
local CS         = CharacterStat

local function statClamp(player, cs, delta, minVal, maxVal)
    local cur = statGet(player, cs)
    statSet(player, cs, math.max(minVal, math.min(maxVal, cur + delta)))
end

-- =============================================================================
-- Helper: consume one use from a drainable pill, remove if empty
-- B42.14: getDelta() removed, use getCurrentUsesFloat() instead
-- =============================================================================
local function consumeOneDose(item, player)
    if not item then return end
    local ok, _ = pcall(item.Use, item)
    if not ok then
        MegaMod_Logger.Error("Pills", "consumeOneDose", "item:Use() failed")
    end
    -- B42.14 API: getCurrentUsesFloat() replaces getDelta()
    local ok2, remaining = pcall(item.getCurrentUsesFloat, item)
    if ok2 and type(remaining) == "number" and remaining <= 0 then
        player:getInventory():Remove(item)
    end
end

-- =============================================================================
-- Pill effect functions
-- =============================================================================
function KD_ItemEffects.OnUseInsulin(item, player)
    local gf = KD_TraitEffects.GetModData(player)
    gf.InsulinTimer   = 0
    gf.DiabetesStage  = 0
    if KD_TraitEffects.hasTrait(player, "kaitsmm:diabetes") then
        gf.InsulinHealBoost = 2.0
    end
    consumeOneDose(item, player)
    MegaMod_Logger.Info("Pills", "Insulin injected -- timer reset, stage=0, healBoost=" .. tostring(gf.InsulinHealBoost))
end

function KD_ItemEffects.OnUseTapeworm(item, player)
    local gf = KD_TraitEffects.GetModData(player)
    if gf.Tapeworm and gf.Tapeworm.active then return end
    gf.Tapeworm = { active = true, timer = 168.0 }
    consumeOneDose(item, player)
end

function KD_ItemEffects.OnUseDietPill(item, player)
    local gf = KD_TraitEffects.GetModData(player)
    if gf.DietPill and gf.DietPill.active then return end
    local frozenHunger = statGet(player, CS.HUNGER)
    gf.DietPill = { active = true, timer = 8.0, frozenHunger = frozenHunger }
    consumeOneDose(item, player)
end

function KD_ItemEffects.OnUseNauseaMed(item, player)
    local gf = KD_TraitEffects.GetModData(player)
    gf.NauseaMed = { active = true, timer = 3.0 }
    -- Instantly clear current food sickness via CharacterStat
    -- NOTE: FOOD_SICKNESS is on a 0-100 integer scale (confirmed from vanilla
    -- Tutorial/Steps.lua setting it to 40, and forageSystem.lua dividing by 100)
    if KD_TraitEffects.IsPlayerReady(player) then
        statSet(player, CS.FOOD_SICKNESS, 0)
    end
    consumeOneDose(item, player)
    MegaMod_Logger.Info("Pills", "Nausea Med taken — 3hr food sickness shield active")
end

function KD_ItemEffects.OnUseLaxative(item, player)
    local gf = KD_TraitEffects.GetModData(player)
    gf.LaxativeClear = { active = true, timer = 1.0 }
    -- Instantly clear current food sickness via CharacterStat
    if KD_TraitEffects.IsPlayerReady(player) then
        statSet(player, CS.FOOD_SICKNESS, 0)
    end
    consumeOneDose(item, player)
    MegaMod_Logger.Info("Pills", "Laxative taken — food sickness purged, 1hr immunity")
end

-- =============================================================================
-- Orange Kick OnEat callback
-- =============================================================================
function OnEat_DrinkOrangeKick(food, character, percent)
    if not character then return end
    local gt = getGameTime()
    if gt then
        character:getModData().OrangeKickExpiry = gt:getWorldAgeHours() + 2.0
    end
end

-- =============================================================================
-- DAIRY ITEM LOOKUP TABLE — v14
-- Lactose Intolerant only triggers on actual dairy items, not every meal.
-- Confirmed from B42 food.txt + normal.txt vanilla item IDs.
-- =============================================================================
local DAIRY_ITEMS = {
    ["Base.Cheese"] = true,
    ["Base.Processedcheese"] = true,
    ["Base.cheese_powdered"] = true,
    ["Base.CannedMilkOpen"] = true,
    ["Base.CannedMilk"] = true,
    ["Base.Milk"] = true,
    ["Base.MilkBottle"] = true,
    ["Base.Butter"] = true,
    ["Base.SourCream"] = true,
    ["Base.Yoghurt"] = true,
    ["Base.Icecream"] = true,
    ["Base.IcecreamMelted"] = true,
    ["Base.ConeIcecream"] = true,
    ["Base.ConeIcecreamMelted"] = true,
    ["Base.ConeIcecreamToppings"] = true,
    ["Base.IcecreamSandwich"] = true,
    ["Base.IcecreamSandwich_Melted"] = true,
    ["Base.Creamocle"] = true,
    ["Base.Creamocle_Melted"] = true,
    ["Base.CakeCheeseCake"] = true,
    ["Base.Macandcheese"] = true,
    ["Base.Dip_NachoCheese"] = true,
}
KD_ItemEffects.DAIRY_ITEMS = DAIRY_ITEMS  -- expose for external access

-- =============================================================================
-- ISEatFoodAction hook — captures the item's fullType BEFORE it's consumed
-- so the EveryOneMinute dairy check can read it from KD_LastEatItem.
-- This fires at the START of the eat action when self.item still exists.
-- WARNING: This is an SP-safe override. In MP it may cause Type 13 desync.
-- =============================================================================
local eatHookInstalled = false

local function installEatHook()
    if eatHookInstalled then return end
    if not ISEatFoodAction or not ISEatFoodAction.start then
        MegaMod_Logger.Info("GF", "ISEatFoodAction not found — eat item capture disabled")
        return
    end
    local origStart = ISEatFoodAction.start
    ISEatFoodAction.start = function(self)
        -- Capture the item type before the eat action consumes it
        if self.item and self.character then
            local ok, ft = pcall(self.item.getFullType, self.item)
            if ok and ft then
                local md = self.character:getModData()
                md.KD_LastEatItem = ft
                md.KD_JustAte = true
                MegaMod_Logger.Info("GF", "Eat hook: captured item " .. ft)
            end
        end
        return origStart(self)
    end
    eatHookInstalled = true
    MegaMod_Logger.Info("GF", "ISEatFoodAction.start hooked — dairy item capture active")
end
Events.OnGameStart.Add(installEatHook)
-- =============================================================================
local lastHunger = 1.0

local function detectEatOnUpdate(player)
    if not player or player:isDead() then return end
    local ok, pNum = pcall(player.getPlayerNum, player)
    if not ok or pNum ~= 0 then return end
    if not KD_TraitEffects.IsPlayerReady(player) then return end
    local h = statGet(player, CS.HUNGER)
    if (lastHunger - h) > 0.03 then
        local md = player:getModData()
        md.KD_JustAte = true
    end
    lastHunger = h
end
Events.OnPlayerUpdate.Add(detectEatOnUpdate)

-- =============================================================================
-- Post-eat trait effects
-- B42.14: UNHAPPINESS via CharacterStat; BOREDOM via CharacterStat.
-- NOTE: Foodie/GuiltyEater unhappiness now adds to CharacterStat.UNHAPPINESS
-- which drives the vanilla "Sad/Very Sad" moodle. While "Full/Stuffed" is
-- active it takes visual priority — the penalty IS applied, shows later.
-- =============================================================================
function KD_ItemEffects.ApplyPostEatTraits(player, gf, lastItemFT)
    if not KD_TraitEffects.IsPlayerReady(player) then return end

    if KD_TraitEffects.hasTrait(player, "kaitsmm:steelstomach") then
        -- Small hunger bonus after eating
        local cur = statGet(player, CS.HUNGER)
        statSet(player, CS.HUNGER, math.max(0.0, cur - 0.015))
    end

    if KD_TraitEffects.hasTrait(player, "kaitsmm:foodie") then
        -- Joy from eating: reduce unhappiness and boredom
        statClamp(player, CS.UNHAPPINESS, -5, 0, 100)
        statClamp(player, CS.BOREDOM, -3, 0, 100)
    end

    if KD_TraitEffects.hasTrait(player, "kaitsmm:guiltyeater") then
        local h  = statGet(player, CS.HUNGER)
        local da, ua = 3, 5
        if h < 0.15 then da, ua = 8, 12
        elseif h < 0.25 then da, ua = 5, 8 end
        statClamp(player, CS.DISCOMFORT, da, 0, 100)
        statClamp(player, CS.UNHAPPINESS, ua, 0, 100)
        MegaMod_Logger.Info("GF", "Guilty Eater triggered — DISCOMFORT +" .. da .. ", UNHAPPINESS +" .. ua)
    end

    -- Lactose Intolerance: DAIRY ONLY — v14 fix.
    -- Uses lookup table of ~22 confirmed vanilla dairy item IDs.
    -- Only triggers when the eaten item is in DAIRY_ITEMS table.
    -- Requires ISEatFoodAction.start hook to capture item type before consumption.
    if KD_TraitEffects.hasTrait(player, "kaitsmm:lactoseintolerant") then
        -- NauseaMed shield blocks all food sickness
        if gf.NauseaMed and gf.NauseaMed.active then return end
        -- LaxativeClear also provides short immunity
        if gf.LaxativeClear and gf.LaxativeClear.active then return end
        -- Check if the eaten item was dairy
        if lastItemFT and DAIRY_ITEMS[lastItemFT] then
            -- FOOD_SICKNESS is on a 0-100 integer scale (confirmed from vanilla)
            statClamp(player, CS.FOOD_SICKNESS, 30, 0, 100)
            MegaMod_Logger.Info("GF", "Lactose Intolerance: ate dairy (" .. lastItemFT .. ") — applied 30 food sickness")
        end
    end
end

-- =============================================================================
-- Pill context menus
-- =============================================================================
local function addPillMenu(pi, ctx, items)
    local p = getSpecificPlayer(pi)
    if not p or not items then return end
    for i = 1, #items do
        local ti = items[i]
        if not instanceof(ti, "InventoryItem") then
            if ti and ti.items then ti = ti.items[1] else ti = nil end
        end
        if ti and ti.getFullType then
            local ft = ti:getFullType()

            if ft == "Base.KD_Insulin" then
                ctx:addOption("Inject Insulin", pi, function(capturedPi)
                    local pp = getSpecificPlayer(capturedPi)
                    if not pp then return end
                    local it = pp:getInventory():getFirstTypeEval("Base.KD_Insulin", function(x) return not x:isEquipped() end)
                    if it then KD_ItemEffects.OnUseInsulin(it, pp) end
                end, pi)

            elseif ft == "Base.KD_PillsTapeworm" then
                ctx:addOption("Take Tapeworm Pills", pi, function(capturedPi)
                    local pp = getSpecificPlayer(capturedPi)
                    if not pp then return end
                    local it = pp:getInventory():getFirstTypeEval("Base.KD_PillsTapeworm", function(x) return not x:isEquipped() end)
                    if it then KD_ItemEffects.OnUseTapeworm(it, pp) end
                end, pi)

            elseif ft == "Base.KD_PillsDiet" then
                ctx:addOption("Take Diet Pills (8hr hunger freeze)", pi, function(capturedPi)
                    local pp = getSpecificPlayer(capturedPi)
                    if not pp then return end
                    local it = pp:getInventory():getFirstTypeEval("Base.KD_PillsDiet", function(x) return not x:isEquipped() end)
                    if it then KD_ItemEffects.OnUseDietPill(it, pp) end
                end, pi)

            elseif ft == "Base.KD_PillsNausea" then
                ctx:addOption("Take Nausea Medication (3hr food sickness shield)", pi, function(capturedPi)
                    local pp = getSpecificPlayer(capturedPi)
                    if not pp then return end
                    local it = pp:getInventory():getFirstTypeEval("Base.KD_PillsNausea", function(x) return not x:isEquipped() end)
                    if it then KD_ItemEffects.OnUseNauseaMed(it, pp) end
                end, pi)

            elseif ft == "Base.KD_PillsLaxative" then
                ctx:addOption("Take Laxative (purge food sickness)", pi, function(capturedPi)
                    local pp = getSpecificPlayer(capturedPi)
                    if not pp then return end
                    local it = pp:getInventory():getFirstTypeEval("Base.KD_PillsLaxative", function(x) return not x:isEquipped() end)
                    if it then KD_ItemEffects.OnUseLaxative(it, pp) end
                end, pi)
            end
        end
    end
end
Events.OnFillInventoryObjectContextMenu.Add(addPillMenu)
