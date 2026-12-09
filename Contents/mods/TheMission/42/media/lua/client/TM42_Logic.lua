-- TheMission - logica cliente: progresso local, comandos, sync e acoes do jogador.
-- O servidor continua autoritativo no MP; este arquivo cuida da resposta imediata e SP.
require "TM42_Config"
require "TM42_RewardDelivery"
require "TM42_MissionItems"
require "TM42_MissionCatalog"
require "TM42_Wallet"
require "TM42_Market"
require "TM42_Global"

TM42 = TM42 or {}

local clientState = {
    ticker = 0,
    activeMissionIDs = {},
    readyMissionIDs = {},
    lastPersistSignature = nil,
    lastPersistAtMs = 0
}

local PERSIST_THROTTLE_MS = 10000

-- Initial multiplayer sync. OnCreatePlayer fires on the client while the server may not have
-- registered the player on the connection yet; GameServer.receiveClientCommand then drops the
-- packet ("player is null") and the RequestSync sent from OnCreatePlayer never arrives. Built-in
-- missions still show (they come from the files), but admin-created missions only reach the
-- client through the server catalog, so they stayed invisible to regular players. The request is
-- repeated until the server answers with MissionCatalogSync/SyncData.
local SYNC_RETRY_FIRST_MS = 3000
local SYNC_RETRY_INTERVAL_MS = 5000
local SYNC_RETRY_MAX_ATTEMPTS = 24
local syncState = {
    acknowledged = false,
    catalogReceived = false,
    stateReceived = false,
    lastSyncRevision = -1,
    attempts = 0,
    nextRequestAtMs = 0
}

-- Funcao auxiliar 'nowMs' usada pelo fluxo do TheMission.
local function nowMs()
    if getTimestampMs then
        return getTimestampMs()
    end
    if getTimestamp then
        return getTimestamp() * 1000
    end
    return os.time() * 1000
end

-- Remove ou limpa estado temporario/permanente ligado as missoes.
local function resetClientState()
    clientState.ticker = 0
    clientState.activeMissionIDs = {}
    clientState.readyMissionIDs = {}
    clientState.lastPersistSignature = nil
    clientState.lastPersistAtMs = 0
end

-- Garante que o estado necessario exista antes de continuar o fluxo.
local function ensureMissionSystemReady(forceRebuild)
    if not TM42 or not TM42.ensureRegistryReady or not TM42.rebuildMissionRegistry then
        resetClientState()
        return false
    end

    local ready = forceRebuild and TM42.rebuildMissionRegistry(true) or TM42.ensureRegistryReady()
    if ready then
        return true
    end

    resetClientState()
    return false
end

-- Executa 'safeTransmit' com protecoes para evitar erro fatal quando API/item/container falha.
local function safeTransmit(player)
    -- MP mission state travels through validated commands. Sending the entire
    -- character modData also overwrote the server's kill baselines.
    if not isClient() and player and player.transmitModData then
        player:transmitModData()
    end
end

-- Funcao auxiliar 'notify' usada pelo fluxo do TheMission.
local function notify(player, tone, textKey, ...)
    if not player or not textKey then
        return
    end

    local text = getText(textKey, ...)
    if not text or text == "" then
        return
    end

    if HaloTextHelper then
        if tone == "good" and HaloTextHelper.addGoodText then
            HaloTextHelper.addGoodText(player, text)
            return
        end
        if tone == "bad" and HaloTextHelper.addBadText then
            HaloTextHelper.addBadText(player, text)
            return
        end
        if HaloTextHelper.addText then
            HaloTextHelper.addText(player, text)
            return
        end
    end

    if player.HaloText then
        player:HaloText(text, 255, 255, 255)
    end
end

-- Atualiza listas, cache, UI ou registro de missoes com os dados atuais.
local function refreshUI()
    if TM42.refreshUIState and ensureMissionSystemReady(false) then
        TM42.refreshUIState()
    end
end

-- Verifica uma condicao e devolve true/false para controlar a regra da missao.
local function isLocalPlayerSafe(player)
    if not player then
        return false
    end

    if player.isLocalPlayer then
        local ok, result = pcall(function()
            return player:isLocalPlayer()
        end)
        if ok then
            return result == true
        end
    end

    local ok, localPlayer = pcall(getPlayer)
    if ok and localPlayer then
        return player == localPlayer
    end

    return false
end

-- Executa uma acao de gameplay da missao, como aceitar, concluir, entregar ou consumir itens.
local function dropMissionItem(square, itemType, offsetX, offsetY)
    if not square or not itemType then
        return false
    end

    local worldItem = nil
    local item = instanceItem and instanceItem(itemType) or nil
    if item then
        worldItem = square:AddWorldInventoryItem(item, offsetX, offsetY, 0, false)
    else
        worldItem = square:AddWorldInventoryItem(itemType, offsetX, offsetY, 0)
    end

    return worldItem ~= nil
end

-- Verifica uma condicao e devolve true/false para controlar a regra da missao.
local function hasTableEntries(tbl)
    if type(tbl) ~= "table" then
        return false
    end

    for _ in pairs(tbl) do
        return true
    end

    return false
end

-- Garante que o estado necessario exista antes de continuar o fluxo.
local function ensureTrackerVisible(player, modData, forceOpen)
    if not TM42_MiniTracker or not TM42_MiniTracker.open then
        return
    end

    if not ensureMissionSystemReady(false) then
        return
    end

    player = player or getPlayer()
    if not player then
        return
    end

    modData = modData or TM42.getModData(player)
    if modData and TM42.hasAnyActiveMission(modData) then
        if TM42_MiniTracker.instance and TM42_MiniTracker.instance.javaObject then
            if TM42_MiniTracker.refresh then
                TM42_MiniTracker.refresh()
            end
        else
            TM42_MiniTracker.open(forceOpen)
        end
        return
    end

    if TM42_MiniTracker.refresh then
        TM42_MiniTracker.refresh()
    end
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
            state[#state + 1] = {
                missionID = tostring(snapshot.missionID),
                progress = math.max(0, tonumber(snapshot.progress) or 0),
                startKills = tonumber(snapshot.startKills),
                startHours = tonumber(snapshot.startHours),
                lastX = tonumber(snapshot.lastX),
                lastY = tonumber(snapshot.lastY),
                killProgress = math.max(0, tonumber(snapshot.killProgress) or 0),
                distanceProgress = math.max(0, tonumber(snapshot.distanceProgress or snapshot.progress) or 0),
                acceptedAt = tonumber(snapshot.acceptedAt) or TM42.getRealWorldTimestamp()
            }
        end
    end

    return state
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
            revision = 0,
            savedAt = 0
        }
    end

    local record
    if type(entry.completed) == "table" or entry.resetAt ~= nil or type(entry.state) == "table" then
        record = {
            completed = copyCompletedHistory(entry.completed),
            resetAt = tonumber(entry.resetAt) or now,
            cooldowns = TM42.copyRefillCooldowns(entry.cooldowns),
            state = copyMissionState(entry.state),
            revision = math.max(0, math.floor(tonumber(entry.revision) or 0)),
            savedAt = math.max(0, math.floor(tonumber(entry.savedAt) or 0)),
            claims = type(entry.claims) == "table" and entry.claims or {}
        }
    else
        record = {
            completed = copyCompletedHistory(entry),
            resetAt = now,
            cooldowns = {},
            state = {},
            revision = 0,
            savedAt = 0
        }
    end

    if TM42.shouldResetCompletedMissions(record.resetAt, now) then
        record.completed = TM42.keepPermanentCompleted(record.completed)
        record.resetAt = now
    end

    return record
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
local function getLocalHistoryRecord(player, createIfMissing)
    if isClient() then
        return nil, nil, nil
    end

    local globalHistory = ModData.getOrCreate(TM42.GlobalHistoryKey)
    local historyKey, historyEntry = TM42.resolveHistoryKey(globalHistory, player)
    local existed = type(historyEntry) == "table"
    if not existed and createIfMissing == false then
        return globalHistory, historyKey, nil, false
    end

    local record = normalizeHistoryRecord(historyEntry)
    globalHistory[historyKey] = record
    return globalHistory, historyKey, record, existed
