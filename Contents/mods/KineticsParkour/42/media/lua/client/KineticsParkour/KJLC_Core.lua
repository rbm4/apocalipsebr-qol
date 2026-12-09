-- KINETICS - Parkour: jump to the edge, grab it and climb onto the floor one level up (ledge up),
-- or hang from an edge and drop one level (ledge-off).
-- Core: settings, ledge detection, triggers (key press and/or running into the wall).
--
-- Geometry (tiles), matching the exported clips (DESENVOLVIMENTO/tools/ledge_sequence.py):
--   clip A starts with the player START tiles from the wall face, on the floor below;
--   clip B starts with the player EDGE tiles past the wall face, on the top;
--   clip B ends with the player END tiles past the wall face (centre of the top tile).
-- Only flat tops exactly one floor up are climbable. Sloped tops and tops with a low wall or railing
-- on the edge are refused (the wall-run clips that covered them were removed in 0.6.0).
KJLC = KJLC or {}

-- Where the player stands at the start (tiles before the wall line) and where it lands on the top
-- (tiles past it), from the exported root paths (KJLC_Path_*.lua).
KJLC.GEO = { START = 0.64, EDGE = 0.04, END = 0.46 }

-- Every tunable value is here and in Options > Mods > KINETICS - Parkour (KJLC_Options.lua).
KJLC.cfg = {
    enabled = true,
    mode = 3,            -- 1 key or button press, 2 automatic when running into the wall, 3 both
    padButton = 1,       -- controller climb button: 1 A, 2 Y, 3 X, 4 B, 5 none
    key = Keyboard.KEY_K,
    autoNeed = 1,        -- 1 running or sprinting, 2 sprinting only
    autoDist = 0.70,     -- automatic: triggers this close to the wall face (tiles)
    autoAngle = 37,      -- automatic: largest angle between the run and the wall normal (degrees)
    runGrace = 0.7,      -- automatic: seconds the check keeps running after the run stops (bumping the wall)
    keyDist = 0.95,      -- key/button: farthest distance to the wall face (tiles)
    keyAngle = 90,       -- key/button: largest angle between facing and the wall normal (degrees)
    tops = 1,            -- 1 open sky above the top only, 2 any open ledge
    speed = 1.0,         -- animation speed multiplier
    minEndurance = 0.20, -- 0..1; below this the climb is refused
    enduranceCost = 0.10,-- endurance removed per climb (0..1)
    cooldown = 0.8,      -- seconds between two climb attempts
    chainLock = 2.0,     -- seconds after a move ends before the next one can start (no slide straight into another)
    heavyBlocks = true,  -- refuse while carrying more than the weight limit
    ledgeOff = true,     -- key/button on an open edge one level up: hang from it and drop to the ground
    ledgeOffCost = 0.05, -- endurance removed per ledge-off (0..1)
    railVault = true,    -- an edge with a low wall or railing on it: vault over it into the leap
    windowJump = true,   -- sprinting at a window: go through it and land in a roll (same level only)
    windowCost = 0.07,   -- endurance removed per window jump (0..1)
    lowClimb = true,     -- the climb key next to a waist-high object: climb on top of it
    lowClimbCost = 0.05, -- endurance removed per low climb (0..1)
    roofGap = true,      -- an open edge with another top at the same level 1 to 3 tiles away: jump across
    edgeLeap = true,     -- running off an open edge one or two levels up: leap, fall in an arc, land with a roll
    leapCost = 0.08,     -- endurance removed per leap (0..1)
    hoodSlide = true,    -- running into the side of a parked vehicle's hood (or the key there): slide across it
    hoodShare = 0.26,    -- share of the vehicle's length, from the bumper, that counts as the hood
    hoodSlideCost = 0.04,-- endurance removed per hood slide (0..1)
    directStart = true,  -- run-triggered moves play inside the run or sprint state, without stopping first
    doorBarge = true,    -- running or sprinting at a closed, unlocked door: open it with the shoulder
    bargeVolume = 0.35,  -- loudness of the impact sound (0..1 of its normal volume)
    bargeDist = 0.9,     -- the barge starts this close to the door (tiles)
    bargeCost = 0.05,    -- endurance removed per door barge (0..1)
    objectSlide = true,  -- running or sprinting at a waist-high object (counter, desk, crate): slide across it
    objectSlideTiles = 2,-- deepest object that can be slid over (tiles)
    notify = true,
    notifyPad = false,   -- 1.2.15: refusal messages also for a player on a controller (see KJLC.say)
    debug = true,        -- write every key-press check to console.txt
    skillLevels = false, -- Balance edition (1.2.6): each move needs the Nimble level of KJLC.NIMBLE
    -- 1.2.8, per move. "Needs" of the run-triggered moves: 1 the general setting (autoNeed), 2 running or
    -- sprinting, 3 sprinting only. The wall climb uses autoNeed itself; the window jump is always a sprint.
    leapNeed = 1, gapNeed = 1, hoodNeed = 1, objectNeed = 1, doorNeed = 1,
    -- 1.2.8, per move: refused over the weight limit (only while heavyBlocks is on). Keys: "heavy" .. KJLC.moveKey()
    heavyUp = true, heavyOff = true, heavyLeap = true, heavyGap = true, heavyWindow = true,
    heavyLow = true, heavyHood = true, heavyObject = true, heavyDoor = false,
    xpPerMove = 4.5,     -- Nimble XP for the first move at a spot (0 = none); repeats there give less (KJLC.grantXp)
}

-- Balance edition (user, 2026-12-03): Nimble level each clip needs while cfg.skillLevels is on.
-- The object slide plays the hood slide's clip, so it shares its level.
-- 1.2.9 (user, 2026-12-03): the first tier is Nimble 0, so a new character can start training Nimble by
-- parkour (every move gives XP, KJLC.grantXp).
KJLC.NIMBLE = {
    KJLC_LowClimb = 0, KJLC_HoodSlide = 0, KJLC_DoorBarge = 0,
    KJLC_LedgeUp = 2, KJLC_LedgeOff = 2, KJLC_Gap1 = 2, KJLC_WindowJump = 2,
    KJLC_Leap1 = 3, KJLC_RailLeap1 = 3, KJLC_Gap2 = 3,
    KJLC_Leap2 = 4, KJLC_RailLeap2 = 4, KJLC_Gap3 = 4,
}

local function gamePt()
    local ok, name = pcall(function() return tostring(Translator.getLanguage():name()) end)
    return ok and type(name) == "string" and string.find(name, "^PT") ~= nil
end
function KJLC.L(en, pt) if gamePt() then return pt end return en end

function KJLC.log(msg) print("[KineticsParkour] " .. tostring(msg)) end

--- A log line for something that can repeat every frame (a check that fails while running at a door):
--  the same text is written at most once every 2 seconds.
local rare = { msg = "", t = 0 }
function KJLC.logRare(msg)
    local t = getTimestampMs()
    if msg == rare.msg and t - rare.t < 2000 then return end
    rare.msg, rare.t = msg, t
    KJLC.log(msg)
end

local DIRS = {
    N = { key = "N", dx = 0, dy = -1, axis = "y", s = -1 },
    S = { key = "S", dx = 0, dy = 1, axis = "y", s = 1 },
    E = { key = "E", dx = 1, dy = 0, axis = "x", s = 1 },
    W = { key = "W", dx = -1, dy = 0, axis = "x", s = -1 },
}
KJLC.DIRS = DIRS

local function safe(fn)
    local ok, r = pcall(fn)
    if ok then return r end
    return nil
end

--- Balance edition: the Nimble level this clip needs and the level the player has, when the player is
--  short of it. nil when the option is off, the clip has no level, or the player has the level.
function KJLC.nimbleShort(player, anim)
    if not KJLC.cfg.skillLevels then return nil end
    local need = KJLC.NIMBLE[anim]
    if not need then return nil end
    local have = tonumber(safe(function() return player:getPerkLevel(Perks.Nimble) end)) or 0
    if have >= need then return nil end
    return need, have
end

--- Which move a found ledge table is: Up, Off, Leap (edge leap and railing vault), Gap, Window, Low,
--  Hood, Object or Door. The per-move settings are named after it (cfg.heavyDoor, ...).
function KJLC.moveKey(ledge)
    if not ledge then return "Up" end
    if ledge.kind == "low" then return "Low" end
    if ledge.window then return "Window" end
    if ledge.door then return "Door" end
    if ledge.kind == "hood" then return ledge.object and "Object" or "Hood" end
    if ledge.kind == "leap" then return ledge.gap and "Gap" or "Leap" end
    if ledge.kind == "off" then return "Off" end
    return "Up"
end

