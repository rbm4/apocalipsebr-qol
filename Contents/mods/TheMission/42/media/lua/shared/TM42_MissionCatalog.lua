-- TheMission - persistent mission catalog shared by SP and the dedicated server.
require "TM42_Config"
require "TM42_Wallet"

TM42 = TM42 or {}
TM42.MissionCatalog = TM42.MissionCatalog or {}

local Catalog = TM42.MissionCatalog
Catalog.VERSION = 3
Catalog.MAX_MISSIONS = 500
Catalog.MAX_REWARDS = 12

local VALID_TYPES = {
    kill = true,
    walk = true,
    gather = true,
    survive = true,
    refill = true,
    reach = true
}

local function copyValue(value)
    if type(value) ~= "table" then
        return value
    end

    local out = {}
    for key, nested in pairs(value) do
        out[key] = copyValue(nested)
    end
    return out
end

local function trim(value)
    local text = tostring(value or "")
    return text:match("^%s*(.-)%s*$") or ""
end

local function boundedText(value, maxLength)
    local text = trim(value)
    if #text > maxLength then
        text = text:sub(1, maxLength)
    end
    return text
end

local function positiveNumber(value, maxValue)
    value = tonumber(value)
    if not value or value ~= value or value <= 0 or value > maxValue then
        return nil
    end
    return value
end

local function nonNegativeNumber(value, maxValue)
    value = tonumber(value)
    if not value or value ~= value or value < 0 or value > maxValue then
        return nil
    end
    return value
end

local function getStore()
    if not ModData or not ModData.getOrCreate then
        return nil
    end

    local store = ModData.getOrCreate(TM42.MissionCatalogKey)
    store.version = Catalog.VERSION
    store.revision = math.max(0, math.floor(tonumber(store.revision) or 0))
    store.nextId = math.max(1, math.floor(tonumber(store.nextId) or 1))
    store.missions = type(store.missions) == "table" and store.missions or {}
    store.disabled = type(store.disabled) == "table" and store.disabled or {}
    store.shop = type(store.shop) == "table" and store.shop or {}
    store.shopCustom = store.shopCustom == true
    return store
end

-- Reattaches the table to GlobalModData after a write. This is harmless for an
-- existing table and makes the ownership explicit after Lua reloads/hosted
-- session transitions in B42.20.x.
local function persistStoreReference(store)
    if store and ModData and ModData.add then
        ModData.add(TM42.MissionCatalogKey, store)
    end
end

local function copyMissionData(mission)
    if type(mission) ~= "table" then
        return nil
    end

    return {
        id = mission.id,
        enabled = mission.enabled ~= false,
        adminOnly = mission.adminOnly == true,
        type = mission.type,
        letter = mission.letter,
        title = mission.title,
        summary = mission.summary or mission.shortDescription or mission.description,
        description = mission.description,
        targetCount = mission.targetCount,
        targetKills = mission.targetKills,
        targetDistance = mission.targetDistance,
        targetX = mission.targetX,
        targetY = mission.targetY,
        targetZ = mission.targetZ,
        targetRadius = mission.targetRadius,
        ambushCount = mission.ambushCount,
        ambushDelay = mission.ambushDelay,
        ambushRadius = mission.ambushRadius,
        ambushFailRadius = mission.ambushFailRadius,
        ambushOutfit = mission.ambushOutfit,
        requiredItem = mission.requiredItem,
        consumeRequiredItems = mission.consumeRequiredItems == true,
        exactItem = mission.exactItem == true,
        sortOrder = mission.sortOrder,
        prerequisiteMissionID = mission.prerequisiteMissionID,
        sequenceID = mission.sequenceID,
        sequenceTier = mission.sequenceTier,
        sequenceStep = mission.sequenceStep,
        trailKind = mission.trailKind,
        story = mission.story,
        storyImage = mission.storyImage,
        rewards = copyValue(mission.rewards or {}),
        coins = math.max(0, math.floor(tonumber(mission.coins) or 0)),
        xpPerk = TM42.sanitizeXpPerkId(mission.xpPerk),
        xpAmount = TM42.sanitizeXpAmount(mission.xpAmount),
        rewardMode = TM42.isValidRewardMode(mission.rewardMode) and mission.rewardMode or nil,
        repeatable = mission.isOneTime == false or mission.repeatable == true,
        sandboxOption = mission.sandboxOption,
        adminEdited = mission.adminEdited == true
    }