end

-- Monta uma estrutura usada posteriormente pelo sistema de missoes.
local function buildStateSignatureFromState(state)
    if type(state) ~= "table" or #state == 0 then
        return ""
    end

    local parts = {}
    for _, snapshot in ipairs(state) do
        if type(snapshot) == "table" and snapshot.missionID then
            parts[#parts + 1] = table.concat({
                tostring(snapshot.missionID),
                tostring(math.floor((tonumber(snapshot.progress) or 0) * 100 + 0.5)),
                tostring(math.floor((tonumber(snapshot.killProgress) or 0) * 100 + 0.5)),
                tostring(math.floor((tonumber(snapshot.distanceProgress) or 0) * 100 + 0.5)),
                tostring(tonumber(snapshot.acceptedAt) or 0)
            }, ":")
        end
    end

    table.sort(parts)
    return table.concat(parts, "|")
end

-- Atualiza listas, cache, UI ou registro de missoes com os dados atuais.
local function updatePersistSignature(player, modData)
    clientState.lastPersistSignature = buildStateSignatureFromState(TM42.exportMissionState(player, modData))
end

-- Sincroniza, salva, aplica ou restaura estado entre cliente, servidor e modData.
local function saveLocalHistory(player, modData, state)
    local globalHistory, historyKey, historyRecord = getLocalHistoryRecord(player)
    if not globalHistory or not historyKey or not historyRecord or not modData then
        return
    end

    historyRecord.completed = copyCompletedHistory(TM42.ensureCompletedTable(modData))
    historyRecord.resetAt = tonumber(modData[TM42.Keys.completedResetAt]) or historyRecord.resetAt or TM42.getRealWorldTimestamp()
    historyRecord.cooldowns = TM42.copyRefillCooldowns(TM42.ensureRefillCooldowns(modData))
    historyRecord.state = copyMissionState(state)
    historyRecord.claims = modData[TM42.Keys.rewardClaims] or {}
    historyRecord.revision = math.max(0, math.floor(tonumber(modData[TM42.Keys.persistenceRevision]) or 0))
    historyRecord.savedAt = math.max(0, math.floor(tonumber(modData[TM42.Keys.persistenceSavedAt]) or 0))
    globalHistory[historyKey] = historyRecord

    if ModData and ModData.add then
        ModData.add(TM42.GlobalHistoryKey, globalHistory)
    end
end

-- Sincroniza, salva, aplica ou restaura estado entre cliente, servidor e modData.
local function persistMissionState(player, modData, force)
    if not player or not modData or not ensureMissionSystemReady(false) then
        return
    end

    if isClient() and not syncState.acknowledged then return end

    local state = TM42.exportMissionState(player, modData)
    local signature = buildStateSignatureFromState(state)
    if not force and signature == clientState.lastPersistSignature then
        return
    end

    local currentMs = nowMs()
    if not force and currentMs - (tonumber(clientState.lastPersistAtMs) or 0) < PERSIST_THROTTLE_MS then
        return
    end

    clientState.lastPersistSignature = signature
    clientState.lastPersistAtMs = currentMs

    local revisionKey = TM42.Keys.persistenceRevision
    local savedAtKey = TM42.Keys.persistenceSavedAt
    modData[revisionKey] = math.max(0, math.floor(tonumber(modData[revisionKey]) or 0)) + 1
    modData[savedAtKey] = TM42.getRealWorldTimestamp()

    if isClient() then
        sendClientCommand(player, TM42.Module, "SaveMissionState", { state = state })
        return
    end

    saveLocalHistory(player, modData, state)
end

-- Sincroniza, salva, aplica ou restaura estado entre cliente, servidor e modData.
local function restoreLocalHistory(player, modData)
    local _, _, historyRecord, existed = getLocalHistoryRecord(player, false)
    if not modData then
        return
    end

    local playerState = TM42.exportMissionState(player, modData)
    local playerCompleted = TM42.ensureCompletedTable(modData)
    local playerCooldowns = TM42.ensureRefillCooldowns(modData)

    -- A missing GlobalModData entry is not an empty authoritative save. This
    -- happens on older saves and was the cause of valid player data being reset.
    if not existed or not historyRecord then
        persistMissionState(player, modData, true)
        safeTransmit(player)
        updatePersistSignature(player, modData)
        return
    end

    local playerRevision = math.max(0, math.floor(tonumber(modData[TM42.Keys.persistenceRevision]) or 0))
    local historyRevision = math.max(0, math.floor(tonumber(historyRecord.revision) or 0))
    local playerHasData = #playerState > 0 or hasTableEntries(playerCompleted) or hasTableEntries(playerCooldowns)
    local historyHasData = #(historyRecord.state or {}) > 0
        or hasTableEntries(historyRecord.completed)
        or hasTableEntries(historyRecord.cooldowns)

    -- Player modData is saved with the character and is the primary SP source.
    -- GlobalModData only wins when it has a newer explicit revision, or when it
    -- is the sole legacy source containing mission data.
    local restoreHistory = historyRevision > playerRevision
        or (historyRevision == playerRevision and not playerHasData and historyHasData)

    if not restoreHistory then
        -- Preserve completion flags that may only exist in a legacy mirror.
        for missionID, completed in pairs(historyRecord.completed or {}) do
            if completed == true then
                playerCompleted[missionID] = true
            end
        end
        persistMissionState(player, modData, true)
        safeTransmit(player)
        updatePersistSignature(player, modData)
        return
    end

    TM42.replaceCompletedHistory(modData, historyRecord.completed, historyRecord.resetAt)
    TM42.replaceRefillCooldowns(modData, historyRecord.cooldowns)
    TM42.applyMissionState(player, modData, historyRecord.state)
    modData[TM42.Keys.rewardClaims] = historyRecord.claims or {}
    local pendingClaims = {}
    for missionID in pairs(modData[TM42.Keys.rewardClaims]) do pendingClaims[missionID] = true end
    modData[TM42.Keys.pendingRewardClaims] = pendingClaims
    modData[TM42.Keys.persistenceRevision] = historyRevision
    modData[TM42.Keys.persistenceSavedAt] = math.max(0, math.floor(tonumber(historyRecord.savedAt) or 0))
    safeTransmit(player)
    updatePersistSignature(player, modData)
end

-- Sincroniza, salva, aplica ou restaura estado entre cliente, servidor e modData.
local function syncClientMissionState(player)
    if not ensureMissionSystemReady(false) then
        resetClientState()
        return
    end

    local activeMissionIDs = {}
    local readyMissionIDs = {}
    local modData = TM42.getModData(player)

    if modData and player then
        for _, mission in ipairs(TM42.getActiveMissions(modData)) do
            activeMissionIDs[mission.id] = true
            readyMissionIDs[mission.id] = TM42.isMissionReady(player, mission, modData)
        end
    end

    clientState.activeMissionIDs = activeMissionIDs
    clientState.readyMissionIDs = readyMissionIDs
end

-- Sincroniza, salva, aplica ou restaura estado entre cliente, servidor e modData.
local function sendSyncRequest(player)
    if isClient() and player then
        sendClientCommand(player, TM42.Module, "RequestSync", {})
        syncState.attempts = syncState.attempts + 1
        syncState.nextRequestAtMs = nowMs() + (syncState.attempts <= 1 and SYNC_RETRY_FIRST_MS or SYNC_RETRY_INTERVAL_MS)
    end
end

local function markServerSyncReceived(part)
    if part == "catalog" then syncState.catalogReceived = true end
    if part == "state" then syncState.stateReceived = true end
    syncState.acknowledged = syncState.catalogReceived and syncState.stateReceived
end

