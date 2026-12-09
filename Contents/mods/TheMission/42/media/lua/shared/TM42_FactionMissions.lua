-- TheMission - Missoes coletivas de faccao.
-- Reaproveita o motor da Missao Global (TM42.Global): cada faccao tem o seu proprio "store" por modelo
-- de missao. So logica (sem rede e sem interface): o servidor passa o ModData e cuida de entrega e envio.
--
-- Dados (ModData TM42.FactionMissions.ModDataKey):
--   root.templates[id] = { id, def, savedAt }   modelos criados pelo admin (def ja limpo, com factionXp)
--   root.order         = { id, ... }            ordem de exibicao
--   root.stores[nomeDaFaccao][id] = store       estado da missao daquela faccao (formato da Missao Global)
--   root.nextId        = numero                 contador dos ids "fm_<n>"
-- Participa da missao so quem contribuiu (matou zumbi ou entregou item); nao ha entrada automatica.
require "TM42_Config"
require "TM42_Wallet"
require "TM42_Global"

local G = TM42.Global
local FM = {}
TM42.FactionMissions = FM

FM.ModDataKey = "TM42_FactionMissions"
FM.MAX_TEMPLATES = 30
FM.MAX_FACTION_XP = 1000000
FM.MAX_FACTION_NAME = 64

local function whole(value, default)
    return TM42.toWholeNumber(value, default)
end

local function clamp(value, low, high)
    if value < low then return low end
    if value > high then return high end
    return value
end

local function shallowCopy(source)
    local copy = {}
    for key, value in pairs(source) do
        copy[key] = value
    end
    return copy
end

-- Garante os campos do ModData (nao apaga nada que ja exista).
function FM.ensureRoot(root)
    root.templates = type(root.templates) == "table" and root.templates or {}
    root.order = type(root.order) == "table" and root.order or {}
    root.stores = type(root.stores) == "table" and root.stores or {}
    root.nextId = whole(root.nextId, 0)
    return root
end

-- Confere e limpa um modelo enviado pelo admin: mesmas regras da Missao Global + "factionXp"
-- (XP da faccao ao concluir) e titulo obrigatorio. Aceita missao so com XP de faccao (sem moedas/itens).
-- Devolve (def, nil) ou (nil, motivo).
function FM.sanitizeTemplate(def)
    if type(def) ~= "table" then
        return nil, "invalid"
    end
    local xp = clamp(whole(def.factionXp, 0), 0, FM.MAX_FACTION_XP)

    local clean, reason = G.sanitizeDefinition(def)
    if not clean and reason == "no_reward" and xp > 0 then
        local probe = shallowCopy(def)
        probe.coins = 1
        clean, reason = G.sanitizeDefinition(probe)
        if clean then
            clean.coins = 0
        end
    end
    if not clean then
        return nil, reason
    end
    if clean.title == "" then
        return nil, "no_title"
    end
    clean.factionXp = xp
    return clean, nil
end

-- Cria (id = nil) ou atualiza (id existente) um modelo. Devolve (id, nil) ou (nil, motivo).
-- Atualizar NAO mexe nas missoes que as faccoes ja iniciaram (use FM.resetTemplate para reiniciar).
function FM.saveTemplate(root, def, id, now)
    FM.ensureRoot(root)
    local clean, reason = FM.sanitizeTemplate(def)
    if not clean then
        return nil, reason
    end
    if id ~= nil then
        if type(id) ~= "string" or not root.templates[id] then
            return nil, "unknown_template"
        end
    else
        if #root.order >= FM.MAX_TEMPLATES then
            return nil, "too_many_templates"
        end
        root.nextId = root.nextId + 1
        id = "fm_" .. tostring(root.nextId)
        root.order[#root.order + 1] = id
    end
    root.templates[id] = { id = id, def = clean, savedAt = whole(now, 0) }
    return id, nil
end

-- Apaga o estado do modelo em todas as faccoes (a proxima visita recomeca do zero).
function FM.resetTemplate(root, id)
    FM.ensureRoot(root)
    if type(id) ~= "string" or not root.templates[id] then
        return false
    end
    for _, byFaction in pairs(root.stores) do
        if type(byFaction) == "table" then
            byFaction[id] = nil
        end
    end
    return true
end

-- Remove o modelo e todo o estado dele.
function FM.removeTemplate(root, id)
    if not FM.resetTemplate(root, id) then
        return false
    end
    root.templates[id] = nil
    for index = #root.order, 1, -1 do
        if root.order[index] == id then
            table.remove(root.order, index)
        end
    end
    return true
end

-- Inicia o store a partir do modelo (moedas/XP ficam na missao). Devolve (missao, nil) ou (nil, motivo).
function FM.startStore(store, def, now)
    local startDef = shallowCopy(def)
    local coins = whole(def.coins, 0)
    if #(def.rewards or {}) == 0 and coins <= 0 then
        startDef.coins = 1 -- so para passar na validacao da Global; o valor real e restaurado abaixo
    end
    local mission, reason = G.start(store, startDef, now)
    if not mission then
        return nil, reason
    end
    mission.coins = coins
    mission.factionXp = whole(def.factionXp, 0)
    return mission, nil
end

-- Store da faccao para o modelo. create = true inicia a missao na primeira visita.
function FM.getStore(root, faction, id, now, create)
    if type(faction) ~= "string" or faction == "" or type(id) ~= "string" then
        return nil
    end
    FM.ensureRoot(root)
    local template = root.templates[id]
    if not template then
        return nil
    end
    local byFaction = root.stores[faction]
    if type(byFaction) ~= "table" then
        if not create then
            return nil
        end
        byFaction = {}
        root.stores[faction] = byFaction
    end
    local store = byFaction[id]
    if type(store) ~= "table" then
        if not create then
            return nil
        end
        store = {}
        local mission = FM.startStore(store, template.def, now)
        if not mission then
            return nil
        end
        byFaction[id] = store
    end
    return store
end

-- Visao de todas as missoes da faccao para um jogador (key = chave do historico dele).
-- Devolve uma lista { { id, factionXp, snapshot }, ... } na ordem dos modelos.
function FM.listFor(root, faction, now, key)
    FM.ensureRoot(root)
    local list = {}
    for _, id in ipairs(root.order) do
        local store = FM.getStore(root, faction, id, now, true)
        local mission = store and G.getMission(store) or nil
        if mission then
            G.refresh(store, now)
            list[#list + 1] = {
                id = id,
                factionXp = whole(mission.factionXp, 0),
                snapshot = G.snapshot(store, now, key, G.buildShared(store))
            }
        end
    end
    return list
end

-- Modelos para o editor do admin (sem estado das faccoes).
function FM.listTemplates(root)
    FM.ensureRoot(root)
    local list = {}
    for _, id in ipairs(root.order) do
        local template = root.templates[id]
        if template then
            list[#list + 1] = { id = id, def = template.def }
        end
    end
    return list
end

-- Percorre todos os stores: fn(faction, id, store). Usado para reenviar eventos pendentes.
function FM.forEachStore(root, fn)
    FM.ensureRoot(root)
    for faction, byFaction in pairs(root.stores) do
        if type(byFaction) == "table" then
            for id, store in pairs(byFaction) do
                fn(faction, id, store)
            end
        end
    end
end
