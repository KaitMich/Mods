-- =============================================================================
-- LSD_Effects.lua  v15
-- LSD strain system: 13 strains × 3 forms (Vial / Sheet / Single)
-- Vial = drink = BAD TRIP (Purgatory daemon)
-- Sheet = tear off tab (drainable, 10 uses)
-- Single = tongue = GOOD TRIP (Tripping daemon)
-- Both block sleep for their duration.
-- MoodleFramework soft dependency via MegaMod_MoodleInit.lua registration.
-- =============================================================================
require "MegaMod/MegaMod_Logger"
require "KaitsDigest/KD_TraitEffects"

local CS      = CharacterStat
local statGet = KD_TraitEffects.statGet
local statSet = KD_TraitEffects.statSet

-- Soft MoodleFramework helper
local function moodleSet(name, playerNum, value)
    if not MF or not MF.getMoodle then return end
    local ok, moodle = pcall(MF.getMoodle, name, playerNum)
    if ok and moodle then pcall(moodle.setValue, moodle, value) end
end

-- =============================================================================
-- STRAIN DETECTION HELPERS
-- Item types follow pattern: "Base.LSD_Vial_<Strain>", "Base.LSD_Sheet_<Strain>",
-- "Base.LSD_Single_<Strain>". Extract strain from the fullType string.
-- =============================================================================
local function isLSDType(fullType, prefix)
    -- prefix = "LSD_Vial_" or "LSD_Sheet_" or "LSD_Single_"
    if not fullType then return false end
    return fullType:find("^Base%." .. prefix) ~= nil
end

local function getStrainFromType(fullType, prefix)
    if not fullType then return "Mystery Batch" end
    local strain = fullType:match("^Base%." .. prefix .. "(.+)$")
    if strain then
        return strain:gsub("_", " ")
    end
    return "Mystery Batch"
end

local function findFirstLSDItem(inv, prefix)
    -- Search inventory for any item matching Base.LSD_<prefix>_*
    local items = inv:getItems()
    if not items then return nil end
    local ok, sz = pcall(items.size, items)
    if not ok or not sz then return nil end
    for i = 0, sz - 1 do
        local ok2, it = pcall(items.get, items, i)
        if ok2 and it then
            local ok3, ft = pcall(it.getFullType, it)
            if ok3 and ft and isLSDType(ft, prefix) then
                local ok4, eq = pcall(it.isEquipped, it)
                if ok4 and not eq then
                    return it
                end
            end
        end
    end
    return nil
end

-- Get matching single-tab item type from a sheet item type
-- "Base.LSD_Sheet_Purple_Haze" -> "Base.LSD_Single_Purple_Haze"
local function sheetToSingleType(sheetFullType)
    if not sheetFullType then return nil end
    local strain = sheetFullType:match("^Base%.LSD_Sheet_(.+)$")
    if strain then
        return "Base.LSD_Single_" .. strain
    end
    return nil
end