local function resetSyncState()
    syncState.acknowledged = false
    syncState.catalogReceived = false
    syncState.stateReceived = false
    syncState.pendingState = nil
    syncState.lastSyncRevision = -1
    syncState.attempts = 0
    syncState.nextRequestAtMs = 0
end

-- Re-sends RequestSync while the server has not answered yet (see SYNC_RETRY_* above).
local function retryInitialSyncIfNeeded(player)
    if not isClient() or not player or syncState.acknowledged then
        return
    end
    if syncState.attempts >= SYNC_RETRY_MAX_ATTEMPTS then
        return
    end
    if nowMs() < (tonumber(syncState.nextRequestAtMs) or 0) then
        return
    end
    sendSyncRequest(player)
end

function TM42.isServerSyncAcknowledged()
    return syncState.acknowledged == true
end

-- Adiciona uma entrada ao estado, lista, UI ou inventario relacionado a missao.
local function addItemToInventoryOrDrop(player, itemType, count, mission)
    if not player or not itemType or not TM42.isValidItemType(itemType) then
        return false, false, 0
    end

    if TM42.shouldDropRewardOnGround and TM42.shouldDropRewardOnGround(itemType, count) then
        local total = count or 1
        local delivered = 0
        for _ = 1, total do
            local square = player:getCurrentSquare()
            if square and dropMissionItem(square, itemType, 0.5, 0.5) then
                delivered = delivered + 1
            end
        end

        return delivered == total, delivered > 0, delivered
    end

    if TM42.giveRewardToInventory then
        local deliveredAll, deliveredAny, deliveredCount = TM42.giveRewardToInventory(player, itemType, count, mission)
        if deliveredAll or deliveredAny then
            return deliveredAll, deliveredAny, deliveredCount
        end
    end

    if TM42.isPackedRewardType and TM42.isPackedRewardType(itemType, count) then
        print("TM42: packed reward delivery failed for " .. tostring(itemType) .. " x" .. tostring(count or 1))
        return false, false
    end

    local total = count or 1
    local delivered = 0
    for _ = 1, total do
        local item = player:getInventory():AddItem(itemType)
        if not item then
            local square = player:getCurrentSquare()
            if square then
                if dropMissionItem(square, itemType, 0.5, 0.5) then delivered = delivered + 1 end
            end
        else
            delivered = delivered + 1
        end
    end

    return delivered == total, delivered > 0, delivered
end

-- XP enviado pelo servidor (que ja somou no personagem dele): avisa na tela e confere se chegou aqui.
function TM42.deliverServerXp(player, args)
    local amount = tonumber(args.amount)
    if not player or not amount or amount <= 0 then
        return false
    end
    if not TM42.reconcileXp(player, args.perk, tonumber(args.target)) then
        print("TM42: could not verify XP perk=" .. tostring(args.perk) .. " amount=" .. tostring(amount))
        return false
    end
    local displayAmount = math.floor(amount * 100 + 0.5) / 100
    notify(player, "good", "IGUI_TM42_Halo_Xp", tostring(displayAmount), TM42.getPerkDisplayName(args.perk))
    return true
end

-- Entrega o XP da missao ao personagem local e avisa na tela.
function TM42.deliverXp(player, perkId, amount)
    amount = TM42.sanitizeXpAmount(amount)
    if not player or amount <= 0 then
        return false
    end
    if not TM42.applyXp(player, perkId, amount) then
        print("TM42: could not apply XP perk=" .. tostring(perkId) .. " amount=" .. tostring(amount))
        return false
    end
    notify(player, "good", "IGUI_TM42_Halo_Xp", tostring(amount), TM42.getPerkDisplayName(perkId))
    return true
end

-- Executa uma acao de gameplay da missao, como aceitar, concluir, entregar ou consumir itens.
local function giveSinglePlayerRewards(player, mission, grant)
    local modData = TM42.getModData(player)
    local claims = modData[TM42.Keys.rewardClaims]
    if type(claims) ~= "table" then
        claims = {}
        modData[TM42.Keys.rewardClaims] = claims
    end
    local claim = claims[mission.id]
    if not claim then
        local rewards = TM42.resolveMissionRewards(mission)
        if #rewards == 0 then return false, false end
        if not TM42.consumeGatherRequiredItems(player, mission) then return false, false end
        claim = {
            rewards = rewards,
            delivered = {},
            payCoins = grant and grant.coins == true or false,
            payXp = grant and grant.xp == true or false
        }
        claims[mission.id] = claim
    end
    modData[TM42.Keys.pendingRewardClaims] = modData[TM42.Keys.pendingRewardClaims] or {}
    modData[TM42.Keys.pendingRewardClaims][mission.id] = true
    local deliveredAll = true
    local deliveredAny = false
    for index, reward in ipairs(claim.rewards) do
        local total = math.max(1, math.floor(tonumber(reward.count) or 1))
        local alreadyDelivered = math.min(total, tonumber(claim.delivered[index]) or 0)
        local remaining = total - alreadyDelivered
        local rewardAll, rewardAny, deliveredCount = true, false, 0
        if remaining > 0 then
            rewardAll, rewardAny, deliveredCount = addItemToInventoryOrDrop(player, reward.type, remaining, mission)
            if rewardAll and not deliveredCount then deliveredCount = remaining end
        end
        claim.delivered[index] = math.min(total, alreadyDelivered + (tonumber(deliveredCount) or 0))
        if rewardAny then
            deliveredAny = true
        end
        if claim.delivered[index] < total then
            deliveredAll = false
        end
    end

    return deliveredAll, deliveredAny
end

local TRANSFER_REASONS = {
    invalid_amount = true, target_offline = true, self = true, cooldown = true,
    insufficient = true, target_full = true, unknown = true
}

