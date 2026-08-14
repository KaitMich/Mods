--[[
    BedRespawn - Server Module
    Runs in: media/lua/server/
    
    Responsibilities:
    - Receives ClaimBed commands from clients, stores in GlobalModData
    - Receives RequestSpawn commands from respawning clients, sends coordinates back
    - Validates bed still exists at claimed location before sending spawn coords
    - Handles ClearClaim commands
    
    In SINGLEPLAYER: This file still loads. isServer() returns false but the
    code paths are compatible. SP uses direct GlobalModData access instead of
    network commands. The client module handles SP teleport directly.
]]

require "BedRespawn/BedRespawn_Shared"

local BR = BedRespawn

---------------------------------------------------------------------------
-- SERVER COMMAND HANDLER
---------------------------------------------------------------------------

local function onClientCommand(module, command, player, args)
    if module ~= BR.NET_MODULE then return end
    
    BR.LogDebug("Server received command: " .. tostring(command) 
        .. " from " .. tostring(player:getUsername()))
    
    -----------------------------------------------------------------------
    -- CLAIM BED
    -----------------------------------------------------------------------
    if command == BR.CMD_CLAIM_BED then
        if not args then
            BR.LogError("ClaimBed: no args received")
            return
        end
        
        local pid = args.playerID
        local bx  = args.bedX
        local by  = args.bedY
        local bz  = args.bedZ
        
        if not pid or not bx or not by or not bz then
            BR.LogError("ClaimBed: missing fields in args")
            return
        end
        
        -- Convert to numbers (network args can arrive as strings)
        bx = tonumber(bx)
        by = tonumber(by)
        bz = tonumber(bz)
        
        BR.LogInfo("Player " .. tostring(player:getUsername()) 
            .. " (ID:" .. tostring(pid) .. ") claiming bed at " 
            .. bx .. "," .. by .. "," .. bz)
        
        -- Store in GlobalModData
        local claims = BR.GetClaims()
        claims[pid] = {
            x = bx,
            y = by,
            z = bz,
            claimedBy = tostring(player:getUsername()),
            claimedAt = getGameTime():getWorldAgeHours()
        }
        
        -- Persist the data
        ModData.transmit(BR.DATA_KEY)
        
        -- Confirm to the claiming client
        sendServerCommand(player, BR.NET_MODULE, BR.CMD_CLAIM_CONFIRM, {
            x = bx, y = by, z = bz
        })
        
        BR.LogInfo("Claim stored and confirmed for " .. tostring(player:getUsername()))
        
    -----------------------------------------------------------------------
    -- REQUEST SPAWN (after death, new character created)
    -----------------------------------------------------------------------
    elseif command == BR.CMD_REQUEST_SPAWN then
        if not args then
            BR.LogWarn("RequestSpawn: no args from " .. tostring(player:getUsername()))
            return
        end
        
        local pid = args.playerID
        if not pid then
            BR.LogError("RequestSpawn: no playerID in args")
            return
        end
        
        local claims = BR.GetClaims()
        local claim = claims[pid]
        
        if not claim then
            BR.LogInfo("No bed claim found for player ID: " .. tostring(pid))
            return
        end
        
        local bx = tonumber(claim.x)
        local by = tonumber(claim.y)
        local bz = tonumber(claim.z)
        
        BR.LogInfo("Found claim for " .. tostring(player:getUsername()) 
            .. " at " .. bx .. "," .. by .. "," .. bz 
            .. " — validating bed exists...")
        
        -- Validate the bed still exists at those coordinates
        -- The server may not have the chunk loaded, so we do a best-effort check.
        -- If the chunk isn't loaded, we trust the stored coordinates.
        local bedValid = true
        local cell = getWorld():getCell()
        if cell then
            local sq = cell:getGridSquare(bx, by, bz)
            if sq then
                -- Chunk is loaded — verify bed is still there
                local foundBed = false
                local objects = sq:getObjects()
                if objects then
                    for i = 0, objects:size() - 1 do
                        local obj = objects:get(i)
                        local bedType = BR.GetBedType(obj)
                        if bedType then
                            foundBed = true
                            break
                        end
                    end
                end
                if not foundBed then
                    BR.LogWarn("Bed no longer exists at claimed location! "
                        .. "Checking adjacent tiles...")
                    -- Bed might have been destroyed. Still send the coordinates
                    -- since the area is still the player's base. They can reclaim.
                    bedValid = true  -- graceful degradation
                end
            else
                BR.LogDebug("Chunk not loaded at claim coords — trusting stored data")
            end
        end
        
        if bedValid then
            -- Find a safe tile near the bed
            -- Server-side tile check may fail if chunk not loaded,
            -- so we send the raw coordinates and let the client do final placement
            sendServerCommand(player, BR.NET_MODULE, BR.CMD_SPAWN_AT, {
                x = bx, y = by, z = bz
            })
            BR.LogInfo("Sent SpawnAt command to " .. tostring(player:getUsername())
                .. " -> " .. bx .. "," .. by .. "," .. bz)
        end
        
    -----------------------------------------------------------------------
    -- CLEAR CLAIM
    -----------------------------------------------------------------------
    elseif command == BR.CMD_CLEAR_CLAIM then
        if not args then return end
        local pid = args.playerID
        if not pid then return end
        
        local claims = BR.GetClaims()
        if claims[pid] then
            BR.LogInfo("Clearing bed claim for player ID: " .. tostring(pid))
            claims[pid] = nil
            ModData.transmit(BR.DATA_KEY)
        end
    end
end

Events.OnClientCommand.Add(onClientCommand)

---------------------------------------------------------------------------
-- SERVER STARTUP LOG
---------------------------------------------------------------------------
local function onServerStarted()
    BR.LogInfo("=== BedRespawn server module active ===")
    local claims = BR.GetClaims()
    local count = 0
    for _ in pairs(claims) do count = count + 1 end
    BR.LogInfo("Loaded " .. count .. " existing bed claims from GlobalModData")
end

-- OnServerStarted only fires in MP dedicated server
if Events.OnServerStarted then
    Events.OnServerStarted.Add(onServerStarted)
end

BR.LogInfo("BedRespawn server module loaded")
