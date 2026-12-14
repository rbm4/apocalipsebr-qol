-- Server-confirmed kills only. No file export or character-stat snapshots.
if not isServer() then return end
require "ZKC_Config"
require "ApocBR/BackendMessages"

ZKC_ServerHandler = ZKC_ServerHandler or {}
local Service = ZKC_ServerHandler
local MAX_COUNT = 2147483647
local SPEED_SPRINTER = 1 -- IsoZombie.SPEED_SPRINTER
local entries, unresolved = {}, {}
local entryCount, unresolvedCount = 0, 0
local nextCheck = 0
local lastWarning = -30000
local silentHillName

local function warn(reason)
    local now = getTimestampMs()
    if now - lastWarning >= 30000 then
        print("[ZKC_Server] " .. reason)
        lastWarning = now
    end
end

local function connected(player)
    if not player or player:isDead() then return false end
    local id = player:getOnlineID()
    return id and id >= 0 and getPlayerByOnlineID(id) == player
end

local function contextFor(player)
    local ok, context = pcall(BackendMessages.context, player)
    if ok and context.status == "OK" then return context end
    return nil
end

local function killValue(zombie)
    local flags = zombie:getModData()
    if flags.ApocNemesisBoss == true then
        return 1 + ZKC_Config.nemesisBonus
    end

    local value = 1
    if zombie:getSpeedType() == SPEED_SPRINTER then
        value = value + ZKC_Config.sprinterBonus
    end

    if silentHillName == nil then
        local ok, outfits = pcall(require, "SHM_MonsterOutfits")
        silentHillName = ok and type(outfits) == "table" and type(outfits.name) == "function" and outfits.name or false
    end
    local monster = silentHillName and silentHillName(zombie)
    if monster then
        value = value + ZKC_Config.silentHillBonus
        if monster == "PyramidHead" then
            value = value + ZKC_Config.pyramidHeadBonus
        end
    end

    -- Regions mirrors consumed armor hits onto the server zombie.
    local hits = flags.Apocalipse_TSY_ToughnessHitCounter
    local maxHits = flags.Apocalipse_TSY_ToughnessMaxHits
    if type(hits) == "number" and hits > 0 and type(maxHits) == "number" and maxHits > 0 then
        value = value + math.floor(math.min(hits, maxHits, MAX_COUNT) / ZKC_Config.armorHitsPerPoint)
    end
    return value
end

local function add(context, count)
    local key = context.session .. ":" .. context.characterId
    local entry = entries[key]
    if not entry then
        if entryCount + unresolvedCount >= ZKC_Config.maxEntries then
            warn("capacity reached; new-life kills dropped")
            return
        end
        entry = { key = key, context = context, pending = 0,
            due = getTimestampMs() + ZKC_Config.flushIntervalMs }
        entries[key] = entry
        entryCount = entryCount + 1
    end
    if entry.pending > MAX_COUNT - count then
        warn("pending kill count limit reached; excess kills dropped")
        return
    end
    entry.pending = entry.pending + count
end

local function flush(entry)
    if entry.inFlight or entry.blocked then return end
    if not entry.batch then
        if entry.pending == 0 then return end
        entry.batch = { count = entry.pending }
        entry.pending = 0
    end
    local batch = entry.batch
    entry.inFlight = true
    local function completed(result)
        entry.inFlight = false
        entry.due = getTimestampMs() + ZKC_Config.retryIntervalMs
        if result.status == "OK" then
            entry.batch = nil
            entry.lastStatus = nil
            if entry.pending == 0 then
                entries[entry.key] = nil
                entryCount = entryCount - 1
            end
        else
            if result.status == "CONFLICT" or result.status == "SCHEMA_ERROR" or result.status == "INVALID_DATA" then
                entry.blocked = true
            end
            if entry.lastStatus ~= result.status then
                print("[ZKC_Server] publication " .. tostring(result.status) .. "; batch retained in memory")
                entry.lastStatus = result.status
            end
        end
    end
    local ok, failure = pcall(function()
        if batch.publication then
            batch.publication:retry(completed)
        else
            batch.publication = BackendMessages.publish("ZombieKillsRecorded.v1", entry.context,
                { count = batch.count }, completed)
        end
    end)
    if not ok then
        entry.inFlight = false
        entry.due = getTimestampMs() + ZKC_Config.retryIntervalMs
        warn("bridge unavailable; batch retained in memory: " .. tostring(failure))
    end
end

local function dropUnresolved(player)
    if unresolved[player] then
        unresolved[player] = nil
        unresolvedCount = unresolvedCount - 1
        warn("unbound player disconnected/died; unresolved kills dropped")
    end
end

local function resolvePending()
    for player, pending in pairs(unresolved) do
        if not connected(player) then
            dropUnresolved(player)
        else
            local context = contextFor(player)
            if context then
                unresolved[player] = nil
                unresolvedCount = unresolvedCount - 1
                add(context, pending)
            end
        end
    end
end

function Service.flushPending()
    resolvePending()
    for _, entry in pairs(entries) do flush(entry) end
end

local function onZombieDead(zombie)
    if not ZKC_Config.enabled or not zombie then return end
    local player = zombie:getAttackedBy()
    if not player or not instanceof(player, "IsoPlayer") or not connected(player) then return end
    local value = killValue(zombie)
    local pending = unresolved[player] or 0
    if pending > MAX_COUNT - value then
        warn("unbound kill count limit reached; excess kills dropped")
        value = 0
    end
    local context = contextFor(player)
    if context then
        if unresolved[player] then unresolved[player] = nil; unresolvedCount = unresolvedCount - 1 end
        add(context, pending + value)
    else
        if not unresolved[player] then
            if entryCount + unresolvedCount >= ZKC_Config.maxEntries then
                warn("capacity reached; unbound kills dropped")
                return
            end
            unresolvedCount = unresolvedCount + 1
        end
        unresolved[player] = pending + value
    end
end

-- Wall-clock cadence, including PauseEmpty; never use accelerated game-minute events.
Events.OnTickEvenPaused.Add(function()
    local now = getTimestampMs()
    if now < nextCheck then return end
    nextCheck = now + 1000
    resolvePending()
    for _, entry in pairs(entries) do
        if now >= entry.due then flush(entry) end
    end
end)
Events.OnZombieDead.Add(onZombieDead)
Events.OnPlayerDeath.Add(dropUnresolved)
Events.OnSave.Add(Service.flushPending)
return Service