-- Callback: reage ao evento ou acao 'onServerCommand' dentro do fluxo do TheMission.
local function onServerCommand(module, command, args)
    if module ~= TM42.Module then
        return
    end

    if type(command) == "string" and command:sub(1, 6) == "Ambush" then
        if TM42.AmbushHud then
            TM42.AmbushHud.handle(command, args)
        end
        if command == "AmbushDone" then
            clientState.ticker = 15
        elseif command == "AmbushCancel" and args and (args.reason == "far" or args.reason == "timeout") and args.missionID then
            -- Afastou-se demais ou estourou o tempo: a missao e abandonada (os zumbis ficam no mapa).
            TM42.AbandonMission(args.missionID)
        end
        return
    end

    if command == "MissionCatalogSync" then
        -- Server snapshots are authoritative. Accept them even if a stale local
        -- revision survived a hosted-session transition.
        if type(args and args.catalog) ~= "table" then return end
        local applied = TM42.MissionCatalog.applySnapshot(args.catalog, not syncState.catalogReceived)
        if applied then
            markServerSyncReceived("catalog")
            refreshUI()
            if TM42.refreshMissionConfigUI then
                TM42.refreshMissionConfigUI()
            end
            if TM42.refreshShopUI then
                TM42.refreshShopUI()
            end
            if syncState.pendingState then
                local pendingState = syncState.pendingState
                syncState.pendingState = nil
                onServerCommand(TM42.Module, "SyncData", pendingState)
            end
        end
        return
    end

    if command == "MissionCatalogResult" then
        if args and args.catalog then
            TM42.MissionCatalog.applySnapshot(args.catalog, not syncState.catalogReceived)
        end
        if TM42.onMissionCatalogResult then
            TM42.onMissionCatalogResult(args or {})
        end
        if TM42.refreshShopUI then
            TM42.refreshShopUI(args or {})
        end
        refreshUI()
        return
    end

    if command == "ShopResult" then
        local player = getPlayer()
        if player then
            local reason = args and args.reason or nil
            if args and args.ok then
                notify(player, "good", "IGUI_TM42_Halo_ShopBought")
            elseif reason == "insufficient" then
                notify(player, "bad", "IGUI_TM42_Halo_ShopNoFunds")
            else
                notify(player, "bad", "IGUI_TM42_Halo_ShopFailed")
            end
        end
        if TM42.refreshShopUI then
            TM42.refreshShopUI()
        end
        refreshUI()
        return
    end

    if command == "MarketData" or command == "MarketResult" or command == "MarketChanged" or command == "MarketSold" or command == "MarketOrderFilled" then
        if TM42.onMarketCommand then
            TM42.onMarketCommand(command, args or {})
        end
        if command == "MarketResult" or command == "MarketSold" then
            refreshUI()
        end
        return
    end

    if command == "TransferResult" then
        local player = getPlayer()
        if args and args.ok then
            TM42.transferCooldownUntil = getTimestampMs() + TM42.TRANSFER_COOLDOWN_SECONDS * 1000
            notify(player, "good", "IGUI_TM42_Halo_TransferSent", TM42.formatCoins(args.amount or 0), tostring(args.to or ""), TM42.formatCoins(args.fee or 0))
        else
            local reason = args and args.reason or "unknown"
            if reason == "cooldown" then
                TM42.transferCooldownUntil = getTimestampMs() + math.max(1, tonumber(args and args.wait) or 1) * 1000
            end
            if not TRANSFER_REASONS[reason] then
                reason = "unknown"
            end
            notify(player, "bad", "IGUI_TM42_Halo_TransferErr_" .. reason)
        end
        if TM42.onTransferResult then
            TM42.onTransferResult(args or {})
        end
        refreshUI()
        return
    end

    if command == "TransferReceived" then
        notify(getPlayer(), "good", "IGUI_TM42_Halo_TransferReceived", tostring(args and args.from or "?"), TM42.formatCoins(args and args.amount or 0))
        refreshUI()
        return
    end

    if command == "GrantXp" then
        local grantPlayer = getPlayer()
        if grantPlayer then
            TM42.deliverServerXp(grantPlayer, args or {})
        end
        return
    end

    if command == "WalletAdjusted" then
        notify(getPlayer(), "neutral", "IGUI_TM42_Halo_WalletAdjusted", TM42.formatCoins(args and args.balance or 0))
        refreshUI()
        return
    end

    if command == "AdminWalletsResult" then
        if TM42.onAdminWalletsResult then
            TM42.onAdminWalletsResult(args or {})
        end
        return
    end

    if command == "GlobalSync" then
        local snapshots = args and args.snapshots
        if type(snapshots) ~= "table" then
            -- Servidor com formato antigo (uma missao so).
            snapshots = type(args and args.snapshot) == "table" and { args.snapshot } or {}
        end
        TM42.Global.setViews(snapshots)
        local eventPlayer = getPlayer()
        local event = args and args.event or nil
        if eventPlayer and event == "completed" then
            notify(eventPlayer, "good", "IGUI_TM42_Global_Halo_Completed")
        elseif eventPlayer and event == "started" then
            notify(eventPlayer, "good", "IGUI_TM42_Global_Halo_Started")
        elseif eventPlayer and event == "expired" then
            notify(eventPlayer, "bad", "IGUI_TM42_Global_Halo_Expired")
        end
        refreshUI()
        if TM42.refreshGlobalAdminUI then
            TM42.refreshGlobalAdminUI()
        end
        return
    end

    if command == "GlobalDeliverResult" then
        local total = tonumber(args and args.total) or 0
        if total > 0 then
            notify(getPlayer(), "good", "IGUI_TM42_Global_Halo_Delivered", tostring(total))
        else
            notify(getPlayer(), "neutral", "IGUI_TM42_Global_Halo_NothingToDeliver")
        end
        refreshUI()
        return
    end

    if command == "GlobalReward" then
        notify(getPlayer(), "good", "IGUI_TM42_Global_Halo_Reward")
        refreshUI()
        return
    end

    if command == "GlobalAdminResult" then
        if TM42.onGlobalAdminResult then
            TM42.onGlobalAdminResult(args or {})
        end
        return
    end

    local player = getPlayer()
    if not player then
        return
    end

    if not ensureMissionSystemReady(false) then
        return
    end

    local modData = TM42.getModData(player)

    if command == "SyncData" then
        local revision = tonumber(args and args.syncRevision)
        if revision and revision < syncState.lastSyncRevision then return end
        -- A mission state cannot be restored before its catalog definitions.
        if not syncState.catalogReceived then
            local pendingRevision = tonumber(syncState.pendingState and syncState.pendingState.syncRevision)
            if revision and pendingRevision and revision < pendingRevision then return end
            syncState.pendingState = args
            return
        end
        markServerSyncReceived("state")
        syncState.lastSyncRevision = revision or syncState.lastSyncRevision
        TM42.replaceCompletedHistory(modData, args and args.completed or nil, args and args.resetAt or nil)
        TM42.replaceRefillCooldowns(modData, args and args.cooldowns or nil)
        modData[TM42.Keys.discoveries] = TM42.copyDiscoveries(args and args.discoveries)
        modData[TM42.Keys.pendingRewardClaims] = type(args and args.pendingClaims) == "table" and args.pendingClaims or {}
        TM42.setWallet(modData, args and args.wallet)
        TM42.applyMissionState(player, modData, args and args.state or nil)
        safeTransmit(player)
        syncClientMissionState(player)
        updatePersistSignature(player, modData)
        ensureTrackerVisible(player, modData)
        refreshUI()
        return
    end

    if command == "WalletRewardPending" then
        notify(player, "neutral", "IGUI_TM42_Halo_RewardPending")
        refreshUI()
        return
    end

    if command == "FactionMissionReward" then
        if args and tonumber(args.coins) and tonumber(args.coins) > 0 then
            notify(player, "good", "IGUI_TM42_Halo_Coins", TM42.formatCoins(args.coins))
        end
        refreshUI()
        return
    end

    if command == "MissionRejected" then
        if args and args.reason then
            print("TM42: server rejected mission action for " .. tostring(args.missionID) .. " reason=" .. tostring(args.reason))
        end
        if args and args.reason == "reward_delivery_pending" then
            notify(player, "neutral", "IGUI_TM42_Halo_RewardPending")
        else
            notify(player, "bad", "IGUI_TM42_Halo_Rejected")
        end
        sendSyncRequest(player)
        refreshUI()
        return
    end

    if command ~= "MissionSuccess" then
        return
    end

    local mission = args and args.missionID and TM42.getMissionById(args.missionID) or nil
    if args and tonumber(args.coins) and tonumber(args.coins) > 0 then
        notify(player, "good", "IGUI_TM42_Halo_Coins", TM42.formatCoins(args.coins))
    end
    if mission and mission.isOneTime then
        TM42.markMissionCompleted(modData, args.missionID)
    end

    if mission and TM42.isRefillMission(mission) then
        TM42.markMissionCooldown(modData, mission)
    end

    if mission then
        TM42.clearMissionStateForMission(modData, mission)
        local pendingClaims = modData[TM42.Keys.pendingRewardClaims]
        if type(pendingClaims) == "table" then
            pendingClaims[mission.id] = nil
        end
    else
        TM42.clearActiveMissionState(modData)
    end

    safeTransmit(player)
    syncClientMissionState(player)
    persistMissionState(player, modData, true)
    ensureTrackerVisible(player, modData)

    notify(player, "good", "IGUI_TM42_Halo_Completed")
    refreshUI()
end

-- Callback: reage ao evento ou acao 'onPlayerUpdate' dentro do fluxo do TheMission.
-- Modo solo: o jogo local e o "servidor", entao a emboscada roda aqui.
local SOLO_AMBUSH_KEY = "solo"

local function isSoloGame()
    return not (isClient and isClient()) and not (isServer and isServer())
end

local function buildSoloAmbushEnv(player, mission, modData)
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
    env.send = function(command, args)
        if TM42.AmbushHud then
            TM42.AmbushHud.handle(command, args)
        end
        if command == "AmbushCancel" and args and (args.reason == "far" or args.reason == "timeout") and args.missionID then
            TM42.AbandonMission(args.missionID)
        end
    end
    env.complete = function()
        local currentModData = TM42.getModData(player) or modData
        if TM42.markAmbushComplete(currentModData, mission) then
            clientState.ticker = 15
        end
    end
    return env
