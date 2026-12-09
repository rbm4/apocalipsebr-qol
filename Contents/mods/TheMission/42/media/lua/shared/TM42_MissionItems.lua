-- TheMission - item consumption shared by SP and the MP authority.
require "TM42_Config"

-- Retorna ou resolve o dado usado pelo sistema de missoes.
local function getInventoryItemFullType(item)
    if not item or not item.getFullType then
        return nil
    end

    local ok, fullType = pcall(function()
        return item:getFullType()
    end)

    if ok then
        return fullType
    end

    return nil
end

-- "Familia" de um item: o nome que o jogador ve (ex.: todos os relogios "Digital Watch", todas as camisetas
-- "T-shirt"). Itens de cor/lado diferentes tem codigos diferentes no jogo mas o mesmo nome.
-- Devolve nil quando nao da para saber (item desconhecido); nesse caso so vale o codigo exato.
local familyCache = {}

function TM42.getItemFamily(fullType)
    if type(fullType) ~= "string" or fullType == "" then
        return nil
    end
    local cached = familyCache[fullType]
    if cached ~= nil then
        return cached or nil
    end

    local name = nil
    pcall(function()
        if TM42.findScriptItem and TM42.getItemDisplayName and TM42.findScriptItem(fullType) then
            name = TM42.getItemDisplayName(fullType)
        end
    end)

    if type(name) ~= "string" or name == "" or name == fullType or name == "???" then
        return nil
    end
    name = string.lower(string.gsub(string.gsub(name, "^%s+", ""), "%s+$", ""))
    familyCache[fullType] = name
    return name
end

-- Primeira palavra do codigo ("WristWatch_Left_DigitalRed" -> "wrist", "MilkBottle" -> "milk"). Serve de trava de
-- seguranca: dois itens so sao a mesma familia se tiverem o mesmo nome E a mesma raiz de codigo. Isso evita que
-- "Bottle" (garrafa de leite) aceite sucos ou garrafa artesanal, so porque o jogo usa o mesmo nome para todos.
local function familyStem(fullType)
    local id = string.match(fullType, "([^%.]+)$") or fullType
    local part = string.match(id, "^([^_]+)") or id
    local word = string.match(part, "^%u%l+")
    if not word or #word < 3 then
        word = part
    end
    return string.lower(word)
end

-- true quando o item "found" serve como o pedido "wanted": mesmo codigo, ou (com variantes) mesmo nome e raiz.
function TM42.itemTypesMatch(wanted, found, anyVariant)
    if wanted == found then
        return true
    end
    if anyVariant ~= true or type(wanted) ~= "string" or type(found) ~= "string" then
        return false
    end
    local family = TM42.getItemFamily(wanted)
    if family == nil or family ~= TM42.getItemFamily(found) then
        return false
    end
    return familyStem(wanted) == familyStem(found)
end

-- Item que nao pode ser entregue/consumido: vestido ou na mao (equipado) ou mochila/caixa com coisas dentro
-- (entregar levaria o conteudo junto).
local function isLockedForDelivery(item)
    local locked = false
    pcall(function()
        if item.isEquipped and item:isEquipped() then
            locked = true
        end
        if not locked and item.getInventory then
            local inner = item:getInventory()
            local contents = inner and inner.getItems and inner:getItems() or nil
            if contents and contents:size() > 0 then
                locked = true
            end
        end
    end)
    return locked
end

-- Comida podre (estragada) nao serve para missao nenhuma: nao conta na coleta nem na entrega.
-- Comida fresca ou apenas "velha" continua valendo. Itens que nao sao comida nunca sao podres.
local function isRottenFood(item)
    local rotten = false
    pcall(function()
        if item.isRotten and item:isRotten() then
            rotten = true
        end
    end)
    return rotten
end

