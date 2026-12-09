-- TheMission - plano de recompensa da missao: itens, moedas e XP de habilidade.
-- Cada missao pode entregar os tres tipos de recompensa. O campo rewardMode diz
-- quais deles sao "ou" (o jogador escolhe um) e quais sao "e" (recebe todos).
-- Missoes antigas nao tem XP nem rewardMode: continuam "item ou moeda".
TM42 = TM42 or {}

TM42.MAX_XP_REWARD = 100000
TM42.DEFAULT_REWARD_MODE = "ic_x"
-- Ordem usada na tela de edicao.
TM42.REWARD_MODES = { "all", "ic_x", "i_cx", "icx" }

-- Grupo "ou" de cada modo (o que fica fora do grupo e entregue sempre).
--   all  : item + moeda + XP
--   ic_x : (item ou moeda) + XP        [padrao; sem XP = comportamento antigo]
--   i_cx : item + (moeda ou XP)
--   icx  : item ou moeda ou XP
local MODE_GROUPS = {
    all = {},
    ic_x = { "items", "coins" },
    i_cx = { "coins", "xp" },
    icx = { "items", "coins", "xp" }
}

local KIND_ORDER = { "items", "coins", "xp" }

function TM42.isValidRewardMode(mode)
    return type(mode) == "string" and MODE_GROUPS[mode] ~= nil
end

function TM42.normalizeRewardMode(mode)
    if TM42.isValidRewardMode(mode) then
        return mode
    end
    return TM42.DEFAULT_REWARD_MODE
end

-- Nome interno da habilidade (ex.: "Woodwork"): so letras, numeros e "_".
function TM42.sanitizeXpPerkId(value)
    if type(value) ~= "string" then
        return nil
    end
    if #value < 1 or #value > 40 or not string.match(value, "^%a[%w_]*$") then
        return nil
    end
    return value
end

-- Numero inteiro seguro: devolve "default" para texto invalido, NaN ou infinito
-- (comparacoes com NaN dao sempre falso e deixariam passar valores corrompidos).
function TM42.toWholeNumber(value, default)
    local number = tonumber(value)
    if number == nil or number ~= number or number == math.huge or number == -math.huge then
        return default
    end
    return math.floor(number)
end

function TM42.sanitizeXpAmount(value)
    return math.max(0, math.min(TM42.MAX_XP_REWARD, TM42.toWholeNumber(value, 0)))
end

-- Habilidade e quantidade de XP da missao (nil, 0 quando nao ha XP).
function TM42.getMissionXp(mission)
    if type(mission) ~= "table" then
        return nil, 0
    end
    local perk = TM42.sanitizeXpPerkId(mission.xpPerk)
    local amount = TM42.sanitizeXpAmount(mission.xpAmount)
    if not perk or amount <= 0 then
        return nil, 0
    end
    return perk, amount
end

