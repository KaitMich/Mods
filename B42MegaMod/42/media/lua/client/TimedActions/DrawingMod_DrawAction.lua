require "TimedActions/ISBaseTimedAction"
require "KaitsDigest/KD_TraitEffects"

-- =============================================================================
-- DrawingMod_DrawAction.lua  v15
-- v15 CHANGES:
--   - Drawing now reduces boredom/stress/unhappiness per tick, scaled by level
--   - Higher levels = faster drawing + bigger mood boost
--   - Time: 2700 ticks (~45 min) at lvl 0, down to 900 (~15 min) at lvl 10
-- =============================================================================

DrawingMod_DrawAction = ISBaseTimedAction:derive("DrawingMod_DrawAction")

local CS      = CharacterStat
local statGet = KD_TraitEffects.statGet
local statSet = KD_TraitEffects.statSet

local function getDrawingPerk()
    if not Perks then return nil end
    local ok, p = pcall(function() return Perks.Drawing end)
    if ok and p then return p end
    -- Fallback: try string lookup
    local ok2, p2 = pcall(Perks.FromString, "Drawing")
    if ok2 and p2 then return p2 end
    return nil
end

function DrawingMod_DrawAction:new(character, paper, pen)
    local o = ISBaseTimedAction.new(self)
    setmetatable(o, self)
    self.__index = self
    o.character = character
    o.paper     = paper
    o.pen       = pen

    local lvl = 0
    local pk = getDrawingPerk()
    if pk and character then
        local ok, l = pcall(character.getPerkLevel, character, pk)
        if ok and type(l) == "number" then lvl = l end
    end

    -- Time: 2700 ticks (~45 game min) at level 0, -180 per level, floor 900 (~15 min)
    local rawTime = math.max(900, 2700 - (lvl * 180))
    o.maxTime = (character and character:isTimedActionInstant()) and 1 or rawTime
    o._drawingLevel = lvl
    o._tickCounter = 0
    o.forceProgressBar = true
    return o
end

function DrawingMod_DrawAction:isValid()
    if not self.character then return false end
    local inv = self.character:getInventory()
    if not inv then return false end
    if not inv:contains(self.paper) then return false end
    if not (inv:containsType("Base.Pen") or
            inv:containsType("Base.RedPen") or
            inv:containsType("Base.Pencil")) then
        return false
    end
    return true
end

function DrawingMod_DrawAction:waitToStart()
    return false
end

function DrawingMod_DrawAction:start()
    -- "Making" animation: crafting pose, safe with no required hand item
    self:setActionAnim("Making")
end

function DrawingMod_DrawAction:update()
    -- Every ~60 ticks (~1 game sec), apply mood benefit scaled by drawing level
    self._tickCounter = (self._tickCounter or 0) + 1
    if self._tickCounter >= 60 then
        self._tickCounter = 0
        local p = self.character
        if p and KD_TraitEffects.IsPlayerReady(p) then
            local lvl = self._drawingLevel or 0
            -- Boredom: -2 to -6 per tick based on level (0-100 scale)
            local boredomDrop = 2 + math.floor(lvl * 0.4)
            -- Unhappiness: -1 to -4 per tick (0-100 scale)
            local happyDrop = 1 + math.floor(lvl * 0.3)
            -- Stress: -0.01 to -0.04 per tick (0-1 scale)
            local stressDrop = 0.01 + (lvl * 0.003)

            statSet(p, CS.BOREDOM,     math.max(0, statGet(p, CS.BOREDOM) - boredomDrop))
            statSet(p, CS.UNHAPPINESS, math.max(0, statGet(p, CS.UNHAPPINESS) - happyDrop))
            statSet(p, CS.STRESS,      math.max(0, statGet(p, CS.STRESS) - stressDrop))
        end
    end
end

function DrawingMod_DrawAction:stop()
    ISBaseTimedAction.stop(self)
end

function DrawingMod_DrawAction:perform()
    local p   = self.character
    local inv = p:getInventory()

    local lvl = self._drawingLevel or 0
    local quality = math.min(100, 10 + (lvl * 9) + ZombRand(10))

    local drawing = inv:AddItem("Base.PlayerDrawing")
    if drawing then
        drawing:getModData().DrawingQuality = quality
        drawing:getModData().DrawingLevel   = lvl
    end

    if inv:contains(self.paper) then
        inv:DoRemoveItem(self.paper)
    end

    local pk = getDrawingPerk()
    if pk then
        pcall(function()
            p:getXp():AddXP(pk, 4)
        end)
    end

    ISBaseTimedAction.perform(self)
end

-- Required since B42.13.0 for MP timed action class resolution
_G["DrawingMod_DrawAction"] = DrawingMod_DrawAction
