-- TheMission - emboscada: missao "reach" com contagem, spawn de zumbis e extermino.
-- Fluxo: jogador chega no ponto -> contagem na tela -> zumbis aparecem -> o jogador
-- precisa mata-los para concluir a missao.
--
-- Este modulo e logica pura (maquina de estados). Quem decide o mundo (posicao do
-- jogador, spawn, envio de mensagens) e injetado em "env", assim o mesmo codigo roda
-- no servidor (multiplayer) e no cliente (solo) e pode ser testado sem o jogo.
require "TM42_RewardPlan"
TM42 = TM42 or {}

-- Maximo de zumbis por emboscada: padrao 60, ajustavel no Sandbox (TM42.AmbushMaxZombies, ate 500).
-- AmbushMaxCount/AmbushHardCap guardam so o padrao; o valor em uso vem de TM42.getAmbushMaxCount().
TM42.AmbushMaxCount = 60
TM42.AmbushAbsoluteMax = 500
TM42.AmbushMaxDelay = 120
TM42.AmbushDefaultDelay = 5
TM42.AmbushMaxSpawnRadius = 40
TM42.AmbushDefaultSpawnRadius = 4
-- Se o jogador se afastar mais que isso, a emboscada e cancelada (os zumbis
-- descarregam do mapa e a missao ficaria travada).
TM42.AmbushAbandonDistance = 60
-- "Area de falha": distancia ao ponto da emboscada a partir da qual a luta e dada como perdida.
-- O admin pode definir por missao (campo ambushFailRadius, 20 a 300 blocos). Sem valor, e automatica: 60
-- blocos ate 60 zumbis e cresce com a horda (500 zumbis -> cerca de 190), para o jogador ter onde fugir
-- e puxar a horda sem perder a missao.
TM42.AmbushMinFailRadius = 20
TM42.AmbushMaxFailRadius = 300
-- Dificuldade em grupo: ao iniciar a contagem, cada outro jogador vivo a ate 30 blocos
-- soma +50% de zumbis (20 -> 30 com 1 por perto, 40 com 2...). Conta so nesse instante:
-- quem chega depois nao muda nada. Teto para nao pesar o jogo.
TM42.AmbushNearbyRadius = 30
TM42.AmbushPerPlayerBonus = 0.5
TM42.AmbushHardCap = 60
-- Credito: a missao so conclui com o dono a ate 30 blocos do ponto quando o ultimo zumbi
-- morre. Se estiver mais longe (e dentro do limite de abandono), espera ele voltar.
TM42.AmbushCreditDistance = 30
-- Tempo maximo (oculto do jogador): se a luta passar de 5 minutos, ou se depois de matar
-- todos o dono nao voltar ao local em 5 minutos, a missao e abandonada sozinha.
-- Cobre zumbi que sumiu do mapa sem morrer e dono que ficou parado longe.
TM42.AmbushMaxFightSeconds = 300
TM42.AmbushMaxReturnSeconds = 300
-- Raio de falha em uso para esta emboscada (veja AmbushAbandonDistance).
function TM42.getAmbushFailRadius(mission, spawnCount)
    local custom = math.floor(tonumber(mission and mission.ambushFailRadius) or 0)
    if custom > 0 then
        return math.max(TM42.AmbushMinFailRadius, math.min(TM42.AmbushMaxFailRadius, custom))
    end
    local count = math.max(0, math.floor(tonumber(spawnCount) or 0))
    local radius = TM42.AmbushAbandonDistance
    if count > 60 then
        radius = radius + math.floor((count - 60) * 0.3)
    end
    return math.max(TM42.AmbushAbandonDistance, math.min(200, radius))
end

-- Tempo maximo da luta em segundos: 300 ate 60 zumbis; acima disso soma 2 s por zumbi (500 -> 1180 s),
-- porque a horda leva ~34 s so para nascer e o jogador precisa de tempo para dar conta de todos.
function TM42.getAmbushFightSeconds(spawnCount)
    local count = math.max(0, math.floor(tonumber(spawnCount) or 0))
    local seconds = TM42.AmbushMaxFightSeconds
    if count > 60 then
        seconds = seconds + (count - 60) * 2
    end
    return seconds
