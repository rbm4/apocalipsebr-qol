-- TheMission - API publica para outros mods (ex.: Faccoes).
-- Arquivo igual no cliente e no servidor. As funcoes que mudam saldo so existem de
-- verdade no servidor (definidas no fim de server/TM42_Server.lua); no cliente elas
-- devolvem false, "server_only". Nada aqui muda o formato dos dados salvos.
--
-- Como usar em outro mod:
--   require "TM42_API"
--   if not (TM42 and TM42.API and TM42.API.isCompatible(1)) then
--       print("MeuMod: The Mission antigo ou ausente; mod desligado.")
--       return
--   end
--
-- Regra de versao: API.VERSION so aumenta (nunca diminui). Uma versao nova pode
-- ACRESCENTAR funcoes; uma funcao existente nao muda de significado. Se algum dia
-- for preciso quebrar algo, a funcao nova ganha outro nome.
--
-- Historico:
--   1 - getBalance, canAfford, debit, credit, onMissionCompleted.
--   2 - getPlayerFactionName, onFactionMissionCompleted (missoes coletivas de faccao).
--   3 - unlockMission para descobrir uma missao e a trilha dela no servidor.
TM42 = TM42 or {}

require "TM42_Config"
require "TM42_Wallet"

TM42.API = TM42.API or {}
local API = TM42.API

API.VERSION = 3

-- Devolve o numero da versao da API (inteiro).
function API.getVersion()
    return API.VERSION
end

-- true se esta versao do The Mission tem pelo menos a versao pedida.
-- Em caso negativo devolve false, "api_too_old".
function API.isCompatible(minVersion)
    minVersion = tonumber(minVersion) or 1
    if API.VERSION >= minVersion then
        return true
    end
    return false, "api_too_old"
end

-- Texto curto para log: tira espacos e limita o tamanho (so ASCII util).
function API.cleanReason(reason)
    local text = tostring(reason or "")
    text = string.gsub(text, "[^%w_%.:%-]", "_")
    if #text > 40 then
        text = string.sub(text, 1, 40)
    end
    return text
end

-- Valor valido para debito/credito: numero inteiro entre 1 e MAX_WALLET.
-- Nao arredonda: 2.5 e rejeitado, para nao esconder erro de quem chama.
function API.isValidAmount(amount)
    if type(amount) ~= "number" then
        return false
    end
    if amount ~= math.floor(amount) then
        return false
    end
    return amount >= 1 and amount <= TM42.MAX_WALLET
end

-- Saldo (inteiro >= 0). Aqui devolve o valor espelhado no modData do jogador
-- (e o que o cliente enxerga). No servidor esta funcao e substituida pela
-- versao que le o registro autoritativo.
function API.getBalance(player)
    if not player or not TM42.getModData then
        return 0
    end
    return TM42.getWallet(TM42.getModData(player))
end

-- No cliente o saldo nao pode ser alterado: so o servidor e a autoridade.
function API.canAfford(player, amount)
    if not API.isValidAmount(amount) then
        return false
    end
    return API.getBalance(player) >= amount
end

function API.debit(player, amount, reason)
    return false, "server_only"
end

function API.credit(player, amount, reason)
    return false, "server_only"
end

function API.unlockMission(player, missionID)
    return false, "server_only"
end

-- ---------------------------------------------------------------------------
-- Evento "missao concluida" (lista de ouvintes em Lua puro, sem API do jogo).
-- Roda so no servidor (ou no jogo solo), depois que a missao foi paga e salva.
-- O ouvinte recebe uma tabela: { player, missionID, coins, xp }.
-- Erro dentro de um ouvinte e registrado no log e nao afeta a missao nem os outros.
-- ---------------------------------------------------------------------------
API.missionCompletedListeners = API.missionCompletedListeners or {}

-- Registra um ouvinte. Devolve true, ou false, "invalid_listener".
function API.onMissionCompleted(listener)
    if type(listener) ~= "function" then
        return false, "invalid_listener"
    end
    for _, existing in ipairs(API.missionCompletedListeners) do
        if existing == listener then
            return true
        end
    end
    API.missionCompletedListeners[#API.missionCompletedListeners + 1] = listener
    return true
end

-- Remove um ouvinte registrado. Devolve true se existia.
function API.removeMissionCompleted(listener)
    for index, existing in ipairs(API.missionCompletedListeners) do
        if existing == listener then
            table.remove(API.missionCompletedListeners, index)
            return true
        end
    end
    return false
end

-- Uso interno do The Mission: dispara o evento.
function API.fireMissionCompleted(payload)
    if type(payload) ~= "table" then
        return 0
    end
    -- Copia da lista: um ouvinte pode se remover durante o disparo.
    local snapshot = {}
    for index, listener in ipairs(API.missionCompletedListeners) do
        snapshot[index] = listener
    end
    local called = 0
    for _, listener in ipairs(snapshot) do
        local ok, err = pcall(listener, payload)
        called = called + 1
        if not ok then
            print("TM42: API listener error (onMissionCompleted): " .. tostring(err))
        end
    end
    return called
end

-- ---------------------------------------------------------------------------
-- API versao 2: facao do jogador e evento de missao de facao concluida.
-- ---------------------------------------------------------------------------

-- Nome da facao nativa do jogo a que o jogador pertence, ou nil. Funciona no cliente e no servidor.
-- Usa so a classe Faction do proprio jogo (o The Mission nao depende do mod Faccoes).
function API.getPlayerFactionName(player)
    if not player or type(Faction) ~= "table" or not Faction.getPlayerFaction then
        return nil
    end
    local ok, faction = pcall(function()
        return Faction.getPlayerFaction(player)
    end)
    if not ok or not faction then
        return nil
    end
    local okName, name = pcall(function()
        return faction:getName()
    end)
    if okName and type(name) == "string" and name ~= "" then
        return name
    end
    return nil
end

-- Evento "missao coletiva de facao concluida". Roda so no servidor, depois de a missao ser marcada
-- como concluida. O ouvinte recebe uma tabela:
--   { faction = nome, missionID = id do modelo, serial = numero da rodada, title = titulo,
--     xp = XP de facao definido na missao, coins = moedas por participante,
--     participants = { { key = chave, name = nome }, ... } }
-- Cada missao dispara o evento uma unica vez (o The Mission guarda isso). Erro de ouvinte e registrado no log.
API.factionMissionCompletedListeners = API.factionMissionCompletedListeners or {}

function API.onFactionMissionCompleted(listener)
    if type(listener) ~= "function" then
        return false, "invalid_listener"
    end
    for _, existing in ipairs(API.factionMissionCompletedListeners) do
        if existing == listener then
            return true
        end
    end
    API.factionMissionCompletedListeners[#API.factionMissionCompletedListeners + 1] = listener
    return true
end

function API.removeFactionMissionCompleted(listener)
    for index, existing in ipairs(API.factionMissionCompletedListeners) do
        if existing == listener then
            table.remove(API.factionMissionCompletedListeners, index)
            return true
        end
    end
    return false
end

-- Uso interno do The Mission. Devolve quantos ouvintes foram chamados.
function API.fireFactionMissionCompleted(payload)
    if type(payload) ~= "table" then
        return 0
    end
    local snapshot = {}
    for index, listener in ipairs(API.factionMissionCompletedListeners) do
        snapshot[index] = listener
    end
    local called = 0
    for _, listener in ipairs(snapshot) do
        local ok, err = pcall(listener, payload)
        called = called + 1
        if not ok then
            print("TM42: API listener error (onFactionMissionCompleted): " .. tostring(err))
        end
    end
    return called
end