-- =============================================================================
-- CONTEXT MENUS
-- =============================================================================
local function addLSDMenus(pi, ctx, items)
    if not items then return end
    for i = 1, #items do
        local ti = items[i]
        if not instanceof(ti, "InventoryItem") then
            if ti and ti.items then ti = ti.items[1] else ti = nil end
        end
        if ti and ti.getFullType then
            local ft = ti:getFullType()

            -- ─── LSD Vial (any strain): "Drink [Strain] Vial" (BAD TRIP) ───
            if isLSDType(ft, "LSD_Vial_") then
                local strain = getStrainFromType(ft, "LSD_Vial_")
                local label = "Drink " .. strain .. " LSD Vial (WARNING: Bad Trip)"
                ctx:addOption(label, pi, function(capturedPi)
                    local pp = getSpecificPlayer(capturedPi)
                    if not pp then return end
                    local inv = pp:getInventory()
                    local vial = findFirstLSDItem(inv, "LSD_Vial_")
                    if not vial then return end

                    local gt = getGameTime()
                    if gt then
                        local md = pp:getModData()
                        local duration = 24.0
                        if (md.MegaMod_DrugUseCount or 0) >= 50 then
                            duration = 12.0
                            MegaMod_Logger.Info("LSD", "Desensitized -- Purgatory halved to 12hrs")
                        end
                        md.LSD_Purgatory_Expiry = gt:getWorldAgeHours() + duration
                        md.MegaMod_DrugUseCount = (md.MegaMod_DrugUseCount or 0) + 1
                        md.LSD_CurrentStrain = strain
                    end
                    if KD_TraitEffects.IsPlayerReady(pp) then
                        statSet(pp, CS.PANIC, 100)
                        statSet(pp, CS.DISCOMFORT, 100)
                        statSet(pp, CS.STRESS, 1.0)
                    end
                    inv:DoRemoveItem(vial)
                    MegaMod_Logger.Info("LSD", strain .. " Vial consumed -- Purgatory daemon active (bad trip)")
                end, pi)

            -- ─── LSD Sheet (any strain): "Tear Off One [Strain] Tab" ───
            elseif isLSDType(ft, "LSD_Sheet_") then
                local strain = getStrainFromType(ft, "LSD_Sheet_")
                local singleType = sheetToSingleType(ft)
                local label = "Tear Off One " .. strain .. " Tab"
                ctx:addOption(label, pi, function(capturedPi)
                    local pp = getSpecificPlayer(capturedPi)
                    if not pp then return end
                    local inv = pp:getInventory()
                    local tabs = findFirstLSDItem(inv, "LSD_Sheet_")
                    if not tabs then return end

                    local ok1, _ = pcall(tabs.Use, tabs)
                    local ok2, remaining = pcall(tabs.getCurrentUsesFloat, tabs)
                    if ok2 and type(remaining) == "number" and remaining <= 0 then
                        inv:Remove(tabs)
                    end

                    if singleType then
                        local single = inv:AddItem(singleType)
                        if single then
                            MegaMod_Logger.Info("LSD", "Tore off one " .. strain .. " tab")
                        end
                    end
                end, pi)

            -- ─── LSD Single Tab (any strain): "Place [Strain] Tab Under Tongue" (GOOD TRIP) ───
            elseif isLSDType(ft, "LSD_Single_") then
                local strain = getStrainFromType(ft, "LSD_Single_")
                local label = "Place " .. strain .. " Tab Under Tongue"
                ctx:addOption(label, pi, function(capturedPi)
                    local pp = getSpecificPlayer(capturedPi)
                    if not pp then return end
                    local inv = pp:getInventory()
                    local tab = findFirstLSDItem(inv, "LSD_Single_")
                    if not tab then return end

                    local gt = getGameTime()
                    if gt then
                        local md = pp:getModData()
                        md.LSD_Tripping_Expiry = gt:getWorldAgeHours() + 24.0
                        md.MegaMod_DrugUseCount = (md.MegaMod_DrugUseCount or 0) + 1
                        md.LSD_CurrentStrain = strain
                    end
                    if KD_TraitEffects.IsPlayerReady(pp) then
                        statSet(pp, CS.FATIGUE, 0)
                        statSet(pp, CS.STRESS, 0)
                        statSet(pp, CS.BOREDOM, 0)
                        statSet(pp, CS.UNHAPPINESS, 0)
                        statSet(pp, CS.PANIC, 0)
                    end
                    inv:DoRemoveItem(tab)
                    MegaMod_Logger.Info("LSD", strain .. " Tab placed under tongue -- Tripping daemon active (good trip, 24hrs)")
                end, pi)

            -- ─── Legacy LSD_Blotter: keep old behaviour for save compat ───
            elseif ft == "Base.LSD_Blotter" then
                ctx:addOption("Take LSD Tabs (Legacy)", pi, function(capturedPi)
                    local pp = getSpecificPlayer(capturedPi)
                    if not pp then return end
                    local inv = pp:getInventory()
                    local lsd = inv:getFirstTypeEval("Base.LSD_Blotter", function(it) return not it:isEquipped() end)
                    if not lsd then return end
                    local gt = getGameTime()
                    if gt then
                        local md = pp:getModData()
                        md.LSD_Tripping_Expiry = gt:getWorldAgeHours() + 24.0
                        md.MegaMod_DrugUseCount = (md.MegaMod_DrugUseCount or 0) + 1
                    end
                    if KD_TraitEffects.IsPlayerReady(pp) then
                        statSet(pp, CS.FATIGUE, 0)
                        statSet(pp, CS.STRESS, 0)
                        statSet(pp, CS.BOREDOM, 0)
                        statSet(pp, CS.UNHAPPINESS, 0)
                        statSet(pp, CS.PANIC, 0)
                    end
                    inv:DoRemoveItem(lsd)
                    MegaMod_Logger.Info("LSD", "Legacy LSD_Blotter used -- Tripping daemon active")
                end, pi)
            end
        end
    end