--- Nimble XP for a finished move (1.2.8). The amount is added raw (no profession boost, no sandbox
--  multiplier), so it is the same for every character. Nimble needs 75 XP for level 1, 150 more for 2.
--  1.2.11 (user, 2026-12-03: "slid over the same hood 3 times? 2.5 -> 1.5 -> 0.5"): diminishing returns.
--  1.2.12 (user, same day): "4.5 2.5 0.5".
--  The first move at a spot gives cfg.xpPerMove (4.5), each repeat there KJLC.XP_STEP less, never under
--  KJLC.XP_MIN. The same spot is the same vehicle, or the same kind of move within KJLC.XP_RADIUS tiles
--  of an earlier one. A spot is forgotten after KJLC.XP_FORGET_HOURS game hours; the list is not saved.
KJLC.XP_STEP, KJLC.XP_MIN, KJLC.XP_RADIUS, KJLC.XP_FORGET_HOURS = 2.0, 0.5, 2.0, 24
local xpSpots = {}

--- How many times this spot was already used (and note this use). 0 = a fresh spot.
function KJLC.xpRepeats(player, ledge)
    if not ledge then return 0 end
    local hours = tonumber(safe(function() return getGameTime():getWorldAgeHours() end)) or 0
    local kind = KJLC.moveKey(ledge)
    local vid = ledge.vehicle and safe(function() return ledge.vehicle:getId() end) or nil
    local x, y
    if ledge.nearX and ledge.nearY then x, y = ledge.nearX, ledge.nearY
    elseif ledge.wall and ledge.lateral and ledge.d then
        if ledge.d.axis == "x" then x, y = ledge.wall, ledge.lateral else x, y = ledge.lateral, ledge.wall end
    else x, y = safe(function() return player:getX() end) or 0, safe(function() return player:getY() end) or 0 end
    local z = tonumber(ledge.z) or 0
    local kept, count = {}, 0
    for _, e in ipairs(xpSpots) do
        if hours - e.t < KJLC.XP_FORGET_HOURS and hours >= e.t then
            table.insert(kept, e)
            if vid ~= nil or e.vid ~= nil then
                if vid ~= nil and e.vid == vid then count = count + 1 end
            elseif e.kind == kind and e.z == z and (e.x - x) * (e.x - x) + (e.y - y) * (e.y - y) <= KJLC.XP_RADIUS * KJLC.XP_RADIUS then
                count = count + 1
            end
        end
    end
    table.insert(kept, { kind = kind, vid = vid, x = x, y = y, z = z, t = hours })
    while #kept > 400 do table.remove(kept, 1) end
    xpSpots = kept
    return count
end

function KJLC.grantXp(player, ledge)
    local first = tonumber(KJLC.cfg.xpPerMove) or 0
    if first <= 0 or not player then return end
    local repeats = KJLC.xpRepeats(player, ledge)
    local amount = math.max(math.min(KJLC.XP_MIN, first), first - KJLC.XP_STEP * repeats)
    local ok = pcall(function() player:getXp():AddXP(Perks.Nimble, amount, true) end)
    if not ok then ok = pcall(function() addXp(player, Perks.Nimble, amount) end) end
    if KJLC.cfg.debug then
        local total = safe(function() return player:getXp():getXP(Perks.Nimble) end)
        KJLC.log(string.format("nimble xp +%.1f%s (use %d of this spot; total %s, level %s)", amount, ok and "" or " FAILED", repeats + 1,
            tostring(total), tostring(safe(function() return player:getPerkLevel(Perks.Nimble) end))))
    end
end

--- Coordinate of the wall line along the climb axis (tiles).
local function wallLine(sq, d)
    if d.key == "N" then return sq:getY() end
    if d.key == "S" then return sq:getY() + 1 end
    if d.key == "W" then return sq:getX() end
    return sq:getX() + 1
end

-- ---------------------------------------------------------------- square and edge tests
-- Build 42 API, as the reference climb mods use it: square:has(IsoFlagType.X) (there is no :Is()),
-- TreatAsSolidFloor() for "can stand here". Edges live on squares: a north/west edge belongs to the
-- square itself, a south/east edge to its neighbour. Every call is guarded: a missing method or flag
-- must refuse the climb, never raise an error.
local function has(sq, flagName)
    local f = IsoFlagType[flagName]
    if not (sq and f) then return false end
    return safe(function() return sq:has(f) end) == true
end
KJLC.has = has

--- Can a character stand on this square (any walkable floor, flat roofs included)?
local function solid(sq)
    if not sq then return false end
    if safe(function() return sq:TreatAsSolidFloor() end) == true then return true end
    return safe(function() return sq:isSolidFloor() end) == true
end
KJLC.solid = solid

--- The square that holds the edge between a and its neighbour b in direction d, and the edge suffix.
local function edgeOwner(a, b, d)
    if d.key == "N" or d.key == "W" then return a, (d.key == "N") and "N" or "W" end
    return b, (d.key == "S") and "N" or "W"
end

--- A low wall, railing or fence on the owner's edge (sfx "N" or "W").
local function hopOnEdge(owner, sfx)
    return safe(function() return owner:getHoppable(sfx == "N") end) or has(owner, "Hoppable" .. sfx)
end

--- A wall, door or window on the owner's edge, or an edge marked as not climbable.
local function wallOnEdge(owner, sfx)
    return has(owner, "CantClimb") or has(owner, "collide" .. sfx) or has(owner, "Wall" .. sfx) or has(owner, "WallNW")
        or has(owner, "door" .. sfx) or has(owner, "DoorWall" .. sfx) or has(owner, "window" .. sfx) or has(owner, "Window" .. sfx)
        or safe(function() return owner:getWall(sfx == "N") end)
end

--- The four tile directions with the player's facing alignment (.align), best first. The wall climb, the
--  ledge-off and the leap walk this list (each skips the ones under its own limit). Kept exactly as it was
--  before 1.2.19, ties included, so which of two equally faced edges is tried first did not change.
local function faceOrder(player)
    local fwd = player:getForwardDirection()
    local fx, fy = fwd:getX(), fwd:getY()
    local len = math.sqrt(fx * fx + fy * fy)
    if len > 1e-4 then fx, fy = fx / len, fy / len end
    local order = {}
    for _, d in pairs(DIRS) do table.insert(order, { d = d, align = d.dx * fx + d.dy * fy }) end
    table.sort(order, function(a, b) return a.align > b.align end)
    return order
end

--- The player's sideways position along an edge in direction d, kept off the tile's corners.
local function clampLateral(player, d, x, y)
    local base = (d.axis == "x") and y or x
    local lateral = (d.axis == "x") and player:getY() or player:getX()
    return math.max(base + 0.3, math.min(base + 0.7, lateral))
end

--- A walking surface hidden under pitched roof art (an attic floor), or a half-height floor: not a roof.
--  Same rule as the game's RoofFixer.isObjectRoofNonFlat (and the HANG ON mod's roofSupport).
local function underPitchedRoof(x, y, z)
    local cell = getCell()
    for level = z, z + 1 do
        local c = cell:getGridSquare(x, y, level)
        if c then
            if level > z and safe(function() return c:hasSlopedSurface() end) then return true end
            if has(c, "FloorHeightOneThird") or has(c, "FloorHeightTwoThirds") then return true end
            local bad = safe(function()
                local objects = c:getObjects()
                for i = 0, objects:size() - 1 do
                    local o = objects:get(i)
                    local kind = o and o:getType()
                    if kind == IsoObjectType.WestRoofB or kind == IsoObjectType.WestRoofM or kind == IsoObjectType.WestRoofT then
                        local sp = o:getSprite()
                        local props = sp and sp:getProperties()
                        if not props or not props:has(IsoFlagType.solidfloor)
                            or props:has(IsoFlagType.FloorHeightOneThird) or props:has(IsoFlagType.FloorHeightTwoThirds) then
                            return true
                        end
                    end
                end
                return false
            end)
            if bad then return true end
        end
    end
    return false
end

--- The lower edge (player square sq -> wall -> T): must be a solid facade, not an opening.
--  Returns nil if fine, or a reason id and a debug line.
local function facadeProblem(sq, T, d)
    local border, sfx = edgeOwner(sq, T, d)
    if has(border, "CantClimb") then return "blocked", "the wall is marked as not climbable" end
    if has(border, "door" .. sfx) or has(border, "DoorWall" .. sfx) or safe(function() return sq:getDoorTo(T) end)
        or safe(function() return sq:isDoorTo(T) end) then return "door", "edge has a door" end
    if has(border, "window" .. sfx) or has(border, "Window" .. sfx) or safe(function() return sq:getWindowTo(T) end)
        or safe(function() return sq:isWindowTo(T) end) then return "window", "edge has a window" end
    if has(border, "Hoppable" .. sfx) or safe(function() return sq:getHoppableTo(T) end)
        or safe(function() return sq:getWallHoppableTo(T) end) then return "fence", "edge has a fence" end
    local wallFlag = has(border, "collide" .. sfx) or has(border, "Wall" .. sfx) or has(border, "WallNW")
    local wallObj = safe(function() return border:getWall(sfx == "N") end)
    local wallTo = safe(function() return sq:isWallTo(T) end) == true
    if not (wallFlag or wallObj or wallTo) then return "nowall", "no wall on this edge" end
    return nil