-- Item com unidades (drenavel: linha, fita, gasolina, pilha...) usado so em parte. Nas missoes de coleta e
-- entrega um item parcial NAO conta: so vale o item CHEIO (uma linha com 1 unidade nao e igual a uma cheia).
local function isPartialDrainable(item)
    local partial = false
    pcall(function()
        if instanceof and instanceof(item, "DrainableComboItem") and item.getUsedDelta then
            if item:getUsedDelta() < 0.999 then
                partial = true
            end
        end
    end)
    return partial
end

-- Percorre o inventario do jogador e as mochilas/bolsas que ele carrega (recipientes dentro de recipientes,
-- ate MAX_BAG_DEPTH niveis). Chama visit(item, container) para cada item; para quando visit devolver true.
local MAX_BAG_DEPTH = 4

local function walkInventory(container, depth, visit)
    if not container or not container.getItems then
        return false
    end
    local ok, items = pcall(function()
        return container:getItems()
    end)
    if not ok or not items then
        return false
    end
    local okSize, size = pcall(function()
        return items:size()
    end)
    if not okSize or not size then
        return false
    end

    local bags = {}
    for index = 0, size - 1 do
        local okItem, item = pcall(function()
            return items:get(index)
        end)
        if okItem and item then
            if visit(item, container) then
                return true
            end
            if depth < MAX_BAG_DEPTH and item.getInventory then
                bags[#bags + 1] = item
            end
        end
    end

    for _, bag in ipairs(bags) do
        local okBag, inner = pcall(function()
            return bag:getInventory()
        end)
        if okBag and inner and walkInventory(inner, depth + 1, visit) then
            return true
        end
    end
    return false
end

-- Funcao auxiliar 'collectInventoryItemsByType' usada pelo fluxo do TheMission.
-- Procura no inventario principal E dentro das mochilas/bolsas carregadas. Cada resultado e { item, container }
-- (o recipiente onde o item esta, para remover do lugar certo).
-- Com anyVariant, aceita qualquer item de mesmo nome, mas pega primeiro os do codigo exato.
-- Por padrao ignora itens vestidos/equipados e recipientes com conteudo (includeLocked = true para contar tudo).
local function collectInventoryItemsByType(inventory, itemType, count, anyVariant, includeLocked, filter)
    local found = {}
    if not inventory or not itemType or not inventory.getItems then
        return found
    end

    local targetCount = math.max(1, math.floor(tonumber(count) or 1))
    local variants = {}

    walkInventory(inventory, 0, function(item, container)
        if not isRottenFood(item) and not isPartialDrainable(item) and (includeLocked == true or not isLockedForDelivery(item)) then
            local fullType = getInventoryItemFullType(item)
            if filter ~= nil and not filter(item) then
                -- item recusado pelo filtro do chamador (ex.: mercado so aceita item em estado de loja)
            elseif fullType == itemType then
                found[#found + 1] = { item = item, container = container }
                if #found >= targetCount then
                    return true
                end
            elseif anyVariant == true and fullType and TM42.itemTypesMatch(itemType, fullType, true) then
                variants[#variants + 1] = { item = item, container = container }
            end
        end
        return false
    end)

    for _, entry in ipairs(variants) do
        if #found >= targetCount then
            break
        end
        found[#found + 1] = entry
    end

    return found
end

-- Executa uma acao de gameplay da missao, como aceitar, concluir, entregar ou consumir itens.
local function markInventoryDirty(inventory)
    if not inventory then
        return
    end

    if inventory.setDirty then
        pcall(function()
            inventory:setDirty(true)
        end)
    end

    if inventory.setDrawDirty then
        pcall(function()
            inventory:setDrawDirty(true)
        end)
    end
end

-- Remove ou limpa estado temporario/permanente ligado as missoes.
local function removeInventoryItemSafely(inventory, item)
    if not inventory or not item then
        return false
    end

    local itemID = nil
    if item.getID then
        local okID, resolvedID = pcall(function()
            return item:getID()
        end)
        if okID then
            itemID = resolvedID
        end
    end

    local ok = pcall(function()
        if inventory.DoRemoveItem then
            inventory:DoRemoveItem(item)
        elseif inventory.Remove then
            inventory:Remove(item)
        else
            error("inventory has no remove method")
        end
    end)

    if not ok then
        return false
    end

    local removed = false
    if itemID ~= nil and inventory.containsID then
        local okContains, stillContains = pcall(function()
            return inventory:containsID(itemID)
        end)
        if okContains then
            removed = not stillContains
        end
    end

    if not removed and itemID ~= nil and inventory.getItemWithID then
        local okLookup, itemInContainer = pcall(function()
            return inventory:getItemWithID(itemID)
        end)
        if okLookup then
            removed = itemInContainer == nil
        end
    end

    if not removed and item.getContainer then
        local okContainer, itemContainer = pcall(function()
            return item:getContainer()
        end)
        if okContainer then
            removed = itemContainer ~= inventory
        end
    end

    if not removed then
        return false
    end

    if sendRemoveItemFromContainer and (isClient() or isServer()) then
        pcall(function()
            sendRemoveItemFromContainer(inventory, item)
        end)
    end

    markInventoryDirty(inventory)
    return true
end

-- Missao de coleta aceita variantes do mesmo nome, a menos que o admin tenha pedido o item exato.
function TM42.missionAcceptsVariants(mission)
    return type(mission) == "table" and mission.exactItem ~= true
end

-- Executa uma acao de gameplay da missao, como aceitar, concluir, entregar ou consumir itens.
function TM42.consumeGatherRequiredItems(player, mission)
    if not mission or mission.type ~= "gather" or mission.consumeRequiredItems ~= true then
        return true
    end

    if not player or not player.getInventory or not mission.requiredItem then
        return false
    end

    local inventory = player:getInventory()
    if not inventory then
        return false
    end

    local requiredCount = math.max(1, math.floor(tonumber(mission.targetCount) or 1))
    local items = collectInventoryItemsByType(inventory, mission.requiredItem, requiredCount, TM42.missionAcceptsVariants(mission))
    if #items < requiredCount then
        return false
    end

    local removed = {}
    for _, entry in ipairs(items) do
        if removeInventoryItemSafely(entry.container, entry.item) then
            removed[#removed + 1] = entry.item
        else
            for _ = 1, #removed do
                local restored = inventory.AddItem and inventory:AddItem(mission.requiredItem) or nil
                if restored and sendAddItemToContainer and (isClient() or isServer()) then
                    pcall(function()
                        sendAddItemToContainer(inventory, restored)
                    end)
                end
            end
            markInventoryDirty(inventory)
            return false
        end
    end

    return #removed >= requiredCount
end


-- Quantos itens deste tipo ha no inventario principal do jogador (mesmo criterio das missoes de coleta).
function TM42.countInventoryItemsByType(player, itemType, anyVariant, includeLocked)
    if not player or not player.getInventory or type(itemType) ~= "string" then
        return 0
    end
    local inventory = player:getInventory()
    if not inventory then
        return 0
    end
    return #collectInventoryItemsByType(inventory, itemType, 100000, anyVariant, includeLocked)
end

-- Quantos itens deste tipo com unidades faltando (parciais) o jogador tem. Eles NAO contam nas missoes;
-- a janela usa este numero para avisar "N parciais nao contam".
function TM42.countPartialItemsByType(player, itemType, anyVariant)
    if not player or not player.getInventory or type(itemType) ~= "string" then
        return 0
    end
    local inventory = player:getInventory()
    if not inventory then
        return 0
    end
    local total = 0
    walkInventory(inventory, 0, function(item)
        if not isRottenFood(item) and not isLockedForDelivery(item) and isPartialDrainable(item) then
            local fullType = getInventoryItemFullType(item)
            if fullType and (fullType == itemType or (anyVariant == true and TM42.itemTypesMatch(itemType, fullType, true))) then
                total = total + 1
            end
        end
        return false
    end)
    return total
end

-- Remove ate "count" itens deste tipo do inventario principal. Devolve quantos foram removidos de fato
-- (pode ser menos que o pedido); nunca devolve itens ja removidos.
function TM42.removeInventoryItemsByType(player, itemType, count, anyVariant)
    local wanted = math.max(0, math.floor(tonumber(count) or 0))
    if wanted <= 0 or not player or not player.getInventory or type(itemType) ~= "string" then
        return 0
    end
    local inventory = player:getInventory()
    if not inventory then
        return 0
    end

    local items = collectInventoryItemsByType(inventory, itemType, wanted, anyVariant)
    local removed = 0
    for _, entry in ipairs(items) do
        if removeInventoryItemSafely(entry.container, entry.item) then
            removed = removed + 1
        end
    end
    return removed
end

-- ---------------------------------------------------------------------------
-- Mercado entre jogadores: so itens "como novos" podem ser anunciados. O comprador recebe um
-- item novo do mesmo tipo, entao um item gasto, quebrado, pela metade ou estragado nao pode ser
-- anunciado (senao o mercado serviria para "consertar" itens de graca).
-- ---------------------------------------------------------------------------
-- Chamada segura de um metodo sem argumentos do item (nil se nao existir ou der erro).
local function call0(item, method)
    if not item or not item[method] then
        return nil
    end
    local ok, value = pcall(function()
        return item[method](item)
    end)
    if ok then
        return value
    end
    return nil
end

local function isKind(item, className)
    local ok, result = pcall(function()
        return instanceof and instanceof(item, className) == true
    end)
    return ok and result == true
end

-- Detalhes do item para a descricao do anuncio (so numeros e textos curtos, vai pela rede e pelo ModData):
--   cond (0-100, so arma/ferramenta/roupa/bolsa), uses {now,max} ou charge (0-100) em item com unidades,
--   food {state = fresh/stale/rotten, portion = 0-100, cooked, burnt}, holes, patches (roupa),
--   fluid {name, amount, cap} (recipiente com liquido).
function TM42.getItemInfo(item)
    local info = {}
    if not item then
        return info
    end

    if isKind(item, "HandWeapon") or isKind(item, "Clothing") or isKind(item, "InventoryContainer") then
        local cond, condMax = call0(item, "getCondition"), call0(item, "getConditionMax")
        if cond and condMax and condMax > 0 then
            info.cond = math.max(0, math.min(100, math.floor(cond * 100 / condMax + 0.5)))
        end
    end

    if isKind(item, "DrainableComboItem") then
        local used, perUse = call0(item, "getUsedDelta"), call0(item, "getUseDelta")
        if used then
            if perUse and perUse > 0 then
                local maxUses = math.max(1, math.floor(1 / perUse + 0.5))
                info.uses = { now = math.max(0, math.min(maxUses, math.floor(used / perUse + 0.5))), max = maxUses }
            else
                info.charge = math.max(0, math.min(100, math.floor(used * 100 + 0.5)))
            end
        end
    end

    if isKind(item, "Food") then
        local state = "fresh"
        if call0(item, "isRotten") then
            state = "rotten"
        elseif item.isFresh and not call0(item, "isFresh") then
            state = "stale"
        end
        local food = { state = state }
        local hunger, baseHunger = call0(item, "getHungChange"), call0(item, "getBaseHunger")
        if hunger and baseHunger and baseHunger ~= 0 then
            food.portion = math.max(0, math.min(100, math.floor(hunger / baseHunger * 100 + 0.5)))
        end
        if call0(item, "isCooked") then food.cooked = true end
        if call0(item, "isBurnt") then food.burnt = true end
        info.food = food
    end

    if isKind(item, "Clothing") then
        info.holes = math.max(0, math.floor(tonumber(call0(item, "getHolesNumber")) or 0))
        info.patches = math.max(0, math.floor(tonumber(call0(item, "getPatchesNumber")) or 0))
    end

    pcall(function()
        local container = call0(item, "getFluidContainer")
        if container then
            local amount, cap = call0(container, "getAmount"), call0(container, "getCapacity")
            if amount and cap and cap > 0 then
                local fluid = { amount = math.floor(amount * 100 + 0.5) / 100, cap = math.floor(cap * 100 + 0.5) / 100 }
                local primary = call0(container, "getPrimaryFluid")
                local name = primary and call0(primary, "getDisplayName") or nil
                if type(name) == "string" and name ~= "" then
                    fluid.name = string.sub(name, 1, 40)
                end
                info.fluid = fluid
            end
        end
    end)

    return info
end

function TM42.isItemPristine(item)
    if not item then
        return false
    end
    local pristine = true
    pcall(function()
        if item.getCondition and item.getConditionMax then
            if item:getCondition() < item:getConditionMax() then
                pristine = false
                return
            end
        end
        if instanceof and instanceof(item, "DrainableComboItem") and item.getUsedDelta then
            if item:getUsedDelta() < 0.999 then
                pristine = false
                return
            end
        end
        if instanceof and instanceof(item, "Clothing") then
            if (tonumber(call0(item, "getHolesNumber")) or 0) > 0 or (tonumber(call0(item, "getPatchesNumber")) or 0) > 0 then
                pristine = false
                return
            end
        end
        if instanceof and instanceof(item, "Food") then
            if item.isRotten and item:isRotten() then
                pristine = false
                return
            end
            if item.isFresh and not item:isFresh() then
                pristine = false
                return
            end
            if item.getHungChange and item.getBaseHunger then
                if math.abs(item:getHungChange() - item:getBaseHunger()) > 0.001 then
                    pristine = false
                    return
                end
            end
        end
    end)
    return pristine
end

local function isListable(item)
    return not isLockedForDelivery(item) and TM42.isItemPristine(item)
end

-- Itens do jogador que podem ser anunciados, agrupados por tipo: { {type, count}, ... } (ordem alfabetica).
function TM42.getListableInventory(player)
    local groups, order = {}, {}
    if not player or not player.getInventory then
        return order
    end
    local inventory = player:getInventory()
    if not inventory then
        return order
    end
    walkInventory(inventory, 0, function(item)
        if isListable(item) then
            local fullType = getInventoryItemFullType(item)
            if fullType then
                local group = groups[fullType]
                if not group then
                    group = { type = fullType, count = 0, info = TM42.getItemInfo(item) }
                    groups[fullType] = group
                    order[#order + 1] = group
                end
                group.count = group.count + 1
            end
        end
        return false
    end)
    table.sort(order, function(a, b)
        return a.type < b.type
    end)
    return order
end

-- Tira do inventario (e das mochilas) exatamente "count" itens deste tipo, so se TODOS puderem ser
-- anunciados. Tudo ou nada: se algo falhar, devolve o que ja foi retirado. Devolve true/false, motivo.
function TM42.removeListableItems(player, itemType, count)
    local wanted = math.max(1, math.floor(tonumber(count) or 1))
    if not player or not player.getInventory or type(itemType) ~= "string" then
        return false, "invalid_item"
    end
    local inventory = player:getInventory()
    if not inventory then
        return false, "invalid_item"
    end
    local items = collectInventoryItemsByType(inventory, itemType, wanted, false, false, TM42.isItemPristine)
    if #items < wanted then
        return false, "not_enough"
    end
    local info = TM42.getItemInfo(items[1].item)
    local removed = 0
    for _, entry in ipairs(items) do
        if removeInventoryItemSafely(entry.container, entry.item) then
            removed = removed + 1
        else
            for _ = 1, removed do
                local restored = inventory.AddItem and inventory:AddItem(itemType) or nil
                if restored and sendAddItemToContainer and (isClient() or isServer()) then
                    pcall(function()
                        sendAddItemToContainer(inventory, restored)
                    end)
                end
            end
            markInventoryDirty(inventory)
            return false, "remove_failed"
        end
    end
    return true, nil, info
end