end
Events.OnFillInventoryObjectContextMenu.Add(addLSDMenus)

-- =============================================================================
-- TRIPPING DAEMON (Good Trip) — EveryTenMinutes for performance
-- Effects: fatigue clamped to 0, sleep blocked, all negative moods zeroed
-- =============================================================================
local function monitorTripping()
    local p = getSpecificPlayer(0)
    if not p or p:isDead() then return end
    local md = p:getModData()
    if not md or not md.LSD_Tripping_Expiry then
        moodleSet("Tripping", 0, 0.5)
        return
    end
    local gt = getGameTime()
    if not gt then return end
    if gt:getWorldAgeHours() < md.LSD_Tripping_Expiry then
        if not KD_TraitEffects.IsPlayerReady(p) then return end
        statSet(p, CS.FATIGUE, 0)
        statSet(p, CS.STRESS, 0)
        statSet(p, CS.BOREDOM, 0)
        statSet(p, CS.UNHAPPINESS, 0)
        statSet(p, CS.PANIC, 0)
        statSet(p, CS.DISCOMFORT, 0)
        statSet(p, CS.ENDURANCE, 1.0)
        local okA, isAsleep = pcall(p.isAsleep, p)
        if okA and isAsleep then
            pcall(p.setAsleep, p, false)
        end
        moodleSet("Tripping", 0, 1.0)
    else
        md.LSD_Tripping_Expiry = nil
        md.LSD_CurrentStrain = nil
        moodleSet("Tripping", 0, 0.5)
        MegaMod_Logger.Info("LSD", "Good trip ended")
    end
end
Events.EveryTenMinutes.Add(monitorTripping)

-- =============================================================================
-- PURGATORY DAEMON (Bad Trip) — EveryTenMinutes
-- Effects: panic maxed, discomfort maxed, sleep blocked, phantom sounds
-- =============================================================================
local function monitorPurgatory()
    local p = getSpecificPlayer(0)
    if not p or p:isDead() then return end
    local md = p:getModData()
    if not md or not md.LSD_Purgatory_Expiry then
        moodleSet("Purgatory", 0, 0.5)
        return
    end
    local gt = getGameTime()
    if not gt then return end
    if gt:getWorldAgeHours() < md.LSD_Purgatory_Expiry then
        if not KD_TraitEffects.IsPlayerReady(p) then return end
        statSet(p, CS.PANIC, 100)
        statSet(p, CS.DISCOMFORT, 100)
        statSet(p, CS.STRESS, 1.0)
        local okA, isAsleep = pcall(p.isAsleep, p)
        if okA and isAsleep then
            pcall(p.setAsleep, p, false)
        end
        if ZombRand(5) == 0 then
            pcall(function()
                p:getEmitter():playSoundImpl("ZombieVoice", nil)
            end)
        end
        moodleSet("Purgatory", 0, 0.05)  -- Bad4 (maximum bad trip)
    else
        md.LSD_Purgatory_Expiry = nil
        md.LSD_CurrentStrain = nil
        moodleSet("Purgatory", 0, 0.5)
        MegaMod_Logger.Info("LSD", "Bad trip (Purgatory) ended")
    end
end
Events.EveryTenMinutes.Add(monitorPurgatory)

Events.OnGameStart.Add(function()
    MegaMod_Logger.Info("LSD", "LSD_Effects.lua v15 loaded -- 13 strains, Vial/Sheet/Single system active")
end)
