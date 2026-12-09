-- KINETICS - Parkour: hood slide. Running into the side of a parked vehicle's hood (or pressing the climb
-- key there) slides the character across the hood to the other side.
--
-- Detection (KJLC.findHood): the vehicle's box comes from its script extents (world units: 1 = one
-- tile; x = width, z = length) and its physics transform (BaseVehicle.getWorldPos). The hood is the
-- front part of that box, cfg.hoodShare of its length, on the end where the engine is (the "Engine"
-- area of the EngineDoor part). The player has to stand beside that part, within reach of the side
-- face, facing across it, with a free square to land on at the other side.
--
-- Action (KJLCHoodSlideAction): the same mechanism as the climb. One clip (Bob_KJLC_HoodSlide) whose
-- bones are stored relative to a root path (KJLC_Path_KJLC_HoodSlide.lua); the action puts the player
-- on that path every tick, driven by the clip's own KJLC_Sync events. The root stays on the ground and
-- crosses the vehicle; the body rises onto the hood inside the clip. The clip was made for a hood
-- 1.436 tiles wide: the part of the path over the hood is stretched to the real width of the vehicle.
require "KineticsParkour/KJLC_Core"
require "KineticsParkour/KJLC_Action"

KJLC.HOOD = {
    CLIP_W = 1.4362,      -- hood width in the clip (tiles)
    SIDE_MARGIN = 0.30,   -- the slide line stays this far from the bumper and from the windshield (tiles)
    MIN_HOOD = 0.75,      -- shortest hood (tiles along the vehicle) that can be slid over
    MAX_SPEED = 2.0,      -- km/h: the vehicle has to be standing still
    SEARCH = 2,           -- squares around the player that are looked at for a vehicle
}

local function safe(f)
    local ok, v = pcall(f)
    if ok then return v end
    return nil
end

local v3a, v3b, v3c
local function vecs()
    if not v3a then v3a, v3b, v3c = Vector3f.new(), Vector3f.new(), Vector3f.new() end
    return v3a, v3b, v3c
end

--- The vehicle's frame on the ground: centre of its box, unit vectors forward and to its right,
--  half width, and the length range [zBack, zFront] of the box along forward (tiles).
local function vehicleFrame(v)
    local a, b, c = vecs()
    local script = v:getScript()
    if not script then return nil end
    local ext = script:getExtents()
    local ex, ez = ext:x(), ext:z()
    if not ex or not ez or ex <= 0.2 or ez <= 0.5 then return nil end
    local ox, oz = 0, 0
    local eo = safe(function() return script:getExtentsOffset() end)
    if eo then
        ox = safe(function() return eo:x() end) or 0
        oz = safe(function() return eo:y() end) or 0
    end
    v:getWorldPos(0, 0, 0, a)
    v:getWorldPos(0, 0, 1, b)
    v:getWorldPos(1, 0, 0, c)
    local fx, fy = b:x() - a:x(), b:y() - a:y()
    local sx, sy = c:x() - a:x(), c:y() - a:y()
    local fl, sl = math.sqrt(fx * fx + fy * fy), math.sqrt(sx * sx + sy * sy)
    if fl < 0.5 or sl < 0.5 then return nil end      -- on its side or nose up
    fx, fy, sx, sy = fx / fl, fy / fl, sx / sl, sy / sl
    return { cx = a:x() + sx * ox + fx * oz, cy = a:y() + sy * ox + fy * oz, z = a:z(),
             fx = fx, fy = fy, sx = sx, sy = sy, halfW = ex / 2, zBack = -ez / 2, zFront = ez / 2, len = ez }
end

--- Which end has the hood: +1 = the front of the box, -1 = the back. nil = no hood (no engine door).
local function hoodEnd(v, F)
    local part = safe(function() return v:getPartById("EngineDoor") end)
    if not part then return nil end
    local area = safe(function() return part:getArea() end)
    local c = area and safe(function() return v:getAreaCenter(area) end)
    if not c then return 1 end
    local lz = (c:getX() - F.cx) * F.fx + (c:getY() - F.cy) * F.fy
    if lz < 0 then return -1 end
    return 1
