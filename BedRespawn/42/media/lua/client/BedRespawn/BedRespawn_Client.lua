--[[
    BedRespawn - Client Module
    Runs in: media/lua/client/
    
    Responsibilities:
    - Adds "Claim as Respawn Bed" right-click option on bed objects
    - Tracks player death via OnPlayerDeath
    - On respawn (OnCreatePlayer), requests spawn coordinates from server
    - Receives SpawnAt command from server and teleports player
    - In SP: handles everything locally (no network commands needed)
    - Comprehensive debug logging for SP testing of MP-intended features
    
    SINGLEPLAYER DEBUG MODE:
    Since you can't easily test MP death/respawn in SP, this module includes
    a debug context menu option "Debug: Simulate Death + Respawn" that:
    1. Stores current claim data
    2. Logs what WOULD happen on death
    3. Teleports you to your claimed bed (simulating the respawn flow)
    This lets you verify the full claim->death->respawn pipeline in SP.
]]

require "BedRespawn/BedRespawn_Shared"

local BR = BedRespawn

-- Local state
local pendingRespawn = false   -- true after death, waiting for new character
local deathPlayerID  = nil     -- player ID captured at death time
local claimedBedInfo = nil     -- local cache: {x, y, z} for HUD feedback

---------------------------------------------------------------------------
-- IS MULTIPLAYER?
---------------------------------------------------------------------------
local function isMP()
    return isClient() or (isServer() and not isCoopHost())
end

---------------------------------------------------------------------------
-- CLAIM A BED (context menu callback)
---------------------------------------------------------------------------
local function onClaimBed(player, bedObj)
    if not player or not bedObj then
        BR.LogError("onClaimBed: nil player or bed")
        return
    end
    
    local sq = bedObj:getSquare()
    if not sq then
        BR.LogError("onClaimBed: bed has no square")
        return
    end
    
    local bx = sq:getX()
    local by = sq:getY()
    local bz = sq:getZ()
    local pid = BR.GetPlayerID(player)
    
    BR.LogInfo("Claiming bed at " .. bx .. "," .. by .. "," .. bz 
        .. " (playerID: " .. tostring(pid) .. ")")
    
    if isMP() then
        -- MP: send claim to server for authoritative storage
        sendClientCommand(player, BR.NET_MODULE, BR.CMD_CLAIM_BED, {
            playerID = pid,
            bedX = bx,
            bedY = by,
            bedZ = bz
        })
        BR.LogDebug("Sent ClaimBed command to server")
    else
        -- SP: store directly in GlobalModData
        local claims = BR.GetClaims()
        claims[pid] = {
            x = bx,
            y = by,
            z = bz,
            claimedBy = player:getUsername() or "Player",
            claimedAt = getGameTime():getWorldAgeHours()
        }
        BR.LogInfo("SP: Bed claim stored locally")
    end
    
    -- Cache locally for HUD feedback
    claimedBedInfo = { x = bx, y = by, z = bz }
    
    -- Visual feedback to player
    player:Say("Respawn point set!")
    BR.LogInfo("Bed claimed successfully at " .. bx .. "," .. by .. "," .. bz)
end

---------------------------------------------------------------------------
-- CLEAR CLAIM (context menu callback)
---------------------------------------------------------------------------
local function onClearClaim(player)
    if not player then return end
    local pid = BR.GetPlayerID(player)
    
    if isMP() then
        sendClientCommand(player, BR.NET_MODULE, BR.CMD_CLEAR_CLAIM, {
            playerID = pid
        })
    else
        local claims = BR.GetClaims()
        claims[pid] = nil
    end
    
    claimedBedInfo = nil
    player:Say("Respawn point cleared.")
    BR.LogInfo("Bed claim cleared for " .. tostring(pid))
end