end

--- Height of the top surface at (x, y) above level z+1, as a fraction of a floor (0 = flat floor).
local function topHeight(U, x, y)
    if not safe(function() return U:hasSlopedSurface() end) then return 0 end
    local fx, fy = x - U:getX(), y - U:getY()
    local h = safe(function() return U:getSlopedSurfaceHeight(fx, fy) end)
    return tonumber(h) or 0
end

--- Check one direction. Returns a ledge table, or nil plus a reason id and a debug line.
--  Squares: sq = player (z), T = behind the wall (z), S1 = above the player (z+1), U = the top (z+1).
local function checkDir(player, sq, d, maxDist)
    local cell = getCell()
    local x, y, z = sq:getX(), sq:getY(), sq:getZ()
    if safe(function() return sq:HasStairs() end) then return nil, "blocked", "standing on stairs" end
    local T = cell:getGridSquare(x + d.dx, y + d.dy, z)
    if not T then return nil, "nowall", "no square in front" end
    local why, info = facadeProblem(sq, T, d)
    if why then return nil, why, info end
    -- never from inside a building: the walls in there are room walls with a roof or a floor over them,
    -- and a single-storey house's roof squares can pass the checks below (the climb is for outside walls).
    -- Checked after the wall itself, so a press indoors away from any wall stays silent.
    if safe(function() return sq:getRoom() end) ~= nil then return nil, "inside", "standing inside a building" end

    local w = wallLine(sq, d)
    local along = (d.axis == "x") and player:getX() or player:getY()
    local dist = (w - along) * d.s
    if dist < 0 or dist > maxDist then return nil, "far", string.format("wall %.2f tiles away (max %.2f)", dist, maxDist) end

    -- nothing over the player's head (porch roofs, balconies, ceilings) and room to jump into
    local S1 = cell:getGridSquare(x, y, z + 1)
    if S1 and solid(S1) then return nil, "ceiling", "floor above the player" end
    if S1 and safe(function() return S1:isFreeOrMidair(false) end) == false then return nil, "ceiling", "something above the player" end

    -- the top: a real outdoor walking surface one level up behind the wall
    local U = cell:getGridSquare(x + d.dx, y + d.dy, z + 1)
    if not U then return nil, "notop", "no square one level up behind the wall" end
    if safe(function() return U:hasSlopedSurface() end) == true then return nil, "notop", "sloped top (only flat tops are climbable)" end
    if not solid(U) then return nil, "notop", "no floor one level up behind the wall" end
    if safe(function() return U:getFloor() end) == nil then return nil, "notop", "the top has no floor object" end
    if safe(function() return U:getRoom() end) ~= nil then return nil, "indoors", "the top is an indoor room, not a roof" end
    if underPitchedRoof(x + d.dx, y + d.dy, z + 1) then return nil, "attic", "floor under a pitched roof (attic)" end
    if safe(function() return U:HasStairs() end) then return nil, "blocked", "stairs on the top" end
    if safe(function() return U:isSolid() end) or safe(function() return U:isSolidTrans() end)
        or safe(function() return U:isFree(false) end) == false then
        return nil, "blocked", "something stands on the top"
    end

    -- the same edge one level up must be open: a low wall or railing (parapet), a full wall, a tall
    -- fence, a door or a window on it is refused
    local owner, sfx = edgeOwner(S1, U, d)
    if owner then
        local hop = safe(function() return owner:getHoppable(sfx == "N") end)
        if hop or has(owner, "Hoppable" .. sfx) then
            if hop and safe(function() return hop:isTallHoppable() end) then return nil, "blocked", "tall fence on the top edge" end
            return nil, "blocked", "low wall or railing on the top edge"
        elseif wallOnEdge(owner, sfx) then
            return nil, "blocked", "wall, door or window on the top edge (second storey)"
        end
    end
    if S1 and (safe(function() return S1:isBlockedTo(U) end) or safe(function() return S1:isSomethingTo(U) end)) then
        return nil, "blocked", "something blocks the top edge"
    end

    if KJLC.cfg.tops == 1 then
        local U2 = cell:getGridSquare(x + d.dx, y + d.dy, z + 2)
        if U2 and solid(U2) then return nil, "notop", "floor two levels up (option: open sky only)" end
    end

    local ledge = { d = d, sq = sq, top = U, z = z, wall = w, dist = dist }
    -- the player keeps its sideways position on the wall, but not too close to the tile's corners
    ledge.lateral = clampLateral(player, d, x, y)
    -- flat top: no extra height at the edge or where the player ends (the action reads these)
    ledge.hEdge, ledge.hEnd = 0, 0
    ledge.anim = "KJLC_LedgeUp"
    return ledge, nil, string.format("OK dist %.2f (%s + path)", dist, ledge.anim)
end

--- Look for a climbable ledge around the player; the direction the player faces wins.
--  Returns the ledge, or nil plus the reason id of the best-facing candidate.
function KJLC.findLedge(player, maxDist, minAlign, verbose)
    if not player or player:isDead() then return nil, "none" end
    if player:getVehicle() or player:isAsleep() then return nil, "busy" end
    local sq = player:getCurrentSquare()
    if not sq then return nil, "none" end
    local order = faceOrder(player)
    local firstWhy
    for _, c in ipairs(order) do
        if c.align >= minAlign then
            local ledge, why, info = checkDir(player, sq, c.d, maxDist)
            if verbose then
                KJLC.log(string.format("  %s (facing %.2f): %s", c.d.key, c.align, tostring(info)))
            end
            if ledge then return ledge end
            -- remember why the wall the player looks at failed (ignore sides with no wall at all)
            if not firstWhy and why ~= "nowall" then firstWhy = why end
        end
    end
    -- A run-in climb whose clip starts further out than one square (the mocap climb jumps from about 2.7 tiles):
    -- look along the facing direction for the wall a few squares ahead, over open outdoor floor at the same level.
    -- The wall of the square k ahead is at least k tiles away, so only squares up to maxDist ahead can hold
    -- a climbable one (1.2.19: the third square, always too far for the 2.79 tile reach, is no longer checked).
    if maxDist > 1.0 then
        local cell = getCell()
        local ahead = math.floor(maxDist)
        for _, c in ipairs(order) do
            local prev = sq
            for k = 1, (c.align >= minAlign) and ahead or 0 do
                local cur = cell:getGridSquare(sq:getX() + c.d.dx * k, sq:getY() + c.d.dy * k, sq:getZ())
                if not cur or not solid(cur) then break end
                if safe(function() return prev:isBlockedTo(cur) end) or safe(function() return cur:HasStairs() end)
                    or safe(function() return cur:isSolid() end) or safe(function() return cur:isSolidTrans() end)
                    or safe(function() return cur:getRoom() end) ~= nil then break end
                local ledge, why, info = checkDir(player, cur, c.d, maxDist)
                if verbose then
                    KJLC.log(string.format("  %s +%d (facing %.2f): %s", c.d.key, k, c.align, tostring(info)))
                end
                if ledge then return ledge end
                if why ~= "nowall" then
                    if not firstWhy then firstWhy = why end
                    break
                end
                prev = cur
            end
        end
    end
    return nil, firstWhy or "nowall"
end

-- ---------------------------------------------------------------- ledge-off (hang from an edge, drop one level)
local OPPOSITE = { N = "S", S = "N", E = "W", W = "E" }

