-- KINETICS - Parkour: window jump. Sprinting at a window goes through it and lands in a forward roll.
--
-- SAFETY RULE: the move only runs when the floor on the other side is at the SAME level as the player.
-- A window with a drop behind it is never used, so the move can never throw the character off a storey.
-- The whole landing lane is checked, not just the first tile, so a window opening onto a narrow ledge
-- with a drop past it is refused too. The character is carried along the clip's own path from start to
-- finish, so the game never gets a chance to apply fall damage.
--
-- The glass is smashed on the frame the body reaches the window (KJLC_Hit), at a reduced volume like the
-- door barge; an open window, a smashed one or an empty frame is gone through as it is. Sprint only
-- (a run past a window must not trigger it), never on a key press.
require "KineticsParkour/KJLC_Core"
require "KineticsParkour/KJLC_Action"
require "KineticsParkour/KJLC_HoodSlide"

-- Free floor past the window. The clip runs 5.4 tiles past it: the landing at 1.4, the roll, the first
-- stride at 3.3. MIN tiles are needed (the roll is never cut); up to LANE are looked at, and the first
-- blocked one after MIN ends the move short of it (ledge.maxS, see KJLCClimbAction:update).
-- 1.2.16 (players, 2026-12-03/05: "thrown through a second-storey window onto the street"): CLEAR more
-- tiles past the lane must have a floor too. An upper-floor window that opens onto a small flat roof
-- passed the old check (4 tiles of floor), and the sprint after the roll carried the body off the roof's
-- edge. A missing floor anywhere within LANE + CLEAR tiles now refuses the jump; only an obstacle (a wall,
-- furniture, a fence), which stops the body, may still end the move short.
KJLC.WINDOW = { LANE = 6, MIN = 4, CLEAR = 2 }

local function safe(f)
    local ok, v = pcall(f)
    if ok then return v end
    return nil
end

local has = KJLC.has

--- The square the window is reached from: the player's own square, or the next one in direction d
--  when the player is still a tile further back (the clip's run-up is 1.45 tiles, so the move is picked
--  up early at a sprint). Returns that square, its neighbour past the window, the window, and the
--  distance from the player to the window line; or nil plus a reason and a debug line.
local function windowAhead(player, sq, d, maxDist)
    local cell = getCell()
    local x, y, z = sq:getX(), sq:getY(), sq:getZ()
    local along = (d.axis == "x") and player:getX() or player:getY()
    local B, lastInfo = sq, "no window on this edge"
    for k = 1, 2 do
        local T = cell:getGridSquare(B:getX() + d.dx, B:getY() + d.dy, z)
        if not T then return nil, "nowindow", "no square in front" end
        -- a window (closed, open or smashed), an empty frame (IsoWindowFrame), or a player-built window frame
        local win = safe(function() return B:getWindowTo(T) end) or safe(function() return B:getWindowFrameTo(T) end)
            or safe(function() return B:getWindowThumpableTo(T) end)
        if win then
            local line
            if d.key == "N" then line = B:getY() elseif d.key == "S" then line = B:getY() + 1
            elseif d.key == "W" then line = B:getX() else line = B:getX() + 1 end
            local dist = (line - along) * d.s
            if dist < 0.15 or dist > maxDist then
                return nil, "far", string.format("window %.2f tiles away (0.15 to %.2f)", dist, maxDist)
            end
            return B, T, win, dist
        end
        -- no window on this edge: look one square further only if that square can be run through
        if k == 1 then
            if not KJLC.solid(T) or safe(function() return T:isSolid() end) or safe(function() return T:isSolidTrans() end)
                or safe(function() return T:isFree(false) end) == false or safe(function() return T:getVehicleContainer() end)
                or safe(function() return B:isWallTo(T) end) or safe(function() return B:isDoorTo(T) end)
                or safe(function() return B:isBlockedTo(T) end) or safe(function() return T:HasStairs() end) then
                return nil, "nowindow", lastInfo
            end
            local far = (d.axis == "x") and (T:getX() + (d.s > 0 and 1 or 0)) or (T:getY() + (d.s > 0 and 1 or 0))
            if (far - along) * d.s > maxDist then return nil, "nowindow", lastInfo end
            B = T
        end
    end
    return nil, "nowindow", lastInfo
end

