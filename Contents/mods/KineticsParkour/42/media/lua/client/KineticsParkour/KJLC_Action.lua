-- KINETICS - Parkour: the climb as a timed action (client side, like vanilla ISClimbOverFence).
--
-- One continuous clip for the climb (Bob_KJLC_LedgeUp). Its bones are stored relative to
-- a root path that follows the body (KJLC_Path_*.lua, one entry per frame). Every tick this action puts
-- the player's REAL position on that path, so the camera, the wall cutaway and the visible floor follow
-- the body up the wall instead of staying on the ground and jumping a floor at the end.
-- The ledge-off (Bob_KJLC_LedgeOff) uses the same path, the other way: ledge.d is then the direction the
-- player faces while hanging (toward the building), ledge.z the ground level, and the path goes from
-- z = 1 (the top) to z = 0. Facing that way turns the player around first (vanilla 180 turn), and the
-- clip starts once the turn has finished (waitToStart).
-- The clip sends KJLC_Sync every 2 % with its percent: the path is driven by the animation's own clock,
-- so position and bones never drift apart. Gravity is held while airborne (as the HANG ON mod does:
-- bClimbing on, falling off, fall time 0).
require "TimedActions/ISBaseTimedAction"
require "KineticsParkour/KJLC_Core"

KJLCClimbAction = ISBaseTimedAction:derive("KJLCClimbAction")
local A = KJLCClimbAction