end

local function runSoloAmbush(player, modData, missions)
    -- Igual ao servidor: todas as missoes de emboscada pendentes sao verificadas;
    -- o estado guarda so uma por vez (a primeira cujo local o jogador alcancar).
    local activeIds = {}
    local anyActive = false
    for _, mission in ipairs(missions) do
        if TM42.isAmbushMission(mission)
            and (tonumber(TM42.getMissionProgressValue(player, mission, modData)) or 0) < 1 then
            activeIds[mission.id] = true
            anyActive = true
            TM42.Ambush.tick(SOLO_AMBUSH_KEY, mission, buildSoloAmbushEnv(player, mission, modData), nowMs())
        end
    end
    local state = TM42.Ambush.states[SOLO_AMBUSH_KEY]
    if state and not activeIds[state.missionID] then
        TM42.Ambush.cancel(SOLO_AMBUSH_KEY, { send = function(command, args)
            if TM42.AmbushHud then TM42.AmbushHud.handle(command, args) end
        end }, "abandoned")
    end
end

-- ---------------------------------------------------------------------------
-- Missao Global (cooperativa). No MP o servidor cuida de tudo e manda "GlobalSync";
-- no solo o estado fica no ModData local e a mesma logica (TM42.Global) roda aqui.
-- ---------------------------------------------------------------------------
local SOLO_GLOBAL_KEY = "solo"
local soloGlobalDirty = false
local soloGlobalLastPublishMs = 0

local function soloGlobalStore()
    local store = ModData.getOrCreate(TM42.Global.ModDataKey)
    TM42.Global.migrate(store)
    return store
end

local function soloGlobalNow()
    return TM42.getRealWorldTimestamp() or 0
end