--- Check one edge for a ledge-off. dOut points from the player over the edge.
--  Squares: sq = player (z), O = beyond the edge (z, open air), G = the ground below O (z-1),
--  B = under the player (z-1, the building: its wall on the edge is where the feet brace).
local function checkDrop(player, sq, dOut, maxDist)
    local cell = getCell()
    local x, y, z = sq:getX(), sq:getY(), sq:getZ()
    if z < 1 then return nil, "nodrop", "on the ground level" end
    if not solid(sq) then return nil, "nodrop", "not standing on a floor" end
    if safe(function() return sq:HasStairs() end) then return nil, "nodrop", "standing on stairs" end
    local O = cell:getGridSquare(x + dOut.dx, y + dOut.dy, z)
    if O and solid(O) then return nil, "nodrop", "floor beyond the edge" end

    local w = wallLine(sq, dOut)
    local along = (dOut.axis == "x") and player:getX() or player:getY()
    local dist = (w - along) * dOut.s
    if dist < 0 or dist > maxDist then return nil, "far", string.format("edge %.2f tiles away (max %.2f)", dist, maxDist) end

    -- the edge itself must be open: no wall, low wall, railing, fence, window or door on it
    local owner, sfx = edgeOwner(sq, O, dOut)
    if owner and (hopOnEdge(owner, sfx) or wallOnEdge(owner, sfx)) then
        return nil, "edge", "wall, railing, door or window on the edge"
    end
    if O and (safe(function() return sq:isBlockedTo(O) end) or safe(function() return sq:isSomethingTo(O) end)) then
        return nil, "edge", "something blocks the edge"
    end
    if O and safe(function() return O:isFreeOrMidair(false) end) == false then return nil, "edge", "something in the air past the edge" end

    -- the ground one level down: an outdoor floor with room to land
    local G = cell:getGridSquare(x + dOut.dx, y + dOut.dy, z - 1)
    if not G or not solid(G) then return nil, "drophigh", "no ground one level down (more than one floor)" end
    if safe(function() return G:getRoom() end) ~= nil then return nil, "landing", "an indoor room below" end
    if has(G, "water") then return nil, "landing", "water below" end
    if safe(function() return G:HasStairs() end) or safe(function() return G:isSolid() end)
        or safe(function() return G:isSolidTrans() end) or safe(function() return G:isFree(false) end) == false then
        return nil, "landing", "something stands where you would land"
    end
    -- the facade below the edge: the hang puts the feet on it
    local B = cell:getGridSquare(x, y, z - 1)
    if not B then return nil, "landing", "no building under the edge" end
    local why = facadeProblem(B, G, dOut)
    if why == "nowall" or why == "fence" then return nil, "landing", "no wall under the edge to hang on" end

    local dIn = DIRS[OPPOSITE[dOut.key]]
    local ledge = { kind = "off", d = dIn, dOut = dOut, sq = sq, top = sq, ground = G, z = z - 1, wall = w, dist = dist,
                    hEdge = 0, hEnd = 0, parapet = false, anim = "KJLC_LedgeOff", lateral = clampLateral(player, dOut, x, y) }
    return ledge, nil, string.format("OK ledge-off, edge %.2f tiles away", dist)
end

--- Look for an edge to hang from and drop, among the edges the player faces.
function KJLC.findDrop(player, maxDist, minAlign, verbose)
    if not player or player:isDead() then return nil, "none" end
    local sq = player:getCurrentSquare()
    if not sq or sq:getZ() < 1 then return nil, "nodrop" end
    local firstWhy
    for _, c in ipairs(faceOrder(player)) do
        if c.align >= minAlign then
            local ledge, why, info = checkDrop(player, sq, c.d, maxDist)
            if verbose then KJLC.log(string.format("  ledge-off %s (facing %.2f): %s", c.d.key, c.align, tostring(info))) end
            if ledge then return ledge end
            if not firstWhy and why ~= "nodrop" then firstWhy = why end
        end
    end
    return nil, firstWhy or "nodrop"
end

-- ---------------------------------------------------------------- edge leap (run off a high edge, land with a roll)
-- Per drop height (levels): the tile past the edge where the body reaches the ground, and the last tile
-- the move ends on (from the exported root paths KJLC_Path_KJLC_Leap1/2.lua).
-- (measured on the exported root paths: the body reaches the ground at "land" and the run-out ends at "last")
KJLC.LEAP = { [1] = { land = 4, last = 8 }, [2] = { land = 5, last = 9 } }
KJLC.RAIL_DIST = 1.75         -- a railed edge is picked up this far out (its clip starts 1.57 tiles back)

--- Check one edge for a leap. dOut points from the player over the edge.
--  The lane is the row of tiles past the edge in that direction: open air from the top level down to the
--  level above the ground, then free outdoor ground from the landing tile to the last tile of the move.
local function checkLeap(player, sq, dOut, maxDist)
    local cell = getCell()
    local x, y, z = sq:getX(), sq:getY(), sq:getZ()
    if z < 1 then return nil, "nodrop", "on the ground level" end
    if not solid(sq) then return nil, "nodrop", "not standing on a floor" end
    if safe(function() return sq:HasStairs() end) then return nil, "nodrop", "standing on stairs" end
    local O = cell:getGridSquare(x + dOut.dx, y + dOut.dy, z)
    if O and solid(O) then return nil, "nodrop", "floor beyond the edge" end

    local w = wallLine(sq, dOut)
    local along = (dOut.axis == "x") and player:getX() or player:getY()
    local dist = (w - along) * dOut.s
    if dist < 0 then return nil, "far", "past the edge" end

    -- the edge: open, or a low wall or railing that is vaulted over (cfg.railVault). A tall fence, a
    -- wall, a door or a window still refuses the leap.
    local railing = false
    local owner, sfx = edgeOwner(sq, O, dOut)
    if owner then
        local hop = safe(function() return owner:getHoppable(sfx == "N") end)
        if hop or has(owner, "Hoppable" .. sfx) then
            if hop and safe(function() return hop:isTallHoppable() end) then return nil, "edge", "tall fence on the edge" end
            if not KJLC.cfg.railVault then return nil, "edge", "railing on the edge (option: railing vault off)" end
            railing = true
        elseif wallOnEdge(owner, sfx) then
            return nil, "edge", "wall, door or window on the edge"
        end
    end
    if not railing and O and (safe(function() return sq:isBlockedTo(O) end) or safe(function() return sq:isSomethingTo(O) end)) then
        return nil, "edge", "something blocks the edge"
    end
    -- How far out the move may start. The vault over a railing opens with a longer sprint stance than
    -- the plain leap (its clip starts 1.57 tiles back instead of 0.57), so it is picked up further from
    -- the edge; otherwise its run-up would be squeezed into the last half tile and the feet would slide.
    local reach = railing and math.max(maxDist, KJLC.RAIL_DIST) or maxDist
    if dist > reach then return nil, "far", string.format("edge %.2f tiles away (max %.2f)", dist, reach) end

    -- a gap to another top at the same level, 1 to 3 tiles wide: jump across it instead of down.
    -- Only the drop has a clip that clears a railing, so a railed edge goes straight to the leap.
    if KJLC.cfg.roofGap and not railing then
        for gap = 1, 3 do
            local T1 = cell:getGridSquare(x + dOut.dx * (gap + 1), y + dOut.dy * (gap + 1), z)
            local open = true
            for k = 1, gap do
                local A = cell:getGridSquare(x + dOut.dx * k, y + dOut.dy * k, z)
                if A and (solid(A) or safe(function() return A:isSolid() end)) then open = false end
            end
            if not open then break end                     -- a floor closer than this: no gap this wide
            if T1 and solid(T1) then
                -- the far edge (between the last air tile and the landing tile) must be open too
                local Aend = cell:getGridSquare(x + dOut.dx * gap, y + dOut.dy * gap, z)
                local own, sf = edgeOwner(Aend, T1, dOut)
                local why
                if own and (hopOnEdge(own, sf) or wallOnEdge(own, sf)) then
                    why = "wall, railing, door or window on the far edge"
                end
                local function standable(S)
                    return S and solid(S) and not safe(function() return S:HasStairs() end) and not safe(function() return S:isSolid() end)
                        and not safe(function() return S:isSolidTrans() end) and safe(function() return S:isFree(false) end) ~= false
                end
                if not why and not standable(T1) then why = "something stands where you would land" end
                -- the run-out: the clip ends in the game's sprint about three tiles past the landing, so
                -- the roof has to carry on that far with nothing across it
                if not why then
                    local prev = T1
                    for k = gap + 2, gap + 4 do
                        local S = cell:getGridSquare(x + dOut.dx * k, y + dOut.dy * k, z)
                        if not standable(S) then
                            why = string.format("no room to run out after the landing (%d tiles past the gap needed)", 4)
                            break
                        end
                        if safe(function() return prev:isBlockedTo(S) end) then
                            why = string.format("a wall across the run-out (tile %d)", k)
                            break
                        end
                        prev = S
                    end
                end
                if why then return nil, "landing", string.format("gap of %d: %s", gap, why) end
                local ledge = { kind = "leap", gap = gap, d = dOut, dOut = dOut, sq = sq, top = sq, z = z - 1, wall = w, dist = dist,
                                floors = 0, lane = gap + 4, hEdge = 0, hEnd = 0, parapet = false, anim = "KJLC_Gap" .. gap,
                                lateral = clampLateral(player, dOut, x, y) }
                return ledge, nil, string.format("OK roof gap, %d tile(s) wide, edge %.2f tiles away", gap, dist)
            end
        end
    end

    local lastWhy, lastInfo = "drophigh", "no ground one or two levels down along the jump"
    for n = 1, math.min(2, z) do
        local G = KJLC.LEAP[n]
        local ok, why, info = true, nil, nil
        -- open air above the ground level, all along the lane
        for k = 1, G.last do
            for level = z - n + 1, z do
                local A = cell:getGridSquare(x + dOut.dx * k, y + dOut.dy * k, level)
                if A and solid(A) then ok, why, info = false, "landing", string.format("a floor in the way (tile %d, level %d)", k, level) end
                if A and ok and safe(function() return A:isSolid() end) then ok, why, info = false, "landing", string.format("something solid in the way (tile %d)", k) end
                local Aprev = cell:getGridSquare(x + dOut.dx * (k - 1), y + dOut.dy * (k - 1), level)
                if A and Aprev and ok and k > 1 and safe(function() return Aprev:isBlockedTo(A) end) then
                    ok, why, info = false, "landing", string.format("a wall in the way (tile %d, level %d)", k, level)
                end
                if not ok then break end
            end
            if not ok then break end
        end
        -- free outdoor ground from the landing tile to the end of the roll and the first strides
        if ok then
            local prev
            for k = G.land - 1, G.last do
                local S = cell:getGridSquare(x + dOut.dx * k, y + dOut.dy * k, z - n)
                if not S or not solid(S) then ok, why, info = false, "drophigh", string.format("no ground %d level(s) down at tile %d", n, k)
                elseif safe(function() return S:getRoom() end) ~= nil then ok, why, info = false, "landing", "an indoor room below"
                elseif has(S, "water") then ok, why, info = false, "landing", "water below"
                elseif safe(function() return S:HasStairs() end) or safe(function() return S:isSolid() end)
                    or safe(function() return S:isSolidTrans() end) or safe(function() return S:isFree(false) end) == false then
                    ok, why, info = false, "landing", string.format("something stands on the landing (tile %d)", k)
                elseif safe(function() return S:getVehicleContainer() end) then ok, why, info = false, "landing", "a vehicle on the landing"
                elseif prev and safe(function() return prev:isBlockedTo(S) end) then ok, why, info = false, "landing", string.format("a wall or fence across the landing (tile %d)", k) end
                if not ok then break end
                prev = S
            end
        end
        if ok then
            local ledge = { kind = "leap", d = dOut, dOut = dOut, sq = sq, top = sq, z = z - n, wall = w, dist = dist, floors = n,
                            lane = G.last, hEdge = 0, hEnd = 0, parapet = false, railing = railing,
                            anim = (railing and "KJLC_RailLeap" or "KJLC_Leap") .. n, lateral = clampLateral(player, dOut, x, y) }
            return ledge, nil, string.format("OK leap, edge %.2f tiles away, %d level(s) down", dist, n)
        end
        lastWhy, lastInfo = why, info
    end
    return nil, lastWhy, lastInfo