---------------------------------------------------------------------------
-- CONTEXT MENU: Add options to beds
---------------------------------------------------------------------------
local function onFillWorldObjectContextMenu(playerNum, context, worldObjects, test)
    if not worldObjects or #worldObjects < 1 then return end
    if test and ISWorldObjectContextMenu and ISWorldObjectContextMenu.Test then 
        return true 
    end
    
    local player = getSpecificPlayer(playerNum)
    if not player then return end
    
    -- Search all objects on the clicked square for a bed
    local firstObj = worldObjects[1]
    if not firstObj then return end
    local sq = firstObj:getSquare()
    if not sq then return end
    
    local foundBed = nil
    local bedType = nil
    local objects = sq:getObjects()
    if not objects then return end
    
    for i = 0, objects:size() - 1 do
        local obj = objects:get(i)
        local bt = BR.GetBedType(obj)
        if bt then
            foundBed = obj
            bedType = bt
            break
        end
    end
    
    if not foundBed then return end
    
    BR.LogDebug("Found bed on right-click: type=" .. tostring(bedType) 
        .. " at " .. sq:getX() .. "," .. sq:getY() .. "," .. sq:getZ())
    
    -- Only allow "goodBed" and "averageBed" (not chairs/badBed)
    if bedType == "badBed" then
        BR.LogDebug("Skipping badBed (chairs) — not claimable")
        return
    end
    
    -- Add the claim option
    context:addOption("Set as Respawn Bed", player, onClaimBed, foundBed)
    
    -- If player already has a claim, show option to clear it
    local pid = BR.GetPlayerID(player)
    local claims = BR.GetClaims()
    if claims[pid] then
        local c = claims[pid]
        local label = "Clear Respawn Bed (" .. tonumber(c.x) .. "," .. tonumber(c.y) .. ")"
        context:addOption(label, player, onClearClaim)
    end
    
    -----------------------------------------------------------------
    -- SP DEBUG OPTIONS
    -----------------------------------------------------------------
    if getDebug() then
        context:addOption("[DEBUG] Simulate Death + Respawn", player, function(pl)
            BR.LogInfo("=== DEBUG: SIMULATING DEATH + RESPAWN ===")
            local testPid = BR.GetPlayerID(pl)
            local testClaims = BR.GetClaims()
            local testClaim = testClaims[testPid]
            
            if not testClaim then
                BR.LogWarn("DEBUG: No bed claimed — nothing to test")
                pl:Say("No bed claimed! Claim one first.")
                return
            end
            
            local tx = tonumber(testClaim.x)
            local ty = tonumber(testClaim.y)
            local tz = tonumber(testClaim.z)
            
            BR.LogInfo("DEBUG: Would respawn at " .. tx .. "," .. ty .. "," .. tz)
            BR.LogInfo("DEBUG: Finding safe tile near bed...")
            
            local sx, sy = BR.FindSafeTileNear(tx, ty, tz, 5)
            if sx and sy then
                BR.LogInfo("DEBUG: Safe tile found at " .. sx .. "," .. sy .. "," .. tz)
                BR.LogInfo("DEBUG: Teleporting player to simulate respawn...")
                
                -- Execute the same teleport logic as real respawn
                doTeleport(pl, sx, sy, tz)
                
                pl:Say("DEBUG: Teleported to respawn bed!")
            else
                BR.LogError("DEBUG: No safe tile found near bed!")
                pl:Say("DEBUG: No safe tile near bed!")
            end
        end)
        
        context:addOption("[DEBUG] Log All Claims", player, function(pl)
            BR.LogInfo("=== DEBUG: ALL BED CLAIMS ===")
            local allClaims = BR.GetClaims()
            local count = 0
            for k, v in pairs(allClaims) do
                BR.LogInfo("  Player " .. tostring(k) .. " -> bed at " 
                    .. tonumber(v.x) .. "," .. tonumber(v.y) .. "," .. tonumber(v.z)
                    .. " (claimed by: " .. tostring(v.claimedBy) .. ")")
                count = count + 1
            end
            if count == 0 then
                BR.LogInfo("  (no claims)")
            end
            BR.LogInfo("=== END CLAIMS (" .. count .. " total) ===")
            pl:Say("Logged " .. count .. " claims to debug log")
        end)
    end