end

local function snapshotFromStore(store)
    store = type(store) == "table" and store or {}

    local snapshot = {
        version = Catalog.VERSION,
        revision = math.max(0, math.floor(tonumber(store.revision) or 0)),
        missions = {},
        disabled = {},
        shop = {}
    }

    -- Sem loja salva pelo admin, vale o catalogo padrao do mod.
    local shopSource = store.shopCustom and store.shop or (TM42.DefaultShopItems or {})
    for _, shopItem in ipairs(type(shopSource) == "table" and shopSource or {}) do
        if type(shopItem) == "table" and shopItem.type then
            snapshot.shop[#snapshot.shop + 1] = {
                id = tostring(shopItem.id),
                type = tostring(shopItem.type),
                count = math.max(1, math.floor(tonumber(shopItem.count) or 1)),
                price = math.max(0, math.floor(tonumber(shopItem.price) or 0))
            }
        end
    end

    for _, mission in ipairs(type(store.missions) == "table" and store.missions or {}) do
        local copied = copyMissionData(mission)
        if copied and copied.id then
            snapshot.missions[#snapshot.missions + 1] = copied
        end
    end

    for missionID, disabled in pairs(type(store.disabled) == "table" and store.disabled or {}) do
        if disabled == true then
            snapshot.disabled[tostring(missionID)] = true
        end
    end

    return snapshot
end

function Catalog.getPersistentSnapshot()
    return snapshotFromStore(getStore())
end

function Catalog.loadPersistent()
    local snapshot = Catalog.getPersistentSnapshot()
    if not TM42.applyRuntimeMissionCatalog(snapshot, true) then
        error("TM42: unable to restore mission catalog: " .. tostring(TM42.getRegistryError()))
    end
    if TM42.applyShopSnapshot then TM42.applyShopSnapshot(snapshot.shop) end
    return snapshot
end

function Catalog.applySnapshot(snapshot, force)
    snapshot = type(snapshot) == "table" and snapshot or {}
    local currentRevision = tonumber(TM42.RuntimeCatalogRevision) or 0
    local incomingRevision = math.max(0, math.floor(tonumber(snapshot.revision) or 0))

    if force ~= true and incomingRevision < currentRevision then
        return false
    end

    local applied = TM42.applyRuntimeMissionCatalog(snapshot, true) == true
    if applied and TM42.applyShopSnapshot then TM42.applyShopSnapshot(snapshot.shop) end
    return applied
end

function Catalog.getEditableDefinition(mission)
    local copied = copyMissionData(mission)
    if not copied then
        return nil
    end

    copied.rawTitle = mission.title
    copied.rawSummary = mission.summary
    copied.rawDescription = mission.description
    copied.title = TM42.resolveTextValue(mission.title, tostring(mission.id or ""))
    copied.summary = TM42.resolveTextValue(mission.summary, TM42.getMissionDescription(mission))
    copied.description = TM42.getMissionDescription(mission)
    copied.rawStory = mission.story
    copied.storyText = TM42.getMissionStory(mission)
    copied.rewardSpec = Catalog.formatRewardSpec(mission.rewards)
    return copied
end

function Catalog.formatRewardSpec(rewards)
    local parts = {}

    for _, reward in ipairs(type(rewards) == "table" and rewards or {}) do
        local count = math.max(1, math.floor(tonumber(reward.count) or 1))
        if reward.pool then
            parts[#parts + 1] = "pool:" .. tostring(reward.pool) .. " x" .. tostring(count)
        elseif reward.type then
            parts[#parts + 1] = tostring(reward.type) .. " x" .. tostring(count)
        end
    end

    return table.concat(parts, "; ")
end

function Catalog.parseRewardSpec(value)
    local rewards = {}
    local text = tostring(value or "")

    for token in text:gmatch("[^;\r\n]+") do
        token = trim(token)
        if token ~= "" then
            local identifier, countText = token:match("^(.-)%s+[xX](%d+)%s*$")
            if not identifier then
                identifier, countText = token:match("^(.-)%s*%*%s*(%d+)%s*$")
            end

            identifier = trim(identifier or token)
            local count = math.max(1, math.floor(tonumber(countText) or 1))
            local lowered = string.lower(identifier)

            if lowered:sub(1, 5) == "pool:" then
                rewards[#rewards + 1] = {
                    pool = trim(identifier:sub(6)),
                    count = count
                }
            else
                rewards[#rewards + 1] = {
                    type = identifier,
                    count = count
                }
            end
        end
    end

    return rewards
end

local function sanitizeRewards(sourceRewards)
    if type(sourceRewards) ~= "table" then
        return nil, "reward_required"
    end

    local rewards = {}
    for _, sourceReward in ipairs(sourceRewards) do
        if #rewards >= Catalog.MAX_REWARDS then
            return nil, "too_many_rewards"
        end

        if type(sourceReward) == "table" then
            local count = math.floor(tonumber(sourceReward.count) or 1)
            if count < 1 or count > 1000 then
                return nil, "invalid_reward_count"
            end

            local poolId = boundedText(sourceReward.pool, 100)
            local itemType = boundedText(sourceReward.type, 200)

            if poolId ~= "" then
                if not TM42.getRewardPool(poolId) then
                    return nil, "invalid_reward_pool"
                end
                rewards[#rewards + 1] = { pool = poolId, count = count }
            elseif itemType ~= "" then
                if not TM42.isValidItemType(itemType) then
                    return nil, "invalid_reward_item"
                end
                rewards[#rewards + 1] = { type = itemType, count = count }
            else
                return nil, "invalid_reward"
            end
        end
    end

    if #rewards == 0 then
        return nil, "reward_required"
    end

    return rewards, nil
end

local function nextSortOrder()
    local highest = 0
    for _, mission in ipairs(TM42.Missions or {}) do
        highest = math.max(highest, tonumber(mission.sortOrder) or 0)
    end
    return math.floor(highest + 10)
end

local function generateMissionId(store, missionType)
    local prefix = "admin_" .. tostring(missionType or "mission") .. "_"

    while true do
        local candidate = prefix .. tostring(store.nextId)
        store.nextId = store.nextId + 1
        if not TM42.getMissionById(candidate) then
            return candidate
        end
    end
end

function Catalog.sanitizeMission(source, existingMission, generatedId)
    if type(source) ~= "table" then
        return nil, "invalid_payload"
    end

    local missionType = boundedText(source.type, 24)
    if not VALID_TYPES[missionType] then
        return nil, "invalid_type"
    end

    local title = boundedText(source.title, 100)
    local description = boundedText(source.description, 1600)
    local summary = boundedText(source.summary, 240)
    if title == "" then
        return nil, "title_required"
    end
    if description == "" then
        return nil, "description_required"
    end
    if summary == "" then
        summary = description
    end

    local coins = math.max(0, math.min(1000000, TM42.toWholeNumber(source.coins, 0)))
    local xpAmount = TM42.sanitizeXpAmount(source.xpAmount)
    local xpPerk = TM42.sanitizeXpPerkId(source.xpPerk)
    if xpAmount > 0 and (not xpPerk or not TM42.isValidPerkId(xpPerk)) then
        return nil, "invalid_xp_perk"
    end
    if xpAmount <= 0 then
        xpPerk = nil
    end
    local rewardMode = TM42.isValidRewardMode(source.rewardMode) and source.rewardMode or nil
    local rewards, rewardError = sanitizeRewards(source.rewards)
    if not rewards then
        if rewardError == "reward_required" and (coins > 0 or xpAmount > 0) then
            rewards = {}
        else
            return nil, rewardError
        end
    end

    local mission = {
        id = generatedId or (existingMission and existingMission.id),
        enabled = true,
        adminOnly = source.adminOnly == true,
        type = missionType,
        letter = boundedText(source.letter, 1),
        title = title,
        summary = summary,
        description = description,
        story = (boundedText(source.story, 1600) ~= "") and boundedText(source.story, 1600) or nil,
        storyImage = (boundedText(source.storyImage, 160) ~= "") and boundedText(source.storyImage, 160) or nil,
        sortOrder = math.floor(tonumber(source.sortOrder) or (existingMission and existingMission.sortOrder) or nextSortOrder()),
        rewards = rewards,
        coins = coins,
        xpPerk = xpPerk,
        xpAmount = xpAmount,
        rewardMode = rewardMode,
        repeatable = source.repeatable == true,
        consumeRequiredItems = source.consumeRequiredItems == true,
        sandboxOption = existingMission and existingMission.sandboxOption or nil,
        adminEdited = true
    }

    if mission.letter == "" then
        local typeData = TM42.getMissionTypeData(missionType)
        mission.letter = typeData.fallbackLetter or "M"
    else
        mission.letter = string.upper(mission.letter)
    end

    local sequenceID = boundedText(source.sequenceID, 60)
    if sequenceID ~= "" then
        mission.sequenceID = sequenceID
        local tier = math.floor(tonumber(source.sequenceTier) or 0)
        if tier >= 1 and tier <= 9 then
            mission.sequenceTier = tier
            local step = math.floor(tonumber(source.sequenceStep) or 0)
            if step >= 1 and step <= 9 then
                mission.sequenceStep = step
            end
        end
        -- Tipo da trilha: "profession" ou temporada (vazio). Se a sequencia ja tem outras missoes,
        -- o tipo delas manda (nao se mistura temporada com profissao na mesma trilha).
        local kind = nil
        if source.trailKind == "profession" or source.trailKind == "story" or source.trailKind == "weekly" then
            kind = source.trailKind
        end
        local hasOthers = false
        for _, other in ipairs(TM42.Missions or {}) do
            if other.sequenceID == sequenceID and other.id ~= mission.id then
                hasOthers = true
                break
            end
        end
        if hasOthers then
            if TM42.isProfessionSequence(sequenceID) then
                kind = "profession"
            elseif TM42.isStorySequence(sequenceID) then
                kind = "story"
            elseif TM42.isWeeklySequence(sequenceID) then
                kind = "weekly"
            else
                kind = nil
            end
        end
        mission.trailKind = kind
    end

    local prerequisiteMissionID = boundedText(source.prerequisiteMissionID, 160)
    if prerequisiteMissionID ~= "" then
        if prerequisiteMissionID == mission.id or not TM42.getMissionById(prerequisiteMissionID) then
            return nil, "invalid_prerequisite"
        end
        mission.prerequisiteMissionID = prerequisiteMissionID
        local visited = { [mission.id] = true }
        local prerequisite = TM42.getMissionById(prerequisiteMissionID)
        while prerequisite do
            if visited[prerequisite.id] then return nil, "invalid_prerequisite" end
            visited[prerequisite.id] = true
            prerequisite = TM42.getMissionById(TM42.getMissionPrerequisiteId(prerequisite))
        end
    end

    if missionType == "reach" then
        local gx = tonumber(source.targetX)
        local gy = tonumber(source.targetY)
        if not gx or not gy or gx ~= gx or gy ~= gy or math.abs(gx) > 100000 or math.abs(gy) > 100000 then
            return nil, "invalid_target"
        end
        mission.targetX = math.floor(gx)
        mission.targetY = math.floor(gy)
        mission.targetZ = math.max(0, math.min(7, math.floor(tonumber(source.targetZ) or 0)))
        mission.targetRadius = TM42.clampGotoRadius(source.targetRadius)
        mission.targetCount = 1
        TM42.sanitizeAmbushFields(source, mission)
    elseif missionType == "refill" then
        mission.targetKills = positiveNumber(source.targetKills, 100000000)
        mission.targetDistance = nonNegativeNumber(source.targetDistance, 100000000)
        if not mission.targetKills or mission.targetDistance == nil then
            return nil, "invalid_target"
        end
        mission.targetCount = mission.targetKills
        mission.repeatable = source.repeatable ~= false
    else
        mission.targetCount = positiveNumber(source.targetCount, 100000000)
        if not mission.targetCount then
            return nil, "invalid_target"
        end
    end

    if missionType == "gather" then
        mission.requiredItem = boundedText(source.requiredItem, 200)
        mission.exactItem = source.exactItem == true
        if mission.requiredItem == "" or not TM42.isValidItemType(mission.requiredItem) then
            return nil, "invalid_required_item"
        end
    end

    return mission, nil
end

local function replaceStoredMission(store, mission)
    local replaced = false
    local missions = {}

    for _, storedMission in ipairs(store.missions) do
        if storedMission and storedMission.id == mission.id then
            if not replaced then
                missions[#missions + 1] = copyMissionData(mission)
                replaced = true
            end
        else
            missions[#missions + 1] = storedMission
        end
    end

    if not replaced then
        missions[#missions + 1] = copyMissionData(mission)
    end

    store.missions = missions
end

local function commitStore(store)
    store.revision = math.max(0, math.floor(tonumber(store.revision) or 0)) + 1
    store.updatedAt = TM42.getRealWorldTimestamp()
    local snapshot = snapshotFromStore(store)
    local previous = TM42.getRuntimeMissionCatalog()
    if not TM42.applyRuntimeMissionCatalog(snapshot, true) then
        TM42.applyRuntimeMissionCatalog(previous, true)
        return nil
    end
    if TM42.applyShopSnapshot then TM42.applyShopSnapshot(snapshot.shop) end
    local persisted, err = pcall(persistStoreReference, store)
    if not persisted then
        TM42.applyRuntimeMissionCatalog(previous, true)
        print("TM42: failed to persist mission catalog: " .. tostring(err))
        return nil
    end
    return snapshot
end

function Catalog.saveMission(source, originalMissionId)
    local store = copyValue(getStore())
    if not store then
        return false, "storage_unavailable"
    end
    originalMissionId = boundedText(originalMissionId, 160)
    if #store.missions >= Catalog.MAX_MISSIONS and originalMissionId == "" then
        return false, "catalog_full"
    end
    local existingMission = originalMissionId ~= "" and TM42.getMissionById(originalMissionId) or nil
    if originalMissionId ~= "" and not existingMission then
        return false, "mission_not_found"
    end

    local generatedId = existingMission and existingMission.id or generateMissionId(store, source and source.type)
    local mission, err = Catalog.sanitizeMission(source, existingMission, generatedId)
    if not mission then
        return false, err
    end

    replaceStoredMission(store, mission)
    store.disabled[mission.id] = nil
    local snapshot = commitStore(store)
    if not snapshot then return false, "storage_unavailable" end
    return true, mission.id, snapshot
end

function Catalog.deleteMission(missionId)
    missionId = boundedText(missionId, 160)
    if missionId == "" or not TM42.getMissionById(missionId) then
        return false, "mission_not_found"
    end

    local store = copyValue(getStore())
    if not store then
        return false, "storage_unavailable"
    end

    local kept = {}
    for _, storedMission in ipairs(store.missions) do
        if not storedMission or storedMission.id ~= missionId then
            kept[#kept + 1] = storedMission
        end
    end

    store.missions = kept
    store.disabled[missionId] = true
    local snapshot = commitStore(store)
    if not snapshot then return false, "storage_unavailable" end
    return true, missionId, snapshot
end

-- Loja: o admin envia a lista completa de itens (id, type, count, price).
function Catalog.saveShop(sourceItems)
    local items, err = TM42.sanitizeShopItems(sourceItems)
    if not items then
        return false, err
    end

    local store = copyValue(getStore())
    if not store then
        return false, "storage_unavailable"
    end

    store.shop = items
    store.shopCustom = true
    local snapshot = commitStore(store)
    if not snapshot then return false, "storage_unavailable" end
    return true, nil, snapshot
end