end

-- Zumbis nascem em ondas: ate 15 por vez, uma onda por segundo (alivia o servidor).
TM42.AmbushWaveSize = 15
TM42.AmbushWaveIntervalMs = 1000

-- Limite de zumbis em uso: opcao de Sandbox "AmbushMaxZombies" (1 a 500). Sem a opcao, 60.
function TM42.getAmbushMaxCount()
    local value = nil
    if SandboxVars and type(SandboxVars.TM42) == "table" then
        value = tonumber(SandboxVars.TM42.AmbushMaxZombies)
    end
    if value == nil or value ~= value then
        value = TM42.AmbushMaxCount
    end
    value = math.floor(value)
    return math.max(1, math.min(TM42.AmbushAbsoluteMax, value))
end

local Ambush = {}
TM42.Ambush = Ambush

-- Estados em andamento, por chave de jogador (nome de usuario).
Ambush.states = {}

local function whole(value, default)
    return TM42.toWholeNumber(value, default)
end

-- Missao "reach" com emboscada ligada (ambushCount > 0).
function TM42.isAmbushMission(mission)
    return type(mission) == "table" and mission.type == "reach"
        and (tonumber(mission.ambushCount) or 0) > 0
end

-- Copia os campos da emboscada de "source" para "target", ja saneados.
-- Sem quantidade de zumbis a emboscada fica desligada (campos removidos).
function TM42.sanitizeAmbushFields(source, target)
    local count = math.max(0, math.min(TM42.getAmbushMaxCount(), whole(source.ambushCount, 0)))
    if count <= 0 then
        target.ambushCount = nil
        target.ambushDelay = nil
        target.ambushRadius = nil
        target.ambushOutfit = nil
        target.ambushFailRadius = nil
        return
    end
    target.ambushCount = count
    target.ambushDelay = math.max(0, math.min(TM42.AmbushMaxDelay, whole(source.ambushDelay, TM42.AmbushDefaultDelay)))
    target.ambushRadius = math.max(1, math.min(TM42.AmbushMaxSpawnRadius, whole(source.ambushRadius, TM42.AmbushDefaultSpawnRadius)))
    local failRadius = whole(source.ambushFailRadius, 0)
    if failRadius > 0 then
        target.ambushFailRadius = math.max(TM42.AmbushMinFailRadius, math.min(TM42.AmbushMaxFailRadius, failRadius))
    else
        target.ambushFailRadius = nil
    end
    local outfit = type(source.ambushOutfit) == "string" and source.ambushOutfit or ""
    if outfit ~= "" and #outfit <= 48 and not outfit:find("[^%w_]") then
        target.ambushOutfit = outfit
    else
        target.ambushOutfit = nil
    end
end

-- Quantidade final de zumbis: base + 50% por jogador extra por perto (arredondado), com teto.
function TM42.getAmbushScaledCount(baseCount, extraPlayers)
    local base = math.max(0, math.floor(tonumber(baseCount) or 0))
    local extra = math.max(0, math.floor(tonumber(extraPlayers) or 0))
    if base <= 0 then
        return 0
    end
    local total = math.floor(base * (1 + TM42.AmbushPerPlayerBonus * extra) + 0.5)
    return math.max(base, math.min(TM42.getAmbushMaxCount(), total))
end

-- Ha alguma emboscada em andamento? (o Lua do jogo nao tem a funcao "next")
function Ambush.hasStates()
    for _ in pairs(Ambush.states) do
        return true
    end
    return false
end

local function newTrackedSet()
    return setmetatable({}, { __mode = "k" })
end

-- Todo zumbi criado por uma emboscada fica marcado (chave fraca): a missao Global nao
-- conta essas mortes, para ninguem inflar a meta da comunidade criando zumbis.
local spawnedByAmbush = newTrackedSet()