end

Events.OnFillWorldObjectContextMenu.Add(onFillWorldObjectContextMenu)

---------------------------------------------------------------------------
-- TELEPORT HELPER
---------------------------------------------------------------------------

--- Teleport a player to (x, y, z) using vanilla teleportTo().
--- This is the same method vanilla uses for safehouse teleport,
--- admin teleport, and debug teleport. Handles position, grid square,
--- interpolation, and MP sync internally.
function doTeleport(player, x, y, z)
    -- Safety guard: never teleport a player that isn't fully initialized.
    if not player:getUsername() or player:getUsername() == "" then
        BR.LogError("doTeleport: player not ready (username nil/empty) — aborting")
        return false
    end
    if not player:getCurrentSquare() then
        BR.LogError("doTeleport: player has no square — aborting")
        return false
    end

    BR.LogInfo("Teleporting " .. tostring(player:getUsername())
        .. " to " .. x .. "," .. y .. "," .. z)

    -- teleportTo is the vanilla method used by admin panel, safehouse list,
    -- and debug tools. It handles position, grid square, MP sync internally.
    player:teleportTo(x + 0.5, y + 0.5, z)

    BR.LogInfo("Teleport complete")
    return true
end

---------------------------------------------------------------------------
-- DEATH TRACKING
---------------------------------------------------------------------------

local function onPlayerDeath(player)
    BR.LogInfo("=== PLAYER DEATH DETECTED ===")
    
    local pid = BR.GetPlayerID(player)
    BR.LogInfo("Died player ID: " .. tostring(pid))
    BR.LogInfo("Death location: " .. player:getX() .. "," .. player:getY() .. "," .. player:getZ())
    
    local claims = BR.GetClaims()
    local claim = claims[pid]
    if claim then
        BR.LogInfo("Player HAS a bed claim at " 
            .. tonumber(claim.x) .. "," .. tonumber(claim.y) .. "," .. tonumber(claim.z))
        BR.LogInfo("Will attempt to respawn there after new character creation")
    else
        BR.LogInfo("Player has NO bed claim — will spawn at default location")
    end
    
    -- Set flag for OnCreatePlayer to pick up
    pendingRespawn = true
    deathPlayerID = pid
end

Events.OnPlayerDeath.Add(onPlayerDeath)

---------------------------------------------------------------------------
-- RESPAWN HANDLING (OnCreatePlayer)
---------------------------------------------------------------------------
-- OnCreatePlayer fires every time a local player loads into the world.
-- This includes initial game start AND respawn after death in MP.
-- We need to distinguish: is this a respawn or first load?
--
-- IMPORTANT: We do NOT teleport here or during OnPlayerUpdate. The player
-- object is not fully initialized yet (Name:null crash). Instead we just
-- set a flag, and let the player fully spawn at the default location.
-- A separate OnTick handler waits for the player to be completely alive
-- in the world, THEN teleports — like old Minecraft servers that let you
-- spawn at world spawn then warp you to your bed.

local firstLoadDone = false