-- Monta o plano: o que existe, o que e entregue sempre e o que o jogador escolhe.
function TM42.getRewardPlan(mission)
    local itemCount = mission and TM42.getMissionRewards and #(TM42.getMissionRewards(mission) or {}) or 0
    local coins = math.max(0, math.floor(tonumber(mission and mission.coins) or 0))
    local xpPerk, xpAmount = TM42.getMissionXp(mission)
    local mode = TM42.normalizeRewardMode(mission and mission.rewardMode)

    local present = { items = itemCount > 0, coins = coins > 0, xp = xpAmount > 0 }
    local inGroup = {}
    for _, kind in ipairs(MODE_GROUPS[mode]) do
        inGroup[kind] = true
    end

    local choices, always, order = {}, {}, {}
    for _, kind in ipairs(KIND_ORDER) do
        if present[kind] then
            order[#order + 1] = kind
            if inGroup[kind] then
                choices[#choices + 1] = kind
            else
                always[#always + 1] = kind
            end
        end
    end
    -- Um grupo "ou" com um unico membro nao e escolha: e entregue sempre.
    if #choices < 2 then
        for _, kind in ipairs(choices) do
            always[#always + 1] = kind
        end
        choices = {}
    end

    return {
        mode = mode,
        present = present,
        order = order,
        always = always,
        choices = choices,
        isChoice = {},
        coins = coins,
        xpPerk = xpPerk,
        xpAmount = xpAmount,
        itemCount = itemCount
    }
end

-- Quais tipos entregar agora: tudo que e "sempre" + a escolha do jogador.
-- Escolha invalida ou ausente cai no primeiro tipo do grupo (itens, se houver).
function TM42.resolveRewardGrant(plan, choice)
    local grant = {}
    for _, kind in ipairs(plan.always) do
        grant[kind] = true
    end
    local picked = nil
    if #plan.choices >= 2 then
        for _, kind in ipairs(plan.choices) do
            if choice == kind then
                picked = kind
            end
        end
        picked = picked or plan.choices[1]
        grant[picked] = true
    end
    return grant, picked
end

function TM42.planHasChoice(plan, kind)
    for _, entry in ipairs(plan.choices) do
        if entry == kind then
            return true
        end
    end
    return false
end

-- ---------------------------------------------------------------------------
-- Habilidades do jogo (nome, lista para o admin e entrega do XP)
-- ---------------------------------------------------------------------------
-- Lista de apoio caso o jogo nao exponha a lista de habilidades; ids que o
-- jogo nao reconhecer sao descartados na hora de montar a lista.
local FALLBACK_PERKS = {
    "Fitness", "Strength", "Sprinting", "Lightfoot", "Nimble", "Sneak",
    "Axe", "Blunt", "SmallBlunt", "LongBlade", "SmallBlade", "Spear", "Maintenance",
    "Woodwork", "Cooking", "Farming", "Doctor", "Electricity", "MetalWelding", "Mechanics", "Tailoring",
    "Aiming", "Reloading", "Fishing", "Trapping", "PlantScavenging", "Tracking",
    "Blacksmith", "Masonry", "Carving", "Pottery", "Glassmaking", "Butchering", "Husbandry", "FlintKnapping"
}

-- Devolve o objeto de habilidade do jogo, ou nil se o id nao existir.
function TM42.findPerk(perkId)
    perkId = TM42.sanitizeXpPerkId(perkId)
    if not perkId or not Perks then
        return nil
    end
    local ok, perk = pcall(function()
        if Perks.FromString then
            return Perks.FromString(perkId)
        end
        return Perks[perkId]
    end)
    if not ok or perk == nil then
        return nil
    end
    if Perks.MAX ~= nil and perk == Perks.MAX then
        return nil
    end
    return perk
end

-- Fora do jogo (sem a tabela Perks) nao ha como conferir: aceita o id.
function TM42.isValidPerkId(perkId)
    if not TM42.sanitizeXpPerkId(perkId) then
        return false
    end
    if not Perks then
        return true
    end
    return TM42.findPerk(perkId) ~= nil
end

-- Nomes ja resolvidos (a interface pede o nome da habilidade a cada frame).
local perkNameCache = {}

function TM42.getPerkDisplayName(perkId)
    perkId = tostring(perkId or "")
    local cachedName = perkNameCache[perkId]
    if cachedName then
        return cachedName
    end
    local resolved = TM42.resolvePerkDisplayName(perkId)
    if resolved ~= perkId then
        perkNameCache[perkId] = resolved
    end
    return resolved
end

function TM42.resolvePerkDisplayName(perkId)
    local perk = TM42.findPerk(perkId)
    if perk and PerkFactory then
        local ok, name = pcall(function()
            if PerkFactory.getPerkName then
                return PerkFactory.getPerkName(perk)
            end
            local info = PerkFactory.getPerk and PerkFactory.getPerk(perk) or nil
            return info and info:getName() or nil
        end)
        if ok and type(name) == "string" and name ~= "" then
            return name
        end
    end
    local text = getTextOrNull and getTextOrNull("IGUI_perks_" .. perkId) or nil
    if type(text) == "string" and text ~= "" then
        return text
    end
    return perkId
end

-- Lista {id, name} das habilidades que o admin pode escolher, em ordem alfabetica.
function TM42.getSelectableXpPerks()
    local list, seen = {}, {}
    local function add(id)
        id = TM42.sanitizeXpPerkId(id)
        if id and not seen[id] and id ~= "None" and id ~= "MAX" and TM42.isValidPerkId(id) then
            seen[id] = true
            list[#list + 1] = { id = id, name = TM42.getPerkDisplayName(id) }
        end
    end

    -- Habilidades reais do jogo (sem as categorias, que nao tem "pai" de verdade).
    pcall(function()
        local perkList = PerkFactory and PerkFactory.PerkList
        if not perkList then return end
        for index = 0, perkList:size() - 1 do
            local perk = perkList:get(index)
            local parent = perk:getParent()
            local parentName = parent ~= nil and tostring(parent) or "None"
            if parentName ~= "None" and parentName ~= "nil" then
                add(tostring(perk:getId()))
            end
        end
    end)
    if #list < 5 then
        for _, id in ipairs(FALLBACK_PERKS) do
            add(id)
        end
    end

    table.sort(list, function(a, b)
        return string.lower(a.name) < string.lower(b.name)
    end)
    return list
end

-- XP atual do personagem em uma habilidade (nil se nao der para ler).
local function readPerkXp(player, perk)
    local value = nil
    pcall(function()
        value = player:getXp():getXP(perk)
    end)
    return tonumber(value)
end

local function xpClockMs()
    if getTimestampMs then
        local ok, value = pcall(getTimestampMs)
        if ok and tonumber(value) then
            return tonumber(value)
        end
    end
    return nil
end

-- Recompensas de missao usam XP fixo. O overload de dois argumentos aplica
-- multiplicadores e exige um jogador local, o que exclui o servidor dedicado.
function TM42.applyXp(player, perkId, amount)
    amount = TM42.sanitizeXpAmount(amount)
    local perk = TM42.findPerk(perkId)
    if not player or not perk or amount <= 0 then
        return false
    end
    return pcall(function()
        player:getXp():AddXP(perk, amount, true)
    end)
end

function TM42.applyXpServer(player, perkId, amount)
    amount = TM42.sanitizeXpAmount(amount)
    local perk = TM42.findPerk(perkId)
    if not player or not perk or amount <= 0 then
        return nil
    end
    local before = readPerkXp(player, perk)
    local ok, err = pcall(function()
        player:getXp():AddXP(perk, amount, false, false, true)
    end)
    if not ok then
        print("TM42: could not award server XP perk=" .. tostring(perkId) .. " error=" .. tostring(err))
        return nil
    end
    local after = readPerkXp(player, perk)
    local delta = (before ~= nil and after ~= nil) and (after - before) or nil
    if delta and delta > 0 and addXp then
        -- Build 42's server addXp also refreshes the engine's XP checker.
        -- A zero grant refreshes its baseline without adding more XP.
        local refreshed, refreshError = pcall(addXp, player, perk, 0)
        if not refreshed then
            print("TM42: could not refresh server XP baseline: " .. tostring(refreshError))
        end
    end
    print("TM42: server XP perk=" .. tostring(perkId) .. " amount=" .. tostring(amount) .. " before=" .. tostring(before)
        .. " after=" .. tostring(after) .. " delta=" .. tostring(delta))
    return { before = before, after = after, delta = delta }
end

local xpSyncJobs = {}
local xpSyncRegistered = false
local XP_SYNC_DELAY_MS = 3000
local XP_SYNC_TICKS = 300

local function runXpSyncJobs()
    local keep = {}
    local clock = xpClockMs()
    for _, job in ipairs(xpSyncJobs) do
        job.ticks = job.ticks - 1
        local now = readPerkXp(job.player, job.perk)
        local synced = now ~= nil and now >= job.target - 0.0001
        local expired = clock and job.dueMs and clock >= job.dueMs
            or (not clock or not job.dueMs) and job.ticks <= 0
        if synced or expired then
            print("TM42: client XP perk=" .. tostring(job.perkId) .. " synced=" .. tostring(synced)
                .. " now=" .. tostring(now) .. " target=" .. tostring(job.target))
        else
            keep[#keep + 1] = job
        end
    end
    xpSyncJobs = keep
    if #xpSyncJobs == 0 and xpSyncRegistered then
        Events.OnTick.Remove(runXpSyncJobs)
        xpSyncRegistered = false
    end
end

-- O cliente aguarda a sincronizacao nativa de XP e apenas registra o resultado.
function TM42.reconcileXp(player, perkId, target)
    local perk = TM42.findPerk(perkId)
    if not player or not perk or type(target) ~= "number" then
        return false
    end
    local clock = xpClockMs()
    xpSyncJobs[#xpSyncJobs + 1] = {
        player = player, perk = perk, perkId = perkId, target = target,
        ticks = XP_SYNC_TICKS, dueMs = clock and clock + XP_SYNC_DELAY_MS or nil
    }
    if not xpSyncRegistered then
        Events.OnTick.Add(runXpSyncJobs)
        xpSyncRegistered = true
    end
    return true
end

-- Texto curto do XP da missao (ex.: "50 XP Carpintaria") para listas e dicas.
function TM42.getXpRewardText(mission)
    local perk, amount = TM42.getMissionXp(mission)
    if not perk then
        return nil
    end
    -- Monta o texto direto (sem chave de traducao): "%1/%2" em getText sem argumentos
    -- gera aviso MissingFormatArgument no log do jogo.
    return tostring(amount) .. " XP " .. TM42.getPerkDisplayName(perk)
end
