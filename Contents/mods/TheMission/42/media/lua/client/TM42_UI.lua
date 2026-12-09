-- TheMission - interfaces principais: janela de missoes (Quadro de Missoes),
-- tracker de objetivos na tela, icone HUD com aviso de recompensa e toast de conclusao.
-- Mantem desenho e interacao ISUI separados das regras centrais em TM42_Config/TM42_Logic.
require "TM42_Config"
require "TM42_Wallet"
require "TM42_Market"
require "TM42_Joypad"
require "ISUI/ISScrollingListBox"
require "ISUI/ISPanel"
require "ISUI/ISButton"
require "ISUI/ISLabel"
require "ISUI/ISTextEntryBox"

TM42_Window = ISCollapsableWindowJoypad:derive("TM42_Window")
TM42_Window.instance = nil
TM42_Window.currentCategoryId = nil

TM42_DetailPanel = ISPanel:derive("TM42_DetailPanel")

TM42_MiniTracker = ISPanel:derive("TM42_MiniTracker")
TM42_MiniTracker.instance = nil
TM42_MiniTracker.lastMinimized = false
TM42_MiniTracker.manuallyClosed = false
TM42_MiniTracker.lastX = nil
TM42_MiniTracker.lastY = nil

TM42_HUDIcon = ISButton:derive("TM42_HUDIcon")
TM42_HUDIcon.instance = nil

TM42_Toast = ISPanel:derive("TM42_Toast")
TM42_Toast.instance = nil
TM42_Toast.queue = {}

TM42_UIState = TM42_UIState or { readyCount = 0 }

local TEXT_MANAGER = getTextManager()
local FONT_HGT_SMALL = TEXT_MANAGER:getFontHeight(UIFont.Small)
local FONT_HGT_MEDIUM = TEXT_MANAGER:getFontHeight(UIFont.Medium)
local FONT_HGT_LARGE = TEXT_MANAGER:getFontHeight(UIFont.Large)

-- Altura da barra de titulo das janelas do mod (titulo em fonte grande).
local function getModTitleBarHeight(window, vanillaHeight)
    return math.max(vanillaHeight or 0, FONT_HGT_MEDIUM + 12)
end
local PAD = 8
local SHOW_COIN_CONTROLS = false
-- Escala pelo tamanho de fonte escolhido no jogo: com fonte maior, o tamanho
-- minimo cresce junto para nenhum texto/coluna quebrar.
local UI_SCALE = math.max(1, FONT_HGT_SMALL / 16)
local function S(value)
    return math.floor(value * UI_SCALE + 0.5)
end

-- Tamanho minimo = soma das colunas minimas (trilho + lista + detalhes) e altura
-- suficiente para resumo, 4 cards e o rodape. O jogador pode aumentar a janela
-- livremente; o tamanho escolhido fica salvo durante a sessao.
local RAIL_MIN_WIDTH = S(165)
local LIST_MIN_WIDTH = S(230)
local DETAIL_MIN_WIDTH = S(300)
local WINDOW_MIN_WIDTH = RAIL_MIN_WIDTH + LIST_MIN_WIDTH + DETAIL_MIN_WIDTH + 4
local WINDOW_MIN_HEIGHT = S(440)
local WINDOW_WIDTH = math.max(S(940), WINDOW_MIN_WIDTH)
local WINDOW_HEIGHT = math.max(S(580), WINDOW_MIN_HEIGHT)
local TRACKER_WIDTH = S(280)
local TOAST_DURATION_MS = 5000

local CAT_ACTIVE = "__tm42_active"
local CAT_ALL = "__tm42_all"
local CAT_DONE = "__tm42_done"
local CAT_GLOBAL = "__tm42_global"
local COLOR_GLOBAL = { r = 0.80, g = 0.38, b = 0.34, a = 1.00 }

local COLORS = {
    windowBackground = { r = 0.035, g = 0.035, b = 0.04, a = 0.96 },
    windowBorder = { r = 0.28, g = 0.28, b = 0.30, a = 1.00 },
    summaryBackground = { r = 0.055, g = 0.055, b = 0.062, a = 0.98 },
    railBackground = { r = 0.050, g = 0.050, b = 0.058, a = 0.98 },
    sectionBackground = { r = 0.045, g = 0.047, b = 0.052, a = 0.96 },
    sectionBorder = { r = 0.17, g = 0.17, b = 0.19, a = 1.00 },
    line = { r = 0.16, g = 0.16, b = 0.18, a = 1.00 },
    itemFill = { r = 0.094, g = 0.094, b = 0.102, a = 0.98 },
    itemFillHover = { r = 0.130, g = 0.128, b = 0.126, a = 0.99 },
    itemFillSelected = { r = 0.170, g = 0.157, b = 0.133, a = 0.99 },
    itemBorder = { r = 0.150, g = 0.150, b = 0.165, a = 1.00 },
    itemBorderSelected = { r = 0.353, g = 0.290, b = 0.173, a = 1.00 },
    textMain = { r = 0.91, g = 0.90, b = 0.87, a = 1.00 },
    textBody = { r = 0.83, g = 0.82, b = 0.78, a = 1.00 },
    textMuted = { r = 0.70, g = 0.69, b = 0.66, a = 1.00 },
    textDim = { r = 0.54, g = 0.54, b = 0.52, a = 1.00 },
    accent = { r = 0.73, g = 0.56, b = 0.25, a = 1.00 },
    success = { r = 0.50, g = 0.68, b = 0.42, a = 1.00 },
    successText = { r = 0.62, g = 0.73, b = 0.57, a = 1.00 },
    successDark = { r = 0.07, g = 0.10, b = 0.055, a = 0.94 },
    danger = { r = 0.69, g = 0.31, b = 0.25, a = 1.00 },
    dangerSoft = { r = 0.46, g = 0.24, b = 0.21, a = 0.96 },
    barBack = { r = 0.10, g = 0.10, b = 0.11, a = 1.00 },
    barFill = { r = 0.73, g = 0.56, b = 0.25, a = 1.00 },
    disabled = { r = 0.34, g = 0.34, b = 0.34, a = 1.00 },
    shadow = { r = 0, g = 0, b = 0, a = 0.85 }
}

-- ---------------------------------------------------------------------------
-- Transparencia das caixas (engrenagem na janela principal). Guarda o nivel de
-- opacidade (20%..100%) por jogador num arquivo e escala o alfa dos fundos.
-- ---------------------------------------------------------------------------
local OPACITY_LEVELS = { 1.0, 0.8, 0.6, 0.4, 0.2 }
local OPACITY_FILE = "TheMission_ui.txt"
local OPACITY_BASE = {}
for _, name in ipairs({ "windowBackground", "summaryBackground", "railBackground", "sectionBackground", "itemFill", "itemFillHover", "itemFillSelected" }) do
    OPACITY_BASE[name] = COLORS[name].a
end

local function clampOpacity(value)
    value = tonumber(value) or 1
    return math.max(0.2, math.min(1, value))
end

local function getOpacity()
    return clampOpacity(TM42_UIState.opacity)
end

local function loadSavedOpacity()
    local ok, value = pcall(function()
        local reader = getFileReader(OPACITY_FILE, false)
        if not reader then return nil end
        local line = reader:readLine()
        reader:close()
        return tonumber(line)
    end)
    if ok then return value end
    return nil
end

local function saveOpacity(value)
    pcall(function()
        local writer = getFileWriter(OPACITY_FILE, true, false)
        if writer then
            writer:write(tostring(value))
            writer:close()
        end
    end)
end

local function applyOpacityToColors()
    local factor = getOpacity()
    for name, base in pairs(OPACITY_BASE) do
        COLORS[name].a = base * factor
    end
end

-- Atualiza tambem os fundos que tem tabela propria (listas), nas janelas abertas.
local function applyOpacityToWindows()
    local factor = getOpacity()
    local window = TM42_Window and TM42_Window.instance or nil
    if window and window.missionList and window.missionList.backgroundColor then
        window.missionList.backgroundColor.a = 0.96 * factor
    end
    local shop = TM42_ShopWindow and TM42_ShopWindow.instance or nil
    if shop and shop.list and shop.list.backgroundColor then
        shop.list.backgroundColor.a = 0.96 * factor
    end
    local transfer = TM42_TransferWindow and TM42_TransferWindow.instance or nil
    if transfer and transfer.list and transfer.list.backgroundColor then
        transfer.list.backgroundColor.a = 0.96 * factor
    end
    local market = TM42_MarketWindow and TM42_MarketWindow.instance or nil
    if market and market.list and market.list.backgroundColor then
        market.list.backgroundColor.a = 0.96 * factor
    end
end

function TM42_UI_setOpacity(value)
    TM42_UIState.opacity = clampOpacity(value)
    applyOpacityToColors()
    applyOpacityToWindows()
    saveOpacity(TM42_UIState.opacity)
end

TM42_UIState.opacity = clampOpacity(TM42_UIState.opacity or loadSavedOpacity() or 1)
applyOpacityToColors()

-- ---------------------------------------------------------------------------
-- Textos novos da interface. Usa a chave IGUI_TM42_UI_* do Translate quando ela
-- existir; caso contrario usa o texto embutido (PT-BR ou EN conforme o idioma).
-- ---------------------------------------------------------------------------
local UI_TEXT = {
    Btn_Send = { "Enviar", "Send" },
    Btn_Cancel = { "Cancelar", "Cancel" },
    Btn_SendCoins = { "Enviar moedas", "Send coins" },
    Transfer_Title = { "Enviar moedas", "Send coins" },
    Transfer_Balance = { "Seu saldo", "Your balance" },
    Transfer_Search = { "Buscar jogador...", "Search player..." },
    Transfer_To = { "Para quem? (jogadores online)", "To whom? (online players)" },
    Transfer_Online = { "online", "online" },
    Transfer_Selected = { "selecionado", "selected" },
    Transfer_NoPlayers = { "Nenhum outro jogador online agora.", "No other players online right now." },
    Transfer_NoMatch = { "Nenhum jogador encontrado.", "No players found." },
    Transfer_Amount = { "Quantidade", "Amount" },
    Transfer_All = { "Tudo", "All" },
    Transfer_YouSend = { "Voce envia", "You send" },
    Transfer_Fee = { "Taxa", "Fee" },
    Transfer_Receives = { "%1 recebe", "%1 receives" },
    Transfer_Someone = { "O jogador", "The player" },
    Transfer_After = { "Seu saldo depois", "Your balance after" },
    Transfer_FeeNote = { "Todo envio tem taxa de %1 por cento: ela e descontada do valor que o jogador recebe e some do jogo.", "Every transfer has a %1 percent fee: it is taken from the amount the player receives and removed from the game." },
    Transfer_CooldownNote = { "Intervalo de %1 segundos entre envios.", "%1 seconds between transfers." },
    Transfer_Wait = { "Aguarde %1s", "Wait %1s" },
    Transfer_Sending = { "Enviando...", "Sending..." },
    Transfer_Ok = { "Enviado: %1 moedas para %2 (taxa %3).", "Sent: %1 coins to %2 (fee %3)." },
    Transfer_Err_invalid_amount = { "Valor invalido (minimo %1).", "Invalid amount (minimum %1)." },
    Transfer_Err_target_offline = { "Esse jogador nao esta mais online.", "That player is no longer online." },
    Transfer_Err_self = { "Voce nao pode enviar para si mesmo.", "You cannot send coins to yourself." },
    Transfer_Err_cooldown = { "Aguarde %1s para enviar de novo.", "Wait %1s before sending again." },
    Transfer_Err_insufficient = { "Saldo insuficiente.", "Not enough coins." },
    Transfer_Err_target_full = { "O saldo do destinatario esta no limite.", "The recipient's balance is at the limit." },
    Transfer_Err_unknown = { "Nao foi possivel enviar.", "Could not send." },
    Summary_Active = { "Ativas", "Active" },
    Summary_Done = { "Concluidas", "Completed" },
    Summary_Ready = { "Para resgatar", "Ready to claim" },
    Search_Placeholder = { "Buscar missao...", "Search missions..." },
    Tab_Active = { "Em andamento", "In progress" },
    Tab_All = { "Todas", "All" },
    Tab_Done = { "Concluidas", "Completed" },
    Group_Missions = { "Missoes", "Missions" },
    Status_TrailBusy = { "Trilha em andamento", "Trail in progress" },
    Status_TrailLocked = { "Outra trilha em andamento", "Another trail in progress" },
    Group_MissionsSub = { "as do dia a dia", "everyday missions" },
    Band_Season = { "Temporada", "Season" },
    Band_Professions = { "Profissoes", "Professions" },
    Band_Weekly = { "Semanais", "Weekly" },
    Group_WeeklySub = { "a cada %1 dias", "every %1 days" },
    Weekly_Reset = { "reinicia em %1 d", "resets in %1 d" },
    Weekly_ResetIn = { "reinicia em %1", "resets in %1" },
    Trail_ResetIn = { "reinicia em %1", "resets in %1" },
    Weekly_ResetToday = { "reinicia hoje", "resets today" },
    Weekly_NoReset = { "sem reinicio", "no reset" },
    Band_Global = { "Global", "Global" },
    Group_GlobalSub = { "comunidade", "community" },
    Global_Chip = { "Global", "Global" },
    Global_StatusActive = { "Em andamento", "In progress" },
    Global_StatusCompleted = { "Concluida", "Completed" },
    Global_StatusExpired = { "Expirada", "Expired" },
    Global_Objective = { "Eliminar %1 zumbis (toda a comunidade)", "Kill %1 zombies (whole community)" },
    Global_ObjectiveItem = { "Entregar: %1", "Deliver: %1" },
    Global_ObjectiveMixed = { "Metas da comunidade", "Community goals" },
    Global_YourItems = { "Seus itens entregues: %1", "Items you delivered: %1" },
    Global_Inventory = { "No seu inventario: %1 x%2", "In your inventory: %1 x%2" },
    Global_Btn_Deliver = { "Entregar itens (%1)", "Deliver items (%1)" },
    Global_Btn_NothingToDeliver = { "Nada para entregar", "Nothing to deliver" },
    Global_Section_Progress = { "Comunidade", "Community" },
    Global_TimeLeft = { "Tempo restante: %1", "Time left: %1" },
    Global_NoDeadline = { "Sem prazo", "No deadline" },
    Global_Closed = { "Prazo encerrado", "Deadline over" },
    Global_YourKills = { "Suas mortes: %1", "Your kills: %1" },
    Global_Participants = { "Jogadores participando: %1", "Players taking part: %1" },
    Global_Ranking = { "Ranking", "Ranking" },
    Global_RankingEmpty = { "Ninguem eliminou zumbis ainda.", "Nobody has killed a zombie yet." },
    Global_Reward_Received = { "Recompensa recebida", "Reward received" },
    Global_Reward_Pending = { "Recompensa pronta: confira o peso e clique em resgatar.", "Reward ready: check your weight, then click claim." },
    Global_Reward_Waiting = { "Ao concluir, cada participante resgata a sua recompensa.", "On completion, every participant claims their reward." },
    Global_Reward_NotJoined = { "Voce entrou depois da conclusao: sem recompensa.", "You joined after completion: no reward." },
    Global_Reward_Failed = { "Meta nao atingida a tempo: sem recompensa.", "Goal missed in time: no reward." },
    Global_Btn_Running = { "Em andamento", "In progress" },
    Global_Btn_Claim = { "Resgatar recompensa", "Claim reward" },
    Global_Btn_Received = { "Recompensa recebida", "Reward received" },
    Global_Btn_Closed = { "Encerrada", "Closed" },
    Global_Many = { "Missoes Global (%1)", "Global missions (%1)" },
    Global_ManyDetail = { "%1 em andamento", "%1 in progress" },
    Group_SeasonSub = { "ate %1 por vez", "up to %1 at a time" },
    Group_ProfessionsSub = { "1 trilha por vez", "one trail at a time" },
    Trail_PrizeTitle = { "Premio final", "Final prize" },
    Trail_PrizeDone = { "Recebido", "Received" },
    Trail_XpLine = { "%1: %2 de %3 XP na trilha", "%1: %2 of %3 XP in the trail" },
    Trail_Level = { "Nivel %1", "Level %1" },
    Trail_Or = { "ou", "or" },
    Trail_Done = { "Concluida", "Completed" },
    Trail_Active = { "Atual: %1", "Now: %1" },
    Trail_Next = { "Proxima missao", "Next mission" },
    Trail_Locked = { "Termine: %1", "Finish: %1" },
    Trail_Paused = { "Parada", "Paused" },
    Trail_Idle = { "Nao iniciada", "Not started" },
    Group_Season = { "Missoes da temporada", "Season missions" },
    Group_Professions = { "Missoes de profissoes", "Profession missions" },
    Section_Objectives = { "Objetivos", "Objectives" },
    Section_Rewards = { "Recompensas", "Rewards" },
    Section_Requirement = { "Requisito", "Requirement" },
    Requires = { "Requer: %1", "Requires: %1" },
    Story_Chapter = { "Capitulo %1 de %2", "Chapter %1 of %2" },
    Story_Hidden_Title = { "???", "???" },
    Story_Hidden_Sub = { "Conclua o capitulo anterior", "Finish the previous chapter" },
    Story_Hidden_Body = { "A historia continua... Conclua o capitulo atual para descobrir o que aconteceu depois.", "The story goes on... Finish the current chapter to find out what happened next." },
    Section_Story = { "Anotacao", "Note" },
    Requires_Tier = { "Requer: concluir o nivel %1", "Requires: complete tier %1" },
    Complete_Tier = { "Concluir todas as missoes do nivel %1", "Complete every mission of tier %1" },
    Complete_Mission = { "Concluir a missao \"%1\"", "Complete the mission \"%1\"" },
    OneTime = { "Unica", "One-time" },
    Repeatable = { "Repetivel", "Repeatable" },
    ResetsEvery = { "Reinicia a cada %1 dia(s)", "Resets every %1 day(s)" },
    ReadyHint = { "Pronta! Abra o menu (%1) para resgatar", "Ready! Open the menu (%1) to claim" },
    ReadyShort = { "Pronta para resgatar", "Ready to claim" },
    Random = { "Aleatorio", "Random" },
    NoResults = { "Nenhuma missao encontrada.", "No missions found." },
    NoActive = { "Nenhuma missao em andamento. Escolha uma missao e clique em Aceitar.", "No missions in progress. Pick a mission and click Accept." },
    Tracker_Header = { "Missoes ativas", "Active missions" },
    Toast_Title = { "Missao concluida", "Mission complete" },
    Toast_Sub = { "%1 - resgate no menu", "%1 - claim it in the menu" },
    Ready_Status = { "Pronta", "Ready" },
    Summary_Balance = { "Moedas", "Coins" },
    Btn_Shop = { "Loja", "Shop" },
    Market_Button = { "Mercado", "Market" },
    Market_Title = { "Mercado entre jogadores", "Player market" },
    Market_Balance = { "Seu saldo", "Your balance" },
    Market_TabBuy = { "Comprar", "Buy" },
    Market_TabMine = { "Minhas ofertas", "My offers" },
    Market_TabSell = { "Anunciar", "Sell" },
    Market_FeeNote = { "Taxa de %1 por cento sobre cada venda, descontada de quem vende. O preco e por unidade e da para comprar so parte da quantidade. Ao anunciar, o item sai do seu inventario e fica guardado; ao fazer um pedido de compra, as moedas ficam guardadas ate alguem vender ou voce cancelar.", "A fee of %1 percent applies to each sale, taken from the seller. Prices are per unit and you can buy just part of a stack. Listing an item takes it from your inventory and holds it; a buy request holds your coins until someone sells or you cancel." },
    Market_SoloOnly = { "O mercado entre jogadores so funciona em servidores multijogador.", "The player market only works on multiplayer servers." },
    Market_Loading = { "Carregando anuncios...", "Loading listings..." },
    Market_EmptyBuy = { "Nenhum anuncio de outros jogadores no momento.", "No listings from other players right now." },
    Market_EmptyMine = { "Voce nao tem anuncios nem pedidos ativos. Use as abas Anunciar e Pedir item.", "You have no active listings or requests. Use the Sell and Request item tabs." },
    Market_EmptySell = { "Nenhum item seu pode ser anunciado agora. So itens novos e sem uso (nao vestidos, inteiros, nao gastos) podem ser vendidos.", "None of your items can be listed right now. Only new, unused items (not worn, intact, not used up) can be sold." },
    Market_Seller = { "Vendedor: %1", "Seller: %1" },
    Market_Have = { "Voce tem %1", "You have %1" },
    Market_Cancel = { "Cancelar", "Cancel" },
    Market_Qty = { "Quantidade", "Quantity" },
    Market_Price = { "Preco por unidade (moedas)", "Price per unit (coins)" },
    Market_Post = { "Anunciar", "List item" },
    Market_PickItem = { "Escolha um item da lista acima para anunciar.", "Pick an item from the list above to sell." },
    Market_YouGet = { "Voce recebe %1 moedas (taxa: %2).", "You receive %1 coins (fee: %2)." },
    Market_Ok_post = { "Item anunciado!", "Item listed!" },
    Market_Ok_cancel = { "Anuncio cancelado, item devolvido.", "Listing cancelled, item returned." },
    Market_Ok_buy = { "Compra realizada!", "Purchase complete!" },
    Market_Sold = { "Vendido: %1 x%2 por %3 moedas (taxa %4) - voce recebeu %5", "Sold: %1 x%2 for %3 coins (fee %4) - you received %5" },
    Market_Err_invalid_item = { "Item invalido.", "Invalid item." },
    Market_Err_invalid_count = { "Quantidade invalida.", "Invalid quantity." },
    Market_Err_invalid_price = { "Preco invalido.", "Invalid price." },
    Market_Err_too_many = { "Voce atingiu o limite de anuncios ativos.", "You reached the limit of active listings." },
    Market_Err_market_full = { "O mercado esta cheio.", "The market is full." },
    Market_Err_not_enough = { "Voce nao tem essa quantidade de itens novos e sem uso.", "You do not have that many new, unused items." },
    Market_Err_remove_failed = { "Nao foi possivel retirar o item do inventario.", "Could not take the item from your inventory." },
    Market_Err_not_found = { "Esse anuncio ou pedido nao existe mais.", "That listing or request no longer exists." },
    Market_Err_not_yours = { "Esse anuncio nao e seu.", "That listing is not yours." },
    Market_Err_delivery_failed = { "Nao foi possivel entregar o item. Nada foi cobrado.", "The item could not be delivered. You were not charged." },
    Market_Err_own_listing = { "Voce nao pode comprar o seu proprio anuncio.", "You cannot buy your own listing." },
    Market_Err_insufficient = { "Moedas insuficientes.", "Not enough coins." },
    Market_Err_seller_full = { "A carteira do vendedor esta cheia.", "The seller's wallet is full." },
    Market_Err_too_fast = { "Calma, espere um instante.", "Slow down, wait a moment." },
    Market_Err_disabled = { "O mercado esta desligado neste servidor.", "The market is disabled on this server." },
    Market_Err_unknown = { "Nao foi possivel concluir. Tente de novo.", "Could not complete the action. Try again." },
    Market_TabOrders = { "Pedidos", "Requests" },
    Market_TabRequest = { "Pedir item", "Request item" },
    Market_Cat = { "Categoria: %1", "Category: %1" },
    Market_PriceEach = { "%1 moedas cada", "%1 coins each" },
    Market_PriceEachTotal = { "%1 moedas cada (total %2)", "%1 coins each (total %2)" },
    Market_OrderLine = { "Quer %1 - paga %2 moedas cada - Comprador: %3", "Wants %1 - pays %2 coins each - Buyer: %3" },
    Market_OrderMineLine = { "Faltam %1 - %2 moedas cada - Guardados para coletar: %3", "%1 missing - %2 coins each - Stored to collect: %3" },
    Market_Collect = { "Coletar", "Collect" },
    Market_Sell = { "Vender", "Sell" },
    Market_PostOrder = { "Fazer pedido", "Place request" },
    Market_PickItemBtn = { "Escolher item", "Choose item" },
    Market_PickTitle = { "Escolha o item que voce quer comprar", "Choose the item you want to buy" },
    Market_PickRequestItem = { "Escolha o item que voce quer comprar (botao Escolher item ou clique em um anuncio).", "Choose the item you want to buy (Choose item button, or click a listing)." },
    Market_SelectListing = { "Clique em um anuncio da lista para escolher a quantidade.", "Click a listing to choose the quantity." },
    Market_SelectOrder = { "Clique em um pedido da lista para vender para ele.", "Click a request to sell to it." },
    Market_BuySummary = { "Comprar %1 x%2 por %3 moedas.", "Buy %1 x%2 for %3 coins." },
    Market_FillSummary = { "Vender %1 x%2: voce recebe %3 moedas (taxa: %4).", "Sell %1 x%2: you receive %3 coins (fee: %4)." },
    Market_OrderSummary = { "%1 x%2: %3 moedas ficam guardadas ate alguem vender ou voce cancelar.", "%1 x%2: %3 coins are held until someone sells or you cancel." },
    Market_EmptyOrders = { "Nenhum pedido de compra de outros jogadores no momento.", "No buy requests from other players right now." },
    Market_EmptyRequest = { "Nenhum anuncio no mercado agora. Use o botao Escolher item para pedir qualquer item.", "No listings on the market right now. Use the Choose item button to request any item." },
    Market_Ok_order_post = { "Pedido criado! As moedas ficam guardadas ate alguem vender.", "Request placed! Your coins are held until someone sells." },
    Market_Ok_order_fill = { "Venda realizada!", "Sale complete!" },
    Market_Ok_order_cancel = { "Pedido cancelado, moedas devolvidas.", "Request cancelled, coins returned." },
    Market_Ok_order_collect = { "Itens coletados!", "Items collected!" },
    Market_OrderFilled = { "%1 vendeu %2 x%3 para o seu pedido! Colete em Minhas ofertas.", "%1 sold %2 x%3 to your request! Collect it in My offers." },
    Market_Err_own_order = { "Voce nao pode vender para o seu proprio pedido.", "You cannot sell to your own request." },
    Market_Err_wallet_full = { "Sua carteira esta cheia.", "Your wallet is full." },
    Market_Err_nothing_to_collect = { "Nao ha itens para coletar.", "There are no items to collect." },
    Info_Cond = { "Condicao %1%", "Condition %1%" },
    Info_Uses = { "Usos %1/%2", "Uses %1/%2" },
    Info_Charge = { "Carga %1%", "Charge %1%" },
    Info_Fresh = { "Fresca", "Fresh" },
    Info_Stale = { "Velha", "Stale" },
    Info_Rotten = { "Podre", "Rotten" },
    Info_Portion = { "Porcao %1%", "Portion %1%" },
    Info_Cooked = { "Cozida", "Cooked" },
    Info_Burnt = { "Queimada", "Burnt" },
    Info_Holes = { "Furos %1", "Holes %1" },
    Info_Patches = { "Remendos %1", "Patches %1" },
    Info_Fluid = { "%1 %2/%3 L", "%1 %2/%3 L" },
    Info_FluidPlain = { "Liquido", "Liquid" },
    Info_PartialIgnored = { "%1 com unidades faltando nao contam", "%1 with missing units do not count" },
    Coins_Unit = { "moedas", "coins" },
    Shop_Title = { "Loja", "Shop" },
    Shop_Balance = { "Seu saldo", "Your balance" },
    Shop_Buy = { "Comprar", "Buy" },
    Shop_NoFunds = { "Sem saldo", "No funds" },
    Shop_Search_Placeholder = { "Buscar item...", "Search item..." },
    Shop_NoResults = { "Nenhum item encontrado.", "No items found." },
    Shop_Cat_all = { "Todos", "All" },
    Shop_Cat_food = { "Comida e bebida", "Food & drink" },
    Shop_Cat_medical = { "Medicina", "Medical" },
    Shop_Cat_weapons = { "Armas", "Weapons" },
    Shop_Cat_ammo = { "Municao", "Ammo" },
    Shop_Cat_tools = { "Ferramentas", "Tools" },
    Shop_Cat_clothing = { "Roupas", "Clothing" },
    Shop_Cat_bags = { "Bolsas", "Bags" },
    Shop_Cat_books = { "Livros", "Books" },
    Shop_Cat_other = { "Outros", "Other" },
    Shop_Empty = { "A loja ainda esta vazia. O administrador pode adicionar itens pelo painel de configuracao.", "The shop is empty. An admin can add items from the config panel." },
    Reward_Coins = { "Moedas", "Coins" },
    Reward_Or = { "OU", "OR" },
    Opacity_Title = { "Transparencia", "Transparency" },
    Choice_Title = { "Como receber a recompensa?", "How do you want your reward?" },
    Choice_Items = { "Receber itens", "Take items" },
    Choice_Coins = { "Receber %1 moedas", "Take %1 coins" },
    Choice_Items_Label = { "Itens: %1", "Items: %1" },
    Choice_Coins_Label = { "Moedas: %1", "Coins: %1" },
    Reward_And = { "E", "AND" },
    Choice_Xp = { "Receber %1 XP", "Take %1 XP" },
    Choice_Items_Short = { "Itens", "Items" },
    Choice_Coins_Short = { "%1 moedas", "%1 coins" },
    Choice_Xp_Short = { "%1 XP", "%1 XP" },
    Choice_Xp_Label = { "XP: +%1 em %2", "XP: +%1 in %2" },
    Choice_Always_Label = { "Voce tambem recebe: %1", "You also get: %1" }
}

local isPortuguese = nil
local function detectPortuguese()
    if isPortuguese ~= nil then
        return isPortuguese
    end

    local ok, name = pcall(function()
        local language = Translator.getLanguage()
        return language and tostring(language:name()) or ""
    end)
    isPortuguese = ok and name ~= nil and string.find(string.upper(name), "PT", 1, true) ~= nil or false
    return isPortuguese
end

-- Cache dos textos ja montados: a interface chama L() varias vezes por frame.
local textCache = {}
local textCacheCount = 0

local function L(id, ...)
    local cacheKey = id
    local argCount = select("#", ...)
    if argCount > 0 then
        local parts = { id }
        for argIndex = 1, argCount do
            parts[argIndex + 1] = tostring((select(argIndex, ...)))
        end
        cacheKey = table.concat(parts, "\1")
    end
    local cached = textCache[cacheKey]
    if cached then
        return cached
    end

    local args = { ... }
    local stringArgs = {}
    for index, value in ipairs(args) do stringArgs[index] = tostring(value) end
    local text = getTextOrNull and getTextOrNull("IGUI_TM42_UI_" .. id, unpack(stringArgs)) or nil
    if not text or text == "" then
        local entry = UI_TEXT[id]
        if not entry then
            return id
        end
        text = detectPortuguese() and entry[1] or entry[2]
    end

    for index, value in ipairs(args) do
        local replacement = (string.gsub(tostring(value), "%%", "%%%%"))
        text = string.gsub(text, "%%" .. index .. "%$s", replacement)
        text = string.gsub(text, "%%" .. index, replacement)
    end

    if textCacheCount >= 1500 then
        textCache = {}
        textCacheCount = 0
    end
    textCache[cacheKey] = text
    textCacheCount = textCacheCount + 1
    return text
end

-- ---------------------------------------------------------------------------
-- Utilitarios de desenho
-- ---------------------------------------------------------------------------
local function tint(color, factor, alpha)
    return {
        r = math.min(1, color.r * factor),
        g = math.min(1, color.g * factor),
        b = math.min(1, color.b * factor),
        a = alpha or color.a or 1
    }
end

local SEQUENCE_COLORS = {
    Agri = { r = 0.46, g = 0.72, b = 0.36, a = 1 },
    Exterm = { r = 0.82, g = 0.30, b = 0.27, a = 1 },
    Explor = { r = 0.30, g = 0.62, b = 0.88, a = 1 },
    Coleta = { r = 0.88, g = 0.72, b = 0.28, a = 1 },
    Animais = { r = 0.82, g = 0.52, b = 0.30, a = 1 }
}
local SEQUENCE_FALLBACK_COLORS = {
    { r = 0.65, g = 0.47, b = 0.86, a = 1 },
    { r = 0.30, g = 0.76, b = 0.70, a = 1 },
    { r = 0.86, g = 0.46, b = 0.66, a = 1 },
    { r = 0.90, g = 0.62, b = 0.26, a = 1 },
    { r = 0.55, g = 0.70, b = 0.90, a = 1 }
}

