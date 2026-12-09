-- TheMission - helpers para escrever missoes de forma compacta.
-- As funcoes deste arquivo transformam definicoes simples em tabelas padronizadas para o registro principal.
TM42 = TM42 or {}

-- Mission authoring helpers.
-- Keep mission packs data-only and predictable. The registry in TM42_Config
-- still accepts the old raw table format, but new missions should use these
-- helpers so every mission follows the same structure.

local Authoring = {}
Authoring.VERSION = 1

Authoring.Types = {
    kill = true,
    walk = true,
    gather = true,
    survive = true,
    refill = true
}

-- Copia dados sem reutilizar a mesma tabela original.
local function copyReward(reward)
    if type(reward) ~= "table" then
        return reward
    end

    local out = {}
    for key, value in pairs(reward) do
        out[key] = value
    end
    return out
end

-- Copia dados sem reutilizar a mesma tabela original.
local function copyRewards(rewards)
    local out = {}
    if type(rewards) ~= "table" then
        return out
    end

    for _, reward in ipairs(rewards) do
        out[#out + 1] = copyReward(reward)
    end
    return out
end

-- Funcao auxiliar 'firstValue' usada pelo fluxo do TheMission.
local function firstValue(...)
    for index = 1, select("#", ...) do
        local value = select(index, ...)
        if value ~= nil then
            return value
        end
    end
    return nil
end

-- Monta uma estrutura usada posteriormente pelo sistema de missoes.
local function buildBase(missionType, data)
    data = data or {}

    local mission = {
        id = data.id,
        enabled = data.enabled ~= false,
        adminOnly = data.adminOnly == true,
        type = missionType,
        letter = data.letter,
        title = data.title,
        description = data.description,
        sortOrder = data.sortOrder,
        sequenceID = firstValue(data.sequenceID, data.sequenceId, data.sequence),
        sequenceTier = firstValue(data.sequenceTier, data.tier),
        sequenceStep = data.sequenceStep,
        trailKind = data.trailKind,
        story = data.story,
        storyImage = data.storyImage,
        sandboxOption = data.sandboxOption,
        prerequisiteMissionID = firstValue(
            data.prerequisiteMissionID,
            data.prerequisiteMissionId,
            data.requiredMissionID,
            data.after
        ),
        rewards = copyRewards(data.rewards),
        repeatable = data.repeatable == true
    }

    return mission
end

-- Funcao auxiliar 'rewardItem' usada pelo fluxo do TheMission.
function Authoring.rewardItem(itemType, count)
    return {
        type = itemType,
        count = math.max(1, tonumber(count) or 1)
    }
end

-- Funcao auxiliar 'rewardPool' usada pelo fluxo do TheMission.
function Authoring.rewardPool(poolId, count)
    return {
        pool = poolId,
        count = math.max(1, tonumber(count) or 1)
    }
end

-- Funcao auxiliar 'kill' usada pelo fluxo do TheMission.
function Authoring.kill(data)
    local mission = buildBase("kill", data)
    mission.targetCount = tonumber(firstValue(data.targetCount, data.kills, data.count)) or 0
    return mission
end

-- Funcao auxiliar 'walk' usada pelo fluxo do TheMission.
function Authoring.walk(data)
    local mission = buildBase("walk", data)
    mission.targetCount = tonumber(firstValue(data.targetCount, data.meters, data.distance)) or 0
    return mission
end

-- Funcao auxiliar 'gather' usada pelo fluxo do TheMission.
function Authoring.gather(data)
    local mission = buildBase("gather", data)
    mission.targetCount = tonumber(firstValue(data.targetCount, data.count)) or 0
    mission.requiredItem = firstValue(data.requiredItem, data.item, data.fullType)
    mission.consumeRequiredItems = data.consumeRequiredItems == true or data.consume == true
    mission.exactItem = data.exactItem == true or data.exact == true
    return mission
end

-- Funcao auxiliar 'survive' usada pelo fluxo do TheMission.
function Authoring.survive(data)
    local mission = buildBase("survive", data)
    mission.targetCount = tonumber(firstValue(data.targetCount, data.days)) or 0
    return mission
end

-- Funcao auxiliar 'refill' usada pelo fluxo do TheMission.
function Authoring.refill(data)
    local mission = buildBase("refill", data)
    mission.targetKills = tonumber(firstValue(data.targetKills, data.kills, data.targetCount)) or 0
    mission.targetDistance = tonumber(firstValue(data.targetDistance, data.meters, data.distance)) or 0
    mission.repeatable = data.repeatable ~= false
    return mission
end

-- Funcao auxiliar reach usada pelo fluxo do TheMission.
function Authoring.reach(data)
    local mission = buildBase("reach", data)
    mission.targetX = tonumber(firstValue(data.targetX, data.x))
    mission.targetY = tonumber(firstValue(data.targetY, data.y))
    mission.targetZ = tonumber(firstValue(data.targetZ, data.z)) or 0
    mission.targetRadius = tonumber(firstValue(data.targetRadius, data.radius))
    mission.targetCount = 1
    mission.ambushCount = tonumber(data.ambushCount)
    mission.ambushDelay = tonumber(data.ambushDelay)
    mission.ambushRadius = tonumber(data.ambushRadius)
    mission.ambushFailRadius = tonumber(data.ambushFailRadius)
    mission.ambushOutfit = data.ambushOutfit
    return mission
end

-- Funcao auxiliar 'chain' usada pelo fluxo do TheMission.
function Authoring.chain(missions)
    if type(missions) ~= "table" then
        return {}
    end

    for index = 2, #missions do
        local mission = missions[index]
        local previousMission = missions[index - 1]
        if type(mission) == "table" and type(previousMission) == "table" then
            if not mission.prerequisiteMissionID or mission.prerequisiteMissionID == "" then
                mission.prerequisiteMissionID = previousMission.id
            end
        end
    end

    return missions
end

-- Funcao auxiliar 'group' usada pelo fluxo do TheMission.
function Authoring.group(id, missions)
    return {
        id = id,
        missions = missions or {}
    }
end

-- Funcao auxiliar 'flatten' usada pelo fluxo do TheMission.
function Authoring.flatten(groups)
    local out = {}
    if type(groups) ~= "table" then
        return out
    end

    for _, group in ipairs(groups) do
        local list = group
        if type(group) == "table" and type(group.missions) == "table" then
            list = group.missions
        end

        if type(list) == "table" then
            for _, mission in ipairs(list) do
                out[#out + 1] = mission
            end
        end
    end

    return out
end

-- Funcao auxiliar 'defineCustomMissions' usada pelo fluxo do TheMission.
function Authoring.defineCustomMissions(groups)
    TM42.CustomMissionDefs = Authoring.flatten(groups)
    return TM42.CustomMissionDefs
end

TM42.MissionAuthoring = Authoring