A.WAIT_MAX = 1.5          -- s: longest wait for the run to stop before starting anyway
A.WAIT_MAX_TURN = 2.5     -- s: the same for a ledge-off, which first turns the player around
A.NO_SYNC_ABORT = 2.0     -- s without any sync event: the animation is not playing
-- Base playback rate of the clips. The option "Move speed" multiplies it (1.0 = this pace). The same rate
-- drives the clip (KJLC_Speed, the m_SpeedScale of every node) and the position along the root path
-- (A:update), so the two stay in step.
-- User, 2026-11-29: all animations 30 % faster (kept on 2026-12-02: the stall after the run-through moves
-- was not the speed).
A.BASE_SPEED = 1.3
-- Per clip, on top of the base rate. User, 2026-12-06: the door barge 30 % slower than it was ("it looks
-- like a flash, the player cannot see what happened"): 1.3 x 0.7 = 0.91 of the clip's own pace, and its
-- root path (6 tiles/s at 1.3) now runs at about 4.2 tiles/s.
A.CLIP_SPEED = { KJLC_DoorBarge = 0.7 }

local function now() return getTimestampMs() end

function A:isValid()
    local p = self.character
    return p ~= nil and not p:isDead() and p:getVehicle() == nil
end

-- ---------------------------------------------------------------- movement freeze
-- Two ways to take the movement away while a clip plays:
--   "block"  (IsoPlayer.setBlockMovement): zeroes the input and keeps the facing, so the game itself
--            clears isMoving and the run state settles into idle, where the vanilla idle -> actions
--            transition plays the clip. Used by the moves that start from a standstill (climb, ledge-off,
--            low climb).
--   "ignore" (setIgnoreMovement): IsoPlayer.updateInternal2 returns right after the OnPlayerUpdate event
--            and before it reads the input, so isPlayerMoving, running and sprinting keep their last
--            value and the run or sprint state stays exactly where it is. The clip is then played by a
--            node of that state (AnimSets/player/run|sprint/KJLC_*.xml), the position comes from this
--            action, and when the clip ends the state is still run or sprint: no stop, no idle pose.
--            Used by the direct starts (slides, leaps, barge, window).
-- The game does not load media/actiongroups from mods (ActionGroup.load lists the vanilla folder with
-- plain java.io.File), so a mod cannot add a run -> actions transition; this is the way around it.
local frozen = {}
function A.freeze(p, on, how)
    if on then
        frozen[p] = how or "block"
        if how == "ignore" then
            pcall(function() p:setIgnoreMovement(true) end)
        else
            pcall(function() p:setBlockMovement(true) end)
            pcall(function() p:setRunning(false) end)
            pcall(function() p:setSprinting(false) end)
        end
    else
        frozen[p] = nil
        pcall(function() p:setIgnoreMovement(false) end)
        pcall(function() p:setBlockMovement(false) end)
    end
end

-- Safety net: whatever ends the climb (an error, another mod clearing the queue), the player is never
-- left frozen or weightless.
Events.OnTick.Add(function()
    for p in pairs(frozen) do
        local ok, climbing = pcall(KJLC.isClimbing, p)
        if not ok or not climbing then
            A.freeze(p, false)
            KJLC.hold(p, false)
            pcall(function() p:clearVariable("KJLC_Direct") end)
            KJLC.log("movement released (no climb running)")
        end
    end
end)

-- ---------------------------------------------------------------- path
function A:pathAt(pct)
    local P = self.path
    local n = #P.a
    local f = 1 + math.max(0, math.min(1, pct)) * (n - 1)
    local i = math.floor(f)
    if i >= n then return P.a[n], P.z[n] end
    local u = f - i
    return P.a[i] + (P.a[i + 1] - P.a[i]) * u, P.z[i] + (P.z[i + 1] - P.z[i]) * u
end

--- The clip opens further from the obstacle than the player is when the move triggers (the run-up
--  stance was built a fixed distance out). The difference is absorbed during the run-up and is gone
--  by the time the body reaches the obstacle (the take-off of a leap, the near side of a hood, the
--  door plane), so nothing snaps at the start and the rest of the path stays exactly as measured: a
--  vault has to pass over its railing at the height it was built for, and squeezing the whole path
--  would move the body's crossing point.
function A:shifted(a, pct)
    if self.startShift and self.takeoff and pct < self.takeoff then
        return a + self.startShift * (1 - pct / self.takeoff)
    end
    return a
end

--- The run-through moves (door, window) go through the middle of the opening, but the player may arrive
--  off-centre: ledge.latOff (tiles across the move line) is eased out over the run-up, like the
--  distance shift, instead of a sideways snap on the first frame.
function A:sideways(x, y, pct)
    local off, L = 0, self.ledge
    if L.latOff and self.fadeEnd and self.fadeEnd > 0.01 and pct < self.fadeEnd then
        off = L.latOff * (1 - pct / self.fadeEnd)
    end
    if off == 0 then return x, y end
    if (L.dx or 0) ~= 0 then return x, y + off end
    return x + off, y
end

--- Put the player on the path at pct (0..1) of the clip.
function A:placeAt(pct)
    local a, zf = self:pathAt(pct)
    local L = self.ledge
    a = self:shifted(a, pct)
    local along = L.wall + L.d.s * (-a)                     -- a > 0 = the player's side of the wall line
    local x, y
    if L.d.axis == "x" then x, y = along, self.lateral else x, y = self.lateral, along end
    local z = L.z + zf
    -- on a sloped top, the last part of the path lands on the real surface height
    if zf > 1 and L.hEnd and self.zTop then z = L.z + 1 + (zf - 1) * (L.hEnd / self.zTop) end
    local p = self.character
    KJLC.hold(p, true)                 -- gravity off for the physics, back on for the draw (see KJLC.hold)
    pcall(function() p:setbFalling(false) end)
    pcall(function() p:setFallTime(0) end)
    pcall(function() p:setLastFallSpeed(0) end)
    KJLC.place(p, x, y, z)
end

--- Air squares on the way (the column above the start, one level up): the game needs a square to
--  hold a player there, as the HANG ON mod does with createNewGridSquare. Never in unloaded chunks.
function A:prepareVolume()
    local L = self.ledge
    local cell = getCell()
    local sq = L.sq
    local x, y, z = sq:getX(), sq:getY(), sq:getZ() + 1
    -- ledge-off: the root leaves the top over the edge before it goes down (the air past the edge)
    if L.kind == "off" then x, y, z = sq:getX() + L.dOut.dx, sq:getY() + L.dOut.dy, sq:getZ() end
    -- leap: the root flies over the whole lane, from the top level down to the level above the ground
    if L.kind == "leap" then
        for k = 1, L.lane or 1 do
            for level = L.z + 1, sq:getZ() do
                local ax, ay = sq:getX() + L.dOut.dx * k, sq:getY() + L.dOut.dy * k
                if not cell:getGridSquare(ax, ay, level) then
                    pcall(function()
                        if cell:getChunkForGridSquare(ax, ay, level) then cell:createNewGridSquare(ax, ay, level, true) end
                    end)
                end
            end
        end
        return
    end
    if cell:getGridSquare(x, y, z) then return end
    pcall(function()
        if cell:getChunkForGridSquare(x, y, z) then cell:createNewGridSquare(x, y, z, true) end
    end)
end

-- ---------------------------------------------------------------- start
-- The game only enters the "actions" animation state (where the climb node lives) from idle or walk,
-- and only while not turning; a climb started while running waits here until the run has stopped.
function A:waitToStart()
    local p = self.character
    -- Direct start (cfg.directStart): the moves that are triggered at a run (slides, leaps, the door
    -- barge, the window jump) play inside the run or sprint state itself. Each of those clips has a node
    -- in AnimSets/player/run and /sprint, chosen while PerformingAction names it and KJLC_Direct is set;
    -- start() freezes the input with setIgnoreMovement so the state cannot change under the clip. If the
    -- node were missing, the clip would simply not play and the no-sync failsafe in update() would cancel
    -- the move after 2 s and give the input back.
    if KJLC.cfg.directStart and not self.tWait and (self.ledge.kind == "hood" or self.ledge.kind == "leap") then
        local st = tostring(p:getActionStateName())
        if st == "run" or st == "sprint" then
            self.tWait = now()
            self.direct = true
            self.entrySpeed = A.speedOf(p)
            pcall(function() p:setVariable("KJLC_Direct", true) end)
            self:face()
            if KJLC.cfg.debug then KJLC.log("direct start from state " .. st) end
            return false
        end
    end
    if not self.tWait then
        self.tWait = now()
        A.freeze(p, true)
        self:face()
    end
    local state = tostring(p:getActionStateName())
    local turning = p:isTurning()
    local waitMax = (self.ledge.kind == "off") and A.WAIT_MAX_TURN or A.WAIT_MAX
    if ((state == "idle" or state == "movement") and not turning) or (now() - self.tWait) / 1000 > waitMax then
        if KJLC.cfg.debug then
            KJLC.log(string.format("start after %.2f s in state %s (turning %s)", (now() - self.tWait) / 1000, state, tostring(turning)))
        end
        return false
    end
    return true
end

function A:face()
    self.character:setForwardDirection(self.ledge.d.dx, self.ledge.d.dy)
end

--- Face the wall only if something turned the character away (a snap every tick would keep the
--  game's "isTurning" on and block the actions state).
function A:keepFacing()
    local f = self.character:getForwardDirection()
    if f:getX() * self.ledge.d.dx + f:getY() * self.ledge.d.dy < 0.98 then self:face() end
end

function A:start()
    local p = self.character
    p:setVariable("KJLC_Speed", self.speed)
    self:prepareVolume()
    self.pct, self.syncPct, self.syncT = 0, 0, nil
    self:placeAt(0)
    self:face()
    A.freeze(p, true, self.direct and "ignore" or "block")
    self.phase = "climb"
    self.t0 = now()
    self:setActionAnim(self.ledge.anim)
end

-- ---------------------------------------------------------------- driven by the animation
function A:animEvent(event, parameter)
    if event == "KJLC_Sync" then
        local v = tonumber(parameter)
        if v then
            self.syncPct = v / 100
            self.syncT = now()
            if self.syncPct > self.pct then self.pct = self.syncPct end
        end
    elseif event == "KJLC_Done" then
        self:finish()
    end
end

function A:update()
    if self.phase ~= "climb" then return end
    self:keepFacing()
    self.character:setMetabolicTarget(Metabolics.HeavyWork)
    local p = self.character
    local t = now()
    if self.syncT then
        -- between two sync events, advance at the clip's speed, never more than one step (2 %) past
        -- the last event, and never backwards
        local est = self.syncPct + (t - self.syncT) / 1000 * self.speed / self.path.dur
        est = math.min(est, self.syncPct + 0.025)
        if est > self.pct then self.pct = est end
    end
    self:placeAt(self.pct)
    -- Hand-over of the run-through moves (2026-12-02). The clips close on a sprint cycle whose root path
    -- peaks near 6.7 tiles/s in game, twice the pace of a running player (about 3.4): the body surged
    -- forward, and then the game's own run started from zero. Inside the closing stretch (the last
    -- A.EXIT_FRAMES frames) the move now ends as soon as the path is as fast as the player was when the move
    -- began; the game's run or sprint blends in from there and the bridge below keeps the pace meanwhile.
    if self.direct and self.entrySpeed and not self.early then
        local P = self.path
        local n = #P.a
        local f = self.pct * (n - 1)
        if f >= (n - 1) - A.EXIT_FRAMES then
            -- 1.2.16: a clip whose closing stretch never gets as fast as the player was (the slowed door
            -- barge under a sprint) hands over at its own fastest point instead of playing out its last,
            -- slowing frames, which was a dip in pace right before the game's run took over.
            if not self.exitPeak then
                local peak = 0
                for k = math.max(1, n - A.EXIT_FRAMES), n - 1 do peak = math.max(peak, math.abs(P.a[k + 1] - P.a[k])) end
                self.exitPeak = peak * (P.fps or 30) * self.speed
            end
            local i = math.min(n - 1, math.floor(f) + 1)
            local v = math.abs(P.a[i + 1] - P.a[i]) * (P.fps or 30) * self.speed
            if v >= math.min(self.entrySpeed, self.exitPeak * 0.98) then
                self.early = true
                self.exitSpeed = self.entrySpeed
                self.cutSpeed = v
                if KJLC.cfg.debug then
                    KJLC.log(string.format("hand-over at %d %% (path %.1f tiles/s, entry %.1f tiles/s)", math.floor(self.pct * 100), v, self.entrySpeed))
                end
                self:finish()
                return
            end
        end
    end
    -- a short lane (a wall or furniture some tiles past the obstacle, found by the move's check): the move
    -- ends where the free floor ends, back in the run state, instead of carrying the body through it.
    -- sNow = tiles past the obstacle's near line, set by the run-through moves' placeAt.
    if self.ledge.maxS and self.sNow and self.sNow >= self.ledge.maxS then
        self.early = true
        KJLC.log(string.format("lane ends %.2f tiles past the obstacle: move ended at %d %%", self.ledge.maxS, math.floor(self.pct * 100)))
        self:finish()
        return
    end

    if KJLC.cfg.debug and not self.checked and (t - self.t0) > 400 then
        self.checked = true
        local dbg = ""
        pcall(function() dbg = tostring(p:getAnimationDebug()) end)
        dbg = string.gsub(dbg, "%s+", " ")
        KJLC.log(string.format("playing: state %s, PerformingAction %s, synced %s | %s",
            tostring(p:getActionStateName()), tostring(p:getVariableString("PerformingAction")),
            tostring(self.syncT ~= nil), string.sub(dbg, 1, 260)))
    end
    -- failsafe: no sync for a while = the animation is not playing
    local last = self.syncT or self.t0
    if (t - last) / 1000 > A.NO_SYNC_ABORT then
        if self.pct > 0.6 then
            KJLC.log(string.format("no animation sync for %.1f s at %d %%: finishing on the top", A.NO_SYNC_ABORT, math.floor(self.pct * 100)))
            self:finish()
        else
            KJLC.log(string.format("no animation sync for %.1f s at %d %%: climb cancelled", A.NO_SYNC_ABORT, math.floor(self.pct * 100)))
            self:placeAt(0)
            self.phase = "done"
            KJLC.hold(p, false)
            self:forceStop()
        end
    end
end

function A:finish()
    if self.phase == "done" then return end
    self.phase = "done"
    local p = self.character
    self:placeAt(self.early and self.pct or 1)
    KJLC.hold(p, false)
    local cost = (self.ledge.kind == "off") and (KJLC.cfg.ledgeOffCost or 0.05) or (KJLC.cfg.enduranceCost or 0.10)
    if self.ledge.kind == "leap" then cost = KJLC.cfg.leapCost or 0.08 end
    pcall(function() p:getStats():remove(CharacterStat.ENDURANCE, cost) end)
    KJLC.grantXp(p, self.ledge)
    self:forceComplete()
end

-- ---------------------------------------------------------------- end / cancel
local function cleanup(self)
    -- when the last move ended: tryClimb waits cfg.chainLock seconds before the next one, so a move that
    -- lands in front of another obstacle cannot start a second one while the animation state is still on
    -- the first clip's node (which left the character stuck in the slide pose)
    KJLC.lastMoveEnd = now()
    KJLC.lastMoveKey = KJLC.moveKey(self.ledge)      -- 1.2.17: a door barge allows the next door sooner (KJLC.DOOR_CHAIN)
    pcall(function() self.character:clearVariable("KJLC_Direct") end)
    KJLC.hold(self.character, false)
    A.freeze(self.character, false)
    if self.direct then
        A.startCarry(self.character)
        A.startBridge(self.character, self.exitSpeed or self.entrySpeed, self.cutSpeed)
    end
    if KJLC.cfg.debug and self.direct then A.startTrace(self.character, self.ledge and self.ledge.anim) end
end

-- ---------------------------------------------------------------- pace before and after a run-through move
-- speedOf: the player's own pace (tiles/s), smoothed, measured while no move is running. It is the pace the
-- hand-over has to give back.
A.EXIT_FRAMES = 12      -- the closing sprint of the run-through clips (9 blended frames + 3 of the cycle)
A.BRIDGE_MS = 450
local pace = {}
function A.speedOf(p)
    local s = pace[p]
    if not s or not s.v then return nil end
    return math.max(2.5, math.min(6.0, s.v))
end
-- Bridge: when the move ends, the game's run blends in over about a quarter of a second and its movement
-- comes from that animation, so the body would slow to a stop and start again. Until the game's own step
-- reaches the pace again (or A.BRIDGE_MS at most), the missing part of each step is added along the facing.
-- It stops at a wall, when the player stops or aims, and when another move starts.
local bridge
function A.startBridge(p, v, vFrom)
    if not v then return end
    -- vFrom: the path's pace where the move ended, when it was above the player's (the door barge runs at
    -- 6 tiles/s all the way): eased down to the player's pace over 0.2 s instead of dropping in one tick
    bridge = { p = p, v = v, extra = math.max(0, (vFrom or v) - v), t0 = now(), t = now(), x = p:getX(), y = p:getY(), ok = 0 }
end
local function blockedAhead(p, x, y, dx, dy)
    local ok, blocked = pcall(function()
        local sq = getCell():getGridSquare(math.floor(x + dx * 0.3), math.floor(y + dy * 0.3), math.floor(p:getZ()))
        if not sq then return true end
        local cur = p:getCurrentSquare()
        if cur and sq ~= cur and cur:isBlockedTo(sq) then return true end
        if sq:isSolid() or sq:isSolidTrans() then return true end
        -- a vehicle ahead (not the one just slid over, which still overlaps the landing square)
        if cur and sq ~= cur and sq:isVehicleIntersecting() and not cur:isVehicleIntersecting() then return true end
        return false
    end)
    return (not ok) or blocked
end
Events.OnPlayerUpdate.Add(function(p)
    local t = now()
    local x, y = p:getX(), p:getY()
    local B = bridge
    if B and B.p == p then
        local age = t - B.t0
        local dt = math.min(100, t - B.t) / 1000
        B.t = t
        local moved = math.sqrt((x - B.x) ^ 2 + (y - B.y) ^ 2)
        local ok, stop = pcall(function()
            return age > A.BRIDGE_MS or p:isDead() or p:isAiming() or KJLC.isClimbing(p) or (age > 60 and not p:isPlayerMoving())
        end)
        if (not ok) or stop then
            bridge = nil
        else
            local want = (B.v + B.extra * math.max(0, 1 - age / 200)) * dt
            if age > 300 then want = want * (1 - 0.5 * (age - 300) / (A.BRIDGE_MS - 300)) end
            if moved >= 0.92 * want then B.ok = B.ok + 1 else B.ok = 0 end
            -- the game moves the body after this event: its step of this tick is estimated from the last
            -- two (it is still speeding up), otherwise the top-up would run one tick late and overshoot
            local coming = math.min(want, moved + math.max(0, moved - (B.moved or moved)))
            B.moved = moved
            if B.ok >= 3 then
                bridge = nil
            elseif want - coming > 0.002 then
                local d = p:getForwardDirection()
                local dx, dy = d:getX(), d:getY()
                local len = math.sqrt(dx * dx + dy * dy)
                if len < 0.01 then
                    bridge = nil
                else
                    dx, dy = dx / len, dy / len
                    local push = want - coming
                    if blockedAhead(p, x + dx * push, y + dy * push, dx, dy) then
                        bridge = nil
                    else
                        x, y = x + dx * push, y + dy * push
                        KJLC.place(p, x, y, p:getZ())
                        B.push = push
                    end
                end
            end
            B.x, B.y = x, y
        end
        return
    end
    -- pace sampler (not during a move). A dead character's entry is dropped (1.2.19: one was kept per death).
    if p:isDead() then pace[p] = nil return end
    local s = pace[p]
    if not s then s = {} pace[p] = s end
    local okc, climbing = pcall(KJLC.isClimbing, p)
    if s.t and okc and not climbing then
        local dt = t - s.t
        if dt > 5 and dt < 200 then
            local v = math.sqrt((x - s.x) ^ 2 + (y - s.y) ^ 2) / dt * 1000
            if v < 12 then s.v = s.v and (s.v + (v - s.v) * 0.3) or v end
        end
    end
    s.t, s.x, s.y = t, x, y
end)

-- ---------------------------------------------------------------- run carry-over
-- On a gamepad the game runs only while the left stick is pushed past 97.5 % of its range (the "Run" binding
-- is the stick itself). During a run-through move the input is frozen, so the thumb eases off without any
-- feedback, and on the first tick after the hand-over the game switches to walking: the body slows to a walk
-- for about half a second and then speeds up again (traced 2026-12-02). For A.RUN_CARRY_MS after a run-through
-- move the run is held on with setForceRun, as long as the player keeps moving and does not aim. A player who
-- already had the run latched (toggle to run) is left alone.
A.RUN_CARRY_MS = 1200
local carry
function A.startCarry(p)
    -- 1.2.17: a second move inside the first one's carry time (door after door) keeps that carry going
    if carry and carry.p == p then
        carry.t0 = now()
        pcall(function() p:setForceRun(true) end)
        return
    end
    local ok, latched = pcall(function() return p:isForceRun() end)
    if not ok or latched then return end
    carry = { p = p, t0 = now() }
    pcall(function() p:setForceRun(true) end)
end
-- OnPlayerUpdate fires right before the game reads the input (IsoPlayer.updateInternal2), so the flag set
-- here is what UpdateInputState sees on the same tick
Events.OnPlayerUpdate.Add(function(p)
    if not carry or carry.p ~= p then return end
    local over = (now() - carry.t0) > A.RUN_CARRY_MS or p:isDead()
    if not over then
        local ok, stopped = pcall(function() return (not p:isPlayerMoving()) or p:isAiming() end)
        over = (not ok) or stopped
    end
    pcall(function() p:setForceRun(not over) end)
    if over then carry = nil end
end)

-- ---------------------------------------------------------------- hand-over trace (debug only)
-- For 1.2 s after a run-through move ends, one log line per tick: the action state, the animation node and
-- its main track, isMoving / running / sprinting, the fall time and how far the body moved. Used to find
-- the stall where the clip hands the body back to the game's run (2026-12-02).
local trace
function A.startTrace(p, anim)
    trace = { p = p, t0 = now(), anim = tostring(anim), x = p:getX(), y = p:getY(), n = 0 }
    KJLC.log("hand-over trace start (" .. trace.anim .. ")")
end
Events.OnTick.Add(function()
    if not trace then return end
    local p, t = trace.p, now() - trace.t0
    if t > 1200 or not p or p:isDead() then KJLC.log("hand-over trace end") trace = nil return end
    trace.n = trace.n + 1
    local dbg = ""
    pcall(function() dbg = tostring(p:getAnimationDebug()) end)
    dbg = string.gsub(dbg, "%s+", " ")
    local node = string.match(dbg, "Node: (%S+)") or "?"
    local anim = string.match(dbg, "Anim: (%S+)") or "?"
    local function b(f) local ok, v = pcall(f) return ok and tostring(v) or "?" end
    local dx, dy = p:getX() - trace.x, p:getY() - trace.y
    trace.x, trace.y = p:getX(), p:getY()
    KJLC.log(string.format("trace %4d ms #%d state %s node %s anim %s | moving %s justMoved %s run %s (forced %s) sprint %s | fall %s falling %s | step %.3f",
        t, trace.n, b(function() return p:getActionStateName() end), node, anim,
        b(function() return p:isPlayerMoving() end), b(function() return p:isJustMoved() end),
        b(function() return p:isRunning() end), b(function() return p:isForceRun() end), b(function() return p:isSprinting() end),
        b(function() return string.format("%.2f", p:getFallTime()) end), b(function() return p:isbFalling() end),
        math.sqrt(dx * dx + dy * dy)))
end)

function A:stop()
    cleanup(self)
    ISBaseTimedAction.stop(self)
end

-- removed from the queue before it started (waitToStart already froze the player)
function A:forceCancel()
    cleanup(self)
end

function A:perform()
    cleanup(self)
    ISBaseTimedAction.perform(self)
end

function A:new(character, ledge)
    local o = ISBaseTimedAction.new(self, character)
    o.ledge = ledge
    o.path = KJLC.PATHS and KJLC.PATHS[ledge.anim]
    o.maxTime = -1
    o.stopOnWalk = false
    o.stopOnRun = false
    o.stopOnAim = false
    o.useProgressBar = false
    o.speed = A.BASE_SPEED * (A.CLIP_SPEED[ledge.anim] or 1.0) * math.max(0.5, math.min(2.0, tonumber(KJLC.cfg.speed) or 1.0))
    o.lateral = ledge.lateral      -- sideways position on the wall, chosen (and height-checked) by findLedge
    -- path top height in floors above 1 (the clip's own extra height, for sloped tops)
    if o.path then o.zTop = o.path.z[#o.path.z] - 1 end
    if o.zTop and o.zTop <= 0.001 then o.zTop = nil end
    -- Start where the player is, not where the clip was built (see A:shifted): the climb clip opens
    -- 0.64 tile out and a run into the wall stops closer than that, so placing the body at the clip's
    -- first frame was a visible hop backwards. The shift ends at the clip's own take-off when it has
    -- one, otherwise where the root path reaches the obstacle line (a = 0). Not for the ledge-off,
    -- whose distance is measured from the far side of the edge.
    if o.path and ledge.dist and o.path.a[1] and ledge.kind ~= "off" then
        local n, endPct = #o.path.a, o.path.takeoff
        if not endPct then
            for i = 1, n do
                if o.path.a[i] <= 0 then endPct = (i - 1) / math.max(1, n - 1) break end
            end
        end
        local shift = ledge.dist - o.path.a[1]
        o.fadeEnd = endPct                 -- the sideways ease (A:sideways) ends there too
        if endPct and endPct > 0.01 and math.abs(shift) > 0.005 then
            o.takeoff, o.startShift = endPct, shift
        end
    end
    o.phase = "wait"
    return o
end
