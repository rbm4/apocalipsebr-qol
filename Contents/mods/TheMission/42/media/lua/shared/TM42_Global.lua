-- TheMission - Missao Global (cooperativa): uma meta unica para o servidor inteiro.
-- Este modulo so tem a logica (sem rede e sem interface): o servidor e o modo solo
-- passam o "store" (ModData) e cuidam de entrega, envio e eventos.
require "TM42_Config"
require "TM42_Wallet"

local G = {}
TM42.Global = G

G.ModDataKey = "TM42_GlobalMission"
G.MISSION_ID = "tm_global"
G.DEFAULT_TARGET = 50000
G.MAX_TARGET = 10000000
G.DEFAULT_DAYS = 7
G.MAX_DAYS = 365
G.DEFAULT_COINS = 1000
G.MAX_REWARD_ITEMS = 12
G.MAX_NEEDS = 8
G.MAX_NEED_COUNT = 100000
G.MAX_ITEM_COUNT = 999
G.TOP_COUNT = 10
G.MAX_TITLE = 80
G.MAX_DESCRIPTION = 600
G.SYNC_INTERVAL_MS = 5000
G.SECONDS_PER_DAY = 86400
-- Quantas missoes Global podem estar ATIVAS ao mesmo tempo (Sandbox TM42.GlobalMaxActive, padrao 5).
G.DEFAULT_MAX_ACTIVE = 5
G.ABSOLUTE_MAX_ACTIVE = 20
-- Total guardado (ativas + concluidas/expiradas ainda nao encerradas pelo admin).
G.MAX_STORED = 20

local function whole(value, default)
    return TM42.toWholeNumber(value, default)
end

local function clamp(value, low, high)
    if value < low then return low end
    if value > high then return high end
    return value
end

local function cleanText(value, maxLength, singleLine)
    if type(value) ~= "string" then
        return ""
    end
    local text = value
    if singleLine then
        text = string.gsub(text, "[\r\n]+", " ")
    else
        text = string.gsub(text, "\r", "")
    end
    text = string.gsub(text, "^%s+", "")
    text = string.gsub(text, "%s+$", "")
    if #text > maxLength then
        text = string.sub(text, 1, maxLength)
    end
    return text
end

-- Valores iniciais do formulario do admin: 50.000 zumbis, 7 dias, 3 katanas + 1000 moedas.
function G.defaultDefinition()
    return {
        title = "",
        description = "",
        target = G.DEFAULT_TARGET,
        days = G.DEFAULT_DAYS,
        coins = G.DEFAULT_COINS,
        rewards = { { type = "Base.Katana", count = 3 } },
        needs = {}
    }
end

-- Texto dos itens pedidos no editor: "Base.Plank x50; =Base.Bottle x5". O prefixo "=" exige o item exato;
-- sem ele, qualquer variante de mesmo nome (cor/lado) vale.
function G.parseNeedsSpec(text)
    local list = TM42.MissionCatalog.parseRewardSpec(text)
    for _, entry in ipairs(list) do
        if type(entry.type) == "string" and string.sub(entry.type, 1, 1) == "=" then
            entry.type = string.gsub(string.sub(entry.type, 2), "^%s+", "")
            entry.variants = false
        end
    end
    return list
end

