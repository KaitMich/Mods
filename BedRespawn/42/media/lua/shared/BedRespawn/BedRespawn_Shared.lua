--[[
    BedRespawn - Shared Utilities
    Used by both client and server Lua files.
    
    Provides:
    - Debug logging with [BEDRESPAWN] prefix
    - Constants (mod ID, network module name)
    - GlobalModData key management
    - Safe tile checking for spawn placement
]]

BedRespawn = BedRespawn or {}

---------------------------------------------------------------------------
-- CONSTANTS
---------------------------------------------------------------------------
BedRespawn.MOD_ID        = "BedRespawn"
BedRespawn.NET_MODULE    = "BedRespawn"       -- sendClientCommand / sendServerCommand module name
BedRespawn.DATA_KEY      = "BedRespawn_Claims" -- GlobalModData key for spawn point registry
BedRespawn.VERSION       = "1.0.0"

-- Commands sent client -> server
BedRespawn.CMD_CLAIM_BED      = "ClaimBed"
BedRespawn.CMD_REQUEST_SPAWN  = "RequestSpawn"
BedRespawn.CMD_CLEAR_CLAIM    = "ClearClaim"

-- Commands sent server -> client
BedRespawn.CMD_SPAWN_AT       = "SpawnAt"
BedRespawn.CMD_CLAIM_CONFIRM  = "ClaimConfirm"
BedRespawn.CMD_CLAIM_DENIED   = "ClaimDenied"

---------------------------------------------------------------------------
-- LOGGING
---------------------------------------------------------------------------
-- Levels: 0 = off, 1 = errors only, 2 = warnings, 3 = info, 4 = debug/trace
BedRespawn.LOG_LEVEL = 4  -- default to full debug for development

local levelNames = { [0]="OFF", [1]="ERROR", [2]="WARN", [3]="INFO", [4]="DEBUG" }

function BedRespawn.Log(level, msg)
    if level > BedRespawn.LOG_LEVEL then return end
    local tag = levelNames[level] or "???"
    local timestamp = ""
    if getGameTime then
        local gt = getGameTime()
        if gt then
            timestamp = string.format("[Day%d %02d:%02d] ",
                gt:getNightsSurvived(),
                gt:getHour(),
                gt:getMinutes())
        end
    end
    print("[BEDRESPAWN][" .. tag .. "] " .. timestamp .. tostring(msg))
end

function BedRespawn.LogError(msg)   BedRespawn.Log(1, msg) end
function BedRespawn.LogWarn(msg)    BedRespawn.Log(2, msg) end
function BedRespawn.LogInfo(msg)    BedRespawn.Log(3, msg) end
function BedRespawn.LogDebug(msg)   BedRespawn.Log(4, msg) end

---------------------------------------------------------------------------
-- GLOBAL MOD DATA HELPERS
---------------------------------------------------------------------------

--- Get the claims registry table (creates if missing).
--- In SP this is local; in MP the server is authoritative.
function BedRespawn.GetClaims()
    local data = ModData.getOrCreate(BedRespawn.DATA_KEY)
    return data
end

---------------------------------------------------------------------------
-- PLAYER ID HELPER
---------------------------------------------------------------------------

--- Returns a stable string ID for this player that survives death.
--- In MP: Steam ID (persists across characters).
--- In SP: fixed string "SP_LOCAL" since there's only one player.
function BedRespawn.GetPlayerID(player)
    if not player then return nil end
    if isClient() or isServer() then
        -- MP mode: use Steam ID (long integer, convert to string)
        local sid = player:getSteamID()
        if sid and sid ~= 0 then
            return tostring(sid)
        end
        -- Fallback to username if Steam ID unavailable
        local uname = player:getUsername()
        if uname then return "U_" .. uname end
    end
    -- SP mode
    return "SP_LOCAL"
end

---------------------------------------------------------------------------
-- TILE SAFETY CHECK
---------------------------------------------------------------------------

--- Check if a tile at (x, y, z) is safe to spawn a player on.
--- Returns true if the square exists, is standable, has a solid floor,
--- is not blocked by solid objects, and has no zombies on it.
function BedRespawn.IsTileSafe(x, y, z)
    local cell = getWorld():getCell()
    if not cell then return false end
    local sq = cell:getGridSquare(x, y, z)
    if not sq then return false end

    -- B42 preferred: canStand() was added in 42.13.0
    -- Wrap in pcall in case older builds don't have it
    local hasCanStand, canStand = pcall(function() return sq:canStand() end)
    if hasCanStand and not canStand then
        return false
    end

    -- Solid floor check
    local hasFloor, isFloor = pcall(function() return sq:isSolidFloor() end)
    if hasFloor and not isFloor then
        return false
    end

    -- Not inside a solid object
    if sq:isSolid() then return false end

    -- No zombies standing here
    local moving = sq:getMovingObjects()
    if moving then
        for i = 0, moving:size() - 1 do
            local obj = moving:get(i)
            if instanceof(obj, "IsoZombie") then
                return false
            end
        end
    end

    return true
end

--- Find a safe tile near (cx, cy, z) within radius.
--- Spirals outward from center. Returns x, y or nil, nil.
function BedRespawn.FindSafeTileNear(cx, cy, z, maxRadius)
    maxRadius = maxRadius or 5
    -- Check center first
    if BedRespawn.IsTileSafe(cx, cy, z) then
        return cx, cy
    end
    -- Spiral outward
    for radius = 1, maxRadius do
        for dx = -radius, radius do
            for dy = -radius, radius do
                if math.abs(dx) == radius or math.abs(dy) == radius then
                    if BedRespawn.IsTileSafe(cx + dx, cy + dy, z) then
                        return cx + dx, cy + dy
                    end
                end
            end
        end
    end
    return nil, nil
end

---------------------------------------------------------------------------
-- BED DETECTION
---------------------------------------------------------------------------

--- Check if an IsoObject is a bed.
--- Returns the BedType string or nil.
--- Uses obj:getProperties() with :has() / :get() — the same API the
--- vanilla ISWorldObjectContextMenu uses in B42 (42.16.1).
function BedRespawn.GetBedType(obj)
    if not obj then return nil end
    local sprite = obj:getSprite()
    if not sprite then return nil end
    local spriteName = sprite:getName()
    if not spriteName then return nil end
    -- Filter by sprite name BEFORE touching PropertyContainer methods.
    -- Avoids calling property methods on non-bed objects (floors, walls).
    if not string.find(spriteName, "furniture_bedding") then return nil end
    -- B42 uses obj:getProperties() with :has()/:get() — NOT sprite:getProperties()
    -- and NOT :Is()/:Val() which are broken B41 methods.
    local props = obj:getProperties()
    if not props then return nil end
    local val = props:get("BedType")
    if val and val ~= "" then return val end
    return nil
end

BedRespawn.LogInfo("BedRespawn shared module loaded v" .. BedRespawn.VERSION)