end

--- Look for an edge to leap from, among the edges the player faces.
function KJLC.findLeap(player, maxDist, minAlign, verbose)
    if not player or player:isDead() then return nil, "none" end
    local sq = player:getCurrentSquare()
    if not sq or sq:getZ() < 1 then return nil, "nodrop" end
    local firstWhy, firstInfo
    for _, c in ipairs(faceOrder(player)) do
        if c.align >= minAlign then
            local ledge, why, info = checkLeap(player, sq, c.d, maxDist)
            if verbose then KJLC.log(string.format("  leap %s (facing %.2f): %s", c.d.key, c.align, tostring(info))) end
            if ledge then return ledge end
            if not firstWhy and why ~= "nodrop" then firstWhy, firstInfo = why, c.d.key .. " edge: " .. tostring(info) end
        end
    end
    return nil, firstWhy or "nodrop", firstInfo
end

--- Player position (tiles) for the climb points: "start" on the floor below, "edge"/"end" on the top.
function KJLC.pointXY(ledge, which, lateral)
    local d, w = ledge.d, ledge.wall
    local along
    if which == "start" then along = w - d.s * KJLC.GEO.START
    elseif which == "edge" then along = w + d.s * KJLC.GEO.EDGE
    else along = w + d.s * KJLC.GEO.END end
    if d.axis == "x" then return along, lateral end
    return lateral, along
end

function KJLC.point(ledge, which, lateral)
    local x, y = KJLC.pointXY(ledge, which, lateral)
    local z = ledge.z
    if which == "edge" then z = ledge.z + 1 + (ledge.hEdge or 0)
    elseif which == "end" then z = ledge.z + 1 + (ledge.hEnd or 0) end
    return x, y, z
end

function KJLC.place(player, x, y, z)
    player:setX(x); player:setY(y); player:setZ(z)
    player:setLastX(x); player:setLastY(y); player:setLastZ(z)
    -- as the reference climb mods do: no fall damage from the jump up, and the new tile is current
    pcall(function() player:setFallTime(0) end)
    pcall(function() player:setCurrentSquareFromPosition() end)
end

-- ---------------------------------------------------------------- gravity hold
-- While a move carries the body through the air, the game's own falling has to stay off. The only switch
-- for that is the character's "climbing" flag (IsoGameCharacter.shouldBeFalling), the one the game sets on
-- a sheet rope or a ladder.
-- 1.2.16: that flag must be OFF while the frame is drawn. The game's isometric renderer reads the rope
-- climb's target square whenever the flag is on (FBORenderCutaways.CalculatePointsOfInterest and
-- IsCutawaySquare: player.getClimbData().targetGridSquare), and that square only exists after a real rope
-- or ladder climb. With the flag on and no target the renderer failed every frame: a black screen for the
-- whole move and one error per frame, in the game's own isometric view (reported 2026-12-04/05; a 3D
-- camera mod that draws the world itself never runs that code, which is why it was not seen there).
-- A Lua mod cannot fill that field, so the flag is now held only where the physics needs it:
--   OnPlayerUpdate (fired before the game's falling code of that player) turns it on,
--   OnTick (fired after every update of the frame, before the frame is drawn) turns it off.
-- While the game is paused no update runs, so the flag stays off and the paused frame is drawn too.
local held = {}
function KJLC.hold(player, on)
    if not player then return end
    if on then held[player] = true else held[player] = nil end
    pcall(function() player:setbClimbing(on == true) end)
end
function KJLC.isHeld(player) return held[player] == true end
Events.OnPlayerUpdate.Add(function(player)
    if player and held[player] then pcall(function() player:setbClimbing(true) end) end
end)
Events.OnTick.Add(function()
    for p in pairs(held) do
        pcall(function() p:setbClimbing(false) end)
        if safe(function() return p:isDead() end) ~= false then held[p] = nil end
    end
end)

--- Is this player on a controller? The game's own Lua asks the same way (JoypadState.players[playerNum + 1]
--  is set while a controller is assigned to that player).
function KJLC.onPad(player)
    local n = safe(function() return player:getPlayerNum() end)
    if type(n) ~= "number" then return false end
    return type(JoypadState) == "table" and type(JoypadState.players) == "table" and JoypadState.players[n + 1] ~= nil
end

function KJLC.say(player, text)
    if not KJLC.cfg.notify or not text then return end
    -- 1.2.15 (user, 2026-12-06): no messages for a player on a controller. The climb button there is a
    -- face button the game also uses for its own actions, so a press next to a window or a door is
    -- rarely a climb attempt, and "That is a window" on every press is noise. The option turns them back on.
    if not KJLC.cfg.notifyPad and KJLC.onPad(player) then return end
    pcall(function() HaloTextHelper.addBadText(player, text) end)
end

local REASON = {
    nowall = { "No climbable wall here", "Nenhuma parede escalavel aqui" },
    far = { "Get closer to the wall", "Chegue mais perto da parede" },
    window = { "That is a window", "Isso e uma janela" },
    door = { "That is a door", "Isso e uma porta" },
    fence = { "That is a fence", "Isso e uma cerca" },
    notop = { "Nothing to stand on up there", "Nao tem onde ficar la em cima" },
    indoors = { "That is an upper floor, not a roof", "Isso e um andar de cima, nao um telhado" },
    inside = { "Can't climb walls indoors", "Nao da pra escalar parede dentro de casa" },
    attic = { "Pitched roof: nowhere to stand", "Telhado inclinado: nao tem onde ficar" },
    high = { "Too high to climb", "Alto demais para escalar" },
    ceiling = { "Something is over your head", "Tem algo em cima da sua cabeca" },
    blocked = { "The top is blocked", "O topo esta bloqueado" },
    tired = { "Too tired to climb", "Cansado demais para escalar" },
    heavy = { "Too much weight to climb", "Peso demais para escalar" },
    busy = { "Can't climb right now", "Nao da para escalar agora" },
    nodrop = { "No edge to drop from here", "Nenhuma borda para descer aqui" },
    doorno = { "That door will not give", "Essa porta nao cede" },
    edge = { "Something is on the edge", "Tem algo na borda" },
    drophigh = { "Too high to drop", "Alto demais para descer" },
    landing = { "Nowhere to land below", "Nao tem onde cair embaixo" },
    windowno = { "No room through that window", "Sem espaco por essa janela" },
    windowdrop = { "There is a drop on the other side", "Tem um vao do outro lado" },
    lowno = { "Nothing to climb onto here", "Nada para subir aqui" },
    hoodblocked = { "No room on the other side", "Sem espaco do outro lado" },
    hoodmoving = { "The vehicle is moving", "O veiculo esta em movimento" },
}
local function reasonText(id)
    local r = REASON[id]
    if not r then return nil end
    return KJLC.L(r[1], r[2])
