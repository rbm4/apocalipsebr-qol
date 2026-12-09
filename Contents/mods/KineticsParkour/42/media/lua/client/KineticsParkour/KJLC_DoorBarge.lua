-- KINETICS - Parkour: door barge. Running or sprinting at a closed, unlocked door hits it with the
-- shoulder and goes through; the door opens at the hit (the game's own door toggle).
--
-- Barricaded and garage doors are never barged, nor a locked door the game would not open for this
-- player (the breaking of locked doors was removed in 1.1.1; since 1.2.13 a locked door the interact key
-- would open, from inside or with its key, is barged too: see opensFor). Never on a key press. The clip (Bob_KJLC_DoorBarge) carries a KJLC_Hit event on the frame the
-- shoulder reaches the door plane: that is when the door opens. The player is moved along the clip's
-- root path as in the other moves, with collisions off while passing the doorway.
-- The impact sound is kept low on purpose: one thump on the player at cfg.bargeVolume (0.35 of its normal
-- loudness). The game's own door-opening sound still plays as usual.
--
-- Which way the door swings: the game's door models swing to one fixed side. With ZombieBuddy, the mod's
-- Java part (DESENVOLVIMENTO/java, kjkp.DoorSwing) picks a mirrored model when ToggleDoor is called from
-- the other side, so the barged door swings away from the character; without it, the game's side.
require "KineticsParkour/KJLC_Core"
require "KineticsParkour/KJLC_Action"
require "KineticsParkour/KJLC_HoodSlide"

local function safe(f)
    local ok, v = pcall(f)
    if ok then return v end
    return nil
end

--- The door object on the edge between sq and its neighbour in direction d (nil if none).
local function doorOnEdge(sq, T, d)
    local owner, north
    if d.key == "N" then owner, north = sq, true
    elseif d.key == "S" then owner, north = T, true
    elseif d.key == "W" then owner, north = sq, false
    else owner, north = T, false end
    if not owner then return nil end
    local list = safe(function() return owner:getSpecialObjects() end)
    if not list then return nil end
    for i = 0, list:size() - 1 do
        local o = list:get(i)
        local isDoor = instanceof(o, "IsoDoor") or (instanceof(o, "IsoThumpable") and safe(function() return o:isDoor() end) == true)
        -- 1.2.4: only doors are asked their side. isNorth() exists on IsoDoor and IsoThumpable; asking every
        -- special object (curtains, barricades, broken window bits) failed inside pcall, and the game printed
        -- a full Lua stack trace each frame while running at a broken window (168 in one run).
        if isDoor and safe(function() return o:isNorth() end) == north then return o end
    end
    return nil
end

--- A garage door segment (IsoDoor.getGarageDoorIndex, or the GarageDoor sprite property).
local function garageDoor(door)
    local idx = safe(function() return IsoDoor.getGarageDoorIndex(door) end)
    if type(idx) == "number" and idx ~= -1 then return true end
    local props = safe(function() return door:getProperties() end)
    if props and safe(function() return props:has("GarageDoor") end) == true then return true end
    local sp = safe(function() return door:getSprite():getProperties() end)
    if sp and safe(function() return sp:has("GarageDoor") end) == true then return true end
    return false
end

--- Would the game open this door for this player right now? (1.2.13)
--  Until 1.2.12 any door with its lock flag set was refused. But the game itself opens many of those:
--  a house door is unlocked when it is opened from inside the building, and a door whose key the player
--  carries is unlocked on the spot (IsoDoor.ToggleDoorActual, IsoThumpable.ToggleDoorActual). The barge
--  opens the door through that same call, so it follows the same rule: it works wherever the interact
--  key would open the door, and only there. a, b: the two squares the door stands between.
local function opensFor(player, door, a, b)
    local byKey = safe(function() return door:isLockedByKey() end) == true
    local locked = byKey or safe(function() return door:isLocked() end) == true
    local keyId = safe(function() return door:getKeyId() end)
    local hasKey = type(keyId) == "number" and keyId ~= -1
        and safe(function() return player:getInventory():haveThisKeyId(keyId) end) ~= nil
    local psq = safe(function() return player:getCurrentSquare() end)
    if instanceof(door, "IsoDoor") then
        -- a lock added by another mod (mod data CustomLock) only opens with the key
        if safe(function() return door:getModData().CustomLock end) == true and not hasKey then return false end
        if not locked then return true end
        local forced = safe(function() return door:getProperties():has("forceLocked") end) == true
        if not forced and psq and safe(function() return player:isOutside() end) == false then
            local room = safe(function() return psq:getRoom() end)
            if room == safe(function() return a:getRoom() end) or room == safe(function() return b:getRoom() end) then
                return true                     -- opened from inside: the game unlocks it
            end
        end
        return hasKey
    end
    -- a player-built door: its lock only holds against someone standing outdoors
    if not locked then return true end
    if psq and safe(function() return psq:has(IsoFlagType.exterior) end) ~= true then return true end
    return byKey and hasKey
end

local function checkDoor(player, sq, d, maxDist)
    local cell = getCell()
    local x, y, z = sq:getX(), sq:getY(), sq:getZ()
    local T = cell:getGridSquare(x + d.dx, y + d.dy, z)
    if not T then return nil, "nodoor", "no square in front" end
    local door = doorOnEdge(sq, T, d)
    if not door then return nil, "nodoor", "no door on this edge" end
    if safe(function() return door:IsOpen() end) then return nil, "nodoor", "the door is open" end
    if safe(function() return door:isBarricaded() end) then return nil, "doorno", "the door is barricaded" end
    if garageDoor(door) then return nil, "nodoor", "a garage door" end
    local line
    if d.key == "N" then line = y elseif d.key == "S" then line = y + 1 elseif d.key == "W" then line = x else line = x + 1 end
    local along = (d.axis == "x") and player:getX() or player:getY()
    local dist = (line - along) * d.s
    if dist < 0.15 or dist > maxDist then return nil, "far", string.format("door %.2f tiles away (0.15 to %.2f)", dist, maxDist) end
    if not opensFor(player, door, sq, T) then return nil, "doorno", "the door is locked" end
    -- room on the other side. The clip runs 4 tiles past the door, but the body is through and running
    -- again 1.2 tiles past it, so only the 2 squares behind the door must be free (a corridor or a small
    -- room is enough). Further on, the first blocked square ends the move short of it (ledge.maxS, see
    -- KJLCClimbAction:update) instead of carrying the body into it with collisions off.
    local prev, maxS = T, nil
    for k = 1, 4 do
        local S = cell:getGridSquare(x + d.dx * k, y + d.dy * k, z)
        local bad
        if not S or not KJLC.solid(S) or safe(function() return S:isSolid() end) or safe(function() return S:isSolidTrans() end) then
            bad = string.format("no free square behind the door (tile %d)", k)
        elseif k > 1 and (safe(function() return prev:isWallTo(S) end) or safe(function() return prev:isDoorTo(S) end)
            or safe(function() return prev:isWindowTo(S) end)) then
            bad = string.format("a wall or another door right behind (tile %d)", k)
        end
        if bad then
            if k <= 2 then return nil, "doorno", bad end
            maxS = (k - 1) - 0.35
            break
        end
        prev = S
    end
    -- through the middle of the doorway
    local base = (d.axis == "x") and y or x
    local mid = base + 0.5
    local nearX, nearY
    if d.axis == "x" then nearX, nearY = line, mid else nearX, nearY = mid, line end
    -- where the player is across the doorway: eased to the middle during the run-up instead of a snap
    local lat = (d.axis == "x") and player:getY() or player:getX()
    local latOff = math.max(-0.4, math.min(0.4, lat - mid))
    return { kind = "hood", door = door, anim = "KJLC_DoorBarge", z = z, dist = dist, nearX = nearX, nearY = nearY,
             dx = d.dx, dy = d.dy, width = KJLC.HOOD.CLIP_W, sq = sq, far = T, maxS = maxS, latOff = latOff },
           nil, string.format("OK door %.2f away, opens%s", dist, maxS and string.format(", ends %.2f past", maxS) or "")
end

--- Look for a closed door to barge, in the tile direction(s) the player faces.
--  1.2.16: every direction within the angle is looked at, the best-facing one first. A run along a tile
--  diagonal (one movement key in the game's isometric view) faces two edges equally, and the door can be
--  on either of them. Returns the first door that can be barged; otherwise the refusal of a door that was
--  found (locked, no room behind) rather than "no door" from the other edge.
function KJLC.findDoor(player, maxDist, minAlign, verbose)
    if not player or player:isDead() or player:getVehicle() then return nil, "nodoor" end
    return KJLC.firstFaced(player, minAlign, maxDist, checkDoor, "nodoor", "door", verbose)
end

-- ---------------------------------------------------------------- the action
KJLCDoorBargeAction = KJLCHoodSlideAction:derive("KJLCDoorBargeAction")
local D = KJLCDoorBargeAction

--- The path is in plain tiles here: no hood to stretch over. The run-up before the door is shifted to
--  where the player really is by KJLCClimbAction:shifted.
function D:across(a) return -a end

local function quietSound(player, name, volume)
    if not name or name == "" then return end
    pcall(function()
        local em = player:getEmitter()
        local id = em:playSound(name)
        em:setVolume(id, volume)
    end)
end

--- The frame the shoulder reaches the door: open it.
function D:hit()
    if self.hitDone then return end
    self.hitDone = true
    local p, door = self.character, self.ledge.door
    local vol = math.max(0, math.min(1, KJLC.cfg.bargeVolume or 0.35))
    if safe(function() return door:IsOpen() end) then return end      -- someone opened it meanwhile
    -- locked since the check (another player, a script): the shoulder just thumps it
    if not opensFor(p, door, self.ledge.sq, self.ledge.far) then
        quietSound(p, safe(function() return door:getThumpSound() end) or "DoorIsBlocked", vol)
        KJLC.log("door barge: the door was locked meanwhile, it stays shut")
        return
    end
    quietSound(p, safe(function() return door:getThumpSound() end) or "DoorIsBlocked", vol)
    pcall(function() door:ToggleDoor(p) end)
    pcall(function() addSound(p, p:getX(), p:getY(), p:getZ(), 8, 8) end)
    KJLC.log("door barge: door opened")
end

function D:animEvent(event, parameter)
    if event == "KJLC_Hit" then self:hit() return end
    KJLCClimbAction.animEvent(self, event, parameter)
end

function D:update()
    KJLCClimbAction.update(self)
    -- the hit event is near 19 % of the clip (path.hitPct = its fallback, set by endwarp.py): if it was missed, the door still opens before the body reaches it
    if not self.hitDone and self.phase == "climb" and (self.pct or 0) >= ((self.path and self.path.hitPct) or 0.22) then self:hit() end
end

function D:finish()
    if self.phase == "done" then return end
    if not self.hitDone then self:hit() end
    self.phase = "done"
    local p = self.character
    self:placeAt(self.early and self.pct or 1)
    if not self.wasNoClip then pcall(function() p:setNoClip(false) end) end
    pcall(function() p:getStats():remove(CharacterStat.ENDURANCE, KJLC.cfg.bargeCost or 0.05) end)
    KJLC.grantXp(p, self.ledge)
    self:forceComplete()
end