function Ambush.markSpawned(zombie)
    if zombie ~= nil then
        spawnedByAmbush[zombie] = true
    end
end

function Ambush.isSpawned(zombie)
    return zombie ~= nil and spawnedByAmbush[zombie] == true
end

local function send(env, command, args)
    if env.send then
        env.send(command, args)
    end
end

local function clearState(key)
    Ambush.states[key] = nil
end

-- Cancela a emboscada do jogador, avisando o cliente.
function Ambush.cancel(key, env, reason)
    local state = Ambush.states[key]
    if not state then
        return
    end
    clearState(key)
    send(env, "AmbushCancel", { missionID = state.missionID, reason = reason })
end

local function startFight(key, state, mission, env, nowMs)
    local wanted = math.max(1, math.floor(tonumber(state.spawnCount) or 1))
    local firstWave = math.min(wanted, TM42.AmbushWaveSize)
    local list, got = env.spawn(mission, firstWave)
    if type(list) ~= "table" or (tonumber(got) or 0) <= 0 then
        -- Nao conseguiu criar nenhum zumbi: nao trava a missao nem repete em loop.
        state.phase = "blocked"
        send(env, "AmbushCancel", { missionID = state.missionID, reason = "spawn_failed" })
        return
    end
    state.phase = "fight"
    -- O total ja conta as ondas que ainda vao nascer; se uma onda falhar o total diminui.
    state.pending = wanted - firstWave
    state.total = got + state.pending
    state.killed = 0
    state.zombies = newTrackedSet()
    for _, zombie in ipairs(list) do
        state.zombies[zombie] = true
    end
    state.failRadius = TM42.getAmbushFailRadius(mission, wanted)
    state.fightEndsAt = (nowMs or 0) + TM42.getAmbushFightSeconds(wanted) * 1000
    state.nextWaveAt = (nowMs or 0) + TM42.AmbushWaveIntervalMs
    send(env, "AmbushStart", { missionID = state.missionID, total = state.total })
end

-- Proxima onda de zumbis (chamada pelo tick durante a luta).
local function spawnNextWave(state, mission, env)
    local n = math.min(state.pending, TM42.AmbushWaveSize)
    state.pending = state.pending - n
    local list, got = env.spawn(mission, n)
    got = (type(list) == "table") and (tonumber(got) or 0) or 0
    if got > 0 then
        for _, zombie in ipairs(list) do
            state.zombies[zombie] = true
        end
    end
    if got < n then
        state.total = state.total - (n - got)
    end
end

-- Dono perto o bastante do ponto para receber o credito?
local function ownerCloseEnough(env)
    if not env or not env.distance then
        return true
    end
    return (tonumber(env.distance()) or 0) <= TM42.AmbushCreditDistance
end

-- Conclui a emboscada: avisa o cliente e marca a missao como pronta.
local function finishAmbush(key, state, env)
    clearState(key)
    if env then
        send(env, "AmbushDone", { missionID = state.missionID, total = state.total })
        if env.complete then env.complete(state.missionID) end
    end
end