-- Atualiza a visao da janela com o estado local (solo): todas as missoes Global.
local function soloGlobalPublish()
    local store = soloGlobalStore()
    TM42.Global.refreshAll(store, soloGlobalNow())
    local snapshots = {}
    for _, mission in ipairs(TM42.Global.list(store)) do
        local snapshot = TM42.Global.snapshot(TM42.Global.slot(mission), soloGlobalNow(), SOLO_GLOBAL_KEY)
        if snapshot then
            snapshots[#snapshots + 1] = snapshot
        end
    end
    TM42.Global.setViews(snapshots)
    soloGlobalDirty = false
    soloGlobalLastPublishMs = nowMs()
    refreshUI()
end

local function soloGlobalDeliverOne(player, mission)
    local entry = mission and mission.participants[SOLO_GLOBAL_KEY] or nil
    if not mission or mission.status ~= "completed" or not entry or entry.claimed == true then
        return false
    end

    entry.delivered = type(entry.delivered) == "table" and entry.delivered or {}
    local allDone = true
    for index, reward in ipairs(mission.rewards or {}) do
        local total = math.max(1, math.floor(tonumber(reward.count) or 1))
        local already = math.min(total, math.max(0, math.floor(tonumber(entry.delivered[index]) or 0)))
        local remaining = total - already
        if remaining > 0 then
            local deliveredAll, deliveredAny, deliveredCount = addItemToInventoryOrDrop(player, reward.type, remaining, nil)
            local gained = math.max(0, math.floor(tonumber(deliveredCount) or 0))
            if deliveredAll and gained <= 0 then
                gained = remaining
            end
            entry.delivered[index] = math.min(total, already + gained)
            if entry.delivered[index] < total then
                allDone = false
            end
        end
    end
    if not allDone then
        notify(player, "neutral", "IGUI_TM42_Halo_RewardPending")
        return false
    end

    local coins = math.max(0, math.floor(tonumber(mission.coins) or 0))
    local modData = TM42.getModData(player)
    if coins > 0 and entry.coinsPaid ~= true and modData then
        TM42.setWallet(modData, TM42.getWallet(modData) + coins)
        entry.coinsPaid = true
        safeTransmit(player)
        persistMissionState(player, modData, true)
    end
    entry.claimed = true
    entry.delivered = nil
    notify(player, "good", "IGUI_TM42_Global_Halo_Reward")
    return true
end

-- Resgata a recompensa de uma missao (serial) ou de todas as concluidas (serial = nil).
local function soloGlobalDeliver(player, serial)
    local store = soloGlobalStore()
    if serial ~= nil then
        return soloGlobalDeliverOne(player, TM42.Global.findBySerial(store, serial))
    end
    local any = false
    for _, mission in ipairs(TM42.Global.list(store)) do
        if soloGlobalDeliverOne(player, mission) then
            any = true
        end
    end
    return any
end

-- Entrou no jogo (solo): participa, recebe pendencia e publica a visao.
local function soloGlobalJoin(player)
    local store = soloGlobalStore()
    TM42.Global.refreshAll(store, soloGlobalNow())
    for _, mission in ipairs(TM42.Global.list(store)) do
        TM42.Global.join(TM42.Global.slot(mission), SOLO_GLOBAL_KEY, "solo")
    end
    -- Recompensa pendente espera o resgate manual (botao), sem entrega automatica.
    soloGlobalPublish()
end

local function soloGlobalKill(zombie)
    local store = soloGlobalStore()
    if #store.missions == 0 then
        return
    end
    local player = getPlayer and getPlayer() or nil
    if not player or TM42.Ambush.isSpawned(zombie) then
        return
    end
    local attacker = zombie.getAttackedBy and zombie:getAttackedBy() or nil
    if not attacker or not attacker.getUsername then
        return
    end
    local anyCompleted = false
    for _, mission in ipairs(store.missions) do
        if mission.status == "active" then
            local counted, completed = TM42.Global.addKill(TM42.Global.slot(mission), SOLO_GLOBAL_KEY, "solo", soloGlobalNow())
            if counted then
                soloGlobalDirty = true
            end
            if completed then
                anyCompleted = true
            end
        end
    end
    if anyCompleted then
        soloGlobalPublish()
        notify(player, "good", "IGUI_TM42_Global_Halo_Completed")
        soloGlobalPublish()
    end
end

-- Entrega de itens (solo): mesma regra do servidor (so o que falta). serial = missao (nil = todas ativas).
local function soloGlobalDeliverItems(player, onlyType, serial)
    local store = soloGlobalStore()
    if not player then
        return 0
    end
    local targets = {}
    if serial ~= nil then
        local mission = TM42.Global.findBySerial(store, serial)
        if mission then targets[1] = mission end
    else
        for _, mission in ipairs(TM42.Global.list(store)) do
            targets[#targets + 1] = mission
        end
    end
    local total, anyCompleted = 0, false
    for _, mission in ipairs(targets) do
        if mission.status == "active" then
            local slot = TM42.Global.slot(mission)
            TM42.Global.join(slot, SOLO_GLOBAL_KEY, "solo")
            local completed = false
            for _, need in ipairs(mission.needs or {}) do
                if (onlyType == nil or need.type == onlyType) and not completed then
                    local remaining = TM42.Global.remainingNeed(mission, need.type)
                    local variants = need.variants ~= false
                    local give = math.min(TM42.countInventoryItemsByType(player, need.type, variants), remaining)
                    if give > 0 then
                        local removed = TM42.removeInventoryItemsByType(player, need.type, give, variants)
                        if removed > 0 then
                            local accepted, done = TM42.Global.deliver(slot, SOLO_GLOBAL_KEY, "solo", need.type, removed, soloGlobalNow())
                            total = total + accepted
                            if done then completed = true end
                        end
                    end
                end
            end
            if completed then anyCompleted = true end
        end
    end
    soloGlobalPublish()
    if anyCompleted then
        notify(player, "good", "IGUI_TM42_Global_Halo_Completed")
        soloGlobalPublish()
    end
    return total
end

-- A cada ~15 ticks (solo): prazo e publicacao em lotes (no maximo a cada 5s).
local function soloGlobalTick()
    local store = soloGlobalStore()
    if #store.missions == 0 then
        return
    end
    if #TM42.Global.refreshAll(store, soloGlobalNow()) > 0 then
        soloGlobalPublish()
        notify(getPlayer(), "bad", "IGUI_TM42_Global_Halo_Expired")
        return
    end
    if soloGlobalDirty and nowMs() - soloGlobalLastPublishMs >= TM42.Global.SYNC_INTERVAL_MS then
        soloGlobalPublish()
    end
end

-- Pede a visao atual (MP: ao servidor; solo: le o estado local).
function TM42.requestGlobal()
    local player = getPlayer()
    if not player then
        return false
    end
    if isClient() then
        sendClientCommand(player, TM42.Module, "GlobalRequest", {})
        return true
    end
    soloGlobalPublish()
    return true
end

-- Jogador resgata a recompensa da missao Global escolhida (serial) ou de todas as concluidas (nil).
function TM42.globalClaim(serial)
    local player = getPlayer()
    if not player then
        return false
    end
    if isClient() then
        sendClientCommand(player, TM42.Module, "GlobalClaim", { serial = serial })
        return true
    end
    soloGlobalDeliver(player, serial)
    soloGlobalPublish()
    return true
end

-- Jogador entrega os itens pedidos (so ate o que falta). serial = missao Global escolhida (nil = todas ativas).
function TM42.globalDeliver(itemType, serial)
    local player = getPlayer()
    if not player then
        return false
    end
    if isClient() then
        sendClientCommand(player, TM42.Module, "GlobalDeliver", { type = itemType, serial = serial })
        return true
    end
    local total = soloGlobalDeliverItems(player, itemType, serial)
    if total > 0 then
        notify(player, "good", "IGUI_TM42_Global_Halo_Delivered", tostring(total))
    else
        notify(player, "neutral", "IGUI_TM42_Global_Halo_NothingToDeliver")
    end
    return true
end

-- O que o jogador pode entregar agora: lista { type, owned, give, remaining } (so itens ainda pedidos).
function TM42.getGlobalDeliverable(view)
    local list, totalGive = {}, 0
    view = view or TM42.Global.getView()
    local player = getPlayer()
    if type(view) ~= "table" or view.status ~= "active" or not player then
        return list, 0
    end
    for _, need in ipairs(type(view.needs) == "table" and view.needs or {}) do
        local remaining = math.max(0, (tonumber(need.target) or 0) - (tonumber(need.current) or 0))
        local owned = TM42.countInventoryItemsByType(player, need.type, need.variants ~= false)
        local give = math.min(owned, remaining)
        local partial = TM42.countPartialItemsByType and TM42.countPartialItemsByType(player, need.type, need.variants ~= false) or 0
        list[#list + 1] = { type = need.type, owned = owned, give = give, remaining = remaining, partial = partial, target = tonumber(need.target) or 0, current = tonumber(need.current) or 0 }
        totalGive = totalGive + give
    end
    return list, totalGive
end

-- Admin: inicia uma missao Global nova (ate o maximo ativo) ou encerra uma (o servidor confere a permissao).
function TM42.adminGlobalStart(def)
    local player = getPlayer()
    if not player then
        return false
    end
    if isClient() then
        sendClientCommand(player, TM42.Module, "AdminGlobalStart", { def = def })
        return true
    end
    if not TM42.isMissionAdmin(player) then
        if TM42.onGlobalAdminResult then TM42.onGlobalAdminResult({ ok = false, reason = "not_authorized", action = "start" }) end
        return false
    end
    local store = soloGlobalStore()
    local mission, reason = TM42.Global.startNew(store, def, soloGlobalNow())
    if not mission then
        if TM42.onGlobalAdminResult then TM42.onGlobalAdminResult({ ok = false, reason = reason, action = "start" }) end
        return false
    end
    TM42.Global.join(TM42.Global.slot(mission), SOLO_GLOBAL_KEY, "solo")
    soloGlobalPublish()
    if TM42.onGlobalAdminResult then TM42.onGlobalAdminResult({ ok = true, action = "start" }) end
    return true
end

-- Encerra uma missao Global (serial) ou todas (serial = nil e all = true).
function TM42.adminGlobalStop(serial, all)
    local player = getPlayer()
    if not player then
        return false
    end
    if isClient() then
        sendClientCommand(player, TM42.Module, "AdminGlobalStop", { serial = serial, all = all == true })
        return true
    end
    if not TM42.isMissionAdmin(player) then
        if TM42.onGlobalAdminResult then TM42.onGlobalAdminResult({ ok = false, reason = "not_authorized", action = "stop" }) end
        return false
    end
    if all == true then
        TM42.Global.stopAll(soloGlobalStore())
    else
        TM42.Global.stopBySerial(soloGlobalStore(), serial)
    end
    soloGlobalPublish()
    if TM42.onGlobalAdminResult then TM42.onGlobalAdminResult({ ok = true, action = "stop" }) end
    return true
end

local function onSoloZombieDead(zombie)
    if not isSoloGame() then
        return
    end
    soloGlobalKill(zombie)
    if not TM42.Ambush.hasStates() then
        return
    end
    local player = getPlayer and getPlayer() or nil
    if not player then
        return
    end
    TM42.Ambush.onZombieDead(zombie, function(_, ambushState)
        local mission = TM42.getMissionById(ambushState.missionID)
        if not mission then
            return nil
        end
        return buildSoloAmbushEnv(player, mission, TM42.getModData(player))
    end)
end

local function onPlayerUpdate(player)
    if not isLocalPlayerSafe(player) then
        return
    end

    if not ensureMissionSystemReady(false) then
        return
    end

    retryInitialSyncIfNeeded(player)

    if type(clientState.activeMissionIDs) ~= "table" then
        clientState.activeMissionIDs = {}
    end

    -- Tudo abaixo roda a cada 15 ticks (nao a cada frame).
    clientState.ticker = clientState.ticker + 1
    if clientState.ticker < 15 then
        return
    end
    clientState.ticker = 0

    if isSoloGame() then
        soloGlobalTick()
    end

    local modData = TM42.getModData(player)
    local missions = TM42.getActiveMissions(modData)

    if isSoloGame() and (#missions > 0 or TM42.Ambush.hasStates()) then
        runSoloAmbush(player, modData, missions)
        -- A emboscada pode ter abandonado a missao: le a lista de novo.
        missions = TM42.getActiveMissions(modData)
    end

    if #missions == 0 then
        if hasTableEntries(clientState.activeMissionIDs) then
            syncClientMissionState(player)
            clientState.lastPersistSignature = ""
            refreshUI()
        end
        return
    end

    for _, mission in ipairs(missions) do
        TM42.updatePassiveProgress(player, mission, modData)
    end

    local nextActiveMissionIDs = {}
    local nextReadyMissionIDs = {}
    local shouldRefreshUI = false

    for _, mission in ipairs(TM42.getActiveMissions(modData)) do
        nextActiveMissionIDs[mission.id] = true
        nextReadyMissionIDs[mission.id] = TM42.isMissionReady(player, mission, modData)

        if nextReadyMissionIDs[mission.id] and not clientState.readyMissionIDs[mission.id] then
            notify(player, "good", "IGUI_TM42_Halo_Ready")
            shouldRefreshUI = true
        end

        if not clientState.activeMissionIDs[mission.id] then
            shouldRefreshUI = true
        end
    end

    for missionID in pairs(clientState.activeMissionIDs) do
        if not nextActiveMissionIDs[missionID] then
            shouldRefreshUI = true
            break
        end
    end

    clientState.activeMissionIDs = nextActiveMissionIDs
    clientState.readyMissionIDs = nextReadyMissionIDs

    persistMissionState(player, modData, false)

    if shouldRefreshUI then
        ensureTrackerVisible(player, modData)
        refreshUI()
    end
end

-- Executa uma acao de gameplay da missao, como aceitar, concluir, entregar ou consumir itens.
function TM42.AcceptMission(missionID)
    local player = getPlayer()
    if not player then
        return
    end

    if not ensureMissionSystemReady(false) then
        return
    end

    local modData = TM42.getModData(player)
    local mission = TM42.getMissionById(missionID)
    if not mission then
        return
    end

    if not TM42.isMissionVisibleToPlayer(mission, player) then return end
    if isClient() and not syncState.acknowledged then
        sendSyncRequest(player)
        notify(player, "neutral", "IGUI_TM42_Halo_Checking")
        return
    end

    if mission.isOneTime and TM42.isMissionCompleted(modData, missionID) then
        notify(player, "bad", "IGUI_TM42_Halo_AlreadyDone")
        return
    end

    local blockReason = TM42.getMissionAcceptBlockReason(modData, mission)
    if blockReason == "done" then
        notify(player, "bad", "IGUI_TM42_Halo_AlreadyDone")
        return
    end

    if blockReason == "cooldown" then
        notify(player, "bad", "IGUI_TM42_Halo_Cooldown")
        return
    end

    if blockReason == "locked" then
        notify(player, "bad", "IGUI_TM42_Halo_Locked")
        return
    end

    if blockReason == "trail_slot" then
        notify(player, "bad", "IGUI_TM42_Halo_TrailBusy")
        return
    end

    if blockReason == "trail_locked" then
        notify(player, "bad", "IGUI_TM42_Halo_TrailLocked")
        return
    end

    if blockReason == "slot" or blockReason == "invalid" then
        notify(player, "bad", "IGUI_TM42_Halo_Busy")
        return
    end

    if isClient() then
        sendClientCommand(player, TM42.Module, "AcceptMission", { missionID = mission.id })
    end

    TM42.startMission(player, mission, modData)
    safeTransmit(player)
    syncClientMissionState(player)
    if not isClient() then
        persistMissionState(player, modData, true)
    end
    ensureTrackerVisible(player, modData, true)

    notify(player, "good", "IGUI_TM42_Halo_Accepted")
    refreshUI()
end

-- Executa uma acao de gameplay da missao, como aceitar, concluir, entregar ou consumir itens.
function TM42.AbandonMission(missionID)
    local player = getPlayer()
    if not player then
        return
    end

    if not ensureMissionSystemReady(false) then
        return
    end

    if isClient() and not syncState.acknowledged then
        sendSyncRequest(player)
        return
    end

    local modData = TM42.getModData(player)
    local mission = missionID and TM42.getMissionById(missionID) or TM42.getPreferredActiveMission(player, modData)
    if not mission or not TM42.isMissionActive(mission.id, modData) then
        return
    end

    if isClient() then
        sendClientCommand(player, TM42.Module, "AbandonMission", { missionID = mission.id })
    end

    TM42.clearMissionStateForMission(modData, mission)
    TM42.releaseTrailLockOnAbandon(modData, mission)
    safeTransmit(player)
    syncClientMissionState(player)
    if not isClient() then
        persistMissionState(player, modData, true)
    end
    ensureTrackerVisible(player, modData)

    notify(player, "bad", "IGUI_TM42_Halo_Cancelled")
    refreshUI()
end

-- Executa uma acao de gameplay da missao, como aceitar, concluir, entregar ou consumir itens.
function TM42.ClaimReward(missionID, rewardChoice)
    local player = getPlayer()
    if not player then
        return
    end

    if not ensureMissionSystemReady(false) then
        return
    end

    if isClient() and not syncState.acknowledged then
        sendSyncRequest(player)
        notify(player, "neutral", "IGUI_TM42_Halo_Checking")
        return
    end

    local modData = TM42.getModData(player)
    local mission = TM42.getMissionById(missionID)
    if not mission then
        return
    end

    if not TM42.isMissionActive(missionID, modData) then
        sendSyncRequest(player)
        notify(player, "neutral", "IGUI_TM42_Halo_Checking")
        refreshUI()
        return
    end

    TM42.updatePassiveProgress(player, mission, modData)
    local state = TM42.exportMissionState(player, modData)

    if not TM42.isMissionReady(player, mission, modData) then
        notify(player, "bad", "IGUI_TM42_Halo_Incomplete")
        return
    end

    if isClient() then
        safeTransmit(player)
        sendClientCommand(player, TM42.Module, "CompleteMission", { missionID = mission.id, state = state, rewardChoice = rewardChoice })
        notify(player, "neutral", "IGUI_TM42_Halo_Checking")
        return
    end

    -- Solo: o plano decide o que entra (itens, moedas e/ou XP).
    local coinReward = math.max(0, math.floor(tonumber(mission.coins) or 0))
    local xpPerk, xpAmount = TM42.getMissionXp(mission)
    local plan = TM42.getRewardPlan(mission)
    local existingClaims = modData[TM42.Keys.rewardClaims]
    local existingClaim = type(existingClaims) == "table" and existingClaims[mission.id] or nil
    local itemRewards = existingClaim and existingClaim.rewards or TM42.resolveMissionRewards(mission)
    local grant
    if existingClaim then
        grant = { items = true, coins = existingClaim.payCoins == true, xp = existingClaim.payXp == true }
    else
        grant = TM42.resolveRewardGrant(plan, rewardChoice)
        if grant.items and #itemRewards == 0 then
            grant.items = nil
            if not grant.coins and not grant.xp then
                if plan.present.coins then grant.coins = true elseif plan.present.xp then grant.xp = true end
            end
        end
        if not plan.present.coins then grant.coins = nil end
        if not plan.present.xp then grant.xp = nil end
    end
    local giveItems = grant.items == true and #itemRewards > 0
    local giveCoins = grant.coins == true and coinReward > 0
    local giveXp = grant.xp == true and xpAmount > 0
    if not giveItems and not giveCoins and not giveXp then
        notify(player, "bad", "IGUI_TM42_Halo_Rejected")
        return
    end

    if giveItems then
        if not giveSinglePlayerRewards(player, mission, { coins = giveCoins, xp = giveXp }) then
            persistMissionState(player, modData, true)
            notify(player, "neutral", "IGUI_TM42_Halo_RewardPending")
            refreshUI()
            return
        end
    elseif not TM42.consumeGatherRequiredItems(player, mission) then
        notify(player, "bad", "IGUI_TM42_Halo_Rejected")
        return
    end

    if giveCoins then
        TM42.setWallet(modData, TM42.getWallet(modData) + coinReward)
        notify(player, "good", "IGUI_TM42_Halo_Coins", TM42.formatCoins(coinReward))
    end
    if giveXp then
        TM42.deliverXp(player, xpPerk, xpAmount)
    end

    if mission.isOneTime then
        TM42.markMissionCompleted(modData, mission.id)
    end

    if TM42.isRefillMission(mission) then
        TM42.markMissionCooldown(modData, mission)
    end

    TM42.clearMissionStateForMission(modData, mission)
    if modData[TM42.Keys.rewardClaims] then modData[TM42.Keys.rewardClaims][mission.id] = nil end
    if modData[TM42.Keys.pendingRewardClaims] then modData[TM42.Keys.pendingRewardClaims][mission.id] = nil end
    safeTransmit(player)
    syncClientMissionState(player)
    persistMissionState(player, modData, true)
    ensureTrackerVisible(player, modData)

    notify(player, "good", "IGUI_TM42_Halo_Received")
    refreshUI()
end

-- Compra na loja. No MP o servidor valida saldo e entrega; no solo faz tudo aqui.
function TM42.BuyShopItem(shopItemID)
    if not TM42.ShopEnabled then return end
    local player = getPlayer()
    if not player then
        return
    end

    if not ensureMissionSystemReady(false) then
        return
    end

    if isClient() then
        if not syncState.acknowledged then
            sendSyncRequest(player)
            notify(player, "neutral", "IGUI_TM42_Halo_Checking")
            return
        end
        sendClientCommand(player, TM42.Module, "BuyShopItem", { id = shopItemID })
        return
    end

    local modData = TM42.getModData(player)
    local shopItem = TM42.getShopItem(shopItemID)
    if not shopItem then
        notify(player, "bad", "IGUI_TM42_Halo_ShopFailed")
        return
    end

    local balance = TM42.getWallet(modData)
    if balance < shopItem.price then
        notify(player, "bad", "IGUI_TM42_Halo_ShopNoFunds")
        return
    end

    TM42.setWallet(modData, balance - shopItem.price)
    local deliveredAll, deliveredAny = addItemToInventoryOrDrop(player, shopItem.type, shopItem.count, { id = "shop:" .. shopItem.id })
    if not deliveredAll and not deliveredAny then
        TM42.setWallet(modData, balance)
        notify(player, "bad", "IGUI_TM42_Halo_ShopFailed")
    else
        notify(player, "good", "IGUI_TM42_Halo_ShopBought")
    end
    safeTransmit(player)
    persistMissionState(player, modData, true)
    if TM42.refreshShopUI then
        TM42.refreshShopUI()
    end
    refreshUI()
end

-- Envio de moedas para outro jogador online (so em servidor; o servidor valida tudo).
function TM42.sendCoins(targetName, amount)
    local player = getPlayer()
    if not player or not isClient() then
        if TM42.onTransferResult then
            TM42.onTransferResult({ ok = false, reason = "target_offline" })
        end
        return false
    end
    if not syncState.acknowledged then
        sendSyncRequest(player)
        notify(player, "neutral", "IGUI_TM42_Halo_Checking")
        if TM42.onTransferResult then
            TM42.onTransferResult({ ok = false, reason = "unknown" })
        end
        return false
    end
    sendClientCommand(player, TM42.Module, "TransferCoins", { target = tostring(targetName or ""), amount = math.floor(tonumber(amount) or 0) })
    return true
end

-- Mercado entre jogadores (so em servidor; o servidor valida tudo). Devolve true se o comando saiu.
local function sendMarketCommand(command, args)
    if not TM42.isMarketEnabled() then return false end
    local player = getPlayer()
    if not player or not isClient() then
        return false
    end
    if not syncState.acknowledged then
        sendSyncRequest(player)
        return false
    end
    sendClientCommand(player, TM42.Module, command, args or {})
    return true
end

function TM42.marketRequest()
    return sendMarketCommand("MarketRequest", {})
end

function TM42.marketPost(itemType, count, price)
    return sendMarketCommand("MarketPost", {
        type = tostring(itemType or ""),
        count = math.floor(tonumber(count) or 0),
        price = math.floor(tonumber(price) or 0)
    })
end

-- count = quantas unidades comprar (o servidor confere; sem count compraria tudo).
function TM42.marketBuy(listingID, count)
    return sendMarketCommand("MarketBuy", {
        id = math.floor(tonumber(listingID) or -1),
        count = math.floor(tonumber(count) or 0)
    })
end

-- Pedidos de compra: o preco e POR UNIDADE; as moedas ficam guardadas no pedido.
function TM42.marketOrderPost(itemType, count, unitPrice)
    return sendMarketCommand("MarketOrderPost", {
        type = tostring(itemType or ""),
        count = math.floor(tonumber(count) or 0),
        price = math.floor(tonumber(unitPrice) or 0)
    })
end

function TM42.marketOrderFill(orderID, count)
    return sendMarketCommand("MarketOrderFill", {
        id = math.floor(tonumber(orderID) or -1),
        count = math.floor(tonumber(count) or 0)
    })
end

function TM42.marketOrderCancel(orderID)
    return sendMarketCommand("MarketOrderCancel", { id = math.floor(tonumber(orderID) or -1) })
end

function TM42.marketOrderCollect(orderID)
    return sendMarketCommand("MarketOrderCollect", { id = math.floor(tonumber(orderID) or -1) })
end

function TM42.marketCancel(listingID)
    return sendMarketCommand("MarketCancel", { id = math.floor(tonumber(listingID) or -1) })
end

-- Admin: pede a lista de carteiras e ajusta saldos (o servidor confere a permissao).
function TM42.requestAdminWallets()
    local player = getPlayer()
    if not player or not isClient() then
        return false
    end
    sendClientCommand(player, TM42.Module, "AdminRequestWallets", {})
    return true
end

function TM42.adminAdjustWallet(key, op, value)
    local player = getPlayer()
    if not player or not isClient() then
        return false
    end
    sendClientCommand(player, TM42.Module, "AdminAdjustWallet", { key = tostring(key or ""), op = tostring(op or ""), value = math.floor(tonumber(value) or 0) })
    return true
end

-- Callback: reage ao evento ou acao 'onCreatePlayer' dentro do fluxo do TheMission.
local function onCreatePlayer(playerIndex, player)
    if not isLocalPlayerSafe(player) then
        return
    end

    if not isClient() then
        TM42.MissionCatalog.loadPersistent()
    end

    if not ensureMissionSystemReady(true) then
        return
    end

    local modData = TM42.getModData(player)
    if isClient() then
        resetSyncState()
        sendSyncRequest(player)
    else
        restoreLocalHistory(player, modData)
        soloGlobalJoin(player)
    end

    syncClientMissionState(player)
    ensureTrackerVisible(player, modData)
    refreshUI()
end

-- In SP, restore the catalog as soon as global_mod_data.bin has been loaded.
-- OnCreatePlayer remains as a fallback for existing saves and Lua reloads.
local function onInitGlobalModData()
    if not isClient() then
        TM42.MissionCatalog.loadPersistent()
        ModData.getOrCreate(TM42.GlobalHistoryKey)
    end
end

-- Callback: reage ao evento ou acao 'onPlayerDeath' dentro do fluxo do TheMission.
local function onPlayerDeath(player)
    if not isLocalPlayerSafe(player) then
        return
    end

    if not ensureMissionSystemReady(false) then
        return
    end

    local modData = TM42.getModData(player)
    if not modData then
        return
    end

    clientState.activeMissionIDs = {}
    clientState.readyMissionIDs = {}
    clientState.lastPersistSignature = ""
    TM42.Ambush.drop(SOLO_AMBUSH_KEY)
    if TM42.AmbushHud then
        TM42.AmbushHud.hide()
    end
    refreshUI()
end

-- Funcao auxiliar 'forcePersistCurrentMissionState' usada pelo fluxo do TheMission.
local function forcePersistCurrentMissionState()
    local player = getPlayer()
    if not isLocalPlayerSafe(player) then
        return
    end

    if not ensureMissionSystemReady(false) then
        return
    end

    local modData = TM42.getModData(player)
    if not modData then
        return
    end

    local missions = TM42.getActiveMissions(modData)
    for _, mission in ipairs(missions) do
        TM42.updatePassiveProgress(player, mission, modData)
    end

    safeTransmit(player)
    persistMissionState(player, modData, true)
end

Events.OnPlayerUpdate.Add(onPlayerUpdate)
if Events.OnZombieDead then
    Events.OnZombieDead.Add(onSoloZombieDead)
end
if Events.OnGameStart then
    -- OnGameStart fires after OnCreatePlayer, once the client is in the world: one more early
    -- chance for the initial sync before the per-tick retry takes over.
    Events.OnGameStart.Add(function()
        local player = getPlayer()
        if isClient() and isLocalPlayerSafe(player) and not syncState.acknowledged then
            sendSyncRequest(player)
        end
    end)
end
Events.OnServerCommand.Add(onServerCommand)
Events.OnInitGlobalModData.Add(onInitGlobalModData)
Events.OnCreatePlayer.Add(onCreatePlayer)
if Events.OnPlayerDeath then
    Events.OnPlayerDeath.Add(onPlayerDeath)
end
if Events.OnDisconnect then
    Events.OnDisconnect.Add(forcePersistCurrentMissionState)
end
if Events.OnSave then
    Events.OnSave.Add(forcePersistCurrentMissionState)
end