local function checkWindow(player, sq, d, maxDist)
    local cell = getCell()
    local B, T, win, dist = windowAhead(player, sq, d, maxDist)
    if not B then return nil, T, win end
    local x, y, z = B:getX(), B:getY(), B:getZ()
    if safe(function() return win:isBarricaded() end) then return nil, "windowno", "the window is barricaded" end
    -- 1.2.13: a smashed window is gone through as it is. Until 1.2.12 it was refused here: isDestroyed()
    -- is the game's "the glass is smashed" (the same field as isSmashed()), not "the frame is gone".
    -- A window the game marks as unbreakable (isInvincible: it cannot be climbed through either) is refused.
    if safe(function() return win:isInvincible() end) == true then return nil, "windowno", "the window cannot be broken" end
    local line
    if d.key == "N" then line = y elseif d.key == "S" then line = y + 1 elseif d.key == "W" then line = x else line = x + 1 end
    sq = B

    -- the landing lane: free floor at the SAME level all the way, nothing solid, no wall across it,
    -- and no drop. An obstacle within MIN tiles refuses the move; past MIN it ends the move before it.
    -- A missing floor refuses the move anywhere in the lane and CLEAR tiles past it (1.2.16).
    local prev, maxS = sq, nil
    for k = 1, KJLC.WINDOW.LANE + (KJLC.WINDOW.CLEAR or 0) do
        local S = cell:getGridSquare(x + d.dx * k, y + d.dy * k, z)
        local why, bad
        if not S or not KJLC.solid(S) then
            -- a drop: refused wherever it is, the body would still be sprinting when it gets there
            return nil, "windowdrop", string.format("no floor at the same level %d tile(s) past the window", k)
        elseif k > KJLC.WINDOW.LANE then
            -- past the lane only the floor matters (the move is over before any obstacle there)
        elseif safe(function() return S:isSolid() end) or safe(function() return S:isSolidTrans() end)
            or safe(function() return S:isFree(false) end) == false then
            why, bad = "windowno", string.format("something stands in the way (tile %d)", k)
        elseif safe(function() return S:HasStairs() end) then
            why, bad = "windowno", string.format("stairs in the way (tile %d)", k)
        elseif has(S, "water") then
            why, bad = "windowdrop", string.format("water on the other side (tile %d)", k)
        elseif safe(function() return S:getVehicleContainer() end) then
            why, bad = "windowno", string.format("a vehicle in the way (tile %d)", k)
        elseif k > 1 and (safe(function() return prev:isWallTo(S) end) or safe(function() return prev:isDoorTo(S) end)
            or safe(function() return prev:isWindowTo(S) end) or safe(function() return prev:isBlockedTo(S) end)) then
            why, bad = "windowno", string.format("a wall or fence across the lane (tile %d)", k)
        end
        if bad then
            if k <= KJLC.WINDOW.MIN then return nil, why, bad end
            maxS = (k - 1) - 0.35
            break
        end
        prev = S
    end

    local base = (d.axis == "x") and y or x
    local mid = base + 0.5
    local nearX, nearY
    if d.axis == "x" then nearX, nearY = line, mid else nearX, nearY = mid, line end
    -- where the player is across the window: eased to the middle during the run-up instead of a snap
    local lat = (d.axis == "x") and player:getY() or player:getX()
    local latOff = math.max(-0.4, math.min(0.4, lat - mid))
    return { kind = "hood", window = win, anim = "KJLC_WindowJump", z = z, dist = dist, nearX = nearX, nearY = nearY,
             dx = d.dx, dy = d.dy, width = KJLC.HOOD.CLIP_W, sq = sq, maxS = maxS, latOff = latOff },
           nil, string.format("OK window %.2f tiles away, %s", dist,
               maxS and string.format("lane ends %.2f tiles past it", maxS) or string.format("%d tiles clear behind it", KJLC.WINDOW.LANE))
end

--- Look for a window to jump through, in the tile direction the player faces.
function KJLC.findWindow(player, maxDist, minAlign, verbose)
    if not player or player:isDead() or player:getVehicle() then return nil, "nowindow" end
    -- 1.2.18: every faced edge (a diagonal run faces two)
    return KJLC.firstFaced(player, minAlign, maxDist, checkWindow, "nowindow", "window", verbose)
end

-- ---------------------------------------------------------------- the action
KJLCWindowJumpAction = KJLCHoodSlideAction:derive("KJLCWindowJumpAction")
local W = KJLCWindowJumpAction

--- The clip starts about a tile and a half before the window, and the player triggers it closer than
--  that. The difference is absorbed during the run-up and is gone by the time the feet leave the
--  ground, so the body passes over the sill exactly where it was built to.
function W:placeAt(pct)
    local a = self:shifted(self:pathAt(pct), pct)
    local L = self.ledge
    self.sNow = -a
    local x, y = self:sideways(L.nearX + L.dx * (-a), L.nearY + L.dy * (-a), pct)
    KJLC.place(self.character, x, y, L.z)
end

--- The frame the body reaches the window: the glass goes.
function W:hit()
    if self.hitDone then return end
    self.hitDone = true
    local p, win = self.character, self.ledge.window
    local vol = math.max(0, math.min(1, KJLC.cfg.bargeVolume or 0.35))
    if not instanceof(win, "IsoWindow") or safe(function() return win:isSmashed() end)
        or safe(function() return win:isGlassRemoved() end) or safe(function() return win:IsOpen() end) then
        KJLC.log("window jump: open or empty frame, nothing to smash")
    else
        -- smashWindow(true, ...) breaks the glass without the game's own world sound (radius 70) and
        -- without the multiplayer sync call; the sound is played here instead, turned down, with a
        -- smaller noise for the zombies. In multiplayer other players would not see the glass go.
        pcall(function() win:smashWindow(true, false) end)
        pcall(function()
            local em = p:getEmitter()
            local id = em:playSound("SmashWindow")
            em:setVolume(id, vol)
        end)
        pcall(function() addSound(p, p:getX(), p:getY(), p:getZ(), 16, 16) end)
        KJLC.log("window jump: glass smashed")
    end
end

function W:animEvent(event, parameter)
    if event == "KJLC_Hit" then self:hit() return end
    KJLCClimbAction.animEvent(self, event, parameter)
end

function W:update()
    KJLCClimbAction.update(self)
    if not self.hitDone and self.phase == "climb" and (self.pct or 0) >= ((self.path and self.path.hitPct) or 0.22) then self:hit() end
end

function W:finish()
    if self.phase == "done" then return end
    if not self.hitDone then self:hit() end
    self.phase = "done"
    local p = self.character
    self:placeAt(self.early and self.pct or 1)
    if not self.wasNoClip then pcall(function() p:setNoClip(false) end) end
    pcall(function() p:getStats():remove(CharacterStat.ENDURANCE, KJLC.cfg.windowCost or 0.07) end)
    KJLC.grantXp(p, self.ledge)
    self:forceComplete()
end