-- Chamada ~1x por segundo para cada jogador com a missao ativa e nao concluida.
-- env: atTarget(), alive(), distance(), spawn(mission) -> lista, total
function Ambush.tick(key, mission, env, nowMs)
    local state = Ambush.states[key]
    if state and state.missionID ~= mission.id then
        -- Outra missao de emboscada tomou o lugar: so uma por vez por jogador.
        return
    end

    if not env.alive() then
        if state then Ambush.cancel(key, env, "dead") end
        return
    end

    if not state then
        if not env.atTarget() then
            return
        end
        local delay = tonumber(mission.ambushDelay) or TM42.AmbushDefaultDelay
        -- Quantos outros jogadores estao em volta agora define quantos zumbis vao aparecer.
        local extra = env.nearbyPlayers and (tonumber(env.nearbyPlayers()) or 0) or 0
        state = {
            missionID = mission.id, phase = "countdown", endsAt = nowMs + delay * 1000,
            extraPlayers = extra,
            spawnCount = TM42.getAmbushScaledCount(mission.ambushCount, extra),
        }
        Ambush.states[key] = state
        send(env, "AmbushCountdown", { missionID = mission.id, seconds = delay })
        if delay <= 0 then
            startFight(key, state, mission, env, nowMs)
        end
        return
    end

    if state.phase == "countdown" then
        if not env.atTarget() then
            Ambush.cancel(key, env, "left")
        elseif nowMs >= state.endsAt then
            startFight(key, state, mission, env, nowMs)
        end
    elseif state.phase == "blocked" then
        -- Espera o jogador sair do raio para poder tentar de novo.
        if not env.atTarget() then
            clearState(key)
        end
    elseif state.phase == "fight" then
        local distance = env.distance and env.distance() or 0
        if distance > (state.failRadius or TM42.AmbushAbandonDistance) then
            Ambush.cancel(key, env, "far")
        elseif state.fightEndsAt and nowMs >= state.fightEndsAt then
            -- Estourou o tempo da luta (ex.: zumbi sumiu sem morrer): abandona a missao.
            Ambush.cancel(key, env, "timeout")
        elseif (state.pending or 0) > 0 and nowMs >= (state.nextWaveAt or 0) then
            state.nextWaveAt = nowMs + TM42.AmbushWaveIntervalMs
            spawnNextWave(state, mission, env)
            if state.killed >= state.total then
                -- Ondas que falharam deixaram o total igual ao que ja morreu.
                Ambush.resolveCleared(key, state, env)
            else
                send(env, "AmbushProgress", { missionID = state.missionID, killed = state.killed, total = state.total })
            end
        end
    elseif state.phase == "cleared" then
        -- Todos morreram com o dono longe: espera ele voltar (ou abandona se for longe demais).
        local distance = env.distance and env.distance() or 0
        state.clearedAt = state.clearedAt or nowMs
        if distance > (state.failRadius or TM42.AmbushAbandonDistance) then
            Ambush.cancel(key, env, "far")
        elseif distance <= TM42.AmbushCreditDistance then
            finishAmbush(key, state, env)
        elseif nowMs - state.clearedAt >= TM42.AmbushMaxReturnSeconds * 1000 then
            Ambush.cancel(key, env, "timeout")
        end
    end
end

-- Todos os zumbis da emboscada acabaram: conclui se o dono esta perto, senao espera ele voltar.
-- Devolve true se concluiu.
function Ambush.resolveCleared(key, state, env)
    if env and not ownerCloseEnough(env) then
        state.phase = "cleared"
        send(env, "AmbushProgress", { missionID = state.missionID, killed = state.killed, total = state.total })
        send(env, "AmbushReturn", { missionID = state.missionID })
        return false
    end
    finishAmbush(key, state, env)
    return true
end

-- Chamada quando um zumbi morre (qualquer causa). Conta so os zumbis da emboscada.
-- Devolve true quando este zumbi concluiu a emboscada do jogador.
function Ambush.onZombieDead(zombie, getEnv)
    if not zombie then
        return false
    end
    local finished = false
    for key, state in pairs(Ambush.states) do
        if state.phase == "fight" and state.zombies and state.zombies[zombie] then
            state.zombies[zombie] = nil
            state.killed = state.killed + 1
            local env = getEnv(key, state)
            if state.killed >= state.total then
                if Ambush.resolveCleared(key, state, env) then
                    finished = true
                end
            elseif env then
                send(env, "AmbushProgress", { missionID = state.missionID, killed = state.killed, total = state.total })
            end
        end
    end
    return finished
end

-- Jogador saiu do servidor / abandonou a missao.
function Ambush.drop(key)
    clearState(key)
end

-- ---------------------------------------------------------------------------
-- Spawn no mundo (usa a API do jogo; tudo protegido por pcall).
-- ---------------------------------------------------------------------------

