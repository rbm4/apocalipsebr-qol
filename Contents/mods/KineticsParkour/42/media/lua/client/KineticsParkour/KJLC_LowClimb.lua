-- KINETICS - Parkour: low climb. The climb key next to a waist-high object (counter, crate, air
-- conditioning unit) puts both hands on it and climbs on top.
--
-- The game has no floor up there: nothing in Project Zomboid can stand on a tile object. The character
-- is held on top by this file instead, at the clip's own height (0.39 of a floor), and comes back down
-- the moment it is moved or the climb key is pressed again. While up there the character is still on the
-- same tile as the object, so zombies can reach it: standing on something is for looking and for show,
-- it is not cover.
--
-- Key or button press only, never at a run: running at the same object slides across it instead.
require "KineticsParkour/KJLC_Core"
require "KineticsParkour/KJLC_Action"
require "KineticsParkour/KJLC_HoodSlide"

local function safe(f)
    local ok, v = pcall(f)
    if ok then return v end
    return nil
end
--- A waist-high object: blocks walking but not sight, and is not a full-height wall or solid
--  (the same test as the object slide, KJLC_HoodSlide.lua).
local lowObject = KJLC.lowObject

local function checkLow(player, sq, d, maxDist)
    local cell = getCell()
    local x, y, z = sq:getX(), sq:getY(), sq:getZ()
    local T = cell:getGridSquare(x + d.dx, y + d.dy, z)
    if not lowObject(T) then return nil, "nolow", "no low object in front" end
    local line
    if d.key == "N" then line = y elseif d.key == "S" then line = y + 1 elseif d.key == "W" then line = x else line = x + 1 end
    local along = (d.axis == "x") and player:getX() or player:getY()
    local dist = (line - along) * d.s
    if dist < 0 or dist > maxDist then return nil, "far", string.format("object %.2f tiles away (max %.2f)", dist, maxDist) end
    -- nothing on the edge between the player and the object, and nothing over the object
    if safe(function() return sq:isWallTo(T) end) or safe(function() return sq:isWindowTo(T) end)
        or safe(function() return sq:isDoorTo(T) end) then
        return nil, "lowno", "a wall, window or door before the object"
    end
    local U = cell:getGridSquare(x + d.dx, y + d.dy, z + 1)
    if U and KJLC.solid(U) then return nil, "lowno", "a floor right above the object" end
    local base = (d.axis == "x") and y or x
    local mid = base + 0.5
    local nearX, nearY
    if d.axis == "x" then nearX, nearY = line, mid else nearX, nearY = mid, line end
    return { kind = "low", anim = "KJLC_LowClimb", z = z, dist = dist, nearX = nearX, nearY = nearY,
             dx = d.dx, dy = d.dy, sq = sq, top = T },
           nil, string.format("OK low object %.2f tiles away", dist)
end

--- Look for a waist-high object to climb onto, in the tile direction the player faces.
function KJLC.findLowObject(player, maxDist, minAlign, verbose)
    if not player or player:isDead() or player:getVehicle() then return nil, "nolow" end
    -- 1.2.18: every faced edge (facing a tile diagonal, the object can be on either side)
    local res, why = KJLC.firstFaced(player, minAlign, maxDist, checkLow, "nolow", "low object", verbose)
    return res, why
end

--- 1.2.5: is the low object the climb key would climb onto a container (shelf, counter, crate, fridge)?
--  Then Viewpoint's quick loot gets the press first (KJLC_Core hookJoypad).
function KJLC.lootAhead(player)
    local low = KJLC.findLowObject(player, KJLC.cfg.keyDist, math.cos(KJLC.cfg.keyAngle * 0.0174533) - 1e-3, false)
    local T = low and low.top
    if not T then return false end
    local objs = safe(function() return T:getObjects() end)
    if not objs then return false end
    for i = 0, objs:size() - 1 do
        local o = objs:get(i)
        if o and (safe(function() return o:getContainerCount() end) or 0) > 0 then return true end
    end
    return false
end

-- ---------------------------------------------------------------- perched on top
-- The player is kept at the clip's end position and height. Any movement input, the climb key, or
-- anything that interrupts (damage, another action, the game putting the player elsewhere) lets go and
-- the character steps back down to the ground.
local perch = {}

function KJLC.isPerched(player) return perch[player] ~= nil end

function KJLC.unperch(player, why)
    if not perch[player] then return end
    perch[player] = nil
    KJLC.hold(player, false)
    pcall(function() player:setbFalling(false) end)
    pcall(function() player:setFallTime(0) end)
    pcall(function() player:setZ(math.floor(player:getZ())) end)
    pcall(function() player:setCurrentSquareFromPosition() end)
    KJLC.log("stepped down off the object (" .. tostring(why) .. ")")
end

local function perchUpdate(player)
    local p = perch[player]
    if not p then return end
    if player:isDead() or player:getVehicle() then KJLC.unperch(player, "no longer able to stand there") return end
    -- moved away, or told to move: come down
    if player:isPlayerMoving() or math.abs(player:getX() - p.x) > 0.45 or math.abs(player:getY() - p.y) > 0.45 then
        KJLC.unperch(player, "moved")
        return
    end
    KJLC.hold(player, true)
    pcall(function() player:setbFalling(false) end)
    pcall(function() player:setFallTime(0) end)
    pcall(function() player:setZ(p.z) end)
end
Events.OnPlayerUpdate.Add(function(player)
    if player and player:isLocalPlayer() then pcall(perchUpdate, player) end
end)

-- ---------------------------------------------------------------- the action
KJLCLowClimbAction = KJLCHoodSlideAction:derive("KJLCLowClimbAction")
local C = KJLCLowClimbAction

--- The clip starts a little under half a tile from the object; the player may press further back, so the
--  part of the path before the object is scaled to the real distance (no snap at the start).
function C:placeAt(pct)
    local a, zf = self:pathAt(pct)
    local L = self.ledge
    local s
    if a >= 0 then
        local a0 = self.path.a[1]
        s = (a0 and a0 > 0.01) and (-a * (L.dist / a0)) or -a
    else
        s = -a
    end
    local p = self.character
    KJLC.hold(p, true)
    pcall(function() p:setbFalling(false) end)
    pcall(function() p:setFallTime(0) end)
    KJLC.place(p, L.nearX + L.dx * s, L.nearY + L.dy * s, L.z + zf)
end

function C:finish()
    if self.phase == "done" then return end
    self.phase = "done"
    local p = self.character
    self:placeAt(1)
    if not self.wasNoClip then pcall(function() p:setNoClip(false) end) end
    pcall(function() p:getStats():remove(CharacterStat.ENDURANCE, KJLC.cfg.lowClimbCost or 0.05) end)
    KJLC.grantXp(p, self.ledge)
    -- stay on top until something moves the character off
    perch[p] = { x = p:getX(), y = p:getY(), z = p:getZ() }
    KJLC.log(string.format("standing on the object at %.2f floors", p:getZ() - math.floor(p:getZ())))
    self:forceComplete()
end
