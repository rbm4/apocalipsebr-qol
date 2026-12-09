-- TheMission - autoridade do servidor para salvar, validar e concluir missoes em MP.
-- Recebe comandos do cliente, sanitiza estado e devolve sincronizacao para o jogador.
require "TM42_Config"
require "TM42_RewardDelivery"
require "TM42_MissionItems"
require "TM42_Market"
require "TM42_MissionCatalog"
require "TM42_Wallet"
require "TM42_Global"
require "TM42_FactionMissions"
require "TM42_API"

local missionCatalogLoaded = false

local function ensureMissionCatalogLoaded(forceReload)
    if missionCatalogLoaded and forceReload ~= true then
        return true
    end

    local ok, snapshot = pcall(TM42.MissionCatalog.loadPersistent)
    if not ok then
        print("TM42: failed to load admin mission catalog: " .. tostring(snapshot))
        return false
    end

    missionCatalogLoaded = true
    return true
end

-- GlobalModData is loaded from global_mod_data.bin immediately before this
-- event. Loading the catalog here prevents an earlier empty runtime snapshot
-- from surviving a dedicated-server restart or a hosted-session Lua reload.
local function onInitGlobalModData()
    missionCatalogLoaded = false
    if ensureMissionCatalogLoaded(true) then
        local snapshot = TM42.MissionCatalog.getPersistentSnapshot()
        print(
            "TM42: mission catalog restored (revision="
                .. tostring(snapshot.revision or 0)
                .. ", missions="
                .. tostring(#(snapshot.missions or {}))
                .. ")"
        )
    end
end

local function isMissionAdmin(player)
    return TM42.isMissionAdmin(player)
end

local function sendMissionCatalog(player)
    local snapshot = TM42.MissionCatalog.getPersistentSnapshot()
    sendServerCommand(player, TM42.Module, "MissionCatalogSync", { catalog = snapshot })
end

local function broadcastMissionCatalog(snapshot)
    sendServerCommand(TM42.Module, "MissionCatalogSync", { catalog = snapshot })
end

local function sendMissionCatalogResult(player, ok, reason, missionID, snapshot)
    sendServerCommand(player, TM42.Module, "MissionCatalogResult", {
        ok = ok == true,
        reason = reason,
        missionID = missionID,
        catalog = snapshot
    })
end

if isClient() then
    return
end

local WalletRewards = require "TM42_WalletRewards"

-- Garante que o estado necessario exista antes de continuar o fluxo.
local function ensureMissionSystemReady(forceRebuild)
    if not TM42 or not TM42.ensureRegistryReady or not TM42.rebuildMissionRegistry then
        return false
    end

    return forceRebuild and TM42.rebuildMissionRegistry(true) or TM42.ensureRegistryReady()
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
local function getGlobalHistory()
    return ModData.getOrCreate(TM42.GlobalHistoryKey)
end

-- Copia dados sem reutilizar a mesma tabela original.
local function copyCompletedHistory(source)
    local completed = {}
    if type(source) ~= "table" then
        return completed
    end

    for missionID, value in pairs(source) do
        if value == true then
            completed[missionID] = true
        end
    end

    return completed
end

-- Copia dados sem reutilizar a mesma tabela original.
local function copyMissionState(source)
    local state = {}
    if type(source) ~= "table" then
        return state
    end

    for _, snapshot in ipairs(source) do
        if type(snapshot) == "table" and snapshot.missionID then
            local mission = TM42.getMissionById(snapshot.missionID)
            local legacyKills = mission and mission.type == "refill" and snapshot.killProgress or snapshot.progress
            state[#state + 1] = {
                missionID = tostring(snapshot.missionID),
                progress = math.max(0, tonumber(snapshot.progress) or 0),
                startKills = tonumber(snapshot.startKills),
                startHours = tonumber(snapshot.startHours),
                lastX = tonumber(snapshot.lastX),
                lastY = tonumber(snapshot.lastY),
                eventKills = math.max(0, tonumber(snapshot.eventKills) or tonumber(legacyKills) or 0),
                killProgress = math.max(0, tonumber(snapshot.killProgress) or 0),
                distanceProgress = math.max(0, tonumber(snapshot.distanceProgress or snapshot.progress) or 0),
                acceptedAt = tonumber(snapshot.acceptedAt) or TM42.getRealWorldTimestamp()
            }
        end
    end

    return state
end

-- Copia dados sem reutilizar a mesma tabela original.
local function copyRewardClaims(source)
    local claims = {}
    if type(source) ~= "table" then
        return claims
    end

    for missionID, claim in pairs(source) do
        if type(claim) == "table" and type(claim.rewards) == "table" then
            local rewards = {}
            local delivered = {}
            for index, reward in ipairs(claim.rewards) do
                if type(reward) == "table" and reward.type then
                    rewards[#rewards + 1] = {
                        type = tostring(reward.type),
                        count = math.max(1, math.floor(tonumber(reward.count) or 1))
                    }
                    delivered[#rewards] = math.max(0, math.floor(tonumber(claim.delivered and claim.delivered[index]) or 0))
                end
            end
            if #rewards > 0 or claim.payCoins == true then
                claims[tostring(missionID)] = {
                    rewards = rewards,
                    delivered = delivered,
                    requiredItemsConsumed = claim.requiredItemsConsumed == true,
                    payCoins = claim.payCoins == true,
                    payXp = claim.payXp == true,
                    payment = claim.payment
                }
            end
        end
    end

    return claims
end

-- Remove ou limpa estado temporario/permanente ligado as missoes.
local function resetHistoryRecord(record, resetAt)
    record.completed = TM42.keepPermanentCompleted(record.completed)
    record.resetAt = tonumber(resetAt) or TM42.getRealWorldTimestamp()
    return record
end

-- Normaliza ou formata valores para manter dados e texto dentro do padrao esperado.
local function normalizeHistoryRecord(entry)
    local now = TM42.getRealWorldTimestamp()

    if type(entry) ~= "table" then
        return {
            completed = {},
            resetAt = now,
            cooldowns = {},
            state = {},
            claims = {},
            wallet = 0
        }
    end

    if type(entry.completed) == "table" or entry.resetAt ~= nil or type(entry.state) == "table" then
        return {
            completed = copyCompletedHistory(entry.completed),
            resetAt = tonumber(entry.resetAt) or now,
            cooldowns = TM42.copyRefillCooldowns(entry.cooldowns),
            state = copyMissionState(entry.state),
            claims = copyRewardClaims(entry.claims),
            discoveries = TM42.copyDiscoveries(entry.discoveries),
            walletRewardRounds = entry.walletRewardRounds,
            wallet = math.max(0, math.floor(tonumber(entry.wallet) or 0)),
            syncRevision = math.max(0, tonumber(entry.syncRevision) or 0),
            name = type(entry.name) == "string" and entry.name ~= "" and string.sub(entry.name, 1, 64) or nil,
            lastSeen = tonumber(entry.lastSeen)
        }
    end

    return {
        completed = copyCompletedHistory(entry),
        resetAt = now,
        cooldowns = {},
        state = {},
        claims = {},
        wallet = 0
    }
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
local function getHistoryRecord(globalHistory, player)
    local historyKey, historyEntry = TM42.resolveHistoryKey(globalHistory, player)
    local record = normalizeHistoryRecord(historyEntry)
    -- Legacy saves may only have character modData. Migrate once before the
    -- server record becomes the authority; an existing empty record stays empty.
    if historyEntry == nil then
        local legacyData = TM42.getModData(player)
        record.completed = copyCompletedHistory(TM42.ensureCompletedTable(legacyData))
        record.state = copyMissionState(TM42.exportMissionState(player, legacyData))
        record.cooldowns = TM42.copyRefillCooldowns(TM42.ensureRefillCooldowns(legacyData))
        record.resetAt = TM42.getCompletedResetAt(legacyData) or record.resetAt
    end
    local now = TM42.getRealWorldTimestamp()

    if TM42.shouldResetCompletedMissions(record.resetAt, now) then
        resetHistoryRecord(record, now)
    end

    -- Nome e ultimo login ficam no historico para a aba "Carteiras" do admin
    -- listar tambem quem esta offline.
    local username = player and player.getUsername and player:getUsername() or nil
    if type(username) == "string" and username ~= "" then
        record.name = string.sub(username, 1, 64)
        record.lastSeen = now
    end

    globalHistory[historyKey] = record
    return historyKey, record
end

-- Remove ou limpa estado temporario/permanente ligado as missoes.
local function removeMissionFromState(state, missionID)
    local filtered = {}
    if type(state) ~= "table" or not missionID then
        return filtered
    end

    for _, snapshot in ipairs(state) do
        if type(snapshot) == "table" and snapshot.missionID and snapshot.missionID ~= missionID then
            filtered[#filtered + 1] = {
                missionID = tostring(snapshot.missionID),
                progress = math.max(0, tonumber(snapshot.progress) or 0),
                startKills = tonumber(snapshot.startKills),
                startHours = tonumber(snapshot.startHours),
                lastX = tonumber(snapshot.lastX),
                lastY = tonumber(snapshot.lastY),
                eventKills = math.max(0, tonumber(snapshot.eventKills) or 0),
                killProgress = math.max(0, tonumber(snapshot.killProgress) or 0),
                distanceProgress = math.max(0, tonumber(snapshot.distanceProgress or snapshot.progress) or 0),
                acceptedAt = tonumber(snapshot.acceptedAt) or TM42.getRealWorldTimestamp()
            }
        end
    end

    return filtered
end

-- Normaliza ou formata valores para manter dados e texto dentro do padrao esperado.
local function clampProgressToTarget(value, target)
    local progress = math.max(0, tonumber(value) or 0)
    local maxProgress = tonumber(target) or 0
    if maxProgress > 0 then
        return math.min(progress, maxProgress)
    end

    return progress
end

-- Localiza o snapshot de uma missao no estado persistido pelo servidor.
local function findMissionStateSnapshot(state, missionID)
    if type(state) ~= "table" or not missionID then
        return nil
    end

    for _, snapshot in ipairs(state) do
        if type(snapshot) == "table" and tostring(snapshot.missionID) == tostring(missionID) then
            return snapshot
        end
    end

    return nil
end

-- Mantem progresso confirmado pelo servidor mesmo quando o snapshot do cliente chega atrasado.
local function getTrackedMissionProgress(trustedState, mission, field)
    local snapshot = mission and findMissionStateSnapshot(trustedState, mission.id) or nil
    if not snapshot then
        return 0
    end

    local target = mission.targetCount
    if field == "killProgress" then
        target = mission.targetKills or mission.targetCount
    elseif field == "distanceProgress" then
        target = mission.targetDistance
    end

    return clampProgressToTarget(snapshot[field or "progress"], target)
end

-- Normaliza ou formata valores para manter dados e texto dentro do padrao esperado.
local function sanitizeMissionState(player, playerModData, source, trustedState)
    local state = {}
    if not player or not playerModData then
        return state
    end
    source = type(source) == "table" and source or {}

    local limit = TM42.getTotalSlotCount and TM42.getTotalSlotCount() or #(TM42.MissionSlotDefs or {})
    local seenMissions = {}
    -- A late/partial client save cannot abandon missions or introduce new ones.
    -- Active membership and kill baselines come from the server's restored state.
    for _, activeSnapshot in ipairs(TM42.exportMissionState(player, playerModData)) do
        if #state >= limit then
            break
        end

        local snapshot = findMissionStateSnapshot(source, activeSnapshot.missionID) or activeSnapshot
        local trustedSnapshot = findMissionStateSnapshot(trustedState, activeSnapshot.missionID)
        local mission = TM42.getMissionById(activeSnapshot.missionID)
        if mission and not seenMissions[mission.id] and TM42.isMissionActive(mission.id, playerModData) then
            seenMissions[mission.id] = true

            local acceptedAt = TM42.getMissionAcceptedAt(playerModData, mission) or tonumber(snapshot.acceptedAt) or TM42.getRealWorldTimestamp()
            local savedProgress = clampProgressToTarget(snapshot.progress, mission.targetCount)
            local progress = savedProgress
            local killProgress = clampProgressToTarget(snapshot.killProgress, mission.targetKills or mission.targetCount)
            local distanceProgress = clampProgressToTarget(snapshot.distanceProgress or snapshot.progress, mission.targetDistance)

            if mission.type == "kill" then
                local currentProgress = TM42.getMissionProgressValue(player, mission, playerModData)
                local trackedProgress = getTrackedMissionProgress(trustedState, mission, "progress")
                local authoritativeProgress = math.max(currentProgress, trackedProgress)
                progress = clampProgressToTarget(authoritativeProgress, mission.targetCount)
            elseif mission.type == "walk" then
                local trackedProgress = getTrackedMissionProgress(trustedState, mission, "progress")
                progress = clampProgressToTarget(math.max(savedProgress, trackedProgress), mission.targetCount)
            elseif mission.type == "survive" then
                local currentProgress = TM42.getMissionProgressValue(player, mission, playerModData)
                local trackedProgress = getTrackedMissionProgress(trustedState, mission, "progress")
                progress = clampProgressToTarget(math.max(currentProgress, trackedProgress), mission.targetCount)
            elseif mission.type == "reach" then
                -- Chegada e decidida so pelo servidor: ignora o progresso enviado pelo cliente.
                local currentProgress = TM42.getMissionProgressValue(player, mission, playerModData)
                local trackedProgress = getTrackedMissionProgress(trustedState, mission, "progress")
                if TM42.isAmbushMission(mission) then
                    -- Emboscada: so o servidor conclui (ao matar os zumbis); ignora o cliente.
                    currentProgress = 0
                end
                progress = clampProgressToTarget(math.max(currentProgress, trackedProgress), mission.targetCount)
            elseif mission.type == "refill" then
                local currentKills, _, currentDistance = TM42.getRefillMissionProgress(player, mission, playerModData)
                local trackedKills = getTrackedMissionProgress(trustedState, mission, "killProgress")
                local trackedDistance = getTrackedMissionProgress(trustedState, mission, "distanceProgress")
                killProgress = math.max(currentKills, trackedKills)
                distanceProgress = math.max(distanceProgress, currentDistance, trackedDistance)
                progress = distanceProgress
            end

            state[#state + 1] = {
                missionID = mission.id,
                startKills = trustedSnapshot and tonumber(trustedSnapshot.startKills) or activeSnapshot.startKills,
                startHours = trustedSnapshot and tonumber(trustedSnapshot.startHours) or activeSnapshot.startHours,
                lastX = activeSnapshot.lastX,
                lastY = activeSnapshot.lastY,
                eventKills = trustedSnapshot and (tonumber(trustedSnapshot.eventKills) or 0) or 0,
                progress = progress,
                killProgress = killProgress,
                distanceProgress = distanceProgress,
                acceptedAt = acceptedAt
            }
        end
    end

    return state
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
local function getRewardDropSquare(player)
    if not player then
        return nil
    end

    local square = player.getCurrentSquare and player:getCurrentSquare() or nil
    if not square and player.getSquare then
        square = player:getSquare()
    end

    if not square and getCell and player.getX and player.getY then
        square = getCell():getGridSquare(math.floor(player:getX()), math.floor(player:getY()), math.floor(player:getZ() or 0))
    end

    return square
end

-- Adiciona uma entrada ao estado, lista, UI ou inventario relacionado a missao.
local function addUniqueDropSquare(squares, seen, square)
    if not square or not square.getX or not square.getY or not square.getZ then
        return
    end

    local key = tostring(square:getX()) .. "," .. tostring(square:getY()) .. "," .. tostring(square:getZ())
    if seen[key] then
        return
    end

    seen[key] = true
    squares[#squares + 1] = square
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
local function getRewardDropSquares(player)
    local squares = {}
    local seen = {}
    local baseSquare = getRewardDropSquare(player)
    addUniqueDropSquare(squares, seen, baseSquare)

    if not baseSquare or not getCell then
        return squares
    end

    local baseX = baseSquare:getX()
    local baseY = baseSquare:getY()
    local baseZ = baseSquare:getZ()
    for radius = 1, 2 do
        for dx = -radius, radius do
            for dy = -radius, radius do
                if math.abs(dx) == radius or math.abs(dy) == radius then
                    addUniqueDropSquare(squares, seen, getCell():getGridSquare(baseX + dx, baseY + dy, baseZ))
                end
            end
        end
    end

    return squares
end

-- Sincroniza, salva, aplica ou restaura estado entre cliente, servidor e modData.
local function transmitDroppedWorldItem(worldItem)
    if not worldItem then
        return
    end

    if worldItem.getWorldItem and worldItem:getWorldItem() and worldItem:getWorldItem().transmitCompleteItemToClients then
        worldItem:getWorldItem():transmitCompleteItemToClients()
        return
    end

    if worldItem.transmitCompleteItemToClients then
        worldItem:transmitCompleteItemToClients()
    end
end

-- Funcao auxiliar 'tryDropItemOnSquare' usada pelo fluxo do TheMission.
local function tryDropItemOnSquare(square, itemType)
    if not square or not itemType then
        return nil
    end

    local offsetX = ZombRandFloat(0.2, 0.8)
    local offsetY = ZombRandFloat(0.2, 0.8)
    local item = instanceItem and instanceItem(itemType) or nil
    local ok, result

    if item then
        ok, result = pcall(function()
            return square:AddWorldInventoryItem(item, offsetX, offsetY, 0, false)
        end)

        if ok and result then
            return result
        end
    end

    ok, result = pcall(function()
        return square:AddWorldInventoryItem(itemType, offsetX, offsetY, 0)
    end)

    if ok then
        return result
    end

    print("TM42: ground reward drop error for " .. tostring(itemType) .. ": " .. tostring(result))
    return nil
end

-- Executa uma acao de gameplay da missao, como aceitar, concluir, entregar ou consumir itens.
local function dropItemOnGround(player, itemType, count)
    if not player or not itemType or not TM42.isValidItemType(itemType) then
        return false, false, 0
    end

    local squares = getRewardDropSquares(player)
    if #squares == 0 then
        return false, false, 0
    end

    local total = math.max(1, math.floor(tonumber(count) or 1))
    local delivered = 0

    for _ = 1, total do
        local worldItem = nil

        for _, square in ipairs(squares) do
            worldItem = tryDropItemOnSquare(square, itemType)
            if worldItem then
                break
            end
        end

        if worldItem then
            transmitDroppedWorldItem(worldItem)
            delivered = delivered + 1
        end
    end

    if delivered < total then
        print("TM42: ground reward drop failed for " .. tostring(itemType) .. " (" .. tostring(delivered) .. "/" .. tostring(total) .. ")")
    end

    return delivered == total, delivered > 0, delivered
end

-- Executa uma acao de gameplay da missao, como aceitar, concluir, entregar ou consumir itens.
local function giveMissionRewards(player, mission, resolvedRewards, claim)
    local rewards = resolvedRewards or TM42.resolveMissionRewards(mission)
    if #rewards == 0 then
        print("TM42: mission " .. tostring(mission and mission.id) .. " has no valid rewards to deliver")
        return false, false
    end

    claim.delivered = type(claim.delivered) == "table" and claim.delivered or {}
    local deliveredAll = true
    local deliveredAny = false
    for index, reward in ipairs(rewards) do
        local total = math.max(1, math.floor(tonumber(reward.count) or 1))
        local alreadyDelivered = math.min(total, math.max(0, math.floor(tonumber(claim.delivered[index]) or 0)))
        local remaining = total - alreadyDelivered
        local rewardDelivered = false
        local rewardDeliveredAny = false
        local deliveredCount = 0
        local triedGroundDelivery = false

        if remaining <= 0 then
            rewardDelivered = true
        elseif TM42.shouldDropRewardOnGround and TM42.shouldDropRewardOnGround(reward.type, remaining) then
            triedGroundDelivery = true
            local droppedAll, droppedAny, droppedCount = dropItemOnGround(player, reward.type, remaining)
            rewardDelivered = droppedAll
            rewardDeliveredAny = droppedAny
            deliveredCount = droppedCount or 0
        elseif TM42.giveRewardToInventory then
            rewardDelivered, rewardDeliveredAny, deliveredCount = TM42.giveRewardToInventory(player, reward.type, remaining, mission)
        end

        if not rewardDelivered and not triedGroundDelivery and not (TM42.isPackedRewardType and TM42.isPackedRewardType(reward.type, reward.count or 1)) then
            local undelivered = math.max(0, remaining - (deliveredCount or 0))
            if undelivered > 0 then
                local droppedAll, droppedAny, droppedCount = dropItemOnGround(player, reward.type, undelivered)
                rewardDelivered = droppedAll
                rewardDeliveredAny = rewardDeliveredAny or droppedAny
                deliveredCount = (deliveredCount or 0) + (droppedCount or 0)
            else
                rewardDelivered = true
            end
        elseif not rewardDelivered then
            print("TM42: packed reward delivery failed for " .. tostring(reward.type) .. " x" .. tostring(reward.count or 1))
        end

        if rewardDelivered and deliveredCount <= 0 and remaining > 0 then
            deliveredCount = remaining
        end
        claim.delivered[index] = math.min(total, alreadyDelivered + math.max(0, math.floor(tonumber(deliveredCount) or 0)))

        if rewardDeliveredAny then
            deliveredAny = true
        end
        if claim.delivered[index] < total then
            deliveredAll = false
        end
    end

    return deliveredAll, deliveredAny
end

-- Monta uma estrutura usada posteriormente pelo sistema de missoes.
local function buildPendingClaimMap(claims)
    local pending = {}
    for missionID, claim in pairs(type(claims) == "table" and claims or {}) do
        if type(claim) == "table" then
            pending[tostring(missionID)] = true
        end
    end
    return pending
end

-- Sincroniza, salva, aplica ou restaura estado entre cliente, servidor e modData.
local function applyAuthoritativeHistory(playerModData, historyRecord)
    if not playerModData or not historyRecord then
        return
    end
    TM42.replaceCompletedHistory(playerModData, historyRecord.completed, historyRecord.resetAt)
    TM42.replaceRefillCooldowns(playerModData, historyRecord.cooldowns)
    playerModData[TM42.Keys.pendingRewardClaims] = buildPendingClaimMap(historyRecord.claims)
    playerModData[TM42.Keys.discoveries] = TM42.copyDiscoveries(historyRecord.discoveries)
    TM42.setWallet(playerModData, historyRecord.wallet)
end

-- Sincroniza, salva, aplica ou restaura estado entre cliente, servidor e modData.
local function sendSyncData(player, historyRecord)
    historyRecord.syncRevision = math.max(0, tonumber(historyRecord.syncRevision) or 0) + 1
    sendServerCommand(player, TM42.Module, "SyncData", {
        syncRevision = historyRecord.syncRevision,
        completed = historyRecord.completed or {},
        resetAt = historyRecord.resetAt,
        cooldowns = historyRecord.cooldowns or {},
        state = historyRecord.state or {},
        pendingClaims = buildPendingClaimMap(historyRecord.claims),
        discoveries = historyRecord.discoveries or {},
        wallet = math.max(0, math.floor(tonumber(historyRecord.wallet) or 0))
    })
end

-- true, changed (false for a repeated unlock) or false, reason.
function TM42.API.unlockMission(player, missionID)
    if not isServer() then return false, "server_only" end
    if not player or not instanceof(player, "IsoPlayer") then return false, "invalid_player" end
    local onlineID = player:getOnlineID()
    if onlineID < 0 or getPlayerByOnlineID(onlineID) ~= player then return false, "invalid_player" end
    if type(missionID) ~= "string" then return false, "invalid_mission" end
    if not ensureMissionCatalogLoaded() or not ensureMissionSystemReady(false) then
        return false, "catalog_unavailable"
    end

    local mission = TM42.getMissionById(missionID)
    if not mission or not TM42.isMissionVisibleToPlayer(mission, player) then return false, "mission_not_found" end
    if not TM42.isDiscoverySequence(mission.sequenceID) then return false, "not_discovery_mission" end

    local _, record = getHistoryRecord(getGlobalHistory(), player)
    local discoveries = record.discoveries or TM42.copyDiscoveries()
    if discoveries.missions[mission.id] and discoveries.sequences[mission.sequenceID] then return true, false end

    discoveries.missions[mission.id] = true
    discoveries.sequences[mission.sequenceID] = true
    record.discoveries = discoveries
    TM42.getModData(player)[TM42.Keys.discoveries] = TM42.copyDiscoveries(discoveries)
    sendSyncData(player, record)
    return true, true
end

-- Sincroniza, salva, aplica ou restaura estado entre cliente, servidor e modData.
local function sendMissionRejected(player, historyRecord, missionID, reason)
    sendServerCommand(player, TM42.Module, "MissionRejected", {
        missionID = missionID,
        reason = reason or "unknown"
    })
    if historyRecord then
        sendSyncData(player, historyRecord)
    end
end

-- Sincroniza, salva, aplica ou restaura estado entre cliente, servidor e modData.
local function restoreMissionStateIfNeeded(player, playerModData, historyRecord, missionID)
    if not player or not playerModData or not historyRecord or TM42.isMissionActive(missionID, playerModData) then
        return true
    end

    if type(historyRecord.state) ~= "table" or #historyRecord.state == 0 then
        return false
    end

    TM42.applyMissionState(player, playerModData, historyRecord.state)
    if player.transmitModData then
        player:transmitModData()
    end

    return TM42.isMissionActive(missionID, playerModData)
end

-- Restores the server-side character state after reconnecting. Previously the
-- snapshot was sent only to the client, leaving the dedicated server unaware
-- of active missions until a completion request arrived.
local function restoreAuthoritativeMissionState(player, playerModData, historyRecord)
    if not player or not playerModData or not historyRecord then
        return false
    end

    -- Client character modData may have arrived with different local baselines.
    -- The persisted server snapshot owns membership and progress.
    TM42.applyMissionState(player, playerModData, historyRecord.state)
    return TM42.hasAnyActiveMission(playerModData)
end

-- Atualiza listas, cache, UI ou registro de missoes com os dados atuais.
local function updateServerPassiveProgress(player, playerModData)
    if not player or not playerModData then
        return
    end

    for _, mission in ipairs(TM42.getActiveMissions(playerModData)) do
        TM42.updatePassiveProgress(player, mission, playerModData)
    end
end

-- Sincroniza, salva, aplica ou restaura estado entre cliente, servidor e modData.
local function saveCurrentActiveState(globalHistory, historyKey, historyRecord, player, playerModData)
    if not globalHistory or not historyKey or not historyRecord or not player or not playerModData then
        return
    end

    if not TM42.hasAnyActiveMission(playerModData) then
        return
    end

    local exportedState = TM42.exportMissionState(player, playerModData)
    historyRecord.state = sanitizeMissionState(player, playerModData, exportedState, historyRecord.state)
    globalHistory[historyKey] = historyRecord
end

local countedZombieDeaths = setmetatable({}, { __mode = "k" })

-- Counts the kill from the authoritative server event. The engine normally
-- increments getZombieKills() before OnZombieDead, but the persisted mission
-- counter is also advanced directly so reconnects and delayed stat sync cannot
-- make a legitimate completion look unauthorized.
local function onZombieDead(zombie)
    if not isServer or not isServer() or not zombie or not zombie.getAttackedBy then
        return
    end

    if countedZombieDeaths[zombie] then
        return
    end

    local attacker = zombie:getAttackedBy()
    if not attacker or not attacker.getUsername or not attacker.getZombieKills then
        return
    end

    countedZombieDeaths[zombie] = true

    if not ensureMissionCatalogLoaded() or not ensureMissionSystemReady(false) then
        return
    end

    local playerModData = TM42.getModData(attacker)
    if not playerModData then
        return
    end

    local globalHistory = getGlobalHistory()
    local historyKey, historyRecord = getHistoryRecord(globalHistory, attacker)
    applyAuthoritativeHistory(playerModData, historyRecord)
    restoreAuthoritativeMissionState(attacker, playerModData, historyRecord)
    if not TM42.hasAnyActiveMission(playerModData) then
        return
    end

    updateServerPassiveProgress(attacker, playerModData)

    local exportedState = TM42.exportMissionState(attacker, playerModData)
    historyRecord.state = type(historyRecord.state) == "table" and historyRecord.state or {}

    local changed = false
    for _, exportedSnapshot in ipairs(exportedState) do
        if not findMissionStateSnapshot(historyRecord.state, exportedSnapshot.missionID) then
            historyRecord.state[#historyRecord.state + 1] = copyMissionState({ exportedSnapshot })[1]
            changed = true
        end
    end

    for _, mission in ipairs(TM42.getActiveMissions(playerModData)) do
        local snapshot = findMissionStateSnapshot(historyRecord.state, mission.id)
        if snapshot and mission.type == "kill" then
            local observedProgress = TM42.getMissionProgressValue(attacker, mission, playerModData)
            snapshot.eventKills = clampProgressToTarget((tonumber(snapshot.eventKills) or 0) + 1, mission.targetCount)
            local eventProgress = math.max(tonumber(snapshot.progress) or 0, snapshot.eventKills)
            local confirmed = clampProgressToTarget(math.max(observedProgress, eventProgress), mission.targetCount)
            snapshot.progress = confirmed
            changed = true
        elseif snapshot and mission.type == "refill" then
            local observedKills = TM42.getRefillMissionProgress(attacker, mission, playerModData)
            snapshot.eventKills = clampProgressToTarget((tonumber(snapshot.eventKills) or 0) + 1, mission.targetKills or mission.targetCount)
            local eventKills = math.max(tonumber(snapshot.killProgress) or 0, snapshot.eventKills)
            local confirmed = clampProgressToTarget(math.max(observedKills, eventKills), mission.targetKills or mission.targetCount)
            snapshot.killProgress = confirmed
            changed = true
        end
    end

    if changed then
        globalHistory[historyKey] = historyRecord
        TM42.applyMissionState(attacker, playerModData, historyRecord.state)
    end
end

-- ---------------------------------------------------------------------------
-- Transferencia de moedas e gerenciamento de carteiras (admin)
-- ---------------------------------------------------------------------------
local transferLastMs = {}

local function transferNowMs()
    if getTimestampMs then
        return getTimestampMs()
    end
    return (TM42.getRealWorldTimestamp() or 0) * 1000
end

-- Lista (array Lua) de jogadores online; no solo devolve so o jogador local.
local function getOnlinePlayerList()
    local result = {}
    local players = getOnlinePlayers and getOnlinePlayers() or nil
    if players and players.size and players:size() > 0 then
        for i = 0, players:size() - 1 do
            local entry = players:get(i)
            if entry then
                result[#result + 1] = entry
            end
        end
    elseif getPlayer then
        local local_ = getPlayer()
        if local_ then
            result[1] = local_
        end
    end
    return result
end

local function findOnlinePlayerByName(name)
    local wanted = string.lower(tostring(name or ""))
    if wanted == "" then
        return nil
    end
    for _, entry in ipairs(getOnlinePlayerList()) do
        local username = entry.getUsername and entry:getUsername() or nil
        if username and string.lower(tostring(username)) == wanted then
            return entry
        end
    end
    return nil
end

local function pushWalletToPlayer(globalHistory, historyKey, record, target, modData)
    globalHistory[historyKey] = record
    modData = modData or TM42.getModData(target)
    applyAuthoritativeHistory(modData, record)
    if target.transmitModData then
        target:transmitModData()
    end
    sendSyncData(target, record)
end

local function sendTransferResult(player, ok, reason, extra)
    local payload = extra or {}
    payload.ok = ok == true
    payload.reason = reason
    sendServerCommand(player, TM42.Module, "TransferResult", payload)
end

-- Jogador envia moedas a outro jogador online: taxa queimada e espera entre envios.
local function handleTransferCoins(player, globalHistory, historyKey, historyRecord, playerModData, args)
    local amount = TM42.toWholeNumber(args and args.amount, 0)
    if amount < TM42.TRANSFER_MIN_AMOUNT or amount > TM42.MAX_WALLET then
        sendTransferResult(player, false, "invalid_amount")
        sendSyncData(player, historyRecord)
        return
    end

    local targetPlayer = findOnlinePlayerByName(args and args.target)
    if not targetPlayer then
        sendTransferResult(player, false, "target_offline")
        sendSyncData(player, historyRecord)
        return
    end

    local targetKey, targetRecord = getHistoryRecord(globalHistory, targetPlayer)
    if targetKey == historyKey or targetPlayer == player then
        sendTransferResult(player, false, "self")
        sendSyncData(player, historyRecord)
        return
    end

    local now = transferNowMs()
    local cooldownMs = TM42.TRANSFER_COOLDOWN_SECONDS * 1000
    local last = transferLastMs[historyKey]
    if last and now - last < cooldownMs then
        sendTransferResult(player, false, "cooldown", { wait = math.ceil((cooldownMs - (now - last)) / 1000) })
        sendSyncData(player, historyRecord)
        return
    end

    local balance = math.max(0, math.floor(tonumber(historyRecord.wallet) or 0))
    if amount > balance then
        sendTransferResult(player, false, "insufficient")
        sendSyncData(player, historyRecord)
        return
    end

    local fee, net = TM42.calcTransfer(amount)
    local targetBalance = math.max(0, math.floor(tonumber(targetRecord.wallet) or 0))
    if targetBalance + net > TM42.MAX_WALLET then
        sendTransferResult(player, false, "target_full")
        sendSyncData(player, historyRecord)
        return
    end

    historyRecord.wallet = balance - amount
    targetRecord.wallet = targetBalance + net
    transferLastMs[historyKey] = now

    local targetName = targetPlayer.getUsername and targetPlayer:getUsername() or tostring(args.target)
    local senderName = player.getUsername and player:getUsername() or historyKey

    pushWalletToPlayer(globalHistory, historyKey, historyRecord, player, playerModData)
    pushWalletToPlayer(globalHistory, targetKey, targetRecord, targetPlayer)

    sendTransferResult(player, true, nil, { amount = amount, fee = fee, net = net, to = targetName })
    sendServerCommand(targetPlayer, TM42.Module, "TransferReceived", { from = senderName, amount = net })

    print("TM42: transfer " .. tostring(senderName) .. " -> " .. tostring(targetName)
        .. " amount=" .. tostring(amount) .. " fee=" .. tostring(fee) .. " net=" .. tostring(net))
end

-- ---------------------------------------------------------------------------
-- Mercado entre jogadores (P2P): anunciar, comprar, cancelar. Ver shared/TM42_Market.lua.
-- O servidor e a autoridade: o item sai do inventario do vendedor ao anunciar, o comprador paga
-- o preco e o vendedor recebe o preco menos a taxa (queimada). Tudo e feito de uma vez no mesmo
-- quadro, entao nao ha como duplicar item nem moeda.
-- ---------------------------------------------------------------------------
local marketLastMs = {}

local function getMarketData()
    local data = ModData.getOrCreate(TM42.MarketKey)
    if type(data.listings) ~= "table" then
        data.listings = {}
    end
    if type(data.orders) ~= "table" then
        data.orders = {}
    end
    if type(data.pendingSales) ~= "table" then
        data.pendingSales = {}
    end
    data.nextId = math.max(1, math.floor(tonumber(data.nextId) or 1))
    data.version = math.max(0, math.floor(tonumber(data.version) or 0))
    -- Anuncios antigos guardavam so o preco total: vira preco por unidade (arredondado para cima).
    for _, listing in ipairs(data.listings) do
        if not tonumber(listing.unitPrice) then
            local count = math.max(1, math.floor(tonumber(listing.count) or 1))
            listing.unitPrice = math.max(1, math.ceil((tonumber(listing.price) or count) / count))
        end
    end
    return data
end

local function marketResult(player, ok, reason, extra)
    local payload = extra or {}
    payload.ok = ok == true
    payload.reason = reason
    sendServerCommand(player, TM42.Module, "MarketResult", payload)
end

local function marketBumpVersion(market)
    market.version = market.version + 1
    -- Todos os clientes recebem o aviso; so quem esta com a janela aberta pede a lista de novo.
    sendServerCommand(TM42.Module, "MarketChanged", { version = market.version })
end

local function findMarketListing(market, id)
    id = math.floor(tonumber(id) or -1)
    for index, listing in ipairs(market.listings) do
        if listing.id == id then
            return listing, index
        end
    end
    return nil, nil
end

local function findMarketOrder(market, id)
    id = math.floor(tonumber(id) or -1)
    for index, order in ipairs(market.orders) do
        if order.id == id then
            return order, index
        end
    end
    return nil, nil
end

local function marketListingCountOf(market, sellerKey)
    local total = 0
    for _, listing in ipairs(market.listings) do
        if listing.sellerKey == sellerKey then
            total = total + 1
        end
    end
    return total
end

local function marketOrderCountOf(market, buyerKey)
    local total = 0
    for _, order in ipairs(market.orders) do
        if order.buyerKey == buyerKey then
            total = total + 1
        end
    end
    return total
end

local function sendMarketData(player, market, historyKey)
    local list = {}
    for index = #market.listings, 1, -1 do
        local listing = market.listings[index]
        list[#list + 1] = {
            id = listing.id,
            type = listing.type,
            count = listing.count,
            unit = listing.unitPrice,
            price = listing.unitPrice * listing.count,
            seller = listing.sellerName,
            info = listing.info,
            mine = listing.sellerKey == historyKey
        }
    end
    local orders = {}
    for index = #market.orders, 1, -1 do
        local order = market.orders[index]
        orders[#orders + 1] = {
            id = order.id,
            type = order.type,
            remaining = order.remaining,
            stock = order.stock,
            unit = order.unit,
            buyer = order.buyerName,
            mine = order.buyerKey == historyKey
        }
    end
    sendServerCommand(player, TM42.Module, "MarketData", {
        listings = list,
        orders = orders,
        version = market.version,
        fee = TM42.getMarketFeePercent(),
        maxPerPlayer = TM42.getMarketMaxPerPlayer()
    })
end

local function findOnlinePlayerByHistoryKey(globalHistory, wantedKey)
    for _, entry in ipairs(getOnlinePlayerList()) do
        local key = TM42.resolveHistoryKey(globalHistory, entry)
        if key == wantedKey then
            return entry
        end
    end
    return nil
end

-- Avisa o vendedor (online) ou guarda o aviso para o proximo login (offline).
local function marketNotifySale(market, globalHistory, listing, qty, gross, buyerName, fee, net)
    local seller = findOnlinePlayerByHistoryKey(globalHistory, listing.sellerKey)
    local sale = { type = listing.type, count = qty, price = gross, fee = fee, net = net, buyer = buyerName }
    if seller then
        sendServerCommand(seller, TM42.Module, "MarketSold", { sales = { sale } })
        return
    end
    local pending = market.pendingSales[listing.sellerKey]
    if type(pending) ~= "table" then
        pending = {}
        market.pendingSales[listing.sellerKey] = pending
    end
    pending[#pending + 1] = sale
    while #pending > TM42.MARKET_MAX_PENDING_SALES do
        table.remove(pending, 1)
    end
end

-- Entrega ao jogador os avisos de venda acumulados enquanto ele estava offline.
local function marketOnSync(player, historyKey)
    local market = getMarketData()
    local pending = market.pendingSales[historyKey]
    if type(pending) == "table" and #pending > 0 then
        market.pendingSales[historyKey] = nil
        sendServerCommand(player, TM42.Module, "MarketSold", { sales = pending })
    end
end

-- Quantidade pedida pelo cliente (nil = tudo). Devolve nil se for invalida.
local function marketWantedCount(args, all)
    if args == nil or args.count == nil then
        return all
    end
    local wanted = TM42.toWholeNumber(args.count, 0)
    if wanted < 1 then
        return nil
    end
    return wanted
end

local function marketSyncBuyer(player, globalHistory, historyKey, historyRecord, playerModData)
    globalHistory[historyKey] = historyRecord
    applyAuthoritativeHistory(playerModData, historyRecord)
    if player.transmitModData then
        player:transmitModData()
    end
    sendSyncData(player, historyRecord)
end

local function handleMarketPost(player, market, globalHistory, historyKey, historyRecord, args)
    local ok, itemType, count, price = TM42.validateMarketListing(args and args.type, args and args.count, args and args.price)
    if not ok then
        marketResult(player, false, itemType)
        return
    end
    if marketListingCountOf(market, historyKey) >= TM42.getMarketMaxPerPlayer() then
        marketResult(player, false, "too_many")
        return
    end
    if #market.listings >= TM42.MARKET_MAX_LISTINGS then
        marketResult(player, false, "market_full")
        return
    end
    local removed, removeReason, itemInfo = TM42.removeListableItems(player, itemType, count)
    if not removed then
        marketResult(player, false, removeReason == "not_enough" and "not_enough" or "remove_failed")
        return
    end
    local listing = {
        id = market.nextId,
        sellerKey = historyKey,
        sellerName = tostring(historyRecord.name or (player.getUsername and player:getUsername()) or "?"),
        type = itemType,
        count = count,
        unitPrice = price,
        info = itemInfo,
        at = TM42.getRealWorldTimestamp()
    }
    market.nextId = market.nextId + 1
    market.listings[#market.listings + 1] = listing
    marketResult(player, true, nil, { action = "post", type = itemType, count = count, price = price })
    marketBumpVersion(market)
    print("TM42: market post by " .. tostring(listing.sellerName) .. " " .. itemType .. " x" .. tostring(count) .. " unit=" .. tostring(price))
end

local function handleMarketCancel(player, market, globalHistory, historyKey, args)
    local listing, index = findMarketListing(market, args and args.id)
    if not listing then
        marketResult(player, false, "not_found")
        return
    end
    if listing.sellerKey ~= historyKey then
        marketResult(player, false, "not_yours")
        return
    end
    local claim = { delivered = {} }
    local deliveredAll, deliveredAny = giveMissionRewards(player, { id = "market:cancel:" .. tostring(listing.id) },
        { { type = listing.type, count = listing.count } }, claim)
    local done = math.max(0, math.min(listing.count, math.floor(tonumber(claim.delivered[1]) or 0)))
    if done <= 0 then
        marketResult(player, false, "delivery_failed")
        return
    end
    listing.count = listing.count - done
    if listing.count <= 0 then
        table.remove(market.listings, index)
    end
    marketResult(player, true, nil, { action = "cancel", type = listing.type, count = done })
    marketBumpVersion(market)
    print("TM42: market cancel by " .. tostring(listing.sellerName) .. " " .. listing.type .. " x" .. tostring(done))
end

-- Compra (parcial ou total) de um anuncio. args.count = quantidade (sem ele, compra tudo).
local function handleMarketBuy(player, market, globalHistory, historyKey, historyRecord, playerModData, args)
    local listing, index = findMarketListing(market, args and args.id)
    if not listing then
        marketResult(player, false, "not_found")
        sendMarketData(player, market, historyKey)
        return
    end
    if listing.sellerKey == historyKey then
        marketResult(player, false, "own_listing")
        return
    end
    local wanted = marketWantedCount(args, listing.count)
    if not wanted then
        marketResult(player, false, "invalid_count")
        return
    end
    local qty = math.max(1, math.min(wanted, listing.count))
    local unit = math.max(1, math.floor(tonumber(listing.unitPrice) or 1))
    local cost = unit * qty
    local balance = math.max(0, math.floor(tonumber(historyRecord.wallet) or 0))
    if balance < cost then
        marketResult(player, false, "insufficient")
        sendSyncData(player, historyRecord)
        return
    end

    local sellerRecord = normalizeHistoryRecord(globalHistory[listing.sellerKey])
    local fee, net = TM42.calcMarketFee(cost)
    local sellerBalance = math.max(0, math.floor(tonumber(sellerRecord.wallet) or 0))
    if sellerBalance + net > TM42.MAX_WALLET then
        marketResult(player, false, "seller_full")
        return
    end

    -- Reserva a quantidade ANTES de entregar: nenhum outro comprador consegue pegar os mesmos itens.
    listing.count = listing.count - qty
    local removedListing = false
    if listing.count <= 0 then
        table.remove(market.listings, index)
        removedListing = true
    end

    local claim = { delivered = {} }
    giveMissionRewards(player, { id = "market:buy:" .. tostring(listing.id) },
        { { type = listing.type, count = qty } }, claim)
    local done = math.max(0, math.min(qty, math.floor(tonumber(claim.delivered[1]) or 0)))
    if done < qty then
        -- Devolve ao anuncio o que nao foi entregue.
        listing.count = listing.count + (qty - done)
        if removedListing then
            table.insert(market.listings, math.min(index, #market.listings + 1), listing)
        end
    end
    if done <= 0 then
        marketResult(player, false, "delivery_failed")
        return
    end
    if done < qty then
        qty = done
        cost = unit * qty
        fee, net = TM42.calcMarketFee(cost)
    end

    historyRecord.wallet = balance - cost
    sellerRecord.wallet = sellerBalance + net
    globalHistory[listing.sellerKey] = sellerRecord
    local sellerPlayer = findOnlinePlayerByHistoryKey(globalHistory, listing.sellerKey)
    if sellerPlayer then
        pushWalletToPlayer(globalHistory, listing.sellerKey, sellerRecord, sellerPlayer)
    end
    local buyerName = tostring(historyRecord.name or (player.getUsername and player:getUsername()) or "?")
    marketNotifySale(market, globalHistory, listing, qty, cost, buyerName, fee, net)

    marketSyncBuyer(player, globalHistory, historyKey, historyRecord, playerModData)
    marketResult(player, true, nil, { action = "buy", type = listing.type, count = qty, price = cost })
    marketBumpVersion(market)
    print("TM42: market sale " .. listing.type .. " x" .. tostring(qty) .. " seller=" .. tostring(listing.sellerName)
        .. " buyer=" .. buyerName .. " price=" .. tostring(cost) .. " fee=" .. tostring(fee))
end

-- Pedido de compra: o dinheiro (quantidade x preco por unidade) sai da carteira AGORA e fica em custodia
-- no pedido; quem vender para o pedido recebe dali (menos a taxa). Os itens ficam guardados no pedido
-- ate o comprador coletar.
local function handleMarketOrderPost(player, market, globalHistory, historyKey, historyRecord, playerModData, args)
    local ok, itemType, count, unit = TM42.validateMarketListing(args and args.type, args and args.count, args and args.price)
    if not ok then
        marketResult(player, false, itemType)
        return
    end
    if marketOrderCountOf(market, historyKey) >= TM42.getMarketMaxPerPlayer() then
        marketResult(player, false, "too_many")
        return
    end
    if #market.orders >= TM42.MARKET_MAX_ORDERS then
        marketResult(player, false, "market_full")
        return
    end
    local total = count * unit
    local balance = math.max(0, math.floor(tonumber(historyRecord.wallet) or 0))
    if balance < total then
        marketResult(player, false, "insufficient")
        sendSyncData(player, historyRecord)
        return
    end
    historyRecord.wallet = balance - total
    local order = {
        id = market.nextId,
        buyerKey = historyKey,
        buyerName = tostring(historyRecord.name or (player.getUsername and player:getUsername()) or "?"),
        type = itemType,
        remaining = count,
        stock = 0,
        unit = unit,
        at = TM42.getRealWorldTimestamp()
    }
    market.nextId = market.nextId + 1
    market.orders[#market.orders + 1] = order
    marketSyncBuyer(player, globalHistory, historyKey, historyRecord, playerModData)
    marketResult(player, true, nil, { action = "order_post", type = itemType, count = count, price = total })
    marketBumpVersion(market)
    print("TM42: market order by " .. order.buyerName .. " " .. itemType .. " x" .. tostring(count) .. " unit=" .. tostring(unit))
end

-- Um jogador vende itens (novos e sem uso) para o pedido de outro.
local function handleMarketOrderFill(player, market, globalHistory, historyKey, historyRecord, playerModData, args)
    local order = findMarketOrder(market, args and args.id)
    if not order then
        marketResult(player, false, "not_found")
        sendMarketData(player, market, historyKey)
        return
    end
    if order.buyerKey == historyKey then
        marketResult(player, false, "own_order")
        return
    end
    local wanted = marketWantedCount(args, order.remaining)
    if not wanted then
        marketResult(player, false, "invalid_count")
        return
    end
    local qty = math.max(1, math.min(wanted, order.remaining))
    local gross = order.unit * qty
    local fee, net = TM42.calcMarketFee(gross)
    local balance = math.max(0, math.floor(tonumber(historyRecord.wallet) or 0))
    if balance + net > TM42.MAX_WALLET then
        marketResult(player, false, "wallet_full")
        return
    end
    local removed, removeReason = TM42.removeListableItems(player, order.type, qty)
    if not removed then
        marketResult(player, false, removeReason == "not_enough" and "not_enough" or "remove_failed")
        return
    end
    order.remaining = order.remaining - qty
    order.stock = order.stock + qty
    historyRecord.wallet = balance + net
    marketSyncBuyer(player, globalHistory, historyKey, historyRecord, playerModData)

    local buyerPlayer = findOnlinePlayerByHistoryKey(globalHistory, order.buyerKey)
    if buyerPlayer then
        local sellerName = tostring(historyRecord.name or (player.getUsername and player:getUsername()) or "?")
        sendServerCommand(buyerPlayer, TM42.Module, "MarketOrderFilled", { type = order.type, count = qty, seller = sellerName })
    end
    marketResult(player, true, nil, { action = "order_fill", type = order.type, count = qty, price = gross, fee = fee, net = net })
    marketBumpVersion(market)
    print("TM42: market order fill " .. order.type .. " x" .. tostring(qty) .. " buyer=" .. tostring(order.buyerName)
        .. " gross=" .. tostring(gross) .. " fee=" .. tostring(fee))
end

-- O comprador cancela o pedido: recebe de volta o dinheiro da parte que ainda nao foi vendida.
local function handleMarketOrderCancel(player, market, globalHistory, historyKey, historyRecord, playerModData, args)
    local order, index = findMarketOrder(market, args and args.id)
    if not order then
        marketResult(player, false, "not_found")
        return
    end
    if order.buyerKey ~= historyKey then
        marketResult(player, false, "not_yours")
        return
    end
    local refund = order.remaining * order.unit
    local balance = math.max(0, math.floor(tonumber(historyRecord.wallet) or 0))
    if balance + refund > TM42.MAX_WALLET then
        marketResult(player, false, "wallet_full")
        return
    end
    historyRecord.wallet = balance + refund
    order.remaining = 0
    if order.stock <= 0 then
        table.remove(market.orders, index)
    end
    marketSyncBuyer(player, globalHistory, historyKey, historyRecord, playerModData)
    marketResult(player, true, nil, { action = "order_cancel", type = order.type, price = refund })
    marketBumpVersion(market)
    print("TM42: market order cancel by " .. tostring(order.buyerName) .. " " .. order.type .. " refund=" .. tostring(refund))
end

-- O comprador coleta os itens que ja foram vendidos para o pedido.
local function handleMarketOrderCollect(player, market, globalHistory, historyKey, args)
    local order, index = findMarketOrder(market, args and args.id)
    if not order then
        marketResult(player, false, "not_found")
        return
    end
    if order.buyerKey ~= historyKey then
        marketResult(player, false, "not_yours")
        return
    end
    if order.stock <= 0 then
        marketResult(player, false, "nothing_to_collect")
        return
    end
    local claim = { delivered = {} }
    giveMissionRewards(player, { id = "market:collect:" .. tostring(order.id) },
        { { type = order.type, count = order.stock } }, claim)
    local done = math.max(0, math.min(order.stock, math.floor(tonumber(claim.delivered[1]) or 0)))
    if done <= 0 then
        marketResult(player, false, "delivery_failed")
        return
    end
    order.stock = order.stock - done
    if order.stock <= 0 and order.remaining <= 0 then
        table.remove(market.orders, index)
    end
    marketResult(player, true, nil, { action = "order_collect", type = order.type, count = done })
    marketBumpVersion(market)
end

local MARKET_COMMANDS = {
    MarketRequest = true, MarketPost = true, MarketBuy = true, MarketCancel = true,
    MarketOrderPost = true, MarketOrderFill = true, MarketOrderCancel = true, MarketOrderCollect = true
}

local function handleMarketCommand(player, command, args, globalHistory, historyKey, historyRecord, playerModData)
    if not TM42.isMarketEnabled() then
        marketResult(player, false, "disabled")
        return
    end
    local market = getMarketData()
    if command == "MarketRequest" then
        sendMarketData(player, market, historyKey)
        marketOnSync(player, historyKey)
        return
    end
    -- Espera curta entre acoes (evita cliques repetidos e abuso de rede).
    local now = transferNowMs()
    local last = marketLastMs[historyKey]
    if last and now - last < TM42.MARKET_COOLDOWN_MS then
        marketResult(player, false, "too_fast")
        return
    end
    marketLastMs[historyKey] = now

    if command == "MarketPost" then
        handleMarketPost(player, market, globalHistory, historyKey, historyRecord, args)
    elseif command == "MarketBuy" then
        handleMarketBuy(player, market, globalHistory, historyKey, historyRecord, playerModData, args)
    elseif command == "MarketCancel" then
        handleMarketCancel(player, market, globalHistory, historyKey, args)
    elseif command == "MarketOrderPost" then
        handleMarketOrderPost(player, market, globalHistory, historyKey, historyRecord, playerModData, args)
    elseif command == "MarketOrderFill" then
        handleMarketOrderFill(player, market, globalHistory, historyKey, historyRecord, playerModData, args)
    elseif command == "MarketOrderCancel" then
        handleMarketOrderCancel(player, market, globalHistory, historyKey, historyRecord, playerModData, args)
    elseif command == "MarketOrderCollect" then
        handleMarketOrderCollect(player, market, globalHistory, historyKey, args)
    end
end

-- Monta a lista de carteiras (todo o historico + jogadores online) para o admin.
local function buildWalletList(globalHistory)
    local onlineByKey = {}
    for _, entry in ipairs(getOnlinePlayerList()) do
        local key = TM42.resolveHistoryKey(globalHistory, entry)
        onlineByKey[key] = entry
    end

    local list = {}
    local total = 0
    local seen = {}
    local function add(key, record)
        local wallet = math.max(0, math.floor(tonumber(type(record) == "table" and record.wallet or 0) or 0))
        local onlinePlayer = onlineByKey[key]
        local doneCount = 0
        if type(record) == "table" and type(record.completed) == "table" then
            for completedKey, value in pairs(record.completed) do
                if value == true and not TM42.isTrailLockKey(completedKey) then doneCount = doneCount + 1 end
            end
        end
        local name = type(record) == "table" and type(record.name) == "string" and record.name ~= "" and record.name or nil
        if not name and onlinePlayer and onlinePlayer.getUsername then
            name = onlinePlayer:getUsername()
        end
        if not name then
            name = string.match(key, "^user:(.+)$")
        end
        list[#list + 1] = {
            key = key,
            name = name,
            wallet = wallet,
            lastSeen = type(record) == "table" and tonumber(record.lastSeen) or nil,
            done = doneCount,
            online = onlinePlayer ~= nil
        }
        total = total + wallet
        seen[key] = true
    end

    for key, record in pairs(globalHistory) do
        if type(key) == "string" and type(record) == "table" then
            add(key, record)
        end
    end
    for key, _ in pairs(onlineByKey) do
        if not seen[key] then
            add(key, nil)
        end
    end

    return list, total
end

local function sendWalletList(player, globalHistory, ok, reason)
    if not ok then
        sendServerCommand(player, TM42.Module, "AdminWalletsResult", { ok = false, reason = reason })
        return
    end
    local list, total = buildWalletList(globalHistory)
    sendServerCommand(player, TM42.Module, "AdminWalletsResult", { ok = true, wallets = list, total = total })
end

-- Admin: adiciona, retira ou define o saldo de um jogador (online ou offline).
local function handleAdminAdjustWallet(player, args)
    local globalHistory = getGlobalHistory()
    local key = args and type(args.key) == "string" and args.key or nil
    local op = args and args.op or nil
    local value = TM42.toWholeNumber(args and args.value, -1)

    local knownKey = false
    if key then
        knownKey = type(globalHistory[key]) == "table"
        if not knownKey then
            for _, entry in ipairs(getOnlinePlayerList()) do
                if TM42.resolveHistoryKey(globalHistory, entry) == key then
                    knownKey = true
                    break
                end
            end
        end
    end
    if not knownKey then
        sendServerCommand(player, TM42.Module, "AdminWalletsResult", { ok = false, reason = "not_found" })
        return
    end
    if (op ~= "add" and op ~= "remove" and op ~= "set") or value < 0 or value > TM42.MAX_WALLET
        or ((op == "add" or op == "remove") and value < 1) then
        sendServerCommand(player, TM42.Module, "AdminWalletsResult", { ok = false, reason = "invalid_value" })
        return
    end

    local record = normalizeHistoryRecord(globalHistory[key])
    local old = record.wallet
    local new
    if op == "add" then
        new = math.min(TM42.MAX_WALLET, old + value)
    elseif op == "remove" then
        new = math.max(0, old - value)
    else
        new = value
    end
    record.wallet = new
    globalHistory[key] = record

    -- Se o jogador esta online, empurra o novo saldo na hora.
    for _, entry in ipairs(getOnlinePlayerList()) do
        if TM42.resolveHistoryKey(globalHistory, entry) == key then
            local liveKey, liveRecord = getHistoryRecord(globalHistory, entry)
            liveRecord.wallet = new
            pushWalletToPlayer(globalHistory, liveKey, liveRecord, entry)
            sendServerCommand(entry, TM42.Module, "WalletAdjusted", { balance = new, previous = old })
            break
        end
    end

    print("TM42: admin " .. tostring(player.getUsername and player:getUsername() or "?") .. " wallet " .. tostring(key)
        .. " " .. tostring(op) .. " " .. tostring(value) .. " (" .. tostring(old) .. " -> " .. tostring(new) .. ")")
    sendWalletList(player, globalHistory, true)
end

-- Missao Global (definidas mais abaixo, depois das funcoes de entrega).
local handleGlobalCommand = nil
local globalOnSync = nil
-- Missoes coletivas de faccao (definidas junto das da Global, mais abaixo).
local handleFactionMissionCommand = nil
local factionMissionOnSync = nil

local function reportWalletRewardPending(player, key, reason)
    print("TM42: wallet reward pending key=" .. key .. " reason=" .. tostring(reason))
    if WalletRewards.isOnline(player) then
        sendServerCommand(player, TM42.Module, "WalletRewardPending", {})
    end
end

local function finishPersonalReward(player, globalHistory, historyKey, historyRecord, mission, paidCoins, giveXp, xpPerk, xpAmount)
    local playerModData = TM42.getModData(player)
    restoreAuthoritativeMissionState(player, playerModData, historyRecord)
    if paidCoins > 0 then
        local rounds = historyRecord.walletRewardRounds or {}
        rounds[mission.id] = (rounds[mission.id] or 0) + 1
        historyRecord.walletRewardRounds = rounds
    end
    historyRecord.claims[mission.id] = nil
    local completedHistory = historyRecord.completed or {}

    if mission.isOneTime then
        completedHistory[mission.id] = true
        historyRecord.completed = completedHistory
        historyRecord.resetAt = historyRecord.resetAt or TM42.getRealWorldTimestamp()
    end

    if TM42.isRefillMission(mission) then
        TM42.markMissionCooldown(playerModData, mission)
        historyRecord.cooldowns = TM42.copyRefillCooldowns(TM42.ensureRefillCooldowns(playerModData))
    end

    historyRecord.state = removeMissionFromState(historyRecord.state, mission.id)
    globalHistory[historyKey] = historyRecord
    TM42.clearMissionStateForMission(playerModData, mission)
    playerModData[TM42.Keys.pendingRewardClaims] = buildPendingClaimMap(historyRecord.claims)
    if player.transmitModData then
        player:transmitModData()
    end

    local paidXp = 0
    local paidXpPerk = nil
    if giveXp then
        local xpInfo = TM42.applyXpServer(player, xpPerk, xpAmount)
        if xpInfo and xpInfo.delta and xpInfo.delta > 0 then
            paidXp = xpInfo.delta
            paidXpPerk = xpPerk
            sendServerCommand(player, TM42.Module, "GrantXp", {
                missionID = mission.id, perk = paidXpPerk, amount = paidXp, target = xpInfo.after
            })
        end
    end

    sendServerCommand(player, TM42.Module, "MissionSuccess", {
        missionID = mission.id,
        coins = paidCoins,
        xp = paidXp,
        xpPerk = paidXpPerk
    })
    sendSyncData(player, historyRecord)

    -- API publica: avisa outros mods (ex.: Faccoes) que a missao foi concluida e paga.
    if TM42.API and TM42.API.fireMissionCompleted then
        TM42.API.fireMissionCompleted({
            player = player,
            missionID = mission.id,
            coins = paidCoins,
            xp = paidXp
        })
    end

    print("TM42: player " .. historyKey .. " completed " .. mission.id)
end

-- Callback: reage ao evento ou acao 'onClientCommand' dentro do fluxo do TheMission.
local function onClientCommand(module, command, player, args)
    if module ~= TM42.Module or not player then
        return
    end

    if not TM42.ShopEnabled and (command == "BuyShopItem" or command == "AdminSaveShop" or MARKET_COMMANDS[command]) then
        return
    end

    if not ensureMissionCatalogLoaded() or not ensureMissionSystemReady(false) then
        return
    end

    if type(command) == "string" and (command == "GlobalRequest" or command == "GlobalClaim" or command == "GlobalDeliver"
        or command == "AdminGlobalStart" or command == "AdminGlobalStop") then
        if handleGlobalCommand then
            handleGlobalCommand(command, player, args)
        end
        return
    end

    if type(command) == "string" and (command == "FactionMissionRequest" or command == "FactionMissionDeliver"
        or command == "FactionMissionClaim" or command == "AdminFactionMissionList" or command == "AdminFactionMissionSave"
        or command == "AdminFactionMissionRemove" or command == "AdminFactionMissionReset") then
        if handleFactionMissionCommand then
            handleFactionMissionCommand(command, player, args)
        end
        return
    end

    if command == "RequestMissionCatalog" then
        sendMissionCatalog(player)
        return
    end

    if command == "AdminSaveMission" then
        if not isMissionAdmin(player) then
            sendMissionCatalogResult(player, false, "not_authorized")
            return
        end

        local executed, ok, missionID, snapshot = pcall(TM42.MissionCatalog.saveMission,
            args and args.mission or nil,
            args and args.originalMissionID or nil
        )

        if not executed then
            print("TM42: admin mission save failed: " .. tostring(ok))
            sendMissionCatalogResult(player, false, "storage_unavailable")
            return
        end

        if not ok then
            sendMissionCatalogResult(player, false, missionID)
            return
        end

        broadcastMissionCatalog(snapshot)
        sendMissionCatalogResult(player, true, nil, missionID, snapshot)
        print("TM42: admin mission saved by " .. tostring(player:getUsername()) .. ": " .. tostring(missionID))
        return
    end

    if command == "AdminDeleteMission" then
        if not isMissionAdmin(player) then
            sendMissionCatalogResult(player, false, "not_authorized")
            return
        end

        local executed, ok, missionID, snapshot = pcall(TM42.MissionCatalog.deleteMission, args and args.missionID or nil)
        if not executed then
            print("TM42: admin mission delete failed: " .. tostring(ok))
            sendMissionCatalogResult(player, false, "storage_unavailable")
            return
        end
        if not ok then
            sendMissionCatalogResult(player, false, missionID)
            return
        end

        broadcastMissionCatalog(snapshot)
        sendMissionCatalogResult(player, true, nil, missionID, snapshot)
        print("TM42: admin mission disabled by " .. tostring(player:getUsername()) .. ": " .. tostring(missionID))
        return
    end

    if command == "AdminSaveShop" then
        if not isMissionAdmin(player) then
            sendMissionCatalogResult(player, false, "not_authorized")
            return
        end

        local executed, ok, reason, snapshot = pcall(TM42.MissionCatalog.saveShop, args and args.items or nil)
        if not executed then
            print("TM42: failed to save shop: " .. tostring(ok))
            sendMissionCatalogResult(player, false, "storage_unavailable")
            return
        end
        if not ok then
            sendMissionCatalogResult(player, false, reason)
            return
        end

        broadcastMissionCatalog(snapshot)
        sendMissionCatalogResult(player, true, nil, nil, snapshot)
        print("TM42: shop updated by " .. tostring(player:getUsername()) .. " (" .. tostring(#TM42.getShopItems()) .. " items)")
        return
    end

    if command == "AdminRequestWallets" then
        sendWalletList(player, getGlobalHistory(), isMissionAdmin(player), "not_authorized")
        return
    end

    if command == "AdminAdjustWallet" then
        if not isMissionAdmin(player) then
            sendServerCommand(player, TM42.Module, "AdminWalletsResult", { ok = false, reason = "not_authorized" })
            return
        end
        handleAdminAdjustWallet(player, args)
        return
    end

    local globalHistory = getGlobalHistory()
    local historyKey, historyRecord = getHistoryRecord(globalHistory, player)
    local playerModData = TM42.getModData(player)
    applyAuthoritativeHistory(playerModData, historyRecord)

    if command == "TransferCoins" then
        handleTransferCoins(player, globalHistory, historyKey, historyRecord, playerModData, args)
        return
    end

    if MARKET_COMMANDS[command] then
        handleMarketCommand(player, command, args, globalHistory, historyKey, historyRecord, playerModData)
        return
    end

    if command == "BuyShopItem" then
        local shopItem = TM42.getShopItem(args and args.id)
        if not shopItem then
            sendServerCommand(player, TM42.Module, "ShopResult", { ok = false, reason = "not_found" })
            sendSyncData(player, historyRecord)
            return
        end

        local balance = math.max(0, math.floor(tonumber(historyRecord.wallet) or 0))
        if balance < shopItem.price then
            sendServerCommand(player, TM42.Module, "ShopResult", { ok = false, reason = "insufficient", id = shopItem.id })
            sendSyncData(player, historyRecord)
            return
        end

        historyRecord.wallet = balance - shopItem.price
        globalHistory[historyKey] = historyRecord
        local purchase = { id = "shop:" .. shopItem.id }
        local claim = { delivered = {} }
        local deliveredAll, deliveredAny = giveMissionRewards(player, purchase, { { type = shopItem.type, count = shopItem.count } }, claim)
        if not deliveredAll and not deliveredAny then
            -- Nada foi entregue: devolve o valor.
            historyRecord.wallet = balance
            sendServerCommand(player, TM42.Module, "ShopResult", { ok = false, reason = "delivery_failed", id = shopItem.id })
        else
            sendServerCommand(player, TM42.Module, "ShopResult", { ok = true, id = shopItem.id })
        end
        globalHistory[historyKey] = historyRecord
        applyAuthoritativeHistory(playerModData, historyRecord)
        if player.transmitModData then
            player:transmitModData()
        end
        sendSyncData(player, historyRecord)
        return
    end

    if command == "AcceptMission" then
        local mission = args and args.missionID and TM42.getMissionById(args.missionID) or nil
        if not mission then
            sendMissionRejected(player, historyRecord, args and args.missionID or nil, "mission_not_found")
            return
        end

        restoreAuthoritativeMissionState(player, playerModData, historyRecord)
        if not TM42.isMissionVisibleToPlayer(mission, player) then
            sendMissionRejected(player, historyRecord, mission.id, "not_authorized")
            return
        end
        if TM42.isMissionActive(mission.id, playerModData) then
            saveCurrentActiveState(globalHistory, historyKey, historyRecord, player, playerModData)
            sendSyncData(player, historyRecord)
            return
        end

        local blockReason = TM42.getMissionAcceptBlockReason(playerModData, mission)
        if blockReason then
            sendMissionRejected(player, historyRecord, mission.id, "accept_" .. tostring(blockReason))
            return
        end

        TM42.startMission(player, mission, playerModData)
        if not TM42.isMissionActive(mission.id, playerModData) then
            sendMissionRejected(player, historyRecord, mission.id, "accept_failed")
            return
        end

        -- A trava de trilha (se a missao for de profissao) vai junto no historico.
        historyRecord.completed = copyCompletedHistory(TM42.ensureCompletedTable(playerModData))
        historyRecord.state = sanitizeMissionState(
            player,
            playerModData,
            TM42.exportMissionState(player, playerModData),
            historyRecord.state
        )
        globalHistory[historyKey] = historyRecord
        if player.transmitModData then
            player:transmitModData()
        end
        sendSyncData(player, historyRecord)
        return
    end

    if command == "AbandonMission" then
        local missionID = args and args.missionID and tostring(args.missionID) or nil
        local mission = missionID and TM42.getMissionById(missionID) or nil
        if not mission then
            sendMissionRejected(player, historyRecord, missionID, "mission_not_found")
            return
        end

        if historyRecord.claims[mission.id] then
            sendMissionRejected(player, historyRecord, mission.id, "reward_delivery_pending")
            return
        end

        restoreAuthoritativeMissionState(player, playerModData, historyRecord)
        TM42.clearMissionStateForMission(playerModData, mission)
        -- Abandonar missao de trilha libera a escolha de trilha (a trava fica no historico).
        TM42.releaseTrailLockOnAbandon(playerModData, mission)
        historyRecord.completed = copyCompletedHistory(TM42.ensureCompletedTable(playerModData))
        historyRecord.state = removeMissionFromState(historyRecord.state, mission.id)
        globalHistory[historyKey] = historyRecord
        if player.transmitModData then
            player:transmitModData()
        end
        sendSyncData(player, historyRecord)
        return
    end

    if command == "RequestSync" then
        restoreAuthoritativeMissionState(player, playerModData, historyRecord)
        updateServerPassiveProgress(player, playerModData)
        saveCurrentActiveState(globalHistory, historyKey, historyRecord, player, playerModData)
        sendMissionCatalog(player)
        sendSyncData(player, historyRecord)
        if globalOnSync then
            globalOnSync(player)
        end
        if TM42.isMarketEnabled() then
            marketOnSync(player, historyKey)
        end
        if factionMissionOnSync then
            factionMissionOnSync(player)
        end
        return
    end

    if command == "SaveMissionState" then
        restoreAuthoritativeMissionState(player, playerModData, historyRecord)
        updateServerPassiveProgress(player, playerModData)
        historyRecord.state = sanitizeMissionState(player, playerModData, args and args.state or nil, historyRecord.state)
        globalHistory[historyKey] = historyRecord
        TM42.applyMissionState(player, playerModData, historyRecord.state)
        if player.transmitModData then
            player:transmitModData()
        end
        return
    end

    if command ~= "CompleteMission" or not args or not args.missionID then
        return
    end

    local mission = TM42.getMissionById(args.missionID)
    if not mission then
        return
    end

    restoreAuthoritativeMissionState(player, playerModData, historyRecord)

    if type(args.state) == "table" then
        local incomingState = sanitizeMissionState(player, playerModData, args.state, historyRecord.state)
        if #incomingState > 0 then
            historyRecord.state = incomingState
            TM42.applyMissionState(player, playerModData, historyRecord.state)
            globalHistory[historyKey] = historyRecord
        end
    end

    historyRecord.claims = type(historyRecord.claims) == "table" and historyRecord.claims or {}
    local rewardClaim = historyRecord.claims[mission.id]

    if not rewardClaim and not restoreMissionStateIfNeeded(player, playerModData, historyRecord, mission.id) then
        sendMissionRejected(player, historyRecord, mission.id, "active_mismatch")
        print("TM42: active mission mismatch for " .. historyKey .. " on " .. mission.id)
        return
    end
    updateServerPassiveProgress(player, playerModData)
    saveCurrentActiveState(globalHistory, historyKey, historyRecord, player, playerModData)

    local completedHistory = historyRecord.completed or {}
    if mission.isOneTime and completedHistory[mission.id] then
        sendMissionRejected(player, historyRecord, mission.id, "duplicate_completion")
        print("TM42: duplicate completion blocked for " .. historyKey .. " on " .. mission.id)
        return
    end

    if not rewardClaim and TM42.isMissionCoolingDown(playerModData, mission) then
        sendMissionRejected(player, historyRecord, mission.id, "cooldown")
        print("TM42: cooldown completion blocked for " .. historyKey .. " on " .. mission.id)
        return
    end

    local acceptedAt = TM42.getMissionAcceptedAt(playerModData, mission)
    local acceptedBeforeReset = acceptedAt and historyRecord.resetAt and acceptedAt <= historyRecord.resetAt
    if not rewardClaim and not TM42.isMissionUnlocked(playerModData, mission) and not acceptedBeforeReset then
        sendMissionRejected(player, historyRecord, mission.id, "locked")
        print("TM42: locked mission completion blocked for " .. historyKey .. " on " .. mission.id)
        return
    end

    if not rewardClaim and not TM42.isMissionReady(player, mission, playerModData) then
        sendMissionRejected(player, historyRecord, mission.id, "not_ready")
        local progress = TM42.getMissionProgressValue(player, mission, playerModData)
        print(
            "TM42: completion rejected as not ready for "
                .. historyKey
                .. " on "
                .. mission.id
                .. " ("
                .. tostring(progress)
                .. "/"
                .. tostring(mission.targetCount or 0)
                .. ")"
        )
        return
    end

    local resolvedRewards = rewardClaim and rewardClaim.rewards or TM42.resolveMissionRewards(mission)
    local coinReward = rewardClaim and rewardClaim.payment and rewardClaim.payment.amount
        or math.max(0, math.floor(tonumber(mission.coins) or 0))
    local xpPerk, xpAmount = TM42.getMissionXp(mission)
    local plan = TM42.getRewardPlan(mission)
    -- O que entregar: tudo que e "sempre" + a escolha do jogador (itens, moedas ou XP).
    local grant
    if rewardClaim then
        grant = { items = true, coins = rewardClaim.payCoins == true, xp = rewardClaim.payXp == true }
    else
        grant = TM42.resolveRewardGrant(plan, args and args.rewardChoice)
        if grant.items and #resolvedRewards == 0 then
            -- Itens invalidos: cai para a proxima opcao do grupo (moedas, depois XP).
            grant.items = nil
            if not grant.coins and not grant.xp then
                if plan.present.coins then
                    grant.coins = true
                elseif plan.present.xp then
                    grant.xp = true
                end
            end
        end
        if not plan.present.coins then grant.coins = nil end
        if not plan.present.xp then grant.xp = nil end
    end
    local giveItems = grant.items == true and #resolvedRewards > 0
    local giveCoins = grant.coins == true and coinReward > 0
    local giveXp = grant.xp == true and xpAmount > 0
    if not giveItems and not giveCoins and not giveXp then
        sendMissionRejected(player, historyRecord, mission.id, "no_valid_rewards")
        print("TM42: reward claim blocked because " .. tostring(mission.id) .. " has no valid rewards")
        return
    end

    if not rewardClaim and not TM42.consumeGatherRequiredItems(player, mission) then
        sendMissionRejected(player, historyRecord, mission.id, "required_item_consume_failed")
        print("TM42: required gather items could not be consumed for " .. historyKey .. " on " .. tostring(mission.id))
        return
    end

    if not rewardClaim and (giveItems or giveCoins) then
        rewardClaim = {
            rewards = giveItems and resolvedRewards or {},
            delivered = {},
            requiredItemsConsumed = mission.type ~= "gather" or mission.consumeRequiredItems == true,
            payCoins = giveCoins,
            payXp = giveXp
        }
        historyRecord.claims[mission.id] = rewardClaim
        globalHistory[historyKey] = historyRecord
    end

    if giveItems then
        local deliveredAll = giveMissionRewards(player, mission, resolvedRewards, rewardClaim)
        globalHistory[historyKey] = historyRecord
        applyAuthoritativeHistory(playerModData, historyRecord)
        if not deliveredAll then
            if player.transmitModData then
                player:transmitModData()
            end
            sendMissionRejected(player, historyRecord, mission.id, "reward_delivery_pending")
            print("TM42: reward delivery remains pending for " .. historyKey .. " on " .. mission.id)
            return
        end
    end

    if not giveCoins then
        finishPersonalReward(player, globalHistory, historyKey, historyRecord, mission, 0, giveXp, xpPerk, xpAmount)
        return
    end

    local rounds = historyRecord.walletRewardRounds
    local round = ((rounds and rounds[mission.id]) or 0) + 1
    local key = WalletRewards.key("personal", mission.id, round)
    local paymentClaim = rewardClaim
    WalletRewards.submit(player, paymentClaim, coinReward, key, function(paidCoins)
        if not WalletRewards.isOnline(player) or player:isDead() then return end
        local liveKey, liveRecord = getHistoryRecord(globalHistory, player)
        local currentClaim = liveRecord.claims[mission.id]
        if currentClaim and currentClaim.payment == paymentClaim.payment then
            finishPersonalReward(player, globalHistory, liveKey, liveRecord, mission, paidCoins, giveXp, xpPerk, xpAmount)
        end
    end, function(reason)
        reportWalletRewardPending(player, key, reason)
    end)
    local currentRecord = globalHistory[historyKey]
    if currentRecord == historyRecord then
        sendSyncData(player, historyRecord)
    end
end

-- Emboscada (reach + ambushCount): o servidor controla contagem, spawn e extermino.
local function findOnlinePlayerByKey(key)
    local players = getOnlinePlayers and getOnlinePlayers() or nil
    if not players then
        return nil
    end
    for i = 0, players:size() - 1 do
        local candidate = players:get(i)
        if candidate and candidate.getUsername and candidate:getUsername() == key then
            return candidate
        end
    end
    return nil
end

local function buildAmbushEnv(player, mission)
    local env = {}
    env.alive = function()
        return not (player.isDead and player:isDead())
    end
    env.atTarget = function()
        return TM42.isPlayerAtGotoTarget(player, mission)
    end
    env.distance = function()
        local dx = player:getX() - ((tonumber(mission.targetX) or 0) + 0.5)
        local dy = player:getY() - ((tonumber(mission.targetY) or 0) + 0.5)
        return math.sqrt(dx * dx + dy * dy)
    end
    env.spawn = function(spawnMission, count)
        return TM42.Ambush.spawnZombies(spawnMission, count)
    end
    -- Outros jogadores vivos (e visiveis) a ate AmbushNearbyRadius blocos deste jogador.
    env.nearbyPlayers = function()
        local online = getOnlinePlayers and getOnlinePlayers() or nil
        if not online then
            return 0
        end
        local px, py = player:getX(), player:getY()
        local pz = player.getZ and player:getZ() or 0
        local radius = TM42.AmbushNearbyRadius
        local count = 0
        for index = 0, online:size() - 1 do
            local other = online:get(index)
            if other and other ~= player and not (other.isDead and other:isDead())
                and not (other.isGhostMode and other:isGhostMode()) then
                local dx, dy = other:getX() - px, other:getY() - py
                local dz = (other.getZ and other:getZ() or 0) - pz
                -- Mesmo andar (quem esta em cima/embaixo nao conta); veiculo conta normal.
                if math.abs(dz) < 1 and dx * dx + dy * dy <= radius * radius then
                    count = count + 1
                end
            end
        end
        return count
    end
    env.send = function(command, args)
        sendServerCommand(player, TM42.Module, command, args)
    end
    env.complete = function(missionID)
        local globalHistory = getGlobalHistory()
        local historyKey, historyRecord = getHistoryRecord(globalHistory, player)
        local snapshot = type(historyRecord) == "table" and findMissionStateSnapshot(historyRecord.state, missionID) or nil
        if not snapshot then
            return
        end
        snapshot.progress = 1
        globalHistory[historyKey] = historyRecord
        local playerModData = TM42.getModData(player)
        if playerModData then
            TM42.applyMissionState(player, playerModData, historyRecord.state)
        end
        sendSyncData(player, historyRecord)
    end
    return env
end

-- Verificador de chegada das missoes "reach": a cada ~1s olha so os jogadores com
-- missao desse tipo ativa e grava a chegada no historico (persiste mesmo se sair do raio).
local REACH_SAMPLE_MS = 1000
local lastReachSampleMs = 0

local function onReachTick()
    if not isServer or not isServer() then
        return
    end

    local now = getTimestampMs and getTimestampMs() or 0
    if now - lastReachSampleMs < REACH_SAMPLE_MS then
        return
    end
    lastReachSampleMs = now

    local players = getOnlinePlayers and getOnlinePlayers() or nil
    if not players or players:size() == 0 then
        if TM42.Ambush.hasStates() then
            for key in pairs(TM42.Ambush.states) do
                TM42.Ambush.drop(key)
            end
        end
        return
    end

    local globalHistory = nil
    local ambushSeen = nil
    for i = 0, players:size() - 1 do
        local player = players:get(i)
        if player and player.getX and not (player.isDead and player:isDead()) then
            globalHistory = globalHistory or getGlobalHistory()
            local _, entry = TM42.resolveHistoryKey(globalHistory, player)
            local state = type(entry) == "table" and entry.state or nil
            if type(state) == "table" and #state > 0 and ensureMissionCatalogLoaded() and ensureMissionSystemReady(false) then
                for _, snapshot in ipairs(state) do
                    local mission = type(snapshot) == "table" and snapshot.missionID and TM42.getMissionById(snapshot.missionID) or nil
                    if mission and mission.type == "reach" and (tonumber(snapshot.progress) or 0) < 1 then
                        if TM42.isAmbushMission(mission) then
                            local key = player:getUsername()
                            ambushSeen = ambushSeen or {}
                            ambushSeen[key] = ambushSeen[key] or {}
                            ambushSeen[key][mission.id] = true
                            TM42.Ambush.tick(key, mission, buildAmbushEnv(player, mission), now)
                        elseif TM42.isPlayerAtGotoTarget(player, mission) then
                            snapshot.progress = 1
                        end
                    end
                end
            end
        end
    end

    -- Emboscadas de quem abandonou a missao, morreu ou saiu do servidor.
    for key, ambushState in pairs(TM42.Ambush.states) do
        if not ambushSeen or not ambushSeen[key] or not ambushSeen[key][ambushState.missionID] then
            local owner = findOnlinePlayerByKey(key)
            if owner then
                local reason = (owner.isDead and owner:isDead()) and "dead" or "abandoned"
                TM42.Ambush.cancel(key, { send = function(command, args)
                    sendServerCommand(owner, TM42.Module, command, args)
                end }, reason)
            else
                TM42.Ambush.drop(key)
            end
        end
    end
end

-- Conta as mortes dos zumbis da emboscada (qualquer jogador pode mata-los).
local function onAmbushZombieDead(zombie)
    if not isServer or not isServer() or not TM42.Ambush.hasStates() then
        return
    end
    TM42.Ambush.onZombieDead(zombie, function(key, ambushState)
        local owner = findOnlinePlayerByKey(key)
        if not owner then
            return nil
        end
        local mission = TM42.getMissionById(ambushState.missionID)
        if not mission then
            return nil
        end
        return buildAmbushEnv(owner, mission)
    end)
end

-- ---------------------------------------------------------------------------
-- Missao Global (cooperativa): uma meta unica para o servidor inteiro.
-- O estado fica no ModData do servidor (TM42.Global.ModDataKey). Todo jogador que
-- entra enquanto ela esta ativa participa; cada zumbi morto soma 1 e nada diminui.
-- Ao concluir, quem participou recebe a recompensa (online na hora, offline no login).
-- ---------------------------------------------------------------------------
local Global = TM42.Global
local globalDirty = false
local globalLastFlushMs = 0
local globalLastTickMs = 0
local countedGlobalDeaths = setmetatable({}, { __mode = "k" })

local function getGlobalStore()
    local store = ModData.getOrCreate(Global.ModDataKey)
    -- Formato antigo (uma missao so) vira a lista de missoes.
    Global.migrate(store)
    return store
end

local function globalNow()
    return TM42.getRealWorldTimestamp() or 0
end

local function globalClockMs()
    return getTimestampMs and getTimestampMs() or 0
end

local function playerGlobalKey(player)
    local key = TM42.resolveHistoryKey(getGlobalHistory(), player)
    return key
end

-- Visoes de TODAS as missoes Global para um jogador. sharedBySerial (opcional) e o cache do ranking.
local function buildGlobalSnapshots(store, key, sharedBySerial)
    local list = {}
    for _, mission in ipairs(Global.list(store)) do
        local shared = sharedBySerial and sharedBySerial[mission.serial] or nil
        local snapshot = Global.snapshot(Global.slot(mission), globalNow(), key, shared)
        if snapshot then
            list[#list + 1] = snapshot
        end
    end
    return list
end

local function sendGlobalTo(player, store, sharedBySerial, event, eventSerial)
    local snapshots = buildGlobalSnapshots(store, playerGlobalKey(player), sharedBySerial)
    sendServerCommand(player, TM42.Module, "GlobalSync", {
        snapshots = snapshots,
        none = #snapshots == 0,
        event = event,
        eventSerial = eventSerial
    })
end

-- Envia a visao atual (com os dados pessoais de cada um) para todos os jogadores online.
local function broadcastGlobal(event, eventSerial)
    local store = getGlobalStore()
    Global.refreshAll(store, globalNow())
    local sharedBySerial = {}
    for _, mission in ipairs(Global.list(store)) do
        sharedBySerial[mission.serial] = Global.buildShared(Global.slot(mission))
    end
    for _, entry in ipairs(getOnlinePlayerList()) do
        if entry.getUsername then
            sendGlobalTo(entry, store, sharedBySerial, event, eventSerial)
        end
    end
    globalDirty = false
    globalLastFlushMs = globalClockMs()
end

-- O jogador passa a participar de todas as missoes ativas.
local function joinGlobalPlayer(store, player)
    local username = player and player.getUsername and player:getUsername() or nil
    local key = playerGlobalKey(player)
    local joined = false
    for _, mission in ipairs(Global.list(store)) do
        if Global.join(Global.slot(mission), key, username) then
            joined = true
        end
    end
    if joined then
        globalDirty = true
    end
    return joined
end

-- Entrega a recompensa de UMA missao a um participante (itens primeiro; moedas so depois, uma vez).
-- Devolve true quando tudo foi entregue. Entrega parcial fica guardada para tentar de novo.
local function deliverGlobalReward(player, mission)
    if not mission or mission.status ~= "completed" or not player then
        return false
    end

    local globalHistory = getGlobalHistory()
    local historyKey = getHistoryRecord(globalHistory, player)
    local entry = mission.participants[historyKey]
    if not entry or entry.claimed == true then
        return false
    end

    local rewards = mission.rewards or {}
    entry.claim = type(entry.claim) == "table" and entry.claim or { delivered = {} }
    if #rewards > 0 then
        local deliveredAll = giveMissionRewards(player, { id = "global:" .. tostring(mission.serial) }, rewards, entry.claim)
        if not deliveredAll then
            print("TM42: global reward pending for " .. tostring(historyKey) .. " (items not fully delivered)")
            return false
        end
    end

    local coins = math.max(0, math.floor(tonumber(mission.coins) or 0))
    local function finish(paidCoins)
        entry.claimed = true
        entry.coinsPaid = paidCoins > 0
        entry.claim = nil
        if WalletRewards.isOnline(player) then
            sendServerCommand(player, TM42.Module, "GlobalReward",
                { coins = paidCoins, items = #rewards, serial = mission.serial })
            sendGlobalTo(player, getGlobalStore(), nil)
        end
        return true
    end

    if (coins > 0 or entry.claim.payment) and entry.coinsPaid ~= true then
        local key = WalletRewards.key("global", mission.serial, mission.startedAt)
        return WalletRewards.submit(player, entry.claim, coins, key, finish, function(reason)
            reportWalletRewardPending(player, key, reason)
        end)
    end
    return finish(coins)
end

-- A recompensa NAO e mais entregue sozinha: itens pesados podiam sobrecarregar (e matar) quem
-- estivesse longe de um lugar seguro. Cada participante resgata pelo botao (GlobalClaim).
local function onGlobalCompleted(mission)
    local serial = mission and mission.serial or nil
    broadcastGlobal("completed", serial)
    broadcastGlobal(nil)
end

-- Entrega de itens: tira do inventario so o que ainda falta e soma ao total da comunidade.
-- serial = missao escolhida (nil = todas as ativas, na ordem).
local function deliverGlobalItems(player, onlyType, serial)
    local store = getGlobalStore()
    if not player or not player.getUsername then
        return
    end

    local targets = {}
    if serial ~= nil then
        local mission = Global.findBySerial(store, serial)
        if mission then
            targets[1] = mission
        end
    else
        for _, mission in ipairs(Global.list(store)) do
            targets[#targets + 1] = mission
        end
    end
    if #targets == 0 then
        sendGlobalTo(player, store, nil)
        return
    end

    if #Global.refreshAll(store, globalNow()) > 0 then
        broadcastGlobal("expired")
    end

    joinGlobalPlayer(store, player)
    local key, name = playerGlobalKey(player), player:getUsername()
    local delivered, total = {}, 0
    local completedMissions = {}

    for _, mission in ipairs(targets) do
        if mission.status == "active" then
            local slot = Global.slot(mission)
            local completed = false
            for _, need in ipairs(mission.needs or {}) do
                if (onlyType == nil or need.type == onlyType) and not completed then
                    local remaining = Global.remainingNeed(mission, need.type)
                    if remaining > 0 then
                        local variants = need.variants ~= false
                        local owned = TM42.countInventoryItemsByType(player, need.type, variants)
                        local give = math.min(owned, remaining)
                        if give > 0 then
                            local removed = TM42.removeInventoryItemsByType(player, need.type, give, variants)
                            if removed > 0 then
                                local accepted, done = Global.deliver(slot, key, name, need.type, removed, globalNow())
                                if accepted > 0 then
                                    delivered[need.type] = (delivered[need.type] or 0) + accepted
                                    total = total + accepted
                                end
                                if done then completed = true end
                            end
                        end
                    end
                end
            end
            if completed then
                completedMissions[#completedMissions + 1] = mission
            end
        end
    end

    if total > 0 then
        globalDirty = true
        print("TM42: global delivery by " .. tostring(key) .. " total=" .. tostring(total))
    end
    sendServerCommand(player, TM42.Module, "GlobalDeliverResult", { total = total, delivered = delivered })
    if #completedMissions > 0 then
        for _, mission in ipairs(completedMissions) do
            onGlobalCompleted(mission)
        end
    else
        sendGlobalTo(player, store, nil)
    end
end

-- Conta a morte de cada zumbi em TODAS as missoes ativas com meta de zumbis (so jogadores; zumbis de
-- emboscada nao contam).
local function onGlobalZombieDead(zombie)
    if not isServer or not isServer() or not zombie or not zombie.getAttackedBy then
        return
    end

    local store = getGlobalStore()
    if #store.missions == 0 or countedGlobalDeaths[zombie] then
        return
    end

    local attacker = zombie:getAttackedBy()
    if not attacker or not attacker.getUsername then
        return
    end

    countedGlobalDeaths[zombie] = true
    if TM42.Ambush.isSpawned(zombie) then
        return
    end

    local key, name = playerGlobalKey(attacker), attacker:getUsername()
    local completedMissions = {}
    for _, mission in ipairs(store.missions) do
        if mission.status == "active" then
            local counted, completed = Global.addKill(Global.slot(mission), key, name, globalNow())
            if counted then
                globalDirty = true
            end
            if completed then
                completedMissions[#completedMissions + 1] = mission
            end
        end
    end
    for _, mission in ipairs(completedMissions) do
        onGlobalCompleted(mission)
    end
end

-- A cada ~1s: confere os prazos e envia os totais em lotes (no maximo a cada 5s).
local function onGlobalTick()
    if not isServer or not isServer() then
        return
    end

    local clock = globalClockMs()
    if clock - globalLastTickMs < 1000 then
        return
    end
    globalLastTickMs = clock

    local store = getGlobalStore()
    if #store.missions == 0 then
        return
    end

    if #Global.refreshAll(store, globalNow()) > 0 then
        broadcastGlobal("expired")
        return
    end
    if globalDirty and clock - globalLastFlushMs >= Global.SYNC_INTERVAL_MS then
        broadcastGlobal(nil)
    end
end

-- Jogador entrou (ou pediu sincronia): participa, recebe pendencias e a visao atual.
globalOnSync = function(player)
    local store = getGlobalStore()
    if #Global.refreshAll(store, globalNow()) > 0 then
        globalDirty = true
    end
    joinGlobalPlayer(store, player)
    -- Recompensa pendente fica esperando o jogador resgatar (sem entrega automatica ao entrar).
    sendGlobalTo(player, store, nil)
end

local function sendGlobalAdminResult(player, ok, reason, action)
    sendServerCommand(player, TM42.Module, "GlobalAdminResult", { ok = ok == true, reason = reason, action = action })
end

handleGlobalCommand = function(command, player, args)
    local store = getGlobalStore()

    if command == "GlobalRequest" then
        globalOnSync(player)
        print("TM42: global sync to " .. tostring(player.getUsername and player:getUsername() or "?")
            .. " missions=" .. tostring(#store.missions) .. " active=" .. tostring(Global.countActive(store)))
        return
    end

    if command == "GlobalDeliver" then
        local onlyType = type(args) == "table" and type(args.type) == "string" and args.type or nil
        local serial = type(args) == "table" and tonumber(args.serial) or nil
        deliverGlobalItems(player, onlyType, serial)
        return
    end

    if command == "GlobalClaim" then
        local serial = type(args) == "table" and tonumber(args.serial) or nil
        if serial ~= nil then
            deliverGlobalReward(player, Global.findBySerial(store, serial))
        else
            for _, mission in ipairs(store.missions) do
                deliverGlobalReward(player, mission)
            end
        end
        sendGlobalTo(player, store, nil)
        return
    end

    if not isMissionAdmin(player) then
        sendGlobalAdminResult(player, false, "not_authorized", command == "AdminGlobalStart" and "start" or "stop")
        return
    end

    if command == "AdminGlobalStart" then
        -- Cada inicio cria uma missao nova (ate o maximo ativo ao mesmo tempo); as outras continuam.
        local mission, reason = Global.startNew(store, args and args.def or nil, globalNow())
        if not mission then
            print("TM42: global start refused (" .. tostring(reason) .. "); stored=" .. tostring(#store.missions)
                .. " active=" .. tostring(Global.countActive(store)) .. " max=" .. tostring(Global.getMaxActive()))
            sendGlobalAdminResult(player, false, reason, "start")
            return
        end
        for _, entry in ipairs(getOnlinePlayerList()) do
            if entry.getUsername then
                joinGlobalPlayer(store, entry)
            end
        end
        broadcastGlobal("started", mission.serial)
        sendGlobalAdminResult(player, true, nil, "start")
        print("TM42: global mission " .. tostring(mission.serial) .. " started by " .. tostring(player.getUsername and player:getUsername() or "?")
            .. " (target=" .. tostring(mission.target) .. ", endsAt=" .. tostring(mission.endsAt) .. ")")
        return
    end

    if command == "AdminGlobalStop" then
        local removed
        if type(args) == "table" and args.all == true then
            removed = Global.stopAll(store) > 0
        else
            removed = Global.stopBySerial(store, type(args) == "table" and args.serial or nil)
        end
        broadcastGlobal("stopped")
        sendGlobalAdminResult(player, true, removed and nil or "none", "stop")
        print("TM42: global mission stopped by " .. tostring(player.getUsername and player:getUsername() or "?"))
        return
    end
end

-- ---------------------------------------------------------------------------
-- Missoes coletivas de faccao (reaproveita o motor da Missao Global: TM42.Global).
-- Cada faccao tem um estado por modelo (shared/TM42_FactionMissions.lua). Participa quem contribui
-- (mata zumbi ou entrega item). Ao concluir, quem contribuiu e AINDA esta na faccao recebe a recompensa
-- (online na hora, offline no login) e o mod Faccoes e avisado pela API (onFactionMissionCompleted).
-- ---------------------------------------------------------------------------
local FactionMissions = TM42.FactionMissions
local factionDirty = {}
local factionAnyDirty = false
local factionLastFlushMs = 0
local factionLastTickMs = 0
local countedFactionDeaths = setmetatable({}, { __mode = "k" })

local function getFactionRoot()
    return FactionMissions.ensureRoot(ModData.getOrCreate(FactionMissions.ModDataKey))
end

local function factionNameOf(player)
    if not player or not player.getUsername then
        return nil
    end
    return TM42.API.getPlayerFactionName(player)
end

local function markFactionDirty(faction)
    factionDirty[faction] = true
    factionAnyDirty = true
end

local function sendFactionMissionsTo(player, event)
    local faction = factionNameOf(player)
    local list = {}
    if faction then
        list = FactionMissions.listFor(getFactionRoot(), faction, globalNow(), playerGlobalKey(player))
    end
    sendServerCommand(player, TM42.Module, "FactionMissionSync", { faction = faction, missions = list, event = event })
end

-- Envia a visao atual para os membros online (de uma faccao, ou de todas quando onlyFaction = nil).
local function flushFactionMissions(event, onlyFaction)
    for _, entry in ipairs(getOnlinePlayerList()) do
        if entry.getUsername then
            local faction = factionNameOf(entry)
            if faction and (onlyFaction == nil or onlyFaction == faction) then
                sendFactionMissionsTo(entry, event)
            end
        end
    end
    if onlyFaction == nil then
        factionDirty = {}
    else
        factionDirty[onlyFaction] = nil
    end
    factionAnyDirty = false
    for _ in pairs(factionDirty) do
        factionAnyDirty = true
        break
    end
    factionLastFlushMs = globalClockMs()
end

-- Entrega a recompensa a um participante que ainda e membro da faccao da missao.
local function deliverFactionReward(player, faction, templateId)
    if factionNameOf(player) ~= faction then
        return false
    end
    local store = FactionMissions.getStore(getFactionRoot(), faction, templateId, globalNow(), false)
    local mission = store and Global.getMission(store) or nil
    if not mission or mission.status ~= "completed" then
        return false
    end

    local globalHistory = getGlobalHistory()
    local historyKey = getHistoryRecord(globalHistory, player)
    local entry = mission.participants[historyKey]
    if not entry or entry.claimed == true then
        return false
    end

    local rewards = mission.rewards or {}
    entry.claim = type(entry.claim) == "table" and entry.claim or { delivered = {} }
    if #rewards > 0 then
        local deliveredAll = giveMissionRewards(player,
            { id = "faction:" .. tostring(templateId) .. ":" .. tostring(mission.serial) }, rewards, entry.claim)
        if not deliveredAll then
            print("TM42: faction reward pending for " .. tostring(historyKey) .. " (items not fully delivered)")
            return false
        end
    end

    local coins = math.max(0, math.floor(tonumber(mission.coins) or 0))
    local function finish(paidCoins)
        entry.claimed = true
        entry.coinsPaid = paidCoins > 0
        entry.claim = nil
        if WalletRewards.isOnline(player) then
            sendServerCommand(player, TM42.Module, "FactionMissionReward",
                { id = templateId, coins = paidCoins, items = #rewards, factionXp = math.max(0, math.floor(tonumber(mission.factionXp) or 0)) })
            sendFactionMissionsTo(player)
        end
        return true
    end

    if (coins > 0 or entry.claim.payment) and entry.coinsPaid ~= true then
        local key = WalletRewards.key("faction", templateId, mission.serial, faction, mission.startedAt)
        return WalletRewards.submit(player, entry.claim, coins, key, finish, function(reason)
            reportWalletRewardPending(player, key, reason)
        end)
    end
    return finish(coins)
end

-- Avisa o mod Faccoes (uma unica vez por rodada) que a faccao concluiu a missao.
local function fireFactionMissionEvent(faction, templateId, store)
    local mission = Global.getMission(store)
    if not mission or mission.status ~= "completed" or mission.eventFired == true then
        return
    end
    mission.eventFired = true
    local participants = {}
    for key, entry in pairs(mission.participants) do
        participants[#participants + 1] = { key = key, name = entry.name }
    end
    table.sort(participants, function(a, b) return tostring(a.key) < tostring(b.key) end)
    if TM42.API and TM42.API.fireFactionMissionCompleted then
        TM42.API.fireFactionMissionCompleted({
            faction = faction,
            missionID = templateId,
            serial = mission.serial,
            title = mission.title,
            xp = math.max(0, math.floor(tonumber(mission.factionXp) or 0)),
            coins = math.max(0, math.floor(tonumber(mission.coins) or 0)),
            participants = participants
        })
    end
    print("TM42: faction mission completed faction=" .. tostring(faction) .. " mission=" .. tostring(templateId)
        .. " participants=" .. tostring(#participants))
end

local function onFactionMissionCompleted(faction, templateId, store)
    markFactionDirty(faction)
    for _, entry in ipairs(getOnlinePlayerList()) do
        if entry.getUsername and factionNameOf(entry) == faction
            and Global.getPending(store, playerGlobalKey(entry)) then
            deliverFactionReward(entry, faction, templateId)
        end
    end
    fireFactionMissionEvent(faction, templateId, store)
    flushFactionMissions("completed", faction)
end

local function sendFactionAdminResult(player, ok, reason, action, id)
    sendServerCommand(player, TM42.Module, "FactionMissionAdminResult",
        { ok = ok == true, reason = reason, action = action, id = id })
end

local function sendFactionTemplates(player)
    sendServerCommand(player, TM42.Module, "FactionMissionTemplates",
        { templates = FactionMissions.listTemplates(getFactionRoot()) })
end

-- Entrega de itens para a missao da faccao (tira so o que ainda falta; nunca passa da meta).
local function deliverFactionItems(player, templateId, onlyType)
    local faction = factionNameOf(player)
    if not faction then
        sendServerCommand(player, TM42.Module, "FactionMissionDeliverResult", { total = 0, reason = "no_faction", id = templateId })
        return
    end
    local store = FactionMissions.getStore(getFactionRoot(), faction, templateId, globalNow(), true)
    local mission = store and Global.getMission(store) or nil
    if not mission then
        sendServerCommand(player, TM42.Module, "FactionMissionDeliverResult", { total = 0, reason = "no_mission", id = templateId })
        return
    end
    if Global.refresh(store, globalNow()) then
        markFactionDirty(faction)
        flushFactionMissions("expired", faction)
        return
    end
    if mission.status ~= "active" then
        sendFactionMissionsTo(player)
        return
    end

    local key, name = playerGlobalKey(player), player:getUsername()
    local delivered, total, completed = {}, 0, false

    for _, need in ipairs(mission.needs or {}) do
        if (onlyType == nil or need.type == onlyType) and not completed then
            local remaining = Global.remainingNeed(mission, need.type)
            if remaining > 0 then
                local variants = need.variants ~= false
                local owned = TM42.countInventoryItemsByType(player, need.type, variants)
                local give = math.min(owned, remaining)
                if give > 0 then
                    local removed = TM42.removeInventoryItemsByType(player, need.type, give, variants)
                    if removed > 0 then
                        local accepted, done = Global.deliver(store, key, name, need.type, removed, globalNow())
                        if accepted > 0 then
                            delivered[need.type] = accepted
                            total = total + accepted
                        end
                        if done then completed = true end
                    end
                end
            end
        end
    end

    if total > 0 then
        markFactionDirty(faction)
        print("TM42: faction delivery by " .. tostring(key) .. " faction=" .. tostring(faction) .. " total=" .. tostring(total))
    end
    sendServerCommand(player, TM42.Module, "FactionMissionDeliverResult", { total = total, delivered = delivered, id = templateId })
    if completed then
        onFactionMissionCompleted(faction, templateId, store)
    else
        sendFactionMissionsTo(player)
    end
end

-- Conta a morte de cada zumbi para as missoes da faccao do atacante (zumbis de emboscada nao contam).
local function onFactionZombieDead(zombie)
    if not isServer or not isServer() or not zombie or not zombie.getAttackedBy then
        return
    end
    local root = getFactionRoot()
    if #root.order == 0 or countedFactionDeaths[zombie] then
        return
    end
    local attacker = zombie:getAttackedBy()
    if not attacker or not attacker.getUsername then
        return
    end
    local faction = factionNameOf(attacker)
    if not faction then
        return
    end

    countedFactionDeaths[zombie] = true
    if TM42.Ambush.isSpawned(zombie) then
        return
    end

    local key, name, now = playerGlobalKey(attacker), attacker:getUsername(), globalNow()
    for _, id in ipairs(root.order) do
        local store = FactionMissions.getStore(root, faction, id, now, true)
        if store then
            local counted, completed = Global.addKill(store, key, name, now)
            if counted then
                markFactionDirty(faction)
            end
            if completed then
                onFactionMissionCompleted(faction, id, store)
            end
        end
    end
end

-- A cada ~1s: envia em lotes (no maximo a cada 5s) e reenvia eventos de conclusao que ficaram pendentes.
local function onFactionMissionTick()
    if not isServer or not isServer() then
        return
    end
    local clock = globalClockMs()
    if clock - factionLastTickMs < 1000 then
        return
    end
    factionLastTickMs = clock

    if factionAnyDirty and clock - factionLastFlushMs >= Global.SYNC_INTERVAL_MS then
        flushFactionMissions(nil)
    end
    if clock - factionLastFlushMs >= Global.SYNC_INTERVAL_MS * 6 then
        factionLastFlushMs = clock
        FactionMissions.forEachStore(getFactionRoot(), function(faction, id, store)
            local mission = Global.getMission(store)
            if mission and mission.status == "completed" and mission.eventFired ~= true then
                fireFactionMissionEvent(faction, id, store)
            end
        end)
    end
end

-- Jogador entrou (ou pediu sincronia): recebe recompensas pendentes e a visao atual.
factionMissionOnSync = function(player)
    local faction = factionNameOf(player)
    if not faction then
        sendFactionMissionsTo(player)
        return
    end
    local root = getFactionRoot()
    local key = playerGlobalKey(player)
    for _, id in ipairs(root.order) do
        local store = FactionMissions.getStore(root, faction, id, globalNow(), true)
        if store then
            if Global.refresh(store, globalNow()) then
                markFactionDirty(faction)
            end
            if Global.getMission(store) and Global.getPending(store, key) then
                deliverFactionReward(player, faction, id)
            end
        end
    end
    sendFactionMissionsTo(player)
end

handleFactionMissionCommand = function(command, player, args)
    args = type(args) == "table" and args or {}

    if command == "FactionMissionRequest" then
        factionMissionOnSync(player)
        return
    end

    if command == "FactionMissionDeliver" then
        deliverFactionItems(player, type(args.id) == "string" and args.id or nil,
            type(args.type) == "string" and args.type or nil)
        return
    end

    if command == "FactionMissionClaim" then
        local faction = factionNameOf(player)
        if faction and type(args.id) == "string" then
            deliverFactionReward(player, faction, args.id)
        end
        sendFactionMissionsTo(player)
        return
    end

    if not isMissionAdmin(player) then
        sendFactionAdminResult(player, false, "not_authorized", command, nil)
        return
    end

    local root = getFactionRoot()

    if command == "AdminFactionMissionList" then
        sendFactionTemplates(player)
        return
    end

    if command == "AdminFactionMissionSave" then
        local id, reason = FactionMissions.saveTemplate(root, args.def, type(args.id) == "string" and args.id or nil, globalNow())
        if not id then
            sendFactionAdminResult(player, false, reason, "save", nil)
            return
        end
        sendFactionAdminResult(player, true, nil, "save", id)
        sendFactionTemplates(player)
        flushFactionMissions("template", nil)
        print("TM42: faction mission template saved id=" .. tostring(id) .. " by "
            .. tostring(player.getUsername and player:getUsername() or "?"))
        return
    end

    if command == "AdminFactionMissionRemove" or command == "AdminFactionMissionReset" then
        local id = type(args.id) == "string" and args.id or nil
        local done
        if command == "AdminFactionMissionRemove" then
            done = id and FactionMissions.removeTemplate(root, id)
        else
            done = id and FactionMissions.resetTemplate(root, id)
        end
        local action = command == "AdminFactionMissionRemove" and "remove" or "reset"
        sendFactionAdminResult(player, done == true, done and nil or "unknown_template", action, id)
        sendFactionTemplates(player)
        flushFactionMissions("template", nil)
        print("TM42: faction mission template " .. action .. " id=" .. tostring(id) .. " by "
            .. tostring(player.getUsername and player:getUsername() or "?"))
        return
    end
end

Events.OnTick.Add(onReachTick)
Events.OnTick.Add(onGlobalTick)
Events.OnTick.Add(onFactionMissionTick)

Events.OnClientCommand.Add(onClientCommand)
Events.OnZombieDead.Add(onZombieDead)
Events.OnZombieDead.Add(onAmbushZombieDead)
Events.OnZombieDead.Add(onGlobalZombieDead)
Events.OnZombieDead.Add(onFactionZombieDead)
Events.OnZombieCreate.Add(function(zombie) countedZombieDeaths[zombie] = nil; countedGlobalDeaths[zombie] = nil; countedFactionDeaths[zombie] = nil end)
Events.OnInitGlobalModData.Add(onInitGlobalModData)
Events.OnServerStarted.Add(function()
    ensureMissionCatalogLoaded()
end)

-- ---------------------------------------------------------------------------
-- API publica (servidor): saldo, pagar e creditar moedas. Ver shared/TM42_API.lua.
-- O servidor e a autoridade: o cliente nunca chama estas funcoes diretamente.
-- Nao grava historico novo nem muda o formato do que ja e salvo (so record.wallet).
-- ---------------------------------------------------------------------------
do
    local API = TM42.API

    local function isUsablePlayer(player)
        return player ~= nil and type(player) ~= "number" and type(player) ~= "string"
            and player.getUsername ~= nil
    end

    -- Saldo autoritativo, sem criar nem normalizar registro (so leitura).
    function API.getBalance(player)
        if not isUsablePlayer(player) then
            return 0
        end
        local _, entry = TM42.resolveHistoryKey(getGlobalHistory(), player)
        if type(entry) ~= "table" then
            return 0
        end
        return math.max(0, math.floor(tonumber(entry.wallet) or 0))
    end

    function API.canAfford(player, amount)
        if not API.isValidAmount(amount) or not isUsablePlayer(player) then
            return false
        end
        return API.getBalance(player) >= amount
    end

    -- Debita moedas. Tudo ou nada. Devolve: true, nil, novoSaldo
    -- ou false, motivo[, saldo]. Motivos: invalid_player, invalid_amount, insufficient.
    function API.debit(player, amount, reason)
        if not isUsablePlayer(player) then
            return false, "invalid_player"
        end
        if not API.isValidAmount(amount) then
            return false, "invalid_amount"
        end

        local globalHistory = getGlobalHistory()
        local historyKey, record = getHistoryRecord(globalHistory, player)
        local balance = math.max(0, math.floor(tonumber(record.wallet) or 0))
        if balance < amount then
            return false, "insufficient", balance
        end

        record.wallet = balance - amount
        pushWalletToPlayer(globalHistory, historyKey, record, player)
        print("TM42: api debit key=" .. tostring(historyKey) .. " amount=" .. tostring(amount)
            .. " reason=" .. API.cleanReason(reason) .. " balance=" .. tostring(record.wallet))
        return true, nil, record.wallet
    end

    -- Credita moedas. Tudo ou nada: se passar de MAX_WALLET, recusa sem pagar parcial.
    -- Devolve: true, nil, novoSaldo ou false, motivo[, saldo].
    -- Motivos: invalid_player, invalid_amount, wallet_full.
    function API.credit(player, amount, reason)
        if not isUsablePlayer(player) then
            return false, "invalid_player"
        end
        if not API.isValidAmount(amount) then
            return false, "invalid_amount"
        end

        local globalHistory = getGlobalHistory()
        local historyKey, record = getHistoryRecord(globalHistory, player)
        local balance = math.max(0, math.floor(tonumber(record.wallet) or 0))
        if balance + amount > TM42.MAX_WALLET then
            return false, "wallet_full", balance
        end

        record.wallet = balance + amount
        pushWalletToPlayer(globalHistory, historyKey, record, player)
        print("TM42: api credit key=" .. tostring(historyKey) .. " amount=" .. tostring(amount)
            .. " reason=" .. API.cleanReason(reason) .. " balance=" .. tostring(record.wallet))
        return true, nil, record.wallet
    end
end