local function onCreatePlayer(playerIndex, player)
    -- PZEventDoc says OnCreatePlayer passes a single arg (the player).
    -- Some builds pass (playerIndex, player). Handle both:
    if not player then
        player = playerIndex
        playerIndex = 0
    end

    BR.LogDebug("OnCreatePlayer fired — playerIndex=" .. tostring(playerIndex))

    if not player then
        BR.LogError("OnCreatePlayer: player is nil!")
        return
    end

    -- On very first load, just mark that we've loaded and skip
    if not firstLoadDone then
        firstLoadDone = true
        BR.LogInfo("First OnCreatePlayer (initial game load) — no respawn action")

        -- In SP, also check if there's an existing claim (from previous session)
        if not isMP() then
            local pid = BR.GetPlayerID(player)
            local claims = BR.GetClaims()
            if claims[pid] then
                local c = claims[pid]
                claimedBedInfo = { x = tonumber(c.x), y = tonumber(c.y), z = tonumber(c.z) }
                BR.LogInfo("Loaded existing SP bed claim: "
                    .. claimedBedInfo.x .. "," .. claimedBedInfo.y .. "," .. claimedBedInfo.z)
            end
        end
        return
    end

    -- This is a respawn (not first load)
    BR.LogInfo("=== RESPAWN DETECTED (OnCreatePlayer after firstLoadDone) ===")

    local pid = deathPlayerID or BR.GetPlayerID(player)
    BR.LogDebug("Using player ID for claim lookup: " .. tostring(pid))

    if isMP() then
        -- MP: ask the server for our spawn coordinates
        -- Don't touch the player object here — it's not ready yet.
        -- The server response will be handled by onServerCommand,
        -- which queues coords for the OnTick handler to pick up.
        BR.LogInfo("MP: Sending RequestSpawn to server...")
        sendClientCommand(player, BR.NET_MODULE, BR.CMD_REQUEST_SPAWN, {
            playerID = pid
        })
    else
        -- SP: look up claim and queue coords for OnTick teleport
        BR.LogInfo("SP: Checking local claims for respawn...")
        local claims = BR.GetClaims()
        local claim = claims[pid]

        if claim then
            local bx = tonumber(claim.x)
            local by = tonumber(claim.y)
            local bz = tonumber(claim.z)

            BR.LogInfo("SP: Found claim at " .. bx .. "," .. by .. "," .. bz)

            -- Queue target coords — do NOT store the player reference,
            -- it may not be fully initialized. OnTick will look up the
            -- player fresh via getSpecificPlayer(0) once they're ready.
            BR._pendingTeleport = { x = bx, y = by, z = bz, startTime = getTimestampMs() }
            BR.LogInfo("SP: Teleport queued — waiting for player to fully load")
        else
            BR.LogInfo("SP: No bed claim found — default spawn location used")
        end
    end

    -- Reset death tracking
    pendingRespawn = false
    deathPlayerID = nil
end

Events.OnCreatePlayer.Add(onCreatePlayer)

