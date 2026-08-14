require "TimedActions/ISBaseTimedAction"
require "TimedActions/DrawingMod_DrawAction"
require "KaitsDigest/KD_TraitEffects"

-- =============================================================================
-- DrawingSkill.lua  v10
-- B42.14.1 FIX:
--   s:getBoredom(), s:setBoredom(), s:getStress(), s:setStress() removed.
--   Now uses CharacterStat bridge: statGet/statSet(player, CS.BOREDOM/STRESS)
-- =============================================================================

DrawingSkill = {}

local CS      = CharacterStat
local statGet = KD_TraitEffects.statGet
local statSet = KD_TraitEffects.statSet

local paperTypes = {
    ["Base.SheetPaper2"] = true,
    ["Base.Newspaper"]   = true,
    ["Base.Notebook"]    = true,
    ["Base.Journal"]     = true,
    ["Base.BagPaper"]    = true,
}

function DrawingSkill.IsPaper(ft)
    return paperTypes[ft] ~= nil
end

local penList  = {"Base.Pen", "Base.RedPen", "Base.Pencil"}
local penNames = {["Base.Pen"]="Blue Pen", ["Base.RedPen"]="Red Pen", ["Base.Pencil"]="Pencil"}

function DrawingSkill.FindPenType(player)
    local inv = player:getInventory()
    if not inv then return nil, nil end
    for _, pt in ipairs(penList) do
        if inv:containsType(pt) then
            return pt, penNames[pt]
        end
    end
    return nil, nil
end

local function onCtx(pi, ctx, items)
    if not items then return end
    local p = getSpecificPlayer(pi)
    if not p then return end

    for i = 1, #items do
        local ti = items[i]
        if not instanceof(ti, "InventoryItem") then
            if ti and ti.items then ti = ti.items[1] else ti = nil end
        end
        if ti and ti.getFullType then
            local ft = ti:getFullType()

            if DrawingSkill.IsPaper(ft) then
                local penType, penName = DrawingSkill.FindPenType(p)
                if penType then
                    ctx:addOption("Draw with " .. penName, pi, function(capturedPi)
                        local pp = getSpecificPlayer(capturedPi)
                        if not pp then return end
                        local inv = pp:getInventory()
                        local paperItem = inv:getFirstTypeEval(ft,
                            function(it) return not it:isEquipped() end)
                        if not paperItem then return end
                        local penItem = inv:getFirstTypeEval(penType,
                            function(it) return not it:isEquipped() end)
                        if not penItem then return end
                        ISTimedActionQueue.add(DrawingMod_DrawAction:new(pp, paperItem, penItem))
                    end, pi)
                end
            end

            if ft == "Base.PlayerDrawing" then
                ctx:addOption("Examine Drawing", pi, function(capturedPi)
                    local pp = getSpecificPlayer(capturedPi)
                    if not pp then return end
                    local drawing = pp:getInventory():getFirstTypeEval(
                        "Base.PlayerDrawing", function(it) return true end)
                    local q = 10
                    if drawing then
                        q = drawing:getModData().DrawingQuality or 10
                    end
                    -- Examining is a quick glance — small mood boost, much less than drawing
                    -- Scales with drawing quality (1-100)
                    local br = math.floor(2 + (q / 100.0) * 10)   -- 2–12 boredom reduction
                    local sr = 0.01 + (q / 100.0) * 0.04          -- 0.01–0.05 stress reduction
                    local ur = math.floor(1 + (q / 100.0) * 6)    -- 1–7 unhappiness reduction
                    if not KD_TraitEffects.IsPlayerReady(pp) then return end
                    statSet(pp, CS.BOREDOM,    math.max(0, statGet(pp, CS.BOREDOM) - br))
                    statSet(pp, CS.STRESS,     math.max(0, statGet(pp, CS.STRESS) - sr))
                    statSet(pp, CS.UNHAPPINESS, math.max(0, statGet(pp, CS.UNHAPPINESS) - ur))
                end, pi)
            end
        end
    end
end
Events.OnFillInventoryObjectContextMenu.Add(onCtx)
