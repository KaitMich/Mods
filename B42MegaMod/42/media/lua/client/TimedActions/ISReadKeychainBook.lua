-- =============================================================================
-- ISReadKeychainBook.lua  v15.1
-- 5-second reading timed action for keychain books.
-- Grants 5 XP in the relevant skill. Repeatable indefinitely.
-- v15.1: Hardened against nil item, simplified isValid, wrapped update safely
-- =============================================================================
require "TimedActions/ISBaseTimedAction"

ISReadKeychainBook = ISBaseTimedAction:derive("ISReadKeychainBook")
_G["ISReadKeychainBook"] = ISReadKeychainBook

function ISReadKeychainBook:isValid()
    if not self.character or not self.item then return false end
    return self.character:getInventory():contains(self.item)
end

function ISReadKeychainBook:waitToStart()
    return false
end

function ISReadKeychainBook:update()
    if self.item then
        self.item:setJobDelta(self:getJobDelta())
    end
end

function ISReadKeychainBook:start()
    -- "Read" anim requires base:literature items — keychain books are base:normal
    -- Use "Making" anim instead (same as DrawingMod, works with any item type)
    self:setActionAnim("Making")
    if self.item then
        self.item:setJobType("Studying")
        self.item:setJobDelta(0.0)
    end
end

function ISReadKeychainBook:stop()
    if self.item then
        self.item:setJobDelta(0.0)
    end
    ISBaseTimedAction.stop(self)
end

function ISReadKeychainBook:perform()
    if self.item then
        self.item:setJobDelta(0.0)
    end
    local pk = Perks.FromString(self.perkName)
    if pk then
        self.character:getXp():AddXP(pk, 5)
    end
    ISBaseTimedAction.perform(self)
end

function ISReadKeychainBook:new(character, item, perkName)
    local o = ISBaseTimedAction.new(self)
    setmetatable(o, self)
    self.__index = self
    o.character = character
    o.item = item
    o.perkName = perkName
    o.maxTime = (character and character:isTimedActionInstant()) and 1 or 250
    o.forceProgressBar = true
    return o
end