---------------------------------------------------------------------------
-- DEFERRED TELEPORT via OnTick (Minecraft-server approach)
---------------------------------------------------------------------------
-- Instead of teleporting during OnPlayerUpdate (which fires during the
-- engine's initialization pipeline), we use OnTick which runs independently.
-- The player spawns at the default location, fully loads, world renders,
-- character initializes, name populates — then we teleport.
--
-- The player will briefly see themselves at the default spawn for ~2 seconds.
-- This is intentional and matches how Minecraft servers handled bed respawn.

local TELEPORT_DELAY_MS = 2000  -- wait 2 seconds of real time after spawn

local function onTickTeleport()
    if not BR._pendingTeleport then return end

    local data = BR._pendingTeleport

    -- Check if enough real time has passed
    local elapsed = getTimestampMs() - data.startTime
    if elapsed < TELEPORT_DELAY_MS then return end

    -- Get the player fresh — never use a stale reference from OnCreatePlayer
    local player = getSpecificPlayer(0)
    if not player then
        BR.LogDebug("Teleport waiting: getSpecificPlayer(0) returned nil...")
        return
    end

    -- Verify player is fully initialized
    if not player:getUsername() or player:getUsername() == "" then
        BR.LogDebug("Teleport waiting: username not ready (elapsed " .. elapsed .. "ms)...")
        return
    end
    if not player:getCurrentSquare() then
        BR.LogDebug("Teleport waiting: no current square (elapsed " .. elapsed .. "ms)...")
        return
    end

    -- Safety timeout: don't wait forever (30 seconds)
    if elapsed > 30000 then
        BR.LogError("Teleport timed out after " .. elapsed .. "ms — aborting")
        BR._pendingTeleport = nil
        return
    end

    -- Find a safe tile near the bed
    local sx, sy = BR.FindSafeTileNear(data.x, data.y, data.z, 5)
    local tx, ty = sx or data.x, sy or data.y
    if sx and sy then
        BR.LogInfo("Safe tile found at " .. tx .. "," .. ty .. "," .. data.z)
    else
        BR.LogWarn("No safe tile near bed, using bed coords directly")
    end

    -- Player is fully alive — teleport them
    BR.LogInfo("Executing teleport to " .. tx .. "," .. ty .. "," .. data.z
        .. " (after " .. elapsed .. "ms)")
    player:Say("Teleporting to your bed...")
    local success = doTeleport(player, tx, ty, data.z)
    if success then
        player:Say("Respawned at your bed!")
    end
    BR._pendingTeleport = nil
end

Events.OnTick.Add(onTickTeleport)

---------------------------------------------------------------------------
-- SERVER COMMAND HANDLER (MP: receive SpawnAt from server)
---------------------------------------------------------------------------

local function onServerCommand(module, command, args)
    if module ~= BR.NET_MODULE then return end
    
    BR.LogDebug("Client received server command: " .. tostring(command))
    
    if command == BR.CMD_SPAWN_AT then
        if not args then
            BR.LogError("SpawnAt: no args!")
            return
        end

        local bx = tonumber(args.x)
        local by = tonumber(args.y)
        local bz = tonumber(args.z)

        if not bx or not by or not bz then
            BR.LogError("SpawnAt: invalid coordinates in args")
            return
        end

        BR.LogInfo("MP: Received SpawnAt " .. bx .. "," .. by .. "," .. bz)

        -- Queue coords for the OnTick teleport handler.
        -- Do NOT look up the player here — it may not be ready yet.
        -- OnTick will get the player fresh via getSpecificPlayer(0)
        -- after enough real time has passed for full initialization.
        BR._pendingTeleport = { x = bx, y = by, z = bz, startTime = getTimestampMs() }
        BR.LogInfo("MP: Teleport queued — waiting for player to fully load")
        
    elseif command == BR.CMD_CLAIM_CONFIRM then
        if args then
            BR.LogInfo("Server confirmed bed claim at " 
                .. tonumber(args.x) .. "," .. tonumber(args.y) .. "," .. tonumber(args.z))
            claimedBedInfo = { 
                x = tonumber(args.x), 
                y = tonumber(args.y), 
                z = tonumber(args.z) 
            }
        end
        
    elseif command == BR.CMD_CLAIM_DENIED then
        BR.LogWarn("Server denied bed claim: " .. tostring(args and args.reason or "unknown"))
        local player = getSpecificPlayer(0)
        if player then
            player:Say("Could not set respawn point!")
        end
    end
end

Events.OnServerCommand.Add(onServerCommand)

---------------------------------------------------------------------------
-- GAME START: Initial logging
---------------------------------------------------------------------------
local function onGameStart()
    BR.LogInfo("=== BedRespawn Client Module Active ===")
    BR.LogInfo("Game mode: " .. (isMP() and "MULTIPLAYER" or "SINGLEPLAYER"))
    BR.LogInfo("Debug mode: " .. (getDebug() and "ON" or "OFF"))
    
    if getDebug() and not isMP() then
        BR.LogInfo("SP DEBUG: Right-click any bed for debug options:")
        BR.LogInfo("  - 'Set as Respawn Bed' — claim a bed")
        BR.LogInfo("  - '[DEBUG] Simulate Death + Respawn' — test the full flow")
        BR.LogInfo("  - '[DEBUG] Log All Claims' — dump claim registry")
    end
end

Events.OnGameStart.Add(onGameStart)

BR.LogInfo("BedRespawn client module loaded")
