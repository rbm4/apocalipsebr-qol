-- TheMission - entrega segura de recompensas direto no inventario.
-- Centraliza protecoes para containers, itens empilhados e sincronizacao de inventario.
TM42 = TM42 or {}

-- Mantido apenas para compatibilidade com configs antigas. tudo cai no inventario agr.
TM42.PackedRewardTypes = TM42.PackedRewardTypes or {}

-- Normaliza ou formata valores para manter dados e texto dentro do padrao esperado.
local function normalizeCount(count)
    local total = math.floor(tonumber(count) or 1)
    if total < 1 then
        total = 1
    end
    return total
end

-- Verifica uma condicao e devolve true/false para controlar a regra da missao.
local function isValidItemType(itemType)
    return itemType and (not TM42.isValidItemType or TM42.isValidItemType(itemType) == true)
end

-- Executa 'safeAddItem' com protecoes para evitar erro fatal quando API/item/container falha.
local function safeAddItem(container, itemType)
    if not container or not itemType or not container.AddItem or not isValidItemType(itemType) then
        return nil
    end

    local ok, item = pcall(function()
        return container:AddItem(itemType)
    end)

    if ok then
        return item
    end

    print("TM42: reward AddItem failed for " .. tostring(itemType) .. ": " .. tostring(item))
    return nil
end

-- Executa 'syncAddedItem' com protecoes para evitar erro fatal quando API/item/container falha.
local function syncAddedItem(container, item)
    if not container then
        return
    end

    if container.setDirty then
        pcall(function()
            container:setDirty(true)
        end)
    end

    if container.setDrawDirty then
        pcall(function()
            container:setDrawDirty(true)
        end)
    end

    if item and sendAddItemToContainer and (isClient() or isServer()) then
        pcall(function()
            sendAddItemToContainer(container, item)
        end)
    end
end

-- Executa 'safeGetItemCount' com protecoes para evitar erro fatal quando API/item/container falha.
local function safeGetItemCount(container, itemType)
    if not container or not itemType then
        return nil
    end

    if container.getNumberOfItem then
        local ok, count = pcall(function()
            return container:getNumberOfItem(itemType)
        end)
        if ok and count ~= nil then
            return tonumber(count)
        end
    end

    if container.getItemCount then
        local ok, count = pcall(function()
            return container:getItemCount(itemType)
        end)
        if ok and count ~= nil then
            return tonumber(count)
        end
    end

    return nil
end

-- Executa 'safeAddItems' com protecoes para evitar erro fatal quando API/item/container falha.
local function safeAddItems(container, itemType, count)
    if not container or not itemType or not isValidItemType(itemType) then
        return false, false, 0
    end

    local total = normalizeCount(count)
    local delivered = 0
    for _ = 1, total do
        local item = safeAddItem(container, itemType)
        if item then
            delivered = delivered + 1
            syncAddedItem(container, item)
        else
            break
        end
    end

    return delivered == total, delivered > 0, delivered
end

-- Executa 'safeGetItemInventory' com protecoes para evitar erro fatal quando API/item/container falha.
local function safeGetItemInventory(item)
    if not item then
        return nil
    end

    if item.getInventory then
        local ok, inventory = pcall(function()
            return item:getInventory()
        end)
        if ok and inventory then
            return inventory
        end
    end

    if item.getItemContainer then
        local ok, inventory = pcall(function()
            return item:getItemContainer()
        end)
        if ok then
            return inventory
        end
    end

    return nil
end

-- Executa 'safeSetItemName' com protecoes para evitar erro fatal quando API/item/container falha.
local function safeSetItemName(item, name)
    if not item or not name or not item.setName then
        return
    end

    pcall(function()
        item:setName(name)
    end)

    if item.setCustomName then
        pcall(function()
            item:setCustomName(true)
        end)
    end
end

-- Executa 'safeSetCapacity' com protecoes para evitar erro fatal quando API/item/container falha.
local function safeSetCapacity(target, capacity)
    if not target or not target.setCapacity then
        return
    end

    pcall(function()
        target:setCapacity(capacity)
    end)
end

-- Executa 'safeSetWeightReduction' com protecoes para evitar erro fatal quando API/item/container falha.
local function safeSetWeightReduction(target, weightReduction)
    if not target or not target.setWeightReduction then
        return
    end

    pcall(function()
        target:setWeightReduction(weightReduction)
    end)
end

-- Executa 'safeGetModData' com protecoes para evitar erro fatal quando API/item/container falha.
local function safeGetModData(item)
    if not item or not item.getModData then
        return nil
    end

    local ok, modData = pcall(function()
        return item:getModData()
    end)

    if ok then
        return modData
    end

    return nil
end

-- Executa uma acao de gameplay da missao, como aceitar, concluir, entregar ou consumir itens.
local function markContainerDirty(container)
    if not container then
        return
    end

    if container.setDirty then
        pcall(function()
            container:setDirty(true)
        end)
    end

    if container.setDrawDirty then
        pcall(function()
            container:setDrawDirty(true)
        end)
    end
end

-- Funcao auxiliar 'notifyAddedContainerItem' usada pelo fluxo do TheMission.
local function notifyAddedContainerItem(container, item)
    syncAddedItem(container, item)
end

-- Executa 'safeRemoveItem' com protecoes para evitar erro fatal quando API/item/container falha.
local function safeRemoveItem(container, item)
    if not container or not item then
        return
    end

    local removed = pcall(function()
        if container.DoRemoveItem then
            container:DoRemoveItem(item)
        elseif container.Remove then
            container:Remove(item)
        end
    end)

    if removed and sendRemoveItemFromContainer and (isClient() or isServer()) then
        pcall(function()
            sendRemoveItemFromContainer(container, item)
        end)
    end

    markContainerDirty(container)
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
local function getPlayerInventory(player)
    if not player or not player.getInventory then
        return nil
    end

    local ok, inventory = pcall(function()
        return player:getInventory()
    end)

    if ok then
        return inventory
    end

    return nil
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
local function getMissionID(mission)
    if type(mission) == "table" and mission.id then
        return tostring(mission.id)
    end
    return nil
end

-- Verifica uma condicao e devolve true/false para controlar a regra da missao.
function TM42.isPackedRewardType(itemType, count)
    return TM42.PackedRewardTypes[tostring(itemType)] == true and normalizeCount(count) >= 1
end

-- Verifica uma condicao e devolve true/false para controlar a regra da missao.
function TM42.shouldDropRewardOnGround(itemType, count)
    return false
end

-- Executa a entrega direta da recompensa no inventario do jogador.
local function giveDirectRewardToInventory(player, itemType, count)
    if not player or not itemType or not isValidItemType(itemType) then
        return false, false, 0
    end

    local inventory = getPlayerInventory(player)
    if not inventory then
        return false, false, 0
    end

    local deliveredAll, deliveredAny, deliveredCount = safeAddItems(inventory, itemType, count)
    if deliveredAny then
        markContainerDirty(inventory)
    end

    return deliveredAll, deliveredAny, deliveredCount
end

-- Compatibilidade com saves/configs antigas: recompensa "empacotada" agora
-- tambem e entregue direto, sem criar caixa ou pacote.
function TM42.givePackedReward(player, itemType, count, mission)
    return giveDirectRewardToInventory(player, itemType, count)
end

-- Executa uma acao de gameplay da missao, como aceitar, concluir, entregar ou consumir itens.
function TM42.giveRewardToInventory(player, itemType, count, mission)
    if not player or not itemType or not isValidItemType(itemType) then
        return false, false, 0
    end

    return giveDirectRewardToInventory(player, itemType, count)
end
