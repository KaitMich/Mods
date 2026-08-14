if not Recipe then Recipe = {} end
if not Recipe.OnCreate then Recipe.OnCreate = {} end

function Recipe.OnCreate.BakeCocaine(craftRecipeData, character)
    if not character then return end
    local ok, xp = pcall(character.getXp, character)
    if ok and xp then
        pcall(xp.AddXP, xp, Perks.Cooking, 15)
    end
    print("[B42MegaMod] Cocaine baked — 2x CocainePowder produced, +15 Cooking XP")
end

-- =============================================================================
-- LSD STRAIN SYSTEM v15 — 13 strains, each with Vial/Sheet/Single items
-- =============================================================================

local LSD_STRAIN_IDS = {
    "Aqua_Velvet", "Black_Tar", "Blue_Dream", "Cherry_Bomb",
    "Crimson_Kiss", "Golden_Teacher", "Green_Goddess", "Industrial_Batch",
    "Mystery_Batch_Fallback", "Orange_Sunshine", "Pink_Floyd", "Purple_Haze",
    "White_Lightning",
}

-- =============================================================================
-- RGB → strain mapping from hair dye fluid colours
-- Confirmed from B42.14.1 vanilla normal.txt HairDye*/IndustrialDye items.
-- =============================================================================
local LSD_RGB_MAP = {
    -- HairDyeCommon
    { r=0.10, g=0.09, b=0.08, strain="Black_Tar" },
    { r=0.83, g=0.67, b=0.27, strain="Golden_Teacher" },
    { r=0.74, g=0.35, b=0.13, strain="Cherry_Bomb" },
    { r=0.62, g=0.42, b=0.17, strain="Golden_Teacher" },
    { r=0.40, g=0.26, b=0.09, strain="Black_Tar" },
    { r=1.00, g=0.84, b=0.45, strain="Orange_Sunshine" },
    { r=0.59, g=0.23, b=0.03, strain="Cherry_Bomb" },
    { r=1.00, g=0.18, b=0.40, strain="Cherry_Bomb" },
    -- HairDyeUncommon
    { r=0.26, g=0.35, b=0.81, strain="Blue_Dream" },
    { r=0.21, g=0.42, b=0.17, strain="Green_Goddess" },
    { r=0.96, g=0.32, b=0.59, strain="Pink_Floyd" },
    { r=0.82, g=0.15, b=0.07, strain="Crimson_Kiss" },
    { r=0.79, g=0.78, b=0.75, strain="White_Lightning" },
    { r=0.99, g=0.87, b=0.00, strain="Orange_Sunshine" },
    { r=0.99, g=0.60, b=0.00, strain="Orange_Sunshine" },
    { r=0.65, g=0.12, b=0.34, strain="Crimson_Kiss" },
    { r=0.72, g=0.25, b=0.89, strain="Purple_Haze" },
    -- HairDyeRare
    { r=0.55, g=0.78, b=0.00, strain="Green_Goddess" },
    { r=0.01, g=0.49, b=0.57, strain="Aqua_Velvet" },
    { r=0.23, g=0.92, b=0.90, strain="Aqua_Velvet" },
    { r=0.00, g=0.20, b=0.60, strain="Blue_Dream" },
    { r=0.20, g=0.40, b=0.20, strain="Green_Goddess" },
    { r=0.60, g=0.00, b=0.00, strain="Crimson_Kiss" },
    { r=0.00, g=0.60, b=0.40, strain="Aqua_Velvet" },
    { r=0.40, g=0.20, b=0.60, strain="Purple_Haze" },
    { r=0.50, g=0.50, b=0.50, strain="White_Lightning" },
    { r=0.85, g=0.69, b=0.92, strain="Purple_Haze" },
    { r=0.66, g=1.00, b=0.31, strain="Green_Goddess" },
    { r=0.43, g=0.60, b=0.21, strain="Green_Goddess" },
    { r=0.05, g=0.83, b=0.66, strain="Aqua_Velvet" },
}

local TOLERANCE = 0.12

local function matchStrainRGB(r, g, b)
    for _, s in ipairs(LSD_RGB_MAP) do
        if math.abs(r - s.r) <= TOLERANCE
        and math.abs(g - s.g) <= TOLERANCE
        and math.abs(b - s.b) <= TOLERANCE then
            return s.strain
        end
    end
    return nil
end