function G.formatNeedsSpec(list)
    local copy = {}
    for _, entry in ipairs(type(list) == "table" and list or {}) do
        local item = {}
        for key, value in pairs(entry) do item[key] = value end
        if item.type and item.variants == false then
            item.type = "=" .. tostring(item.type)
        end
        copy[#copy + 1] = item
    end
    return TM42.MissionCatalog.formatRewardSpec(copy)
end

-- Confere e limpa a definicao enviada pelo admin. Devolve (definicao, nil) ou (nil, motivo).
function G.sanitizeDefinition(def)
    if type(def) ~= "table" then
        return nil, "invalid"
    end

    local clean = {
        title = cleanText(def.title, G.MAX_TITLE, true),
        description = cleanText(def.description, G.MAX_DESCRIPTION, false),
        target = clamp(whole(def.target, 0), 0, G.MAX_TARGET),
        days = clamp(whole(def.days, G.DEFAULT_DAYS), 0, G.MAX_DAYS),
        coins = clamp(whole(def.coins, 0), 0, TM42.MAX_WALLET or 1000000),
        rewards = {},
        needs = {}
    }

    -- Itens que a comunidade precisa entregar (mesmo item repetido soma as quantidades).
    local seen = {}
    for _, need in ipairs(type(def.needs) == "table" and def.needs or {}) do
        local itemType = type(need) == "table" and type(need.type) == "string" and need.type or nil
        itemType = itemType and string.gsub(string.gsub(itemType, "^%s+", ""), "%s+$", "") or nil
        if not itemType or itemType == "" or #itemType > 120 or not TM42.isValidItemType(itemType) then
            return nil, "invalid_need"
        end
        local count = clamp(whole(need.count, 1), 1, G.MAX_NEED_COUNT)
        if seen[itemType] then
            seen[itemType].count = clamp(seen[itemType].count + count, 1, G.MAX_NEED_COUNT)
            if need.variants == false then seen[itemType].variants = false end
        else
            if #clean.needs >= G.MAX_NEEDS then
                return nil, "too_many_needs"
            end
            local entry = { type = itemType, count = count, variants = need.variants ~= false }
            seen[itemType] = entry
            clean.needs[#clean.needs + 1] = entry
        end
    end

    if clean.target <= 0 and #clean.needs == 0 then
        return nil, "no_goal"
    end

    local rewards = type(def.rewards) == "table" and def.rewards or {}
    for _, reward in ipairs(rewards) do
        if #clean.rewards >= G.MAX_REWARD_ITEMS then
            return nil, "too_many_rewards"
        end
        local itemType = type(reward) == "table" and type(reward.type) == "string" and reward.type or nil
        itemType = itemType and string.gsub(string.gsub(itemType, "^%s+", ""), "%s+$", "") or nil
        if not itemType or itemType == "" or #itemType > 120 or not TM42.isValidItemType(itemType) then
            return nil, "invalid_item"
        end
        clean.rewards[#clean.rewards + 1] = {
            type = itemType,
            count = clamp(whole(reward.count, 1), 1, G.MAX_ITEM_COUNT)
        }
    end

    if #clean.rewards == 0 and clean.coins <= 0 then
        return nil, "no_reward"
    end

    return clean, nil
end

local function copyRewards(source)
    local list = {}
    for _, reward in ipairs(type(source) == "table" and source or {}) do
        list[#list + 1] = { type = reward.type, count = reward.count }
    end
    return list
end

local function copyNeeds(source)
    local list = {}
    for _, need in ipairs(type(source) == "table" and source or {}) do
        list[#list + 1] = { type = need.type, target = whole(need.target, 1), current = whole(need.current, 0), variants = need.variants ~= false }
    end
    return list
end

local function copyCounts(source)
    local copy = {}
    for key, value in pairs(type(source) == "table" and source or {}) do
        copy[key] = whole(value, 0)
    end
    return copy
end

-- ---------------------------------------------------------------------------
-- Estado persistido (store.mission)
-- ---------------------------------------------------------------------------

function G.getMission(store)
    return type(store) == "table" and type(store.mission) == "table" and store.mission or nil
end

-- ---------------------------------------------------------------------------
-- Varias missoes Global ao mesmo tempo (store.missions). Cada missao e independente: as funcoes
-- abaixo (join, addKill, deliver...) continuam trabalhando com um "store" de uma missao so
-- ({ mission = ... }); G.slot(mission) cria esse store para uma missao da lista.
-- ---------------------------------------------------------------------------

function G.getMaxActive()
    local value = nil
    if SandboxVars and type(SandboxVars.TM42) == "table" then
        value = tonumber(SandboxVars.TM42.GlobalMaxActive)
    end
    if value == nil or value ~= value then
        value = G.DEFAULT_MAX_ACTIVE
    end
    return clamp(math.floor(value), 1, G.ABSOLUTE_MAX_ACTIVE)
end

-- Formato antigo (uma missao em store.mission) vira a lista store.missions.
function G.migrate(store)
    if type(store) ~= "table" then
        return
    end
    if type(store.missions) ~= "table" then
        store.missions = {}
    end
    if type(store.mission) == "table" then
        store.missions[#store.missions + 1] = store.mission
        store.mission = nil
    end
end

function G.list(store)
    if type(store) ~= "table" then
        return {}
    end
    G.migrate(store)
    return store.missions
end

function G.slot(mission)
    return { mission = mission }
end

function G.findBySerial(store, serial)
    serial = whole(serial, -1)
    for index, mission in ipairs(G.list(store)) do
        if whole(mission.serial, -2) == serial then
            return mission, index
        end
    end
    return nil, nil
end

function G.countActive(store)
    local total = 0
    for _, mission in ipairs(G.list(store)) do
        if mission.status == "active" then
            total = total + 1
        end
    end
    return total
end

-- Inicia uma missao NOVA (as outras continuam). Devolve (missao, nil) ou (nil, motivo).
-- Motivo "too_many": ja ha o maximo de missoes ativas (ou lixo demais guardado).
function G.startNew(store, def, now)
    local list = G.list(store)
    if G.countActive(store) >= G.getMaxActive() or #list >= G.MAX_STORED then
        return nil, "too_many"
    end
    local slot = { serial = whole(store.serial, 0) }
    local mission, reason = G.start(slot, def, now)
    if not mission then
        return nil, reason
    end
    store.serial = slot.serial
    list[#list + 1] = mission
    return mission, nil
end

-- Encerra e remove uma missao pelo numero de serie. Devolve true se removeu.
function G.stopBySerial(store, serial)
    local mission, index = G.findBySerial(store, serial)
    if not mission then
        return false
    end
    table.remove(store.missions, index)
    return true
end

-- Encerra todas. Devolve quantas foram removidas.
function G.stopAll(store)
    local total = #G.list(store)
    store.missions = {}
    return total
end

-- Prazo vencido em alguma? Devolve a lista das que acabaram de expirar.
function G.refreshAll(store, now)
    local expired = {}
    for _, mission in ipairs(G.list(store)) do
        if G.refresh(G.slot(mission), now) then
            expired[#expired + 1] = mission
        end
    end
    return expired
end

-- Inicia (ou reinicia) a missao. Qualquer missao anterior e substituida.
function G.start(store, def, now)
    local clean, reason = G.sanitizeDefinition(def)
    if not clean then
        return nil, reason
    end

    now = whole(now, 0)
    store.serial = whole(store.serial, 0) + 1
    local mission = {
        serial = store.serial,
        title = clean.title,
        description = clean.description,
        target = clean.target,
        kills = 0,
        startedAt = now,
        endsAt = clean.days > 0 and (now + clean.days * G.SECONDS_PER_DAY) or 0,
        status = "active",
        coins = clean.coins,
        rewards = clean.rewards,
        needs = {},
        participants = {}
    }
    for _, need in ipairs(clean.needs) do
        mission.needs[#mission.needs + 1] = { type = need.type, target = need.count, current = 0, variants = need.variants ~= false }
    end
    store.mission = mission
    return mission, nil
end

-- Encerra e remove a missao (some da janela de todos).
function G.stop(store)
    if G.getMission(store) then
        store.mission = nil
        return true
    end
    return false
end

-- Marca como expirada quando o prazo passou. Devolve true se mudou.
function G.refresh(store, now)
    local mission = G.getMission(store)
    if not mission or mission.status ~= "active" then
        return false
    end
    local endsAt = whole(mission.endsAt, 0)
    if endsAt > 0 and whole(now, 0) >= endsAt then
        mission.status = "expired"
        mission.finishedAt = endsAt
        return true
    end
    return false
end

-- Todo jogador que entra enquanto a missao esta ativa passa a participar.
-- Devolve true quando criou o registro.
function G.join(store, key, name)
    local mission = G.getMission(store)
    if not mission or type(key) ~= "string" or key == "" then
        return false
    end

    local participants = mission.participants
    local entry = participants[key]
    if entry then
        if type(name) == "string" and name ~= "" then
            entry.name = string.sub(name, 1, 64)
        end
        return false
    end

    if mission.status ~= "active" then
        return false
    end

    participants[key] = {
        name = type(name) == "string" and name ~= "" and string.sub(name, 1, 64) or key,
        kills = 0,
        items = {}
    }
    return true
end

-- Metas cumpridas? (meta de zumbis, se houver, e todos os itens pedidos)
function G.isComplete(mission)
    if type(mission) ~= "table" then
        return false
    end
    local target = whole(mission.target, 0)
    if target > 0 and whole(mission.kills, 0) < target then
        return false
    end
    for _, need in ipairs(type(mission.needs) == "table" and mission.needs or {}) do
        if whole(need.current, 0) < whole(need.target, 1) then
            return false
        end
    end
    return target > 0 or (type(mission.needs) == "table" and #mission.needs > 0)
end

local function markCompletedIfDone(mission, now)
    if mission.status == "active" and G.isComplete(mission) then
        mission.status = "completed"
        mission.completedAt = whole(now, 0)
        return true
    end
    return false
end

-- Soma uma morte. Devolve (contou, concluiu). Mortes de jogadores nunca diminuem o total.
-- Sem meta de zumbis, ou com ela ja cumprida, a morte nao conta.
function G.addKill(store, key, name, now)
    local mission = G.getMission(store)
    if not mission or mission.status ~= "active" then
        return false, false
    end
    local target = whole(mission.target, 0)
    if target <= 0 or whole(mission.kills, 0) >= target then
        return false, false
    end
    if G.refresh(store, now) then
        return false, false
    end

    G.join(store, key, name)
    local entry = mission.participants[key]
    if not entry then
        return false, false
    end

    entry.kills = whole(entry.kills, 0) + 1
    mission.kills = math.min(target, whole(mission.kills, 0) + 1)
    return true, markCompletedIfDone(mission, now)
end

-- Quantos itens deste tipo ainda faltam (0 = nao pedido ou ja completo).
function G.remainingNeed(mission, itemType)
    for _, need in ipairs(type(mission) == "table" and type(mission.needs) == "table" and mission.needs or {}) do
        if need.type == itemType then
            return math.max(0, whole(need.target, 1) - whole(need.current, 0))
        end
    end
    return 0
end

-- Registra itens entregues (o chamador ja removeu do inventario exatamente "amount").
-- Devolve (aceitos, concluiu). Nunca passa da meta: o chamador deve limitar com remainingNeed
-- ANTES de remover os itens.
function G.deliver(store, key, name, itemType, amount, now)
    local mission = G.getMission(store)
    amount = whole(amount, 0)
    if not mission or mission.status ~= "active" or amount <= 0 then
        return 0, false
    end
    if G.refresh(store, now) then
        return 0, false
    end

    local need = nil
    for _, candidate in ipairs(type(mission.needs) == "table" and mission.needs or {}) do
        if candidate.type == itemType then
            need = candidate
            break
        end
    end
    if not need then
        return 0, false
    end

    local accepted = math.min(amount, math.max(0, whole(need.target, 1) - whole(need.current, 0)))
    if accepted <= 0 then
        return 0, false
    end

    G.join(store, key, name)
    local entry = mission.participants[key]
    if not entry then
        return 0, false
    end

    need.current = whole(need.current, 0) + accepted
    entry.items = type(entry.items) == "table" and entry.items or {}
    entry.items[itemType] = whole(entry.items[itemType], 0) + accepted
    return accepted, markCompletedIfDone(mission, now)
end

-- Total entregue por um participante (todos os itens somados).
local function deliveredTotal(entry)
    local total = 0
    if entry and type(entry.items) == "table" then
        for _, value in pairs(entry.items) do
            total = total + whole(value, 0)
        end
    end
    return total
end

-- Progresso geral 0..1 (zumbis e itens contam pela fracao de cada meta, com o mesmo peso).
function G.progressOf(target, kills, needs)
    local sum, count = 0, 0
    target = whole(target, 0)
    if target > 0 then
        sum = sum + math.min(1, whole(kills, 0) / target)
        count = count + 1
    end
    for _, need in ipairs(type(needs) == "table" and needs or {}) do
        local goal = math.max(1, whole(need.target, 1))
        sum = sum + math.min(1, whole(need.current, 0) / goal)
        count = count + 1
    end
    return count > 0 and (sum / count) or 0
end

-- Participante com recompensa ainda nao entregue (so depois de concluida).
function G.getPending(store, key)
    local mission = G.getMission(store)
    if not mission or mission.status ~= "completed" then
        return nil
    end
    local entry = mission.participants[key]
    if entry and entry.claimed ~= true then
        return entry
    end
    return nil
end

-- ---------------------------------------------------------------------------
-- Dados enviados aos jogadores
-- ---------------------------------------------------------------------------

-- Parte igual para todos (ranking e contagem de participantes): calculada uma vez por envio.
function G.buildShared(store)
    local mission = G.getMission(store)
    if not mission then
        return nil
    end

    local list = {}
    local count = 0
    for _, entry in pairs(mission.participants) do
        count = count + 1
        local points = whole(entry.kills, 0) + deliveredTotal(entry)
        if points > 0 then
            list[#list + 1] = { name = entry.name, kills = whole(entry.kills, 0), items = deliveredTotal(entry), points = points }
        end
    end
    table.sort(list, function(a, b)
        if a.points ~= b.points then
            return a.points > b.points
        end
        return tostring(a.name) < tostring(b.name)
    end)
    local top = {}
    for index = 1, math.min(G.TOP_COUNT, #list) do
        top[index] = list[index]
    end
    return { participants = count, top = top }
end

-- Visao completa para um jogador (key). "shared" e opcional (cache de buildShared).
function G.snapshot(store, now, key, shared)
    local mission = G.getMission(store)
    if not mission then
        return nil
    end

    shared = shared or G.buildShared(store)
    local entry = key and mission.participants[key] or nil
    return {
        serial = mission.serial,
        title = mission.title or "",
        description = mission.description or "",
        target = mission.target,
        kills = mission.kills,
        startedAt = mission.startedAt,
        endsAt = mission.endsAt,
        finishedAt = mission.completedAt or mission.finishedAt,
        status = mission.status,
        coins = mission.coins,
        rewards = copyRewards(mission.rewards),
        needs = copyNeeds(mission.needs),
        participants = shared.participants,
        top = shared.top,
        mine = {
            joined = entry ~= nil,
            kills = entry and whole(entry.kills, 0) or 0,
            items = entry and copyCounts(entry.items) or {},
            claimed = entry ~= nil and entry.claimed == true
        },
        serverNow = whole(now, 0)
    }
end

-- ---------------------------------------------------------------------------
-- Lado do cliente: ultima visao recebida
-- ---------------------------------------------------------------------------

G.view = nil
G.views = {}
G.viewOffset = 0

local function clientNow()
    return TM42.getRealWorldTimestamp and TM42.getRealWorldTimestamp() or 0
end

-- Guarda as visoes recebidas (lista vazia = nenhuma missao). O deslocamento corrige a diferenca de relogio.
function G.setViews(list)
    local views = {}
    for _, snapshot in ipairs(type(list) == "table" and list or {}) do
        if type(snapshot) == "table" then
            snapshot.syntheticMission = nil
            views[#views + 1] = snapshot
        end
    end
    G.views = views
    G.view = views[1]
    G.viewOffset = views[1] and (whole(views[1].serverNow, 0) - clientNow()) or 0
end

-- Compatibilidade: uma visao so (nil = nenhuma).
function G.setView(snapshot)
    if type(snapshot) ~= "table" then
        G.setViews({})
    else
        G.setViews({ snapshot })
    end
end

-- Primeira visao (compatibilidade); use getViews() para todas.
function G.getView()
    return G.views[1]
end

function G.getViews()
    return G.views
end

function G.findView(serial)
    serial = whole(serial, -1)
    for _, view in ipairs(G.views) do
        if whole(view.serial, -2) == serial then
            return view
        end
    end
    return nil
end

-- Segundos que faltam para o prazo (nil = sem prazo ou ja encerrada).
function G.remainingSeconds(view)
    view = view or G.view
    if type(view) ~= "table" or view.status ~= "active" then
        return nil
    end
    local endsAt = whole(view.endsAt, 0)
    if endsAt <= 0 then
        return nil
    end
    return math.max(0, endsAt - (clientNow() + G.viewOffset))
end

-- "5d 3h", "3h 20m", "12m", "menos de 1m" (so letras curtas: igual em todos os idiomas).
function G.formatDuration(seconds)
    seconds = math.max(0, whole(seconds, 0))
    local days = math.floor(seconds / 86400)
    local hours = math.floor((seconds % 86400) / 3600)
    local minutes = math.floor((seconds % 3600) / 60)
    if days > 0 then
        return days .. "d " .. hours .. "h"
    end
    if hours > 0 then
        return hours .. "h " .. minutes .. "m"
    end
    return math.max(1, minutes) .. "m"
end

-- 1234 -> "1.2k", 50000 -> "50k" (cartao estreito da lista lateral).
function G.formatCompact(value)
    value = math.max(0, whole(value, 0))
    if value < 1000 then
        return tostring(value)
    end
    local thousands = value / 1000
    if value >= 10000 or math.abs(thousands - math.floor(thousands)) < 0.05 then
        return tostring(math.floor(thousands + 0.5)) .. "k"
    end
    return string.format("%.1fk", thousands)
end

-- Missao "de mentira" com o formato das missoes comuns, so para a janela reutilizar
-- o desenho das recompensas. Nunca entra no catalogo, nos slots nem no historico.
function G.buildMission(view)
    if type(view) ~= "table" then
        return nil
    end
    if view.syntheticMission then
        return view.syntheticMission
    end

    local killOnly = whole(view.target, 0) > 0 and #(type(view.needs) == "table" and view.needs or {}) == 0
    local title = view.title
    if type(title) ~= "string" or title == "" then
        local key = killOnly and "IGUI_TM42_Global_DefaultTitle" or "IGUI_TM42_Global_DefaultTitleMixed"
        title = getText and getText(key, TM42.formatCoins(view.target)) or "Global"
    end
    local description = view.description
    if type(description) ~= "string" or description == "" then
        local key = killOnly and "IGUI_TM42_Global_DefaultDesc" or "IGUI_TM42_Global_DefaultDescMixed"
        description = getText and getText(key, TM42.formatCoins(view.target)) or ""
    end

    local mission = {
        id = G.MISSION_ID .. "_" .. tostring(whole(view.serial, 0)),
        globalView = view,
        type = "global",
        isGlobal = true,
        letter = "G",
        title = title,
        description = description,
        targetCount = whole(view.target, 0),
        rewards = copyRewards(view.rewards),
        coins = view.coins,
        rewardMode = "all",
        isOneTime = true
    }
    view.syntheticMission = mission
    return mission
end

return G
