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

-- Confere, depois de alguns quadros, se o XP realmente subiu. A chamada global addXp pode "funcionar"
-- sem erro e mesmo assim nao somar nada (ex.: versao do jogo que mudou a funcao): nesse caso o XP
-- e aplicado direto no personagem, para a missao nunca pagar "XP fantasma".
local xpChecks = {}
local xpCheckRegistered = false
-- Espera em tempo real (4 s) antes de conferir: em servidor o XP volta por rede e pode demorar; conferir
-- cedo demais somaria o XP duas vezes. Sem relogio, cai para 400 quadros.
local XP_CHECK_TICKS = 400
local XP_CHECK_DELAY_MS = 4000

local function xpClockMs()
    if getTimestampMs then
        local ok, value = pcall(getTimestampMs)
        if ok and tonumber(value) then
            return tonumber(value)
        end
    end
    return nil
end

local function runXpChecks()
    local keep = {}
    local clock = xpClockMs()
    for _, check in ipairs(xpChecks) do
        check.ticks = check.ticks - 1
        local waiting
        if clock and check.dueMs then
            waiting = clock < check.dueMs
        else
            waiting = check.ticks > 0
        end
        if waiting then
            keep[#keep + 1] = check
        else
            local after = readPerkXp(check.player, check.perk)
            if after ~= nil and after <= check.before + 0.0001 then
                local ok = pcall(function()
                    check.player:getXp():AddXP(check.perk, check.amount)
                end)
                local final = readPerkXp(check.player, check.perk)
                print("TM42: addXp did not raise XP for " .. tostring(check.perkId) .. "; direct AddXP applied="
                    .. tostring(ok) .. " before=" .. tostring(check.before) .. " after=" .. tostring(final))
            end
        end
    end
    xpChecks = keep
    if #xpChecks == 0 and xpCheckRegistered and Events and Events.OnTick and Events.OnTick.Remove then
        Events.OnTick.Remove(runXpChecks)
        xpCheckRegistered = false
    end
end

local function queueXpCheck(player, perk, perkId, amount, before)
    if not (Events and Events.OnTick and Events.OnTick.Add) then
        return
    end
    local clock = xpClockMs()
    xpChecks[#xpChecks + 1] = {
        player = player, perk = perk, perkId = perkId, amount = amount, before = before,
        ticks = XP_CHECK_TICKS, dueMs = clock and (clock + XP_CHECK_DELAY_MS) or nil
    }
    if not xpCheckRegistered then
        Events.OnTick.Add(runXpChecks)
        xpCheckRegistered = true
    end
end

-- Entrega o XP ao personagem local. Devolve true quando a chamada foi feita.
function TM42.applyXp(player, perkId, amount)
    amount = TM42.sanitizeXpAmount(amount)
    local perk = TM42.findPerk(perkId)
    if not player or not perk or amount <= 0 then
        return false
    end
    local before = readPerkXp(player, perk)
    local called = false
    if addXp then
        called = pcall(function()
            addXp(player, perk, amount)
        end)
    end
    if not called then
        -- addXp ausente ou deu erro: soma direto no personagem.
        called = pcall(function()
            player:getXp():AddXP(perk, amount)
        end)
        return called
    end
    if before ~= nil then
        queueXpCheck(player, perk, perkId, amount, before)
    end
    return true
end

-- ---------------------------------------------------------------------------
-- XP em multijogador: o SERVIDOR soma o XP no personagem dele (quem manda no XP) e o CLIENTE confere
-- se o valor chegou; so aplica no personagem local se faltar. Assim o XP fica nos dois lados e nunca
-- e somado duas vezes nem "retirado" depois.
-- ---------------------------------------------------------------------------

-- Servidor: soma o XP direto no personagem. Devolve { before, after, delta } (valores nil se nao der para ler).
function TM42.applyXpServer(player, perkId, amount)
    amount = TM42.sanitizeXpAmount(amount)
    local perk = TM42.findPerk(perkId)
    if not player or not perk or amount <= 0 then
        return nil
    end
    local before = readPerkXp(player, perk)
    local ok = pcall(function()
        player:getXp():AddXP(perk, amount)
    end)
    local after = readPerkXp(player, perk)
    if (not ok or (before ~= nil and after ~= nil and after <= before + 0.0001)) and addXp then
        pcall(function()
            addXp(player, perk, amount)
        end)
        after = readPerkXp(player, perk)
    end
    local delta = (before ~= nil and after ~= nil) and (after - before) or nil
    print("TM42: server XP perk=" .. tostring(perkId) .. " amount=" .. tostring(amount) .. " before=" .. tostring(before)
        .. " after=" .. tostring(after) .. " delta=" .. tostring(delta))
    return { before = before, after = after, delta = delta }
end

local xpSyncJobs = {}
local xpSyncRegistered = false
local XP_SYNC_FIRST_MS = 3000
local XP_SYNC_SECOND_MS = 12000
local XP_SYNC_TICKS_FIRST = 300
local XP_SYNC_TICKS_SECOND = 900

local function runXpSyncJobs()
    local keep = {}
    local clock = xpClockMs()
    for _, job in ipairs(xpSyncJobs) do
        job.ticks = job.ticks - 1
        local waiting
        if clock and job.dueMs then
            waiting = clock < job.dueMs
        else
            waiting = job.ticks > 0
        end
        if waiting then
            keep[#keep + 1] = job
        else
            local now = readPerkXp(job.player, job.perk)
            if job.stage == 1 then
                local synced = job.syncedAtArrival
                if not synced and now ~= nil and job.base ~= nil then
                    local gained = now - job.base
                    if job.delta ~= nil and job.delta > 0 then
                        synced = gained >= job.delta * 0.9
                    else
                        synced = gained > 0.0001
                    end
                end
                local applied = false
                if not synced and now ~= nil then
                    -- O servidor nao repassou o XP ao cliente: aplica no personagem local (uma unica vez).
                    applied = pcall(function()
                        job.player:getXp():AddXP(job.perk, job.amount)
                    end)
                end
                local after = readPerkXp(job.player, job.perk)
                print("TM42: client XP perk=" .. tostring(job.perkId) .. " synced=" .. tostring(synced == true)
                    .. " appliedLocally=" .. tostring(applied) .. " base=" .. tostring(job.base)
                    .. " now=" .. tostring(now) .. " after=" .. tostring(after) .. " target=" .. tostring(job.target))
                -- Segunda conferencia: avisa no log se o valor voltou para tras (ajuda a achar quem desfaz o XP).
                job.stage = 2
                job.expected = after
                job.ticks = XP_SYNC_TICKS_SECOND
                job.dueMs = clock and (clock + XP_SYNC_SECOND_MS - XP_SYNC_FIRST_MS) or nil
                keep[#keep + 1] = job
            else
                if now ~= nil and job.expected ~= nil and now < job.expected - 0.5 then
                    print("TM42: WARNING client XP went back perk=" .. tostring(job.perkId)
                        .. " expected>=" .. tostring(job.expected) .. " now=" .. tostring(now))
                end
            end
        end
    end
    xpSyncJobs = keep
    if #xpSyncJobs == 0 and xpSyncRegistered and Events and Events.OnTick and Events.OnTick.Remove then
        Events.OnTick.Remove(runXpSyncJobs)
        xpSyncRegistered = false
    end
end

-- Cliente: confere (depois de alguns segundos) se o XP enviado pelo servidor chegou ao personagem local.
-- info = { target = XP total no servidor depois da soma, delta = quanto o servidor somou } (pode ser nil).
function TM42.reconcileXp(player, perkId, amount, info)
    amount = TM42.sanitizeXpAmount(amount)
    local perk = TM42.findPerk(perkId)
    if not player or not perk or amount <= 0 then
        return false
    end
    info = type(info) == "table" and info or {}
    local base = readPerkXp(player, perk)
    local target = tonumber(info.target)
    local delta = tonumber(info.delta)
    if base == nil then
        -- Nao da para ler o XP: cai para o jeito antigo (aplica direto).
        return TM42.applyXp(player, perkId, amount)
    end
    local clock = xpClockMs()
    xpSyncJobs[#xpSyncJobs + 1] = {
        player = player, perk = perk, perkId = perkId, amount = amount,
        base = base, target = target, delta = delta,
        syncedAtArrival = target ~= nil and base >= target - 0.5,
        stage = 1, ticks = XP_SYNC_TICKS_FIRST, dueMs = clock and (clock + XP_SYNC_FIRST_MS) or nil
    }
    if not xpSyncRegistered and Events and Events.OnTick and Events.OnTick.Add then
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