-- Cor de uma sequencia: fixa para as do mod, derivada do nome para as criadas pelo admin.
local function getSequenceColor(sequenceID)
    local id = tostring(sequenceID or "")
    for key, color in pairs(SEQUENCE_COLORS) do
        if string.find(id, "Seq_" .. key, 1, true) then
            return color
        end
    end
    local hash = 0
    for index = 1, #id do
        hash = (hash * 31 + string.byte(id, index)) % 100003
    end
    return SEQUENCE_FALLBACK_COLORS[(hash % #SEQUENCE_FALLBACK_COLORS) + 1]
end

local function getMissionColor(missionOrType)
    local typeId = missionOrType
    if type(typeId) == "table" then
        if typeId.sequenceID then
            return getSequenceColor(typeId.sequenceID)
        end
        typeId = typeId.type
    end

    if type(typeId) == "string" and string.sub(typeId, 1, 4) == "seq:" then
        return getSequenceColor(string.sub(typeId, 5))
    end

    if typeId == "global" or typeId == CAT_GLOBAL then
        return COLOR_GLOBAL
    end

    if typeId == CAT_ACTIVE then
        return COLORS.accent
    elseif typeId == CAT_ALL then
        return COLORS.textDim
    elseif typeId == CAT_DONE then
        return COLORS.success
    end

    local typeData = TM42.getMissionTypeData(typeId)
    return (typeData and typeData.badgeColor) or COLORS.textMuted
end

local function initChild(parent, child)
    child:initialise()
    child:instantiate()
    parent:addChild(child)
    return child
end

local function styleButton(button, variant)
    variant = variant or "default"

    button.font = UIFont.Small
    button.textColor = { r = COLORS.textMain.r, g = COLORS.textMain.g, b = COLORS.textMain.b, a = 1 }
    button.borderColor = { r = 0.23, g = 0.23, b = 0.25, a = 1 }
    button.backgroundColor = tint(COLORS.itemFill, 1.0, 0.95)
    button.backgroundColorMouseOver = tint(COLORS.itemFillHover, 1.0, 0.98)

    if variant == "primary" then
        button.borderColor = tint(COLORS.barFill, 1.0, 1.00)
        button.backgroundColor = tint(COLORS.barFill, 0.32, 0.96)
        button.backgroundColorMouseOver = tint(COLORS.barFill, 0.50, 0.98)
        button.textColor = { r = 0.96, g = 0.86, b = 0.66, a = 1 }
    elseif variant == "success" then
        button.borderColor = tint(COLORS.success, 1.0, 1.00)
        button.backgroundColor = tint(COLORS.success, 0.30, 0.96)
        button.backgroundColorMouseOver = tint(COLORS.success, 0.48, 0.98)
        button.textColor = { r = 0.84, g = 0.94, b = 0.78, a = 1 }
    elseif variant == "danger" then
        button.borderColor = tint(COLORS.danger, 0.62, 1.00)
        button.backgroundColor = tint(COLORS.dangerSoft, 0.55, 0.96)
        button.backgroundColorMouseOver = tint(COLORS.dangerSoft, 0.85, 0.98)
        button.textColor = { r = 0.91, g = 0.70, b = 0.66, a = 1 }
    elseif variant == "subtle" then
        button.textColor = { r = COLORS.textDim.r, g = COLORS.textDim.g, b = COLORS.textDim.b, a = 1 }
    end
end

local function addButton(parent, x, y, width, height, title, target, onclick, variant)
    local button = ISButton:new(x, y, width, height, title, target, onclick)
    styleButton(button, variant)
    return initChild(parent, button)
end

-- Largura de texto com cache (a chamada ao motor e cara e repetida a cada frame).
local measureCache = {}
local measureCacheCount = 0

local function measureTextWidth(font, text)
    text = tostring(text or "")
    local perFont = measureCache[font]
    if not perFont then
        perFont = {}
        measureCache[font] = perFont
    end
    local width = perFont[text]
    if width == nil then
        if measureCacheCount >= 6000 then
            measureCache = {}
            measureCacheCount = 0
            perFont = {}
            measureCache[font] = perFont
        end
        width = TEXT_MANAGER:MeasureStringX(font, text)
        perFont[text] = width
        measureCacheCount = measureCacheCount + 1
    end
    return width
end

local function isLocalPlayerSafe(player)
    if not player then
        return false
    end

    if type(player.isLocalPlayer) == "function" then
        local ok, result = pcall(function()
            return player:isLocalPlayer()
        end)
        if ok then
            return result
        end
    end

    local localPlayer = getPlayer and getPlayer() or nil
    return localPlayer ~= nil and player == localPlayer
end

local function fitTextToWidth(font, text, maxWidth)
    local value = tostring(text or "")
    if value == "" or measureTextWidth(font, value) <= maxWidth then
        return value
    end

    local ellipsis = "..."
    local trimmed = value
    while #trimmed > 0 do
        trimmed = trimmed:sub(1, #trimmed - 1)
        local candidate = trimmed .. ellipsis
        if measureTextWidth(font, candidate) <= maxWidth then
            return candidate
        end
    end

    return ellipsis
end

-- Quebra o texto por palavras respeitando a largura. maxLines = nil => sem limite.
local function wrapTextUncached(font, text, maxWidth, maxLines)
    local lines = {}
    local overflow = false
    local value = tostring(text or "")
    maxWidth = math.max(12, maxWidth or 12)

    if value == "" then
        return { "" }, false
    end

    value = string.gsub(value, "\r", "")
    for rawLine in string.gmatch(value .. "\n", "(.-)\n") do
        local current = ""

        for word in string.gmatch(rawLine, "%S+") do
            local candidate = (current == "") and word or (current .. " " .. word)
            if measureTextWidth(font, candidate) <= maxWidth then
                current = candidate
            else
                if current ~= "" then
                    lines[#lines + 1] = current
                    if maxLines and #lines >= maxLines then
                        overflow = true
                        break
                    end
                end
                current = word

                if measureTextWidth(font, current) > maxWidth then
                    current = fitTextToWidth(font, current, maxWidth)
                end
            end
        end

        if maxLines and #lines >= maxLines then
            overflow = true
            break
        end

        lines[#lines + 1] = current
    end

    -- Remove linhas vazias no final.
    while #lines > 1 and lines[#lines] == "" do
        table.remove(lines)
    end

    if #lines == 0 then
        lines[1] = ""
    end

    if overflow and #lines > 0 then
        lines[#lines] = fitTextToWidth(font, lines[#lines] .. "...", maxWidth)
    end

    return lines, overflow
end

-- Mesmo resultado de wrapTextUncached, guardado por (fonte, largura, linhas, texto).
-- As listas devolvidas sao so de leitura para quem chama.
local wrapCache = {}
local wrapCacheCount = 0

local function wrapText(font, text, maxWidth, maxLines)
    local value = tostring(text or "")
    local key = tostring(font) .. "|" .. tostring(maxWidth) .. "|" .. tostring(maxLines or 0) .. "|" .. value
    local entry = wrapCache[key]
    if entry then
        return entry[1], entry[2]
    end
    local lines, overflow = wrapTextUncached(font, value, maxWidth, maxLines)
    if wrapCacheCount >= 800 then
        wrapCache = {}
        wrapCacheCount = 0
    end
    wrapCache[key] = { lines, overflow }
    wrapCacheCount = wrapCacheCount + 1
    return lines, overflow
end

local function drawLines(target, font, lines, x, y, color, lineHeight, alpha)
    lineHeight = lineHeight or TEXT_MANAGER:getFontHeight(font)
    for _, line in ipairs(lines) do
        target:drawText(line, x, y, color.r, color.g, color.b, alpha or color.a or 1, font)
        y = y + lineHeight
    end
    return y
end

local function drawWrapped(target, font, text, x, y, maxWidth, maxLines, color, lineHeight, alpha)
    return drawLines(target, font, wrapText(font, text, maxWidth, maxLines), x, y, color, lineHeight, alpha)
end

local function drawShadowText(target, text, x, y, color, font, alpha, align)
    font = font or UIFont.Small
    alpha = (alpha or 1) * (TM42_UIState.trackerFade or 1)
    local drawFn = target.drawText
    if align == "right" then
        drawFn = target.drawTextRight
    elseif align == "centre" then
        drawFn = target.drawTextCentre
    end
    drawFn(target, text, x + 1, y + 1, 0, 0, 0, 0.85 * alpha, font)
    drawFn(target, text, x, y, color.r, color.g, color.b, alpha, font)
end

local function drawHLine(target, x, y, width, alpha, color)
    color = color or COLORS.line
    target:drawRect(x, y, width, 1, alpha or 1, color.r, color.g, color.b)
end

local function drawChip(target, text, x, y, color, font, alpha)
    font = font or UIFont.Small
    alpha = alpha or 1
    local width = measureTextWidth(font, text) + 12
    local height = FONT_HGT_SMALL + 4
    target:drawRect(x, y, width, height, 0.55 * alpha, color.r * 0.18, color.g * 0.18, color.b * 0.18)
    target:drawRectBorder(x, y, width, height, 0.75 * alpha, color.r * 0.75, color.g * 0.75, color.b * 0.75)
    target:drawText(text, x + 6, y + 2, color.r, color.g, color.b, alpha, font)
    return width, height
end

local function chipWidth(text)
    return measureTextWidth(UIFont.Small, text) + 12
end

local function drawGlyph(target, x, y, size, mission, alpha, font)
    alpha = alpha or 1
    local accent = getMissionColor(mission)
    local letter = "M"
    if type(mission) == "table" then
        letter = TM42.getMissionLetter(mission) or "M"
    end
    font = font or ((size >= FONT_HGT_MEDIUM + 6) and UIFont.Medium or UIFont.Small)
    local fontHeight = TEXT_MANAGER:getFontHeight(font)
    target:drawRect(x, y, size, size, 0.16 * alpha, accent.r, accent.g, accent.b)
    target:drawRectBorder(x, y, size, size, alpha, accent.r, accent.g, accent.b)
    target:drawTextCentre(tostring(letter), x + math.floor(size / 2), y + math.floor((size - fontHeight) / 2), accent.r, accent.g, accent.b, alpha, font)
end

local function drawProgressBar(target, x, y, width, height, ratio, fillColor, alpha)
    alpha = alpha or 1
    fillColor = fillColor or COLORS.barFill
    ratio = math.max(0, math.min(1, ratio or 0))
    target:drawRect(x, y, width, height, 0.95 * alpha, COLORS.barBack.r, COLORS.barBack.g, COLORS.barBack.b)
    local fill = math.floor(width * ratio)
    if fill > 0 then
        target:drawRect(x, y, fill, height, alpha, fillColor.r, fillColor.g, fillColor.b)
    end
end

local function drawCheckBox(target, x, y, size, checked, alpha)
    alpha = alpha or 1
    if checked then
        target:drawRect(x, y, size, size, alpha, COLORS.success.r, COLORS.success.g, COLORS.success.b)
    else
        target:drawRect(x, y, size, size, 0.45 * alpha, 0, 0, 0)
        target:drawRectBorder(x, y, size, size, alpha, 0.55, 0.55, 0.55)
    end
end

local function cleanFieldLabel(text)
    return (tostring(text or ""):gsub("%%1", ""):gsub(":%s*$", ""):gsub("%s+$", ""))
end

local function nowMs()
    if getTimestampMs then
        return getTimestampMs()
    end
    return math.floor(os.time() * 1000)
end

-- ---------------------------------------------------------------------------
-- Dados das missoes para a interface
-- ---------------------------------------------------------------------------
local function ensureMissionSystemReady(forceRebuild)
    if not TM42 or not TM42.ensureRegistryReady or not TM42.rebuildMissionRegistry then
        return false
    end

    return forceRebuild and TM42.rebuildMissionRegistry(true) or TM42.ensureRegistryReady()
end

local function getLocalMission()
    local player = getPlayer()
    if not ensureMissionSystemReady(false) then
        return player, player and TM42.getModData(player) or nil, nil
    end

    local modData = TM42.getModData(player)
    return player, modData, TM42.getPreferredActiveMission(player, modData)
end

local function getTrackerMissions(player, modData)
    local missions = {}
    local seen = {}

    if not player or not modData then
        return missions
    end

    local function pushMission(mission)
        if not mission or not mission.id or seen[mission.id] then
            return
        end

        seen[mission.id] = true
        missions[#missions + 1] = mission
    end

    pushMission(TM42.getPreferredActiveMission(player, modData))

    for _, mission in ipairs(TM42.getActiveMissions(modData)) do
        pushMission(mission)
    end

    return missions
end

local function buildMissionEntry(mission, modData, player)
    local active = TM42.isMissionActive(mission.id, modData) == true
    local completed = TM42.isMissionCompleted(modData, mission.id) == true
    local done = (mission.isOneTime and not active and completed) and true or false
    local cooldown = (not done and not active and TM42.isMissionCoolingDown(modData, mission)) and true or false
    local locked = (not done and not active and not cooldown and not TM42.isMissionUnlocked(modData, mission)) and true or false
    local ready = (active and player and TM42.isMissionReady(player, mission, modData)) and true or false

    return {
        mission = mission,
        active = active,
        completed = completed,
        done = done,
        cooldown = cooldown,
        locked = locked,
        blockingTier = locked and TM42.getBlockingTier and TM42.getBlockingTier(modData, mission) or nil,
        ready = ready
    }
end

local function getEntryRank(entry)
    if entry.ready then return 1 end
    if entry.active then return 2 end
    if entry.done then return 6 end
    if entry.locked then return 5 end
    if entry.cooldown then return 4 end
    return 3
end

local function getStatusInfo(entry)
    if not entry then
        return getText("IGUI_TM42_Status_Available"), COLORS.success
    end
    if entry.global then
        if entry.global.status == "completed" then
            return L("Global_StatusCompleted"), COLORS.success
        elseif entry.global.status == "expired" then
            return L("Global_StatusExpired"), COLORS.danger
        end
        return L("Global_StatusActive"), COLORS.accent
    end
    if entry.ready then
        return L("Ready_Status"), COLORS.success
    end
    if entry.active then
        return getText("IGUI_TM42_Status_Active"), COLORS.accent
    end
    if entry.done then
        return getText("IGUI_TM42_Done"), COLORS.textDim
    end
    if entry.cooldown then
        return getText("IGUI_TM42_Status_Cooldown"), COLORS.disabled
    end
    if entry.locked then
        return getText("IGUI_TM42_Status_Locked"), COLORS.disabled
    end
    return getText("IGUI_TM42_Status_Available"), COLORS.textMuted
end

local function getPrerequisiteTitle(mission)
    local prerequisiteID = TM42.getMissionPrerequisiteId(mission)
    if not prerequisiteID then
        return nil
    end

    local prerequisite = TM42.getMissionById(prerequisiteID)
    if not prerequisite then
        return nil
    end
    return TM42.getMissionTitle(prerequisite)
end

local function formatCount(value)
    value = tonumber(value) or 0
    if math.abs(value - math.floor(value)) < 0.05 then
        return tostring(math.floor(value + 0.5))
    end
    return string.format("%.1f", value)
end

-- O que o jogador pode entregar agora na Global (cache curto: conta itens do inventario).
local function getGlobalDeliverState(view)
    local state = TM42_UIState.globalDeliver
    local now = nowMs()
    if not state or state.view ~= view or now - state.at > 500 then
        local list, total = TM42.getGlobalDeliverable(view)
        state = { at = now, list = list, total = total, view = view }
        TM42_UIState.globalDeliver = state
    end
    return state
end

-- Quantos itens parciais (com unidades faltando) da missao de coleta ha no inventario (cache curto).
local partialCountCache = {}
local function getPartialCount(player, mission)
    local now = nowMs()
    local cached = partialCountCache[mission.id]
    if cached and now - cached.at < 700 then
        return cached.value
    end
    local value = TM42.countPartialItemsByType(player, mission.requiredItem, TM42.missionAcceptsVariants and TM42.missionAcceptsVariants(mission) or false) or 0
    partialCountCache[mission.id] = { at = now, value = value }
    return value
end

-- Monta a lista de objetivos da missao. live = true calcula o progresso atual.
local function buildObjectives(player, mission, modData, live)
    local objectives = {}
    if not mission then
        return objectives
    end

    if mission.isGlobal then
        local view = mission.globalView or (TM42.Global and TM42.Global.getView() or nil)
        local kills = view and tonumber(view.kills) or 0
        local target = view and tonumber(view.target) or tonumber(mission.targetCount) or 0
        local completed = view ~= nil and view.status == "completed"
        if target > 0 then
            objectives[#objectives + 1] = {
                text = L("Global_Objective", TM42.formatCoins(target)),
                current = TM42.formatCoins(kills),
                target = TM42.formatCoins(target),
                ratio = math.min(1, kills / target),
                live = true,
                complete = completed or kills >= target
            }
        end
        for _, need in ipairs(view and type(view.needs) == "table" and view.needs or {}) do
            local goal = math.max(1, tonumber(need.target) or 1)
            local current = tonumber(need.current) or 0
            objectives[#objectives + 1] = {
                text = L("Global_ObjectiveItem", TM42.getItemDisplayName(need.type)),
                current = TM42.formatCoins(current),
                target = TM42.formatCoins(goal),
                ratio = math.min(1, current / goal),
                live = true,
                complete = completed or current >= goal
            }
        end
        return objectives
    end

    if mission.type == "refill" and (mission.targetDistance or 0) > 0 then
        local kills, targetKills, distance, targetDistance = 0, (mission.targetKills or mission.targetCount or 0), 0, mission.targetDistance
        if live and player and TM42.getRefillMissionProgress then
            kills, targetKills, distance, targetDistance = TM42.getRefillMissionProgress(player, mission, modData)
        end
        targetKills = tonumber(targetKills) or 0
        targetDistance = tonumber(targetDistance) or 0

        objectives[#objectives + 1] = {
            text = getText("IGUI_TM42_Target_Kill", targetKills),
            current = live and formatCount(kills) or nil,
            target = formatCount(targetKills),
            ratio = targetKills > 0 and math.min(1, (tonumber(kills) or 0) / targetKills) or 1,
            live = live
        }
        objectives[#objectives + 1] = {
            text = getText("IGUI_TM42_Target_Walk", targetDistance),
            current = live and formatCount(distance) or nil,
            target = formatCount(targetDistance),
            ratio = targetDistance > 0 and math.min(1, (tonumber(distance) or 0) / targetDistance) or 1,
            live = live
        }
    else
        local objective = {
            text = TM42.getMissionTargetText(mission),
            live = live,
            ratio = 0
        }
        if live and player then
            local current, target = TM42.getMissionProgressDisplay(player, mission, modData)
            objective.current = current
            objective.target = target
            objective.ratio = TM42.getMissionProgressRatio(player, mission, modData) or 0
            -- Item com unidades faltando (ex.: linha usada) nao conta: avisa quantos ha no inventario.
            if mission.type == "gather" and mission.requiredItem and TM42.countPartialItemsByType then
                local partial = getPartialCount(player, mission)
                if partial > 0 then
                    objective.text = objective.text .. "  (" .. L("Info_PartialIgnored", partial) .. ")"
                end
            end
        end
        objectives[#objectives + 1] = objective
    end

    for _, objective in ipairs(objectives) do
        objective.complete = objective.live and (objective.ratio or 0) >= 0.999
    end

    return objectives
end

-- Progresso resumido (texto e razao) com cache curto para nao recalcular a cada frame.
local function getLiveProgress(entry, player, modData)
    local now = nowMs()
    if entry.progressCache and now - entry.progressCache.at < 400 then
        return entry.progressCache
    end

    local mission = entry.mission
    local current, target = TM42.getMissionProgressDisplay(player, mission, modData)
    local ratio = TM42.getMissionProgressRatio(player, mission, modData) or 0
    local ready = TM42.isMissionReady(player, mission, modData) == true
    entry.progressCache = {
        at = now,
        text = tostring(current) .. "/" .. tostring(target),
        ratio = ratio,
        ready = ready
    }
    if mission.type == "refill" and (mission.targetDistance or 0) > 0 then
        entry.progressCache.text = tostring(math.floor(ratio * 100 + 0.5)) .. "%"
    end
    entry.ready = ready
    return entry.progressCache
end

local itemTextureCache = {}
local function getItemTexture(fullType)
    if not fullType then
        return nil
    end
    if itemTextureCache[fullType] ~= nil then
        return itemTextureCache[fullType] or nil
    end

    local texture = nil
    local scriptItem = TM42.findScriptItem and TM42.findScriptItem(fullType) or nil
    if scriptItem then
        local ok, result = pcall(function()
            return scriptItem:getNormalTexture()
        end)
        if ok and result then
            texture = result
        end

        if not texture then
            local okIcon, icon = pcall(function()
                return scriptItem:getIcon()
            end)
            if okIcon and icon and getTexture then
                texture = getTexture("Item_" .. tostring(icon))
            end
        end
    end

    itemTextureCache[fullType] = texture or false
    return texture
end

local rewardRowsCache = setmetatable({}, { __mode = "k" })

local function buildRewardRows(mission)
    local cachedRows = rewardRowsCache[mission]
    if cachedRows then
        return cachedRows
    end
    local rows = {}
    for _, reward in ipairs(TM42.getMissionRewards(mission) or {}) do
        local row = {
            name = TM42.getRewardDisplayName(reward),
            count = math.max(1, tonumber(reward.count) or 1),
            random = reward.pool ~= nil and reward.type == nil
        }
        if reward.type then
            row.texture = getItemTexture(reward.type)
        end
        rows[#rows + 1] = row
    end
    if type(mission) == "table" then
        rewardRowsCache[mission] = rows
    end
    return rows
end

local function countCompleted(modData)
    local total = 0
    if not modData then
        return total
    end
    if TM42.countCompletedMissions then
        return TM42.countCompletedMissions(modData)
    end
    for key, value in pairs(TM42.ensureCompletedTable(modData) or {}) do
        if value == true and not (TM42.isTrailLockKey and TM42.isTrailLockKey(key)) then
            total = total + 1
        end
    end
    return total
end

local function clearList(list)
    if not list then
        return
    end

    list:clear()
    list.selected = -1
    list.mouseoverselected = -1
    if list.setScrollHeight then
        list:setScrollHeight(0)
    end
    if list.setYScroll then
        list:setYScroll(0)
    end
end

local function getSelectedListItem(list)
    if not list or not list.items then
        return nil
    end

    local index = list.selected or -1
    if index < 1 or index > #list.items then
        return nil
    end

    local entry = list.items[index]
    return entry and entry.item or nil
end

local function getPlayerScreenArea()
    local player = getPlayer()
    local playerNum = player and player.getPlayerNum and player:getPlayerNum() or 0
    local screenX = getPlayerScreenLeft and getPlayerScreenLeft(playerNum) or 0
    local screenY = getPlayerScreenTop and getPlayerScreenTop(playerNum) or 0
    local screenW = getPlayerScreenWidth and getPlayerScreenWidth(playerNum) or getCore():getScreenWidth()
    local screenH = getPlayerScreenHeight and getPlayerScreenHeight(playerNum) or getCore():getScreenHeight()
    return screenX, screenY, screenW, screenH
end

local function getHudIconAnchor(width, offsetX, offsetY)
    local screenX, screenY, _, screenH = getPlayerScreenArea()
    local x = screenX + (offsetX or 30) - math.floor(width / 2)
    local y = screenY + (offsetY or 700) - math.floor(width / 2)
    local maxY = screenY + screenH - width - 24

    return math.max(10, x), math.max(screenY + 24, math.min(y, maxY))
end

local function getMissionWindowAnchor(width, height)
    local screenX, screenY, screenW, screenH = getPlayerScreenArea()
    local x = screenX + math.floor((screenW - width) / 2)
    local y = screenY + 72
    local maxX = screenX + screenW - width - 24
    local maxY = screenY + screenH - height - 24
    return math.max(screenX + 24, math.min(x, maxX)), math.max(screenY + 24, math.min(y, maxY))
end

local function resizeMissionWindowWithinScreen(window, requestedWidth, requestedHeight)
    local screenX, screenY, screenW, screenH = getPlayerScreenArea()
    local minimumWidth = window.minimumWidth or 0
    local minimumHeight = window.minimumHeight or 0
    local maximumWidth = math.max(minimumWidth, screenX + screenW - window:getX() - 8)
    local maximumHeight = math.max(minimumHeight, screenY + screenH - window:getY() - 8)
    local width = math.max(minimumWidth, math.min(requestedWidth, maximumWidth))
    local height = math.max(minimumHeight, math.min(requestedHeight, maximumHeight))

    window:setWidth(width)
    window:setHeight(height)
    if window.applyLayout then
        window:applyLayout(false)
    end
end

-- Usa os controles nativos da ISCollapsableWindow sem duplicar botoes no titulo.
local function configureMissionWindowChrome(window)
    window:setResizable(true)
    window.pin = true

    if window.closeButton then
        window.closeButton:setAnchorsTBLR(true, false, false, true)
        window.closeButton:setX(window.width - window.closeButton.width - 1)
    end
    if window.collapseButton then
        window.collapseButton:setVisible(false)
    end
    if window.pinButton then
        window.pinButton:setVisible(false)
    end
    if window.resizeWidget2 then
        window.resizeWidget2.resizeFunction = resizeMissionWindowWithinScreen
        window.resizeWidget2:bringToTop()
    end
    if window.resizeWidget then
        window.resizeWidget.resizeFunction = resizeMissionWindowWithinScreen
        window.resizeWidget:bringToTop()
    end
end

local function getTrackerAnchor(width, height)
    local screenX, screenY, _, screenH = getPlayerScreenArea()
    local x = TM42_MiniTracker.lastX or (screenX + 24)
    local y = TM42_MiniTracker.lastY or (screenY + 118)
    local maxY = screenY + screenH - height - 24
    return x, math.max(screenY + 24, math.min(y, maxY))
end

-- Maiusculas com acento. Em Lua do jogo as strings sao caracteres (nao bytes UTF-8).
local function upperText(value)
    local text = string.upper(tostring(value or ""))
    return (string.gsub(text, "[\224-\254]", function(c)
        local code = string.byte(c)
        if code == 247 then
            return c
        end
        return string.char(code - 32)
    end))
end

local function isChatFocused()
    return ISChat and ISChat.instance and ISChat.instance.textEntry and ISChat.instance.textEntry:isFocused() or false
end

local function isSearchFocused()
    local window = TM42_Window and TM42_Window.instance
    if window and window.searchBox and window.searchBox.isFocused and window.searchBox:isFocused() then
        return true
    end
    local shopWindow = TM42_ShopWindow and TM42_ShopWindow.instance or nil
    if shopWindow and shopWindow.searchBox and shopWindow.searchBox.isFocused and shopWindow.searchBox:isFocused() then
        return true
    end
    local transfer = TM42_TransferWindow and TM42_TransferWindow.instance or nil
    if transfer then
        for _, entry in ipairs({ transfer.searchBox, transfer.amountBox }) do
            if entry and entry.isFocused and entry:isFocused() then
                return true
            end
        end
    end
    local market = TM42_MarketWindow and TM42_MarketWindow.instance or nil
    if market then
        for _, entry in ipairs({ market.searchBox, market.qtyBox, market.priceBox }) do
            if entry and entry.isFocused and entry:isFocused() then
                return true
            end
        end
    end
    if TM42 and TM42.isAdminTextFocused and TM42.isAdminTextFocused() then
        return true
    end
    return false
end

local function lowerText(value)
    return string.lower(tostring(value or ""))
end

-- ===========================================================================
-- Janela principal: Quadro de Missoes
-- ===========================================================================
local function getSummaryHeight()
    return FONT_HGT_SMALL + FONT_HGT_MEDIUM + 16
end

local function getRailRowHeight()
    return FONT_HGT_SMALL + 14
end

-- ---------------------------------------------------------------------------
-- Engrenagem (barra de titulo) + popup de transparencia
-- ---------------------------------------------------------------------------
TM42_GearButton = ISButton:derive("TM42_GearButton")

local GEAR_BITMAP = {
    "...###...",
    ".#.###.#.",
    "..#####..",
    "###...###",
    "###...###",
    "###...###",
    "..#####..",
    ".#.###.#.",
    "...###...",
}

function TM42_GearButton:new(x, y, size, target, onclick)
    local o = ISButton:new(x, y, size, size, "", target, onclick)
    setmetatable(o, self)
    self.__index = self
    o.borderColor = { r = 0, g = 0, b = 0, a = 0 }
    o.backgroundColor = { r = 0, g = 0, b = 0, a = 0 }
    o.backgroundColorMouseOver = { r = 0, g = 0, b = 0, a = 0 }
    return o
end

function TM42_GearButton:render()
    local over = self:isMouseOver()
    local color = over and COLORS.accent or COLORS.textMuted
    local pixel = math.max(1, math.floor(math.min(self.width, self.height) / #GEAR_BITMAP))
    local size = pixel * #GEAR_BITMAP
    local x0 = math.floor((self.width - size) / 2)
    local y0 = math.floor((self.height - size) / 2)
    if over then
        self:drawRect(0, 0, self.width, self.height, 0.14, 1, 1, 1)
    end
    for row, line in ipairs(GEAR_BITMAP) do
        for col = 1, #line do
            if string.sub(line, col, col) == "#" then
                self:drawRect(x0 + (col - 1) * pixel, y0 + (row - 1) * pixel, pixel, pixel, 1, color.r, color.g, color.b)
            end
        end
    end
end

TM42_OpacityPopup = ISPanel:derive("TM42_OpacityPopup")

function TM42_OpacityPopup:new(owner, x, y)
    local buttonW = S(46)
    local buttonH = FONT_HGT_SMALL + 10
    local gap = 6
    local width = PAD * 2 + #OPACITY_LEVELS * buttonW + (#OPACITY_LEVELS - 1) * gap
    local height = PAD * 2 + FONT_HGT_SMALL + 6 + buttonH
    local o = ISPanel:new(x, y, width, height)
    setmetatable(o, self)
    self.__index = self
    o.owner = owner
    o.backgroundColor = { r = 0.045, g = 0.047, b = 0.052, a = 0.99 }
    o.borderColor = COLORS.windowBorder
    o.buttonW, o.buttonH, o.gap = buttonW, buttonH, gap
    return o
end

function TM42_OpacityPopup:createChildren()
    local current = getOpacity()
    local x = PAD
    local y = PAD + FONT_HGT_SMALL + 6
    self.levelButtons = {}
    for _, level in ipairs(OPACITY_LEVELS) do
        local selected = math.abs(level - current) < 0.01
        local label = tostring(math.floor(level * 100 + 0.5)) .. "%"
        local button = addButton(self, x, y, self.buttonW, self.buttonH, label, self, TM42_OpacityPopup.onLevelPressed, selected and "primary" or nil)
        button.level = level
        self.levelButtons[#self.levelButtons + 1] = button
        x = x + self.buttonW + self.gap
    end
end

function TM42_OpacityPopup:prerender()
    ISPanel.prerender(self)
    self:drawText(upperText(L("Opacity_Title")), PAD, PAD - 1, COLORS.textDim.r, COLORS.textDim.g, COLORS.textDim.b, 1, UIFont.Small)
end

function TM42_OpacityPopup:onLevelPressed(button)
    TM42_UI_setOpacity(button.level)
    self:close()
end

function TM42_OpacityPopup:close()
    if self.owner then
        self.owner.opacityPopup = nil
    end
    self:setVisible(false)
    self:removeFromUIManager()
end

function TM42_Window:titleBarHeight()
    return getModTitleBarHeight(self, ISCollapsableWindow.titleBarHeight(self))
end

function TM42_Window:new(x, y, width, height)
    local o = ISCollapsableWindowJoypad:new(x, y, width, height)
    setmetatable(o, self)
    self.__index = self

    o.title = getText("IGUI_TM42_Title")
    o.pin = true
    o.resizable = true
    o.minimumWidth = WINDOW_MIN_WIDTH
    o.minimumHeight = WINDOW_MIN_HEIGHT
    o.backgroundColor = COLORS.windowBackground
    o.borderColor = COLORS.windowBorder
    o.selectedCategoryId = TM42_Window.currentCategoryId
    o.selectedMissionId = nil
    o.pendingAcceptMissionID = nil
    o.layoutWidth = -1
    o.layoutHeight = -1
    o.searchText = ""
    o.stats = { active = 0, max = 0, done = 0, ready = 0 }

    return o
end

function TM42_Window:close()
    if self.opacityPopup then
        self.opacityPopup:close()
    end
    TM42_Window.lastWidth = math.floor(self:getWidth())
    TM42_Window.lastHeight = math.floor(self:getHeight())
    TM42_Window.lastX = math.floor(self:getX())
    TM42_Window.lastY = math.floor(self:getY())
    TM42_Joypad.release(self)
    TM42_Window.currentCategoryId = self.selectedCategoryId
    TM42_Window.instance = nil
    if self.searchBox and self.searchBox.unfocus then
        self.searchBox:unfocus()
    end
    ISCollapsableWindow.close(self)
end

function TM42_Window:prerender()
    self:applyLayout(false)

    local title = self.title
    self.title = ""
    ISCollapsableWindow.prerender(self)
    self.title = title

    local titleHeight = self:titleBarHeight()
    local titleX = math.floor((self.width + 1) / 2)
    local titleY = math.max(2, math.floor((titleHeight - FONT_HGT_MEDIUM) / 2))
    self:drawTextCentre(title or "", titleX, titleY, COLORS.textMain.r, COLORS.textMain.g, COLORS.textMain.b, 1, UIFont.Medium)

    self:drawSummary(titleHeight)
    TM42_Joypad.hint(self, "IGUI_TM42_Pad_Missions")
end

-- Faixa de resumo: Ativas x/y, Concluidas, Para resgatar + campo de busca.
function TM42_Window:drawSummary(top)
    local height = getSummaryHeight()
    self:drawRect(1, top, self.width - 2, height, COLORS.summaryBackground.a, COLORS.summaryBackground.r, COLORS.summaryBackground.g, COLORS.summaryBackground.b)
    drawHLine(self, 1, top + height - 1, self.width - 2, 1)

    local stats = self.stats or {}
    local items = {
        { label = L("Summary_Active"), value = tostring(stats.active or 0) .. " / " .. tostring(stats.max or 0), color = COLORS.textMain },
        { label = L("Summary_Done"), value = tostring(stats.done or 0), color = COLORS.textMain },
        { label = L("Summary_Ready"), value = tostring(stats.ready or 0), color = (stats.ready or 0) > 0 and COLORS.success or COLORS.textDim },
        { label = L("Summary_Discovered"), value = tostring(stats.discovered or 0), color = COLORS.textMain }
    }

    local x = PAD + 6
    local labelY = top + 7
    local valueY = labelY + FONT_HGT_SMALL + 1
    local balanceAnchor = self.shopButton or self.sendButton or self.searchBox
    local limitX = balanceAnchor and (balanceAnchor:getX() - 12) or (self.width - PAD)

    -- Moedas: bloco ao lado dos controles da faixa de resumo.
    if SHOW_COIN_CONTROLS and balanceAnchor then
        local _, summaryModData = getLocalMission()
        local balanceLabel = upperText(L("Summary_Balance"))
        local balanceValue = TM42.formatCoins(TM42.getWallet(summaryModData))
        local blockWidth = math.max(measureTextWidth(UIFont.Small, balanceLabel), measureTextWidth(UIFont.Medium, balanceValue))
        local blockRight = balanceAnchor:getX() - 14
        local blockX = blockRight - blockWidth
        self:drawText(balanceLabel, blockRight - measureTextWidth(UIFont.Small, balanceLabel), labelY, COLORS.textDim.r, COLORS.textDim.g, COLORS.textDim.b, 1, UIFont.Small)
        self:drawText(balanceValue, blockRight - measureTextWidth(UIFont.Medium, balanceValue), valueY, COLORS.accent.r, COLORS.accent.g, COLORS.accent.b, 1, UIFont.Medium)
        limitX = blockX - 14
    end
    for _, item in ipairs(items) do
        local label = upperText(item.label)
        local width = math.max(measureTextWidth(UIFont.Small, label), measureTextWidth(UIFont.Medium, item.value)) + 22
        if x + width - 22 > limitX then
            break
        end
        self:drawText(label, x, labelY, COLORS.textDim.r, COLORS.textDim.g, COLORS.textDim.b, 1, UIFont.Small)
        self:drawText(item.value, x, valueY, item.color.r, item.color.g, item.color.b, 1, UIFont.Medium)
        x = x + width
    end
end

function TM42_Window:applyLayout(force)
    if not self.body or not self.categoryList or not self.missionList or not self.detailArea then
        return
    end

    local width = math.floor(self:getWidth())
    local height = math.floor(self:getHeight())
    if not force and self.layoutWidth == width and self.layoutHeight == height then
        return
    end

    self.layoutWidth = width
    self.layoutHeight = height

    local titleHeight = self:titleBarHeight()
    local summaryHeight = getSummaryHeight()
    local resizeHeight = self:resizeWidgetHeight()
    local bodyY = titleHeight + summaryHeight
    local bodyHeight = math.max(140, height - bodyY - resizeHeight)

    if self.gearButton then
        local gearSize = math.max(S(16), titleHeight - 12)
        self.gearButton:setWidth(gearSize)
        self.gearButton:setHeight(gearSize)
        self.gearButton:setX(width - titleHeight - gearSize - 6)
        self.gearButton:setY(math.floor((titleHeight - gearSize) / 2))
    end

    if self.searchBox then
        local searchWidth = math.max(S(150), math.min(S(280), math.floor(width * 0.28)))
        local searchHeight = FONT_HGT_SMALL + 10
        self.searchBox:setX(width - searchWidth - PAD - 4)
        self.searchBox:setY(titleHeight + math.floor((summaryHeight - searchHeight) / 2))
        self.searchBox:setWidth(searchWidth)
        self.searchBox:setHeight(searchHeight)
        local rightEdge = self.searchBox:getX() - 10
        if self.sendButton then
            local sendWidth = math.max(S(84), measureTextWidth(UIFont.Small, self.sendButton.title or "") + 24)
            self.sendButton:setWidth(sendWidth)
            self.sendButton:setHeight(searchHeight)
            self.sendButton:setX(rightEdge - sendWidth)
            self.sendButton:setY(self.searchBox:getY())
            rightEdge = rightEdge - sendWidth - 10
        end
        if self.shopButton then
            local shopWidth = math.max(S(84), measureTextWidth(UIFont.Small, self.shopButton.title or "") + 24)
            self.shopButton:setWidth(shopWidth)
            self.shopButton:setHeight(searchHeight)
            self.shopButton:setX(rightEdge - shopWidth)
            self.shopButton:setY(self.searchBox:getY())
        end
    end

    self.body:setX(0)
    self.body:setY(bodyY)
    self.body:setWidth(width)
    self.body:setHeight(bodyHeight)

    -- Colunas: trilho e lista crescem ate um limite; o painel de detalhes fica
    -- com o restante. Abaixo do minimo, reduz lista e trilho antes dos detalhes.
    local available = width - 2
    local railWidth = math.max(RAIL_MIN_WIDTH, math.min(S(220), math.floor(available * 0.18)))
    local listWidth = math.max(LIST_MIN_WIDTH, math.min(S(400), math.floor(available * 0.34)))
    local detailWidth = available - railWidth - listWidth

    if detailWidth < DETAIL_MIN_WIDTH then
        local missing = DETAIL_MIN_WIDTH - detailWidth
        local listReduction = math.min(missing, math.max(0, listWidth - LIST_MIN_WIDTH))
        listWidth = listWidth - listReduction
        missing = missing - listReduction
        railWidth = railWidth - math.min(missing, math.max(0, railWidth - RAIL_MIN_WIDTH))
        detailWidth = available - railWidth - listWidth
    end

    self.categoryList:setX(1)
    self.categoryList:setY(0)
    self.categoryList:setWidth(railWidth)
    self.categoryList:setHeight(bodyHeight)

    -- Cabecalho da trilha (so aparece ao abrir uma trilha de profissao).
    local headerHeight = 0
    if self.trailHeader then
        headerHeight = self.trailInfo and self:measureTrailHeader(self.trailInfo, listWidth) or 0
        self.trailHeader:setX(1 + railWidth)
        self.trailHeader:setY(0)
        self.trailHeader:setWidth(listWidth)
        self.trailHeader:setHeight(math.max(1, headerHeight))
        self.trailHeader:setVisible(headerHeight > 0)
        self.trailHeaderHeight = headerHeight
    end

    self.missionList:setX(1 + railWidth)
    self.missionList:setY(headerHeight)
    self.missionList:setWidth(listWidth)
    self.missionList:setHeight(math.max(40, bodyHeight - headerHeight))

    self.detailArea:setX(1 + railWidth + listWidth)
    self.detailArea:setY(0)
    self.detailArea:setWidth(math.max(1, detailWidth))
    self.detailArea:setHeight(bodyHeight)

    local footerHeight = 30 + PAD * 2
    self.detailPanel:setX(0)
    self.detailPanel:setY(0)
    self.detailPanel:setWidth(math.max(1, detailWidth))
    self.detailPanel:setHeight(math.max(40, bodyHeight - footerHeight))

    self:updateAcceptButton()
end

function TM42_Window:keepInsidePlayerScreen()
    local screenX, screenY, screenW, screenH = getPlayerScreenArea()
    local availableWidth = math.max(320, screenW - 16)
    local availableHeight = math.max(260, screenH - 16)

    self.minimumWidth = math.min(WINDOW_MIN_WIDTH, availableWidth)
    self.minimumHeight = math.min(WINDOW_MIN_HEIGHT, availableHeight)

    if self.width > availableWidth then
        self:setWidth(availableWidth)
    end
    if self.height > availableHeight then
        self:setHeight(availableHeight)
    end

    local minX = screenX + 8
    local minY = screenY + 8
    local maxX = math.max(minX, screenX + screenW - self.width - 8)
    local maxY = math.max(minY, screenY + screenH - self.height - 8)
    local x = math.max(minX, math.min(self:getX(), maxX))
    local y = math.max(minY, math.min(self:getY(), maxY))

    if x ~= self:getX() then
        self:setX(x)
    end
    if y ~= self:getY() then
        self:setY(y)
    end
end

-- Area de detalhes: fundo + linha superior do rodape com os botoes.
local function detailAreaPrerender(panel)
    panel:drawRect(0, 0, panel.width, panel.height, COLORS.sectionBackground.a, COLORS.sectionBackground.r, COLORS.sectionBackground.g, COLORS.sectionBackground.b)
    local footerTop = panel.height - (30 + PAD * 2)
    drawHLine(panel, PAD, footerTop, panel.width - PAD * 2, 1)
end

function TM42_Window:createChildren()
    ISCollapsableWindow.createChildren(self)
    configureMissionWindowChrome(self)

    local bodyY = self:titleBarHeight() + getSummaryHeight()
    local bodyHeight = math.max(140, self.height - bodyY)

    self.searchBox = ISTextEntryBox:new("", self.width - 240, self:titleBarHeight() + 10, 220, FONT_HGT_SMALL + 10)
    self.searchBox.font = UIFont.Small
    self.searchBox:initialise()
    self.searchBox:instantiate()
    self.searchBox.placeholderText = L("Search_Placeholder")
    self.searchBox.backgroundColor = { r = 0.07, g = 0.07, b = 0.08, a = 1 }
    self.searchBox.borderColor = { r = 0.23, g = 0.23, b = 0.25, a = 1 }
    if self.searchBox.setClearButton then
        self.searchBox:setClearButton(true)
    end
    self:addChild(self.searchBox)

    local gearSize = math.max(S(16), self:titleBarHeight() - 12)
    self.gearButton = TM42_GearButton:new(self.width - self:titleBarHeight() - gearSize - 6, math.floor((self:titleBarHeight() - gearSize) / 2), gearSize, self, TM42_Window.onGearPressed)
    self.gearButton:initialise()
    self.gearButton:instantiate()
    self:addChild(self.gearButton)

    if TM42.ShopEnabled then
        self.shopButton = addButton(self, self.width - 360, self:titleBarHeight() + 10, S(90), FONT_HGT_SMALL + 10, upperText(L("Btn_Shop")), self, TM42_Window.onShopPressed, "primary")
    end
    if SHOW_COIN_CONTROLS then
        self.sendButton = addButton(self, self.width - 260, self:titleBarHeight() + 10, S(90), FONT_HGT_SMALL + 10, upperText(L("Btn_Send")), self, TM42_Window.onSendPressed, "primary")
    end

    self.body = ISPanel:new(0, bodyY, self.width, bodyHeight)
    self.body:noBackground()
    initChild(self, self.body)

    -- Trilho lateral com as abas.
    self.categoryList = ISScrollingListBox:new(1, 0, 170, bodyHeight)
    self.categoryList.itemheight = getRailRowHeight()
    self.categoryList.font = UIFont.Small
    self.categoryList.backgroundColor = COLORS.railBackground
    self.categoryList.borderColor = COLORS.line
    self.categoryList.drawBorder = true
    self.categoryList.doDrawItem = function(list, y, item, alt)
        return self:drawRailItem(list, y, item, alt)
    end
    self.categoryList.onmousedown = TM42_Window.onCategorySelected
    self.categoryList.target = self
    -- Clique na faixa colorida do grupo minimiza/expande; clique nas linhas seleciona.
    local baseRailMouseDown = self.categoryList.onMouseDown
    self.categoryList.onMouseDown = function(list, x, y)
        if TM42_Window.onRailBandClick(self, list, x, y) then
            return true
        end
        return baseRailMouseDown(list, x, y)
    end
    initChild(self.body, self.categoryList)

    -- Lista de cards.
    self.missionList = ISScrollingListBox:new(171, 0, 300, bodyHeight)
    self.missionList.itemheight = FONT_HGT_SMALL * 3 + 20
    self.missionList.font = UIFont.Small
    self.missionList.backgroundColor = { r = 0.035, g = 0.035, b = 0.04, a = 0.96 * getOpacity() }
    self.missionList.borderColor = COLORS.line
    self.missionList.drawBorder = true
    self.missionList.doDrawItem = function(list, y, item, alt)
        return self:drawMissionItem(list, y, item, alt)
    end
    self.missionList.onmousedown = TM42_Window.onMissionSelected
    self.missionList.target = self
    initChild(self.body, self.missionList)

    -- Cabecalho da trilha de profissao (progresso, XP e premio final) acima da lista de cards.
    self.trailHeader = ISPanel:new(171, 0, 300, 10)
    self.trailHeader:noBackground()
    self.trailHeader.prerender = function(panel) self:drawTrailHeader(panel) end
    initChild(self.body, self.trailHeader)
    self.trailHeader:setVisible(false)

    -- Detalhes + rodape.
    self.detailArea = ISPanel:new(471, 0, 300, bodyHeight)
    self.detailArea:noBackground()
    self.detailArea.prerender = detailAreaPrerender
    initChild(self.body, self.detailArea)

    self.detailPanel = TM42_DetailPanel:new(self, 0, 0, 300, bodyHeight - 46)
    initChild(self.detailArea, self.detailPanel)

    self.secondaryButton = addButton(self.detailArea, PAD, 0, 120, 30, upperText(getText("IGUI_TM42_Btn_Abandon")), self, TM42_Window.onSecondaryPressed, "danger")
    self.acceptButton = addButton(self.detailArea, PAD, 0, 160, 30, upperText(getText("IGUI_TM42_Btn_Accept")), self, TM42_Window.onAcceptPressed, "primary")
    self.secondaryButton:setVisible(false)

    self:applyLayout(true)
    self:refreshContent()
end

function TM42_Window:onGearPressed()
    if self.opacityPopup then
        self.opacityPopup:close()
        return
    end
    local popup = TM42_OpacityPopup:new(self, 0, 0)
    popup:initialise()
    popup:instantiate()
    self:addChild(popup)
    local x = self.gearButton:getX() + self.gearButton.width - popup.width
    local y = self.gearButton:getY() + self.gearButton.height + 4
    popup:setX(math.max(4, x))
    popup:setY(y)
    popup:bringToTop()
    self.opacityPopup = popup
end

function TM42_Window:update()
    ISCollapsableWindow.update(self)
    self:keepInsidePlayerScreen()

    -- Contagem de reinicio (dias/horas/minutos) e prazos da Global: redesenha a cada 30 s.
    local clockNow = nowMs()
    if not self.lastCountdownRefreshMs then
        self.lastCountdownRefreshMs = clockNow
    elseif clockNow - self.lastCountdownRefreshMs >= 30000 then
        self.lastCountdownRefreshMs = clockNow
        if self:getIsVisible() then
            -- Mantem a rolagem das listas (refreshContent reconstroi as linhas e zeraria a posicao).
            local catScroll = self.categoryList and self.categoryList.getYScroll and self.categoryList:getYScroll() or 0
            local misScroll = self.missionList and self.missionList.getYScroll and self.missionList:getYScroll() or 0
            local detailScroll = self.detailPanel and self.detailPanel.scrollOffset or 0
            self:refreshContent()
            if self.detailPanel then self.detailPanel.scrollOffset = math.min(detailScroll, self.detailPanel:getMaxScroll()) end
            if self.categoryList and self.categoryList.setYScroll then self.categoryList:setYScroll(catScroll) end
            if self.missionList and self.missionList.setYScroll then self.missionList:setYScroll(misScroll) end
        end
    end
    self:applyLayout(false)

    if self.searchBox then
        local text = self.searchBox:getInternalText() or ""
        if text ~= self.searchText then
            self.searchText = text
            local _, modData = getLocalMission()
            self:populateMissionList(modData or {}, self.selectedMissionId)
            self:updateAcceptButton()
        end
    end

    -- Global com itens: atualiza o botao "Entregar" quando o inventario muda.
    local globalEntry = self:getSelectedMissionEntry()
    if globalEntry and globalEntry.global and globalEntry.global.status == "active" and #(globalEntry.global.needs or {}) > 0 then
        local state = getGlobalDeliverState(globalEntry.global)
        if state.total ~= self.globalDeliverGive then
            self:updateAcceptButton()
        end
    end

    if self.pendingAcceptMissionID then
        local missionID = self.pendingAcceptMissionID
        self.pendingAcceptMissionID = nil
        TM42.AcceptMission(missionID)
        TM42_MiniTracker.open(true)
        self:refreshContent()
        return
    end
end

function TM42_Window:getSelectedMissionEntry()
    local entry = getSelectedListItem(self.missionList)
    if not entry or entry.empty or not entry.mission then
        return nil
    end

    return entry
end

local function getEntryTitle(entry)
    if entry and entry.storyHidden then
        return L("Story_Hidden_Title")
    end
    return TM42.getMissionTitle(entry.mission)
end

-- Missoes visiveis de todas as categorias habilitadas.
local function getAllVisibleMissions(player, modData)
    local missions = {}
    local seen = {}
    for _, category in ipairs(TM42.getEnabledCategories() or {}) do
        for _, mission in ipairs(TM42.getVisibleMissionsByType(category.id, player) or {}) do
            -- Capitulos de historia ainda nao liberados nao aparecem na lista geral.
            local hiddenStory = TM42.getStoryChapterState and TM42.getStoryChapterState(modData, mission, player) ~= "open"
            if mission and mission.id and not seen[mission.id] and not hiddenStory
                and TM42.getMissionDiscoveryState(modData, mission) == "open" then
                seen[mission.id] = true
                missions[#missions + 1] = mission
            end
        end
    end
    return missions
end

function TM42_Window:collectStats(modData)
    local stats = { active = 0, max = TM42.getMaxActiveMissions and TM42.getMaxActiveMissions() or 0, done = 0, ready = 0 }
    local player = getPlayer()
    if modData then
        local active = TM42.getActiveMissions(modData) or {}
        -- Os slots "x / 3" contam so missoes comuns/temporada; a trilha de profissao tem espaco proprio.
        local normalCount = TM42.getActiveSlotUsage and TM42.getActiveSlotUsage(modData)
        stats.active = normalCount or #active
        stats.done = countCompleted(modData)
        if player then
            for _, mission in ipairs(active) do
                if TM42.isMissionReady(player, mission, modData) then
                    stats.ready = stats.ready + 1
                end
            end
        end
    end
    self.stats = stats
end

function TM42_Window:populateCategoryList()
    clearList(self.categoryList)

    local player, modData = getLocalMission()
    local activeCount = modData and #(TM42.getActiveMissions(modData) or {}) or 0
    local preferred = self.selectedCategoryId or TM42_Window.currentCategoryId
    if not preferred then
        preferred = activeCount > 0 and CAT_ACTIVE or CAT_ALL
    end

    local allMissions = getAllVisibleMissions(player, modData)
    local doneCount = 0
    if modData then
        for _, mission in ipairs(allMissions) do
            if TM42.isMissionCompleted(modData, mission.id) then
                doneCount = doneCount + 1
            end
        end
    end

    -- Grupos da lista lateral: Missoes / Missoes da temporada / Missoes de profissoes.
    -- O titulo do grupo e desenhado acima da primeira linha dele (groupTitle).
    local BAND_GRAY = { r = 0.60, g = 0.60, b = 0.58 }
    local BAND_BLUE = { r = 0.36, g = 0.58, b = 0.82 }
    local BAND_TEAL = { r = 0.30, g = 0.74, b = 0.66 }
    local activeMissions = modData and (TM42.getActiveMissions(modData) or {}) or {}
    local trailLock = modData and TM42.getTrailLock and TM42.getTrailLock(modData) or nil
    local rows = {
        { id = CAT_ACTIVE, name = L("Tab_Active"), count = activeCount },
        { id = CAT_ALL, name = L("Tab_All"), count = #allMissions },
        { id = CAT_DONE, name = L("Tab_Done"), count = doneCount }
    }

    -- Grupo Global (missao cooperativa do servidor): logo abaixo das abas fixas (Em andamento, Todas, Concluidas), so quando existe.
    local globalViews = TM42.Global and TM42.Global.getViews() or {}
    if #globalViews > 0 then
        local sumOverall, activeNow, doneNow, lostNow = 0, 0, 0, 0
        local firstDetail, firstState, firstRemaining = "", "active", nil
        for index, globalView in ipairs(globalViews) do
            local kills, target = tonumber(globalView.kills) or 0, tonumber(globalView.target) or 0
            local globalNeeds = type(globalView.needs) == "table" and globalView.needs or {}
            local killOnly = target > 0 and #globalNeeds == 0
            local overall = TM42.Global.progressOf(target, kills, globalNeeds)
            sumOverall = sumOverall + overall
            local state, detail = "active", ""
            if globalView.status == "completed" then
                state, detail = "done", L("Global_StatusCompleted")
                doneNow = doneNow + 1
            elseif globalView.status == "expired" then
                state, detail = "locked", L("Global_StatusExpired")
                lostNow = lostNow + 1
            else
                activeNow = activeNow + 1
                detail = killOnly and (TM42.Global.formatCompact(kills) .. "/" .. TM42.Global.formatCompact(target)) or (math.floor(overall * 100) .. "%")
                local remaining = TM42.Global.remainingSeconds(globalView)
                if remaining then
                    detail = detail .. " | " .. TM42.Global.formatDuration(remaining)
                end
            end
            if index == 1 then
                firstState, firstDetail = state, detail
            end
        end
        local count = #globalViews
        local averaged = sumOverall / count
        local rowName, rowState, rowDetail
        if count == 1 then
            rowName = TM42.Global.buildMission(globalViews[1]).title
            rowState, rowDetail = firstState, firstDetail
        else
            rowName = L("Global_Many", tostring(count))
            if activeNow > 0 then
                rowState, rowDetail = "active", L("Global_ManyDetail", tostring(activeNow))
            elseif doneNow > 0 then
                rowState, rowDetail = "done", L("Global_StatusCompleted")
            else
                rowState, rowDetail = "locked", L("Global_StatusExpired")
            end
        end
        rows[#rows + 1] = {
            id = CAT_GLOBAL,
            name = rowName,
            countText = math.floor(averaged * 100) .. "%",
            trail = { done = math.floor(averaged * 1000), total = 1000, state = rowState, detail = rowDetail },
            group = "global",
            band = { id = "global", label = L("Band_Global"), sub = L("Group_GlobalSub"), color = COLOR_GLOBAL, gap = true }
        }
    end

    local season, weekly, professions, discovered = {}, {}, {}, {}
    for _, sequence in ipairs(TM42.getSequences(player, modData or {})) do
        local row = {
            id = "seq:" .. sequence.id,
            name = sequence.name,
            count = sequence.count
        }
        if TM42.isDiscoverySequence(sequence.id) then
            discovered[#discovered + 1] = row
        elseif TM42.isProfessionSequence and TM42.isProfessionSequence(sequence.id) then
            -- Trilha de profissao mostra o progresso (feitas/total).
            local done = 0
            if modData then
                for _, mission in ipairs(TM42.getMissionsBySequence(sequence.id, player) or {}) do
                    if TM42.isMissionCompleted(modData, mission.id) then
                        done = done + 1
                    end
                end
            end
            row.countText = done .. "/" .. sequence.count
            -- Cartao da trilha: progresso, estado (andamento/bloqueada/livre/concluida) e linha de apoio.
            local trail = { done = done, total = sequence.count }
            local activeTitle = nil
            for _, active in ipairs(activeMissions) do
                if active.sequenceID == sequence.id then
                    activeTitle = TM42.getMissionTitle(active)
                    break
                end
            end
            if sequence.count > 0 and done >= sequence.count then
                trail.state, trail.detail = "done", L("Trail_Done")
            elseif activeTitle then
                trail.state, trail.detail = "active", L("Trail_Active", activeTitle)
            elseif trailLock == sequence.id then
                trail.state, trail.detail = "active", L("Trail_Next")
            elseif trailLock then
                trail.state, trail.detail = "locked", L("Trail_Locked", TM42.getSequenceDisplayName(trailLock))
            elseif done > 0 then
                trail.state, trail.detail = "idle", L("Trail_Paused")
            else
                trail.state, trail.detail = "idle", L("Trail_Idle")
            end
            if done > 0 and TM42.getSecondsUntilReset and modData then
                local resetSeconds = TM42.getSecondsUntilReset(modData)
                if resetSeconds and resetSeconds > 0 then
                    trail.detail = (trail.detail or "") .. " | " .. TM42.formatResetCountdown(resetSeconds)
                end
            end
            row.trail = trail
            professions[#professions + 1] = row
        else
            -- Historia: mostra o progresso (capitulos concluidos/total) no contador da linha.
            if TM42.isStorySequence and TM42.isStorySequence(sequence.id) then
                local doneChapters = 0
                if modData then
                    for _, mission in ipairs(TM42.getMissionsBySequence(sequence.id, player) or {}) do
                        if TM42.isMissionCompleted(modData, mission.id) then
                            doneChapters = doneChapters + 1
                        end
                    end
                end
                -- Cartao da historia: nome inteiro, barra de progresso e "Capitulo X de Y" (o proximo nunca aparece).
                row.countText = ""
                local story = { done = doneChapters, total = sequence.count }
                if sequence.count > 0 and doneChapters >= sequence.count then
                    story.state, story.detail = "done", L("Trail_Done")
                elseif doneChapters > 0 then
                    story.state, story.detail = "active", L("Story_Chapter", doneChapters + 1, sequence.count)
                else
                    story.state, story.detail = "idle", L("Trail_Idle")
                end
                row.trail = story
            end
            if TM42.isWeeklySequence and TM42.isWeeklySequence(sequence.id) then
                -- Semanais: cartao com progresso da semana e quando reinicia.
                local doneWeekly = 0
                if modData then
                    for _, mission in ipairs(TM42.getMissionsBySequence(sequence.id, player) or {}) do
                        if TM42.isMissionCompleted(modData, mission.id) then
                            doneWeekly = doneWeekly + 1
                        end
                    end
                end
                row.countText = ""
                local week = { done = doneWeekly, total = sequence.count }
                local seconds = TM42.getSecondsUntilReset and modData and TM42.getSecondsUntilReset(modData) or nil
                local countdown = seconds and TM42.formatResetCountdown(seconds) or nil
                local resetText = seconds and ((seconds <= 0) and L("Weekly_ResetToday") or L("Weekly_ResetIn", countdown)) or L("Weekly_NoReset")
                if sequence.count > 0 and doneWeekly >= sequence.count then
                    week.state = "done"
                    week.detail = L("Trail_Done") .. " | " .. (countdown or "")
                elseif doneWeekly > 0 then
                    week.state = "active"
                    week.detail = doneWeekly .. "/" .. sequence.count .. " | " .. (countdown or L("Weekly_NoReset"))
                else
                    week.state = "idle"
                    week.detail = resetText
                end
                row.trail = week
                weekly[#weekly + 1] = row
            else
                season[#season + 1] = row
            end
        end
    end
    if #weekly > 0 then
        weekly[1].band = { id = "weekly", label = L("Band_Weekly"), sub = L("Group_WeeklySub", TM42.getMissionResetDays and TM42.getMissionResetDays() or 7), color = BAND_TEAL, gap = true }
        for _, row in ipairs(weekly) do rows[#rows + 1] = row end
    end
    if #season > 0 then
        season[1].band = { id = "season", label = L("Band_Season"), sub = L("Group_SeasonSub", TM42.getMaxActiveMissions and TM42.getMaxActiveMissions() or 3), color = BAND_BLUE, gap = true }
        for _, row in ipairs(season) do rows[#rows + 1] = row end
    end
    if #professions > 0 then
        local professionActive = 0
        for _, row in ipairs(professions) do
            if row.trail and row.trail.state == "active" then professionActive = professionActive + 1 end
        end
        professions[1].band = { id = "professions", label = L("Band_Professions"), sub = L("Group_ProfessionsSub"), color = COLORS.accent, gap = true }
        for _, row in ipairs(professions) do rows[#rows + 1] = row end
    end

    if #discovered > 0 then
        discovered[1].band = { id = "discovery", label = L("Summary_Discovered"), color = BAND_TEAL, gap = true }
        for _, row in ipairs(discovered) do rows[#rows + 1] = row end
    end
    if self.stats then self.stats.discovered = #discovered end

    -- Cada linha pertence ao grupo da ultima faixa (band) vista. Grupo minimizado: so a faixa
    -- aparece (a primeira linha vira "linha oculta", de altura zero, que carrega a faixa).
    local collapsed = TM42_Window.getCollapsed()
    local currentGroup = nil
    for _, row in ipairs(rows) do
        if row.band and row.band.id then currentGroup = row.band.id end
        row.group = currentGroup
    end

    local selectedIndex = -1
    local preferredHidden = false
    for _, row in ipairs(rows) do
        local isHidden = row.group ~= nil and collapsed[row.group] == true
        if isHidden then
            if row.id == preferred then preferredHidden = true end
            if row.band then
                row.hiddenRow = true
                self.categoryList:addItem(row.name, row)
            end
        else
            row.hiddenRow = nil
            self.categoryList:addItem(row.name, row)
            if row.id == preferred then
                selectedIndex = #self.categoryList.items
            end
        end
    end

    if selectedIndex == -1 and preferredHidden then
        -- A categoria aberta esta num grupo minimizado: continua mostrando o conteudo dela.
        self.categoryList.selected = -1
        self.selectedCategoryId = preferred
        TM42_Window.currentCategoryId = preferred
        return
    end

    if selectedIndex == -1 then
        local fallbackId = activeCount > 0 and CAT_ACTIVE or CAT_ALL
        for index, row in ipairs(rows) do
            if row.id == fallbackId then
                selectedIndex = index
                break
            end
        end
        if selectedIndex == -1 then
            selectedIndex = 1
        end
    end

    self.categoryList.selected = selectedIndex
    local selected = getSelectedListItem(self.categoryList)
    self.selectedCategoryId = selected and selected.id or nil
    TM42_Window.currentCategoryId = self.selectedCategoryId
end

function TM42_Window:getMissionsForCategory(categoryId, modData, player)
    if categoryId == CAT_ACTIVE then
        return TM42.getActiveMissions(modData) or {}
    end

    if categoryId == CAT_ALL then
        return getAllVisibleMissions(player, modData)
    end

    if categoryId == CAT_DONE then
        local missions = {}
        for _, mission in ipairs(getAllVisibleMissions(player, modData)) do
            if TM42.isMissionCompleted(modData, mission.id) then
                missions[#missions + 1] = mission
            end
        end
        return missions
    end

    if categoryId == CAT_GLOBAL then
        local missions = {}
        for _, view in ipairs(TM42.Global and TM42.Global.getViews() or {}) do
            missions[#missions + 1] = TM42.Global.buildMission(view)
        end
        return missions
    end

    if type(categoryId) == "string" and string.sub(categoryId, 1, 4) == "seq:" then
        return TM42.getMissionsBySequence(string.sub(categoryId, 5), player) or {}
    end

    return TM42.getVisibleMissionsByType(categoryId, player) or {}
end

local function matchesSearch(mission, query)
    if query == "" then
        return true
    end
    if string.find(lowerText(TM42.getMissionTitle(mission)), query, 1, true) then
        return true
    end
    if string.find(lowerText(TM42.getMissionDescription(mission)), query, 1, true) then
        return true
    end
    return string.find(lowerText(TM42.getMissionTargetText(mission)), query, 1, true) ~= nil
end

function TM42_Window:populateMissionList(modData, preferredMissionID)
    clearList(self.missionList)

    local player = getPlayer()
    local categoryId = self.selectedCategoryId
    self:updateTrailHeader(modData, player)
    local query = lowerText(self.searchText or ""):gsub("^%s+", ""):gsub("%s+$", "")

    local entries = {}
    if categoryId == CAT_GLOBAL then
        -- Missoes Global: um cartao por missao, fora da busca e dos slots.
        for index, view in ipairs(TM42.Global and TM42.Global.getViews() or {}) do
            entries[#entries + 1] = { mission = TM42.Global.buildMission(view), global = view, order = index }
        end
    elseif categoryId then
        for index, mission in ipairs(self:getMissionsForCategory(categoryId, modData, player)) do
            local storyState = TM42.getStoryChapterState and TM42.getStoryChapterState(modData, mission, player) or "open"
            local discovery = TM42.getMissionDiscoveryState(modData, mission)
            local placeholder = discovery == "unknown" and categoryId == "seq:" .. mission.sequenceID
            if placeholder or (discovery == "open" and storyState == "next") then
                if query == "" then
                    entries[#entries + 1] = {
                        mission = mission, order = index, storyHidden = true, locked = true, undiscovered = placeholder
                    }
                end
            elseif discovery == "open" and storyState == "open" and matchesSearch(mission, query) then
                local entry = buildMissionEntry(mission, modData, player)
                entry.order = index
                entries[#entries + 1] = entry
            end
        end
    end

    local keepOrder = type(categoryId) == "string" and string.sub(categoryId, 1, 4) == "seq:"
    table.sort(entries, function(a, b)
        if keepOrder then
            return a.order < b.order
        end
        local rankA, rankB = getEntryRank(a), getEntryRank(b)
        if rankA ~= rankB then
            return rankA < rankB
        end
        return a.order < b.order
    end)

    if #entries == 0 then
        local message = L("NoResults")
        if categoryId == CAT_ACTIVE and query == "" then
            message = L("NoActive")
        elseif query == "" then
            message = getText("IGUI_TM42_NoMissions")
        end
        self.missionList:addItem(message, { empty = true, message = message })
        self.missionList.selected = -1
        self.selectedMissionId = nil
        return
    end

    local selectedIndex = -1
    for index, entry in ipairs(entries) do
        self.missionList:addItem(getEntryTitle(entry), entry)
        if entry.mission.id == preferredMissionID then
            selectedIndex = index
        end
    end

    if selectedIndex == -1 then
        selectedIndex = 1
    end

    self.missionList.selected = selectedIndex
    if self.missionList.ensureVisible then
        self.missionList:ensureVisible(selectedIndex)
    end
    local selected = self:getSelectedMissionEntry()
    self.selectedMissionId = selected and selected.mission and selected.mission.id or nil
    if self.detailPanel then
        self.detailPanel:resetScroll()
    end
end

function TM42_Window:updateAcceptButton()
    if not self.acceptButton or not self.detailArea then
        return
    end

    local areaWidth = self.detailArea.width
    local buttonHeight = 30
    local buttonY = self.detailArea.height - PAD - buttonHeight
    local fullWidth = areaWidth - PAD * 2
    local secondaryWidth = math.max(110, math.floor(fullWidth * 0.36))

    self.acceptButton:setY(buttonY)
    self.acceptButton:setHeight(buttonHeight)
    self.acceptButton:setX(PAD)
    self.acceptButton:setWidth(fullWidth)

    self.secondaryButton:setVisible(false)
    self.secondaryButton:setEnable(false)
    self.secondaryButton:setY(buttonY)
    self.secondaryButton:setHeight(buttonHeight)

    local entry = self:getSelectedMissionEntry()
    if not entry then
        self.acceptButton.title = upperText(getText("IGUI_TM42_Btn_Accept"))
        self.acceptButton:setEnable(false)
        styleButton(self.acceptButton, "subtle")
        return
    end

    if entry.global then
        local view = entry.global
        local mine = view.mine or {}
        local title, enable, variant = L("Global_Btn_Running"), false, "subtle"
        if view.status == "active" and type(view.needs) == "table" and #view.needs > 0 then
            local state = getGlobalDeliverState(view)
            self.globalDeliverGive = state.total
            if state.total > 0 then
                title, enable, variant = L("Global_Btn_Deliver", TM42.formatCoins(state.total)), true, "primary"
            else
                title = L("Global_Btn_NothingToDeliver")
            end
        elseif view.status == "completed" then
            if mine.joined and not mine.claimed then
                title, enable, variant = L("Global_Btn_Claim"), true, "success"
            elseif mine.claimed then
                title = L("Global_Btn_Received")
            else
                title = L("Global_Btn_Closed")
            end
        elseif view.status == "expired" then
            title = L("Global_Btn_Closed")
        end
        self.acceptButton.title = upperText(title)
        self.acceptButton:setEnable(enable)
        styleButton(self.acceptButton, variant)
        return
    end

    if entry.active then
        local player, modData = getLocalMission()
        local ready = player and modData and TM42.isMissionReady(player, entry.mission, modData)

        self.secondaryButton:setX(PAD)
        self.secondaryButton:setWidth(secondaryWidth)
        self.secondaryButton.title = upperText(getText("IGUI_TM42_Btn_Abandon"))
        self.secondaryButton:setVisible(true)
        self.secondaryButton:setEnable(true)
        styleButton(self.secondaryButton, "danger")

        self.acceptButton:setX(PAD + secondaryWidth + PAD)
        self.acceptButton:setWidth(fullWidth - secondaryWidth - PAD)
        self.acceptButton.title = upperText(getText(ready and "IGUI_TM42_Btn_Claim" or "IGUI_TM42_Btn_Running"))
        self.acceptButton:setEnable(ready == true)
        styleButton(self.acceptButton, ready and "success" or "subtle")
        return
    end

    if entry.done then
        self.acceptButton.title = upperText(getText("IGUI_TM42_Done"))
        self.acceptButton:setEnable(false)
        styleButton(self.acceptButton, "subtle")
        return
    end

    if entry.cooldown then
        self.acceptButton.title = upperText(getText("IGUI_TM42_Status_Cooldown"))
        self.acceptButton:setEnable(false)
        styleButton(self.acceptButton, "subtle")
        return
    end

    if entry.locked then
        self.acceptButton.title = upperText(getText("IGUI_TM42_Status_Locked"))
        self.acceptButton:setEnable(false)
        styleButton(self.acceptButton, "subtle")
        return
    end

    local _, modData = getLocalMission()
    self.acceptButton.title = upperText(getText("IGUI_TM42_Btn_Accept"))
    local canAccept = modData and TM42.canAcceptMission(modData, entry.mission) or false
    if not canAccept and modData then
        local reason = TM42.getMissionAcceptBlockReason and TM42.getMissionAcceptBlockReason(modData, entry.mission) or nil
        if reason == "trail_slot" or reason == "trail_locked" then
            self.acceptButton.title = upperText(L(reason == "trail_slot" and "Status_TrailBusy" or "Status_TrailLocked"))
        elseif not TM42.hasMissionOpenSlot(modData, entry.mission) then
            self.acceptButton.title = upperText(getText("IGUI_TM42_Status_NoSlot"))
        end
    end
    self.acceptButton:setEnable(self.pendingAcceptMissionID == nil and canAccept)
    styleButton(self.acceptButton, canAccept and "primary" or "subtle")
end

function TM42_Window:refreshContent()
    if not self.body or not self.categoryList or not self.missionList then
        return
    end

    if not ensureMissionSystemReady(false) then
        clearList(self.categoryList)
        clearList(self.missionList)
        self:updateAcceptButton()
        return
    end

    self.title = getText("IGUI_TM42_Title")

    local player, modData = getLocalMission()
    if not player then
        return
    end

    self:collectStats(modData)
    self:populateCategoryList()
    self:populateMissionList(modData or {}, self.selectedMissionId)
    self:updateAcceptButton()
end

-- Cores dos estados do cartao de trilha.
local function getTrailStateColor(state)
    if state == "active" then return COLORS.accent end
    if state == "done" then return COLORS.success end
    if state == "locked" then return COLORS.danger end
    return COLORS.textDim
end

-- Item do trilho lateral (aba). Cada grupo comeca com uma faixa colorida (band);
-- as trilhas de profissao sao cartoes com barra de progresso (trail).
function TM42_Window:drawRailItem(list, y, item, alt)
    local data = item.item
    -- Reserva a faixa da barra de rolagem: nada (contagem, cartao, faixa) encosta nela.
    local width = list:getWidth() - 18
    local rowHeight = getRailRowHeight()
    if data and data.trail then
        rowHeight = FONT_HGT_SMALL * 2 + 22
    end
    if data and data.hiddenRow then
        rowHeight = 0
    end
    local band = data and data.band or nil
    local bandHeight = band and (FONT_HGT_SMALL * 2 + 12) or 0
    local bandGap = (band and band.gap) and 6 or 0
    local gap = bandHeight + bandGap
    item.height = rowHeight + gap

    if not data then
        return y + item.height
    end

    if band then
        local bandY = y + bandGap
        local c = band.color
        list:drawRect(1, bandY, width - 2, bandHeight, 0.98 * getOpacity(), c.r * 0.14, c.g * 0.14, c.b * 0.14)
        list:drawRect(1, bandY, width - 2, 2, 1, c.r, c.g, c.b)
        list:drawText(fitTextToWidth(UIFont.Small, string.upper(band.label), width - 40), 11, bandY + 5, c.r, c.g, c.b, 1, UIFont.Small)
        -- Seta: para baixo = aberto, para a direita = minimizado.
        local ax, ay = width - 18, bandY + math.floor(bandHeight / 2)
        if data.hiddenRow then
            for i = 0, 3 do
                list:drawRect(ax + i, ay - 4 + i, 1, 9 - i * 2, 1, c.r, c.g, c.b)
            end
        else
            for i = 0, 3 do
                list:drawRect(ax - 4 + i, ay - 2 + i, 9 - i * 2, 1, 1, c.r, c.g, c.b)
            end
        end
        list:drawText(fitTextToWidth(UIFont.Small, band.sub or "", width - 40), 11, bandY + 5 + FONT_HGT_SMALL, COLORS.textDim.r, COLORS.textDim.g, COLORS.textDim.b, 1, UIFont.Small)
    end

    if data.hiddenRow then
        return y + item.height
    end

    local top = y + gap
    local selected = list.selected == item.index
    local hover = (list.mouseoverselected == item.index) and not list:isMouseOverScrollBar()
    local color = getMissionColor(data.id)

    if selected then
        list:drawRect(1, top, width - 2, rowHeight, 0.98 * getOpacity(), COLORS.itemFillSelected.r, COLORS.itemFillSelected.g, COLORS.itemFillSelected.b)
        list:drawRect(1, top, 3, rowHeight, 1, COLORS.accent.r, COLORS.accent.g, COLORS.accent.b)
    elseif hover then
        list:drawRect(1, top, width - 2, rowHeight, 0.9 * getOpacity(), COLORS.itemFillHover.r, COLORS.itemFillHover.g, COLORS.itemFillHover.b)
    end

    local textColor = selected and COLORS.textMain or COLORS.textMuted

    -- Cartao de trilha de profissao.
    if data.trail then
        local trail = data.trail
        local stateColor = getTrailStateColor(trail.state)
        local dim = (trail.state == "locked") or (trail.state == "idle")
        if not selected then
            list:drawRect(8, top + 2, width - 16, rowHeight - 4, 0.9 * getOpacity(), 0.075, 0.075, 0.082)
            list:drawRectBorder(8, top + 2, width - 16, rowHeight - 4, 1, 0.17, 0.17, 0.185)
        end
        list:drawRect(8, top + 2, 3, rowHeight - 4, 1, stateColor.r, stateColor.g, stateColor.b)
        local countText = data.countText or ""
        local countWidth = measureTextWidth(UIFont.Small, countText)
        local nameColor = dim and COLORS.textDim or textColor
        list:drawText(fitTextToWidth(UIFont.Small, data.name, width - 28 - (countWidth > 0 and (countWidth + 8) or 0)), 18, top + 6, nameColor.r, nameColor.g, nameColor.b, 1, UIFont.Small)
        list:drawTextRight(countText, width - 14, top + 6, COLORS.textMain.r, COLORS.textMain.g, COLORS.textMain.b, 1, UIFont.Small)
        local barY = top + 6 + FONT_HGT_SMALL + 3
        local barW = width - 36
        list:drawRect(18, barY, barW, 5, 1, COLORS.barBack.r, COLORS.barBack.g, COLORS.barBack.b)
        local fraction = trail.total > 0 and math.min(1, trail.done / trail.total) or 0
        if fraction > 0 then
            local fill = dim and COLORS.disabled or stateColor
            list:drawRect(18, barY, math.max(2, math.floor(barW * fraction)), 5, 1, fill.r, fill.g, fill.b)
        end
        list:drawText(fitTextToWidth(UIFont.Small, trail.detail or "", barW), 18, barY + 8, stateColor.r, stateColor.g, stateColor.b, 1, UIFont.Small)
        return y + item.height
    end

    local swatch = 8
    list:drawRect(13, top + math.floor((rowHeight - swatch) / 2), swatch, swatch, 1, color.r, color.g, color.b)

    local countText = data.countText or tostring(data.count or 0)
    local countWidth = measureTextWidth(UIFont.Small, countText) + 12
    local countX = width - countWidth - 10
    local countY = top + math.floor((rowHeight - FONT_HGT_SMALL - 2) / 2)
    list:drawRect(countX, countY, countWidth, FONT_HGT_SMALL + 2, 0.9, 0.105, 0.105, 0.115)
    list:drawRectBorder(countX, countY, countWidth, FONT_HGT_SMALL + 2, 1, 0.17, 0.17, 0.185)
    list:drawTextCentre(countText, countX + math.floor(countWidth / 2), countY + 1, COLORS.textDim.r, COLORS.textDim.g, COLORS.textDim.b, 1, UIFont.Small)

    local textX = 13 + swatch + 9
    local name = fitTextToWidth(UIFont.Small, data.name, countX - textX - 6)
    list:drawText(name, textX, top + math.floor((rowHeight - FONT_HGT_SMALL) / 2), textColor.r, textColor.g, textColor.b, 1, UIFont.Small)

    return y + item.height
end

-- Calcula a altura do card conforme o titulo quebra em ate 2 linhas.
local function measureMissionCard(entry, width)
    local cardW = width - 12 - 20 -- folga da barra de rolagem
    local status = getStatusInfo(entry)
    local titleWidth = cardW - 22 - chipWidth(status) - 8
    local titleLines = wrapText(UIFont.Small, getEntryTitle(entry), titleWidth, 2)
    local height = 9 + #titleLines * FONT_HGT_SMALL + 4 + FONT_HGT_SMALL + 9
    if entry.active or entry.global then
        height = height + math.max(FONT_HGT_SMALL, 6) + 4
    end
    return height + 6, titleLines, titleWidth
end

function TM42_Window:drawMissionItem(list, y, item, alt)
    local entry = item.item
    local width = list:getWidth()

    if not entry then
        item.height = list.itemheight
        return y + item.height
    end

    if entry.empty then
        local lines = wrapText(UIFont.Small, entry.message or "", width - 36, nil)
        item.height = #lines * (FONT_HGT_SMALL + 2) + 30
        list:drawRect(6, y + 6, width - 12, item.height - 12, 0.9 * getOpacity(), COLORS.itemFill.r, COLORS.itemFill.g, COLORS.itemFill.b)
        list:drawRectBorder(6, y + 6, width - 12, item.height - 12, 1, COLORS.itemBorder.r, COLORS.itemBorder.g, COLORS.itemBorder.b)
        drawLines(list, UIFont.Small, lines, 18, y + 15, COLORS.textDim, FONT_HGT_SMALL + 2)
        return y + item.height
    end

    local mission = entry.mission
    if not mission then
        item.height = list.itemheight
        return y + item.height
    end

    local height, titleLines = measureMissionCard(entry, width)
    item.height = height

    local cardX = 6
    local cardY = y + 4
    local cardW = width - 12 - 20 -- folga da barra de rolagem
    local cardH = height - 6
    local selected = list.selected == item.index
    local hover = (list.mouseoverselected == item.index) and not list:isMouseOverScrollBar()
    local accent = entry.storyHidden and COLORS.textDim or getMissionColor(mission)
    local faded = (entry.locked or entry.done or entry.cooldown) and 0.55 or 1

    local fill = selected and COLORS.itemFillSelected or (hover and COLORS.itemFillHover or COLORS.itemFill)
    local border = selected and COLORS.itemBorderSelected or COLORS.itemBorder
    list:drawRect(cardX, cardY, cardW, cardH, fill.a, fill.r, fill.g, fill.b)
    list:drawRectBorder(cardX, cardY, cardW, cardH, 1, border.r, border.g, border.b)
    list:drawRect(cardX, cardY, 3, cardH, faded, accent.r, accent.g, accent.b)

    local textX = cardX + 13
    local statusText, statusColor = getStatusInfo(entry)
    local statusWidth = chipWidth(statusText)
    drawChip(list, statusText, cardX + cardW - statusWidth - 8, cardY + 7, statusColor, UIFont.Small, faded)

    local lineY = cardY + 9
    lineY = drawLines(list, UIFont.Small, titleLines, textX, lineY, COLORS.textMain, FONT_HGT_SMALL, faded)
    lineY = lineY + 4

    local globalKillOnly = entry.global and (tonumber(entry.global.target) or 0) > 0 and #(entry.global.needs or {}) == 0
    local subtitle = entry.global and (globalKillOnly and L("Global_Objective", TM42.formatCoins(entry.global.target)) or L("Global_ObjectiveMixed")) or TM42.getMissionTargetText(mission)
    local subtitleColor = COLORS.textMuted
    if entry.storyHidden then
        subtitle = entry.undiscovered and "" or L("Story_Hidden_Sub")
    elseif entry.locked then
        local prerequisiteTitle = getPrerequisiteTitle(mission)
        if entry.blockingTier then
            subtitle = L("Requires_Tier", entry.blockingTier)
        elseif prerequisiteTitle then
            subtitle = L("Requires", prerequisiteTitle)
        end
    elseif entry.ready then
        subtitle = L("ReadyShort")
        subtitleColor = COLORS.successText
    end
    list:drawText(fitTextToWidth(UIFont.Small, subtitle, cardW - 26), textX, lineY, subtitleColor.r, subtitleColor.g, subtitleColor.b, faded, UIFont.Small)
    lineY = lineY + FONT_HGT_SMALL + 5

    if entry.global then
        local view = entry.global
        local kills, target = tonumber(view.kills) or 0, tonumber(view.target) or 0
        local ratio = TM42.Global.progressOf(target, kills, view.needs)
        local countText = globalKillOnly and (TM42.Global.formatCompact(kills) .. "/" .. TM42.Global.formatCompact(target)) or (math.floor(ratio * 100) .. "%")
        local countWidth = measureTextWidth(UIFont.Small, countText)
        local barWidth = cardW - 26 - countWidth - 10
        local barY = lineY + math.floor((FONT_HGT_SMALL - 5) / 2)
        drawProgressBar(list, textX, barY, barWidth, 5, ratio, view.status == "completed" and COLORS.success or COLOR_GLOBAL)
        list:drawTextRight(countText, cardX + cardW - 12, lineY, COLORS.textMuted.r, COLORS.textMuted.g, COLORS.textMuted.b, 1, UIFont.Small)
    elseif entry.active then
        local player, modData = getLocalMission()
        if player and modData then
            local progress = getLiveProgress(entry, player, modData)
            local countText = progress.text
            local countWidth = measureTextWidth(UIFont.Small, countText)
            local barWidth = cardW - 26 - countWidth - 10
            local barY = lineY + math.floor((FONT_HGT_SMALL - 5) / 2)
            drawProgressBar(list, textX, barY, barWidth, 5, progress.ratio, progress.ready and COLORS.success or COLORS.barFill)
            list:drawTextRight(countText, cardX + cardW - 12, lineY, COLORS.textMuted.r, COLORS.textMuted.g, COLORS.textMuted.b, 1, UIFont.Small)
        end
    end

    return y + item.height
end

-- Grupos minimizados da lista lateral (lembrados entre aberturas e sessoes).
local COLLAPSE_FILE = "TheMission_rail.txt"

function TM42_Window.getCollapsed()
    if not TM42_Window.collapsedGroups then
        local groups = {}
        pcall(function()
            local reader = getFileReader(COLLAPSE_FILE, false)
            if not reader then return end
            local line = reader:readLine()
            reader:close()
            for id in string.gmatch(line or "", "[%w_]+") do
                groups[id] = true
            end
        end)
        TM42_Window.collapsedGroups = groups
    end
    return TM42_Window.collapsedGroups
end

function TM42_Window.saveCollapsed()
    local names = {}
    for id, value in pairs(TM42_Window.getCollapsed()) do
        if value == true then names[#names + 1] = id end
    end
    table.sort(names)
    pcall(function()
        local writer = getFileWriter(COLLAPSE_FILE, true, false)
        if writer then
            writer:write(table.concat(names, ","))
            writer:close()
        end
    end)
end

-- Devolve true quando o clique foi na faixa de um grupo (e ja tratou).
function TM42_Window.onRailBandClick(window, list, x, y)
    if not list.items or #list.items == 0 then
        return false
    end
    local row = list:rowAt(x, y)
    local item = row and row > 0 and list.items[row] or nil
    local data = item and item.item or nil
    if not data or not data.band or not data.band.id then
        return false
    end

    local top = 0
    for index = 1, row - 1 do
        top = top + (list.items[index].height or list.itemheight)
    end
    local bandGap = data.band.gap and 6 or 0
    local bandHeight = FONT_HGT_SMALL * 2 + 12
    local localY = y - top
    if localY > bandGap + bandHeight then
        return false
    end

    local collapsed = TM42_Window.getCollapsed()
    local id = data.band.id
    if collapsed[id] then
        collapsed[id] = nil
    else
        collapsed[id] = true
    end
    TM42_Window.saveCollapsed()

    local scroll = list.getYScroll and list:getYScroll() or 0
    window:populateCategoryList()
    if list.setYScroll then
        list:setYScroll(scroll)
    end
    return true
end

function TM42_Window.onCategorySelected(target, item)
    if not target or not item or not item.id then
        return
    end

    target.selectedCategoryId = item.id
    target.selectedMissionId = nil
    TM42_Window.currentCategoryId = item.id

    local _, modData = getLocalMission()
    target:populateMissionList(modData or {}, nil)
    target:updateAcceptButton()
end

function TM42_Window.onMissionSelected(target, item)
    if not target then
        return
    end

    if item and item.empty then
        target.missionList.selected = -1
    end

    target.selectedMissionId = item and item.mission and item.mission.id or nil
    if target.detailPanel then
        target.detailPanel:resetScroll()
    end
    target:updateAcceptButton()
end

function TM42_Window.onSendPressed(target, button)
    TM42.toggleTransferUI()
end

function TM42_Window.onShopPressed(target, button)
    TM42.toggleShopUI()
end

function TM42_Window.onAcceptPressed(target, button)
    if not target or target.pendingAcceptMissionID then
        return
    end

    local entry = target:getSelectedMissionEntry()
    if entry and entry.global then
        local mine = entry.global.mine or {}
        if entry.global.status == "active" and type(entry.global.needs) == "table" and #entry.global.needs > 0 then
            if getGlobalDeliverState(entry.global).total > 0 and TM42.globalDeliver then
                TM42.globalDeliver(nil, entry.global.serial)
                TM42_UIState.globalDeliver = nil
            end
            return
        end
        if entry.global.status == "completed" and mine.joined and not mine.claimed and TM42.globalClaim then
            TM42.globalClaim(entry.global.serial)
        end
        return
    end
    if not entry or not entry.mission or entry.done then
        return
    end

    if entry.active then
        local player, modData = getLocalMission()
        if player and modData and TM42.isMissionReady(player, entry.mission, modData) then
            local mission = entry.mission
            local pending = modData[TM42.Keys.pendingRewardClaims]
            local hasPending = type(pending) == "table" and pending[mission.id] == true
            if not hasPending and #TM42.getRewardPlan(mission).choices >= 2 then
                TM42_RewardChoice.open(mission)
            else
                TM42.ClaimReward(mission.id)
            end
        end
        target:refreshContent()
        return
    end

    target.pendingAcceptMissionID = entry.mission.id
    target:updateAcceptButton()
end

function TM42_Window.onSecondaryPressed(target, button)
    if not target then
        return
    end

    local entry = target:getSelectedMissionEntry()
    if entry and entry.active and entry.mission then
        TM42.AbandonMission(entry.mission.id)
        target:refreshContent()
    end
end

function TM42_Window:selectMission(missionID, categoryId)
    self.selectedCategoryId = categoryId or CAT_ACTIVE
    self.selectedMissionId = missionID
    TM42_Window.currentCategoryId = self.selectedCategoryId
    if self.searchBox then
        self.searchBox:setText("")
        self.searchText = ""
    end
    self:refreshContent()
end

function TM42_Window:onGainJoypadFocus(data)
    TM42_Joypad.gain(self, data)
    self:focusMissionPane(self.tm42Pane or 2, data)
    self.acceptButton:setJoypadButton(Joypad.Texture.AButton)
    self.secondaryButton:setJoypadButton(Joypad.Texture.XButton)
end

function TM42_Window:onLoseJoypadFocus(data)
    self.categoryList:setJoypadFocused(false, data)
    self.missionList:setJoypadFocused(false, data)
    self.acceptButton:clearJoypadButton()
    self.secondaryButton:clearJoypadButton()
    TM42_Joypad.lose(self, data)
end

function TM42_Window:focusMissionPane(pane, data)
    self.tm42Pane = pane
    self.categoryList.stealJoypadFocusFromParent = false
    self.missionList.stealJoypadFocusFromParent = false
    self.categoryList:setJoypadFocused(pane == 1, data)
    self.missionList:setJoypadFocused(pane == 2, data)
end

function TM42_Window:onJoypadDirLeft(data) self:focusMissionPane(1, data) end
function TM42_Window:onJoypadDirRight(data) self:focusMissionPane(2, data) end
function TM42_Window:onJoypadDirUp(data)
    TM42_Joypad.selectList(self.tm42Pane == 1 and self.categoryList or self.missionList, -1)
end
function TM42_Window:onJoypadDirDown(data)
    TM42_Joypad.selectList(self.tm42Pane == 1 and self.categoryList or self.missionList, 1)
end
function TM42_Window:onJoypadDown(button, data)
    if not TM42_Joypad.isPrimary(data) then return end
    if button == Joypad.BButton then self:close()
    elseif button == Joypad.AButton then
        if self.tm42Pane == 1 then self:focusMissionPane(2, data)
        else TM42_Joypad.click(self.acceptButton) end
    elseif button == Joypad.XButton then TM42_Joypad.click(self.secondaryButton)
    elseif button == Joypad.LBumper then self.detailPanel:scrollBy(-1)
    elseif button == Joypad.RBumper then self.detailPanel:scrollBy(1) end
end
function TM42_Window:getAPrompt()
    return self.tm42Pane == 1 and getText("IGUI_TM42_Section_Missions")
        or (TM42_Joypad.usable(self.acceptButton) and self.acceptButton.title or nil)
end
function TM42_Window:getBPrompt() return getText("IGUI_TM42_Btn_Close") end
function TM42_Window:getXPrompt()
    return TM42_Joypad.usable(self.secondaryButton) and self.secondaryButton.title or nil
end

function TM42_Window.open()
    if TM42_Window.instance and TM42_Window.instance.javaObject then
        return
    end

    if not ensureMissionSystemReady(false) then
        return
    end

    local player = getLocalMission()
    if not player then
        return
    end

    local _, _, screenW, screenH = getPlayerScreenArea()
    local availableWidth = math.max(320, screenW - 32)
    local availableHeight = math.max(260, screenH - 48)
    local width = math.min(math.max(TM42_Window.lastWidth or WINDOW_WIDTH, WINDOW_MIN_WIDTH), availableWidth)
    local height = math.min(math.max(TM42_Window.lastHeight or WINDOW_HEIGHT, WINDOW_MIN_HEIGHT), availableHeight)
    local x, y = getMissionWindowAnchor(width, height)
    if TM42_Window.lastX and TM42_Window.lastY then
        x, y = TM42_Window.lastX, TM42_Window.lastY
    end

    local window = TM42_Window:new(x, y, width, height)
    window.minimumWidth = math.min(WINDOW_MIN_WIDTH, availableWidth)
    window.minimumHeight = math.min(WINDOW_MIN_HEIGHT, availableHeight)
    window:initialise()
    window:instantiate()
    window:addToUIManager()
    TM42_Window.instance = window

    local modData = TM42.getModData(player)
    if modData and TM42.hasAnyActiveMission(modData) then
        TM42_MiniTracker.open(true)
    end
end

-- Abre a janela ja com a missao selecionada (usado pelo tracker e pelo toast).
function TM42_Window.openToMission(missionID)
    if not (TM42_Window.instance and TM42_Window.instance.javaObject) then
        TM42_Window.currentCategoryId = CAT_ACTIVE
        TM42_Window.open()
    end

    local window = TM42_Window.instance
    if window and window.javaObject then
        window:selectMission(missionID, CAT_ACTIVE)
        window:bringToTop()
    end
end

function TM42_Window.refresh()
    if TM42_Window.instance and TM42_Window.instance.javaObject then
        TM42_Window.instance:refreshContent()
    end
end

-- ===========================================================================
-- Painel de detalhes (rolavel): titulo, meta, descricao, objetivos, requisito
-- e recompensas com icone real dos itens. Texto quebra sem limite de linhas.
-- ===========================================================================
function TM42_DetailPanel:new(ownerWindow, x, y, width, height)
    local o = ISPanel:new(x, y, width, height)
    setmetatable(o, self)
    self.__index = self

    o.ownerWindow = ownerWindow
    o.backgroundColor = { r = 0, g = 0, b = 0, a = 0 }
    o.borderColor = { r = 0, g = 0, b = 0, a = 0 }
    o.scrollOffset = 0
    o.contentHeight = 0
    return o
end

function TM42_DetailPanel:resetScroll()
    self.scrollOffset = 0
end

function TM42_DetailPanel:getMaxScroll()
    return math.max(0, (self.contentHeight or 0) - self.height)
end

function TM42_DetailPanel:scrollBy(steps)
    local step = (FONT_HGT_SMALL + 2) * 3
    self.scrollOffset = math.max(0, math.min(self:getMaxScroll(), (self.scrollOffset or 0) + steps * step))
end

function TM42_DetailPanel:onMouseWheel(del)
    self:scrollBy(del)
    return true
end

local function drawSectionHeading(panel, text, x, y, width)
    panel:drawText(upperText(text), x, y, COLORS.textDim.r, COLORS.textDim.g, COLORS.textDim.b, 1, UIFont.Small)
    return y + FONT_HGT_SMALL + 6
end

function TM42_DetailPanel:prerender()
    local maxScroll = self:getMaxScroll()
    if (self.scrollOffset or 0) > maxScroll then
        self.scrollOffset = maxScroll
    end

    self:setStencilRect(0, 0, self.width, self.height)
    local contentBottom = self:drawContent(PAD + 6, (PAD + 4) - (self.scrollOffset or 0))
    self:clearStencilRect()

    self.contentHeight = contentBottom + (self.scrollOffset or 0) + PAD

    -- Barra de rolagem fina quando o conteudo nao cabe.
    if self.contentHeight > self.height + 1 then
        local trackHeight = self.height - 8
        local thumbHeight = math.max(24, math.floor(trackHeight * self.height / self.contentHeight))
        local maxOffset = math.max(1, self.contentHeight - self.height)
        local thumbY = 4 + math.floor((trackHeight - thumbHeight) * (self.scrollOffset or 0) / maxOffset)
        self:drawRect(self.width - 5, 4, 3, trackHeight, 0.35, 0.2, 0.2, 0.22)
        self:drawRect(self.width - 5, thumbY, 3, thumbHeight, 0.85, 0.45, 0.45, 0.47)
    end
end

function TM42_DetailPanel:drawContent(x, y)
    local width = self.width - x * 2 - 4
    local window = self.ownerWindow
    local entry = window and window:getSelectedMissionEntry() or nil

    if not entry or not entry.mission then
        return drawWrapped(self, UIFont.Small, getText("IGUI_TM42_SelectMission"), x, y, width, nil, COLORS.textDim, FONT_HGT_SMALL + 2)
    end

    local mission = entry.mission
    local player, modData = getLocalMission()
    local accent = getMissionColor(mission)

    -- Proximo capitulo da historia: so um cadeado, sem nome, texto, objetivo nem recompensa.
    if entry.storyHidden then
        local lockSize = FONT_HGT_MEDIUM + 10
        drawGlyph(self, x, y + 1, lockSize, { letter = "?" }, 1, UIFont.Medium)
        local lockY = drawWrapped(self, UIFont.Medium, L("Story_Hidden_Title"), x + lockSize + 10, y, width - lockSize - 10, nil, COLORS.textDim, FONT_HGT_MEDIUM + 1)
        y = math.max(y + lockSize, lockY) + 14
        local description = L(entry.undiscovered and "Discovery_Hidden_Body" or "Story_Hidden_Body")
        return drawWrapped(self, UIFont.Small, description, x, y, width, nil, COLORS.textBody, FONT_HGT_SMALL + 3)
    end

    -- Imagem do capitulo (quando a missao tem uma e o arquivo existe), logo abaixo do titulo.
    local storyTexture = nil
    if mission.storyImage and getTexture then
        storyTexture = getTexture(mission.storyImage)
    end

    -- Cabecalho: glifo + titulo (Medium, quebra livre).
    local glyphSize = FONT_HGT_MEDIUM + 10
    drawGlyph(self, x, y + 1, glyphSize, mission, 1, UIFont.Medium)
    local titleX = x + glyphSize + 10
    local titleWidth = width - glyphSize - 10
    local titleY = drawWrapped(self, UIFont.Medium, TM42.getMissionTitle(mission), titleX, y, titleWidth, nil, COLORS.textMain, FONT_HGT_MEDIUM + 1)
    titleY = titleY + 4

    -- Linha de meta: chip do tipo, status e repeticao.
    local metaX = titleX
    local category = TM42.getCategoryById(mission.type)
    if category then
        local typeName = getText(category.nameKey)
        local w = drawChip(self, upperText(typeName), metaX, titleY, accent)
        metaX = metaX + w + 6
    elseif entry.global then
        local w = drawChip(self, upperText(L("Global_Chip")), metaX, titleY, accent)
        metaX = metaX + w + 6
    end

    local statusText, statusColor = getStatusInfo(entry)
    if metaX + chipWidth(upperText(statusText)) > x + width then
        metaX = titleX
        titleY = titleY + FONT_HGT_SMALL + 8
    end
    local statusW = drawChip(self, upperText(statusText), metaX, titleY, statusColor)
    metaX = metaX + statusW + 8

    local repetition = mission.isOneTime and L("OneTime") or L("Repeatable")
    if entry.global then
        repetition = ""
    end
    if TM42.isRefillMission and TM42.isRefillMission(mission) and TM42.getRefillMissionResetDays then
        local days = TM42.getRefillMissionResetDays()
        if days and days > 0 then
            repetition = repetition .. " - " .. L("ResetsEvery", formatCount(days))
        end
    end
    local repetitionWidth = measureTextWidth(UIFont.Small, repetition)
    if metaX + repetitionWidth > x + width then
        metaX = titleX
        titleY = titleY + FONT_HGT_SMALL + 8
    end
    self:drawText(repetition, metaX, titleY + 2, COLORS.textMuted.r, COLORS.textMuted.g, COLORS.textMuted.b, 1, UIFont.Small)

    y = math.max(y + glyphSize, titleY + FONT_HGT_SMALL + 4) + 12

    -- Imagem da historia: largura total do painel, altura proporcional (no maximo 70% da largura).
    if storyTexture then
        local texW, texH = storyTexture:getWidth(), storyTexture:getHeight()
        if texW > 0 and texH > 0 then
            local drawW = width
            local drawH = math.floor(drawW * texH / texW)
            local maxH = math.floor(width * 0.7)
            if drawH > maxH then
                drawH = maxH
                drawW = math.floor(drawH * texW / texH)
            end
            local imageX = x + math.floor((width - drawW) / 2)
            self:drawRect(imageX - 1, y - 1, drawW + 2, drawH + 2, 1, 0.23, 0.23, 0.25)
            self:drawTextureScaled(storyTexture, imageX, y, drawW, drawH, 1, 1, 1, 1)
            y = y + drawH + 12
        end
    end

    -- Descricao completa.
    local description = TM42.getMissionDescription(mission)
    if description and description ~= "" then
        y = drawWrapped(self, UIFont.Small, description, x, y, width, nil, COLORS.textBody, FONT_HGT_SMALL + 3)
        y = y + 12
    end

    -- Anotacao narrativa (diario, carta, bilhete): bloco com barra lateral, em destaque.
    local story = TM42.getMissionStory and TM42.getMissionStory(mission) or ""
    if story ~= "" then
        local storyLines = wrapText(UIFont.Small, story, width - 20, nil)
        local blockHeight = #storyLines * (FONT_HGT_SMALL + 3) + 12
        self:drawRect(x, y, width, blockHeight, 0.55, 0.10, 0.10, 0.11)
        self:drawRect(x, y, 3, blockHeight, 1, accent.r, accent.g, accent.b)
        drawLines(self, UIFont.Small, storyLines, x + 14, y + 6, COLORS.textMain, FONT_HGT_SMALL + 3)
        y = y + blockHeight + 12
    end

    -- Objetivos.
    drawHLine(self, x, y, width, 1)
    y = y + 10
    y = drawSectionHeading(self, L("Section_Objectives"), x, y, width)

    local live = entry.global and true or (entry.active and player and modData)
    local objectives = buildObjectives(player, mission, modData, live)
    local boxSize = math.max(11, FONT_HGT_SMALL - 4)
    for _, objective in ipairs(objectives) do
        local checked = objective.complete or entry.done
        local countText = ""
        if objective.live and objective.current then
            countText = tostring(objective.current) .. " / " .. tostring(objective.target)
        end
        local countWidth = countText ~= "" and (measureTextWidth(UIFont.Small, countText) + 10) or 0
        local textX = x + boxSize + 9
        local lines = wrapText(UIFont.Small, objective.text, width - boxSize - 9 - countWidth, nil)

        drawCheckBox(self, x, y + math.floor((FONT_HGT_SMALL - boxSize) / 2), boxSize, checked)
        local textColor = checked and COLORS.successText or COLORS.textMain
        local lineY = y
        for _, line in ipairs(lines) do
            self:drawText(line, textX, lineY, textColor.r, textColor.g, textColor.b, 1, UIFont.Small)
            lineY = lineY + FONT_HGT_SMALL + 2
        end
        if countText ~= "" then
            self:drawTextRight(countText, x + width, y, COLORS.textMuted.r, COLORS.textMuted.g, COLORS.textMuted.b, 1, UIFont.Small)
        end
        y = lineY + 2

        if objective.live then
            drawProgressBar(self, textX, y, width - (textX - x), 5, objective.ratio, checked and COLORS.success or COLORS.barFill)
            y = y + 12
        else
            y = y + 4
        end
    end

    if entry.ready then
        y = drawWrapped(self, UIFont.Small, L("ReadyShort"), x, y, width, nil, COLORS.successText, FONT_HGT_SMALL + 2)
        y = y + 4
    end

    -- Missao Global: prazo, participantes, suas mortes e ranking dos 10 melhores.
    if entry.global then
        local view = entry.global
        local mine = view.mine or {}
        y = y + 8
        drawHLine(self, x, y, width, 1)
        y = y + 10
        y = drawSectionHeading(self, L("Global_Section_Progress"), x, y, width)

        local remaining = TM42.Global.remainingSeconds(view)
        local timeText, timeColor = L("Global_NoDeadline"), COLORS.textMuted
        if view.status == "completed" then
            timeText, timeColor = L("Global_StatusCompleted"), COLORS.successText
        elseif view.status == "expired" then
            timeText, timeColor = L("Global_Closed"), COLORS.danger
        elseif remaining then
            timeText, timeColor = L("Global_TimeLeft", TM42.Global.formatDuration(remaining)), COLORS.textMain
        end
        y = drawWrapped(self, UIFont.Small, timeText, x, y, width, nil, timeColor, FONT_HGT_SMALL + 2) + 2
        y = drawWrapped(self, UIFont.Small, L("Global_Participants", TM42.formatCoins(view.participants or 0)), x, y, width, nil, COLORS.textBody, FONT_HGT_SMALL + 2) + 2
        local hasKillGoal = (tonumber(view.target) or 0) > 0
        local needs = type(view.needs) == "table" and view.needs or {}
        if hasKillGoal then
            y = drawWrapped(self, UIFont.Small, L("Global_YourKills", TM42.formatCoins(mine.kills or 0)), x, y, width, nil, COLORS.textMain, FONT_HGT_SMALL + 2) + 2
        end
        if #needs > 0 then
            local deliveredMine = 0
            for _, value in pairs(type(mine.items) == "table" and mine.items or {}) do
                deliveredMine = deliveredMine + (tonumber(value) or 0)
            end
            y = drawWrapped(self, UIFont.Small, L("Global_YourItems", TM42.formatCoins(deliveredMine)), x, y, width, nil, COLORS.textMain, FONT_HGT_SMALL + 2) + 2
            if view.status == "active" then
                for _, row in ipairs(getGlobalDeliverState(view).list) do
                    local inventoryText = L("Global_Inventory", TM42.getItemDisplayName(row.type), TM42.formatCoins(row.owned))
                    if (row.partial or 0) > 0 then
                        inventoryText = inventoryText .. "  (" .. L("Info_PartialIgnored", row.partial) .. ")"
                    end
                    y = drawWrapped(self, UIFont.Small, inventoryText, x, y, width, nil, row.give > 0 and COLORS.accent or COLORS.textDim, FONT_HGT_SMALL + 2) + 1
                end
            end
        end
        y = y + 6

        y = drawSectionHeading(self, L("Global_Ranking"), x, y, width)
        local top = type(view.top) == "table" and view.top or {}
        if #top == 0 then
            y = drawWrapped(self, UIFont.Small, L("Global_RankingEmpty"), x, y, width, nil, COLORS.textDim, FONT_HGT_SMALL + 2) + 2
        end
        for rank, row in ipairs(top) do
            local killsText = TM42.formatCoins(row.points or row.kills or 0)
            local killsWidth = measureTextWidth(UIFont.Small, killsText)
            local nameText = fitTextToWidth(UIFont.Small, rank .. ". " .. tostring(row.name or "?"), width - killsWidth - 12)
            local rowColor = rank <= 3 and COLORS.textMain or COLORS.textBody
            self:drawText(nameText, x, y, rowColor.r, rowColor.g, rowColor.b, 1, UIFont.Small)
            self:drawTextRight(killsText, x + width, y, COLORS.textMuted.r, COLORS.textMuted.g, COLORS.textMuted.b, 1, UIFont.Small)
            y = y + FONT_HGT_SMALL + 2
        end
        y = y + 4
    end

    -- Requisito (missao anterior).
    local prerequisiteTitle = not entry.global and getPrerequisiteTitle(mission) or nil
    local blockingTier = (not entry.global) and TM42.getBlockingTier and TM42.getBlockingTier(modData, mission) or nil
    if prerequisiteTitle or blockingTier then
        y = y + 8
        drawHLine(self, x, y, width, 1)
        y = y + 10
        y = drawSectionHeading(self, L("Section_Requirement"), x, y, width)
        local unlocked = TM42.isMissionUnlocked(modData, mission)
        drawCheckBox(self, x, y + math.floor((FONT_HGT_SMALL - boxSize) / 2), boxSize, unlocked)
        local requirementColor = unlocked and COLORS.successText or COLORS.textMain
        local requirementText
        if blockingTier then
            requirementText = L("Complete_Tier", blockingTier)
        else
            requirementText = L("Complete_Mission", prerequisiteTitle)
        end
        y = drawWrapped(self, UIFont.Small, requirementText, x + boxSize + 9, y, width - boxSize - 9, nil, requirementColor, FONT_HGT_SMALL + 2)
        y = y + 4
    end

    -- Recompensas: uma linha por item com icone real, nome e quantidade.
    local rewards = buildRewardRows(mission)
    y = y + 8
    drawHLine(self, x, y, width, 1)
    y = y + 10
    y = drawSectionHeading(self, L("Section_Rewards"), x, y, width)

    local coinReward = math.max(0, math.floor(tonumber(mission.coins) or 0))
    local xpPerk, xpAmount = TM42.getMissionXp(mission)
    if #rewards == 0 and coinReward == 0 and not xpPerk then
        self:drawText("-", x, y, COLORS.textDim.r, COLORS.textDim.g, COLORS.textDim.b, 1, UIFont.Small)
        y = y + FONT_HGT_SMALL + 4
    end

    local iconSize = math.max(32, FONT_HGT_SMALL * 2 + 2)

    -- Linha de moeda ou XP: caixa com simbolo, nome e valor a direita.
    local function drawValueRow(symbol, label, countText, color)
        local countWidth = measureTextWidth(UIFont.Small, countText) + 10
        local nameX = x + iconSize + 10
        local lines = wrapText(UIFont.Small, label, width - (nameX - x) - countWidth, 2)
        local rowHeight = math.max(iconSize, #lines * (FONT_HGT_SMALL + 1))
        self:drawRect(x, y, iconSize, iconSize, 0.95, 0.11, 0.11, 0.12)
        self:drawRectBorder(x, y, iconSize, iconSize, 1, color.r * 0.6, color.g * 0.6, color.b * 0.6)
        self:drawTextCentre(symbol, x + math.floor(iconSize / 2), y + math.floor((iconSize - FONT_HGT_MEDIUM) / 2), color.r, color.g, color.b, 1, UIFont.Medium)
        local textY = y + math.floor((rowHeight - #lines * (FONT_HGT_SMALL + 1)) / 2)
        drawLines(self, UIFont.Small, lines, nameX, textY, color, FONT_HGT_SMALL + 1)
        self:drawTextRight(countText, x + width, y + math.floor((rowHeight - FONT_HGT_SMALL) / 2), COLORS.textMain.r, COLORS.textMain.g, COLORS.textMain.b, 1, UIFont.Small)
        y = y + rowHeight + 6
    end

    local function drawItemRows()
        for _, reward in ipairs(rewards) do
            local countText = "x" .. tostring(reward.count)
            local countWidth = measureTextWidth(UIFont.Small, countText) + 10
            local nameX = x + iconSize + 10
            local name = reward.name
            if reward.random then
                name = name .. " (" .. L("Random") .. ")"
            end
            local lines = wrapText(UIFont.Small, name, width - (nameX - x) - countWidth, 2)
            local rowHeight = math.max(iconSize, #lines * (FONT_HGT_SMALL + 1))

            self:drawRect(x, y, iconSize, iconSize, 0.95, 0.11, 0.11, 0.12)
            self:drawRectBorder(x, y, iconSize, iconSize, 1, 0.23, 0.23, 0.25)
            if reward.texture then
                self:drawTextureScaledAspect(reward.texture, x + 3, y + 3, iconSize - 6, iconSize - 6, 1, 1, 1, 1)
            else
                self:drawTextCentre("?", x + math.floor(iconSize / 2), y + math.floor((iconSize - FONT_HGT_MEDIUM) / 2), COLORS.textDim.r, COLORS.textDim.g, COLORS.textDim.b, 1, UIFont.Medium)
            end

            local textY = y + math.floor((rowHeight - #lines * (FONT_HGT_SMALL + 1)) / 2)
            drawLines(self, UIFont.Small, lines, nameX, textY, COLORS.successText, FONT_HGT_SMALL + 1)
            self:drawTextRight(countText, x + width, y + math.floor((rowHeight - FONT_HGT_SMALL) / 2), COLORS.textMain.r, COLORS.textMain.g, COLORS.textMain.b, 1, UIFont.Small)
            y = y + rowHeight + 6
        end
    end

    -- Separador entre blocos: "OU" quando o jogador escolhe, "E" quando recebe os dois.
    local function drawSeparator(text)
        local sepWidth = measureTextWidth(UIFont.Small, text)
        local midY = y + math.floor(FONT_HGT_SMALL / 2)
        local gap = 10
        local lineLeft = math.floor((width - sepWidth) / 2) - gap
        self:drawRect(x, midY, math.max(0, lineLeft), 1, 0.7, COLORS.textDim.r, COLORS.textDim.g, COLORS.textDim.b)
        self:drawRect(x + width - math.max(0, lineLeft), midY, math.max(0, lineLeft), 1, 0.7, COLORS.textDim.r, COLORS.textDim.g, COLORS.textDim.b)
        self:drawTextCentre(text, x + math.floor(width / 2), y, COLORS.textDim.r, COLORS.textDim.g, COLORS.textDim.b, 1, UIFont.Small)
        y = y + FONT_HGT_SMALL + 8
    end

    local plan = TM42.getRewardPlan(mission)
    local blocks = {}
    if #rewards > 0 then blocks[#blocks + 1] = "items" end
    if coinReward > 0 then blocks[#blocks + 1] = "coins" end
    if xpPerk then blocks[#blocks + 1] = "xp" end

    for index, kind in ipairs(blocks) do
        if index > 1 then
            local previous = blocks[index - 1]
            local isChoice = TM42.planHasChoice(plan, previous) and TM42.planHasChoice(plan, kind)
            drawSeparator(isChoice and L("Reward_Or") or L("Reward_And"))
        end
        if kind == "items" then
            drawItemRows()
        elseif kind == "coins" then
            drawValueRow("$", L("Reward_Coins"), "x" .. TM42.formatCoins(coinReward), COLORS.accent)
        else
            drawValueRow("XP", TM42.getPerkDisplayName(xpPerk), "+" .. TM42.formatCoins(xpAmount) .. " XP", COLORS.successText)
        end
    end

    if entry.global then
        local view = entry.global
        local mine = view.mine or {}
        local text, color = L("Global_Reward_Waiting"), COLORS.textMuted
        if view.status == "completed" then
            if mine.claimed then
                text, color = L("Global_Reward_Received"), COLORS.successText
            elseif mine.joined then
                text, color = L("Global_Reward_Pending"), COLORS.accent
            else
                text, color = L("Global_Reward_NotJoined"), COLORS.textDim
            end
        elseif view.status == "expired" then
            text, color = L("Global_Reward_Failed"), COLORS.danger
        end
        y = drawWrapped(self, UIFont.Small, text, x, y + 2, width, nil, color, FONT_HGT_SMALL + 2) + 4
    end

    return y
end

-- ---------------------------------------------------------------------------
-- Cabecalho da trilha de profissao: progresso, XP da profissao e premio final.
-- ---------------------------------------------------------------------------

-- Junta os itens, as moedas e o XP de uma missao numa lista de textos curtos.
local function buildPrizeParts(mission)
    local parts = {}
    local plan = TM42.getRewardPlan and TM42.getRewardPlan(mission) or nil
    local kinds = {}
    local rows = buildRewardRows(mission)
    local coins = math.max(0, math.floor(tonumber(mission.coins) or 0))
    local perk, amount = TM42.getMissionXp(mission)
    if #rows > 0 then
        local names = {}
        for _, reward in ipairs(rows) do
            names[#names + 1] = reward.name .. " x" .. tostring(reward.count)
        end
        parts[#parts + 1] = table.concat(names, ", ")
        kinds[#kinds + 1] = "items"
    end
    if coins > 0 then
        parts[#parts + 1] = TM42.formatCoins(coins) .. " " .. L("Reward_Coins")
        kinds[#kinds + 1] = "coins"
    end
    if perk then
        parts[#parts + 1] = TM42.formatCoins(amount) .. " XP " .. TM42.getPerkDisplayName(perk)
        kinds[#kinds + 1] = "xp"
    end
    local text = ""
    for index, part in ipairs(parts) do
        if index > 1 then
            local choice = plan and TM42.planHasChoice and TM42.planHasChoice(plan, kinds[index - 1]) and TM42.planHasChoice(plan, kinds[index])
            text = text .. (choice and (" " .. L("Trail_Or") .. " ") or "  +  ")
        end
        text = text .. part
    end
    return text
end

function TM42_Window:updateTrailHeader(modData, player)
    local info = nil
    local categoryId = self.selectedCategoryId
    if type(categoryId) == "string" and string.sub(categoryId, 1, 4) == "seq:" then
        local sequenceID = string.sub(categoryId, 5)
        if TM42.isProfessionSequence and TM42.isProfessionSequence(sequenceID) and player then
            local missions = TM42.getMissionsBySequence(sequenceID, player) or {}
            if #missions > 0 then
                local done, xpEarned, xpTotal, perk = 0, 0, 0, nil
                local last = missions[#missions]
                perk = TM42.getMissionXp(last)
                for _, mission in ipairs(missions) do
                    local completed = modData and TM42.isMissionCompleted(modData, mission.id) or false
                    if completed then done = done + 1 end
                    local missionPerk, amount = TM42.getMissionXp(mission)
                    if missionPerk and (perk == nil or missionPerk == perk) then
                        perk = perk or missionPerk
                        xpTotal = xpTotal + amount
                        if completed then xpEarned = xpEarned + amount end
                    end
                end
                local level = nil
                if perk and Perks and Perks.FromString and player.getPerkLevel then
                    local ok, value = pcall(function() return player:getPerkLevel(Perks.FromString(perk)) end)
                    if ok and type(value) == "number" then level = value end
                end
                info = {
                    id = sequenceID,
                    name = TM42.getSequenceDisplayName(sequenceID),
                    color = getSequenceColor(sequenceID),
                    done = done, total = #missions,
                    perk = perk, perkName = perk and TM42.getPerkDisplayName(perk) or nil,
                    level = level, xpEarned = xpEarned, xpTotal = xpTotal,
                    prizeText = buildPrizeParts(last),
                    prizeDone = modData and TM42.isMissionCompleted(modData, last.id) or false,
                }
            end
        end
    end
    local before = self.trailInfo
    self.trailInfo = info
    local changed = (before == nil) ~= (info == nil)
    if info and before and (before.id ~= info.id or before.done ~= info.done or before.level ~= info.level) then
        changed = true
    end
    if changed then
        self:applyLayout(true)
    end
end

-- Linhas do premio final quebradas na largura da lista.
local function getTrailPrizeLines(info, width)
    return wrapText(UIFont.Small, info.prizeText or "", width - 24, 3)
end

function TM42_Window:measureTrailHeader(info, width)
    local lines = getTrailPrizeLines(info, width - 2 * PAD)
    local height = PAD + FONT_HGT_MEDIUM + 8 + 8 + 6
    if info.perk then
        height = height + FONT_HGT_SMALL + 8
    end
    height = height + FONT_HGT_SMALL + 4 + #lines * FONT_HGT_SMALL + 14
    return height + PAD
end

function TM42_Window:drawTrailHeader(panel)
    local info = self.trailInfo
    if not info then
        return
    end
    local width = panel:getWidth()
    local height = panel:getHeight()
    local c = info.color or COLORS.accent
    panel:drawRect(0, 0, width, height, 0.98 * getOpacity(), c.r * 0.10, c.g * 0.10, c.b * 0.10)
    panel:drawRect(0, 0, width, 2, 1, c.r, c.g, c.b)
    drawHLine(panel, 0, height - 1, width, 1)

    local x = PAD + 2
    local innerW = width - 2 * (PAD + 2)
    local y = PAD

    -- Titulo e contagem.
    local countText = info.done .. "/" .. info.total
    local countW = measureTextWidth(UIFont.Medium, countText)
    panel:drawText(fitTextToWidth(UIFont.Medium, info.name, innerW - countW - 10), x, y, c.r, c.g, c.b, 1, UIFont.Medium)
    panel:drawTextRight(countText, x + innerW, y, COLORS.textMain.r, COLORS.textMain.g, COLORS.textMain.b, 1, UIFont.Medium)
    y = y + FONT_HGT_MEDIUM + 8

    -- Barra de progresso na cor da profissao.
    panel:drawRect(x, y, innerW, 8, 1, COLORS.barBack.r, COLORS.barBack.g, COLORS.barBack.b)
    local fraction = info.total > 0 and math.min(1, info.done / info.total) or 0
    if fraction > 0 then
        panel:drawRect(x, y, math.max(3, math.floor(innerW * fraction)), 8, 1, c.r, c.g, c.b)
    end
    y = y + 8 + 6

    -- XP da profissao: ganho na trilha e nivel atual.
    if info.perk then
        local left = L("Trail_XpLine", info.perkName, TM42.formatCoins(info.xpEarned), TM42.formatCoins(info.xpTotal))
        local right = info.level and L("Trail_Level", info.level) or ""
        local rightW = measureTextWidth(UIFont.Small, right)
        panel:drawText(fitTextToWidth(UIFont.Small, left, innerW - rightW - 10), x, y, COLORS.successText.r, COLORS.successText.g, COLORS.successText.b, 1, UIFont.Small)
        if right ~= "" then
            panel:drawTextRight(right, x + innerW, y, COLORS.textMuted.r, COLORS.textMuted.g, COLORS.textMuted.b, 1, UIFont.Small)
        end
        y = y + FONT_HGT_SMALL + 8
    end

    -- Premio final em destaque.
    local lines = getTrailPrizeLines(info, width - 2 * PAD)
    local boxH = FONT_HGT_SMALL + 4 + #lines * FONT_HGT_SMALL + 14
    local gold = COLORS.accent
    local border = info.prizeDone and COLORS.success or gold
    panel:drawRect(PAD, y, width - 2 * PAD, boxH, 0.95, border.r * 0.14, border.g * 0.14, border.b * 0.14)
    panel:drawRectBorder(PAD, y, width - 2 * PAD, boxH, 1, border.r, border.g, border.b)
    local title = string.upper(L("Trail_PrizeTitle"))
    panel:drawText(title, PAD + 8, y + 5, border.r, border.g, border.b, 1, UIFont.Small)
    if info.prizeDone then
        panel:drawTextRight(L("Trail_PrizeDone"), width - PAD - 8, y + 5, COLORS.success.r, COLORS.success.g, COLORS.success.b, 1, UIFont.Small)
    end
    drawLines(panel, UIFont.Small, lines, PAD + 8, y + 5 + FONT_HGT_SMALL + 4, COLORS.textMain, FONT_HGT_SMALL)
end

-- ===========================================================================
-- Tracker T2: objetivos direto na tela, sem moldura. Mostra fundo e controles
-- apenas com o mouse em cima. Arrastavel; clique numa missao abre a janela.
-- ===========================================================================
function TM42_MiniTracker:new(x, y, width, height)
    local o = ISPanel:new(x, y, width, height)
    setmetatable(o, self)
    self.__index = self

    o.backgroundColor = { r = 0, g = 0, b = 0, a = 0 }
    o.borderColor = { r = 0, g = 0, b = 0, a = 0 }
    o.moveWithMouse = true
    o.rows = {}
    o.rowRects = {}
    o.controlRects = {}
    o.manualMissionID = nil
    o.hasAlternateMission = false
    o.minimized = TM42_MiniTracker.lastMinimized == true
    o.nextStateAt = 0
    return o
end

function TM42_MiniTracker:close(manual)
    if self.opacityPopup then
        self.opacityPopup:close()
    end
    if manual then
        TM42_MiniTracker.manuallyClosed = true
    end
    TM42_MiniTracker.lastX = self:getX()
    TM42_MiniTracker.lastY = self:getY()

    self:removeFromUIManager()
    TM42_MiniTracker.instance = nil
end

function TM42_MiniTracker:keepOnScreen()
    local screenX, screenY, screenW, screenH = getPlayerScreenArea()
    local maxX = screenX + screenW - self.width - PAD
    local maxY = screenY + screenH - self.height - PAD

    self:setX(math.max(screenX + PAD, math.min(self.x, maxX)))
    self:setY(math.max(screenY + PAD, math.min(self.y, maxY)))
end

function TM42_MiniTracker:toggleMinimized()
    self.minimized = not self.minimized
    TM42_MiniTracker.lastMinimized = self.minimized
    self.nextStateAt = 0
    self:updateTrackerState()
end

local function getTrackerHeaderHeight()
    return FONT_HGT_SMALL + 8
end

-- Mede a altura de cada missao para posicionar e detectar cliques.
function TM42_MiniTracker:measureRow(row)
    if self.minimized then
        return FONT_HGT_SMALL + 6
    end

    local height = FONT_HGT_SMALL + 6
    for _, objective in ipairs(row.objectives) do
        height = height + #objective.lines * (FONT_HGT_SMALL + 1) + 1
        if not objective.complete then
            height = height + 6
        end
    end
    if row.ready then
        height = height + #row.readyLines * (FONT_HGT_SMALL + 1) + 1
    end
    return height + 10
end

function TM42_MiniTracker:updateTrackerState(force)
    if not ensureMissionSystemReady(false) then
        return false
    end

    local player = getPlayer()
    if not player then
        return false
    end

    local now = nowMs()
    if not force and now < (self.nextStateAt or 0) and #self.rows > 0 then
        return true
    end
    self.nextStateAt = now + 300

    local modData = TM42.getModData(player)
    local missions = getTrackerMissions(player, modData)
    if #missions == 0 then
        self.rows = {}
        return false
    end

    for _, mission in ipairs(missions) do
        TM42.updatePassiveProgress(player, mission, modData)
    end

    self.hasAlternateMission = #missions > 1
    local textWidth = self.width - 30
    local hotkey = TM42.getHotkeyName and TM42.getHotkeyName() or ""
    local rows = {}

    for _, mission in ipairs(missions) do
        local ready = TM42.isMissionReady(player, mission, modData) == true
        local objectives = buildObjectives(player, mission, modData, true)
        for _, objective in ipairs(objectives) do
            if ready then
                objective.complete = true
            end
            local countText = ""
            if objective.current then
                countText = tostring(objective.current) .. "/" .. tostring(objective.target)
            end
            objective.countText = countText
            local countWidth = countText ~= "" and (measureTextWidth(UIFont.Small, countText) + 8) or 0
            objective.lines = wrapText(UIFont.Small, objective.text, self.width - 6 - (8 + math.max(10, FONT_HGT_SMALL - 5) + 6) - countWidth, 2)
        end

        rows[#rows + 1] = {
            mission = mission,
            title = TM42.getMissionTitle(mission),
            ready = ready,
            objectives = objectives,
            readyLines = wrapText(UIFont.Small, L("ReadyHint", hotkey), textWidth - 16, 2),
            ratio = TM42.getMissionProgressRatio(player, mission, modData) or 0
        }
    end

    if not self.manualMissionID then
        self.manualMissionID = rows[1].mission.id
    end
    self.rows = rows

    local height = getTrackerHeaderHeight() + 4
    for _, row in ipairs(rows) do
        row.height = self:measureRow(row)
        height = height + row.height
    end
    self:setHeight(height)
    self:keepOnScreen()
    return true
end

function TM42_MiniTracker:cycleMission()
    if #self.rows <= 1 then
        return
    end

    local currentIndex = 1
    for index, row in ipairs(self.rows) do
        if row.mission.id == self.manualMissionID then
            currentIndex = index
            break
        end
    end

    local nextIndex = currentIndex + 1
    if nextIndex > #self.rows then
        nextIndex = 1
    end
    self.manualMissionID = self.rows[nextIndex].mission.id
    self.joyfocusHint = true
end

function TM42_MiniTracker:initialise()
    ISPanel.initialise(self)
    self:updateTrackerState(true)
end

function TM42_MiniTracker:update()
    ISPanel.update(self)
    self:keepOnScreen()

    if not self:updateTrackerState(false) then
        self:close(false)
    end
end

local function pointInRect(rect, x, y)
    return rect and x >= rect.x and x < rect.x + rect.w and y >= rect.y and y < rect.y + rect.h
end

function TM42_MiniTracker:prerender()
    local hover = self:isMouseOver() or self.moving
    local headerHeight = getTrackerHeaderHeight()
    -- Transparencia escolhida na engrenagem: parado esmaece, com o mouse volta a 100%.
    local alpha = hover and 1 or getOpacity()
    TM42_UIState.trackerFade = alpha

    -- Fundo igual ao do painel principal; a transparencia da engrenagem escala o fundo
    -- (100% = cor cheia do painel). Com o mouse em cima volta a 100%.
    local bg = COLORS.windowBackground
    local bd = COLORS.windowBorder
    self:drawRect(0, 0, self.width, self.height, (OPACITY_BASE.windowBackground or bg.a or 1) * alpha, bg.r, bg.g, bg.b)
    self:drawRectBorder(0, 0, self.width, self.height, (bd.a or 1) * alpha, bd.r, bd.g, bd.b)

    -- Cabecalho discreto: "MISSOES ATIVAS - n"; controles aparecem no hover.
    local header = upperText(L("Tracker_Header")) .. " - " .. tostring(#self.rows)
    drawShadowText(self, header, 6, 4, COLORS.textDim, UIFont.Small, hover and 1 or 0.8)

    self.controlRects = {}
    if hover then
        local size = FONT_HGT_SMALL + 2
        local closeRect = { x = self.width - size - 4, y = 3, w = size, h = size, action = "close" }
        local minRect = { x = closeRect.x - size - 4, y = 3, w = size, h = size, action = "minimize" }
        local gearRect = { x = minRect.x - size - 4, y = 3, w = size, h = size, action = "gear" }
        self.gearRect = gearRect
        for _, rect in ipairs({ gearRect, minRect, closeRect }) do
            local over = pointInRect(rect, self:getMouseX(), self:getMouseY())
            self:drawRect(rect.x, rect.y, rect.w, rect.h, over and 0.9 or 0.6, 0.12, 0.12, 0.13)
            self:drawRectBorder(rect.x, rect.y, rect.w, rect.h, 1, 0.4, 0.4, 0.42)
            if rect.action == "gear" then
                -- Engrenagem 9x9 em 1px por quadrado, centralizada no botao.
                local gx = rect.x + math.floor((rect.w - 9) / 2)
                local gy = rect.y + math.floor((rect.h - 9) / 2)
                local gearColor = over and COLORS.accent or { r = 0.85, g = 0.85, b = 0.85 }
                for row, line in ipairs({ "...###...", ".#.###.#.", "..#####..", "###...###", "###...###", "###...###", "..#####..", ".#.###.#.", "...###..." }) do
                    for col = 1, 9 do
                        if string.sub(line, col, col) == "#" then
                            self:drawRect(gx + col - 1, gy + row - 1, 1, 1, 1, gearColor.r, gearColor.g, gearColor.b)
                        end
                    end
                end
            else
                local glyph = rect.action == "close" and "X" or (self.minimized and "+" or "-")
                self:drawTextCentre(glyph, rect.x + math.floor(rect.w / 2), rect.y + 1, 0.85, 0.85, 0.85, 1, UIFont.Small)
            end
            self.controlRects[#self.controlRects + 1] = rect
        end
    end

    local y = headerHeight + 4
    local glyphSize = FONT_HGT_SMALL + 2
    self.rowRects = {}

    for _, row in ipairs(self.rows) do
        local rowTop = y
        local mission = row.mission
        local focused = self.hasAlternateMission and mission.id == self.manualMissionID and self.joyfocusHint

        if focused then
            self:drawRect(0, rowTop, 2, row.height - 6, 1, COLORS.accent.r, COLORS.accent.g, COLORS.accent.b)
        end

        -- Titulo com glifo do tipo.
        self:drawRect(6, y, glyphSize, glyphSize, 0.6 * alpha, 0, 0, 0)
        drawGlyph(self, 6, y, glyphSize, mission, alpha, UIFont.Small)
        local titleX = 6 + glyphSize + 7
        local titleWidth = self.width - titleX - 6
        if self.minimized then
            local countText = row.ready and L("Ready_Status") or (tostring(math.floor((row.ratio or 0) * 100 + 0.5)) .. "%")
            local countColor = row.ready and COLORS.successText or COLORS.textMuted
            local countWidth = measureTextWidth(UIFont.Small, countText) + 8
            drawShadowText(self, fitTextToWidth(UIFont.Small, row.title, titleWidth - countWidth), titleX, y + 1, COLORS.textMain)
            drawShadowText(self, countText, self.width - 6, y + 1, countColor, UIFont.Small, 1, "right")
            y = y + FONT_HGT_SMALL + 6
        else
            drawShadowText(self, fitTextToWidth(UIFont.Small, row.title, titleWidth), titleX, y + 1, COLORS.textMain)
            y = y + FONT_HGT_SMALL + 6

            local boxSize = math.max(10, FONT_HGT_SMALL - 5)
            local textX = 8 + boxSize + 6
            for _, objective in ipairs(row.objectives) do
                local checked = objective.complete
                drawCheckBox(self, 8, y + math.floor((FONT_HGT_SMALL - boxSize) / 2), boxSize, checked)
                local color = checked and COLORS.successText or { r = 0.86, g = 0.86, b = 0.84 }
                local lineY = y
                for _, line in ipairs(objective.lines) do
                    drawShadowText(self, line, textX, lineY, color)
                    if checked then
                        local lineWidth = measureTextWidth(UIFont.Small, line)
                        self:drawRect(textX, lineY + math.floor(FONT_HGT_SMALL / 2), lineWidth, 1, 0.9, color.r, color.g, color.b)
                    end
                    lineY = lineY + FONT_HGT_SMALL + 1
                end
                if objective.countText ~= "" then
                    drawShadowText(self, objective.countText, self.width - 6, y, checked and COLORS.successText or COLORS.textMain, UIFont.Small, 1, "right")
                end
                y = lineY + 1

                if not checked then
                    self:drawRect(textX, y, self.width - textX - 6, 3, 0.55 * alpha, 0, 0, 0)
                    local fill = math.floor((self.width - textX - 6) * math.max(0, math.min(1, objective.ratio or 0)))
                    if fill > 0 then
                        self:drawRect(textX, y, fill, 3, alpha, COLORS.barFill.r, COLORS.barFill.g, COLORS.barFill.b)
                    end
                    y = y + 6
                end
            end

            if row.ready then
                self:drawRect(8, y + 2, 3, #row.readyLines * (FONT_HGT_SMALL + 1) - 4, 1, COLORS.success.r, COLORS.success.g, COLORS.success.b)
                local lineY = y
                for _, line in ipairs(row.readyLines) do
                    drawShadowText(self, line, textX, lineY, { r = 0.81, g = 0.89, b = 0.76 })
                    lineY = lineY + FONT_HGT_SMALL + 1
                end
                y = lineY + 1
            end
            y = y + 10
        end

        self.rowRects[#self.rowRects + 1] = { x = 0, y = rowTop, w = self.width, h = y - rowTop, missionID = mission.id }
    end
    TM42_UIState.trackerFade = 1
end

function TM42_MiniTracker:onMouseDown(x, y)
    for _, rect in ipairs(self.controlRects or {}) do
        if pointInRect(rect, x, y) then
            self.pressedControl = rect.action
            return true
        end
    end

    self.pressedControl = nil
    self.clickStartX = self:getX()
    self.clickStartY = self:getY()
    return ISPanel.onMouseDown(self, x, y)
end

function TM42_MiniTracker:onMouseUp(x, y)
    local pressed = self.pressedControl
    self.pressedControl = nil

    if pressed then
        for _, rect in ipairs(self.controlRects or {}) do
            if rect.action == pressed and pointInRect(rect, x, y) then
                if pressed == "close" then
                    self:close(true)
                elseif pressed == "gear" then
                    self:onGearPressed()
                else
                    self:toggleMinimized()
                end
                return true
            end
        end
        return true
    end

    local result = ISPanel.onMouseUp(self, x, y)
    TM42_MiniTracker.lastX = self:getX()
    TM42_MiniTracker.lastY = self:getY()

    -- Clique sem arrastar: abre a janela na missao clicada.
    local moved = math.abs(self:getX() - (self.clickStartX or self:getX())) + math.abs(self:getY() - (self.clickStartY or self:getY()))
    if moved < 3 then
        for _, rect in ipairs(self.rowRects or {}) do
            if pointInRect(rect, x, y) then
                TM42_Window.openToMission(rect.missionID)
                break
            end
        end
    end
    return result
end

-- Abre/fecha o popup de transparencia (janela propria, fora do retangulo do tracker).
function TM42_MiniTracker:onGearPressed()
    if self.opacityPopup then
        self.opacityPopup:close()
        return
    end
    local popup = TM42_OpacityPopup:new(self, 0, 0)
    popup:initialise()
    popup:instantiate()
    popup:addToUIManager()
    local rect = self.gearRect or { x = 0, y = 3, w = 18, h = 18 }
    local screenX, screenY, screenW, screenH = getPlayerScreenArea()
    local x = self:getAbsoluteX() + rect.x + rect.w - popup.width
    local y = self:getAbsoluteY() + rect.y + rect.h + 4
    popup:setX(math.max(screenX + 4, math.min(x, screenX + screenW - popup.width - 4)))
    popup:setY(math.max(screenY + 4, math.min(y, screenY + screenH - popup.height - 4)))
    popup:bringToTop()
    self.opacityPopup = popup
end

function TM42_MiniTracker.open(force)
    local player = getPlayer()
    if not player then
        return
    end

    local modData = ensureMissionSystemReady(false) and TM42.getModData(player) or nil
    if not modData or not TM42.hasAnyActiveMission(modData) then
        return
    end

    if TM42_MiniTracker.manuallyClosed and not force then
        return
    end

    if TM42_MiniTracker.instance and TM42_MiniTracker.instance.javaObject then
        return
    end

    local width = TRACKER_WIDTH
    local height = FONT_HGT_SMALL * 6
    local x, y = getTrackerAnchor(width, height)

    local tracker = TM42_MiniTracker:new(x, y, width, height)
    tracker:initialise()
    tracker:addToUIManager()
    TM42_MiniTracker.instance = tracker
    TM42_MiniTracker.manuallyClosed = false
end

function TM42_MiniTracker.toggle()
    if TM42_MiniTracker.instance and TM42_MiniTracker.instance.javaObject then
        TM42_MiniTracker.instance:close(true)
        return
    end

    TM42_MiniTracker.open(true)
end

function TM42_MiniTracker.refresh()
    local player = getPlayer()
    local modData = player and ensureMissionSystemReady(false) and TM42.getModData(player) or nil
    if not player or not modData or not TM42.hasAnyActiveMission(modData) then
        TM42_MiniTracker.manuallyClosed = false
        if TM42_MiniTracker.instance then
            TM42_MiniTracker.instance:close(false)
        end
        return
    end

    if TM42_MiniTracker.instance and TM42_MiniTracker.instance.javaObject then
        TM42_MiniTracker.instance:updateTrackerState(true)
    else
        TM42_MiniTracker.open(false)
    end
end

-- ===========================================================================
-- Toast: aviso curto quando uma missao fica pronta para resgatar.
-- ===========================================================================
function TM42_Toast:new(mission)
    local width = S(340)
    local height = FONT_HGT_SMALL * 2 + 22
    local screenX, screenY, screenW = getPlayerScreenArea()
    local x = screenX + math.floor((screenW - width) / 2)
    local y = screenY + S(90)

    local o = ISPanel:new(x, y, width, height)
    setmetatable(o, self)
    self.__index = self
    o.mission = mission
    o.title = L("Toast_Title")
    o.subtitle = L("Toast_Sub", TM42.getMissionTitle(mission))
    o.createdAt = nowMs()
    o.backgroundColor = { r = 0, g = 0, b = 0, a = 0 }
    o.borderColor = { r = 0, g = 0, b = 0, a = 0 }
    return o
end

function TM42_Toast:prerender()
    local elapsed = nowMs() - (self.createdAt or 0)
    local alpha = 1
    if elapsed < 250 then
        alpha = elapsed / 250
    elseif elapsed > TOAST_DURATION_MS - 600 then
        alpha = math.max(0, (TOAST_DURATION_MS - elapsed) / 600)
    end

    self:drawRect(0, 0, self.width, self.height, 0.92 * alpha, COLORS.successDark.r, COLORS.successDark.g, COLORS.successDark.b)
    self:drawRectBorder(0, 0, self.width, self.height, alpha, 0.31, 0.42, 0.25)

    local glyphSize = self.height - 18
    drawGlyph(self, 9, 9, glyphSize, self.mission, alpha, UIFont.Medium)
    local textX = 9 + glyphSize + 10
    local textWidth = self.width - textX - 8
    self:drawText(fitTextToWidth(UIFont.Small, self.title, textWidth), textX, 9, COLORS.textMain.r, COLORS.textMain.g, COLORS.textMain.b, alpha, UIFont.Small)
    self:drawText(fitTextToWidth(UIFont.Small, self.subtitle, textWidth), textX, 9 + FONT_HGT_SMALL + 2, 0.72, 0.81, 0.68, alpha, UIFont.Small)
end

function TM42_Toast:update()
    ISPanel.update(self)
    if nowMs() - (self.createdAt or 0) >= TOAST_DURATION_MS then
        self:removeFromUIManager()
        TM42_Toast.instance = nil
        TM42_Toast.showNext()
    end
end

function TM42_Toast:onMouseUp(x, y)
    local missionID = self.mission and self.mission.id
    self:removeFromUIManager()
    TM42_Toast.instance = nil
    if missionID then
        TM42_Window.openToMission(missionID)
    end
    TM42_Toast.showNext()
    return true
end

function TM42_Toast.showNext()
    if TM42_Toast.instance or #TM42_Toast.queue == 0 then
        return
    end
    local mission = table.remove(TM42_Toast.queue, 1)
    local toast = TM42_Toast:new(mission)
    toast:initialise()
    toast:addToUIManager()
    toast:setAlwaysOnTop(true)
    TM42_Toast.instance = toast
end

function TM42_Toast.show(mission)
    if not mission then
        return
    end
    TM42_Toast.queue[#TM42_Toast.queue + 1] = mission
    TM42_Toast.showNext()
end

-- ===========================================================================
-- Icone HUD: borda verde e selo com a quantidade de recompensas para resgatar.
-- ===========================================================================
function TM42_HUDIcon:new(x, y, width, height)
    local o = ISButton:new(x, y, width, height, "", nil, nil)
    setmetatable(o, self)
    self.__index = self

    o.backgroundColor = { r = 0.047, g = 0.047, b = 0.051, a = 0.86 }
    o.backgroundColorMouseOver = { r = 0.10, g = 0.10, b = 0.105, a = 0.94 }
    o.borderColor = { r = 0.33, g = 0.33, b = 0.35, a = 1 }
    o.textureColor = { r = 1, g = 1, b = 1, a = 1 }
    o.enable = true
    o.tooltip = ""
    o:setDisplayBackground(true)

    local iconTexture = TM42.getHudIconTexture()
    if iconTexture then
        o:setImage(iconTexture)
        o:forceImageSize(22, 22)
    else
        o.title = "M"
        o.font = UIFont.Medium
        o.textColor = { r = COLORS.accent.r, g = COLORS.accent.g, b = COLORS.accent.b, a = 1 }
    end

    return o
end

function TM42_HUDIcon:close()
    self:removeFromUIManager()
    TM42_HUDIcon.instance = nil
end

function TM42_HUDIcon:refreshState()
    local hotkeyName = TM42.getHotkeyName()
    local readyCount = TM42_UIState.readyCount or 0

    local tooltip = getText("IGUI_TM42_HUD_Tooltip_Title") .. "\n" .. getText("IGUI_TM42_HUD_Tooltip_Hotkey", hotkeyName)
    if readyCount > 0 then
        tooltip = tooltip .. "\n" .. L("Summary_Ready") .. ": " .. tostring(readyCount)
    end
    self.tooltip = tooltip

    if readyCount > 0 then
        self.borderColor = { r = COLORS.success.r, g = COLORS.success.g, b = COLORS.success.b, a = 1 }
    else
        local _, _, mission = getLocalMission()
        local accent = mission and getMissionColor(mission) or { r = 0.33, g = 0.33, b = 0.35 }
        self.borderColor = { r = accent.r * 0.85, g = accent.g * 0.85, b = accent.b * 0.85, a = 1 }
    end

    if not self.image then
        local iconTexture = TM42.getHudIconTexture()
        if iconTexture then
            self:setImage(iconTexture)
            self:forceImageSize(22, 22)
            self.title = ""
        end
    end
end

function TM42_HUDIcon:prerender()
    self:refreshState()

    local x, y = getHudIconAnchor(self.width, 30, 700)
    self:setX(x)
    self:setY(y)

    ISButton.prerender(self)
end

function TM42_HUDIcon:render()
    ISButton.render(self)

    local readyCount = TM42_UIState.readyCount or 0
    if readyCount <= 0 then
        return
    end

    -- Segunda borda (efeito de destaque) + selo vermelho com o numero.
    self:drawRectBorder(-1, -1, self.width + 2, self.height + 2, 0.45, COLORS.success.r, COLORS.success.g, COLORS.success.b)
    local text = tostring(readyCount)
    local badgeWidth = math.max(FONT_HGT_SMALL, measureTextWidth(UIFont.Small, text) + 6)
    local badgeX = self.width - math.floor(badgeWidth * 0.6)
    local badgeY = -math.floor(FONT_HGT_SMALL * 0.4)
    self:drawRect(badgeX, badgeY, badgeWidth, FONT_HGT_SMALL, 1, 0.69, 0.25, 0.20)
    self:drawRectBorder(badgeX, badgeY, badgeWidth, FONT_HGT_SMALL, 1, 0.15, 0.05, 0.04)
    self:drawTextCentre(text, badgeX + math.floor(badgeWidth / 2), badgeY, 1, 1, 1, 1, UIFont.Small)
end

function TM42_HUDIcon:onMouseUp(x, y)
    ISButton.onMouseUp(self, x, y)
    TM42.toggleMissionUI()
end

function TM42_HUDIcon.ensure()
    if not ensureMissionSystemReady(false) then
        return
    end

    if not TM42.shouldShowHudIcon() then
        if TM42_HUDIcon.instance then
            TM42_HUDIcon.instance:close()
        end
        return
    end

    if TM42_HUDIcon.instance and TM42_HUDIcon.instance.javaObject then
        return
    end

    local size = S(36)
    local x, y = getHudIconAnchor(size, 30, 700)
    local button = TM42_HUDIcon:new(x, y, size, size)
    button:initialise()
    button:instantiate()
    button:addToUIManager()

    TM42_HUDIcon.instance = button
end

function TM42_HUDIcon.refresh()
    if not ensureMissionSystemReady(false) then
        if TM42_HUDIcon.instance then
            TM42_HUDIcon.instance:close()
        end
        return
    end

    if not TM42.shouldShowHudIcon() then
        if TM42_HUDIcon.instance then
            TM42_HUDIcon.instance:close()
        end
        return
    end

    if TM42_HUDIcon.instance and TM42_HUDIcon.instance.javaObject then
        TM42_HUDIcon.instance:refreshState()
        return
    end

    TM42_HUDIcon.ensure()
end

-- ===========================================================================
-- Monitor de "pronta para resgatar": alimenta o selo do HUD e dispara o toast
-- quando uma missao ativa passa de "em andamento" para "pronta".
-- ===========================================================================
local readyWatch = { initialized = false, ids = {}, nextCheckAt = 0 }

local function watchReadyMissions()
    local now = nowMs()
    if now < readyWatch.nextCheckAt then
        return
    end
    readyWatch.nextCheckAt = now + 750

    local player = getPlayer()
    if not player or not isLocalPlayerSafe(player) or not ensureMissionSystemReady(false) then
        TM42_UIState.readyCount = 0
        return
    end

    local modData = TM42.getModData(player)
    if not modData then
        TM42_UIState.readyCount = 0
        return
    end

    local count = 0
    local current = {}
    for _, mission in ipairs(TM42.getActiveMissions(modData) or {}) do
        local ready = TM42.isMissionReady(player, mission, modData) == true
        current[mission.id] = ready
        if ready then
            count = count + 1
            if readyWatch.initialized and not readyWatch.ids[mission.id] then
                TM42_Toast.show(mission)
            end
        end
    end

    readyWatch.ids = current
    readyWatch.initialized = true
    TM42_UIState.readyCount = count
end

-- ===========================================================================
-- API publica usada por TM42_Logic / TM42_Joypad
-- ===========================================================================
function TM42.closeMissionUI()
    if TM42_Window.instance and TM42_Window.instance.javaObject then
        TM42_Window.instance:close()
    end

    if TM42_MiniTracker.instance and TM42_MiniTracker.instance.javaObject then
        TM42_MiniTracker.instance:close()
    end
end

function TM42.toggleMissionUI()
    if TM42_Window.instance and TM42_Window.instance.javaObject then
        TM42_Window.instance:close()
        return
    end

    TM42_Window.open()
end

function TM42.refreshUIState()
    if not ensureMissionSystemReady(false) then
        TM42.closeMissionUI()
        if TM42_HUDIcon.instance then
            TM42_HUDIcon.instance:close()
        end
        return
    end

    readyWatch.nextCheckAt = 0
    TM42_HUDIcon.refresh()
    TM42_MiniTracker.refresh()
    TM42_Window.refresh()
end

local function ensureClientUI(playerIndex, player)
    local targetPlayer = player or getPlayer()
    if not targetPlayer then
        return
    end

    if not ensureMissionSystemReady(true) then
        TM42.closeMissionUI()
        if TM42_HUDIcon.instance then
            TM42_HUDIcon.instance:close()
        end
        return
    end

    TM42_HUDIcon.refresh()

    local modData = TM42.getModData(targetPlayer)
    local mission = TM42.getPreferredActiveMission(targetPlayer, modData)
    if mission and not TM42_MiniTracker.instance then
        TM42_MiniTracker.open()
    elseif not mission then
        TM42_MiniTracker.refresh()
    end

    -- Ao entrar no jogo nao dispara toast para missoes que ja estavam prontas.
    readyWatch.initialized = false
    readyWatch.nextCheckAt = 0
end

local function onKeyPressed(key)
    local player = getPlayer()
    if not isLocalPlayerSafe(player) then
        return
    end

    if not ensureMissionSystemReady(false) then
        return
    end

    if isChatFocused() or isSearchFocused() then
        return
    end

    if not TM42.isHotkeyKey(key) then
        return
    end

    TM42.toggleMissionUI()
end

Events.OnGameStart.Add(function()
    ensureClientUI()
end)

Events.OnCreatePlayer.Add(function(playerIndex, player)
    if isLocalPlayerSafe(player) then
        ensureClientUI(playerIndex, player)
    end
end)

Events.OnKeyPressed.Add(onKeyPressed)
Events.OnTick.Add(watchReadyMissions)

-- ===========================================================================
-- Loja (gasta o saldo de moedas) e escolha de recompensa (itens ou moedas)
-- ===========================================================================
TM42_ShopWindow = ISCollapsableWindowJoypad:derive("TM42_ShopWindow")
TM42_ShopWindow.instance = nil
TM42_ShopList = ISScrollingListBox:derive("TM42_ShopList")
TM42_RewardChoice = ISPanel:derive("TM42_RewardChoice")
TM42_RewardChoice.instance = nil

local SHOP_BUY_WIDTH = S(96)
local SHOP_ROW_PADDING = 8

local function getShopRowHeight()
    return math.max(S(32), FONT_HGT_SMALL * 2 + 2) + SHOP_ROW_PADDING * 2
end

local function getPlayerBalance()
    local player = getPlayer()
    local modData = player and TM42.getModData(player) or nil
    return TM42.getWallet(modData)
end

function TM42_ShopList:new(x, y, width, height, owner)
    local o = ISScrollingListBox:new(x, y, width, height)
    setmetatable(o, self)
    self.__index = self
    o.owner = owner
    o.itemheight = getShopRowHeight()
    o.font = UIFont.Small
    o.backgroundColor = { r = 0.035, g = 0.035, b = 0.04, a = 0.96 * getOpacity() }
    o.borderColor = COLORS.line
    o.drawBorder = true
    return o
end

function TM42_ShopList:getButtonRect(rowHeight)
    local cardW = self.width - 12 - 14
    local buttonH = S(28)
    return 6 + cardW - SHOP_BUY_WIDTH - 10, math.floor((rowHeight - buttonH) / 2), SHOP_BUY_WIDTH, buttonH
end

function TM42_ShopList:doDrawItem(y, item, alt)
    local entry = item and item.item or nil
    local rowHeight = self.itemheight
    item.height = rowHeight
    if not entry then return y + rowHeight end

    local balance = self.owner and self.owner.balance or 0
    local affordable = balance >= entry.price
    local cardW = self.width - 12 - 14
    local hover = (self.mouseoverselected == item.index) and not self:isMouseOverScrollBar()
    local fill = hover and COLORS.itemFillHover or COLORS.itemFill
    self:drawRect(6, y + 2, cardW, rowHeight - 4, fill.a, fill.r, fill.g, fill.b)
    self:drawRectBorder(6, y + 2, cardW, rowHeight - 4, 1, COLORS.itemBorder.r, COLORS.itemBorder.g, COLORS.itemBorder.b)
    self:drawRect(6, y + 2, 3, rowHeight - 4, 1, COLORS.accent.r, COLORS.accent.g, COLORS.accent.b)

    local iconSize = rowHeight - SHOP_ROW_PADDING * 2 - 2
    local iconX, iconY = 18, y + 2 + math.floor((rowHeight - 4 - iconSize) / 2)
    self:drawRect(iconX, iconY, iconSize, iconSize, 0.95, 0.11, 0.11, 0.12)
    self:drawRectBorder(iconX, iconY, iconSize, iconSize, 1, 0.23, 0.23, 0.25)
    local texture = getItemTexture(entry.type)
    if texture then
        self:drawTextureScaledAspect(texture, iconX + 3, iconY + 3, iconSize - 6, iconSize - 6, 1, 1, 1, 1)
    end

    local bx, by, bw, bh = self:getButtonRect(rowHeight)
    local textX = iconX + iconSize + 10
    local textW = bx - textX - 10
    local name = TM42.getItemDisplayName and TM42.getItemDisplayName(entry.type) or entry.type
    if entry.count > 1 then
        name = name .. "  x" .. tostring(entry.count)
    end
    self:drawText(fitTextToWidth(UIFont.Small, name, textW), textX, y + 2 + 8, COLORS.textMain.r, COLORS.textMain.g, COLORS.textMain.b, 1, UIFont.Small)
    local priceColor = affordable and COLORS.accent or COLORS.danger
    self:drawText(TM42.formatCoins(entry.price) .. " " .. L("Coins_Unit"), textX, y + 2 + 8 + FONT_HGT_SMALL + 2, priceColor.r, priceColor.g, priceColor.b, 1, UIFont.Small)

    local variantFill = affordable and COLORS.success or COLORS.disabled
    local over = self.buttonHoverIndex == item.index and affordable
    self:drawRect(bx, y + by, bw, bh, 0.96, variantFill.r * (over and 0.48 or 0.30), variantFill.g * (over and 0.48 or 0.30), variantFill.b * (over and 0.48 or 0.30))
    self:drawRectBorder(bx, y + by, bw, bh, 1, variantFill.r, variantFill.g, variantFill.b)
    local label = upperText(L(affordable and "Shop_Buy" or "Shop_NoFunds"))
    local labelColor = affordable and { r = 0.84, g = 0.94, b = 0.78 } or COLORS.textDim
    self:drawTextCentre(fitTextToWidth(UIFont.Small, label, bw - 8), bx + math.floor(bw / 2), y + by + math.floor((bh - FONT_HGT_SMALL) / 2), labelColor.r, labelColor.g, labelColor.b, 1, UIFont.Small)
    return y + rowHeight
end

function TM42_ShopList:getBuyRowAt(x, y)
    if self:isMouseOverScrollBar() then return nil end
    local row = self:rowAt(x, y)
    local listItem = row and self.items[row] or nil
    if not listItem or not listItem.item then return nil end
    local bx, by, bw, bh = self:getButtonRect(self.itemheight)
    local localY = y - self:topOfItem(row)
    if x >= bx and x <= bx + bw and localY >= by and localY <= by + bh then
        return row, listItem.item
    end
    return nil
end

function TM42_ShopList:onMouseMove(dx, dy)
    ISScrollingListBox.onMouseMove(self, dx, dy)
    local row = self:getBuyRowAt(self:getMouseX(), self:getMouseY())
    self.buttonHoverIndex = row
end

function TM42_ShopList:onMouseMoveOutside(dx, dy)
    self.buttonHoverIndex = nil
end

function TM42_ShopList:onMouseDown(x, y)
    local row = self:getBuyRowAt(x, y)
    self.pressedRow = row
    return true
end

function TM42_ShopList:onMouseUp(x, y)
    local row, entry = self:getBuyRowAt(x, y)
    local pressed = self.pressedRow
    self.pressedRow = nil
    if row and row == pressed and entry then
        self.owner:buy(entry)
    end
    return true
end

function TM42_ShopList:onMouseUpOutside(x, y)
    self.pressedRow = nil
end

-- ---------------------------------------------------------------------------
function TM42_ShopWindow:new(x, y, width, height)
    local o = ISCollapsableWindowJoypad:new(x, y, width, height)
    setmetatable(o, self)
    self.__index = self
    o.title = L("Shop_Title")
    o.pin = true
    o.resizable = true
    o.minimumWidth = S(500)
    o.minimumHeight = S(360)
    o.backgroundColor = COLORS.windowBackground
    o.borderColor = COLORS.windowBorder
    o.balance = 0
    o.lastBuyMs = 0
    o.itemSignature = nil
    o.categoryId = TM42_ShopWindow.lastCategory or "all"
    o.searchText = ""
    o.categoryButtons = {}
    o.categorySignature = nil
    o.allEntries = {}
    o.shownCount = 0
    o.filterHeight = 0
    o.relayoutFrames = 6
    o.layoutWidth = -1
    o.layoutHeight = -1
    return o
end

function TM42_ShopWindow:getHeaderHeight()
    return FONT_HGT_MEDIUM + FONT_HGT_SMALL + 20
end

function TM42_ShopWindow:createChildren()
    ISCollapsableWindow.createChildren(self)
    configureMissionWindowChrome(self)

    local listTop = self:titleBarHeight() + self:getHeaderHeight()
    -- Na construcao, getWidth()/getHeight() do motor podem ainda nao refletir o tamanho pedido
    -- (ao reabrir a loja maior, a lista nascia pequena): usa os campos Lua, que ja estao certos.
    local createWidth = math.floor(tonumber(self.width) or self:getWidth())
    local createHeight = math.floor(tonumber(self.height) or self:getHeight())
    self:createList(PAD, listTop, createWidth - PAD * 2,
        math.max(S(80), createHeight - listTop - PAD - self:resizeWidgetHeight()))

    self.searchBox = ISTextEntryBox:new("", PAD, 0, S(200), FONT_HGT_SMALL + 10)
    self.searchBox.font = UIFont.Small
    self.searchBox:initialise()
    self.searchBox:instantiate()
    self.searchBox.placeholderText = L("Shop_Search_Placeholder")
    self.searchBox.backgroundColor = { r = 0.07, g = 0.07, b = 0.08, a = 1 }
    self.searchBox.borderColor = { r = 0.23, g = 0.23, b = 0.25, a = 1 }
    if self.searchBox.setClearButton then
        self.searchBox:setClearButton(true)
    end
    self:addChild(self.searchBox)

    if TM42.isMarketEnabled() then
        self.marketButton = addButton(self, 0, 0, S(100), FONT_HGT_SMALL + 10, upperText(L("Market_Button")), self, TM42_ShopWindow.onMarketPressed, "primary")
    end

    self:applyLayout(true)
    self:refreshItems()
end

function TM42_ShopWindow.onMarketPressed(target, button)
    TM42.toggleMarketUI()
end

function TM42_ShopWindow:applyLayout(force)
    if not self.list then return end
    local width, height = math.floor(self:getWidth()), math.floor(self:getHeight())
    if not force and self.layoutWidth == width and self.layoutHeight == height then return end
    self.layoutWidth, self.layoutHeight = width, height

    local headerTop = self:titleBarHeight()
    local headerHeight = self:getHeaderHeight()
    if self.searchBox then
        local boxHeight = FONT_HGT_SMALL + 10
        local boxWidth = math.max(S(140), math.min(S(240), math.floor(width * 0.4)))
        self.searchBox:setX(width - PAD - 4 - boxWidth)
        self.searchBox:setY(headerTop + math.floor((headerHeight - boxHeight) / 2))
        self.searchBox:setWidth(boxWidth)
        self.searchBox:setHeight(boxHeight)
        if self.marketButton then
            local marketWidth = math.max(S(90), measureTextWidth(UIFont.Small, self.marketButton.title or "") + 24)
            self.marketButton:setWidth(marketWidth)
            self.marketButton:setHeight(boxHeight)
            self.marketButton:setX(self.searchBox:getX() - marketWidth - 8)
            self.marketButton:setY(self.searchBox:getY())
        end
    end

    local barTop = headerTop + headerHeight
    self.filterHeight = self:layoutCategoryButtons(width, barTop)
    local top = barTop + self.filterHeight
    local listWidth = width - PAD * 2
    local listHeight = math.max(S(80), height - top - PAD - self:resizeWidgetHeight())
    self.list:setX(PAD)
    self.list:setY(top)
    self.list:setWidth(listWidth)
    self.list:setHeight(listHeight)
    -- Mudar a largura de uma lista ja criada nao pega direito (ela fica com a largura de
    -- quando nasceu): se divergir, a lista e recriada no tamanho certo (feito em update()).
    local sizeKey = tostring(listWidth) .. "x" .. tostring(listHeight)
    if self.rebuiltFor ~= sizeKey
        and (math.abs(self.list:getWidth() - listWidth) > 1 or math.abs((self.list.width or 0) - listWidth) > 1) then
        self.listRebuild = { x = PAD, y = top, w = listWidth, h = listHeight, key = sizeKey }
    end
end

-- Cria a lista de itens ja com o tamanho final (substitui a anterior, se houver).
function TM42_ShopWindow:createList(x, y, width, height)
    if self.list then
        self:removeChild(self.list)
    end
    self.list = TM42_ShopList:new(x, y, width, height, self)
    self.list.target = self
    initChild(self, self.list)
    self.listRebuild = nil
end

-- Botoes de categoria em linhas que quebram conforme a largura. Devolve a altura usada.
function TM42_ShopWindow:layoutCategoryButtons(width, barTop)
    local buttons = self.categoryButtons or {}
    if #buttons == 0 then
        return 0
    end
    local chipHeight = FONT_HGT_SMALL + 8
    local gap = 6
    local left = PAD + 4
    local right = width - PAD - 4
    local x, row = left, 0
    for _, button in ipairs(buttons) do
        local chipWidth = button.chipWidth or S(60)
        if x + chipWidth > right and x > left then
            x = left
            row = row + 1
        end
        button:setX(x)
        button:setY(barTop + 6 + row * (chipHeight + gap))
        button:setWidth(chipWidth)
        button:setHeight(chipHeight)
        x = x + chipWidth + gap
    end
    return 6 + (row + 1) * (chipHeight + gap) - gap + 6
end

-- Cria os botoes so das categorias que tem item (com contador). Sem botoes quando ha
-- uma unica categoria: nao ha o que filtrar.
function TM42_ShopWindow:rebuildCategoryButtons(counts, total)
    if self.categoryId ~= "all" and (counts[self.categoryId] or 0) == 0 then
        self.categoryId = "all"
    end
    local ids = { "all" }
    for _, id in ipairs(TM42.SHOP_CATEGORIES) do
        if (counts[id] or 0) > 0 then
            ids[#ids + 1] = id
        end
    end
    if #ids <= 2 then
        ids = {}
    end

    local parts = {}
    for _, id in ipairs(ids) do
        parts[#parts + 1] = id .. "=" .. tostring(id == "all" and total or counts[id])
    end
    local signature = table.concat(parts, ",")
    if signature == self.categorySignature then
        return
    end
    self.categorySignature = signature

    for _, button in ipairs(self.categoryButtons) do
        self:removeChild(button)
    end
    self.categoryButtons = {}
    for _, id in ipairs(ids) do
        local title = L("Shop_Cat_" .. id) .. " (" .. tostring(id == "all" and total or counts[id]) .. ")"
        local button = ISButton:new(0, 0, 10, 10, title, self, TM42_ShopWindow.onCategoryPressed)
        button.internal = id
        styleButton(button, id == self.categoryId and "primary" or "default")
        initChild(self, button)
        button.chipWidth = math.max(S(52), measureTextWidth(UIFont.Small, title) + 22)
        self.categoryButtons[#self.categoryButtons + 1] = button
    end
    self:applyLayout(true)
end

function TM42_ShopWindow.onCategoryPressed(target, button)
    if target and button and button.internal then
        target:setCategory(button.internal)
    end
end

function TM42_ShopWindow:setCategory(id)
    if id == self.categoryId then return end
    self.categoryId = id
    TM42_ShopWindow.lastCategory = id
    for _, button in ipairs(self.categoryButtons) do
        styleButton(button, button.internal == id and "primary" or "default")
    end
    self:populateList()
end

-- Monta a lista visivel: categoria escolhida + texto da busca. Em "Todos" os itens
-- ficam agrupados por categoria (a ordem do admin vale dentro de cada grupo).
function TM42_ShopWindow:populateList()
    if not self.list then return end
    self.list:clear()
    local query = string.lower(string.gsub(string.gsub(self.searchText or "", "^%s+", ""), "%s+$", ""))
    local order = {}
    for index, id in ipairs(TM42.SHOP_CATEGORIES) do
        order[id] = index
    end
    local rows = {}
    for position, row in ipairs(self.allEntries or {}) do
        if (self.categoryId == "all" or row.category == self.categoryId)
            and (query == "" or string.find(row.name, query, 1, true)) then
            rows[#rows + 1] = { row = row, position = position }
        end
    end
    if self.categoryId == "all" then
        table.sort(rows, function(a, b)
            local orderA, orderB = order[a.row.category] or 99, order[b.row.category] or 99
            if orderA ~= orderB then
                return orderA < orderB
            end
            return a.position < b.position
        end)
    end
    for _, item in ipairs(rows) do
        self.list:addItem(item.row.entry.type, item.row.entry)
    end
    self.shownCount = #rows
    if self.list.setYScroll then
        self.list:setYScroll(0)
    end
end

function TM42_ShopWindow:refreshItems()
    if not self.list then return end
    local entries, counts, signature = {}, {}, {}
    for _, entry in ipairs(TM42.getShopItems()) do
        local category = TM42.getShopCategory(entry.type)
        local name = TM42.getItemDisplayName and TM42.getItemDisplayName(entry.type) or entry.type
        entries[#entries + 1] = { entry = entry, category = category, name = string.lower(tostring(name)) }
        counts[category] = (counts[category] or 0) + 1
        signature[#signature + 1] = entry.id .. ":" .. entry.price .. ":" .. entry.count
    end
    self.itemSignature = table.concat(signature, "|")
    self.allEntries = entries
    self:rebuildCategoryButtons(counts, #entries)
    self:populateList()
end

function TM42_ShopWindow:update()
    ISCollapsableWindow.update(self)
    self:applyLayout(false)
    -- Ao abrir, o layout feito em createChildren pode nao pegar (a lista fica com a largura
    -- inicial ate redimensionar a janela): reaplica nos primeiros quadros e se o tamanho real
    -- da lista divergir do esperado.
    if self.relayoutFrames and self.relayoutFrames > 0 then
        self.relayoutFrames = self.relayoutFrames - 1
        self:applyLayout(true)
    elseif self.list and math.abs(self.list:getWidth() - (self:getWidth() - PAD * 2)) > 1 then
        self:applyLayout(true)
    end
    if self.listRebuild then
        local box = self.listRebuild
        self.rebuiltFor = box.key  -- uma recriacao por tamanho: evita laco se o motor reportar outro valor
        self.rebuildCount = (self.rebuildCount or 0) + 1
        self:createList(box.x, box.y, box.w, box.h)
        self:populateList()
    end
    self.balance = getPlayerBalance()
    if self.searchBox then
        local text = self.searchBox:getInternalText() or ""
        if text ~= self.searchText then
            self.searchText = text
            self:populateList()
        end
    end
    local signature = {}
    for _, entry in ipairs(TM42.getShopItems()) do
        signature[#signature + 1] = entry.id .. ":" .. entry.price .. ":" .. entry.count
    end
    if table.concat(signature, "|") ~= self.itemSignature then
        self:refreshItems()
    end
end

function TM42_ShopWindow:titleBarHeight()
    return getModTitleBarHeight(self, ISCollapsableWindow.titleBarHeight(self))
end

function TM42_ShopWindow:prerender()
    self:applyLayout(false)
    local title = self.title
    self.title = ""
    ISCollapsableWindow.prerender(self)
    self.title = title

    local titleHeight = self:titleBarHeight()
    self:drawTextCentre(title or "", math.floor((self.width + 1) / 2), math.max(2, math.floor((titleHeight - FONT_HGT_MEDIUM) / 2)), COLORS.textMain.r, COLORS.textMain.g, COLORS.textMain.b, 1, UIFont.Medium)

    local headerHeight = self:getHeaderHeight()
    self:drawRect(1, titleHeight, self.width - 2, headerHeight, COLORS.summaryBackground.a, COLORS.summaryBackground.r, COLORS.summaryBackground.g, COLORS.summaryBackground.b)
    drawHLine(self, 1, titleHeight + headerHeight - 1, self.width - 2, 1)
    self:drawText(upperText(L("Shop_Balance")), PAD + 6, titleHeight + 7, COLORS.textDim.r, COLORS.textDim.g, COLORS.textDim.b, 1, UIFont.Small)
    self:drawText(TM42.formatCoins(self.balance) .. " " .. L("Coins_Unit"), PAD + 6, titleHeight + 7 + FONT_HGT_SMALL + 2, COLORS.accent.r, COLORS.accent.g, COLORS.accent.b, 1, UIFont.Medium)

    local filterHeight = self.filterHeight or 0
    if filterHeight > 0 then
        self:drawRect(1, titleHeight + headerHeight, self.width - 2, filterHeight, COLORS.summaryBackground.a * 0.6, COLORS.summaryBackground.r, COLORS.summaryBackground.g, COLORS.summaryBackground.b)
        drawHLine(self, 1, titleHeight + headerHeight + filterHeight - 1, self.width - 2, 1)
    end

    if self.list and #self.list.items == 0 then
        local messageKey = #(self.allEntries or {}) == 0 and "Shop_Empty" or "Shop_NoResults"
        local lines = wrapText(UIFont.Small, L(messageKey), self.width - PAD * 4, 3)
        drawLines(self, UIFont.Small, lines, PAD * 2, titleHeight + headerHeight + filterHeight + PAD * 2, COLORS.textDim, FONT_HGT_SMALL + 2)
    end
end

function TM42_ShopWindow:buy(entry)
    local now = nowMs()
    if now - (self.lastBuyMs or 0) < 400 then return end
    if getPlayerBalance() < entry.price then return end
    self.lastBuyMs = now
    TM42.BuyShopItem(entry.id)
end

function TM42_ShopWindow:close()
    TM42_ShopWindow.lastX = math.floor(self:getX())
    TM42_ShopWindow.lastY = math.floor(self:getY())
    TM42_ShopWindow.lastWidth = math.floor(self:getWidth())
    TM42_ShopWindow.lastHeight = math.floor(self:getHeight())
    TM42_ShopWindow.instance = nil
    if self.searchBox and self.searchBox.unfocus then
        self.searchBox:unfocus()
    end
    ISCollapsableWindow.close(self)
end

function TM42.openShopUI()
    if not TM42.ShopEnabled then return end
    if TM42_ShopWindow.instance then
        TM42_ShopWindow.instance:bringToTop()
        return
    end
    local screenWidth, screenHeight = getCore():getScreenWidth(), getCore():getScreenHeight()
    local width = TM42_ShopWindow.lastWidth or math.min(S(620), screenWidth - 40)
    local height = TM42_ShopWindow.lastHeight or math.min(S(520), screenHeight - 40)
    local x = TM42_ShopWindow.lastX or math.floor((screenWidth - width) / 2)
    local y = TM42_ShopWindow.lastY or math.floor((screenHeight - height) / 2)
    local window = TM42_ShopWindow:new(x, y, width, height)
    window:initialise()
    window:instantiate()
    window:addToUIManager()
    window:setVisible(true)
    window:bringToTop()
    window:applyLayout(true)
    TM42_ShopWindow.instance = window
end

function TM42.toggleShopUI()
    if TM42_ShopWindow.instance then
        TM42_ShopWindow.instance:close()
    else
        TM42.openShopUI()
    end
end

function TM42.refreshShopUI(args)
    if TM42_ShopWindow.instance then
        TM42_ShopWindow.instance:refreshItems()
    end
    if TM42.refreshShopConfigUI then
        TM42.refreshShopConfigUI(args)
    end
end

-- ---------------------------------------------------------------------------
-- Escolha da recompensa: itens ou moedas
-- ---------------------------------------------------------------------------
-- Texto de cada opcao (para a linha descritiva e o botao).
local function choiceInfo(mission, kind)
    if kind == "items" then
        local text = TM42.getMissionRewardText and TM42.getMissionRewardText(mission, true) or ""
        return L("Choice_Items_Label", text), COLORS.successText
    elseif kind == "coins" then
        return L("Choice_Coins_Label", TM42.formatCoins(mission.coins or 0)), COLORS.accent
    end
    local perk, amount = TM42.getMissionXp(mission)
    return L("Choice_Xp_Label", tostring(amount), TM42.getPerkDisplayName(perk)), COLORS.successText
end

local function choiceButtonText(mission, kind, count)
    if kind == "items" then
        return upperText(count > 2 and L("Choice_Items_Short") or L("Choice_Items"))
    elseif kind == "coins" then
        local amount = TM42.formatCoins(mission.coins or 0)
        return upperText(count > 2 and L("Choice_Coins_Short", amount) or L("Choice_Coins", amount))
    end
    local _, xp = TM42.getMissionXp(mission)
    return upperText(count > 2 and L("Choice_Xp_Short", tostring(xp)) or L("Choice_Xp", tostring(xp)))
end

function TM42_RewardChoice:new(mission)
    local plan = TM42.getRewardPlan(mission)
    local width = S(plan.choices and #plan.choices > 2 and 520 or 420)
    local height = S(190)
    local screenWidth, screenHeight = getCore():getScreenWidth(), getCore():getScreenHeight()
    local o = ISPanel:new(math.floor((screenWidth - width) / 2), math.floor((screenHeight - height) / 2), width, height)
    setmetatable(o, self)
    self.__index = self
    o.backgroundColor = COLORS.windowBackground
    o.borderColor = COLORS.windowBorder
    o.mission = mission
    o.plan = plan
    o.moveWithMouse = true
    return o
end

function TM42_RewardChoice:createChildren()
    local choices = self.plan.choices
    local count = #choices
    local gap = PAD
    local buttonWidth = math.floor((self.width - PAD * 2 - gap * (count - 1)) / count)
    local buttonY = self.height - PAD - 34
    self.choiceButtons = {}
    local styles = { items = "primary", coins = "success", xp = "primary" }
    for index, kind in ipairs(choices) do
        local callback = function(box) box:choose(kind) end
        self.choiceButtons[index] = addButton(self, PAD + (index - 1) * (buttonWidth + gap), buttonY, buttonWidth, 34,
            choiceButtonText(self.mission, kind, count), self, callback, styles[kind] or "primary")
    end
    self.cancelButton = addButton(self, self.width - PAD - S(26), 4, S(22), S(22), "x", self, TM42_RewardChoice.onCancel, "subtle")
end

function TM42_RewardChoice:prerender()
    ISPanel.prerender(self)
    self:drawText(L("Choice_Title"), PAD, PAD, COLORS.textMain.r, COLORS.textMain.g, COLORS.textMain.b, 1, UIFont.Medium)
    local y = PAD + FONT_HGT_MEDIUM + 8
    local textWidth = self.width - PAD * 2
    -- O que o jogador recebe de qualquer jeito (fora da escolha).
    if #self.plan.always > 0 then
        local parts = {}
        for _, kind in ipairs(self.plan.always) do
            if kind == "items" then
                parts[#parts + 1] = TM42.getMissionRewardText(self.mission, true)
            elseif kind == "coins" then
                parts[#parts + 1] = TM42.formatCoins(self.mission.coins or 0) .. " " .. L("Coins_Unit")
            else
                parts[#parts + 1] = TM42.getXpRewardText(self.mission) or ""
            end
        end
        local lines = wrapText(UIFont.Small, L("Choice_Always_Label", table.concat(parts, ", ")), textWidth, 2)
        drawLines(self, UIFont.Small, lines, PAD, y, COLORS.textDim, FONT_HGT_SMALL + 2)
        y = y + #lines * (FONT_HGT_SMALL + 2) + 4
    end
    for _, kind in ipairs(self.plan.choices) do
        local text, color = choiceInfo(self.mission, kind)
        local lines = wrapText(UIFont.Small, text, textWidth, 3)
        drawLines(self, UIFont.Small, lines, PAD, y, color, FONT_HGT_SMALL + 2)
        y = y + #lines * (FONT_HGT_SMALL + 2) + 4
    end
end

function TM42_RewardChoice:closeBox()
    self:setVisible(false)
    self:removeFromUIManager()
    if TM42_RewardChoice.instance == self then
        TM42_RewardChoice.instance = nil
    end
end

function TM42_RewardChoice:choose(kind)
    local missionID = self.mission.id
    self:closeBox()
    TM42.ClaimReward(missionID, kind)
end

function TM42_RewardChoice.onCancel(box)
    box:closeBox()
end

function TM42_RewardChoice.open(mission)
    if TM42_RewardChoice.instance then
        TM42_RewardChoice.instance:closeBox()
    end
    local box = TM42_RewardChoice:new(mission)
    box:initialise()
    box:instantiate()
    box:addToUIManager()
    box:setAlwaysOnTop(true)
    box:bringToTop()
    TM42_RewardChoice.instance = box
end

-- ===========================================================================
-- Enviar moedas: transferencia entre jogadores online (servidor valida, cobra a
-- taxa e faz a troca). A janela so pede o envio e mostra o resultado.
-- ===========================================================================
TM42_TransferWindow = ISCollapsableWindowJoypad:derive("TM42_TransferWindow")
TM42_TransferWindow.instance = nil
TM42_TransferList = ISScrollingListBox:derive("TM42_TransferList")

local TRANSFER_CHIPS = { 10, 50, 100, 500 }
local TRANSFER_ROW_HEIGHT = FONT_HGT_SMALL + 14

local function getTransferBalance()
    local player = getPlayer()
    local modData = player and TM42.getModData(player) or nil
    return TM42.getWallet(modData)
end

-- Nomes dos outros jogadores online (sem o proprio), em ordem alfabetica.
local function getOtherOnlineNames()
    local names = {}
    local me = getPlayer()
    local myName = me and me.getUsername and me:getUsername() or nil
    local list = getOnlinePlayers and getOnlinePlayers() or nil
    if list and list.size then
        for index = 0, list:size() - 1 do
            local other = list:get(index)
            local name = other and other.getUsername and other:getUsername() or nil
            if name and name ~= "" and name ~= myName then
                names[#names + 1] = name
            end
        end
    end
    table.sort(names, function(a, b) return string.lower(a) < string.lower(b) end)
    return names
end

-- Segundos que faltam para poder enviar de novo (0 = liberado).
local function getTransferWaitSeconds()
    local untilMs = TM42.transferCooldownUntil or 0
    local left = untilMs - nowMs()
    if left <= 0 then return 0 end
    return math.ceil(left / 1000)
end

local function parseAmount(entry)
    local text = entry and entry.getInternalText and entry:getInternalText() or ""
    text = string.gsub(tostring(text or ""), "[^%d]", "")
    if text == "" or #text > 10 then return 0 end
    return math.floor(tonumber(text) or 0)
end

-- ---------------------------------------------------------------------------
function TM42_TransferList:new(x, y, width, height, owner)
    local o = ISScrollingListBox:new(x, y, width, height)
    setmetatable(o, self)
    self.__index = self
    o.owner = owner
    o.itemheight = TRANSFER_ROW_HEIGHT + 4
    o.font = UIFont.Small
    o.backgroundColor = { r = 0.035, g = 0.035, b = 0.04, a = 0.96 * getOpacity() }
    o.borderColor = COLORS.line
    o.drawBorder = true
    return o
end

function TM42_TransferList:doDrawItem(y, item, alt)
    local name = item and item.item or nil
    local rowHeight = self.itemheight
    item.height = rowHeight
    if not name then return y + rowHeight end

    local selected = self.owner and self.owner.selectedName == name
    local hover = (self.mouseoverselected == item.index) and not self:isMouseOverScrollBar()
    local fill = selected and COLORS.itemFillSelected or (hover and COLORS.itemFillHover or COLORS.itemFill)
    local border = selected and COLORS.itemBorderSelected or COLORS.itemBorder
    local cardW = self.width - 12 - 14
    self:drawRect(6, y + 2, cardW, rowHeight - 4, fill.a, fill.r, fill.g, fill.b)
    self:drawRectBorder(6, y + 2, cardW, rowHeight - 4, 1, border.r, border.g, border.b)

    local dot = math.max(6, math.floor(FONT_HGT_SMALL / 2))
    local dotY = y + 2 + math.floor((rowHeight - 4 - dot) / 2)
    self:drawRect(16, dotY, dot, dot, 1, COLORS.success.r, COLORS.success.g, COLORS.success.b)

    local tag = L(selected and "Transfer_Selected" or "Transfer_Online")
    local tagColor = selected and COLORS.accent or COLORS.textDim
    local tagW = measureTextWidth(UIFont.Small, tag)
    local textY = y + 2 + math.floor((rowHeight - 4 - FONT_HGT_SMALL) / 2)
    local nameX = 16 + dot + 8
    self:drawText(fitTextToWidth(UIFont.Small, name, cardW - nameX - tagW - 24), nameX, textY, COLORS.textMain.r, COLORS.textMain.g, COLORS.textMain.b, 1, UIFont.Small)
    self:drawText(tag, 6 + cardW - tagW - 10, textY, tagColor.r, tagColor.g, tagColor.b, 1, UIFont.Small)
    return y + rowHeight
end

function TM42_TransferList:onMouseDown(x, y)
    if self:isMouseOverScrollBar() then
        return ISScrollingListBox.onMouseDown(self, x, y)
    end
    local row = self:rowAt(x, y)
    local listItem = row and self.items[row] or nil
    if listItem and listItem.item and self.owner then
        self.owner:selectName(listItem.item)
    end
    return true
end

-- ---------------------------------------------------------------------------
function TM42_TransferWindow:new(x, y, width, height)
    local o = ISCollapsableWindowJoypad:new(x, y, width, height)
    setmetatable(o, self)
    self.__index = self
    o.title = L("Transfer_Title")
    o.pin = true
    o.resizable = true
    o.backgroundColor = COLORS.windowBackground
    o.borderColor = COLORS.windowBorder
    o.balance = 0
    o.selectedName = nil
    o.names = {}
    o.namesSignature = nil
    o.lastNamesMs = 0
    o.sending = false
    o.sendingSince = 0
    o.statusText = nil
    o.statusColor = nil
    o.layoutWidth = -1
    o.layoutHeight = -1
    o.layout = nil
    return o
end

function TM42_TransferWindow:titleBarHeight()
    return getModTitleBarHeight(self, ISCollapsableWindow.titleBarHeight(self))
end

function TM42_TransferWindow:getHeaderHeight()
    return FONT_HGT_MEDIUM + FONT_HGT_SMALL + 20
end

local function getChipWidth(label)
    return measureTextWidth(UIFont.Small, label) + S(18)
end

-- Largura minima para o campo de valor e todos os atalhos ficarem na mesma linha.
local function getTransferMinWidth()
    local total = PAD * 2 + S(110) + 10
    for _, value in ipairs(TRANSFER_CHIPS) do
        total = total + getChipWidth("+" .. value) + 6
    end
    total = total + getChipWidth(upperText(L("Transfer_All")))
    return math.max(S(460), total + 4)
end

function TM42_TransferWindow:createChildren()
    ISCollapsableWindow.createChildren(self)
    configureMissionWindowChrome(self)

    self.searchBox = ISTextEntryBox:new("", 0, 0, 100, FONT_HGT_SMALL + 10)
    self.searchBox.font = UIFont.Small
    self.searchBox:initialise()
    self.searchBox:instantiate()
    self.searchBox.placeholderText = L("Transfer_Search")
    self.searchBox.backgroundColor = { r = 0.07, g = 0.07, b = 0.08, a = 1 }
    self.searchBox.borderColor = { r = 0.23, g = 0.23, b = 0.25, a = 1 }
    if self.searchBox.setClearButton then self.searchBox:setClearButton(true) end
    self:addChild(self.searchBox)

    self.list = TM42_TransferList:new(PAD, 0, 300, 100, self)
    self.list.target = self
    initChild(self, self.list)

    self.amountBox = ISTextEntryBox:new("", 0, 0, S(110), FONT_HGT_SMALL + 10)
    self.amountBox.font = UIFont.Small
    self.amountBox:initialise()
    self.amountBox:instantiate()
    self.amountBox.backgroundColor = { r = 0.025, g = 0.026, b = 0.029, a = 1 }
    self.amountBox.borderColor = { r = 0.23, g = 0.23, b = 0.25, a = 1 }
    if self.amountBox.setOnlyNumbers then self.amountBox:setOnlyNumbers(true) end
    if self.amountBox.setMaxTextLength then self.amountBox:setMaxTextLength(10) end
    self:addChild(self.amountBox)

    self.chips = {}
    for _, value in ipairs(TRANSFER_CHIPS) do
        local label = "+" .. value
        local chip = addButton(self, 0, 0, getChipWidth(label), FONT_HGT_SMALL + 10, label, self, TM42_TransferWindow.onChip, "default")
        chip.chipValue = value
        self.chips[#self.chips + 1] = chip
    end
    local allLabel = upperText(L("Transfer_All"))
    local allChip = addButton(self, 0, 0, getChipWidth(allLabel), FONT_HGT_SMALL + 10, allLabel, self, TM42_TransferWindow.onChip, "default")
    allChip.chipValue = "all"
    self.chips[#self.chips + 1] = allChip

    self.cancelButton = addButton(self, 0, 0, S(110), S(34), upperText(L("Btn_Cancel")), self, TM42_TransferWindow.onCancel, "default")
    self.sendButton = addButton(self, 0, 0, S(180), S(34), upperText(L("Btn_SendCoins")), self, TM42_TransferWindow.onSend, "primary")

    self.minimumWidth = getTransferMinWidth()
    local noteLines = 3
    self.minimumHeight = self:titleBarHeight() + self:getHeaderHeight() + PAD
        + (FONT_HGT_SMALL + 6) + S(100) + PAD
        + (FONT_HGT_SMALL + 6) + (FONT_HGT_SMALL + 10) + PAD
        + (FONT_HGT_SMALL + 6) * 4 + PAD * 2 + PAD
        + (FONT_HGT_SMALL + 2) * (1 + noteLines) + PAD
        + S(34) + PAD + 12

    self:applyLayout(true)
    self:refreshNames(true)
end

function TM42_TransferWindow:getNoteLines(width)
    local note = L("Transfer_FeeNote", TM42.TRANSFER_FEE_PERCENT) .. " " .. L("Transfer_CooldownNote", TM42.TRANSFER_COOLDOWN_SECONDS)
    return wrapText(UIFont.Small, note, width - PAD * 2 - 4, 3)
end

function TM42_TransferWindow:applyLayout(force)
    if not self.list or not self.sendButton then return end
    local width, height = math.floor(self:getWidth()), math.floor(self:getHeight())
    if not force and self.layoutWidth == width and self.layoutHeight == height then return end
    self.layoutWidth, self.layoutHeight = width, height

    local titleH = self:titleBarHeight()
    local headerH = self:getHeaderHeight()
    local entryH = FONT_HGT_SMALL + 10
    local btnH = S(34)
    local lineH = FONT_HGT_SMALL + 2
    local rowH = FONT_HGT_SMALL + 6
    local noteLines = self:getNoteLines(width)
    local resizeH = self:resizeWidgetHeight()

    -- Cabecalho: saldo a esquerda, busca a direita.
    local searchW = math.max(S(150), math.min(S(240), math.floor(width * 0.42)))
    self.searchBox:setX(width - PAD - searchW)
    self.searchBox:setY(titleH + math.floor((headerH - entryH) / 2))
    self.searchBox:setWidth(searchW)
    self.searchBox:setHeight(entryH)

    -- De baixo para cima.
    local buttonY = height - resizeH - PAD - btnH
    local noteH = lineH * (1 + #noteLines)
    local noteY = buttonY - PAD - noteH
    local summaryH = rowH * 4 + PAD * 2
    local summaryY = noteY - PAD - summaryH
    local amountY = summaryY - PAD - entryH
    local amountLabelY = amountY - rowH
    local listLabelY = titleH + headerH + PAD
    local listY = listLabelY + rowH
    local listH = math.max(S(60), amountLabelY - PAD - listY)

    self.list:setX(PAD)
    self.list:setY(listY)
    self.list:setWidth(width - PAD * 2)
    self.list:setHeight(listH)

    self.amountBox:setX(PAD)
    self.amountBox:setY(amountY)
    self.amountBox:setWidth(S(110))
    self.amountBox:setHeight(entryH)
    local cx = PAD + S(110) + 10
    for _, chip in ipairs(self.chips) do
        chip:setX(cx)
        chip:setY(amountY)
        chip:setHeight(entryH)
        cx = cx + chip:getWidth() + 6
    end

    -- Botoes: [Cancelar] [Enviar] alinhados a direita.
    local cancelW = S(110)
    local sendW = math.max(S(150), math.min(S(210), width - PAD * 3 - cancelW))
    self.sendButton:setWidth(sendW)
    self.sendButton:setX(width - PAD - sendW)
    self.sendButton:setY(buttonY)
    self.sendButton:setHeight(btnH)
    self.cancelButton:setWidth(cancelW)
    self.cancelButton:setX(self.sendButton:getX() - 10 - cancelW)
    self.cancelButton:setY(buttonY)
    self.cancelButton:setHeight(btnH)

    self.layout = {
        titleH = titleH, headerH = headerH, listLabelY = listLabelY, amountLabelY = amountLabelY,
        summaryY = summaryY, summaryH = summaryH, noteY = noteY, noteLines = noteLines,
        lineH = lineH, rowH = rowH
    }
end

function TM42_TransferWindow:refreshNames(force)
    local now = nowMs()
    if not force and now - (self.lastNamesMs or 0) < 1000 then return end
    self.lastNamesMs = now

    local filter = string.lower(tostring(self.searchBox and self.searchBox:getInternalText() or ""))
    local all = getOtherOnlineNames()
    local shown = {}
    local selectedStillOnline = false
    for _, name in ipairs(all) do
        if name == self.selectedName then selectedStillOnline = true end
        if filter == "" or string.find(string.lower(name), filter, 1, true) then
            shown[#shown + 1] = name
        end
    end
    if self.selectedName and not selectedStillOnline then
        self.selectedName = nil
    end
    self.totalOnline = #all

    local signature = table.concat(shown, "|") .. "#" .. filter
    if signature ~= self.namesSignature then
        self.namesSignature = signature
        self.list:clear()
        for _, name in ipairs(shown) do
            self.list:addItem(name, name)
        end
    end
end

function TM42_TransferWindow:selectName(name)
    self.selectedName = name
    self.statusText = nil
end

function TM42_TransferWindow:canSend()
    local amount = parseAmount(self.amountBox)
    if not self.selectedName then return false, "no_target" end
    if amount < TM42.TRANSFER_MIN_AMOUNT then return false, "invalid_amount" end
    if amount > self.balance then return false, "insufficient" end
    if getTransferWaitSeconds() > 0 then return false, "cooldown" end
    if self.sending then return false, "sending" end
    return true
end

function TM42_TransferWindow:update()
    ISCollapsableWindow.update(self)
    self:applyLayout(false)
    self.balance = getTransferBalance()
    self:refreshNames(false)
    if self.sending and nowMs() - (self.sendingSince or 0) > 6000 then
        self.sending = false
    end

    local wait = getTransferWaitSeconds()
    local label
    if self.sending then
        label = L("Transfer_Sending")
    elseif wait > 0 then
        label = upperText(L("Transfer_Wait", "@@")):gsub("@@", wait .. "s")
    else
        label = upperText(L("Btn_SendCoins"))
    end
    if self.sending then label = upperText(label) end
    if self.sendButton.title ~= label then
        self.sendButton:setTitle(label)
    end
    self.sendButton:setEnable(self:canSend() == true)
end

function TM42_TransferWindow:prerender()
    self:applyLayout(false)
    local title = self.title
    self.title = ""
    ISCollapsableWindow.prerender(self)
    self.title = title

    local lay = self.layout
    if not lay then return end
    local titleH = lay.titleH
    self:drawTextCentre(title or "", math.floor((self.width + 1) / 2), math.max(2, math.floor((titleH - FONT_HGT_MEDIUM) / 2)), COLORS.textMain.r, COLORS.textMain.g, COLORS.textMain.b, 1, UIFont.Medium)

    -- Faixa do saldo.
    self:drawRect(1, titleH, self.width - 2, lay.headerH, COLORS.summaryBackground.a, COLORS.summaryBackground.r, COLORS.summaryBackground.g, COLORS.summaryBackground.b)
    drawHLine(self, 1, titleH + lay.headerH - 1, self.width - 2, 1)
    self:drawText(upperText(L("Transfer_Balance")), PAD + 6, titleH + 7, COLORS.textDim.r, COLORS.textDim.g, COLORS.textDim.b, 1, UIFont.Small)
    self:drawText(TM42.formatCoins(self.balance), PAD + 6, titleH + 7 + FONT_HGT_SMALL + 2, COLORS.accent.r, COLORS.accent.g, COLORS.accent.b, 1, UIFont.Medium)

    -- Titulos das secoes.
    self:drawText(upperText(L("Transfer_To")), PAD + 2, lay.listLabelY, COLORS.textDim.r, COLORS.textDim.g, COLORS.textDim.b, 1, UIFont.Small)
    self:drawText(upperText(L("Transfer_Amount")), PAD + 2, lay.amountLabelY, COLORS.textDim.r, COLORS.textDim.g, COLORS.textDim.b, 1, UIFont.Small)

    -- Lista vazia.
    if #self.list.items == 0 then
        local key = (self.totalOnline or 0) > 0 and "Transfer_NoMatch" or "Transfer_NoPlayers"
        local lines = wrapText(UIFont.Small, L(key), self.width - PAD * 4, 3)
        drawLines(self, UIFont.Small, lines, PAD * 2, self.list:getY() + PAD, COLORS.textDim, FONT_HGT_SMALL + 2)
    end

    -- Resumo do envio.
    local amount = parseAmount(self.amountBox)
    local fee, net = TM42.calcTransfer(amount)
    local after = self.balance - amount
    local x0, x1 = PAD + PAD, self.width - PAD - PAD
    self:drawRect(PAD, lay.summaryY, self.width - PAD * 2, lay.summaryH, COLORS.sectionBackground.a, COLORS.sectionBackground.r, COLORS.sectionBackground.g, COLORS.sectionBackground.b)
    self:drawRectBorder(PAD, lay.summaryY, self.width - PAD * 2, lay.summaryH, 1, COLORS.sectionBorder.r, COLORS.sectionBorder.g, COLORS.sectionBorder.b)

    local rowY = lay.summaryY + PAD
    local function summaryRow(label, value, color)
        self:drawText(fitTextToWidth(UIFont.Small, label, x1 - x0 - measureTextWidth(UIFont.Small, value) - 12), x0, rowY, COLORS.textBody.r, COLORS.textBody.g, COLORS.textBody.b, 1, UIFont.Small)
        self:drawTextRight(value, x1, rowY, color.r, color.g, color.b, 1, UIFont.Small)
        rowY = rowY + lay.rowH
    end
    local who = self.selectedName or L("Transfer_Someone")
    summaryRow(L("Transfer_YouSend"), TM42.formatCoins(amount), COLORS.textMain)
    summaryRow(L("Transfer_Fee"), TM42.formatCoins(fee) .. "  (" .. TM42.TRANSFER_FEE_PERCENT .. "%)", fee > 0 and COLORS.accent or COLORS.textDim)
    summaryRow(L("Transfer_Receives", who), TM42.formatCoins(net), COLORS.successText)
    drawHLine(self, x0, rowY - 2, x1 - x0, 1)
    local afterColor = after < 0 and COLORS.danger or COLORS.textMain
    summaryRow(L("Transfer_After"), after < 0 and ("-" .. TM42.formatCoins(-after)) or TM42.formatCoins(after), afterColor)

    -- Status (resultado/aviso) e notas fixas.
    local y = lay.noteY
    local statusText, statusColor = self.statusText, self.statusColor
    if not statusText then
        local _, reason = self:canSend()
        local wait = getTransferWaitSeconds()
        if reason == "cooldown" then
            statusText, statusColor = L("Transfer_Err_cooldown", wait), COLORS.accent
        elseif reason == "insufficient" and amount > 0 then
            statusText, statusColor = L("Transfer_Err_insufficient"), COLORS.danger
        elseif reason == "invalid_amount" and amount > 0 then
            statusText, statusColor = L("Transfer_Err_invalid_amount", TM42.TRANSFER_MIN_AMOUNT), COLORS.danger
        end
    end
    if statusText then
        self:drawText(fitTextToWidth(UIFont.Small, statusText, self.width - PAD * 2 - 4), PAD + 2, y, statusColor.r, statusColor.g, statusColor.b, 1, UIFont.Small)
    end
    y = y + lay.lineH
    drawLines(self, UIFont.Small, lay.noteLines, PAD + 2, y, COLORS.textDim, lay.lineH)
end

function TM42_TransferWindow.onChip(window, button)
    local value = button and button.chipValue
    if not value then return end
    local current = parseAmount(window.amountBox)
    local balance = getTransferBalance()
    local result
    if value == "all" then
        result = balance
    else
        result = math.min(balance, current + value)
    end
    window.amountBox:setText(tostring(math.max(0, result)))
    window.statusText = nil
end

function TM42_TransferWindow.onSend(window)
    local ok = window:canSend()
    if not ok then return end
    local amount = parseAmount(window.amountBox)
    window.sending = true
    window.sendingSince = nowMs()
    window.statusText = nil
    TM42.sendCoins(window.selectedName, amount)
end

function TM42_TransferWindow.onCancel(window)
    window:close()
end

-- Resposta do servidor (chamada pela logica).
function TM42_TransferWindow:onResult(args)
    self.sending = false
    if args and args.ok then
        self.statusText = L("Transfer_Ok", TM42.formatCoins(args.amount or 0), tostring(args.to or ""), TM42.formatCoins(args.fee or 0))
        self.statusColor = COLORS.successText
        self.amountBox:setText("")
        return
    end
    local reason = args and args.reason or "unknown"
    local key = "Transfer_Err_" .. tostring(reason)
    local text = L(key, reason == "cooldown" and (args and args.wait or TM42.TRANSFER_COOLDOWN_SECONDS) or TM42.TRANSFER_MIN_AMOUNT)
    if text == key then text = L("Transfer_Err_unknown") end
    self.statusText = text
    self.statusColor = COLORS.danger
end

function TM42.onTransferResult(args)
    local window = TM42_TransferWindow.instance
    if window then window:onResult(args) end
end

function TM42_TransferWindow:close()
    TM42_TransferWindow.lastX = math.floor(self:getX())
    TM42_TransferWindow.lastY = math.floor(self:getY())
    TM42_TransferWindow.lastWidth = math.floor(self:getWidth())
    TM42_TransferWindow.lastHeight = math.floor(self:getHeight())
    TM42_TransferWindow.instance = nil
    ISCollapsableWindow.close(self)
end

function TM42.openTransferUI()
    if TM42_TransferWindow.instance then
        TM42_TransferWindow.instance:bringToTop()
        return
    end
    local screenWidth, screenHeight = getCore():getScreenWidth(), getCore():getScreenHeight()
    local minWidth = getTransferMinWidth()
    local width = math.min(TM42_TransferWindow.lastWidth or math.max(S(520), minWidth), screenWidth - 40)
    local height = math.min(TM42_TransferWindow.lastHeight or S(600), screenHeight - 40)
    local x = TM42_TransferWindow.lastX or math.floor((screenWidth - width) / 2)
    local y = TM42_TransferWindow.lastY or math.floor((screenHeight - height) / 2)
    local window = TM42_TransferWindow:new(x, y, width, height)
    window:initialise()
    window:instantiate()
    window:addToUIManager()
    window:setVisible(true)
    window:bringToTop()
    TM42_TransferWindow.instance = window
end

function TM42.toggleTransferUI()
    if TM42_TransferWindow.instance then
        TM42_TransferWindow.instance:close()
    else
        TM42.openTransferUI()
    end
end

-- ---------------------------------------------------------------------------
-- Mercado entre jogadores (P2P): comprar, anunciar e cancelar. O servidor valida tudo; esta janela
-- so mostra os anuncios (TM42.MarketState) e envia pedidos (TM42.marketBuy/Post/Cancel).
-- ---------------------------------------------------------------------------
TM42_MarketWindow = ISCollapsableWindowJoypad:derive("TM42_MarketWindow")
TM42_MarketWindow.instance = nil
TM42_MarketList = ISScrollingListBox:derive("TM42_MarketList")

TM42.MarketState = TM42.MarketState or {
    listings = {},
    orders = {},
    fee = TM42.MARKET_DEFAULT_FEE,
    maxPerPlayer = TM42.MARKET_DEFAULT_PER_PLAYER,
    version = -1,
    loaded = false,
    stamp = 0
}

function TM42_MarketWindow.marketNotify(tone, text)
    local player = getPlayer()
    if not player or not text or text == "" then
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
        end
    end
end

function TM42_MarketWindow.itemName(fullType)
    return TM42.getItemDisplayName and TM42.getItemDisplayName(fullType) or fullType
end

function TM42_MarketWindow.errorText(reason)
    local key = "Market_Err_" .. tostring(reason)
    if not UI_TEXT[key] then
        key = "Market_Err_unknown"
    end
    return L(key)
end

-- ---------------------------------------------------------------------------
-- Detalhes do item (guardados no anuncio) em uma linha: condicao, usos, comida, furos e liquido.
local function formatItemInfo(info)
    if type(info) ~= "table" then
        return ""
    end
    local parts = {}
    if info.cond then
        parts[#parts + 1] = L("Info_Cond", info.cond)
    end
    if type(info.uses) == "table" then
        parts[#parts + 1] = L("Info_Uses", info.uses.now or 0, info.uses.max or 0)
    elseif info.charge then
        parts[#parts + 1] = L("Info_Charge", info.charge)
    end
    if type(info.food) == "table" then
        local state = info.food.state
        parts[#parts + 1] = L(state == "rotten" and "Info_Rotten" or (state == "stale" and "Info_Stale" or "Info_Fresh"))
        if info.food.portion then
            parts[#parts + 1] = L("Info_Portion", info.food.portion)
        end
        if info.food.burnt then
            parts[#parts + 1] = L("Info_Burnt")
        elseif info.food.cooked then
            parts[#parts + 1] = L("Info_Cooked")
        end
    end
    if info.holes ~= nil then
        parts[#parts + 1] = L("Info_Holes", info.holes)
        parts[#parts + 1] = L("Info_Patches", info.patches or 0)
    end
    if type(info.fluid) == "table" then
        parts[#parts + 1] = L("Info_Fluid", info.fluid.name or L("Info_FluidPlain"), info.fluid.amount or 0, info.fluid.cap or 0)
    end
    return table.concat(parts, "  |  ")
end

function TM42_MarketList:new(x, y, width, height, owner)
    local o = ISScrollingListBox:new(x, y, width, height)
    setmetatable(o, self)
    self.__index = self
    o.owner = owner
    o.itemheight = getShopRowHeight() + FONT_HGT_SMALL + 2
    o.font = UIFont.Small
    o.backgroundColor = { r = 0.035, g = 0.035, b = 0.04, a = 0.96 * getOpacity() }
    o.borderColor = COLORS.line
    o.drawBorder = true
    return o
end

-- Botoes da linha (so na aba "Minhas ofertas"): Cancelar e, nos pedidos com itens guardados, Coletar.
function TM42_MarketList:getButtonRects(entry, rowHeight)
    local cardW = self.width - 12 - 14
    local buttonH = S(28)
    local buttonW = S(104)
    local by = math.floor((rowHeight - buttonH) / 2)
    local right = 6 + cardW - 10
    local rects = { { id = "cancel", x = right - buttonW, y = by, w = buttonW, h = buttonH } }
    if entry and entry.kind == "order" and (entry.stock or 0) > 0 then
        rects[#rects + 1] = { id = "collect", x = right - buttonW * 2 - 6, y = by, w = buttonW, h = buttonH }
    end
    return rects
end

local function marketEachText(entry)
    local unit = entry.unit or entry.price or 0
    local count = entry.count or 1
    if count > 1 then
        return L("Market_PriceEachTotal", TM42.formatCoins(unit), TM42.formatCoins(entry.price or unit * count))
    end
    return L("Market_PriceEach", TM42.formatCoins(unit))
end

function TM42_MarketList:doDrawItem(y, item, alt)
    local entry = item and item.item or nil
    local rowHeight = self.itemheight
    item.height = rowHeight
    if not entry then return y + rowHeight end

    local owner = self.owner
    local mode = owner.mode
    local cardW = self.width - 12 - 14
    local selected = false
    if mode == "sell" or mode == "request" then
        selected = owner.selectedType == entry.type
    elseif mode == "buy" or mode == "orders" then
        selected = owner.selectedId ~= nil and owner.selectedId == entry.id
    end
    local hover = (self.mouseoverselected == item.index) and not self:isMouseOverScrollBar()
    local fill = selected and COLORS.itemFillSelected or (hover and COLORS.itemFillHover or COLORS.itemFill)
    local border = selected and COLORS.itemBorderSelected or COLORS.itemBorder
    self:drawRect(6, y + 2, cardW, rowHeight - 4, fill.a, fill.r, fill.g, fill.b)
    self:drawRectBorder(6, y + 2, cardW, rowHeight - 4, 1, border.r, border.g, border.b)
    self:drawRect(6, y + 2, 3, rowHeight - 4, 1, COLORS.accent.r, COLORS.accent.g, COLORS.accent.b)

    local iconSize = rowHeight - SHOP_ROW_PADDING * 2 - 2
    local iconX, iconY = 18, y + 2 + math.floor((rowHeight - 4 - iconSize) / 2)
    self:drawRect(iconX, iconY, iconSize, iconSize, 0.95, 0.11, 0.11, 0.12)
    self:drawRectBorder(iconX, iconY, iconSize, iconSize, 1, 0.23, 0.23, 0.25)
    local texture = getItemTexture(entry.type)
    if texture then
        self:drawTextureScaledAspect(texture, iconX + 3, iconY + 3, iconSize - 6, iconSize - 6, 1, 1, 1, 1)
    end

    local rects = mode == "mine" and self:getButtonRects(entry, rowHeight) or nil
    local textRight = 6 + cardW
    if rects then
        for _, rect in ipairs(rects) do
            textRight = math.min(textRight, rect.x)
        end
    end
    local textX = iconX + iconSize + 10
    local textW = textRight - textX - 10
    local name = TM42_MarketWindow.itemName(entry.type)
    if mode ~= "sell" then
        local shown = entry.kind == "order" and entry.remaining or entry.count
        if (shown or 1) > 1 then
            name = name .. "  x" .. tostring(shown)
        end
    end
    self:drawText(fitTextToWidth(UIFont.Small, name, textW), textX, y + 2 + 8, COLORS.textMain.r, COLORS.textMain.g, COLORS.textMain.b, 1, UIFont.Small)

    local unit = entry.unit or entry.price or 0
    local line2, color2
    if mode == "buy" then
        color2 = (owner.balance or 0) >= unit and COLORS.accent or COLORS.danger
        line2 = marketEachText(entry) .. "  -  " .. L("Market_Seller", entry.seller or "?")
    elseif mode == "orders" then
        color2 = COLORS.accent
        line2 = L("Market_OrderLine", entry.remaining or 0, TM42.formatCoins(unit), entry.buyer or "?")
    elseif mode == "mine" then
        color2 = COLORS.accent
        if entry.kind == "order" then
            line2 = L("Market_OrderMineLine", entry.remaining or 0, TM42.formatCoins(unit), entry.stock or 0)
        else
            line2 = marketEachText(entry)
        end
    elseif mode == "request" then
        color2 = COLORS.accent
        line2 = marketEachText(entry) .. "  -  " .. L("Market_Seller", entry.seller or "?")
    else
        color2 = COLORS.textDim
        line2 = L("Market_Have", entry.count or 0)
    end
    self:drawText(fitTextToWidth(UIFont.Small, line2, textW), textX, y + 2 + 8 + FONT_HGT_SMALL + 2, color2.r, color2.g, color2.b, 1, UIFont.Small)

    local detailText = ""
    if entry.kind == "order" then
        if mode == "orders" then
            detailText = L("Market_Have", (owner.haveByType and owner.haveByType[entry.type]) or 0)
        end
    else
        detailText = formatItemInfo(entry.info)
    end
    if detailText ~= "" then
        self:drawText(fitTextToWidth(UIFont.Small, detailText, textW), textX, y + 2 + 8 + (FONT_HGT_SMALL + 2) * 2, COLORS.textDim.r, COLORS.textDim.g, COLORS.textDim.b, 1, UIFont.Small)
    end

    if rects then
        for _, rect in ipairs(rects) do
            local base = rect.id == "collect" and COLORS.success or COLORS.danger
            local label = upperText(L(rect.id == "collect" and "Market_Collect" or "Market_Cancel"))
            local over = self.buttonHoverIndex == item.index and self.buttonHoverId == rect.id
            self:drawRect(rect.x, y + rect.y, rect.w, rect.h, 0.96, base.r * (over and 0.48 or 0.30), base.g * (over and 0.48 or 0.30), base.b * (over and 0.48 or 0.30))
            self:drawRectBorder(rect.x, y + rect.y, rect.w, rect.h, 1, base.r, base.g, base.b)
            self:drawTextCentre(fitTextToWidth(UIFont.Small, label, rect.w - 8), rect.x + math.floor(rect.w / 2), y + rect.y + math.floor((rect.h - FONT_HGT_SMALL) / 2), 0.90, 0.90, 0.86, 1, UIFont.Small)
        end
    end
    return y + rowHeight
end

-- Linha e botao sob o mouse (so na aba "Minhas ofertas").
function TM42_MarketList:getButtonAt(x, y)
    if self.owner.mode ~= "mine" or self:isMouseOverScrollBar() then return nil end
    local row = self:rowAt(x, y)
    local listItem = row and self.items[row] or nil
    if not listItem or not listItem.item then return nil end
    local localY = y - self:topOfItem(row)
    for _, rect in ipairs(self:getButtonRects(listItem.item, self.itemheight)) do
        if x >= rect.x and x <= rect.x + rect.w and localY >= rect.y and localY <= rect.y + rect.h then
            return row, listItem.item, rect.id
        end
    end
    return nil
end

function TM42_MarketList:onMouseMove(dx, dy)
    ISScrollingListBox.onMouseMove(self, dx, dy)
    local row, entry, buttonId = self:getButtonAt(self:getMouseX(), self:getMouseY())
    self.buttonHoverIndex = row
    self.buttonHoverId = buttonId
end

function TM42_MarketList:onMouseMoveOutside(dx, dy)
    self.buttonHoverIndex = nil
    self.buttonHoverId = nil
end

function TM42_MarketList:onMouseDown(x, y)
    if self:isMouseOverScrollBar() then
        return ISScrollingListBox.onMouseDown(self, x, y)
    end
    local row, entry, buttonId = self:getButtonAt(x, y)
    self.pressedRow = row
    self.pressedButton = buttonId
    return true
end

function TM42_MarketList:onMouseUp(x, y)
    if self:isMouseOverScrollBar() then
        return ISScrollingListBox.onMouseUp(self, x, y)
    end
    if self.owner.mode ~= "mine" then
        local selectedRow = self:rowAt(x, y)
        local listItem = selectedRow and self.items[selectedRow] or nil
        if listItem and listItem.item then
            self.owner:selectEntry(listItem.item)
        end
        return true
    end
    local row, entry, buttonId = self:getButtonAt(x, y)
    local pressed, pressedButton = self.pressedRow, self.pressedButton
    self.pressedRow = nil
    self.pressedButton = nil
    if row and row == pressed and buttonId == pressedButton and entry then
        self.owner:rowAction(entry, buttonId)
    end
    return true
end

function TM42_MarketList:onMouseUpOutside(x, y)
    self.pressedRow = nil
    self.pressedButton = nil
end

-- ---------------------------------------------------------------------------
function TM42_MarketWindow:new(x, y, width, height)
    local o = ISCollapsableWindowJoypad:new(x, y, width, height)
    setmetatable(o, self)
    self.__index = self
    o.title = L("Market_Title")
    o.pin = true
    o.resizable = true
    o.minimumWidth = S(580)
    o.minimumHeight = S(430)
    o.backgroundColor = COLORS.windowBackground
    o.borderColor = COLORS.windowBorder
    o.balance = 0
    o.mode = TM42_MarketWindow.lastMode or "buy"
    o.searchText = ""
    o.categoryId = TM42_MarketWindow.lastCategory or "all"
    o.rows = {}
    o.inventory = {}
    o.haveByType = {}
    o.inventorySignature = ""
    o.lastInventoryMs = 0
    o.selectedType = nil
    o.selectedId = nil
    o.statusText = nil
    o.statusColor = nil
    o.statusUntil = 0
    o.lastActionMs = 0
    o.lastRequestMs = 0
    o.rowStamp = -1
    o.layoutKey = ""
    o.noteLines = {}
    o.formTop = 0
    o.relayoutFrames = 6
    return o
end

function TM42_MarketWindow:titleBarHeight()
    return getModTitleBarHeight(self, ISCollapsableWindow.titleBarHeight(self))
end

function TM42_MarketWindow:getHeaderHeight()
    return FONT_HGT_MEDIUM + FONT_HGT_SMALL + 20
end

local function makeMarketEntry(window, placeholder, onlyNumbers, maxLength)
    local box = ISTextEntryBox:new("", 0, 0, S(120), FONT_HGT_SMALL + 10)
    box.font = UIFont.Small
    box:initialise()
    box:instantiate()
    if placeholder then box.placeholderText = placeholder end
    box.backgroundColor = { r = 0.07, g = 0.07, b = 0.08, a = 1 }
    box.borderColor = { r = 0.23, g = 0.23, b = 0.25, a = 1 }
    if onlyNumbers and box.setOnlyNumbers then box:setOnlyNumbers(true) end
    if maxLength and box.setMaxTextLength then box:setMaxTextLength(maxLength) end
    window:addChild(box)
    return box
end

local MARKET_TAB_ORDER = { "buy", "orders", "sell", "request", "mine" }
local MARKET_TAB_LABELS = {
    buy = "Market_TabBuy", orders = "Market_TabOrders", sell = "Market_TabSell",
    request = "Market_TabRequest", mine = "Market_TabMine"
}
local MARKET_ACTION_LABELS = {
    buy = "Shop_Buy", orders = "Market_Sell", sell = "Market_Post", request = "Market_PostOrder"
}

function TM42_MarketWindow:createChildren()
    ISCollapsableWindow.createChildren(self)
    configureMissionWindowChrome(self)

    self.tabButtons = {}
    for _, id in ipairs(MARKET_TAB_ORDER) do
        local button = addButton(self, 0, 0, S(110), FONT_HGT_SMALL + 10, upperText(L(MARKET_TAB_LABELS[id])), self, TM42_MarketWindow.onTabPressed, "default")
        button.tabId = id
        self.tabButtons[#self.tabButtons + 1] = button
    end

    self.searchBox = makeMarketEntry(self, L("Shop_Search_Placeholder"), false, nil)
    if self.searchBox.setClearButton then
        self.searchBox:setClearButton(true)
    end
    self.categoryButton = addButton(self, 0, 0, S(150), FONT_HGT_SMALL + 10, "", self, TM42_MarketWindow.onCategoryPressed, "default")
    self.qtyBox = makeMarketEntry(self, nil, true, 3)
    self.priceBox = makeMarketEntry(self, nil, true, 9)
    self.pickButton = addButton(self, 0, 0, S(120), FONT_HGT_SMALL + 10, upperText(L("Market_PickItemBtn")), self, TM42_MarketWindow.onPickPressed, "default")
    self.postButton = addButton(self, 0, 0, S(150), FONT_HGT_SMALL + 14, upperText(L("Market_Post")), self, TM42_MarketWindow.onPostPressed, "primary")

    self:updateCategoryTitle()
    self:setMode(self.mode)
end

function TM42_MarketWindow.onTabPressed(target, button)
    target:setMode(button.tabId)
end

function TM42_MarketWindow.onPostPressed(target, button)
    target:post()
end

function TM42_MarketWindow.onPickPressed(target, button)
    if not TM42_ItemPicker or not TM42_ItemPicker.open then return end
    TM42_ItemPicker.open({
        title = L("Market_PickTitle"),
        single = true,
        initial = {},
        onConfirm = function(list)
            if list and list[1] and list[1].type then
                target.selectedType = tostring(list[1].type)
                if parseAmount(target.qtyBox) < 1 then
                    target.qtyBox:setText("1")
                end
            end
        end
    })
end

-- Categorias do filtro: "Todos" + as mesmas da loja.
function TM42_MarketWindow:categoryIds()
    local ids = { "all" }
    for _, id in ipairs(TM42.SHOP_CATEGORIES or {}) do
        ids[#ids + 1] = id
    end
    return ids
end

function TM42_MarketWindow.onCategoryPressed(target, button)
    local ids = target:categoryIds()
    local index = 1
    for position, id in ipairs(ids) do
        if id == target.categoryId then
            index = position
        end
    end
    target:setCategory(ids[(index % #ids) + 1])
end

function TM42_MarketWindow:updateCategoryTitle()
    if not self.categoryButton then return end
    local title = L("Market_Cat", L("Shop_Cat_" .. tostring(self.categoryId or "all")))
    self.categoryButton:setTitle(title)
    self.categoryTitleWidth = measureTextWidth(UIFont.Small, title)
end

function TM42_MarketWindow:setCategory(id)
    self.categoryId = id
    TM42_MarketWindow.lastCategory = id
    self:updateCategoryTitle()
    self.layoutKey = ""
    self:applyLayout(true)
    self:refreshRows()
end

function TM42_MarketWindow:setMode(mode)
    if self.mode ~= mode then
        self.selectedId = nil
        self.selectedType = nil
    end
    self.mode = mode
    TM42_MarketWindow.lastMode = mode
    for _, button in ipairs(self.tabButtons or {}) do
        styleButton(button, button.tabId == mode and "primary" or "default")
    end
    if MARKET_ACTION_LABELS[mode] and self.postButton then
        self.postButton:setTitle(upperText(L(MARKET_ACTION_LABELS[mode])))
    end
    self.layoutKey = ""
    self:applyLayout(true)
    if mode == "sell" or mode == "orders" then
        self:refreshInventory(true)
    end
    self:refreshRows()
end

function TM42_MarketWindow:setStatus(text, tone)
    self.statusText = text
    self.statusColor = tone == "good" and COLORS.success or COLORS.danger
    self.statusUntil = nowMs() + 7000
end

function TM42_MarketWindow:applyLayout(force)
    if not self.postButton then return end
    local width = math.floor(tonumber(self.width) or self:getWidth())
    local height = math.floor(tonumber(self.height) or self:getHeight())
    local mode = self.mode
    local key = tostring(width) .. "x" .. tostring(height) .. mode .. tostring(self.categoryId)
    if not force and key == self.layoutKey then return end
    self.layoutKey = key

    local titleH = self:titleBarHeight()
    local headerH = self:getHeaderHeight()
    local entryH = FONT_HGT_SMALL + 10
    local lineH = FONT_HGT_SMALL + 2
    local resizeH = self:resizeWidgetHeight()
    local filtering = mode == "buy" or mode == "orders" or mode == "request"

    local searchW = math.max(S(110), math.min(S(200), math.floor(width * 0.3)))
    local searchX = width - PAD - 4 - searchW
    local headerY = titleH + math.floor((headerH - entryH) / 2)
    self.searchBox:setX(searchX)
    self.searchBox:setY(headerY)
    self.searchBox:setWidth(searchW)
    self.searchBox:setHeight(entryH)
    self.searchBox:setVisible(filtering)
    local catW = math.min(S(210), math.max(S(120), (self.categoryTitleWidth or S(100)) + 24))
    self.categoryButton:setX(searchX - 6 - catW)
    self.categoryButton:setY(headerY)
    self.categoryButton:setWidth(catW)
    self.categoryButton:setHeight(entryH)
    self.categoryButton:setVisible(filtering)

    local tabsY = titleH + headerH + 8
    local tabX = PAD
    for _, button in ipairs(self.tabButtons) do
        local tabW = measureTextWidth(UIFont.Small, button.title or "") + 24
        button:setX(tabX)
        button:setY(tabsY)
        button:setWidth(tabW)
        button:setHeight(entryH)
        tabX = tabX + tabW + 4
    end
    self.tabsEnd = tabX

    self.noteLines = wrapText(UIFont.Small, L("Market_FeeNote", TM42.MarketState.fee or TM42.getMarketFeePercent()), width - PAD * 2 - 4, 3)
    self.noteTop = tabsY + entryH + 6
    local listTop = self.noteTop + #self.noteLines * lineH + 6

    local hasForm = mode ~= "mine"
    local formH = 0
    if hasForm then
        formH = lineH + 2 + entryH + 8 + lineH * 2 + PAD
    end
    local listHeight = math.max(S(70), height - listTop - PAD - resizeH - formH)
    self.listTop = listTop
    self:createList(PAD, listTop, width - PAD * 2, listHeight)

    self.formTop = listTop + listHeight + PAD
    local priced = mode == "sell" or mode == "request"
    self.qtyBox:setX(PAD)
    self.qtyBox:setY(self.formTop + lineH + 2)
    self.qtyBox:setWidth(S(90))
    self.qtyBox:setHeight(entryH)
    self.qtyBox:setVisible(hasForm)
    self.priceBox:setX(PAD + S(110))
    self.priceBox:setY(self.formTop + lineH + 2)
    self.priceBox:setWidth(S(150))
    self.priceBox:setHeight(entryH)
    self.priceBox:setVisible(priced)
    local postW = math.max(S(130), measureTextWidth(UIFont.Small, self.postButton.title or "") + 28)
    self.postButton:setWidth(postW)
    self.postButton:setHeight(entryH + 6)
    self.postButton:setX(width - PAD - postW)
    self.postButton:setY(self.formTop + lineH + 2 - 3)
    self.postButton:setVisible(hasForm)
    local pickX = PAD + S(110) + S(150) + 10
    self.pickButton:setX(pickX)
    self.pickButton:setY(self.formTop + lineH + 2)
    self.pickButton:setWidth(math.max(S(70), math.min(S(140), width - PAD - postW - 10 - pickX)))
    self.pickButton:setHeight(entryH)
    self.pickButton:setVisible(mode == "request")
end

-- Cria a lista ja com o tamanho final (mudar a largura de uma lista existente nao pega direito).
function TM42_MarketWindow:createList(x, y, width, height)
    local scroll = 0
    if self.list then
        scroll = self.list.getYScroll and self.list:getYScroll() or 0
        self:removeChild(self.list)
    end
    self.list = TM42_MarketList:new(x, y, width, height, self)
    self.list.target = self
    initChild(self, self.list)
    self:populateList()
    if scroll ~= 0 and self.list.setYScroll then
        self.list:setYScroll(scroll)
    end
end

-- Texto da busca e categoria escolhida.
function TM42_MarketWindow:matchesFilter(itemType)
    if self.categoryId and self.categoryId ~= "all" and TM42.getShopCategory and TM42.getShopCategory(itemType) ~= self.categoryId then
        return false
    end
    local query = string.lower(string.gsub(string.gsub(self.searchText or "", "^%s+", ""), "%s+$", ""))
    if query ~= "" and not string.find(string.lower(tostring(TM42_MarketWindow.itemName(itemType))), query, 1, true) then
        return false
    end
    return true
end

function TM42_MarketWindow:buildRows()
    local rows = {}
    local mode = self.mode
    local state = TM42.MarketState
    if mode == "sell" then
        for _, group in ipairs(self.inventory or {}) do
            rows[#rows + 1] = group
        end
    elseif mode == "mine" then
        for _, listing in ipairs(state.listings or {}) do
            if listing.mine == true then
                rows[#rows + 1] = listing
            end
        end
        for _, order in ipairs(state.orders or {}) do
            if order.mine == true then
                rows[#rows + 1] = order
            end
        end
    elseif mode == "orders" then
        for _, order in ipairs(state.orders or {}) do
            if order.mine ~= true and (order.remaining or 0) > 0 and self:matchesFilter(order.type) then
                rows[#rows + 1] = order
            end
        end
    else
        -- "buy" mostra os anuncios dos outros; "request" mostra todos, so como referencia de precos.
        for _, listing in ipairs(state.listings or {}) do
            if (mode == "request" or listing.mine ~= true) and self:matchesFilter(listing.type) then
                rows[#rows + 1] = listing
            end
        end
    end
    return rows
end

function TM42_MarketWindow:populateList()
    if not self.list then return end
    self.rows = self:buildRows()
    self.list:clear()
    local stillThere = false
    for _, row in ipairs(self.rows) do
        self.list:addItem(tostring(row.type), row)
        if self.selectedId ~= nil and row.id == self.selectedId then
            stillThere = true
        end
    end
    if (self.mode == "buy" or self.mode == "orders") and self.selectedId ~= nil and not stillThere then
        self.selectedId = nil
    end
end

function TM42_MarketWindow:refreshRows()
    local scroll = self.list and self.list.getYScroll and self.list:getYScroll() or 0
    self:populateList()
    if scroll ~= 0 and self.list and self.list.setYScroll then
        self.list:setYScroll(scroll)
    end
end

-- Itens do inventario que podem ser anunciados/vendidos (varre o inventario a cada ~1,5 s so nas abas que usam).
function TM42_MarketWindow:refreshInventory(force)
    local now = nowMs()
    if not force and now - (self.lastInventoryMs or 0) < 1500 then return end
    self.lastInventoryMs = now
    local groups = TM42.getListableInventory and TM42.getListableInventory(getPlayer()) or {}
    local parts = {}
    local have = {}
    local stillThere = false
    for _, group in ipairs(groups) do
        parts[#parts + 1] = group.type .. ":" .. tostring(group.count)
        have[group.type] = group.count
        if group.type == self.selectedType then
            stillThere = true
        end
    end
    if not stillThere and self.mode == "sell" then
        self.selectedType = nil
    end
    local signature = table.concat(parts, "|")
    if signature ~= self.inventorySignature then
        self.inventorySignature = signature
        self.inventory = groups
        self.haveByType = have
        if self.mode == "sell" or self.mode == "orders" then
            self:refreshRows()
        end
    end
end

function TM42_MarketWindow:selectEntry(entry)
    local mode = self.mode
    if mode == "sell" then
        self.selectedType = entry.type
        local qty = parseAmount(self.qtyBox)
        if qty < 1 or qty > (entry.count or 1) then
            self.qtyBox:setText("1")
        end
    elseif mode == "request" then
        self.selectedType = entry.type
        if parseAmount(self.qtyBox) < 1 then
            self.qtyBox:setText("1")
        end
    elseif mode == "buy" or mode == "orders" then
        self.selectedId = entry.id
        local limit = entry.kind == "order" and entry.remaining or entry.count
        local qty = parseAmount(self.qtyBox)
        if qty < 1 or qty > (limit or 1) then
            self.qtyBox:setText("1")
        end
    end
end

function TM42_MarketWindow:getSelectedEntry()
    if self.selectedId == nil then return nil end
    for _, row in ipairs(self.rows or {}) do
        if row.id == self.selectedId then
            return row
        end
    end
    return nil
end

-- Botoes Cancelar / Coletar da aba "Minhas ofertas".
function TM42_MarketWindow:rowAction(entry, buttonId)
    local now = nowMs()
    if now - (self.lastActionMs or 0) < 600 then return end
    self.lastActionMs = now
    local sent
    if buttonId == "collect" then
        sent = TM42.marketOrderCollect(entry.id)
    elseif entry.kind == "order" then
        sent = TM42.marketOrderCancel(entry.id)
    else
        sent = TM42.marketCancel(entry.id)
    end
    if not sent then
        self:setStatus(TM42_MarketWindow.errorText("unknown"), "bad")
    end
end

-- Botao principal do formulario: depende da aba (comprar, vender para pedido, anunciar, fazer pedido).
function TM42_MarketWindow:post()
    local now = nowMs()
    if now - (self.lastActionMs or 0) < 600 then return end
    local mode = self.mode
    local qty = parseAmount(self.qtyBox)
    local sent = nil

    if mode == "buy" then
        local entry = self:getSelectedEntry()
        if not entry then
            self:setStatus(L("Market_SelectListing"), "bad")
            return
        end
        if qty < 1 or qty > (entry.count or 1) then
            self:setStatus(TM42_MarketWindow.errorText("invalid_count"), "bad")
            return
        end
        if (self.balance or 0) < (entry.unit or entry.price or 0) * qty then
            self:setStatus(TM42_MarketWindow.errorText("insufficient"), "bad")
            return
        end
        self.lastActionMs = now
        sent = TM42.marketBuy(entry.id, qty)
    elseif mode == "orders" then
        local entry = self:getSelectedEntry()
        if not entry then
            self:setStatus(L("Market_SelectOrder"), "bad")
            return
        end
        if qty < 1 or qty > (entry.remaining or 1) then
            self:setStatus(TM42_MarketWindow.errorText("invalid_count"), "bad")
            return
        end
        if qty > ((self.haveByType and self.haveByType[entry.type]) or 0) then
            self:setStatus(TM42_MarketWindow.errorText("not_enough"), "bad")
            return
        end
        self.lastActionMs = now
        sent = TM42.marketOrderFill(entry.id, qty)
    elseif mode == "sell" then
        if not self.selectedType then
            self:setStatus(L("Market_PickItem"), "bad")
            return
        end
        local have = 0
        for _, group in ipairs(self.inventory or {}) do
            if group.type == self.selectedType then
                have = group.count
            end
        end
        local price = parseAmount(self.priceBox)
        if qty < 1 or qty > have then
            self:setStatus(TM42_MarketWindow.errorText("invalid_count"), "bad")
            return
        end
        if price < 1 then
            self:setStatus(TM42_MarketWindow.errorText("invalid_price"), "bad")
            return
        end
        self.lastActionMs = now
        sent = TM42.marketPost(self.selectedType, qty, price)
    elseif mode == "request" then
        if not self.selectedType then
            self:setStatus(L("Market_PickRequestItem"), "bad")
            return
        end
        local price = parseAmount(self.priceBox)
        if qty < 1 or qty > TM42.MARKET_MAX_COUNT then
            self:setStatus(TM42_MarketWindow.errorText("invalid_count"), "bad")
            return
        end
        if price < 1 then
            self:setStatus(TM42_MarketWindow.errorText("invalid_price"), "bad")
            return
        end
        if (self.balance or 0) < qty * price then
            self:setStatus(TM42_MarketWindow.errorText("insufficient"), "bad")
            return
        end
        self.lastActionMs = now
        sent = TM42.marketOrderPost(self.selectedType, qty, price)
    else
        return
    end
    if not sent then
        self:setStatus(TM42_MarketWindow.errorText("unknown"), "bad")
    end
end

-- Resumo (uma ou duas linhas) abaixo dos campos do formulario.
function TM42_MarketWindow:summaryLine()
    local mode = self.mode
    local qty = parseAmount(self.qtyBox)
    local fmt = TM42.formatCoins
    if mode == "buy" then
        local entry = self:getSelectedEntry()
        if not entry then return L("Market_SelectListing"), COLORS.textDim end
        if qty < 1 or qty > (entry.count or 1) then return L("Market_Err_invalid_count"), COLORS.textDim end
        local cost = (entry.unit or entry.price or 0) * qty
        return L("Market_BuySummary", TM42_MarketWindow.itemName(entry.type), qty, fmt(cost)),
            (self.balance or 0) >= cost and COLORS.accent or COLORS.danger
    elseif mode == "orders" then
        local entry = self:getSelectedEntry()
        if not entry then return L("Market_SelectOrder"), COLORS.textDim end
        if qty < 1 or qty > (entry.remaining or 1) then return L("Market_Err_invalid_count"), COLORS.textDim end
        if qty > ((self.haveByType and self.haveByType[entry.type]) or 0) then return L("Market_Err_not_enough"), COLORS.danger end
        local gross = (entry.unit or 0) * qty
        local fee, net = TM42.calcMarketFee(gross)
        return L("Market_FillSummary", TM42_MarketWindow.itemName(entry.type), qty, fmt(net), fmt(fee)), COLORS.accent
    end
    local price = parseAmount(self.priceBox)
    if not self.selectedType then
        return L(mode == "request" and "Market_PickRequestItem" or "Market_PickItem"), COLORS.textDim
    end
    if price < 1 then return L("Market_Err_invalid_price"), COLORS.textDim end
    local total = qty * price
    local name = TM42_MarketWindow.itemName(self.selectedType)
    if mode == "request" then
        return L("Market_OrderSummary", name, qty, fmt(total)), (self.balance or 0) >= total and COLORS.accent or COLORS.danger
    end
    local fee, net = TM42.calcMarketFee(total)
    return name .. " x" .. tostring(qty) .. "  -  " .. L("Market_YouGet", fmt(net), fmt(fee)), COLORS.accent
end

function TM42_MarketWindow:update()
    ISCollapsableWindow.update(self)
    self:applyLayout(false)
    if self.relayoutFrames and self.relayoutFrames > 0 then
        self.relayoutFrames = self.relayoutFrames - 1
        self:applyLayout(true)
    end
    self.balance = getPlayerBalance()
    local state = TM42.MarketState
    local now = nowMs()
    if isClient() and ((not state.loaded and now - self.lastRequestMs > 2500) or now - self.lastRequestMs > 30000) then
        self.lastRequestMs = now
        TM42.marketRequest()
    end
    if (self.mode == "buy" or self.mode == "orders" or self.mode == "request") and self.searchBox then
        local text = self.searchBox:getInternalText() or ""
        if text ~= self.searchText then
            self.searchText = text
            self:refreshRows()
        end
    end
    if self.mode == "sell" or self.mode == "orders" then
        self:refreshInventory(false)
    end
    if self.rowStamp ~= state.stamp then
        self.rowStamp = state.stamp
        self:refreshRows()
    end
end

function TM42_MarketWindow:prerender()
    self:applyLayout(false)
    local title = self.title
    self.title = ""
    ISCollapsableWindow.prerender(self)
    self.title = title

    local titleHeight = self:titleBarHeight()
    self:drawTextCentre(title or "", math.floor((self.width + 1) / 2), math.max(2, math.floor((titleHeight - FONT_HGT_MEDIUM) / 2)), COLORS.textMain.r, COLORS.textMain.g, COLORS.textMain.b, 1, UIFont.Medium)

    local headerHeight = self:getHeaderHeight()
    self:drawRect(1, titleHeight, self.width - 2, headerHeight, COLORS.summaryBackground.a, COLORS.summaryBackground.r, COLORS.summaryBackground.g, COLORS.summaryBackground.b)
    drawHLine(self, 1, titleHeight + headerHeight - 1, self.width - 2, 1)
    self:drawText(upperText(L("Market_Balance")), PAD + 6, titleHeight + 7, COLORS.textDim.r, COLORS.textDim.g, COLORS.textDim.b, 1, UIFont.Small)
    self:drawText(TM42.formatCoins(self.balance) .. " " .. L("Coins_Unit"), PAD + 6, titleHeight + 7 + FONT_HGT_SMALL + 2, COLORS.accent.r, COLORS.accent.g, COLORS.accent.b, 1, UIFont.Medium)

    local lineH = FONT_HGT_SMALL + 2
    -- Aviso da taxa, abaixo das abas.
    drawLines(self, UIFont.Small, self.noteLines or {}, PAD + 2, self.noteTop or 0, COLORS.textDim, lineH)

    -- Resultado da ultima acao, a direita das abas.
    if self.statusText and nowMs() < (self.statusUntil or 0) then
        local room = self.width - (self.tabsEnd or 0) - PAD * 2
        if room > S(60) then
            local text = fitTextToWidth(UIFont.Small, self.statusText, room)
            local color = self.statusColor or COLORS.textMain
            self:drawTextRight(text, self.width - PAD - 4, titleHeight + headerHeight + 8 + 5, color.r, color.g, color.b, 1, UIFont.Small)
        end
    end

    -- Mensagem de lista vazia.
    if self.list and #self.list.items == 0 then
        local messageKey
        if not isClient() then
            messageKey = "Market_SoloOnly"
        elseif self.mode ~= "sell" and not TM42.MarketState.loaded then
            messageKey = "Market_Loading"
        elseif self.mode == "buy" then
            messageKey = "Market_EmptyBuy"
        elseif self.mode == "orders" then
            messageKey = "Market_EmptyOrders"
        elseif self.mode == "request" then
            messageKey = "Market_EmptyRequest"
        elseif self.mode == "mine" then
            messageKey = "Market_EmptyMine"
        else
            messageKey = "Market_EmptySell"
        end
        local lines = wrapText(UIFont.Small, L(messageKey), self.width - PAD * 4, 4)
        drawLines(self, UIFont.Small, lines, PAD * 2, (self.listTop or 0) + PAD, COLORS.textDim, lineH)
    end

    -- Formulario (todas as abas, menos "Minhas ofertas").
    if self.mode ~= "mine" then
        local formTop = self.formTop or 0
        self:drawText(L("Market_Qty"), PAD, formTop, COLORS.textDim.r, COLORS.textDim.g, COLORS.textDim.b, 1, UIFont.Small)
        if self.mode == "sell" or self.mode == "request" then
            self:drawText(L("Market_Price"), PAD + S(110), formTop, COLORS.textDim.r, COLORS.textDim.g, COLORS.textDim.b, 1, UIFont.Small)
        end
        local summaryY = formTop + lineH + 2 + (FONT_HGT_SMALL + 10) + 8
        local text, color = self:summaryLine()
        local lines = wrapText(UIFont.Small, text, self.width - PAD * 2 - 4, 2)
        drawLines(self, UIFont.Small, lines, PAD + 2, summaryY, color, lineH)
    end
end

function TM42_MarketWindow:close()
    TM42_MarketWindow.lastX = math.floor(self:getX())
    TM42_MarketWindow.lastY = math.floor(self:getY())
    TM42_MarketWindow.lastWidth = math.floor(self:getWidth())
    TM42_MarketWindow.lastHeight = math.floor(self:getHeight())
    TM42_MarketWindow.instance = nil
    for _, box in ipairs({ self.searchBox, self.qtyBox, self.priceBox }) do
        if box and box.unfocus then
            box:unfocus()
        end
    end
    ISCollapsableWindow.close(self)
end

function TM42.openMarketUI()
    if not TM42.isMarketEnabled() then return end
    if TM42_MarketWindow.instance then
        TM42_MarketWindow.instance:bringToTop()
        return
    end
    local screenWidth, screenHeight = getCore():getScreenWidth(), getCore():getScreenHeight()
    local width = math.min(TM42_MarketWindow.lastWidth or S(680), screenWidth - 40)
    local height = math.min(TM42_MarketWindow.lastHeight or S(560), screenHeight - 40)
    local x = TM42_MarketWindow.lastX or math.floor((screenWidth - width) / 2)
    local y = TM42_MarketWindow.lastY or math.floor((screenHeight - height) / 2)
    local window = TM42_MarketWindow:new(x, y, width, height)
    window:initialise()
    window:instantiate()
    window:addToUIManager()
    window:setVisible(true)
    window:bringToTop()
    TM42_MarketWindow.instance = window
end

function TM42.toggleMarketUI()
    if TM42_MarketWindow.instance then
        TM42_MarketWindow.instance:close()
    else
        TM42.openMarketUI()
    end
end

-- Respostas do servidor (chamado por TM42_Logic).
function TM42.onMarketCommand(command, args)
    local state = TM42.MarketState
    local window = TM42_MarketWindow.instance
    if command == "MarketData" then
        state.listings = args.listings or {}
        for _, listing in ipairs(state.listings) do
            listing.kind = "listing"
        end
        state.orders = args.orders or {}
        for _, order in ipairs(state.orders) do
            order.kind = "order"
        end
        state.fee = tonumber(args.fee) or state.fee
        state.maxPerPlayer = tonumber(args.maxPerPlayer) or state.maxPerPlayer
        state.version = tonumber(args.version) or state.version
        state.loaded = true
        state.stamp = (state.stamp or 0) + 1
    elseif command == "MarketChanged" then
        if window and tonumber(args.version) ~= state.version then
            window.lastRequestMs = nowMs()
            TM42.marketRequest()
        end
    elseif command == "MarketResult" then
        local text, tone
        if args.ok then
            local key = "Market_Ok_" .. tostring(args.action)
            text = UI_TEXT[key] and L(key) or ""
            tone = "good"
        else
            text = TM42_MarketWindow.errorText(args.reason)
            tone = "bad"
        end
        TM42_MarketWindow.marketNotify(tone, text)
        if window then
            window:setStatus(text, tone)
            window.lastInventoryMs = 0
            if args.ok and (args.action == "post" or args.action == "order_post") then
                window.priceBox:setText("")
                window.qtyBox:setText("")
                window.selectedType = nil
                window:setMode("mine")
            end
        end
    elseif command == "MarketSold" then
        for _, sale in ipairs(args.sales or {}) do
            TM42_MarketWindow.marketNotify("good", L("Market_Sold",
                TM42_MarketWindow.itemName(sale.type), tostring(sale.count or 1),
                TM42.formatCoins(sale.price), TM42.formatCoins(sale.fee), TM42.formatCoins(sale.net)))
        end
    elseif command == "MarketOrderFilled" then
        TM42_MarketWindow.marketNotify("good", L("Market_OrderFilled",
            tostring(args.seller or "?"), tostring(args.count or 1), TM42_MarketWindow.itemName(args.type)))
    end
end