local function pickSquares(mission, wanted)
    local cell = getCell and getCell() or nil
    if not cell then
        return {}
    end
    local cx = (tonumber(mission.targetX) or 0)
    local cy = (tonumber(mission.targetY) or 0)
    local cz = (tonumber(mission.targetZ) or 0)
    local radius = tonumber(mission.ambushRadius) or TM42.AmbushDefaultSpawnRadius
    local squares = {}
    local rand = ZombRand or function(a, b) return math.random(a, b - 1) end
    for _ = 1, wanted * 12 do
        if #squares >= wanted then
            break
        end
        local x = cx + rand(-radius, radius + 1)
        local y = cy + rand(-radius, radius + 1)
        local sq = cell:getGridSquare(x, y, cz)
        if sq and sq:isFree(false) then
            squares[#squares + 1] = sq
        end
    end
    -- Ponto exato como ultima opcao, se nenhum quadrado aleatorio serviu.
    if #squares == 0 then
        local sq = cell:getGridSquare(cx, cy, cz)
        if sq then
            squares[1] = sq
        end
    end
    return squares
end

-- Procura zumbis ja existentes dentro do raio (usado se addZombiesInOutfit nao devolver a lista).
local function scanZombies(mission, found)
    local cell = getCell and getCell() or nil
    if not cell then
        return
    end
    local cx = tonumber(mission.targetX) or 0
    local cy = tonumber(mission.targetY) or 0
    local cz = tonumber(mission.targetZ) or 0
    local radius = (tonumber(mission.ambushRadius) or TM42.AmbushDefaultSpawnRadius) + 2
    for x = cx - radius, cx + radius do
        for y = cy - radius, cy + radius do
            local sq = cell:getGridSquare(x, y, cz)
            if sq and sq.getMovingObjects then
                local objects = sq:getMovingObjects()
                for i = 0, objects:size() - 1 do
                    local obj = objects:get(i)
                    if obj and instanceof and instanceof(obj, "IsoZombie") then
                        found[obj] = true
                    end
                end
            end
        end
    end
end

local function callSpawn(sq, outfit)
    if not addZombiesInOutfit then
        return false, nil
    end
    local x, y, z = sq:getX(), sq:getY(), sq:getZ()
    -- Forma completa (a mesma usada pela ferramenta de debug do jogo).
    local ok, result = pcall(addZombiesInOutfit, x, y, z, 1, outfit, 50,
        false, false, false, false, false, false, 1.0, false, 0, false, false, false)
    if ok then
        return true, result
    end
    -- Forma curta, caso a assinatura da versao seja menor.
    ok, result = pcall(addZombiesInOutfit, x, y, z, 1, outfit, 50)
    if ok then
        return true, result
    end
    return false, nil
end

-- Cria os zumbis da emboscada. Devolve (lista de zumbis, quantidade).
function Ambush.spawnZombies(mission, count)
    local wanted = tonumber(count) or tonumber(mission.ambushCount) or 1
    wanted = math.max(1, math.min(TM42.getAmbushMaxCount(), math.floor(wanted)))
    local squares = pickSquares(mission, wanted)
    if #squares == 0 then
        return {}, 0
    end
    local list = {}
    local seen = {}
    local spawned = 0
    local usedReturn = false
    for i = 1, wanted do
        local sq = squares[((i - 1) % #squares) + 1]
        local ok, result = callSpawn(sq, mission.ambushOutfit)
        if ok then
            spawned = spawned + 1
            if result and result.size and result.get then
                for j = 0, result:size() - 1 do
                    local zombie = result:get(j)
                    if zombie and not seen[zombie] then
                        seen[zombie] = true
                        list[#list + 1] = zombie
                        Ambush.markSpawned(zombie)
                        usedReturn = true
                    end
                end
            end
        end
    end
    if spawned > 0 and not usedReturn then
        -- A API nao devolveu os zumbis: usa o que estiver dentro do raio.
        scanZombies(mission, seen)
        for zombie in pairs(seen) do
            list[#list + 1] = zombie
            Ambush.markSpawned(zombie)
        end
    end
    return list, #list
end

return Ambush