end

--- Body checks (tiredness, weight). Returns nil if fine, or a reason id.
--  1.2.7 (player feedback, 2026-12-03): the door barge is not refused for weight, a heavier body only
--  hits the door harder. 1.2.8: every move has its own weight switch (cfg.heavyUp ... cfg.heavyDoor, the
--  door's is off by default); cfg.heavyBlocks is the master switch. The endurance check is for all.
local function bodyProblem(player, ledge)
    local endu = safe(function() return player:getStats():get(CharacterStat.ENDURANCE) end)
    if endu and endu < KJLC.cfg.minEndurance then return "tired" end
    if KJLC.cfg.heavyBlocks and KJLC.cfg["heavy" .. KJLC.moveKey(ledge)] ~= false then
        local w, maxW = player:getInventoryWeight(), player:getMaxWeight()
        if w and maxW and w > maxW then return "heavy" end
    end
    return nil
end

local lastTry = 0
local lastInput = 0
local function now() return getTimestampMs() end

--- Why the player cannot start any action now (nil = free).
local function busyReason(player)
    if player:isAiming() then return "aiming" end
    if safe(function() return player:isClimbing() end) then return "climbing" end
    local q = ISTimedActionQueue.getTimedActionQueue(player)
    if q and q.queue and #q.queue > 0 then return "another action is running" end
    return nil
end

local autoLog = { t = 0, msg = "" }

--- Running fast enough for the automatic moves (option "Needs": running or sprinting, or sprint only).
local function isFast(player)
    if KJLC.cfg.autoNeed == 2 then return player:isSprinting() == true end
    return player:isRunning() == true or player:isSprinting() == true
end
KJLC.isFast = isFast

-- 1.2.8: each run-triggered move has its own "Needs". The last moment the player was running (or
-- sprinting) and sprinting is kept, because the run stops the moment the body bumps into the wall.
local lastRun, lastSprint = {}, {}
function KJLC.notePace(player)
    if not player:isPlayerMoving() then return end
    local n = player:getPlayerNum()
    if player:isSprinting() == true then lastSprint[n] = now(); lastRun[n] = now()
    elseif player:isRunning() == true then lastRun[n] = now() end
end

--- Is the player fast enough for a move? setting: 1 the general "Needs" (autoNeed), 2 running or
--  sprinting, 3 sprinting only. live: the pace of this tick; otherwise the pace within the grace time.
local function paceOk(player, setting, live, grace)
    local sprintOnly = (setting == 3) or (setting ~= 2 and KJLC.cfg.autoNeed == 2)
    if live then
        if sprintOnly then return player:isSprinting() == true end
        return player:isRunning() == true or player:isSprinting() == true
    end
    local t = (sprintOnly and lastSprint or lastRun)[player:getPlayerNum()]
    return t ~= nil and now() - t <= (grace or KJLC.cfg.runGrace or 0.7) * 1000
end

-- 1.2.16, the door barge. Two things made it miss doors:
--  * It asked for the run flag on the very tick the door came in reach. On a controller the game only runs
--    while the stick is pushed past 97.5 % of its range, and the thumb eases off a little all the time: the
--    flag drops for a few ticks, the barge was skipped, and the body walked into the door (seen in the
--    author's own log, 2026-12-06: "wall in front not climbable: door" with no door check behind it).
--    Now: running on this tick, OR ran within the last KJLC.DOOR_GRACE seconds and still moving.
--  * It took the general angle (37 degrees). In the game's own isometric view the keyboard runs along the
--    screen axes, which are the tile diagonals: W, A, S or D alone meets every wall and door at exactly
--    45 degrees (IsoPlayer: moveDir = (y + x, y - x)), so a one-key run at a door never barged it.
--    The door now accepts up to KJLC.DOOR_ANGLE degrees (or the general angle, if that is wider).
KJLC.DOOR_GRACE, KJLC.DOOR_ANGLE = 0.4, 50
-- 1.2.17 (user, 2026-12-06: "yes, lower it"): a door after a door. The pause after a move (cfg.chainLock,
-- 2 s) is there because the game keeps a clip's animation node alive while it fades out and would reuse
-- it, already finished, if the same clip started again at once (the character stayed stuck in the pose).
-- That fade is linear over the node's blend time, 0.15 to 0.20 s (LiveAnimNode.updateBlendingOut,
-- AnimLayer.removeFadedOutNodes), so 2 s is far more than a second door needs: inside a house the next
-- door is 4 to 6 tiles on and was never barged. After a door barge, another DOOR barge may start once
-- KJLC.DOOR_CHAIN seconds have passed (three times the fade). Every other move still waits the full pause.
KJLC.DOOR_CHAIN = 0.6
-- 1.2.18, the keyboard in the game's own isometric view. The movement keys run along the screen axes, which
-- are the tile diagonals (IsoPlayer: moveDir = (y + x, y - x)): one key alone meets every wall, car and
-- window at exactly 45 degrees, past the 37 degree limit, so on a keyboard in the isometric view only a
-- two-key run could ever start a run-triggered move. With a free camera (Viewpoint) the same run hits the
-- wall square. A keyboard run along a tile diagonal (within KJLC.DIAG_TOL degrees) now counts as straight:
-- it is accepted up to KJLC.DIAG_ANGLE degrees. A controller is not changed (the stick gives any angle).
KJLC.DIAG_TOL, KJLC.DIAG_ANGLE = 3, 48
function KJLC.onDiagonal(player)
    local f = safe(function() return player:getForwardDirection() end)
    if not f then return false end
    local fx, fy = math.abs(f:getX()), math.abs(f:getY())
    if fx + fy < 1e-4 then return false end
    local deg = math.atan2(fy, fx) * 57.29578
    return math.abs(deg - 45) <= KJLC.DIAG_TOL
end
--- The smallest facing alignment a run-triggered move accepts (cos of the angle), for this player now.
function KJLC.runAlign(player, deg)
    deg = deg or KJLC.cfg.autoAngle or 37
    if deg < KJLC.DIAG_ANGLE and not KJLC.onPad(player) and KJLC.onDiagonal(player) then deg = KJLC.DIAG_ANGLE end
    return math.cos(deg * 0.0174533)
end

--- The tile directions the player faces within minAlign, best first; an exact tie (a diagonal) always in
--  the same order. The single-direction checks (window, low object, object slide, door) try each of them:
--  a diagonal faces two edges equally and the thing can be on either.
function KJLC.facedDirs(player, minAlign)
    local fwd = player:getForwardDirection()
    local fx, fy = fwd:getX(), fwd:getY()
    local len = math.sqrt(fx * fx + fy * fy)
    if len > 1e-4 then fx, fy = fx / len, fy / len end
    local list = {}
    for _, d in pairs(DIRS) do
        local a = d.dx * fx + d.dy * fy
        if a >= minAlign then list[#list + 1] = { d = d, a = a } end
    end
    table.sort(list, function(p, q)
        if math.abs(p.a - q.a) > 1e-6 then return p.a > q.a end
        return p.d.key < q.d.key
    end)
    return list
end

--- Run check(player, sq, d, maxDist) on every faced direction; the first success wins, otherwise the
--  refusal of something that was found beats "nothing here" (noneWhy) from the other edge.
function KJLC.firstFaced(player, minAlign, maxDist, check, noneWhy, label, verbose)
    local sq = player:getCurrentSquare()
    if not sq then return nil, noneWhy end
    local firstWhy, firstInfo
    for _, c in ipairs(KJLC.facedDirs(player, minAlign)) do
        local ok, res, why, info = pcall(check, player, sq, c.d, maxDist)
        if not ok then
            if verbose or KJLC.cfg.debug then KJLC.logRare("  " .. label .. " check error: " .. tostring(res)) end
        else
            if verbose then KJLC.log(string.format("  %s %s (facing %.2f): %s", label, c.d.key, c.a, tostring(info))) end
            if res then return res, why, info end
            if not firstWhy or (firstWhy == noneWhy and why ~= noneWhy) then firstWhy, firstInfo = why, info end
        end
    end
    return nil, firstWhy or noneWhy, firstInfo
end

local function doorPace(player)
    if paceOk(player, KJLC.cfg.doorNeed, true) then return true end
    if player:isPlayerMoving() ~= true then return false end
    return paceOk(player, KJLC.cfg.doorNeed, false, math.min(KJLC.cfg.runGrace or 0.7, KJLC.DOOR_GRACE))
end

--- How far out a run-triggered move is picked up: at least the distance its clip starts at, so the
--  run-up plays where it was built instead of being squeezed into the last half tile (see
--  KJLCClimbAction:shifted), never less than the configured trigger distance.
local function reach(anim, base)
    local P = KJLC.PATHS and KJLC.PATHS[anim]
    local a0 = P and P.a and P.a[1]
    if type(a0) == "number" and a0 > base then return a0 end
    return base
end

--- Try to climb. explicit = a key or button press (say why it failed, log the checks).
function KJLC.tryClimb(player, explicit)
    if not KJLC.cfg.enabled or not player then return false end
    local verbose = explicit and KJLC.cfg.debug
    if now() - lastTry < (KJLC.cfg.cooldown or 0.8) * 1000 then return false end
    -- a move just ended: the animation state needs a moment to leave the clip's node, and a move landing
    -- right in front of another obstacle must not chain into it (it left the character stuck in the pose)
    local doorOnly = false
    local sinceMove, lock = now() - (KJLC.lastMoveEnd or 0), (KJLC.cfg.chainLock or 2.0)
    if sinceMove < lock * 1000 then
        -- a door barge just ended: only another door barge may start, after the short pause (KJLC.DOOR_CHAIN)
        if explicit or KJLC.lastMoveKey ~= "Door" or sinceMove < math.min(lock, KJLC.DOOR_CHAIN) * 1000 then return false end
        doorOnly = true
    end
    local b = busyReason(player)
    if b then
        if verbose then KJLC.log("press: refused, " .. b) end
        if explicit then KJLC.say(player, reasonText("busy")) end
        return false
    end
    if verbose then
        KJLC.log(string.format("press: checking at %.2f,%.2f,%.2f", player:getX(), player:getY(), player:getZ()))
    end
    local ledge, why
    local detail            -- the leap's own refusal (which tile, what stood there) for the auto log
    -- the facing limits: a key press (cfg.keyAngle), and a run (KJLC.runAlign, worked out once per call)
    local keyAlign = math.cos(KJLC.cfg.keyAngle * 0.0174533) - 1e-3
    local runA
    local function runAlign()
        if not runA then runA = KJLC.runAlign(player) end
        return runA
    end
    if doorOnly then
        why = "none"
    elseif explicit then
        ledge, why = KJLC.findLedge(player, KJLC.cfg.keyDist, keyAlign, verbose)
        -- no wall to climb: on an upper level, an open edge in front is a ledge-off (hang, then drop)
        if not ledge and KJLC.cfg.ledgeOff and player:getZ() >= 1 then
            local drop, whyD = KJLC.findDrop(player, KJLC.cfg.keyDist, keyAlign, verbose)
            if drop then ledge = drop
            elseif whyD ~= "nodrop" and whyD ~= "none" then why = whyD
            elseif why == "nowall" then why = "nodrop" end
        end
    elseif paceOk(player, 1, false) then
        -- picked up as far out as the climb clip starts (the mocap climb runs in from about 2.7 tiles)
        ledge, why = KJLC.findLedge(player, reach("KJLC_LedgeUp", KJLC.cfg.autoDist), runAlign(), false)
    else
        why = "none"            -- not fast enough for the wall climb's "Needs": other moves may still start
    end
    -- on an upper level, an open edge in front with free ground below: the leap (running, or the key
    -- where a ledge-off is not possible)
    if not ledge and not doorOnly and (KJLC.cfg.edgeLeap or KJLC.cfg.roofGap) and player:getZ() >= 1 then
        local leap, whyL, infoL
        if explicit then
            leap, whyL, infoL = KJLC.findLeap(player, KJLC.cfg.keyDist, keyAlign, verbose)
        else
            -- a run at an edge is accepted up to 60 degrees off the edge normal (wider than for a wall):
            -- the move turns the character square to the edge itself, and a run that is a little
            -- diagonal must still jump rather than fall off
            local angle = math.max(KJLC.cfg.autoAngle or 37, 60)
            leap, whyL, infoL = KJLC.findLeap(player, KJLC.cfg.autoDist, math.cos(angle * 0.0174533), false)
        end
        if leap and not leap.gap and not KJLC.cfg.edgeLeap then leap = nil end
        if leap and not explicit and not paceOk(player, leap.gap and KJLC.cfg.gapNeed or KJLC.cfg.leapNeed, false) then leap = nil end
        if leap then ledge = leap
        elseif whyL and whyL ~= "nodrop" and whyL ~= "none" and whyL ~= "far" then why, detail = whyL, infoL end
    end
    local fast = isFast(player)
    -- sprinting at a window with free ground at the SAME level behind it: go through it and roll. Sprint
    -- only, whatever the Needs setting says (user, 2026-11-28): a run past a window must not throw the
    -- character through it by accident.
    if not ledge and not explicit and not doorOnly and KJLC.cfg.windowJump and KJLC.findWindow then
        if player:isSprinting() == true then
            local win, whyW, infoW = KJLC.findWindow(player, reach("KJLC_WindowJump", KJLC.cfg.bargeDist or 0.9), runAlign(), false)
            if win then ledge = win
            else
                if whyW == "windowno" or whyW == "windowdrop" then why = whyW end
                if infoW and (why == "window" or why == whyW) then detail = "window: " .. infoW end
            end
        elseif why == "window" then
            detail = "window: not sprinting (the window jump needs a sprint)"
        end
    end
    -- no wall to climb: the side of a parked vehicle's hood in front is a hood slide
    if not ledge and not doorOnly and KJLC.cfg.hoodSlide and KJLC.findHood then
        local hood, whyH
        if explicit then
            hood, whyH = KJLC.findHood(player, KJLC.cfg.keyDist, keyAlign, verbose)
        elseif paceOk(player, KJLC.cfg.hoodNeed, false) then
            hood, whyH = KJLC.findHood(player, reach("KJLC_HoodSlide", KJLC.cfg.autoDist), runAlign(), false)
        end
        if hood then ledge = hood
        elseif whyH == "hoodblocked" or whyH == "hoodmoving" then why = whyH end
    end
    -- the key next to a waist-high object: climb on top of it (never at a run, which slides across it)
    if not ledge and explicit and KJLC.cfg.lowClimb and KJLC.findLowObject and not fast then
        local low, whyL = KJLC.findLowObject(player, KJLC.cfg.keyDist, keyAlign, verbose)
        if low then ledge = low
        elseif whyL == "lowno" then why = whyL end
    end
    -- running or sprinting at a closed, unlocked door: barge it open with the shoulder (never on a key press)
    if not ledge and not explicit and KJLC.cfg.doorBarge and KJLC.findDoor and doorPace(player) then
        local doorAngle = math.max(KJLC.cfg.autoAngle or 37, KJLC.DOOR_ANGLE)
        local door, whyD, infoD = KJLC.findDoor(player, reach("KJLC_DoorBarge", KJLC.cfg.bargeDist or 0.9), math.cos(doorAngle * 0.0174533), false)
        if door then ledge = door
        elseif infoD == "the door is open" and why == "door" then
            why = "none"               -- running through an open doorway: nothing to report
        else
            if whyD == "doorno" then why = whyD end
            if infoD and (why == "door" or why == whyD) then detail = "door: " .. infoD end
        end
    end
    -- running or sprinting at a waist-high object at most two tiles deep: slide across it (never on a key press)
    if not ledge and not explicit and not doorOnly and KJLC.cfg.objectSlide and KJLC.findSlideObject and paceOk(player, KJLC.cfg.objectNeed, true) then
        local obj, whyO, infoO = KJLC.findSlideObject(player, reach("KJLC_HoodSlide", KJLC.cfg.autoDist), runAlign(), false)
        if obj then ledge = obj
        elseif whyO == "hoodblocked" then why, detail = whyO, "object: " .. tostring(infoO) end
    end
    if not ledge then
        if explicit then
            lastTry = now()
            -- nothing to climb, drop from or slide over here: stay silent. The climb key or button is
            -- often shared with other actions (a controller face button), and a message on every press
            -- away from any wall is noise. A message is only shown when something was found and refused.
            if why ~= "nowall" and why ~= "nodrop" and why ~= "none" and why ~= "nocar" then
                KJLC.say(player, reasonText(why))
            end
        elseif KJLC.cfg.debug and why ~= "nowall" and why ~= "far" and why ~= "none" then
            -- running at a wall or edge that does not qualify: say why in the log, at most every 2 s
            local msg = detail and ("auto: " .. (string.find(detail, "^[a-z]+:") and "" or "edge in front, no leap: ") .. detail)
                or ("auto: wall in front not climbable: " .. tostring(why))
            if msg ~= autoLog.msg or now() - autoLog.t > 2000 then
                KJLC.log(msg .. " (press the climb key there for the full check)")
                autoLog.msg, autoLog.t = msg, now()
            end
        end
        return false
    end
    -- Balance edition: the move that was found needs its Nimble level. At a run nothing is said and the
    -- game carries on as usual; a key press says the level needed.
    local need, have = KJLC.nimbleShort(player, ledge.anim)
    if need then
        lastTry = now()
        local msg = string.format("refused, %s needs Nimble %d (has %d)", tostring(ledge.anim), need, have)
        if explicit then
            if verbose then KJLC.log(msg) end
            KJLC.say(player, string.format(KJLC.L("Needs Nimble %d", "Precisa de Nimble %d"), need))
        elseif KJLC.cfg.debug and (msg ~= autoLog.msg or now() - autoLog.t > 2000) then
            KJLC.log("auto: " .. msg)
            autoLog.msg, autoLog.t = msg, now()
        end
        return false
    end
    local body = bodyProblem(player, ledge)
    if body then
        lastTry = now()
        if verbose or not explicit then KJLC.log("refused, " .. body) end
        KJLC.say(player, reasonText(body))
        return false
    end
    lastTry = now()
    if ledge.kind == "low" then
        KJLC.log(string.format("low climb (press): object %.2f tiles away, %s + path", ledge.dist, ledge.anim))
    elseif ledge.window then
        KJLC.log(string.format("window jump (running): window %.2f tiles away, %s + path", ledge.dist, ledge.anim))
    elseif ledge.door then
        KJLC.log(string.format("door barge (running): door %.2f away, %s + path", ledge.dist, ledge.anim))
    elseif ledge.kind == "hood" then
        KJLC.log(string.format((ledge.object and "object slide" or "hood slide") .. " (%s): %.2f tiles wide, side %.2f away, %s + path",
            explicit and "press" or "running", ledge.width, ledge.dist, ledge.anim))
    elseif ledge.kind == "leap" and ledge.gap then
        KJLC.log(string.format("roof gap jump over the %s edge (%s), %d tile(s) wide, %s + path", ledge.dOut.key,
            explicit and "press" or "running", ledge.gap, ledge.anim))
    elseif ledge.kind == "leap" then
        KJLC.log(string.format("%s over the %s edge (%s), %d level(s) down, %s + path",
            ledge.railing and "railing vault" or "leap", ledge.dOut.key,
            explicit and "press" or "running", ledge.floors, ledge.anim))
    elseif ledge.kind == "off" then
        KJLC.log(string.format("ledge-off over the %s edge (press), %s", ledge.dOut.key, ledge.anim))
    else
        KJLC.log(string.format("climb %s (%s), %s + path", ledge.d.key, explicit and "press" or "running", ledge.anim))
    end
    if not (KJLC.PATHS and KJLC.PATHS[ledge.anim] and #KJLC.PATHS[ledge.anim].a > 1) then
        KJLC.log("refused: no root path for " .. tostring(ledge.anim) .. " (KJLC_Path file missing)")
        return false
    end
    ISTimedActionQueue.clear(player)
    if ledge.kind == "low" then ISTimedActionQueue.add(KJLCLowClimbAction:new(player, ledge))
    elseif ledge.window then ISTimedActionQueue.add(KJLCWindowJumpAction:new(player, ledge))
    elseif ledge.door then ISTimedActionQueue.add(KJLCDoorBargeAction:new(player, ledge))
    elseif ledge.kind == "hood" then ISTimedActionQueue.add(KJLCHoodSlideAction:new(player, ledge))
    else ISTimedActionQueue.add(KJLCClimbAction:new(player, ledge)) end
    return true
end

--- A climb key or button press from any source; several sources can report the same press.
--  Returns true when a climb started.
local function onPress(player, source)
    if not KJLC.cfg.enabled or KJLC.cfg.mode == 2 then return false end
    if now() - lastInput < 300 then return false end
    lastInput = now()
    if not player or player:isDead() then return false end
    -- standing on an object: the same key steps back down
    if KJLC.isPerched and KJLC.isPerched(player) then KJLC.unperch(player, "climb key") return true end
    if KJLC.cfg.debug then KJLC.log("press from " .. source) end
    local ok, res = pcall(KJLC.tryClimb, player, true)
    if not ok then KJLC.log("error: " .. tostring(res)) return false end
    return res == true
end

--- Is this player in the middle of a climb (queued, waiting or playing)?
function KJLC.isClimbing(player)
    local q = player and ISTimedActionQueue.getTimedActionQueue(player)
    if not (q and q.queue) then return false end
    for _, a in ipairs(q.queue) do
        local t = a.Type
        if t == "KJLCClimbAction" or t == "KJLCHoodSlideAction" or t == "KJLCDoorBargeAction"
            or t == "KJLCWindowJumpAction" or t == "KJLCLowClimbAction" then return true end
    end
    return false
end

-- keyboard: the key event, and also polling the key state every tick, because camera mods
-- (Viewpoint) can take the key event before other mods see it
local function onKeyPressed(key)
    if key == KJLC.cfg.key and key ~= 0 then onPress(getSpecificPlayer(0), "key event") end
end
local keyWasDown = false
local function pollKey(player)
    if KJLC.cfg.key == 0 or player:getPlayerNum() ~= 0 then return end
    local down = safe(function() return isKeyDown(KJLC.cfg.key) end) == true
    if down and not keyWasDown then onPress(player, "key state") end
    keyWasDown = down
end

-- controller: the climb button (A by default) while no menu has the controller's focus.
-- A world button press also goes to the game's own button prompt (ISButtonPrompt: open, loot, climb a
-- fence...), and that action would replace or cancel the climb. So a press that starts a climb, and any
-- A/B/X/Y press during a climb, is NOT passed on. Start and Back (pause, map) always are.
local BUTTONS = { "AButton", "YButton", "XButton", "BButton" }
local FACE = { "AButton", "BButton", "XButton", "YButton" }

-- 1.2.5 (user 2026-12-02): facing a shelf, counter or crate, Viewpoint's quick loot has priority over
-- the low climb. This hook runs before Viewpoint's own (it is installed later), so it hands the press to
-- Viewpoint first, marked the way Viewpoint marks it so the release is Viewpoint's too. Viewpoint not
-- taking it (no loot prompt) leaves the climb as before.
local function viewpointTakes(controller, button, player)
    local pads = Viewpoint and Viewpoint.Pads
    if not (pads and pads.menuPress and KJLC.lootAhead and KJLC.lootAhead(player)) then return false end
    if not pads.menuPress(controller.id, button) then return false end
    controller.viewpointMenu = controller.viewpointMenu or {}
    controller.viewpointMenu[button] = true
    if KJLC.cfg.debug then KJLC.log("press given to Viewpoint quick loot (container ahead)") end
    return true
end
local function hookJoypad()
    if KJLC.joypadHooked or not JoypadControllerData then return end
    KJLC.joypadHooked = true
    local orig = JoypadControllerData.onPressButton
    function JoypadControllerData:onPressButton(button)
        local swallow = false
        pcall(function()
            local jd = self.joypad
            if not (jd and not jd.focus and jd.player ~= nil) then return end
            local player = getSpecificPlayer(jd.player)
            if not player or isGamePaused() then return end
            -- a world cursor is out (Place Item, build, move furniture): A places it, so the press is the cursor's,
            -- never a climb (user 2026-12-07: Place Item did not work on the controller, A started a low climb)
            local cell = getCell()
            if cell and cell:getDrag(jd.player) then return end
            local isFace = false
            for _, n in ipairs(FACE) do if Joypad[n] and button == Joypad[n] then isFace = true end end
            if isFace and KJLC.isClimbing(player) then swallow = true return end
            local name = BUTTONS[KJLC.cfg.padButton or 1]
            if name and Joypad[name] and button == Joypad[name] then
                if not (KJLC.isPerched and KJLC.isPerched(player)) and viewpointTakes(self, button, player) then
                    swallow = true
                    return
                end
                if onPress(player, "controller " .. name) then swallow = true end
            end
        end)
        if swallow then return end
        return orig(self, button)
    end
    KJLC.log("controller button hooked")
end

-- running into a climbable wall: checked every tick while running or sprinting, and for 0.7 s after
-- (the run stops the moment the player bumps into the wall)
local runUntil = {}
local function onPlayerUpdate(player)
    if not player or not player:isLocalPlayer() or player:isDead() then return end
    pollKey(player)
    if not KJLC.cfg.enabled or (KJLC.cfg.mode ~= 2 and KJLC.cfg.mode ~= 3) then return end
    local n = player:getPlayerNum()
    KJLC.notePace(player)
    -- checked while running or sprinting and for the grace time after; each move then applies its own "Needs"
    if (player:isRunning() == true or player:isSprinting() == true) and player:isPlayerMoving() then
        runUntil[n] = now() + (KJLC.cfg.runGrace or 0.7) * 1000
    end
    if not runUntil[n] or now() > runUntil[n] then return end
    local ok, err = pcall(KJLC.tryClimb, player, false)
    if not ok then KJLC.log("error: " .. tostring(err)) end
end

Events.OnKeyPressed.Add(onKeyPressed)
Events.OnPlayerUpdate.Add(onPlayerUpdate)
Events.OnGameStart.Add(hookJoypad)