end

local function squareFree(x, y, z)
    local sq = getCell():getGridSquare(math.floor(x), math.floor(y), z)
    if not sq then return false, "no square there" end
    if safe(function() return sq:isSolid() end) or safe(function() return sq:isSolidTrans() end) then return false, "something solid there" end
    if safe(function() return sq:isFree(false) end) == false then return false, "square not free" end
    if not safe(function() return sq:getFloor() end) then return false, "no floor there" end
    return true
end

--- Check one vehicle. Returns a slide table, or nil plus a reason id and a debug line.
local function checkVehicle(player, v, maxDist, minAlign)
    if safe(function() return v:getDriver() end) then return nil, "hoodmoving", "someone is driving it" end
    local sp = safe(function() return v:getCurrentSpeedKmHour() end) or 0
    if math.abs(sp) > KJLC.HOOD.MAX_SPEED then return nil, "hoodmoving", string.format("vehicle moving (%.1f km/h)", sp) end
    if (safe(function() return v:getUpVectorDot() end) or 1) < 0.9 then return nil, "nohood", "vehicle not upright" end
    local F = vehicleFrame(v)
    if not F then return nil, "nohood", "no usable vehicle box" end
    local e = hoodEnd(v, F)
    if not e then return nil, "nohood", "no engine door (trailer?)" end

    local px, py = player:getX(), player:getY()
    local lx = (px - F.cx) * F.sx + (py - F.cy) * F.sy          -- + = the vehicle's right side
    local lz = ((px - F.cx) * F.fx + (py - F.cy) * F.fy) * e    -- + = toward the hood end
    local hoodLen = math.max(0, math.min(0.6, KJLC.cfg.hoodShare or 0.26)) * F.len
    if hoodLen < KJLC.HOOD.MIN_HOOD then return nil, "nohood", string.format("hood only %.2f tiles long", hoodLen) end
    local z1 = F.len / 2                                        -- bumper end of the hood
    local z0 = z1 - hoodLen                                     -- windshield end
    if lz < z0 or lz > z1 then return nil, "nohood", string.format("beside the cabin or past the bumper (%.2f, hood %.2f to %.2f)", lz, z0, z1) end
    local side = (lx >= 0) and 1 or -1
    local dist = math.abs(lx) - F.halfW
    if dist < -0.05 then return nil, "nohood", "inside the vehicle box" end
    if dist > maxDist then return nil, "far", string.format("hood side %.2f tiles away (max %.2f)", dist, maxDist) end
    -- the direction across the hood, away from the player's side
    local dx, dy = -side * F.sx, -side * F.sy
    local fwd = player:getForwardDirection()
    local align = fwd:getX() * dx + fwd:getY() * dy
    if align < minAlign then return nil, "far", string.format("not facing across the hood (%.2f)", align) end

    -- the slide line: where the player is along the hood, kept away from the bumper and the windshield
    local m = math.min(KJLC.HOOD.SIDE_MARGIN, hoodLen / 2 - 0.05)
    local along = math.max(z0 + m, math.min(z1 - m, lz)) * e
    local nearX = F.cx + F.fx * along + F.sx * side * F.halfW
    local nearY = F.cy + F.fy * along + F.sy * side * F.halfW
    local P = KJLC.PATHS and KJLC.PATHS["KJLC_HoodSlide"]
    local width = 2 * F.halfW
    local endS = width + 1.2
    if P then endS = width + math.max(0, -P.a[#P.a] - KJLC.HOOD.CLIP_W) end
    local z = math.floor(player:getZ())
    -- the whole run-out, every half tile from the far side of the vehicle to where the clip ends: free
    -- ground, no other vehicle, and no wall or fence across it
    local cellH, prevSq = getCell(), nil
    local step = width + 0.35
    while step <= endS + 0.01 do
        local okS, whyS = squareFree(nearX + dx * step, nearY + dy * step, z)
        if not okS then return nil, "hoodblocked", string.format("%.1f tiles across: %s", step, tostring(whyS)) end
        local sqS = cellH:getGridSquare(math.floor(nearX + dx * step), math.floor(nearY + dy * step), z)
        local other = sqS and safe(function() return sqS:getVehicleContainer() end)
        if other and other ~= v then return nil, "hoodblocked", "another vehicle on the far side" end
        if prevSq and sqS and prevSq ~= sqS and (safe(function() return prevSq:isBlockedTo(sqS) end)
            or safe(function() return prevSq:isWallTo(sqS) end)) then
            return nil, "hoodblocked", "a wall or fence across the run-out"
        end
        prevSq = sqS
        step = step + 0.5
    end

    return { kind = "hood", anim = "KJLC_HoodSlide", vehicle = v, z = z, dist = dist, align = align,
             nearX = nearX, nearY = nearY, dx = dx, dy = dy, width = width, sq = player:getCurrentSquare() },
           nil, string.format("OK hood %.2f tiles wide, %.2f long, side %.2f away", width, hoodLen, dist)
end

--- Look for a hood to slide over. Returns the slide table, or nil plus a reason id.
function KJLC.findHood(player, maxDist, minAlign, verbose)
    if not player or player:isDead() or player:getVehicle() then return nil, "nocar" end
    -- vehicles standing on the squares around the player (a vehicle is on every square its box touches)
    local cell = getCell()
    local px, py, pz = math.floor(player:getX()), math.floor(player:getY()), math.floor(player:getZ())
    local seen, list = {}, {}
    for ox = -KJLC.HOOD.SEARCH, KJLC.HOOD.SEARCH do
        for oy = -KJLC.HOOD.SEARCH, KJLC.HOOD.SEARCH do
            local sq = cell:getGridSquare(px + ox, py + oy, pz)
            local v = sq and safe(function() return sq:getVehicleContainer() end)
            if v and not seen[v] then seen[v] = true; list[#list + 1] = v end
        end
    end
    local best, bestWhy = nil, "nocar"
    for _, v in ipairs(list) do
        do
            local ok, hood, why, info = pcall(checkVehicle, player, v, maxDist, minAlign)
            if not ok then
                if verbose then KJLC.log("  vehicle check error: " .. tostring(hood)) end
            else
                if verbose then
                    KJLC.log(string.format("  vehicle %s: %s", tostring(safe(function() return v:getScript():getName() end)), tostring(info)))
                end
                if hood and (not best or hood.dist < best.dist) then best = hood end
                if not hood and why and bestWhy == "nocar" then bestWhy = why end
                if not hood and why == "hoodblocked" then bestWhy = why end
            end
        end
    end
    if best then return best end
    return nil, bestWhy
end

-- ---------------------------------------------------------------- slide over low objects
-- Sprinting at a waist-high object (counter, desk, crate: squares the game marks "solidtrans", which
-- block walking but not sight) slides across it with the same clip, if the object is at most
-- cfg.objectSlideTiles tiles deep and the square behind it is free. The slide line follows one of the
-- four tile directions, the one the player faces.
local function flag(sq, name)
    local f = IsoFlagType[name]
    if not (sq and f) then return false end
    return safe(function() return sq:has(f) end) == true
end
local function lowObject(sq)
    if not sq then return false end
    if flag(sq, "solid") then return false end                 -- full-height: not something to slide over
    if safe(function() return sq:isSolid() end) then return false end
    return flag(sq, "solidtrans") or safe(function() return sq:isSolidTrans() end) == true
end
KJLC.lowObject = lowObject           -- also the low climb's test (KJLC_LowClimb.lua)
--- A wall, window, door or fence on the edge between two neighbouring squares a -> b in direction d.
local function edgeClosed(a, b, d)
    if not a or not b then return true end
    if safe(function() return a:isWallTo(b) end) or safe(function() return a:isWindowTo(b) end)
        or safe(function() return a:isDoorTo(b) end) then return true end
    local owner, sfx
    if d.key == "N" or d.key == "W" then owner, sfx = a, (d.key == "N") and "N" or "W"
    else owner, sfx = b, (d.key == "S") and "N" or "W" end
    if flag(owner, "Hoppable" .. sfx) or flag(owner, "collide" .. sfx) or flag(owner, "Wall" .. sfx) or flag(owner, "WallNW") then return true end
    return false
end

local function checkObject(player, sq, d, maxDist)
    local cell = getCell()
    local x, y, z = sq:getX(), sq:getY(), sq:getZ()
    local maxTiles = math.max(1, math.min(2, KJLC.cfg.objectSlideTiles or 2))
    local first = cell:getGridSquare(x + d.dx, y + d.dy, z)
    if not lowObject(first) then return nil, "noobject", "no low object in front" end
    -- the near side of the object: the tile line between the player's square and the object
    local line
    if d.key == "N" then line = y elseif d.key == "S" then line = y + 1 elseif d.key == "W" then line = x else line = x + 1 end
    local along = (d.axis == "x") and player:getX() or player:getY()
    local dist = (line - along) * d.s
    if dist < 0 or dist > maxDist then return nil, "far", string.format("object %.2f tiles away (max %.2f)", dist, maxDist) end
    if edgeClosed(sq, first, d) then return nil, "noobject", "a wall, window, door or fence before the object" end
    local depth, prev = 0, sq
    for k = 1, maxTiles + 1 do
        local S = cell:getGridSquare(x + d.dx * k, y + d.dy * k, z)
        if not S then return nil, "hoodblocked", "no square behind the object" end
        if k > 1 and edgeClosed(prev, S, d) then return nil, "hoodblocked", "a wall or fence across the object" end
        if lowObject(S) then
            depth = k
            if k > maxTiles then return nil, "hoodblocked", string.format("object deeper than %d tile(s)", maxTiles) end
        else
            break
        end
        prev = S
    end
    -- room to land and run out. The clip ends about 2 tiles past the far side; the two squares behind the
    -- object are needed, and a third one blocked (furniture, a wall) ends the move short of it (maxS)
    -- instead of carrying the body into it with collisions off
    local maxS
    for k = depth + 1, depth + 3 do
        local S = cell:getGridSquare(x + d.dx * k, y + d.dy * k, z)
        local P = cell:getGridSquare(x + d.dx * (k - 1), y + d.dy * (k - 1), z)
        local bad
        if not S or not KJLC.solid(S) or safe(function() return S:isSolid() end) or safe(function() return S:isSolidTrans() end)
            or safe(function() return S:isFree(false) end) == false or safe(function() return S:getVehicleContainer() end) then
            bad = string.format("no free square behind the object (tile %d)", k)
        elseif k > depth + 1 and edgeClosed(P, S, d) then
            bad = string.format("a wall behind the landing (tile %d)", k)
        end
        if bad then
            if k <= depth + 2 then return nil, "hoodblocked", bad end
            maxS = (k - 1) - 0.35
            break
        end
    end
    local base = (d.axis == "x") and y or x
    local lateral = (d.axis == "x") and player:getY() or player:getX()
    lateral = math.max(base + 0.3, math.min(base + 0.7, lateral))
    local nearX, nearY
    if d.axis == "x" then nearX, nearY = line, lateral else nearX, nearY = lateral, line end
    return { kind = "hood", object = true, anim = "KJLC_HoodSlide", z = z, dist = dist, nearX = nearX, nearY = nearY,
             dx = d.dx, dy = d.dy, width = depth, sq = sq, maxS = maxS },
           nil, string.format("OK object %d tile(s) deep, %.2f away%s", depth, dist, maxS and string.format(", ends %.2f past", maxS) or "")
end

--- Look for a low object to slide over, in the tile direction the player faces.
function KJLC.findSlideObject(player, maxDist, minAlign, verbose)
    if not player or player:isDead() or player:getVehicle() then return nil, "noobject" end
    -- 1.2.18: every faced edge (a diagonal run faces two)
    return KJLC.firstFaced(player, minAlign, maxDist, checkObject, "noobject", "object", verbose)
end

-- ---------------------------------------------------------------- the action
KJLCHoodSlideAction = KJLCClimbAction:derive("KJLCHoodSlideAction")
local H = KJLCHoodSlideAction

--- Distance along the slide line (tiles from the near side face, + = across) for a path value a.
function H:across(a)
    local W, w = KJLC.HOOD.CLIP_W, self.ledge.width
    if a >= 0 then return -a end
    if a >= -W then return (-a) * w / W end
    return w + (-a - W)
end

function H:placeAt(pct)
    local a = self:pathAt(pct)
    local L = self.ledge
    local s = self:across(self:shifted(a, pct))
    self.sNow = s
    local x, y = self:sideways(L.nearX + L.dx * s, L.nearY + L.dy * s, pct)
    KJLC.place(self.character, x, y, L.z)
end

function H:prepareVolume() end

function H:face()
    self.character:setForwardDirection(self.ledge.dx, self.ledge.dy)
end

function H:keepFacing()
    local f = self.character:getForwardDirection()
    if f:getX() * self.ledge.dx + f:getY() * self.ledge.dy < 0.98 then self:face() end
end

-- The player crosses the vehicle's collision box: collisions are off for the slide and back on at the
-- end, whatever ends it (finish, cancel, another action clearing the queue).
local ghosts = {}
local function noClip(p, on)
    pcall(function() p:setNoClip(on) end)
    if on then ghosts[p] = true else ghosts[p] = nil end
end
Events.OnTick.Add(function()
    for p in pairs(ghosts) do
        local ok, busy = pcall(KJLC.isClimbing, p)
        if not ok or not busy then
            pcall(function() p:setNoClip(false) end)
            ghosts[p] = nil
            KJLC.log("collisions back on (no slide running)")
        end
    end
end)

function H:start()
    local p = self.character
    -- the vehicle may have moved since the check (pushed, driven off). Object slides, the door barge
    -- and the window jump share this action and have no vehicle.
    local v = self.ledge.vehicle
    if v then
        local sp = safe(function() return v:getCurrentSpeedKmHour() end) or 0
        if math.abs(sp) > KJLC.HOOD.MAX_SPEED then
            KJLC.log("hood slide cancelled: the vehicle started moving")
            self.phase = "done"
            self:forceStop()
            return
        end
    end
    self.wasNoClip = safe(function() return p:isNoClip() end) == true
    if not self.wasNoClip then noClip(p, true) end
    KJLCClimbAction.start(self)
end

function H:finish()
    if self.phase == "done" then return end
    self.phase = "done"
    local p = self.character
    self:placeAt(self.early and self.pct or 1)
    if not self.wasNoClip then noClip(p, false) end
    pcall(function() p:getStats():remove(CharacterStat.ENDURANCE, KJLC.cfg.hoodSlideCost or 0.04) end)
    KJLC.grantXp(p, self.ledge)
    self:forceComplete()
end

local function release(self)
    if not self.wasNoClip then noClip(self.character, false) end
end
function H:stop() release(self); KJLCClimbAction.stop(self) end
function H:forceCancel() release(self); KJLCClimbAction.forceCancel(self) end
function H:perform() release(self); KJLCClimbAction.perform(self) end

function H:new(character, hood)
    local o = KJLCClimbAction.new(self, character, hood)
    o.lateral = nil
    o.zTop = nil
    return o
end