-- Helper: swap the fallback output item for the correct strain variant
-- Removes the fallback item from inventory, adds the real strain item
local function swapItem(character, fallbackType, realType)
    local inv = character:getInventory()
    if not inv then return nil end
    local fallback = inv:getFirstType(fallbackType)
    if not fallback then
        print("[B42MegaMod] WARN: Could not find " .. fallbackType .. " in inventory to swap")
        return nil
    end
    inv:Remove(fallback)
    local newItem = inv:AddItem(realType)
    if newItem then
        print("[B42MegaMod] Swapped " .. fallbackType .. " -> " .. realType)
    else
        print("[B42MegaMod] ERROR: Failed to add " .. realType .. " — giving fallback back")
        inv:AddItem(fallbackType)
    end
    return newItem
end

-- =============================================================================
-- MixLSDSolution — reads dye RGB, produces correct strain vial
-- Recipe outputs Mystery_Batch_Fallback by default; this swaps to real strain.
-- =============================================================================
function Recipe.OnCreate.MixLSDSolution(craftRecipeData, character)
    if not character then return end

    local strain = nil

    -- Try to read the consumed dye item's fluid colour
    local ok1, consumed = pcall(craftRecipeData.getAllRecordedConsumedItems, craftRecipeData)
    if ok1 and consumed then
        local ok2, sz = pcall(consumed.size, consumed)
        if ok2 and sz then
            for i = 0, sz - 1 do
                local ok3, item = pcall(consumed.get, consumed, i)
                if ok3 and item then
                    -- Check for IndustrialDye specifically
                    local okFT, ft = pcall(item.getFullType, item)
                    if okFT and ft == "Base.IndustrialDye" then
                        strain = "Industrial_Batch"
                        print("[B42MegaMod] LSD: Industrial Dye detected -> Industrial_Batch")
                    end

                    -- Try fluid colour detection
                    if not strain then
                        local okFC, fc = pcall(item.getFluidContainer, item)
                        if okFC and fc then
                            local okC, color = pcall(fc.getColor, fc)
                            if okC and color then
                                local okR, r = pcall(color.getRedFloat, color)
                                local okG, g = pcall(color.getGreenFloat, color)
                                local okB, b = pcall(color.getBlueFloat, color)
                                if okR and okG and okB then
                                    strain = matchStrainRGB(r, g, b)
                                    print("[B42MegaMod] LSD dye RGB: " .. string.format("%.2f %.2f %.2f", r, g, b) .. " -> " .. tostring(strain))
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    -- Fallback if no strain matched
    if not strain then
        strain = "Mystery_Batch_Fallback"
        print("[B42MegaMod] LSD: No strain match — using Mystery Batch fallback")
    end

    -- Swap the fallback output vial for the correct strain
    local realType = "Base.LSD_Vial_" .. strain
    if strain ~= "Mystery_Batch_Fallback" then
        swapItem(character, "Base.LSD_Vial_Mystery_Batch_Fallback", realType)
    end

    -- XP bonus
    local ok, xp = pcall(character.getXp, character)
    if ok and xp then
        pcall(xp.AddXP, xp, Perks.Cooking, 10)
    end
end

-- =============================================================================
-- SoakLSDTabs — reads consumed vial strain, swaps fallback sheet to match
-- =============================================================================
function Recipe.OnCreate.SoakLSDTabs(craftRecipeData, character)
    if not character then return end

    local strain = "Mystery_Batch_Fallback"

    -- Read strain from the consumed vial's item type
    local ok1, consumed = pcall(craftRecipeData.getAllRecordedConsumedItems, craftRecipeData)
    if ok1 and consumed then
        local ok2, sz = pcall(consumed.size, consumed)
        if ok2 and sz then
            for i = 0, sz - 1 do
                local ok3, item = pcall(consumed.get, consumed, i)
                if ok3 and item then
                    local okFT, ft = pcall(item.getFullType, item)
                    if okFT and ft then
                        -- Extract strain from item type: "Base.LSD_Vial_<strain>"
                        local s = ft:match("^Base%.LSD_Vial_(.+)$")
                        if s then
                            strain = s
                            print("[B42MegaMod] LSD Tabs: Vial strain detected — " .. strain)
                        end
                    end
                end
            end
        end
    end

    -- Swap fallback sheet for correct strain
    local realType = "Base.LSD_Sheet_" .. strain
    if strain ~= "Mystery_Batch_Fallback" then
        swapItem(character, "Base.LSD_Sheet_Mystery_Batch_Fallback", realType)
    end
    print("[B42MegaMod] LSD Tabs soaked — strain: " .. strain)
end
