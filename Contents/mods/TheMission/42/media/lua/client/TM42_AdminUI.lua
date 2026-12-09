-- TheMission - editor administrativo do catalogo de missoes (lista + formulario).
-- Mesmo visual da janela principal: tamanho minimo que nao quebra nada, textos que
-- quebram linha em vez de cortar, formulario em secoes e em duas colunas quando ha espaco.
require "TM42_Config"
require "TM42_MissionCatalog"
require "TM42_Joypad"
require "ISUI/ISPanel"
require "ISUI/ISButton"
require "ISUI/ISLabel"
require "ISUI/ISScrollingListBox"
require "ISUI/ISComboBox"
require "ISUI/ISTextEntryBox"
require "ISUI/ISModalDialog"

TM42_MissionConfigWindow = ISCollapsableWindowJoypad:derive("TM42_MissionConfigWindow")
TM42_MissionEditorWindow = ISCollapsableWindowJoypad:derive("TM42_MissionEditorWindow")
TM42_MissionConfigList = ISScrollingListBox:derive("TM42_MissionConfigList")
TM42_MissionEditorBody = ISPanel:derive("TM42_MissionEditorBody")
TM42_AdminHeading = ISPanel:derive("TM42_AdminHeading")
TM42_AdminHint = ISPanel:derive("TM42_AdminHint")
TM42_EditorStepper = ISPanel:derive("TM42_EditorStepper")
TM42_EditorTypeCards = ISPanel:derive("TM42_EditorTypeCards")
TM42_EditorRows = ISPanel:derive("TM42_EditorRows")
TM42_AdminSeqList = ISScrollingListBox:derive("TM42_AdminSeqList")

TM42_MissionConfigWindow.instance = nil
TM42_MissionEditorWindow.instance = nil

local TEXT_MANAGER = getTextManager()
local FONT_SMALL = TEXT_MANAGER:getFontHeight(UIFont.Small)
local FONT_MEDIUM = TEXT_MANAGER:getFontHeight(UIFont.Medium)

-- Escala pelo tamanho de fonte do jogo: com fonte maior os minimos crescem junto.
local UI_SCALE = math.max(1, FONT_SMALL / 16)
local function S(value)
    return math.floor(value * UI_SCALE + 0.5)
end

local PAD = S(12)
local CONFIG_MIN_WIDTH = S(780)
local CONFIG_MIN_HEIGHT = S(520)
local EDITOR_MIN_WIDTH = S(470)
local EDITOR_MIN_HEIGHT = S(430)
local TWO_COLUMN_WIDTH = S(600)
local BUTTON_HEIGHT = S(34)
local STATUS_HEIGHT = FONT_SMALL * 2 + 6

local COLORS = {
    background = { r = 0.035, g = 0.035, b = 0.04, a = 0.97 },
    header = { r = 0.055, g = 0.055, b = 0.062, a = 1.00 },
    border = { r = 0.28, g = 0.28, b = 0.30, a = 1.00 },
    line = { r = 0.16, g = 0.16, b = 0.18, a = 1.00 },
    section = { r = 0.035, g = 0.035, b = 0.04, a = 0.96 },
    row = { r = 0.094, g = 0.094, b = 0.102, a = 0.98 },
    rowAlt = { r = 0.080, g = 0.080, b = 0.088, a = 0.98 },
    rowHover = { r = 0.130, g = 0.128, b = 0.126, a = 0.99 },
    rowSelected = { r = 0.170, g = 0.157, b = 0.133, a = 0.99 },
    rowBorder = { r = 0.150, g = 0.150, b = 0.165, a = 1.00 },
    rowBorderSelected = { r = 0.353, g = 0.290, b = 0.173, a = 1.00 },
    text = { r = 0.91, g = 0.90, b = 0.87, a = 1.00 },
    muted = { r = 0.70, g = 0.69, b = 0.66, a = 1.00 },
    dim = { r = 0.54, g = 0.54, b = 0.52, a = 1.00 },
    success = { r = 0.50, g = 0.68, b = 0.42, a = 1.00 },
    successText = { r = 0.62, g = 0.73, b = 0.57, a = 1.00 },
    amber = { r = 0.73, g = 0.56, b = 0.25, a = 1.00 },
    danger = { r = 0.30, g = 0.14, b = 0.12, a = 1.00 },
    dangerHover = { r = 0.62, g = 0.25, b = 0.21, a = 1.00 },
    input = { r = 0.025, g = 0.026, b = 0.029, a = 1.00 }
}

local TYPE_IDS = { "kill", "walk", "gather", "survive", "refill", "reach" }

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


-- ---------------------------------------------------------------------------
-- Textos novos (com texto embutido PT/EN quando a chave IGUI_TM42_Admin_* nao existe).
-- ---------------------------------------------------------------------------
local ADMIN_TEXT = {
    Wallets_Btn = { "Carteiras dos jogadores", "Player wallets" },
    Global_Btn = { "Missao Global", "Global mission" },
    Wiz_GlobalOff = { "Missao Global: desligada (clique para ligar)", "Global mission: off (click to turn on)" },
    Wiz_GlobalOn = { "Missao Global: LIGADA (clique para desligar)", "Global mission: ON (click to turn off)" },
    Wiz_GlobalHint = { "Ao salvar, a missao comeca para todo o servidor: todos os jogadores participam e cada um recebe a recompensa quando TODAS as metas forem cumpridas (zumbis e/ou itens entregues). Nao entra no catalogo, nao conta nos limites de missoes e nao usa XP, sequencia nem emboscada. Itens de mesmo nome contam juntos (ex.: qualquer relogio digital ou camiseta, de qualquer cor ou lado). Para exigir so o item exato, escreva = antes do codigo (=Base.Plank).", "When saved, the mission starts for the whole server: every player takes part and each one gets the reward when ALL goals are met (zombies and/or delivered items). It is not added to the catalog, does not use mission slots, and ignores XP, sequence and ambush. Items with the same name count together (e.g. any digital watch or T-shirt, any color or side). To require only the exact item, put = before its code (=Base.Plank)." },
    Wiz_ObjHeadingGlobal = { "Quais sao as metas da comunidade?", "What are the community goals?" },
    Global_Field_Kills = { "Zumbis a eliminar (0 = nenhum)", "Zombies to kill (0 = none)" },
    Global_Field_Needs = { "Itens a entregar (opcional)", "Items to deliver (optional)" },
    Global_PickNeedsTitle = { "Itens que a comunidade entrega", "Items the community delivers" },
    Global_Err_no_goal = { "Defina zumbis a eliminar ou itens a entregar.", "Set zombies to kill or items to deliver." },
    Global_Err_invalid_need = { "Item a entregar invalido.", "Invalid item to deliver." },
    Global_Err_too_many_needs = { "Itens demais para entregar (maximo 8).", "Too many items to deliver (max 8)." },
    Global_Title = { "The Mission - Missao Global", "The Mission - Global mission" },
    Global_Status_None = { "Nenhuma missao global em andamento.", "No global mission running." },
    Global_Status_Active = { "Ativa: %1 de %2 zumbis (%3 jogadores)", "Active: %1 of %2 zombies (%3 players)" },
    Global_Status_Completed = { "Concluida: %1 zumbis eliminados.", "Completed: %1 zombies killed." },
    Global_Status_Expired = { "Prazo encerrado em %1 de %2 zumbis.", "Deadline over at %1 of %2 zombies." },
    Global_TimeLeftLine = { "Tempo restante: %1", "Time left: %1" },
    Global_NoDeadlineLine = { "Sem prazo", "No deadline" },
    Global_Field_Title = { "Titulo (opcional)", "Title (optional)" },
    Global_Field_Desc = { "Descricao (opcional)", "Description (optional)" },
    Global_Field_Target = { "Meta de zumbis (0 = nenhum)", "Zombie goal (0 = none)" },
    Global_Field_Days = { "Prazo (dias, 0 = sem)", "Deadline (days, 0 = none)" },
    Global_Field_Coins = { "Moedas", "Coins" },
    Global_Field_Items = { "Itens de recompensa", "Reward items" },
    Global_Pick = { "Escolher", "Choose" },
    Global_PickTitle = { "Itens da missao global", "Global mission items" },
    Item_VariantHint = { "Itens de mesmo nome contam juntos (ex.: qualquer relogio digital ou camiseta, de qualquer cor ou lado). Para exigir so o item exato, escreva = antes do codigo (=Base.Plank).", "Items with the same name count together (e.g. any digital watch or T-shirt, any color or side). To require only the exact item, put = before its code (=Base.Plank)." },
    Global_Hint = { "Todo jogador que entrar enquanto a missao estiver ativa participa e recebe a recompensa quando ela for concluida. Mortes nao diminuem o total. Itens de mesmo nome contam juntos (ex.: qualquer relogio digital ou camiseta, de qualquer cor ou lado). Para exigir so o item exato, escreva = antes do codigo (=Base.Plank).", "Every player who joins while the mission is active takes part and gets the reward when it is completed. Deaths never lower the total. Items with the same name count together (e.g. any digital watch or T-shirt, any color or side). To require only the exact item, put = before its code (=Base.Plank)." },
    Global_Start = { "Iniciar missao global", "Start global mission" },
    Global_Restart = { "Iniciar missao global", "Start global mission" },
    Global_Stop = { "Encerrar selecionada", "End selected" },
    Global_StopAll = { "Encerrar todas", "End all" },
    Global_Err_too_many = { "Limite de missoes globais ativas atingido. Encerre uma ou aumente o limite no Sandbox.", "Active global mission limit reached. End one or raise the limit in Sandbox." },
    Global_List_Active = { "%1 - %2/%3 zumbis | %4 jog.", "%1 - %2/%3 zombies | %4 pl." },
    Global_List_ActiveItems = { "%1 - %2 pct | %3 jog.", "%1 - %2 pct | %3 pl." },
    Global_List_Completed = { "%1 - concluida", "%1 - completed" },
    Global_List_Expired = { "%1 - prazo encerrado", "%1 - deadline over" },
    Global_List_Header = { "Missoes globais: %1 (ativas: %2 de %3). Clique para selecionar.", "Global missions: %1 (active: %2 of %3). Click to select." },
    Global_ConfirmStopAll = { "Encerrar TODAS as missoes globais? O progresso e perdido e elas somem para todos.", "End ALL global missions? Progress is lost and they disappear for everyone." },
    Global_ConfirmStart = { "Ja existe uma missao global. Reiniciar zera o progresso e os participantes. Continuar?", "A global mission already exists. Restarting resets the progress and participants. Continue?" },
    Global_ConfirmStop = { "Encerrar a missao global selecionada? O progresso e perdido e ela some para todos.", "End the selected global mission? Progress is lost and it disappears for everyone." },
    Global_Sending = { "Enviando...", "Sending..." },
    Global_Done_start = { "Missao global iniciada.", "Global mission started." },
    Global_Done_stop = { "Missao global encerrada.", "Global mission ended." },
    Global_Err_invalid_value = { "Confira a meta, o prazo e as moedas.", "Check the goal, deadline and coins." },
    Global_Err_invalid_item = { "Item de recompensa invalido.", "Invalid reward item." },
    Global_Err_no_reward = { "Coloque pelo menos um item ou moedas.", "Add at least one item or coins." },
    Global_Err_too_many_rewards = { "Itens demais (maximo 12).", "Too many items (max 12)." },
    Global_Err_not_authorized = { "Apenas administradores.", "Administrators only." },
    Global_Err_invalid = { "Dados invalidos.", "Invalid data." },
    Global_Err_unknown = { "Nao foi possivel concluir.", "Could not complete." },
    Wallets_Title = { "The Mission - Carteiras", "The Mission - Wallets" },
    Wallets_Players = { "Jogadores", "Players" },
    Wallets_Circulating = { "Moedas em circulacao", "Coins in circulation" },
    Wallets_Richest = { "Maior saldo", "Highest balance" },
    Wallets_Refresh = { "Atualizar", "Refresh" },
    Wallets_Search = { "Buscar jogador...", "Search player..." },
    Wallets_FilterAll = { "Todos", "All" },
    Wallets_FilterOnline = { "Online", "Online" },
    Wallets_FilterOffline = { "Offline", "Offline" },
    Wallets_ColPlayer = { "Jogador", "Player" },
    Wallets_ColState = { "Estado", "State" },
    Wallets_ColBalance = { "Saldo", "Balance" },
    Wallets_ColMissions = { "Missoes", "Missions" },
    Wallets_ColActions = { "Ajuste rapido", "Quick adjust" },
    Wallets_Online = { "online", "online" },
    Wallets_Offline = { "offline", "offline" },
    Wallets_OfflineSince = { "offline - %1", "offline - %1" },
    Wallets_Unknown = { "(nome desconhecido)", "(unknown name)" },
    Wallets_Showing = { "Mostrando %1 de %2 - clique no cabecalho para ordenar", "Showing %1 of %2 - click a header to sort" },
    Wallets_Loading = { "Carregando carteiras...", "Loading wallets..." },
    Wallets_Empty = { "Nenhum jogador encontrado.", "No players found." },
    Wallets_Note = { "Jogadores offline tambem aparecem. O nome so e conhecido depois que o jogador entra uma vez com esta versao.", "Offline players are listed too. A name is only known after the player joins once with this version." },
    Wallets_Add = { "+ Adicionar", "+ Add" },
    Wallets_Remove = { "- Retirar", "- Remove" },
    Wallets_Set = { "Definir", "Set" },
    Wallets_Ago_Now = { "agora ha pouco", "just now" },
    Wallets_Ago_Min = { "ha %1 min", "%1 min ago" },
    Wallets_Ago_Hour = { "ha %1 h", "%1 h ago" },
    Wallets_Ago_Day = { "ha %1 dias", "%1 days ago" },
    Wallets_Err_not_authorized = { "Sem permissao.", "Not authorized." },
    Wallets_Err_not_found = { "Jogador nao encontrado.", "Player not found." },
    Wallets_Err_invalid_value = { "Valor invalido.", "Invalid value." },
    Wallets_Err_unknown = { "Nao foi possivel concluir.", "Could not complete." },
    Wallets_Done = { "Saldo atualizado.", "Balance updated." },
    Wallets_MP_Only = { "Disponivel apenas em servidor multiplayer.", "Only available on a multiplayer server." },
    Adjust_Title = { "Ajustar saldo - %1", "Adjust balance - %1" },
    Adjust_Current = { "Saldo atual", "Current balance" },
    Adjust_Operation = { "Operacao", "Operation" },
    Adjust_Add = { "Adicionar", "Add" },
    Adjust_Remove = { "Retirar", "Remove" },
    Adjust_Set = { "Definir", "Set" },
    Adjust_Value = { "Valor", "Amount" },
    Adjust_After = { "Saldo depois", "Balance after" },
    Adjust_Confirm = { "Confirmar", "Confirm" },
    Adjust_Cancel = { "Cancelar", "Cancel" },
    Adjust_Invalid = { "Digite um valor valido.", "Enter a valid amount." },
    Adjust_Sending = { "Enviando...", "Sending..." },
    Search_Placeholder = { "Buscar missao...", "Search missions..." },
    Count_Total = { "%1 missoes", "%1 missions" },
    Count_Filtered = { "%1 de %2 missoes", "%1 of %2 missions" },
    No_Results = { "Nenhuma missao encontrada.", "No missions found." },
    Reward_Prefix = { "Recompensa: %1", "Reward: %1" },
    Tab_All = { "Todas", "All" },
    Tab_None = { "Sem sequencia", "No sequence" },
    Seq_New = { "Nova sequencia", "New sequence" },
    Seq_NewPrompt = { "Nome da nova sequencia:", "Name of the new sequence:" },
    Seq_Pending = { "Vazia - adicione a primeira missao", "Empty - add the first mission" },
    Field_Sequence = { "Trilha", "Trail" },
    Seq_None = { "Nenhuma", "None" },
    Seq_AutoHint = { "Ordem automatica: esta missao vem depois de \"%1\". Voce pode trocar o pre-requisito por qualquer missao, inclusive de outra sequencia.", "Automatic order: this mission comes after \"%1\". You can change the prerequisite to any mission, including one from another sequence." },
    Seq_FirstHint = { "Primeira missao da sequencia. Escolha um pre-requisito se ela depender de outra missao.", "First mission of the sequence. Pick a prerequisite if it depends on another mission." },
    Type_kill = { "Matar zumbis", "Kill zombies" },
    Type_walk = { "Percorrer distancia", "Walk distance" },
    Type_gather = { "Coletar itens", "Collect items" },
    Type_reach = { "Ir ate um local", "Go to a place" },
    Type_survive = { "Sobreviver (dias)", "Survive (days)" },
    Tier_Chip = { "Nivel %1", "Tier %1" },
    Tier_Prompt = { "Nivel ou nivel.subnivel (ex.: 1 ou 1.2; vazio = sem nivel):", "Tier or tier.step (e.g. 1 or 1.2; empty = no tier):" },
    Field_Step = { "Subnivel (opcional)", "Step (optional)" },
    Step_None = { "Sem subnivel (inicio do nivel)", "No step (tier start)" },
    Step_Option = { "Subnivel %1", "Step %1" },
    Tier_ClickHint = { "Clique no nivel do cartao para trocar.", "Click a card tier to change it." },
    Field_TrailKind = { "Tipo da trilha", "Trail type" },
    Kind_Season = { "Missao da temporada (limite de 3 por vez)", "Season mission (up to 3 at a time)" },
    Kind_Story = { "Historia (capitulos em cadeia, proximo oculto)", "Story (chained chapters, next one hidden)" },
    Field_Story = { "Anotacao da historia (diario, carta)", "Story note (diary, letter)" },
    Field_StoryImage = { "Imagem do capitulo (caminho)", "Chapter image (path)" },
    Field_StoryImageHint = { "ex: media/ui/story/morrison_01.png", "e.g. media/ui/story/morrison_01.png" },
    Kind_Weekly = { "Semanal (reinicia a cada semana)", "Weekly (resets every week)" },
    Kind_Profession = { "Trilha de profissao (1 trilha por vez)", "Profession trail (1 trail at a time)" },
    Seq_NewField = { "Ou crie uma trilha nova", "Or create a new trail" },
    Seq_NewPlaceholder = { "Digite o nome da nova sequencia", "Type the new sequence name" },
    Seq_NewHint = { "A sequencia nova sera criada ao salvar esta missao.", "The new sequence will be created when you save this mission." },
    Seq_StageHint = { "Mesmo nivel libera junto. O nivel N so libera quando os niveis menores forem concluidos. Subniveis (1.1, 1.2...) liberam em ordem dentro do nivel.", "Same tier unlocks together. Tier N unlocks once lower tiers are done. Steps (1.1, 1.2...) unlock in order inside the tier." },
    Btn_MoveUp = { "Subir", "Up" },
    Btn_MoveDown = { "Descer", "Down" },
    Detail_Empty = { "Selecione uma missao na lista.", "Select a mission from the list." },
    Detail_Description = { "Descricao", "Description" },
    Detail_Objective = { "Objetivo", "Objective" },
    Detail_Rewards = { "Recompensas", "Rewards" },
    Detail_Requires = { "Pre-requisito", "Prerequisite" },
    Seq_Sidebar = { "Sequencias", "Sequences" },
    Seq_CountMissions = { "Missoes: %1", "Missions: %1" },
    Seq_Steps = { "Passos: %1", "Steps: %1" },
    Seq_Tiers = { "Niveis: %1", "Tiers: %1" },
    Seq_HintAll = { "Todas as missoes do mod. Escolha uma sequencia a esquerda para ordenar os passos.", "Every mission in the mod. Pick a sequence on the left to order its steps." },
    Seq_HintNone = { "Missoes que nao pertencem a nenhuma sequencia.", "Missions that do not belong to any sequence." },
    Seq_HintSequence = { "Use as setas para reordenar dentro do nivel.", "Use the arrows to reorder within a tier." },
    Tier_None = { "Sem nivel", "No tier" },
    Tier_Fallback = { "Nivel %1", "Tier %1" },
    Tier_Header = { "Nivel %1 - %2", "Tier %1 - %2" },
    Tier_Count = { "Missoes: %1", "Missions: %1" },
    Field_Tier = { "Nivel", "Tier" },
    Requires = { "Requer: %1", "Requires: %1" },
    Requires_Other = { "Requer: %1 [%2]", "Requires: %1 [%2]" },
    Requires_None = { "Disponivel desde o inicio", "Available from the start" },
    Section_Info = { "Informacoes", "Information" },
    Section_Objective = { "Objetivo", "Objective" },
    Section_Rewards = { "Recompensas", "Rewards" },
    Section_Position = { "Posicao na sequencia", "Position in sequence" },
    Section_Rules = { "Regras", "Rules" },
    Rewards_Hint = {
        "Um item por vez, separados por ponto e virgula. Exemplo: Base.Hammer x1; pool:tool x2. Use pool:nome para sorteio.",
        "One item at a time, separated by semicolons. Example: Base.Hammer x1; pool:tool x2. Use pool:name for a random draw."
    },
    Field_Coins = { "Moedas (opcional)", "Coins (optional)" },
    Coins_Hint = {
        "Valor em moedas guardado no saldo do The Mission. Com itens e moedas, o jogador escolhe ao resgatar (veja 'Como entregar' abaixo).",
        "Coin value kept in the The Mission balance. With items and coins the player chooses when claiming (see 'How to deliver' below)."
    },

    Field_XpPerk = { "Habilidade (XP)", "Skill (XP)" },
    Xp_None = { "(sem XP)", "(no XP)" },
    Field_XpAmount = { "Quantidade de XP", "XP amount" },
    Field_RewardMode = { "Como entregar", "How to deliver" },
    Mode_all = { "Item + Moeda + XP", "Item + Coins + XP" },
    Mode_ic_x = { "(Item ou Moeda) + XP", "(Item or Coins) + XP" },
    Mode_i_cx = { "Item + (Moeda ou XP)", "Item + (Coins or XP)" },
    Mode_icx = { "Item ou Moeda ou XP", "Item or Coins or XP" },
    Xp_Hint = { "XP de habilidade entregue ao concluir. O modo define o que o jogador recebe junto e o que ele escolhe ao resgatar; a escolha so aparece quando ha mais de um tipo preenchido. Missoes antigas continuam como estao.", "Skill XP given on completion. The mode sets what the player gets together and what they choose when claiming; the choice only appears when more than one type is filled in. Existing missions stay as they are." },
    Field_AmbushCount = { "Zumbis da emboscada (0 = desligada, max. definido no Sandbox)", "Ambush zombies (0 = off, max set in Sandbox)" },
    Field_AmbushDelay = { "Contagem antes do spawn (s)", "Countdown before spawn (s)" },
    Field_AmbushRadius = { "Raio do spawn (blocos)", "Spawn radius (tiles)" },
    Field_AmbushFail = { "Area de falha (blocos, 0 = automatica)", "Fail area (tiles, 0 = automatic)" },
    Field_AmbushOutfit = { "Roupa dos zumbis (opcional)", "Zombie outfit (optional)" },
    Ambush_Hint = { "Emboscada: ao chegar no local comeca a contagem na tela e entao os zumbis aparecem em volta do ponto. A missao so e concluida quando todos forem mortos. Use um raio de chegada pequeno (dentro do predio) e um raio de spawn de 2 a 6. Se o jogador sair do raio durante a contagem, ela e cancelada. Se se afastar muito durante a luta, a missao e abandonada e os zumbis ficam no mapa. O maximo de zumbis e definido no Sandbox (padrao 60, ate 500). Em grupo: ao iniciar a contagem, cada outro jogador a ate 30 blocos soma +50% de zumbis (ate o maximo do Sandbox).", "Ambush: when the player arrives a countdown shows on screen and then zombies appear around the point. The mission is only completed when they are all dead. Use a small arrival radius (inside the building) and a spawn radius of 2 to 6. If the player leaves the radius during the countdown, it is cancelled. If they go far away during the fight, the mission is abandoned and the zombies stay on the map. The maximum number of zombies is set in Sandbox (default 60, up to 500). In groups: when the countdown starts, each other player within 30 tiles adds +50% zombies (up to the Sandbox maximum)." },
    Wiz_Step1 = { "Basico", "Basics" },
    Wiz_Step2 = { "Objetivo", "Objective" },
    Wiz_Step3 = { "Recompensas", "Rewards" },
    Wiz_Step4 = { "Trilha e ordem", "Trail and order" },
    Wiz_Step5 = { "Resumo", "Summary" },
    Wiz_StepOf = { "etapa %1 de %2", "step %1 of %2" },
    Wiz_Back = { "Voltar", "Back" },
    Wiz_Next = { "Proximo", "Next" },
    Wiz_ModeAdvanced = { "Modo avancado (tela unica)", "Advanced mode (single screen)" },
    Wiz_ModeSteps = { "Voltar ao modo em etapas", "Back to step-by-step mode" },
    Wiz_TypeHeading = { "Qual e o tipo da missao?", "What kind of mission is it?" },
    Wiz_ObjHeading = { "Qual e o objetivo?", "What is the objective?" },
    Wiz_ObjHeadingReach = { "Onde fica o local?", "Where is the place?" },
    Wiz_ObjHeadingGather = { "O que o jogador precisa entregar?", "What must the player deliver?" },
    Type_Desc_kill = { "Eliminar uma quantidade", "Kill a number of zombies" },
    Type_Desc_walk = { "Percorrer uma distancia", "Walk a distance" },
    Type_Desc_gather = { "Reunir e entregar itens", "Collect and hand in items" },
    Type_Desc_survive = { "Passar dias vivo", "Stay alive for days" },
    Type_Desc_refill = { "Matar e andar juntos", "Kill and walk together" },
    Type_Desc_reach = { "Chegar num ponto do mapa", "Get to a point on the map" },
    Wiz_AmbushTitle = { "Emboscada de zumbis", "Zombie ambush" },
    Wiz_AmbushSub = { "Ao chegar: contagem na tela, zumbis aparecem e e preciso matar todos.", "On arrival: on-screen countdown, zombies appear and all must be killed." },
    Wiz_AmbushOn = { "Emboscada: ligada (clique para desligar)", "Ambush: on (click to turn off)" },
    Wiz_AmbushOff = { "Emboscada: desligada (clique para ligar)", "Ambush: off (click to turn on)" },
    Wiz_RewardsHeading = { "O que o jogador ganha?", "What does the player get?" },
    Wiz_RewardsNone = { "Nenhum campo e obrigatorio, mas e preciso ter pelo menos uma recompensa.", "No field is required, but there must be at least one reward." },
    Wiz_DeliverHeading = { "Como entregar (aparece porque ha mais de um tipo)", "How to deliver (shown because there is more than one kind)" },
    Wiz_PreviewTitle = { "O jogador recebe", "The player receives" },
    Wiz_PreviewNone = { "Nada ainda: adicione itens, moedas ou XP.", "Nothing yet: add items, coins or XP." },
    Wiz_RewardCoins = { "%1 moedas", "%1 coins" },
    Wiz_RewardXp = { "%1 XP de %2", "%1 XP of %2" },
    Wiz_RewardPool = { "sorteio: %1", "random: %1" },
    Wiz_TrailHeading = { "A que trilha pertence?", "Which trail does it belong to?" },
    Wiz_TrailHint = { "Escolha uma trilha existente ou digite um nome para criar outra. Sem trilha, a missao fica solta.", "Pick an existing trail or type a name to create another. Without a trail the mission stands alone." },
    Wiz_TrailListTitle = { "Posicao na trilha (esta missao aparece destacada)", "Position in the trail (this mission is highlighted)" },
    Wiz_TrailStep = { "Passo %1 - %2", "Step %1 - %2" },
    Wiz_TrailNew = { "(nova)", "(new)" },
    Wiz_TrailThis = { "(esta)", "(this one)" },
    Wiz_TrailEarlier = { "... mais %1 passos antes", "... %1 earlier steps" },
    Wiz_TrailNone = { "Missao solta: nao pertence a nenhuma trilha.", "Standalone mission: not part of any trail." },
    Wiz_AdvOpen = { "Opcoes avancadas: subnivel e missao necessaria", "Advanced options: sub-step and required mission" },
    Wiz_AdvClose = { "Ocultar opcoes avancadas", "Hide advanced options" },
    Wiz_SummaryHeading = { "Confira antes de salvar", "Check before saving" },
    Wiz_SumMission = { "Missao", "Mission" },
    Wiz_SumObjective = { "Objetivo", "Objective" },
    Wiz_SumReward = { "Recompensa", "Reward" },
    Wiz_SumTrail = { "Trilha", "Trail" },
    Wiz_SumNoTitle = { "(sem nome)", "(no name)" },
    Wiz_SumTrailNone = { "Missao solta (sem trilha)", "Standalone (no trail)" },
    Wiz_SumTrailValue = { "%1 - Nivel %2", "%1 - Level %2" },
    Wiz_SumTrailStep = { " - Passo %1", " - Step %1" },
    Wiz_ObjKill = { "Matar %1 zumbis", "Kill %1 zombies" },
    Wiz_ObjWalk = { "Andar %1 metros", "Walk %1 meters" },
    Wiz_ObjGather = { "Entregar %1 x %2", "Hand in %1 x %2" },
    Wiz_ObjSurvive = { "Sobreviver %1 dias", "Survive %1 days" },
    Wiz_ObjRefill = { "Matar %1 zumbis e andar %2 metros", "Kill %1 zombies and walk %2 meters" },
    Wiz_ObjReach = { "Chegar ao local (%1, %2, andar %3), raio %4", "Reach the place (%1, %2, floor %3), radius %4" },
    Wiz_ObjAmbush = { ", emboscada de %1 zumbis com contagem de %2 s", ", ambush of %1 zombies with a %2 s countdown" },
    Wiz_ObjMissing = { "(preencha o objetivo)", "(fill in the objective)" },
    Shop_ConfigBtn = { "Configurar loja", "Configure shop" },
    Shop_ConfigTitle = { "Configuracao da loja", "Shop configuration" },
    Shop_AddItems = { "Adicionar itens...", "Add items..." },
    Shop_Save = { "Salvar loja", "Save shop" },
    Shop_Saving = { "Salvando...", "Saving..." },
    Shop_Saved = { "Loja salva.", "Shop saved." },
    Shop_Failed = { "Nao foi possivel salvar a loja (%1).", "Could not save the shop (%1)." },
    Shop_Hint = { "Cada linha e um item a venda: quantidade entregue e preco em moedas. Clique no numero para digitar.", "Each row is an item for sale: quantity delivered and price in coins. Click a number to type it." },
    Shop_Price = { "Preco", "Price" },
    Shop_Qty = { "Qtd.", "Qty." },
    Shop_PricePrompt = { "Preco em moedas:", "Price in coins:" },
    Shop_Unsaved = { "Alteracoes nao salvas", "Unsaved changes" },
    Shop_EmptyAdmin = { "Nenhum item na loja. Use Adicionar itens para montar o catalogo.", "No items in the shop. Use Add items to build the catalog." },
    Picker_Title = { "Escolher itens", "Choose items" },
    Picker_TitleSingle = { "Escolher item", "Choose item" },
    Picker_Btn_Rewards = { "Escolher itens...", "Choose items..." },
    Picker_Btn_Item = { "Escolher item...", "Choose item..." },
    Picker_Search = { "Buscar por nome ou ID", "Search by name or ID" },
    Picker_AllItems = { "Itens do jogo", "Game items" },
    Picker_Chosen = { "Selecionados", "Selected" },
    Picker_Confirm = { "Confirmar", "Confirm" },
    Picker_Cancel = { "Cancelar", "Cancel" },
    Picker_Pool = { "Sorteio: %1", "Random draw: %1" },
    Picker_QtyPrompt = { "Quantidade:", "Quantity:" },
    Picker_Empty = { "Nenhum item ainda. Clique num item da lista ao lado para adicionar.", "No items yet. Click an item in the list to add it." },
    Picker_Refine = { "Mostrando %1 de %2. Refine a busca.", "Showing %1 of %2. Refine your search." },
    Picker_HintMulti = { "Clique para adicionar. Clique de novo para +1 (Shift = +10).", "Click to add. Click again for +1 (Shift = +10)." },
    Picker_HintSingle = { "Clique no item desejado.", "Click the item you want." }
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
    local text = getTextOrNull and getTextOrNull("IGUI_TM42_Admin_" .. id, unpack(stringArgs)) or nil
    if not text or text == "" then
        local entry = ADMIN_TEXT[id]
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
-- Utilitarios
-- ---------------------------------------------------------------------------
local function initChild(parent, child)
    child:initialise()
    child:instantiate()
    parent:addChild(child)
    return child
end

local function textWidth(font, value)
    return TEXT_MANAGER:MeasureStringX(font or UIFont.Small, tostring(value or ""))
end

-- Corta o texto com "..." para caber na largura.
local function fitText(font, value, maxWidth)
    local text = tostring(value or "")
    if text == "" or textWidth(font, text) <= maxWidth then
        return text
    end

    while #text > 0 do
        text = text:sub(1, #text - 1)
        if textWidth(font, text .. "...") <= maxWidth then
            return text .. "..."
        end
    end
    return "..."
end

-- Quebra por palavras respeitando a largura; maxLines = nil => sem limite.
local function wrapText(font, text, maxWidth, maxLines)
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
            if textWidth(font, candidate) <= maxWidth then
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
                if textWidth(font, current) > maxWidth then
                    current = fitText(font, current, maxWidth)
                end
            end
        end

        if maxLines and #lines >= maxLines then
            overflow = true
            break
        end

        lines[#lines + 1] = current
    end

    while #lines > 1 and lines[#lines] == "" do
        table.remove(lines)
    end

    if overflow and #lines > 0 then
        lines[#lines] = fitText(font, lines[#lines] .. "...", maxWidth)
    end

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

local function drawChip(target, text, x, y, color)
    local width = textWidth(UIFont.Small, text) + 12
    local height = FONT_SMALL + 4
    target:drawRect(x, y, width, height, 0.55, color.r * 0.18, color.g * 0.18, color.b * 0.18)
    target:drawRectBorder(x, y, width, height, 0.75, color.r * 0.75, color.g * 0.75, color.b * 0.75)
    target:drawText(text, x + 6, y + 2, color.r, color.g, color.b, 1, UIFont.Small)
    return width, height
end

local function addLabel(parent, x, y, title, color, font)
    local labelFont = font or UIFont.Small
    local label = ISLabel:new(
        x,
        y,
        TEXT_MANAGER:getFontHeight(labelFont),
        title,
        (color or COLORS.text).r,
        (color or COLORS.text).g,
        (color or COLORS.text).b,
        (color or COLORS.text).a,
        labelFont,
        true
    )
    return initChild(parent, label)
end

local function styleButton(button, variant)
    button.font = UIFont.Small
    button.textColor = { r = COLORS.text.r, g = COLORS.text.g, b = COLORS.text.b, a = 1 }
    button.borderColor = { r = 0.23, g = 0.23, b = 0.25, a = 1 }
    button.backgroundColor = { r = 0.094, g = 0.094, b = 0.102, a = 0.98 }
    button.backgroundColorMouseOver = { r = 0.13, g = 0.128, b = 0.126, a = 1.00 }

    if variant == "danger" then
        button.borderColor = { r = 0.43, g = 0.19, b = 0.16, a = 1 }
        button.backgroundColor = COLORS.danger
        button.backgroundColorMouseOver = { r = 0.46, g = 0.24, b = 0.21, a = 1.00 }
        button.textColor = { r = 0.91, g = 0.70, b = 0.66, a = 1 }
    elseif variant == "primary" then
        button.borderColor = COLORS.amber
        button.backgroundColor = { r = 0.23, g = 0.18, b = 0.08, a = 1.00 }
        button.backgroundColorMouseOver = { r = 0.37, g = 0.28, b = 0.12, a = 1.00 }
        button.textColor = { r = 0.96, g = 0.86, b = 0.66, a = 1 }
    end
end

local function addButton(parent, x, y, width, height, title, target, callback, variant)
    local button = ISButton:new(x, y, width, height, title, target, callback)
    styleButton(button, variant)
    return initChild(parent, button)
end

local function addTextEntry(parent, x, y, width, height, multiline, placeholder)
    local entry = ISTextEntryBox:new("", x, y, width, height)
    entry.backgroundColor = COLORS.input
    entry.borderColor = { r = 0.23, g = 0.23, b = 0.25, a = 1 }
    initChild(parent, entry)

    -- B42.20.2 accesses UITextBox2 immediately in these setters. The child must
    -- already be instantiated or setMultipleLine tries to index a nil javaObject.
    entry:setMultipleLine(multiline == true)
    entry:setMaxTextLength(multiline and 1800 or 260)
    if placeholder then
        entry:setPlaceholderText(placeholder)
        entry:setPlaceholderTextRGBA(COLORS.muted.r, COLORS.muted.g, COLORS.muted.b, 0.75)
    end

    -- UITextBox2 consumes the wheel even when a one-line field cannot scroll.
    -- The mission editor is a scrolling form, so route the wheel to that form.
    entry.onMouseWheel = function(control, del)
        local scrollParent = control.parent
        if scrollParent and scrollParent.isTM42FormScrollBody and scrollParent.onMouseWheel then
            return scrollParent:onMouseWheel(del)
        end
        return false
    end
    return entry
end

local function addCombo(parent, x, y, width, height, target, callback)
    local combo = ISComboBox:new(x, y, width, height, target, callback)
    combo.backgroundColor = COLORS.input
    combo.borderColor = { r = 0.23, g = 0.23, b = 0.25, a = 1 }
    return initChild(parent, combo)
end

-- ISResizeWidget limits the bottom edge but not the right edge in B42.20.2.
-- Keep the native resize flow while ensuring its handle cannot leave the screen.
local function resizeWindowWithinScreen(window, requestedWidth, requestedHeight)
    local screenWidth, screenHeight = getCore():getScreenWidth(), getCore():getScreenHeight()
    local minimumWidth = window.minimumWidth or 0
    local minimumHeight = window.minimumHeight or 0
    local maximumWidth = math.max(minimumWidth, screenWidth - window:getX())
    local maximumHeight = math.max(minimumHeight, screenHeight - window:getY())
    local width = math.max(minimumWidth, math.min(requestedWidth, maximumWidth))
    local height = math.max(minimumHeight, math.min(requestedHeight, maximumHeight))

    window:setWidth(width)
    window:setHeight(height)
end

local function configureNativeWindowChrome(window)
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
        window.resizeWidget2.resizeFunction = resizeWindowWithinScreen
        window.resizeWidget2:bringToTop()
    end
    if window.resizeWidget then
        window.resizeWidget.resizeFunction = resizeWindowWithinScreen
        window.resizeWidget:bringToTop()
    end
end

local function getScreenSize()
    local core = getCore()
    return core:getScreenWidth(), core:getScreenHeight()
end

local function isMissionConfigAllowed(player)
    return TM42.isMissionAdmin(player)
end

local function getMissionTypeName(typeId)
    local key = "Type_" .. tostring(typeId)
    local text = L(key)
    if text ~= key then
        return text
    end
    local category = TM42.getCategoryById(typeId)
    if category and category.nameKey then
        return getText(category.nameKey)
    end
    return tostring(typeId or "")
end

local function getMissionSummary(mission)
    return TM42.resolveTextValue(mission and mission.summary, TM42.getMissionDescription(mission))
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

local function lowerText(value)
    return string.lower(tostring(value or ""))
end

local ERROR_KEYS = {
    not_authorized = "IGUI_TM42_Config_Error_NotAuthorized",
    invalid_payload = "IGUI_TM42_Config_Error_InvalidPayload",
    invalid_type = "IGUI_TM42_Config_Error_InvalidType",
    title_required = "IGUI_TM42_Config_Error_TitleRequired",
    description_required = "IGUI_TM42_Config_Error_DescriptionRequired",
    reward_required = "IGUI_TM42_Config_Error_RewardRequired",
    too_many_rewards = "IGUI_TM42_Config_Error_TooManyRewards",
    invalid_reward_count = "IGUI_TM42_Config_Error_RewardCount",
    invalid_reward_pool = "IGUI_TM42_Config_Error_RewardPool",
    invalid_reward_item = "IGUI_TM42_Config_Error_RewardItem",
    invalid_reward = "IGUI_TM42_Config_Error_Reward",
    invalid_prerequisite = "IGUI_TM42_Config_Error_Prerequisite",
    invalid_xp_perk = "IGUI_TM42_Config_Error_XpPerk",
    invalid_target = "IGUI_TM42_Config_Error_Target",
    invalid_required_item = "IGUI_TM42_Config_Error_RequiredItem",
    storage_unavailable = "IGUI_TM42_Config_Error_Storage",
    catalog_full = "IGUI_TM42_Config_Error_CatalogFull",
    mission_not_found = "IGUI_TM42_Config_Error_NotFound"
}

local function getResultText(args)
    if args and args.ok == true then
        return getText("IGUI_TM42_Config_Saved"), COLORS.success
    end

    local key = ERROR_KEYS[args and args.reason or ""] or "IGUI_TM42_Config_Error_Generic"
    return getText(key), COLORS.dangerHover
end

-- Mensagem de status (ate 2 linhas) centralizada acima do botao do rodape.
local function drawStatus(window, buttonY)
    if window.statusText == "" then
        return
    end

    local lines = wrapText(UIFont.Small, window.statusText, window.width - PAD * 2, 2)
    local y = buttonY - 4 - #lines * FONT_SMALL
    for _, line in ipairs(lines) do
        window:drawTextCentre(line, window.width / 2, y, window.statusColor.r, window.statusColor.g, window.statusColor.b, 1, UIFont.Small)
        y = y + FONT_SMALL
    end
end

local function getFooterTop(window)
    return window.height - window:resizeWidgetHeight() - PAD - BUTTON_HEIGHT
end

-- ===========================================================================
-- Painel admin no mesmo estilo da janela do jogador:
--   trilho de categorias | lista de cartoes | painel de detalhes com as acoes
-- ===========================================================================
local function getCardHeight()
    return FONT_SMALL * 3 + S(26)
end

local function getHeaderRowHeight()
    return FONT_SMALL + S(14)
end

local function getRailRowHeight()
    return FONT_SMALL + S(14)
end

local function getTierName(tier)
    tier = tonumber(tier) or 0
    if tier < 1 then
        return L("Tier_None")
    end
    local text = getTextOrNull and getTextOrNull("IGUI_TM42_Tier_" .. tier) or nil
    if text and text ~= "" then
        return text
    end
    return L("Tier_Fallback", tier)
end

-- Texto "Requer: ..." de uma missao (cor indica se o pre-requisito e de outra sequencia).
local function getRequirementText(mission)
    local prerequisiteID = mission.prerequisiteMissionID
    if not prerequisiteID or prerequisiteID == "" then
        return L("Requires_None"), COLORS.dim
    end
    local prerequisite = TM42.getMissionById and TM42.getMissionById(prerequisiteID) or nil
    if not prerequisite then
        return L("Requires", prerequisiteID), COLORS.amber
    end
    local text = TM42.getMissionTitle(prerequisite)
    if prerequisite.sequenceID ~= mission.sequenceID then
        local where = prerequisite.sequenceID and TM42.getSequenceDisplayName(prerequisite.sequenceID) or L("Tab_None")
        return L("Requires_Other", text, where), COLORS.amber
    end
    return L("Requires", text), COLORS.muted
end

-- ---------------------------------------------------------------------------
-- Lista de missoes (cartoes compactos + cabecalhos de nivel)
-- ---------------------------------------------------------------------------
function TM42_MissionConfigList:new(x, y, width, height, owner)
    local o = ISScrollingListBox:new(x, y, width, height)
    setmetatable(o, self)
    self.__index = self
    o.owner = owner
    o.itemheight = getCardHeight()
    o.font = UIFont.Small
    o.backgroundColor = COLORS.section
    o.borderColor = COLORS.line
    o.selectionColor = { r = 0.18, g = 0.17, b = 0.15, a = 0.95 }
    return o
end

function TM42_MissionConfigList:drawHeaderRow(y, item)
    local rowHeight = getHeaderRowHeight()
    item.height = rowHeight
    local header = item.header
    local accent = COLORS.amber
    self:drawRect(6, y + 3, self.width - 12 - 14, rowHeight - 4, 1, COLORS.header.r, COLORS.header.g, COLORS.header.b)
    self:drawRect(6, y + 3, 3, rowHeight - 4, 1, accent.r, accent.g, accent.b)
    local label
    if header.tier >= 1 and header.tier <= 3 then
        label = upperText(L("Tier_Header", header.tier, getTierName(header.tier)))
    elseif header.tier > 3 then
        label = upperText(L("Tier_Fallback", header.tier))
    else
        label = upperText(L("Tier_None"))
    end
    local countText = tostring(header.count)
    local countW = textWidth(UIFont.Small, countText)
    local textY = y + 3 + math.floor((rowHeight - 4 - FONT_SMALL) / 2)
    self:drawText(fitText(UIFont.Small, label, self.width - countW - PAD * 3 - 14), 16, textY, COLORS.text.r, COLORS.text.g, COLORS.text.b, 1, UIFont.Small)
    self:drawText(countText, self.width - 14 - 14 - countW, textY, COLORS.muted.r, COLORS.muted.g, COLORS.muted.b, 1, UIFont.Small)
    return y + rowHeight
end

function TM42_MissionConfigList:doDrawItem(y, item, alt)
    if item and item.isHeader then
        return self:drawHeaderRow(y, item)
    end

    local mission = item and item.item or nil
    local rowHeight = self.itemheight
    item.height = rowHeight
    if not mission then
        return y + rowHeight
    end

    local cardX = 6
    local cardY = y + 3
    local cardW = self.width - 12 - 14 -- folga da barra de rolagem
    local cardH = rowHeight - 6
    local selected = self.selected == item.index
    local hover = (self.mouseoverselected == item.index) and not self:isMouseOverScrollBar()
    local fill = selected and COLORS.rowSelected or (hover and COLORS.rowHover or COLORS.row)
    local border = selected and COLORS.rowBorderSelected or COLORS.rowBorder
    local typeColor = TM42.getMissionTypeData(mission.type).badgeColor or COLORS.amber
    local accentColor = mission.sequenceID and getSequenceColor(mission.sequenceID) or typeColor

    self:drawRect(cardX, cardY, cardW, cardH, fill.a, fill.r, fill.g, fill.b)
    self:drawRectBorder(cardX, cardY, cardW, cardH, 1, border.r, border.g, border.b)
    self:drawRect(cardX, cardY, 3, cardH, 1, accentColor.r, accentColor.g, accentColor.b)

    -- Chip no canto: nivel (clicavel, em sequencia) ou tipo.
    local chipText, chipColor
    if item.inSequence then
        local tierLabel = mission.sequenceTier and (mission.sequenceStep and (mission.sequenceTier .. "." .. mission.sequenceStep) or mission.sequenceTier) or "-"
        chipText = L("Tier_Chip", tierLabel)
        chipColor = mission.sequenceTier and COLORS.amber or COLORS.muted
    else
        chipText = upperText(getMissionTypeName(mission.type))
        chipColor = typeColor
    end
    local chipW = textWidth(UIFont.Small, chipText) + 12
    local chipX = cardX + cardW - chipW - 8
    local chipY = cardY + 7
    if item.inSequence then
        item.chipRect = { x = chipX, y = chipY - y, w = chipW, h = FONT_SMALL + 4 }
        local over = self.chipHoverIndex == item.index
        if over then
            self:drawRect(chipX - 2, chipY - 2, chipW + 4, FONT_SMALL + 8, 0.35, COLORS.amber.r, COLORS.amber.g, COLORS.amber.b)
        end
    end
    drawChip(self, chipText, chipX, chipY, chipColor)

    local textX = cardX + 13
    local titleLines = wrapText(UIFont.Small, TM42.getMissionTitle(mission), cardW - 22 - chipW - 8, 2)
    local lineY = drawLines(self, UIFont.Small, titleLines, textX, cardY + 9, COLORS.text, FONT_SMALL)
    lineY = lineY + 4

    local subtitle = TM42.getMissionTargetText(mission)
    if not item.inSequence and mission.sequenceID then
        subtitle = subtitle .. " - " .. TM42.getSequenceDisplayName(mission.sequenceID)
    end
    self:drawText(fitText(UIFont.Small, subtitle, cardW - 26), textX, lineY, COLORS.muted.r, COLORS.muted.g, COLORS.muted.b, 1, UIFont.Small)
    return y + rowHeight
end

-- Retorna a missao cujo chip de nivel esta sob o mouse (ou nil).
function TM42_MissionConfigList:getChipAt(x, y)
    if self:isMouseOverScrollBar() then return nil end
    local row = self:rowAt(x, y)
    local listItem = row and self.items[row] or nil
    if not listItem or listItem.isHeader or not listItem.inSequence or not listItem.chipRect then
        return nil
    end
    local rect = listItem.chipRect
    local localY = y - self:topOfItem(row)
    if x >= rect.x - 2 and x <= rect.x + rect.w + 2 and localY >= rect.y - 2 and localY <= rect.y + rect.h + 4 then
        return listItem.item, row
    end
    return nil
end

function TM42_MissionConfigList:onMouseMove(dx, dy)
    ISScrollingListBox.onMouseMove(self, dx, dy)
    local _, row = self:getChipAt(self:getMouseX(), self:getMouseY())
    self.chipHoverIndex = row
end

function TM42_MissionConfigList:onMouseMoveOutside(dx, dy)
    ISScrollingListBox.onMouseMoveOutside(self, dx, dy)
    self.chipHoverIndex = nil
end

-- Cabecalhos de nivel nao sao selecionaveis; clicar no chip de nivel abre a troca de numero.
function TM42_MissionConfigList:onMouseDown(x, y)
    local row = self:rowAt(x, y)
    local listItem = row and self.items[row] or nil
    if listItem and listItem.isHeader then
        return true
    end
    local chipMission, chipRow = self:getChipAt(x, y)
    if chipMission then
        self.selected = chipRow
        self.owner:promptTier(chipMission)
        return true
    end
    return ISScrollingListBox.onMouseDown(self, x, y)
end

function TM42_MissionConfigList:onMouseDoubleClick(x, y)
    local row = self:rowAt(x, y)
    local listItem = row and self.items[row] or nil
    if not listItem or listItem.isHeader then
        return
    end
    return ISScrollingListBox.onMouseDoubleClick(self, x, y)
end

-- ---------------------------------------------------------------------------
-- Trilho de categorias (esquerda): Todas, tipos, Sem sequencia, sequencias
-- ---------------------------------------------------------------------------
function TM42_AdminSeqList:new(x, y, width, height, owner)
    local o = ISScrollingListBox:new(x, y, width, height)
    setmetatable(o, self)
    self.__index = self
    o.owner = owner
    o.itemheight = getRailRowHeight()
    o.font = UIFont.Small
    o.backgroundColor = COLORS.section
    o.borderColor = COLORS.line
    return o
end

function TM42_AdminSeqList:doDrawItem(y, item, alt)
    local entry = item and item.item or nil
    local rowHeight = getRailRowHeight()
    local dividerHeight = (entry and entry.divider) and S(10) or 0
    item.height = rowHeight + dividerHeight
    if not entry then
        return y + item.height
    end

    if entry.divider then
        self:drawRect(10, y + math.floor(dividerHeight / 2), self.width - 20 - 14, 1, 1, COLORS.line.r, COLORS.line.g, COLORS.line.b)
    end
    local top = y + dividerHeight
    local selected = self.owner and self.owner.tabId == entry.id
    local hover = (self.mouseoverselected == item.index) and not self:isMouseOverScrollBar()
    if selected then
        self:drawRect(2, top + 1, self.width - 4 - 14, rowHeight - 2, 1, COLORS.rowSelected.r, COLORS.rowSelected.g, COLORS.rowSelected.b)
        self:drawRect(2, top + 1, 3, rowHeight - 2, 1, COLORS.amber.r, COLORS.amber.g, COLORS.amber.b)
    elseif hover then
        self:drawRect(2, top + 1, self.width - 4 - 14, rowHeight - 2, 1, COLORS.rowHover.r, COLORS.rowHover.g, COLORS.rowHover.b)
    end

    local color = entry.color or COLORS.muted
    local squareY = top + math.floor((rowHeight - S(7)) / 2)
    self:drawRect(14, squareY, S(7), S(7), 1, color.r, color.g, color.b)

    local countText = tostring(entry.count or 0)
    local chipW = math.max(S(24), textWidth(UIFont.Small, countText) + 10)
    local chipX = self.width - 14 - 8 - chipW
    self:drawRect(chipX, top + 4, chipW, rowHeight - 8, 1, 0.07, 0.07, 0.08)
    self:drawRectBorder(chipX, top + 4, chipW, rowHeight - 8, 1, COLORS.line.r, COLORS.line.g, COLORS.line.b)
    self:drawTextCentre(countText, chipX + math.floor(chipW / 2), top + math.floor((rowHeight - FONT_SMALL) / 2), COLORS.muted.r, COLORS.muted.g, COLORS.muted.b, 1, UIFont.Small)

    local nameColor = selected and COLORS.text or COLORS.text
    self:drawText(fitText(UIFont.Small, entry.label, chipX - 30 - 6), 14 + S(7) + 8, top + math.floor((rowHeight - FONT_SMALL) / 2), nameColor.r, nameColor.g, nameColor.b, 1, UIFont.Small)
    return y + item.height
end


-- ===========================================================================
-- Janela de configuracao
-- ===========================================================================
local function getConfigHeaderHeight()
    return FONT_SMALL + S(18)
end

local function getRailWidth(totalWidth)
    return math.max(S(170), math.min(S(210), math.floor(totalWidth * 0.22)))
end

local function getListWidth(totalWidth)
    return math.max(S(270), math.min(S(380), math.floor(totalWidth * 0.36)))
end

local function getListBandHeight()
    return FONT_MEDIUM + FONT_SMALL + S(14)
end

function TM42_MissionConfigWindow:new(x, y, width, height)
    local o = ISCollapsableWindowJoypad:new(x, y, width, height)
    setmetatable(o, self)
    self.__index = self
    o.backgroundColor = COLORS.background
    o.borderColor = COLORS.border
    o.statusText = ""
    o.statusColor = COLORS.muted
    o.minimumWidth = CONFIG_MIN_WIDTH
    o.minimumHeight = CONFIG_MIN_HEIGHT
    o.title = getText("IGUI_TM42_Config_Title")
    o.resizable = true
    o.pin = true
    o.searchText = ""
    o.tabId = TM42_MissionConfigWindow.lastTab or "__all"
    o.pendingSequences = {}
    o.shownCount = 0
    o.totalCount = 0
    o.layoutWidth = -1
    o.layoutHeight = -1
    return o
end

function TM42_MissionConfigWindow:initialise()
    ISCollapsableWindow.initialise(self)
end

function TM42_MissionConfigWindow:createChildren()
    ISCollapsableWindow.createChildren(self)

    self.searchBox = ISTextEntryBox:new("", self.width - S(240), self:titleBarHeight() + 4, S(220), FONT_SMALL + S(10))
    self.searchBox.font = UIFont.Small
    self.searchBox:initialise()
    self.searchBox:instantiate()
    self.searchBox.placeholderText = L("Search_Placeholder")
    self.searchBox.backgroundColor = COLORS.input
    self.searchBox.borderColor = { r = 0.23, g = 0.23, b = 0.25, a = 1 }
    if self.searchBox.setClearButton then
        self.searchBox:setClearButton(true)
    end
    self:addChild(self.searchBox)

    self.seqList = TM42_AdminSeqList:new(PAD, self:titleBarHeight() + getConfigHeaderHeight(), S(190), 100, self)
    self.seqList.target = self
    self.seqList.onmousedown = function(owner, entry)
        if entry and entry.id then
            owner:selectTab(entry.id)
        end
    end
    initChild(self, self.seqList)

    self.list = TM42_MissionConfigList:new(PAD, self:titleBarHeight() + getConfigHeaderHeight(), S(300), 100, self)
    self.list.onmousedblclick = function(owner, item)
        if item and item.id then
            owner:editMission(item)
        end
    end
    self.list.target = self
    initChild(self, self.list)

    -- Acoes do painel de detalhes.
    self.moveUpButton = addButton(self, 0, 0, S(80), BUTTON_HEIGHT, upperText(L("Btn_MoveUp")), self, TM42_MissionConfigWindow.onMoveUpClick, "default")
    self.moveDownButton = addButton(self, 0, 0, S(80), BUTTON_HEIGHT, upperText(L("Btn_MoveDown")), self, TM42_MissionConfigWindow.onMoveDownClick, "default")
    self.editButton = addButton(self, 0, 0, S(80), BUTTON_HEIGHT, upperText(getText("IGUI_TM42_Config_Edit")), self, TM42_MissionConfigWindow.onEditClick, "primary")
    self.deleteButton = addButton(self, 0, 0, S(80), BUTTON_HEIGHT, upperText(getText("IGUI_TM42_Config_Delete")), self, TM42_MissionConfigWindow.onDeleteClick, "danger")

    self.addMissionButton = addButton(
        self,
        PAD,
        0,
        self.width - (PAD * 2),
        BUTTON_HEIGHT,
        upperText(getText("IGUI_TM42_Config_Add")),
        self,
        TM42_MissionConfigWindow.onAddMission,
        "primary"
    )
    if TM42.ShopEnabled then
        self.shopConfigButton = addButton(self, 0, 0, S(150), BUTTON_HEIGHT, upperText(L("Shop_ConfigBtn")), self, TM42_MissionConfigWindow.onShopConfig, "default")
    end
    self.walletsButton = addButton(self, 0, 0, S(150), BUTTON_HEIGHT, upperText(L("Wallets_Btn")), self, TM42_MissionConfigWindow.onWalletsConfig, "default")
    self.globalButton = addButton(self, 0, 0, S(150), BUTTON_HEIGHT, upperText(L("Global_Btn")), self, TM42_MissionConfigWindow.onGlobalConfig, "default")

    configureNativeWindowChrome(self)
    self:applyLayout(true)
    self:refreshMissions()
end

function TM42_MissionConfigWindow:getSelectedEntry()
    local entry = self.list and self.list.items[self.list.selected or -1] or nil
    if entry and not entry.isHeader and entry.item then
        return entry
    end
    return nil
end

function TM42_MissionConfigWindow.onEditClick(target)
    local entry = target:getSelectedEntry()
    if entry then target:editMission(entry.item) end
end

function TM42_MissionConfigWindow.onDeleteClick(target)
    local entry = target:getSelectedEntry()
    if entry then target:confirmDeleteMission(entry.item) end
end

function TM42_MissionConfigWindow.onMoveUpClick(target)
    local entry = target:getSelectedEntry()
    if entry and entry.canUp then target:moveMission(entry.item, -1) end
end

function TM42_MissionConfigWindow.onMoveDownClick(target)
    local entry = target:getSelectedEntry()
    if entry and entry.canDown then target:moveMission(entry.item, 1) end
end

function TM42_MissionConfigWindow:applyLayout(force)
    if not self.list or not self.addMissionButton then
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
    local headerHeight = getConfigHeaderHeight()
    local buttonY = getFooterTop(self)
    local topY = titleHeight + headerHeight + 6
    local bottomY = buttonY - STATUS_HEIGHT - 4

    if self.searchBox then
        local searchWidth = math.max(S(150), math.min(S(280), math.floor(width * 0.34)))
        local searchHeight = FONT_SMALL + S(10)
        self.searchBox:setX(width - searchWidth - PAD)
        self.searchBox:setY(titleHeight + math.floor((headerHeight - searchHeight) / 2))
        self.searchBox:setWidth(searchWidth)
        self.searchBox:setHeight(searchHeight)
    end

    local gap = S(8)
    local railWidth = getRailWidth(width)
    local listWidth = getListWidth(width)
    local bandHeight = getListBandHeight()
    local listX = PAD + railWidth + gap
    local detailX = listX + listWidth + gap
    local detailWidth = math.max(S(200), width - PAD - detailX)

    self.seqList:setX(PAD)
    self.seqList:setY(topY)
    self.seqList:setWidth(railWidth)
    self.seqList:setHeight(math.max(S(80), bottomY - topY))

    self.list:setX(listX)
    self.list:setY(topY + bandHeight)
    self.list:setWidth(listWidth)
    self.list:setHeight(math.max(S(80), bottomY - topY - bandHeight))

    self.paneLayout = { topY = topY, bottomY = bottomY, listX = listX, listWidth = listWidth, bandHeight = bandHeight, detailX = detailX, detailWidth = detailWidth }

    -- Botoes do painel de detalhes (linha no fim do painel).
    local innerX = detailX + PAD
    local innerWidth = detailWidth - PAD * 2
    local buttonCount = 4
    local buttonWidth = math.floor((innerWidth - gap * (buttonCount - 1)) / buttonCount)
    local rowY = bottomY - PAD - BUTTON_HEIGHT
    local buttons = { self.moveUpButton, self.moveDownButton, self.editButton, self.deleteButton }
    for index, button in ipairs(buttons) do
        button:setX(innerX + (index - 1) * (buttonWidth + gap))
        button:setY(rowY)
        button:setWidth(buttonWidth)
        button:setHeight(BUTTON_HEIGHT)
    end

    -- Rodape: [Adicionar missao]
    local shopSpace = 0
    if self.shopConfigButton then
        local shopWidth = math.max(S(130), textWidth(UIFont.Small, self.shopConfigButton.title or "") + 28)
        self.shopConfigButton:setX(width - PAD - shopWidth)
        self.shopConfigButton:setY(buttonY)
        self.shopConfigButton:setWidth(shopWidth)
        self.shopConfigButton:setHeight(BUTTON_HEIGHT)
        shopSpace = shopWidth + PAD
    end
    local walletsWidth = math.max(S(150), textWidth(UIFont.Small, self.walletsButton.title or "") + 28)
    local globalWidth = math.max(S(130), textWidth(UIFont.Small, self.globalButton.title or "") + 28)
    self.addMissionButton:setX(PAD)
    self.addMissionButton:setY(buttonY)
    self.addMissionButton:setWidth(math.max(S(120), width - PAD * 4 - shopSpace - walletsWidth - globalWidth))
    self.addMissionButton:setHeight(BUTTON_HEIGHT)
    self.globalButton:setX(width - PAD * 2 - shopSpace - walletsWidth - globalWidth)
    self.globalButton:setY(buttonY)
    self.globalButton:setWidth(globalWidth)
    self.globalButton:setHeight(BUTTON_HEIGHT)
    self.walletsButton:setX(width - PAD - shopSpace - walletsWidth)
    self.walletsButton:setY(buttonY)
    self.walletsButton:setWidth(walletsWidth)
    self.walletsButton:setHeight(BUTTON_HEIGHT)
end

function TM42_MissionConfigWindow.onShopConfig(target)
    TM42_ShopConfigWindow.open()
end

function TM42_MissionConfigWindow.onWalletsConfig(target)
    TM42_WalletsWindow.open()
end

function TM42_MissionConfigWindow.onGlobalConfig(target)
    TM42_GlobalWindow.open()
end

-- Missoes de uma sequencia, na ordem exibida (nivel, depois ordem).
local function getOrderedSequence(sequenceID)
    return TM42.getMissionsBySequence(sequenceID, nil)
end

-- Reconstroi o trilho: Todas | tipos | Sem sequencia | sequencias (existentes e pendentes).
function TM42_MissionConfigWindow:rebuildSequences()
    local entries = {}
    local noneCount, total = 0, 0
    local counts, typeCounts = {}, {}
    for _, mission in ipairs(TM42.Missions or {}) do
        total = total + 1
        typeCounts[mission.type] = (typeCounts[mission.type] or 0) + 1
        if mission.sequenceID then
            counts[mission.sequenceID] = (counts[mission.sequenceID] or 0) + 1
        else
            noneCount = noneCount + 1
        end
    end

    entries[#entries + 1] = { id = "__all", label = L("Tab_All"), count = total, color = COLORS.muted }

    entries[#entries + 1] = { id = "__none", label = L("Tab_None"), count = noneCount, color = COLORS.dim }

    local known = {}
    local firstSequence = true
    for _, sequence in ipairs(TM42.getSequences and TM42.getSequences(nil) or {}) do
        known[sequence.id] = true
        entries[#entries + 1] = {
            id = sequence.id,
            label = sequence.name,
            count = counts[sequence.id] or sequence.count,
            color = getSequenceColor(sequence.id),
            divider = firstSequence
        }
        firstSequence = false
    end
    for _, pendingID in ipairs(self.pendingSequences) do
        if not known[pendingID] then
            entries[#entries + 1] = {
                id = pendingID,
                label = TM42.getSequenceDisplayName(pendingID),
                count = 0,
                color = getSequenceColor(pendingID),
                divider = firstSequence
            }
            firstSequence = false
        end
    end

    local found = false
    for _, entry in ipairs(entries) do
        if entry.id == self.tabId then found = true end
    end
    if not found then
        self.tabId = "__all"
    end

    self.seqEntries = entries
    self.seqList:clear()
    local selectedIndex = 1
    for index, entry in ipairs(entries) do
        self.seqList:addItem(entry.label, entry)
        if entry.id == self.tabId then selectedIndex = index end
    end
    self.seqList.selected = selectedIndex
end

function TM42_MissionConfigWindow:selectTab(tabId)
    self.tabId = tabId
    TM42_MissionConfigWindow.lastTab = tabId
    self:refreshMissions()
end

-- Sequencia atual (nil em "Todas", tipos e "Sem sequencia").
function TM42_MissionConfigWindow:getCurrentSequence()
    local id = self.tabId
    if id == "__all" or id == "__none" or string.sub(id or "", 1, 5) == "type:" then
        return nil
    end
    return id
end

function TM42_MissionConfigWindow:getTabTitle()
    local id = self.tabId
    if id == "__all" then return L("Tab_All") end
    if id == "__none" then return L("Tab_None") end
    if string.sub(id or "", 1, 5) == "type:" then return getMissionTypeName(string.sub(id, 6)) end
    return TM42.getSequenceDisplayName(id)
end

function TM42_MissionConfigWindow.onNewSequence(target)
    local screenWidth, screenHeight = getScreenSize()
    local width, height = S(420), S(170)
    local box = ISTextBox:new(
        math.floor((screenWidth - width) / 2),
        math.floor((screenHeight - height) / 2),
        width,
        height,
        L("Seq_NewPrompt"),
        "",
        target,
        TM42_MissionConfigWindow.onNewSequenceConfirm,
        0
    )
    box:initialise()
    box:addToUIManager()
    target.tm42SequenceBox = box
    if target.tm42JoypadData then
        box.player = target.tm42JoypadData.player
        box.prevFocus = target
        setJoypadFocus(box.player, box)
    end
end

function TM42_MissionConfigWindow.onNewSequenceConfirm(target, button)
    target.tm42SequenceBox = nil
    if not button or button.internal ~= "OK" then
        return
    end

    local name = tostring(button.parent and button.parent.entry and button.parent.entry:getText() or "")
    name = string.gsub(string.gsub(name, "^%s+", ""), "%s+$", "")
    if #name > 60 then
        name = string.sub(name, 1, 60)
    end
    if name == "" then
        return
    end

    local exists = false
    for _, sequence in ipairs(TM42.getSequences(nil)) do
        if sequence.id == name then exists = true end
    end
    if not exists then
        target.pendingSequences[#target.pendingSequences + 1] = name
    end
    target:selectTab(name)
    TM42_MissionEditorWindow.open(nil, target.tm42JoypadData, target, name)
end

function TM42_MissionConfigWindow:update()
    ISCollapsableWindow.update(self)
    self:applyLayout(false)

    if self.searchBox then
        local text = self.searchBox:getInternalText() or ""
        if text ~= self.searchText then
            self.searchText = text
            self:refreshMissions()
        end
    end
end



-- Painel de detalhes da missao selecionada.
function TM42_MissionConfigWindow:drawDetails()
    local layout = self.paneLayout
    if not layout then return end

    local x, y = layout.detailX, layout.topY
    local w, h = layout.detailWidth, layout.bottomY - layout.topY
    self:drawRect(x, y, w, h, 1, COLORS.section.r, COLORS.section.g, COLORS.section.b)
    self:drawRectBorder(x, y, w, h, 1, COLORS.line.r, COLORS.line.g, COLORS.line.b)

    local entry = self:getSelectedEntry()
    local mission = entry and entry.item or nil
    local innerX = x + PAD
    local innerW = w - PAD * 2
    if not mission then
        local lines = wrapText(UIFont.Small, L("Detail_Empty"), innerW, 3)
        drawLines(self, UIFont.Small, lines, innerX, y + PAD, COLORS.dim, FONT_SMALL)
        return
    end

    local typeColor = TM42.getMissionTypeData(mission.type).badgeColor or COLORS.amber
    local accentColor = mission.sequenceID and getSequenceColor(mission.sequenceID) or typeColor
    local cursor = y + PAD

    -- Icone com a letra + titulo + chips.
    local badge = S(44)
    self:drawRect(innerX, cursor, badge, badge, 1, accentColor.r * 0.16, accentColor.g * 0.16, accentColor.b * 0.16)
    self:drawRectBorder(innerX, cursor, badge, badge, 1, accentColor.r, accentColor.g, accentColor.b)
    self:drawTextCentre(tostring(mission.letter or "M"), innerX + math.floor(badge / 2), cursor + math.floor((badge - FONT_MEDIUM) / 2), accentColor.r, accentColor.g, accentColor.b, 1, UIFont.Medium)

    local textX = innerX + badge + PAD
    local titleLines = wrapText(UIFont.Medium, TM42.getMissionTitle(mission), innerW - badge - PAD, 2)
    local titleY = cursor
    for _, line in ipairs(titleLines) do
        self:drawText(line, textX, titleY, COLORS.text.r, COLORS.text.g, COLORS.text.b, 1, UIFont.Medium)
        titleY = titleY + FONT_MEDIUM
    end
    cursor = math.max(cursor + badge, titleY) + 6

    local chipX = innerX
    local function chip(text, color)
        local cw = textWidth(UIFont.Small, text) + 12
        if chipX + cw > innerX + innerW then
            chipX = innerX
            cursor = cursor + FONT_SMALL + 8
        end
        drawChip(self, text, chipX, cursor, color)
        chipX = chipX + cw + 6
    end
    chip(upperText(getMissionTypeName(mission.type)), typeColor)
    if mission.sequenceID then
        chip(fitText(UIFont.Small, TM42.getSequenceDisplayName(mission.sequenceID), math.floor(innerW * 0.6)), COLORS.muted)
        if mission.sequenceTier then
            chip(upperText(getTierName(mission.sequenceTier)), COLORS.amber)
        end
    end
    chip(mission.repeatable and getText("IGUI_TM42_Config_Repeatable") or getText("IGUI_TM42_Config_OneTime"), COLORS.dim)
    if mission.adminOnly then
        chip(upperText(getText("IGUI_TM42_Config_Visibility_Admin")), COLORS.amber)
    end
    cursor = cursor + FONT_SMALL + 4 + 10

    local function section(titleText, text, color, maxLines)
        self:drawRect(innerX, cursor, innerW, 1, 1, COLORS.line.r, COLORS.line.g, COLORS.line.b)
        cursor = cursor + 8
        self:drawText(upperText(titleText), innerX, cursor, COLORS.dim.r, COLORS.dim.g, COLORS.dim.b, 1, UIFont.Small)
        cursor = cursor + FONT_SMALL + 4
        local lines = wrapText(UIFont.Small, text, innerW, maxLines)
        cursor = drawLines(self, UIFont.Small, lines, innerX, cursor, color, FONT_SMALL) + 8
    end

    local limitY = layout.bottomY - PAD * 2 - BUTTON_HEIGHT - FONT_SMALL * 2
    local requirementText, requirementColor = getRequirementText(mission)
    if cursor < limitY then section(L("Detail_Description"), TM42.getMissionDescription(mission), COLORS.text, 4) end
    if cursor < limitY then section(L("Detail_Objective"), TM42.getMissionTargetText(mission), COLORS.text, 2) end
    if cursor < limitY then section(L("Detail_Rewards"), TM42.getMissionRewardText(mission), COLORS.successText, 3) end
    if cursor < limitY then section(L("Detail_Requires"), requirementText, requirementColor, 2) end
end

function TM42_MissionConfigWindow:updateButtons()
    local entry = self:getSelectedEntry()
    local hasMission = entry ~= nil
    self.editButton:setEnable(hasMission)
    self.deleteButton:setEnable(hasMission)
    self.moveUpButton:setEnable(hasMission and entry.canUp == true and entry.canMove == true)
    self.moveDownButton:setEnable(hasMission and entry.canDown == true and entry.canMove == true)
end

function TM42_MissionConfigWindow:prerender()
    self:applyLayout(false)
    ISCollapsableWindow.prerender(self)
    TM42_Joypad.hint(self, "IGUI_TM42_Pad_Config")

    -- Faixa de resumo com a contagem de missoes.
    local titleHeight = self:titleBarHeight()
    local headerHeight = getConfigHeaderHeight()
    self:drawRect(1, titleHeight, self.width - 2, headerHeight, 1, COLORS.header.r, COLORS.header.g, COLORS.header.b)
    self:drawRect(1, titleHeight + headerHeight - 1, self.width - 2, 1, 1, COLORS.line.r, COLORS.line.g, COLORS.line.b)

    local countText
    if self.shownCount ~= self.totalCount then
        countText = L("Count_Filtered", self.shownCount, self.totalCount)
    else
        countText = L("Count_Total", self.totalCount)
    end
    local limit = (self.searchBox and self.searchBox:getX() or self.width) - PAD * 2
    self:drawText(fitText(UIFont.Small, countText, limit), PAD, titleHeight + math.floor((headerHeight - FONT_SMALL) / 2), COLORS.muted.r, COLORS.muted.g, COLORS.muted.b, 1, UIFont.Small)

    local layout = self.paneLayout
    if layout and self.list then
        -- Titulo da lista (categoria/sequencia atual).
        local bandWidth = layout.listWidth
        self:drawRect(layout.listX, layout.topY, bandWidth, layout.bandHeight, 1, COLORS.header.r, COLORS.header.g, COLORS.header.b)
        self:drawRect(layout.listX, layout.topY, 3, layout.bandHeight, 1, COLORS.amber.r, COLORS.amber.g, COLORS.amber.b)
        self:drawText(fitText(UIFont.Medium, self:getTabTitle(), bandWidth - PAD * 2 - 6), layout.listX + PAD, layout.topY + 5, COLORS.text.r, COLORS.text.g, COLORS.text.b, 1, UIFont.Medium)
        if self:getCurrentSequence() then
            self:drawText(fitText(UIFont.Small, L("Tier_ClickHint"), bandWidth - PAD * 2 - 6), layout.listX + PAD, layout.topY + 5 + FONT_MEDIUM + 2, COLORS.muted.r, COLORS.muted.g, COLORS.muted.b, 1, UIFont.Small)
        end

        if #self.list.items == 0 then
            local emptyText = L("No_Results")
            if self:getCurrentSequence() and (self.searchText or "") == "" then
                emptyText = L("Seq_Pending")
            end
            local lines = wrapText(UIFont.Small, emptyText, self.list.width - PAD * 2, 3)
            drawLines(self, UIFont.Small, lines, self.list.x + PAD, self.list.y + PAD, COLORS.dim, FONT_SMALL)
        end

        self:drawDetails()
        self:updateButtons()
    end

    drawStatus(self, self.addMissionButton.y)
end

function TM42_MissionConfigWindow:refreshMissions()
    if not self.list then
        return
    end

    if self.seqList then
        self:rebuildSequences()
    end

    local selected = self.list.items[self.list.selected or -1]
    local selectedID = selected and selected.item and selected.item.id
    local selectedIndex = self.list.selected or 1
    local query = string.gsub(string.gsub(lowerText(self.searchText or ""), "^%s+", ""), "%s+$", "")

    local function matchesQuery(mission)
        if query == "" then return true end
        return string.find(lowerText(TM42.getMissionTitle(mission)), query, 1, true)
            or string.find(lowerText(getMissionSummary(mission)), query, 1, true)
            or string.find(lowerText(getMissionTypeName(mission.type)), query, 1, true)
            or string.find(lowerText(mission.id), query, 1, true)
    end

    local function addMission(mission, extra)
        local entry = self.list:addItem(tostring(mission.id), mission) or self.list.items[#self.list.items]
        for key, value in pairs(extra or {}) do
            entry[key] = value
        end
        if mission.id == selectedID then
            selectedIndex = #self.list.items
        end
    end

    self.list:clear()
    local total = 0
    local sequenceID = self:getCurrentSequence()
    local typeFilter = string.sub(self.tabId or "", 1, 5) == "type:" and string.sub(self.tabId, 6) or nil

    if sequenceID then
        -- Visao de sequencia: passos numerados, agrupados por nivel (se houver).
        local ordered = getOrderedSequence(sequenceID)
        total = #ordered
        local canMove = query == ""
        local lastTier = nil
        local countByTier = {}
        local hasTiers = false
        for _, mission in ipairs(ordered) do
            local tier = mission.sequenceTier or 0
            countByTier[tier] = (countByTier[tier] or 0) + 1
            if tier > 0 then hasTiers = true end
        end

        for index, mission in ipairs(ordered) do
            local tier = mission.sequenceTier or 0
            if matchesQuery(mission) then
                if hasTiers and tier ~= lastTier then
                    local header = self.list:addItem("tier" .. tier, nil) or self.list.items[#self.list.items]
                    header.isHeader = true
                    header.height = getHeaderRowHeight()
                    header.header = { tier = tier, count = countByTier[tier] }
                    lastTier = tier
                end
                local previous, following = ordered[index - 1], ordered[index + 1]
                addMission(mission, {
                    step = index,
                    inSequence = true,
                    canMove = canMove,
                    canUp = previous ~= nil and (previous.sequenceTier or 0) == tier and (previous.sequenceStep or 1) == (mission.sequenceStep or 1),
                    canDown = following ~= nil and (following.sequenceTier or 0) == tier and (following.sequenceStep or 1) == (mission.sequenceStep or 1)
                })
            end
        end
    else
        for _, mission in ipairs(TM42.Missions or {}) do
            local inTab
            if self.tabId == "__all" then
                inTab = true
            elseif self.tabId == "__none" then
                inTab = mission.sequenceID == nil
            else
                inTab = mission.type == typeFilter
            end
            if inTab then
                total = total + 1
                if matchesQuery(mission) then
                    addMission(mission)
                end
            end
        end
    end

    local missionCount = 0
    for _, entry in ipairs(self.list.items) do
        if not entry.isHeader then missionCount = missionCount + 1 end
    end
    self.shownCount = missionCount
    self.totalCount = total

    -- Seleciona a missao anterior (ou a primeira linha que nao seja cabecalho).
    local pick = -1
    if #self.list.items > 0 then
        pick = math.max(1, math.min(selectedIndex, #self.list.items))
        if self.list.items[pick] and self.list.items[pick].isHeader then
            for index = pick, #self.list.items do
                if not self.list.items[index].isHeader then pick = index break end
            end
        end
        if self.list.items[pick] and self.list.items[pick].isHeader then pick = -1 end
    end
    self.list.selected = pick
    if pick > 0 then
        self.list:ensureVisible(pick)
    end
end


-- Troca o numero do nivel direto no cartao.
function TM42_MissionConfigWindow:promptTier(mission)
    local screenWidth, screenHeight = getScreenSize()
    local width, height = S(420), S(170)
    local box = ISTextBox:new(
        math.floor((screenWidth - width) / 2),
        math.floor((screenHeight - height) / 2),
        width,
        height,
        L("Tier_Prompt"),
        mission.sequenceTier and (mission.sequenceStep and (mission.sequenceTier .. "." .. mission.sequenceStep) or tostring(mission.sequenceTier)) or "",
        self,
        TM42_MissionConfigWindow.onTierConfirm,
        0,
        mission.id
    )
    box:initialise()
    box:addToUIManager()
    self.tm42TierBox = box
    if self.tm42JoypadData then
        box.player = self.tm42JoypadData.player
        box.prevFocus = self
        setJoypadFocus(box.player, box)
    end
end

function TM42_MissionConfigWindow.onTierConfirm(target, button, missionID)
    target.tm42TierBox = nil
    if not button or button.internal ~= "OK" then
        return
    end
    local mission = TM42.getMissionById(missionID)
    if not mission then return end
    local text = tostring(button.parent and button.parent.entry and button.parent.entry:getText() or "")
    local tierText, stepText = string.match(string.gsub(text, "%s+", ""), "^(%d+)[%.,]?(%d*)$")
    local number = math.floor(tonumber(tierText) or 0)
    local step = math.floor(tonumber(stepText) or 0)
    if number < 1 then
        number, step = false, false -- vazio/0 = sem nivel
    elseif number > 9 then
        number = 9
    end
    if step then
        step = (step >= 1) and math.min(step, 9) or false
    end
    target:setStatus(getText("IGUI_TM42_Config_Saving"), COLORS.amber)
    target:saveMissionPatch(mission, { sequenceTier = number, sequenceStep = step })
end

-- Envia uma alteracao parcial de uma missao (usado para reordenar).
function TM42_MissionConfigWindow:saveMissionPatch(mission, patch)
    local definition = TM42.MissionCatalog.getEditableDefinition(mission)
    if not definition then return end
    definition.title = mission.title
    definition.summary = mission.summary
    definition.description = mission.description
    definition.rawTitle, definition.rawSummary, definition.rawDescription = nil, nil, nil
    definition.rewardSpec = nil
    for key, value in pairs(patch) do
        definition[key] = value
    end
    if definition.sequenceTier == false then
        definition.sequenceTier = nil
    end
    if definition.sequenceStep == false then
        definition.sequenceStep = nil
    end

    local player = getPlayer()
    if isClient() then
        sendClientCommand(player, TM42.Module, "AdminSaveMission", {
            mission = definition,
            originalMissionID = mission.id
        })
        return
    end

    local executed, ok, result, snapshot = pcall(TM42.MissionCatalog.saveMission, definition, mission.id)
    if not executed then
        print("TM42: failed to reorder mission: " .. tostring(ok))
        ok, result = false, "storage_unavailable"
    end
    TM42.onMissionCatalogResult({
        ok = ok,
        reason = ok and nil or result,
        missionID = ok and result or nil,
        catalog = snapshot
    })
end

-- Sobe/desce uma missao dentro do mesmo nivel, religando a cadeia de pre-requisitos.
function TM42_MissionConfigWindow:moveMission(mission, direction)
    local sequenceID = mission.sequenceID
    if not sequenceID then return end
    local ordered = getOrderedSequence(sequenceID)
    local index
    for i, entry in ipairs(ordered) do
        if entry.id == mission.id then index = i end
    end
    local otherIndex = index and (index + direction) or nil
    local other = otherIndex and ordered[otherIndex] or nil
    if not other or (other.sequenceTier or 0) ~= (mission.sequenceTier or 0)
        or (other.sequenceStep or 1) ~= (mission.sequenceStep or 1) then
        return
    end

    local first, second = mission, other
    local secondIndex = otherIndex
    if direction < 0 then
        first, second = other, mission
        secondIndex = index
    end
    -- first vem antes de second; apos a troca, second vem antes de first.
    local after = ordered[secondIndex + 1]

    local firstOrder, secondOrder = first.sortOrder, second.sortOrder
    if firstOrder == secondOrder then
        secondOrder = firstOrder - 1
    end
    local patches = {
        [first.id] = { sortOrder = secondOrder },
        [second.id] = { sortOrder = firstOrder }
    }
    if second.prerequisiteMissionID == first.id then
        patches[second.id].prerequisiteMissionID = first.prerequisiteMissionID or ""
        patches[first.id].prerequisiteMissionID = second.id
        if after and after.prerequisiteMissionID == second.id then
            patches[after.id] = { prerequisiteMissionID = first.id }
        end
    end

    self:setStatus(getText("IGUI_TM42_Config_Saving"), COLORS.amber)
    local byId = { [first.id] = first, [second.id] = second }
    if after then byId[after.id] = after end
    for id, patch in pairs(patches) do
        self:saveMissionPatch(byId[id], patch)
    end
end

function TM42_MissionConfigWindow:setStatus(text, color)
    self.statusText = tostring(text or "")
    self.statusColor = color or COLORS.muted
end

function TM42_MissionConfigWindow:editMission(mission)
    TM42_MissionEditorWindow.open(mission, self.tm42JoypadData, self)
end

function TM42_MissionConfigWindow:confirmDeleteMission(mission)
    local screenWidth, screenHeight = getScreenSize()
    local width, height = ISModalDialog.CalcSize(420, 140, getText("IGUI_TM42_Config_DeleteConfirm", TM42.getMissionTitle(mission)))
    local modal = ISModalDialog:new(
        (screenWidth - width) / 2,
        (screenHeight - height) / 2,
        width,
        height,
        getText("IGUI_TM42_Config_DeleteConfirm", TM42.getMissionTitle(mission)),
        true,
        self,
        TM42_MissionConfigWindow.onDeleteConfirm,
        0,
        mission.id
    )
    modal:initialise()
    modal:addToUIManager()
    self.tm42DeleteModal = modal
    if self.tm42JoypadData then
        modal.player = self.tm42JoypadData.player
        modal.prevFocus = self
        setJoypadFocus(modal.player, modal)
    end
end

function TM42_MissionConfigWindow.onDeleteConfirm(target, button, missionID)
    target.tm42DeleteModal = nil
    if not button or button.internal ~= "YES" then
        return
    end

    target:setStatus(getText("IGUI_TM42_Config_Saving"), COLORS.amber)
    local player = getPlayer()
    if isClient() then
        sendClientCommand(player, TM42.Module, "AdminDeleteMission", { missionID = missionID })
        return
    end

    local ok, result, snapshot = TM42.MissionCatalog.deleteMission(missionID)
    TM42.onMissionCatalogResult({
        ok = ok,
        reason = ok and nil or result,
        missionID = ok and result or nil,
        catalog = snapshot
    })
end

function TM42_MissionConfigWindow.onAddMission(target)
    TM42_MissionEditorWindow.open(nil, target.tm42JoypadData, target, target:getCurrentSequence())
end

function TM42_MissionConfigWindow.onClose(target)
    target:close()
end

function TM42_MissionConfigWindow:close()
    TM42_MissionConfigWindow.lastWidth = math.floor(self:getWidth())
    TM42_MissionConfigWindow.lastHeight = math.floor(self:getHeight())
    TM42_MissionConfigWindow.lastX = math.floor(self:getX())
    TM42_MissionConfigWindow.lastY = math.floor(self:getY())

    self:setVisible(false)
    if self.searchBox and self.searchBox.unfocus then
        self.searchBox:unfocus()
    end
    if TM42_MissionEditorWindow.instance then
        TM42_MissionEditorWindow.instance:close()
    end
    if self.tm42DeleteModal then
        self.tm42DeleteModal.prevFocus = self.tm42PreviousFocus
        self.tm42DeleteModal:destroy()
        self.tm42DeleteModal = nil
    end
    if self.tm42SequenceBox then
        self.tm42SequenceBox:destroy()
        self.tm42SequenceBox = nil
    end
    TM42_Joypad.release(self)
    self:removeFromUIManager()
    TM42_MissionConfigWindow.instance = nil
end

function TM42_MissionConfigWindow:onGainJoypadFocus(data)
    TM42_Joypad.gain(self, data)
    self.list.stealJoypadFocusFromParent = false
    self.list:setJoypadFocused(true, data)
    self.addMissionButton:setJoypadButton(Joypad.Texture.YButton)
end

function TM42_MissionConfigWindow:onLoseJoypadFocus(data)
    self.list:setJoypadFocused(false, data)
    self.addMissionButton:clearJoypadButton()
    TM42_Joypad.lose(self, data)
end

-- Move a selecao pulando cabecalhos de nivel.
function TM42_MissionConfigWindow:moveListSelection(delta)
    local list = self.list
    local count = #list.items
    local index = (list.selected or 0)
    for _ = 1, count do
        index = index + delta
        if index < 1 or index > count then return end
        if not list.items[index].isHeader then
            list.selected = index
            list:ensureVisible(index)
            return
        end
    end
end
function TM42_MissionConfigWindow:onJoypadDirUp(data) self:moveListSelection(-1) end
function TM42_MissionConfigWindow:onJoypadDirDown(data) self:moveListSelection(1) end
function TM42_MissionConfigWindow:onJoypadDirLeft(data) end
function TM42_MissionConfigWindow:onJoypadDirRight(data) end
function TM42_MissionConfigWindow:onJoypadDown(button, data)
    if not TM42_Joypad.isPrimary(data) then return end
    if button == Joypad.BButton then self:close(); return end
    if not isMissionConfigAllowed(getPlayer()) then return end
    local selected = self.list.items[self.list.selected or -1]
    if selected and selected.isHeader then selected = nil end
    if button == Joypad.YButton then TM42_Joypad.click(self.addMissionButton)
    elseif selected and button == Joypad.AButton then self:editMission(selected.item)
    elseif selected and button == Joypad.XButton then self:confirmDeleteMission(selected.item) end
end
function TM42_MissionConfigWindow:getAPrompt() return getText("IGUI_TM42_Config_Edit") end
function TM42_MissionConfigWindow:getBPrompt() return getText("IGUI_TM42_Btn_Close") end
function TM42_MissionConfigWindow:getXPrompt() return getText("IGUI_TM42_Config_Delete") end
function TM42_MissionConfigWindow:getYPrompt() return getText("IGUI_TM42_Config_Add") end

function TM42_MissionConfigWindow.open()
    local player = getPlayer()
    if not isMissionConfigAllowed(player) then
        return
    end

    if TM42_MissionConfigWindow.instance then
        TM42_MissionConfigWindow.instance:bringToTop()
        return
    end

    if isClient() then
        sendClientCommand(player, TM42.Module, "RequestMissionCatalog", {})
    else
        TM42.MissionCatalog.loadPersistent()
    end

    TM42.ensureRegistryReady()
    local screenWidth, screenHeight = getScreenSize()
    local minWidth = math.min(CONFIG_MIN_WIDTH, screenWidth - 20)
    local minHeight = math.min(CONFIG_MIN_HEIGHT, screenHeight - 20)
    local width = math.max(minWidth, math.min(TM42_MissionConfigWindow.lastWidth or S(860), screenWidth - 20))
    local height = math.max(minHeight, math.min(TM42_MissionConfigWindow.lastHeight or S(540), screenHeight - 20))
    local x = TM42_MissionConfigWindow.lastX or math.floor((screenWidth - width) / 2)
    local y = TM42_MissionConfigWindow.lastY or math.floor((screenHeight - height) / 2)
    x = math.max(0, math.min(x, screenWidth - width))
    y = math.max(0, math.min(y, screenHeight - height))

    local window = TM42_MissionConfigWindow:new(x, y, width, height)
    window.minimumWidth = minWidth
    window.minimumHeight = minHeight
    window:initialise()
    window:instantiate()
    window:addToUIManager()
    window:setVisible(true)
    TM42_MissionConfigWindow.instance = window
end
-- ===========================================================================
-- Editor de missao em etapas: barra de etapas, cartoes de tipo e paineis de resumo.
-- Tudo desenhado por prerender; nenhum controle novo alem de paineis.
-- ===========================================================================
local WIZARD_STEPS = 5
local STEPPER_BOX = S(22)

local function stepName(index)
    return L("Wiz_Step" .. index)
end

-- ---------------------------------------------------------------------------
-- Barra de etapas (1..5), clicavel.
-- ---------------------------------------------------------------------------
function TM42_EditorStepper:new(editor)
    local o = ISPanel:new(0, 0, 100, STEPPER_BOX + S(14))
    setmetatable(o, self)
    self.__index = self
    o:noBackground()
    o.editor = editor
    return o
end

-- Largura de cada coluna e se cabe o nome de todas as etapas.
function TM42_EditorStepper:getMetrics()
    local colWidth = math.floor(self.width / WIZARD_STEPS)
    local longest = 0
    for index = 1, WIZARD_STEPS do
        longest = math.max(longest, textWidth(UIFont.Small, stepName(index)))
    end
    return colWidth, colWidth >= (STEPPER_BOX + 14 + longest)
end

function TM42_EditorStepper:prerender()
    local editor = self.editor
    local current = editor.step or 1
    local colWidth, allLabels = self:getMetrics()
    local boxY = 2
    for index = 1, WIZARD_STEPS do
        local x = (index - 1) * colWidth
        local color = COLORS.dim
        local fill = COLORS.row
        if index == current then
            color = COLORS.amber
            fill = { r = 0.23, g = 0.18, b = 0.08 }
        elseif editor.visited and editor.visited[index] then
            color = COLORS.success
        end
        self:drawRect(x, boxY, STEPPER_BOX, STEPPER_BOX, 1, fill.r, fill.g, fill.b)
        self:drawRectBorder(x, boxY, STEPPER_BOX, STEPPER_BOX, 1, color.r, color.g, color.b)
        self:drawTextCentre(tostring(index), x + math.floor(STEPPER_BOX / 2),
            boxY + math.floor((STEPPER_BOX - FONT_SMALL) / 2), color.r, color.g, color.b, 1, UIFont.Small)
        if allLabels or index == current then
            local name = fitText(UIFont.Small, stepName(index), colWidth - STEPPER_BOX - 12)
            self:drawText(name, x + STEPPER_BOX + 8, boxY + math.floor((STEPPER_BOX - FONT_SMALL) / 2),
                color.r, color.g, color.b, 1, UIFont.Small)
        end
    end
    -- Barra de progresso.
    local barY = boxY + STEPPER_BOX + 6
    self:drawRect(0, barY, self.width, 3, 1, COLORS.line.r, COLORS.line.g, COLORS.line.b)
    local filled = math.floor(self.width * current / WIZARD_STEPS)
    self:drawRect(0, barY, filled, 3, 1, COLORS.amber.r, COLORS.amber.g, COLORS.amber.b)
end

function TM42_EditorStepper:onMouseDown(x, y)
    local colWidth = self:getMetrics()
    if colWidth > 0 then
        local index = math.floor(x / colWidth) + 1
        if index >= 1 and index <= WIZARD_STEPS then
            self.editor:goToStep(index)
        end
    end
    return true
end

-- ---------------------------------------------------------------------------
-- Cartoes do tipo da missao (etapa 1).
-- ---------------------------------------------------------------------------
local CARD_HEIGHT = FONT_MEDIUM + FONT_SMALL + S(22)

function TM42_EditorTypeCards:new(editor)
    local o = ISPanel:new(0, 0, 100, CARD_HEIGHT)
    setmetatable(o, self)
    self.__index = self
    o:noBackground()
    o.editor = editor
    o.types = {}
    return o
end

function TM42_EditorTypeCards:setTypes(types)
    self.types = types or {}
end

function TM42_EditorTypeCards:fitToWidth(width)
    self:setWidth(width)
    local gap = S(8)
    self.columns = width >= S(720) and 3 or 2
    local rows = math.max(1, math.ceil(#self.types / self.columns))
    self.cardWidth = math.floor((width - gap * (self.columns - 1)) / self.columns)
    self.gap = gap
    self:setHeight(rows * CARD_HEIGHT + (rows - 1) * gap)
end

function TM42_EditorTypeCards:cardAt(x, y)
    if not self.cardWidth then return nil end
    for index = 1, #self.types do
        local col = (index - 1) % self.columns
        local row = math.floor((index - 1) / self.columns)
        local cx = col * (self.cardWidth + self.gap)
        local cy = row * (CARD_HEIGHT + self.gap)
        if x >= cx and x < cx + self.cardWidth and y >= cy and y < cy + CARD_HEIGHT then
            return index
        end
    end
    return nil
end

function TM42_EditorTypeCards:prerender()
    if not self.cardWidth then return end
    local selected = self.editor.typeCombo and self.editor.typeCombo:getSelectedData() or nil
    local hover = nil
    if self.isMouseOver and self:isMouseOver() then
        hover = self:cardAt(self:getMouseX(), self:getMouseY())
    end
    for index, typeId in ipairs(self.types) do
        local col = (index - 1) % self.columns
        local row = math.floor((index - 1) / self.columns)
        local cx = col * (self.cardWidth + self.gap)
        local cy = row * (CARD_HEIGHT + self.gap)
        local isSelected = typeId == selected
        local bg = isSelected and COLORS.rowSelected or (hover == index and COLORS.rowHover or COLORS.row)
        local border = isSelected and COLORS.amber or COLORS.rowBorder
        self:drawRect(cx, cy, self.cardWidth, CARD_HEIGHT, 1, bg.r, bg.g, bg.b)
        self:drawRectBorder(cx, cy, self.cardWidth, CARD_HEIGHT, 1, border.r, border.g, border.b)

        local icon = CARD_HEIGHT - S(16)
        local ix, iy = cx + S(8), cy + S(8)
        local iconColor = isSelected and COLORS.amber or COLORS.dim
        self:drawRect(ix, iy, icon, icon, 1, 0.07, 0.07, 0.08)
        self:drawRectBorder(ix, iy, icon, icon, 1, iconColor.r, iconColor.g, iconColor.b)
        local letter = (TM42.getMissionTypeData(typeId) or {}).fallbackLetter or "M"
        self:drawTextCentre(tostring(letter), ix + math.floor(icon / 2),
            iy + math.floor((icon - FONT_MEDIUM) / 2), iconColor.r, iconColor.g, iconColor.b, 1, UIFont.Medium)

        local tx = ix + icon + S(10)
        local room = cx + self.cardWidth - tx - S(6)
        local titleColor = isSelected and COLORS.text or COLORS.muted
        local titleFont = room >= S(170) and UIFont.Medium or UIFont.Small
        local titleHeight = room >= S(170) and FONT_MEDIUM or FONT_SMALL
        self:drawText(fitText(titleFont, getMissionTypeName(typeId), room), tx, cy + S(7) + (FONT_MEDIUM - titleHeight),
            titleColor.r, titleColor.g, titleColor.b, 1, titleFont)
        local descKey = "Type_Desc_" .. typeId
        local desc = L(descKey)
        if desc == descKey then desc = "" end
        self:drawText(fitText(UIFont.Small, desc, room), tx, cy + S(7) + FONT_MEDIUM + 2,
            COLORS.dim.r, COLORS.dim.g, COLORS.dim.b, 1, UIFont.Small)
    end
end

function TM42_EditorTypeCards:onMouseDown(x, y)
    local index = self:cardAt(x, y)
    if index and self.types[index] then
        self.editor:selectType(self.types[index])
    end
    return true
end

-- ---------------------------------------------------------------------------
-- Painel de linhas: "table" (resumo), "list" (trilha) e "box" (previa verde).
-- ---------------------------------------------------------------------------
function TM42_EditorRows:new(mode)
    local o = ISPanel:new(0, 0, 100, FONT_SMALL + S(14))
    setmetatable(o, self)
    self.__index = self
    o:noBackground()
    o.mode = mode or "table"
    o.rows = {}
    o.title = ""
    o.text = ""
    return o
end

function TM42_EditorRows:setRows(rows)
    self.rows = rows or {}
end

function TM42_EditorRows:setBox(title, text)
    self.title = title or ""
    self.text = text or ""
end

function TM42_EditorRows:fitToWidth(width)
    self:setWidth(width)
    local line = FONT_SMALL + 1
    local padY = S(7)
    self.labelWidth = math.min(S(120), math.floor(width * 0.28))
    if self.mode == "box" then
        self.lines = wrapText(UIFont.Small, self.text, width - S(24), nil)
        self:setHeight(S(14) + FONT_SMALL + 4 + #self.lines * line)
    elseif self.mode == "list" then
        self:setHeight(math.max(1, #self.rows) * (FONT_SMALL + S(14)))
    else
        local total = 0
        for _, row in ipairs(self.rows) do
            row.lines = wrapText(UIFont.Small, tostring(row.b or ""), width - self.labelWidth - S(24), nil)
            row.height = #row.lines * line + padY * 2
            total = total + row.height
        end
        self:setHeight(math.max(FONT_SMALL + S(14), total))
    end
end

function TM42_EditorRows:prerender()
    local w, h = self.width, self.height
    if self.mode == "box" then
        self:drawRect(0, 0, w, h, 1, 0.063, 0.10, 0.047)
        self:drawRectBorder(0, 0, w, h, 1, 0.24, 0.35, 0.18)
        self:drawText(upperText(self.title), S(12), S(7), 0.54, 0.65, 0.48, 1, UIFont.Small)
        local y = S(7) + FONT_SMALL + 4
        for _, text in ipairs(self.lines or {}) do
            self:drawText(text, S(12), y, 0.81, 0.91, 0.75, 1, UIFont.Small)
            y = y + FONT_SMALL + 1
        end
        return
    end

    self:drawRect(0, 0, w, h, 1, 0.05, 0.05, 0.055)
    self:drawRectBorder(0, 0, w, h, 1, COLORS.line.r, COLORS.line.g, COLORS.line.b)

    if self.mode == "list" then
        local rowHeight = FONT_SMALL + S(14)
        if #self.rows == 0 then
            self:drawText(fitText(UIFont.Small, self.text, w - S(24)), S(12), S(7),
                COLORS.dim.r, COLORS.dim.g, COLORS.dim.b, 1, UIFont.Small)
            return
        end
        for index, row in ipairs(self.rows) do
            local y = (index - 1) * rowHeight
            local color = COLORS.muted
            if row.hl then
                color = { r = 0.96, g = 0.80, b = 0.45 }
                self:drawRect(0, y, w, rowHeight, 1, 0.14, 0.10, 0.04)
                self:drawRect(0, y, 3, rowHeight, 1, COLORS.amber.r, COLORS.amber.g, COLORS.amber.b)
            end
            if index > 1 then
                self:drawRect(0, y, w, 1, 1, COLORS.line.r, COLORS.line.g, COLORS.line.b)
            end
            local right = tostring(row.b or "")
            local rightWidth = textWidth(UIFont.Small, right)
            self:drawText(fitText(UIFont.Small, row.a, w - rightWidth - S(36)), S(12), y + S(7),
                color.r, color.g, color.b, 1, UIFont.Small)
            self:drawTextRight(right, w - S(12), y + S(7), color.r, color.g, color.b, 1, UIFont.Small)
        end
        return
    end

    -- table
    local y = 0
    for index, row in ipairs(self.rows) do
        if index > 1 then
            self:drawRect(0, y, w, 1, 1, COLORS.line.r, COLORS.line.g, COLORS.line.b)
        end
        self:drawText(tostring(row.a or ""), S(12), y + S(7), COLORS.dim.r, COLORS.dim.g, COLORS.dim.b, 1, UIFont.Small)
        local ty = y + S(7)
        for lineIndex, text in ipairs(row.lines or {}) do
            self:drawText(text, self.labelWidth + S(12), ty, COLORS.text.r, COLORS.text.g, COLORS.text.b, 1, UIFont.Small)
            if lineIndex == 1 and row.tag and row.tag ~= "" then
                drawChip(self, row.tag, self.labelWidth + S(12) + textWidth(UIFont.Small, text) + 10, ty - 2, COLORS.amber)
            end
            ty = ty + FONT_SMALL + 1
        end
        y = y + (row.height or 0)
    end
end
local function isProfessionTrail(sequenceID)
    return TM42.isProfessionSequence ~= nil and TM42.isProfessionSequence(sequenceID) == true
end

local function isStoryTrail(sequenceID)
    return TM42.isStorySequence ~= nil and TM42.isStorySequence(sequenceID) == true
end

local function isWeeklyTrail(sequenceID)
    return TM42.isWeeklySequence ~= nil and TM42.isWeeklySequence(sequenceID) == true
end

-- Tipo (season/profession/story) de uma trilha existente; a trilha manda sobre o que foi salvo.
local function sequenceKindOf(sequenceID, savedKind)
    if sequenceID ~= nil and sequenceID ~= "" then
        if TM42.isDiscoverySequence(sequenceID) then return "discovery" end
        if isProfessionTrail(sequenceID) then return "profession" end
        if isStoryTrail(sequenceID) then return "story" end
        if isWeeklyTrail(sequenceID) then return "weekly" end
    end
    return TM42.normalizeTrailKind(savedKind) or "season"
end


-- ===========================================================================
-- Formulario de missao: secoes, duas colunas quando ha espaco, textos que quebram
-- ===========================================================================
function TM42_AdminHeading:new(text)
    local o = ISPanel:new(0, 0, 100, FONT_SMALL + S(10))
    setmetatable(o, self)
    self.__index = self
    o:noBackground()
    o.text = text
    return o
end

function TM42_AdminHeading:prerender()
    local text = upperText(self.text or "")
    self:drawText(text, 0, 2, COLORS.dim.r, COLORS.dim.g, COLORS.dim.b, 1, UIFont.Small)
    local used = textWidth(UIFont.Small, text) + 10
    if self.width > used then
        self:drawRect(used, math.floor(FONT_SMALL / 2) + 2, self.width - used, 1, 1, COLORS.line.r, COLORS.line.g, COLORS.line.b)
    end
end

function TM42_AdminHint:new(text)
    local o = ISPanel:new(0, 0, 100, FONT_SMALL)
    setmetatable(o, self)
    self.__index = self
    o:noBackground()
    o.text = text
    o.lines = { text }
    return o
end

function TM42_AdminHint:fitToWidth(width)
    self:setWidth(width)
    self.lines = wrapText(UIFont.Small, self.text, width, nil)
    self:setHeight(#self.lines * (FONT_SMALL + 1) + 2)
end

function TM42_AdminHint:prerender()
    drawLines(self, UIFont.Small, self.lines or {}, 0, 0, COLORS.dim, FONT_SMALL + 1)
end

function TM42_MissionEditorBody:new(x, y, width, height)
    local o = ISPanel:new(x, y, width, height)
    setmetatable(o, self)
    self.__index = self
    o:noBackground()
    o.isTM42FormScrollBody = true
    return o
end

function TM42_MissionEditorBody:initialise()
    ISPanel.initialise(self)
end

function TM42_MissionEditorBody:clampScroll()
    local minimum = math.min(0, self.height - self:getScrollHeight())
    self:setYScroll(math.max(minimum, math.min(0, self:getYScroll())))
end

function TM42_MissionEditorBody:onMouseWheel(del)
    local minimum = math.min(0, self.height - self:getScrollHeight())
    local nextY = self:getYScroll() - (del * 36)
    self:setYScroll(math.max(minimum, math.min(0, nextY)))
    self:updateScrollbars()
    return true
end

function TM42_MissionEditorBody:onResize()
    ISPanel.onResize(self)
    self:setScrollHeight(math.max(self.height, self.formContentHeight or self.height))
    self:clampScroll()
    self:updateScrollbars()
end

function TM42_MissionEditorBody:prerender()
    ISPanel.prerender(self)
    self:setStencilRect(0, 0, self.width, self.height)
end

function TM42_MissionEditorBody:render()
    ISPanel.render(self)
    self:clearStencilRect()
    self:repaintStencilRect(0, 0, self.width, self.height)
end

function TM42_MissionEditorWindow:new(x, y, width, height, mission)
    local o = ISCollapsableWindowJoypad:new(x, y, width, height)
    setmetatable(o, self)
    self.__index = self
    o.backgroundColor = COLORS.background
    o.borderColor = COLORS.border
    o.originalMission = mission
    o.definition = mission and TM42.MissionCatalog.getEditableDefinition(mission) or nil
    o.statusText = ""
    o.statusColor = COLORS.muted
    o.minimumWidth = EDITOR_MIN_WIDTH
    o.minimumHeight = EDITOR_MIN_HEIGHT
    o.title = mission and getText("IGUI_TM42_Config_EditTitle") or getText("IGUI_TM42_Config_NewTitle")
    o.resizable = true
    o.pin = true
    o.layoutWidth = -1
    o.layoutHeight = -1
    o.formWidth = -1
    o.presetSequence = nil
    return o
end

function TM42_MissionEditorWindow:initialise()
    ISCollapsableWindow.initialise(self)
end

function TM42_MissionEditorWindow:createChildren()
    ISCollapsableWindow.createChildren(self)

    local bodyY = self:titleBarHeight() + 8
    local bodyHeight = math.max(S(160), getFooterTop(self) - STATUS_HEIGHT - 4 - bodyY)

    self.body = TM42_MissionEditorBody:new(PAD, bodyY, self.width - (PAD * 2), bodyHeight)
    initChild(self, self.body)
    self.body:setScrollChildren(true)
    self.body:addScrollBars(false)
    self.body.vscroll.doSetStencil = false

    local fieldX = PAD
    local fieldWidth = self.body.width - (PAD * 2)
    local entryHeight = FONT_SMALL + S(14)

    -- Cabecalhos de secao.
    self.positionHeading = initChild(self.body, TM42_AdminHeading:new(L("Section_Position")))
    self.rulesHeading = initChild(self.body, TM42_AdminHeading:new(L("Section_Rules")))
    self.infoHeading = initChild(self.body, TM42_AdminHeading:new(L("Section_Info")))
    self.objectiveHeading = initChild(self.body, TM42_AdminHeading:new(L("Section_Objective")))
    self.rewardsHeading = initChild(self.body, TM42_AdminHeading:new(L("Section_Rewards")))

    self.titleLabel = addLabel(self.body, fieldX, 0, getText("IGUI_TM42_Config_Field_Title"), COLORS.text, UIFont.Small)
    self.titleEntry = addTextEntry(self.body, fieldX, 0, fieldWidth, entryHeight, false)

    self.typeLabel = addLabel(self.body, fieldX, 0, getText("IGUI_TM42_Config_Field_Type"), COLORS.text, UIFont.Small)
    self.typeCombo = addCombo(self.body, fieldX, 0, fieldWidth, entryHeight, self, TM42_MissionEditorWindow.onTypeChanged)
    for _, typeId in ipairs(TYPE_IDS) do
        -- "refill" so aparece ao editar uma missao que ja e desse tipo.
        if typeId ~= "refill" or (self.originalMission and self.originalMission.type == "refill") then
            self.typeCombo:addOptionWithData(getMissionTypeName(typeId), typeId)
        end
    end

    self.visibilityLabel = addLabel(self.body, fieldX, 0, getText("IGUI_TM42_Config_Field_Visibility"), COLORS.text, UIFont.Small)
    self.visibilityCombo = addCombo(self.body, fieldX, 0, fieldWidth, entryHeight)
    self.visibilityCombo:addOptionWithData(getText("IGUI_TM42_Config_Visibility_Public"), "public")
    self.visibilityCombo:addOptionWithData(getText("IGUI_TM42_Config_Visibility_Admin"), "admin")

    self.descriptionLabel = addLabel(self.body, fieldX, 0, getText("IGUI_TM42_Config_Field_Description"), COLORS.text, UIFont.Small)
    self.descriptionEntry = addTextEntry(self.body, fieldX, 0, fieldWidth, FONT_SMALL * 4 + S(12), true)

    -- Historia: anotacao narrativa (diario, carta) e imagem do capitulo.
    self.storyLabel = addLabel(self.body, fieldX, 0, L("Field_Story"), COLORS.text, UIFont.Small)
    self.storyEntry = addTextEntry(self.body, fieldX, 0, fieldWidth, FONT_SMALL * 4 + S(12), true)
    self.storyImageLabel = addLabel(self.body, fieldX, 0, L("Field_StoryImage"), COLORS.text, UIFont.Small)
    self.storyImageEntry = addTextEntry(self.body, fieldX, 0, fieldWidth, entryHeight, false, L("Field_StoryImageHint"))
    self.storyImageEntry:setMaxTextLength(160)

    self.summaryLabel = addLabel(self.body, fieldX, 0, getText("IGUI_TM42_Config_Field_Summary"), COLORS.text, UIFont.Small)
    self.summaryEntry = addTextEntry(self.body, fieldX, 0, fieldWidth, FONT_SMALL * 2 + S(12), true)

    self.targetLabel = addLabel(self.body, fieldX, 0, getText("IGUI_TM42_Config_Field_Target"), COLORS.text, UIFont.Small)
    self.targetEntry = addTextEntry(self.body, fieldX, 0, fieldWidth, entryHeight, false)

    self.killsLabel = addLabel(self.body, fieldX, 0, getText("IGUI_TM42_Config_Field_Kills"), COLORS.text, UIFont.Small)
    self.killsEntry = addTextEntry(self.body, fieldX, 0, fieldWidth, entryHeight, false)

    self.distanceLabel = addLabel(self.body, fieldX, 0, getText("IGUI_TM42_Config_Field_Distance"), COLORS.text, UIFont.Small)
    self.distanceEntry = addTextEntry(self.body, fieldX, 0, fieldWidth, entryHeight, false)

    -- Campos do tipo "reach" (Ir ate um local).
    self.reachXLabel = addLabel(self.body, fieldX, 0, L("Field_ReachX"), COLORS.text, UIFont.Small)
    self.reachXEntry = addTextEntry(self.body, fieldX, 0, fieldWidth, entryHeight, false)
    self.reachYLabel = addLabel(self.body, fieldX, 0, L("Field_ReachY"), COLORS.text, UIFont.Small)
    self.reachYEntry = addTextEntry(self.body, fieldX, 0, fieldWidth, entryHeight, false)
    self.reachZLabel = addLabel(self.body, fieldX, 0, L("Field_ReachZ"), COLORS.text, UIFont.Small)
    self.reachZEntry = addTextEntry(self.body, fieldX, 0, fieldWidth, entryHeight, false, "0")
    self.reachRadiusLabel = addLabel(self.body, fieldX, 0, L("Field_ReachRadius"), COLORS.text, UIFont.Small)
    self.reachRadiusEntry = addTextEntry(self.body, fieldX, 0, fieldWidth, entryHeight, false, tostring(TM42.GotoRadiusDefault or 15))
    self.ambushCountLabel = addLabel(self.body, fieldX, 0, L("Field_AmbushCount"), COLORS.text, UIFont.Small)
    self.ambushCountEntry = addTextEntry(self.body, fieldX, 0, fieldWidth, entryHeight, false, "0")
    self.ambushDelayLabel = addLabel(self.body, fieldX, 0, L("Field_AmbushDelay"), COLORS.text, UIFont.Small)
    self.ambushDelayEntry = addTextEntry(self.body, fieldX, 0, fieldWidth, entryHeight, false, tostring(TM42.AmbushDefaultDelay or 5))
    self.ambushRadiusLabel = addLabel(self.body, fieldX, 0, L("Field_AmbushRadius"), COLORS.text, UIFont.Small)
    self.ambushRadiusEntry = addTextEntry(self.body, fieldX, 0, fieldWidth, entryHeight, false, tostring(TM42.AmbushDefaultSpawnRadius or 4))
    self.ambushFailLabel = addLabel(self.body, fieldX, 0, L("Field_AmbushFail"), COLORS.text, UIFont.Small)
    self.ambushFailEntry = addTextEntry(self.body, fieldX, 0, fieldWidth, entryHeight, false, "0")
    self.ambushOutfitLabel = addLabel(self.body, fieldX, 0, L("Field_AmbushOutfit"), COLORS.text, UIFont.Small)
    self.ambushOutfitEntry = addTextEntry(self.body, fieldX, 0, fieldWidth, entryHeight, false)
    self.ambushHint = initChild(self.body, TM42_AdminHint:new(L("Ambush_Hint")))
    self.ambushHint:setVisible(false)
    self.reachHereButton = addButton(self.body, fieldX, 0, S(200), BUTTON_HEIGHT - S(4), L("Reach_Btn_Here"), self, TM42_MissionEditorWindow.onUseMyPosition, "default")
    self.reachHereButton:setVisible(false)
    self.reachHint = initChild(self.body, TM42_AdminHint:new(L("Reach_Hint")))
    self.reachHint:setVisible(false)

    self.itemLabel = addLabel(self.body, fieldX, 0, getText("IGUI_TM42_Config_Field_Item"), COLORS.text, UIFont.Small)
    self.itemEntry = addTextEntry(self.body, fieldX, 0, fieldWidth, entryHeight, false, "Base.Plank")

    self.itemHint = initChild(self.body, TM42_AdminHint:new(L("Item_VariantHint")))
    self.itemHint:setVisible(false)

    self.consumeLabel = addLabel(self.body, fieldX, 0, getText("IGUI_TM42_Config_Field_Consume"), COLORS.text, UIFont.Small)
    self.consumeCombo = addCombo(self.body, fieldX, 0, fieldWidth, entryHeight)
    self.consumeCombo:addOptionWithData(getText("IGUI_TM42_Config_KeepItems"), "keep")
    self.consumeCombo:addOptionWithData(getText("IGUI_TM42_Config_ConsumeItems"), "consume")

    self.rewardsLabel = addLabel(self.body, fieldX, 0, getText("IGUI_TM42_Config_Field_Rewards"), COLORS.text, UIFont.Small)
    self.rewardsEntry = addTextEntry(self.body, fieldX, 0, fieldWidth, FONT_SMALL * 3 + S(12), true, "Base.Hammer x1; pool:tool x1")
    self.coinsLabel = addLabel(self.body, fieldX, 0, L("Field_Coins"), COLORS.text, UIFont.Small)
    self.coinsEntry = addTextEntry(self.body, fieldX, 0, S(160), entryHeight, false, "0")
    self.coinsEntry:setMaxTextLength(7)
    if self.coinsEntry.setOnlyNumbers then self.coinsEntry:setOnlyNumbers(true) end
    self.coinsHint = initChild(self.body, TM42_AdminHint:new(L("Coins_Hint")))

    -- XP de habilidade e modo de entrega (item/moeda/XP).
    self.xpPerkLabel = addLabel(self.body, fieldX, 0, L("Field_XpPerk"), COLORS.text, UIFont.Small)
    self.xpPerkCombo = addCombo(self.body, fieldX, 0, fieldWidth, entryHeight)
    self.xpPerkCombo:addOptionWithData(L("Xp_None"), "")
    for _, perk in ipairs(TM42.getSelectableXpPerks()) do
        self.xpPerkCombo:addOptionWithData(perk.name, perk.id)
    end
    self.xpAmountLabel = addLabel(self.body, fieldX, 0, L("Field_XpAmount"), COLORS.text, UIFont.Small)
    self.xpAmountEntry = addTextEntry(self.body, fieldX, 0, S(160), entryHeight, false, "0")
    self.xpAmountEntry:setMaxTextLength(6)
    if self.xpAmountEntry.setOnlyNumbers then self.xpAmountEntry:setOnlyNumbers(true) end
    self.rewardModeLabel = addLabel(self.body, fieldX, 0, L("Field_RewardMode"), COLORS.text, UIFont.Small)
    self.rewardModeCombo = addCombo(self.body, fieldX, 0, fieldWidth, entryHeight)
    for _, modeId in ipairs(TM42.REWARD_MODES) do
        self.rewardModeCombo:addOptionWithData(L("Mode_" .. modeId), modeId)
    end
    self.xpHint = initChild(self.body, TM42_AdminHint:new(L("Xp_Hint")))
    self.rewardsPickButton = addButton(self.body, fieldX, 0, S(180), BUTTON_HEIGHT - S(4), L("Picker_Btn_Rewards"), self, TM42_MissionEditorWindow.onPickRewards, "default")
    self.itemPickButton = addButton(self.body, fieldX, 0, S(180), BUTTON_HEIGHT - S(4), L("Picker_Btn_Item"), self, TM42_MissionEditorWindow.onPickItem, "default")
    self.itemPickButton:setVisible(false)
    self.rewardsHint = initChild(self.body, TM42_AdminHint:new(L("Rewards_Hint")))

    self.sequenceLabel = addLabel(self.body, fieldX, 0, L("Field_Sequence"), COLORS.text, UIFont.Small)
    self.sequenceCombo = addCombo(self.body, fieldX, 0, fieldWidth, entryHeight, self, TM42_MissionEditorWindow.onSequenceChanged)
    self.sequenceCombo:addOptionWithData(L("Seq_None"), "")
    local knownSequences = {}
    for _, sequence in ipairs(TM42.getSequences and TM42.getSequences(nil) or {}) do
        knownSequences[sequence.id] = true
        self.sequenceCombo:addOptionWithData(sequence.name, sequence.id)
    end
    local extraSequence = self.presetSequence
    if extraSequence and extraSequence ~= "" and not knownSequences[extraSequence] then
        self.sequenceCombo:addOptionWithData(TM42.getSequenceDisplayName(extraSequence), extraSequence)
    end
    self.newSequenceLabel = addLabel(self.body, fieldX, 0, L("Seq_NewField"), COLORS.text, UIFont.Small)
    self.newSequenceEntry = addTextEntry(self.body, fieldX, 0, fieldWidth, entryHeight, false, L("Seq_NewPlaceholder"))
    self.newSequenceEntry:setMaxTextLength(60)
    -- Tipo da trilha: temporada (limite de 3 por vez) ou profissao (1 trilha escolhida, espaco proprio).
    self.kindLabel = addLabel(self.body, fieldX, 0, L("Field_TrailKind"), COLORS.text, UIFont.Small)
    self.kindCombo = addCombo(self.body, fieldX, 0, fieldWidth, entryHeight, self, TM42_MissionEditorWindow.onKindChanged)
    self.kindCombo:addOptionWithData(L("Kind_Season"), "season")
    self.kindCombo:addOptionWithData(L("Kind_Profession"), "profession")
    self.kindCombo:addOptionWithData(L("Kind_Story"), "story")
    self.kindCombo:addOptionWithData(L("Kind_Weekly"), "weekly")
    self.kindCombo:addOptionWithData(L("Kind_Discovery"), "discovery")
    self.sequenceHint = initChild(self.body, TM42_AdminHint:new(""))

    self.tierLabel = addLabel(self.body, fieldX, 0, L("Field_Tier"), COLORS.text, UIFont.Small)
    self.tierCombo = addCombo(self.body, fieldX, 0, fieldWidth, entryHeight)
    self.tierCombo:addOptionWithData(L("Tier_None"), 0)
    for tier = 1, 9 do
        local tierName = tier <= 3 and getTextOrNull and getTextOrNull("IGUI_TM42_Tier_" .. tier) or nil
        if tierName and tierName ~= "" then
            self.tierCombo:addOptionWithData(tier .. " - " .. tierName, tier)
        else
            self.tierCombo:addOptionWithData(L("Tier_Fallback", tier), tier)
        end
    end

    self.stepLabel = addLabel(self.body, fieldX, 0, L("Field_Step"), COLORS.text, UIFont.Small)
    self.stepCombo = addCombo(self.body, fieldX, 0, fieldWidth, entryHeight)
    self.stepCombo:addOptionWithData(L("Step_None"), 0)
    for step = 1, 9 do
        self.stepCombo:addOptionWithData(L("Step_Option", step), step)
    end

    self.prerequisiteLabel = addLabel(self.body, fieldX, 0, getText("IGUI_TM42_Config_Field_Prerequisite"), COLORS.text, UIFont.Small)
    self.prerequisiteCombo = addCombo(self.body, fieldX, 0, fieldWidth, entryHeight)
    self.prerequisiteCombo:addOptionWithData(getText("IGUI_TM42_Config_None"), "")
    for _, mission in ipairs(TM42.Missions or {}) do
        if not self.originalMission or mission.id ~= self.originalMission.id then
            local optionText = TM42.getMissionTitle(mission)
            if mission.sequenceID then
                optionText = optionText .. "  [" .. TM42.getSequenceDisplayName(mission.sequenceID) .. "]"
            end
            self.prerequisiteCombo:addOptionWithData(optionText, mission.id)
        end
    end

    self.repeatLabel = addLabel(self.body, fieldX, 0, getText("IGUI_TM42_Config_Field_Repeat"), COLORS.text, UIFont.Small)
    self.repeatCombo = addCombo(self.body, fieldX, 0, fieldWidth, entryHeight)
    self.repeatCombo:addOptionWithData(getText("IGUI_TM42_Config_OneTime"), "once")
    self.repeatCombo:addOptionWithData(getText("IGUI_TM42_Config_Repeatable"), "repeat")

    self.letterLabel = addLabel(self.body, fieldX, 0, getText("IGUI_TM42_Config_Field_Letter"), COLORS.text, UIFont.Small)
    self.letterEntry = addTextEntry(self.body, fieldX, 0, S(90), entryHeight, false, "M")
    self.letterEntry:setMaxTextLength(1)

    -- Etapas (modo assistente): barra, cartoes, previas e botoes de navegacao.
    self.step = 1
    self.visited = { [1] = true }
    self.advanced = TM42_MissionEditorWindow.lastAdvanced == true
    self.wizTypeHeading = initChild(self.body, TM42_AdminHeading:new(L("Wiz_TypeHeading")))
    self.wizObjHeading = initChild(self.body, TM42_AdminHeading:new(L("Wiz_ObjHeading")))
    self.wizRewardsHeading = initChild(self.body, TM42_AdminHeading:new(L("Wiz_RewardsHeading")))
    self.wizDeliverHeading = initChild(self.body, TM42_AdminHeading:new(L("Wiz_DeliverHeading")))
    self.wizTrailHeading = initChild(self.body, TM42_AdminHeading:new(L("Wiz_TrailHeading")))
    self.wizTrailListHeading = initChild(self.body, TM42_AdminHeading:new(L("Wiz_TrailListTitle")))
    self.wizSummaryHeading = initChild(self.body, TM42_AdminHeading:new(L("Wiz_SummaryHeading")))
    self.wizAmbushHeading = initChild(self.body, TM42_AdminHeading:new(L("Wiz_AmbushTitle")))
    self.wizAmbushSub = initChild(self.body, TM42_AdminHint:new(L("Wiz_AmbushSub")))
    self.wizRewardsNone = initChild(self.body, TM42_AdminHint:new(L("Wiz_RewardsNone")))
    self.wizTrailHint = initChild(self.body, TM42_AdminHint:new(L("Wiz_TrailHint")))
    self.typeCards = initChild(self.body, TM42_EditorTypeCards:new(self))
    local cardTypes = {}
    for _, typeId in ipairs(TYPE_IDS) do
        if typeId ~= "refill" or (self.originalMission and self.originalMission.type == "refill") then
            cardTypes[#cardTypes + 1] = typeId
        end
    end
    self.typeCards:setTypes(cardTypes)
    self.rewardPreview = initChild(self.body, TM42_EditorRows:new("box"))
    self.trailRows = initChild(self.body, TM42_EditorRows:new("list"))
    self.summaryRows = initChild(self.body, TM42_EditorRows:new("table"))
    self.ambushToggle = addButton(self.body, fieldX, 0, S(300), BUTTON_HEIGHT - S(4), L("Wiz_AmbushOff"), self, TM42_MissionEditorWindow.onToggleAmbush, "default")
    self.globalOn = false
    self.globalToggle = addButton(self.body, fieldX, 0, S(300), BUTTON_HEIGHT - S(4), L("Wiz_GlobalOff"), self, TM42_MissionEditorWindow.onToggleGlobal, "default")
    self.globalHint = initChild(self.body, TM42_AdminHint:new(L("Wiz_GlobalHint")))
    self.globalKillsLabel = addLabel(self.body, fieldX, 0, L("Global_Field_Kills"), COLORS.text, UIFont.Small)
    self.globalKillsEntry = addTextEntry(self.body, fieldX, 0, fieldWidth, entryHeight, false)
    self.globalNeedsLabel = addLabel(self.body, fieldX, 0, L("Global_Field_Needs"), COLORS.text, UIFont.Small)
    self.globalNeedsEntry = addTextEntry(self.body, fieldX, 0, fieldWidth, entryHeight, false)
    self.globalNeedsPick = addButton(self.body, fieldX, 0, S(180), BUTTON_HEIGHT - S(4), L("Picker_Btn_Rewards"), self, TM42_MissionEditorWindow.onPickGlobalNeeds, "default")
    self.globalDaysLabel = addLabel(self.body, fieldX, 0, L("Global_Field_Days"), COLORS.text, UIFont.Small)
    self.globalDaysEntry = addTextEntry(self.body, fieldX, 0, fieldWidth, entryHeight, false)
    self.globalDaysEntry:setText(tostring(TM42.Global and TM42.Global.DEFAULT_DAYS or 7))
    self.advToggle = addButton(self.body, fieldX, 0, S(300), BUTTON_HEIGHT - S(4), L("Wiz_AdvOpen"), self, TM42_MissionEditorWindow.onToggleTrailAdvanced, "default")
    self.stepper = initChild(self, TM42_EditorStepper:new(self))
    self.backButton = addButton(self, PAD, getFooterTop(self), S(100), BUTTON_HEIGHT, L("Wiz_Back"), self, TM42_MissionEditorWindow.onBack, "default")
    self.nextButton = addButton(self, PAD, getFooterTop(self), S(130), BUTTON_HEIGHT, L("Wiz_Next"), self, TM42_MissionEditorWindow.onNext, "primary")
    self.modeButton = addButton(self, PAD, getFooterTop(self), S(200), BUTTON_HEIGHT, L("Wiz_ModeAdvanced"), self, TM42_MissionEditorWindow.onToggleMode, "default")
    self.modeButton.borderColor = { r = 0, g = 0, b = 0, a = 0 }
    self.modeButton.backgroundColor = { r = 0, g = 0, b = 0, a = 0 }
    self.modeButton.backgroundColorMouseOver = { r = 0.1, g = 0.1, b = 0.11, a = 1 }
    self.modeButton.textColor = { r = COLORS.dim.r, g = COLORS.dim.g, b = COLORS.dim.b, a = 1 }

    self.saveButton = addButton(
        self,
        PAD,
        getFooterTop(self),
        self.width - (PAD * 2),
        BUTTON_HEIGHT,
        upperText(getText("IGUI_TM42_Config_Save")),
        self,
        TM42_MissionEditorWindow.onSave,
        "primary"
    )

    configureNativeWindowChrome(self)
    self:populateFields()
    self:applyLayout(true)
end

-- Topo do corpo: abaixo da barra de titulo e (no modo em etapas) da barra de etapas.
function TM42_MissionEditorWindow:getBodyTop()
    local top = self:titleBarHeight() + 8
    if not self.advanced and self.stepper then
        top = top + self.stepper.height + 10
    end
    return top
end

-- Dimensiona corpo e rodape; refaz o formulario quando a largura muda.
function TM42_MissionEditorWindow:applyLayout(force)
    if not self.body or not self.saveButton then
        return
    end

    local width = math.floor(self:getWidth())
    local height = math.floor(self:getHeight())
    if not force and self.layoutWidth == width and self.layoutHeight == height then
        return
    end
    self.layoutWidth = width
    self.layoutHeight = height

    self:layoutChrome()

    if self.titleEntry and self.typeCombo then
        self:layoutForm(true)
    end
end

-- Barra de etapas, corpo e botoes do rodape conforme o modo (etapas ou tela unica).
function TM42_MissionEditorWindow:layoutChrome()
    local width = math.floor(self:getWidth())
    local wizard = not self.advanced
    local last = (self.step or 1) >= WIZARD_STEPS

    self.stepper:setVisible(wizard)
    if wizard then
        self.stepper:setX(PAD)
        self.stepper:setY(self:titleBarHeight() + 8)
        self.stepper:setWidth(width - PAD * 2)
    end

    local bodyY = self:getBodyTop()
    local buttonY = getFooterTop(self)
    local bodyHeight = math.max(S(120), buttonY - STATUS_HEIGHT - 4 - bodyY)
    self.body:setX(PAD)
    self.body:setY(bodyY)
    self.body:setWidth(width - PAD * 2)
    self.body:setHeight(bodyHeight)

    -- Rodape: [modo] ........ [Voltar] [Proximo | Salvar]
    local gap = S(8)
    local saveWidth = wizard and S(170) or S(220)
    local right = width - PAD
    self.saveButton:setVisible(last or not wizard)
    self.saveButton:setWidth(saveWidth)
    self.saveButton:setHeight(BUTTON_HEIGHT)
    self.saveButton:setY(buttonY)
    self.saveButton:setX(right - saveWidth)

    self.nextButton:setVisible(wizard and not last)
    self.nextButton:setWidth(S(130))
    self.nextButton:setHeight(BUTTON_HEIGHT)
    self.nextButton:setY(buttonY)
    self.nextButton:setX(right - S(130))

    self.backButton:setVisible(wizard)
    self.backButton:setWidth(S(100))
    self.backButton:setHeight(BUTTON_HEIGHT)
    self.backButton:setY(buttonY)
    self.backButton:setX(right - (last and saveWidth or S(130)) - gap - S(100))
    self.backButton:setEnable((self.step or 1) > 1)

    local modeText = wizard and L("Wiz_ModeAdvanced") or L("Wiz_ModeSteps")
    self.modeButton:setTitle(modeText)
    local modeRight = wizard and (self.backButton.x - gap) or (self.saveButton.x - gap)
    local modeWidth = math.min(textWidth(UIFont.Small, modeText) + S(20), math.max(S(80), modeRight - PAD))
    self.modeButton:setWidth(modeWidth)
    self.modeButton:setHeight(BUTTON_HEIGHT)
    self.modeButton:setX(PAD)
    self.modeButton:setY(buttonY)

    local baseTitle = self.originalMission and getText("IGUI_TM42_Config_EditTitle") or getText("IGUI_TM42_Config_NewTitle")
    if wizard then
        self.title = baseTitle .. " - " .. L("Wiz_StepOf", self.step or 1, WIZARD_STEPS)
    else
        self.title = baseTitle
    end
end

-- Cria o "fluxo" de posicionamento do formulario (linhas, colunas, blocos).
function TM42_MissionEditorWindow:newFlow()
    local flow = {}
    local bodyWidth = self.body.vscroll and (self.body.width - 14) or self.body.width
    local x = PAD
    local width = math.max(S(120), bodyWidth - (PAD * 2))
    local twoColumns = width >= TWO_COLUMN_WIDTH - PAD * 2
    local columnGap = PAD
    local columnWidth = twoColumns and math.floor((width - columnGap) / 2) or width
    local labelGap = 4
    local fieldGap = S(12)
    local y = 8
    local rowTop = y
    local rowBottom = y

    flow.width = width
    flow.bodyWidth = bodyWidth
    flow.fieldGap = fieldGap

    function flow.space(amount)
        y = y + amount
    end

    function flow.beginRow()
        rowTop = y
        rowBottom = y
    end

    function flow.endRow()
        y = rowBottom + fieldGap
    end

    -- column: 1 ou 2 (2 colunas); full = ocupa a largura toda; maxWidth limita o campo.
    function flow.put(label, control, column, full, maxWidth)
        if not twoColumns and column == 2 and not full then
            y = rowBottom + fieldGap
            rowTop = y
            rowBottom = y
        end

        local cx, cw = x, width
        if twoColumns and not full then
            cx = x + (column - 1) * (columnWidth + columnGap)
            cw = columnWidth
        end
        if maxWidth then
            cw = math.min(cw, maxWidth)
        end

        label:setX(cx)
        label.originalX = cx
        label:setY(rowTop)
        label:setVisible(true)
        control:setX(cx)
        control:setY(rowTop + label.height + labelGap)
        control:setWidth(cw)
        control:setVisible(true)
        rowBottom = math.max(rowBottom, control.y + control.height)
    end

    function flow.heading(panel)
        panel:setX(x)
        panel:setY(y)
        panel:setWidth(width)
        panel:setVisible(true)
        y = y + panel.height + 4
    end

    -- Apos uma linha: aproxima o proximo bloco (dicas e botoes ficam coladinhos no campo).
    function flow.tighten(amount)
        y = y - fieldGap + amount
    end

    -- Controle sozinho, sem rotulo, na largura toda.
    function flow.single(control)
        control:setX(x)
        control:setY(y)
        control:setWidth(width)
        control:setVisible(true)
        y = y + control.height + fieldGap
    end

    function flow.button(button)
        button:setX(x)
        button:setY(y)
        button:setVisible(true)
        y = y + button.height + 6
    end

    -- Painel que se ajusta a largura (dica, linhas, cartoes).
    function flow.block(panel, hideWhenEmpty)
        if panel.fitToWidth then
            panel:fitToWidth(width)
        else
            panel:setWidth(width)
        end
        local empty = hideWhenEmpty and (panel.text == nil or panel.text == "")
        panel:setX(x)
        panel:setY(y)
        panel:setVisible(not empty)
        if not empty then
            y = y + panel.height
        end
        y = y + fieldGap
    end

    function flow.finish()
        self.body.formContentHeight = y + PAD
        self.body:setScrollHeight(math.max(self.body.height, self.body.formContentHeight))
        self.body:clampScroll()
        self.body:updateScrollbars()
        self.formWidth = bodyWidth
    end

    return flow
end

function TM42_MissionEditorWindow:hideFormWidgets()
    for _, child in pairs(self.body.children) do
        if child ~= self.body.vscroll then
            child:setVisible(false)
        end
    end
end

function TM42_MissionEditorWindow:layoutForm(skipJoypad)
    if not self.body or not self.titleEntry or not self.typeCombo then
        return
    end

    self:hideFormWidgets()
    local flow = self:newFlow()
    if self.advanced then
        self:layoutAdvanced(flow)
    else
        self:layoutStep(flow, self.step or 1)
    end
    flow.finish()

    if not skipJoypad then
        self:rebuildJoypadFields()
    end
end

-- Missao Global: so ao criar uma missao de matar zumbis (flag que inicia para todo o servidor).
function TM42_MissionEditorWindow:canBeGlobal()
    local typeId = self.typeCombo:getSelectedData() or "kill"
    return not self.originalMission and (typeId == "kill" or typeId == "gather")
end

function TM42_MissionEditorWindow:layoutGlobalToggle(flow)
    if not self:canBeGlobal() then return end
    self.globalToggle:setTitle(self.globalOn and L("Wiz_GlobalOn") or L("Wiz_GlobalOff"))
    self.globalToggle:setWidth(math.min(flow.width, S(420)))
    flow.button(self.globalToggle)
    if self.globalOn then
        flow.block(self.globalHint)
    end
end

-- Objetivo da Global: zumbis (opcional), itens a entregar (opcional) e prazo.
function TM42_MissionEditorWindow:layoutGlobalObjective(flow)
    flow.beginRow(); flow.put(self.globalKillsLabel, self.globalKillsEntry, 1, false, S(220)); flow.endRow()
    flow.beginRow(); flow.put(self.globalNeedsLabel, self.globalNeedsEntry, 1, true); flow.endRow()
    flow.tighten(4)
    flow.button(self.globalNeedsPick)
    flow.block(self.itemHint)
    flow.space(flow.fieldGap - 6)
    flow.beginRow(); flow.put(self.globalDaysLabel, self.globalDaysEntry, 1, false, S(220)); flow.endRow()
end

function TM42_MissionEditorWindow:layoutAmbushFields(flow)
    local beginRow, put, endRow = flow.beginRow, flow.put, flow.endRow
    beginRow(); put(self.ambushCountLabel, self.ambushCountEntry, 1); put(self.ambushDelayLabel, self.ambushDelayEntry, 2); endRow()
    beginRow(); put(self.ambushRadiusLabel, self.ambushRadiusEntry, 1); put(self.ambushOutfitLabel, self.ambushOutfitEntry, 2); endRow()
    beginRow(); put(self.ambushFailLabel, self.ambushFailEntry, 1, false, S(260)); endRow()
    flow.tighten(4)
    flow.block(self.ambushHint)
end

-- Campos do objetivo conforme o tipo (usado pela tela unica e pela etapa 2).
function TM42_MissionEditorWindow:layoutObjective(flow, typeId, withTypeField)
    local beginRow, put, endRow = flow.beginRow, flow.put, flow.endRow
    if typeId == "reach" then
        if withTypeField then beginRow(); put(self.typeLabel, self.typeCombo, 1, true); endRow() end
        beginRow(); put(self.reachXLabel, self.reachXEntry, 1); put(self.reachYLabel, self.reachYEntry, 2); endRow()
        beginRow(); put(self.reachZLabel, self.reachZEntry, 1); put(self.reachRadiusLabel, self.reachRadiusEntry, 2); endRow()
        flow.tighten(4)
        flow.button(self.reachHereButton)
        flow.block(self.reachHint)
        -- Tela unica: campos da emboscada sempre visiveis (etapas: ver layoutStep).
        if withTypeField then
            self:layoutAmbushFields(flow)
        end
    elseif typeId == "refill" then
        if withTypeField then beginRow(); put(self.typeLabel, self.typeCombo, 1, true); endRow() end
        beginRow(); put(self.killsLabel, self.killsEntry, 1); put(self.distanceLabel, self.distanceEntry, 2); endRow()
    elseif typeId == "gather" then
        beginRow()
        if withTypeField then
            put(self.typeLabel, self.typeCombo, 1); put(self.targetLabel, self.targetEntry, 2)
        else
            put(self.targetLabel, self.targetEntry, 1, false, S(220))
        end
        endRow()
        beginRow(); put(self.itemLabel, self.itemEntry, 1); put(self.consumeLabel, self.consumeCombo, 2); endRow()
        flow.tighten(4)
        flow.button(self.itemPickButton)
        flow.block(self.itemHint)
        flow.space(flow.fieldGap - 6)
    else
        beginRow()
        if withTypeField then
            put(self.typeLabel, self.typeCombo, 1); put(self.targetLabel, self.targetEntry, 2)
        else
            put(self.targetLabel, self.targetEntry, 1, false, S(220))
        end
        endRow()
    end
end

-- Tela unica (modo avancado): todas as secoes na mesma tela.
function TM42_MissionEditorWindow:layoutAdvanced(flow)
    local beginRow, put, endRow, heading = flow.beginRow, flow.put, flow.endRow, flow.heading
    local typeId = self.typeCombo:getSelectedData() or "kill"

    -- 1) Posicao: sequencia, nivel e pre-requisito.
    local hasSequence = self:getChosenSequence() ~= ""
    heading(self.positionHeading)
    beginRow()
    put(self.sequenceLabel, self.sequenceCombo, 1)
    if hasSequence then
        put(self.tierLabel, self.tierCombo, 2)
    end
    endRow()
    beginRow(); put(self.newSequenceLabel, self.newSequenceEntry, 1, true); endRow()
    if hasSequence then
        beginRow(); put(self.kindLabel, self.kindCombo, 1); endRow()
        beginRow(); put(self.stepLabel, self.stepCombo, 1); endRow()
    end
    flow.tighten(3)
    flow.block(self.sequenceHint, true)
    beginRow(); put(self.prerequisiteLabel, self.prerequisiteCombo, 1, true); endRow()

    -- 2) Informacoes.
    heading(self.infoHeading)
    beginRow(); put(self.titleLabel, self.titleEntry, 1, true); endRow()
    beginRow(); put(self.descriptionLabel, self.descriptionEntry, 1, true); endRow()
    beginRow(); put(self.storyLabel, self.storyEntry, 1, true); endRow()
    beginRow(); put(self.storyImageLabel, self.storyImageEntry, 1, true); endRow()

    -- 3) Objetivo.
    heading(self.objectiveHeading)
    self:layoutObjective(flow, typeId, true)
    self:layoutGlobalToggle(flow)
    if self:canBeGlobal() and self.globalOn then
        self:layoutGlobalObjective(flow)
    end

    -- 4) Recompensas.
    heading(self.rewardsHeading)
    beginRow(); put(self.rewardsLabel, self.rewardsEntry, 1, true); endRow()
    flow.tighten(4)
    flow.button(self.rewardsPickButton)
    flow.block(self.rewardsHint)
    beginRow(); put(self.coinsLabel, self.coinsEntry, 1, false, S(160)); endRow()
    flow.tighten(3)
    flow.block(self.coinsHint)
    beginRow(); put(self.xpPerkLabel, self.xpPerkCombo, 1); put(self.xpAmountLabel, self.xpAmountEntry, 2, false, S(160)); endRow()
    beginRow(); put(self.rewardModeLabel, self.rewardModeCombo, 1); endRow()
    flow.tighten(3)
    flow.block(self.xpHint)

    -- 5) Regras.
    heading(self.rulesHeading)
    beginRow(); put(self.repeatLabel, self.repeatCombo, 1); put(self.visibilityLabel, self.visibilityCombo, 2); endRow()
    beginRow(); put(self.letterLabel, self.letterEntry, 1, false, S(90)); endRow()
end

-- Uma etapa do assistente.
function TM42_MissionEditorWindow:layoutStep(flow, step)
    local beginRow, put, endRow, heading = flow.beginRow, flow.put, flow.endRow, flow.heading
    local typeId = self.typeCombo:getSelectedData() or "kill"

    if step == 1 then
        heading(self.wizTypeHeading)
        if self.joyfocus then
            -- Com controle nao ha mouse: usa a lista de tipos.
            beginRow(); put(self.typeLabel, self.typeCombo, 1, true); endRow()
        else
            flow.block(self.typeCards)
        end
        self:layoutGlobalToggle(flow)
        heading(self.infoHeading)
        beginRow(); put(self.titleLabel, self.titleEntry, 1, true); endRow()
        beginRow(); put(self.descriptionLabel, self.descriptionEntry, 1, true); endRow()
        beginRow(); put(self.storyLabel, self.storyEntry, 1, true); endRow()
        beginRow(); put(self.storyImageLabel, self.storyImageEntry, 1, true); endRow()

    elseif step == 2 then
        local headingKey = "Wiz_ObjHeading"
        if typeId == "reach" then headingKey = "Wiz_ObjHeadingReach"
        elseif typeId == "gather" then headingKey = "Wiz_ObjHeadingGather" end
        self.wizObjHeading.text = L(headingKey)
        heading(self.wizObjHeading)
        if self:canBeGlobal() and self.globalOn then
            self.wizObjHeading.text = L("Wiz_ObjHeadingGlobal")
            self:layoutGlobalObjective(flow)
        else
            self:layoutObjective(flow, typeId, false)
        end
        if typeId == "reach" then
            heading(self.wizAmbushHeading)
            flow.block(self.wizAmbushSub)
            self.ambushToggle:setTitle(self.ambushOn and L("Wiz_AmbushOn") or L("Wiz_AmbushOff"))
            self.ambushToggle:setWidth(math.min(flow.width, S(380)))
            flow.button(self.ambushToggle)
            if self.ambushOn then
                self:layoutAmbushFields(flow)
            end
        end

    elseif step == 3 then
        heading(self.wizRewardsHeading)
        beginRow(); put(self.rewardsLabel, self.rewardsEntry, 1, true); endRow()
        flow.tighten(4)
        flow.button(self.rewardsPickButton)
        flow.space(flow.fieldGap - 6)
        beginRow(); put(self.coinsLabel, self.coinsEntry, 1, false, S(220)); endRow()
        beginRow(); put(self.xpPerkLabel, self.xpPerkCombo, 1); put(self.xpAmountLabel, self.xpAmountEntry, 2, false, S(160)); endRow()
        if self:countRewardKinds() >= 2 then
            heading(self.wizDeliverHeading)
            flow.single(self.rewardModeCombo)
        else
            flow.block(self.wizRewardsNone)
        end
        local parts = self:getRewardParts()
        self.rewardPreview:setBox(L("Wiz_PreviewTitle"), #parts > 0 and table.concat(parts, " + ") or L("Wiz_PreviewNone"))
        flow.block(self.rewardPreview)

    elseif step == 4 then
        local hasSequence = self:getChosenSequence() ~= ""
        heading(self.wizTrailHeading)
        beginRow()
        put(self.sequenceLabel, self.sequenceCombo, 1)
        if hasSequence then put(self.tierLabel, self.tierCombo, 2) end
        endRow()
        beginRow(); put(self.newSequenceLabel, self.newSequenceEntry, 1, true); endRow()
        if hasSequence then beginRow(); put(self.kindLabel, self.kindCombo, 1); endRow() end
        flow.tighten(3)
        if hasSequence and self.sequenceHint.text ~= "" then
            flow.block(self.sequenceHint, true)
        else
            flow.block(self.wizTrailHint)
        end
        self:buildTrailRows()
        heading(self.wizTrailListHeading)
        flow.block(self.trailRows)
        self.advToggle:setTitle(self.trailAdvanced and L("Wiz_AdvClose") or L("Wiz_AdvOpen"))
        self.advToggle:setWidth(math.min(flow.width, S(380)))
        flow.button(self.advToggle)
        if self.trailAdvanced then
            if hasSequence then beginRow(); put(self.stepLabel, self.stepCombo, 1); endRow() end
            beginRow(); put(self.prerequisiteLabel, self.prerequisiteCombo, 1, true); endRow()
        end

    else
        heading(self.wizSummaryHeading)
        self.summaryRows:setRows(self:buildSummaryRows())
        flow.block(self.summaryRows)
        heading(self.rulesHeading)
        beginRow(); put(self.repeatLabel, self.repeatCombo, 1); put(self.visibilityLabel, self.visibilityCombo, 2); endRow()
        beginRow(); put(self.letterLabel, self.letterEntry, 1, false, S(90)); endRow()
    end
end

-- Seletor de itens: recompensas (varios) e item exigido (um).
function TM42_MissionEditorWindow.onPickRewards(editor)
    local initial = TM42.MissionCatalog.parseRewardSpec(editor.rewardsEntry:getText())
    TM42_ItemPicker.open({
        title = L("Picker_Title"),
        single = false,
        initial = initial,
        onConfirm = function(list)
            editor.rewardsEntry:setText(TM42.MissionCatalog.formatRewardSpec(list))
        end
    })
end

-- Preenche X/Y/Z com a posicao atual do administrador.
function TM42_MissionEditorWindow.onUseMyPosition(editor)
    local player = getPlayer()
    if not player or not editor or not editor.reachXEntry then
        return
    end
    editor.reachXEntry:setText(tostring(math.floor(player:getX())))
    editor.reachYEntry:setText(tostring(math.floor(player:getY())))
    editor.reachZEntry:setText(tostring(math.max(0, math.floor((player:getZ() or 0) + 0.5))))
    if (tonumber(editor.reachRadiusEntry:getText()) or 0) <= 0 then
        editor.reachRadiusEntry:setText(tostring(TM42.GotoRadiusDefault or 15))
    end
end

function TM42_MissionEditorWindow.onPickItem(editor)
    local current, exact = TM42_MissionEditorWindow.readItemField(editor)
    local initial = {}
    if current ~= "" then initial[1] = { type = current, count = 1 } end
    TM42_ItemPicker.open({
        title = L("Picker_TitleSingle"),
        single = true,
        initial = initial,
        onConfirm = function(list)
            if list[1] and list[1].type then
                editor.itemEntry:setText((exact and "=" or "") .. tostring(list[1].type))
            end
        end
    })
end

-- Campo "Item necessario": "Base.Plank" aceita variantes de mesmo nome (cor/lado); "=Base.Plank" exige o item exato.
function TM42_MissionEditorWindow.readItemField(editor)
    local text = string.gsub(string.gsub(tostring(editor.itemEntry:getText() or ""), "^%s+", ""), "%s+$", "")
    local exact = string.sub(text, 1, 1) == "="
    if exact then
        text = string.gsub(string.sub(text, 2), "^%s+", "")
    end
    return text, exact
end

-- Sequencia escolhida: o nome digitado (se houver) vence a lista.
-- ---------------------------------------------------------------------------
-- Assistente: navegacao, previas e resumo.
-- ---------------------------------------------------------------------------
function TM42_MissionEditorWindow:goToStep(step)
    step = math.max(1, math.min(WIZARD_STEPS, step))
    if self.advanced then
        return
    end
    self.visited = self.visited or {}
    self.visited[self.step or 1] = true
    self.visited[step] = true
    self.step = step
    self.statusText = ""
    self.lastDynamic = nil
    self.body:setYScroll(0)
    self:layoutChrome()
    self:layoutForm()
    self.body:setYScroll(0)
    self.body:updateScrollbars()
end

function TM42_MissionEditorWindow.onNext(target)
    target:goToStep((target.step or 1) + 1)
end

function TM42_MissionEditorWindow.onBack(target)
    target:goToStep((target.step or 1) - 1)
end

function TM42_MissionEditorWindow.onToggleMode(target)
    target.advanced = not target.advanced
    TM42_MissionEditorWindow.lastAdvanced = target.advanced
    target.lastDynamic = nil
    target:layoutChrome()
    target:layoutForm()
    target.body:setYScroll(0)
    target.body:updateScrollbars()
end

function TM42_MissionEditorWindow.onPickGlobalNeeds(editor)
    local initial = TM42.Global.parseNeedsSpec(editor.globalNeedsEntry:getText())
    local exact = {}
    for _, entry in ipairs(initial) do if entry.variants == false then exact[entry.type] = true end end
    TM42_ItemPicker.open({
        title = L("Global_PickNeedsTitle"),
        single = false,
        initial = initial,
        onConfirm = function(list)
            for _, entry in ipairs(list) do if exact[entry.type] then entry.variants = false end end
            editor.globalNeedsEntry:setText(TM42.Global.formatNeedsSpec(list))
        end
    })
end

function TM42_MissionEditorWindow.onToggleGlobal(target)
    target.globalOn = not target.globalOn
    if target.globalOn and (target.globalKillsEntry:getText() or "") == "" then
        local typeId = target.typeCombo:getSelectedData() or "kill"
        target.globalKillsEntry:setText(typeId == "kill" and tostring(TM42.Global.DEFAULT_TARGET or 50000) or "0")
    end
    target:layoutForm()
end

function TM42_MissionEditorWindow.onToggleAmbush(target)
    if target.ambushOn then
        target.ambushOn = false
        target.ambushCountEntry:setText("0")
    else
        target.ambushOn = true
        if (tonumber(target.ambushCountEntry:getText()) or 0) <= 0 then
            target.ambushCountEntry:setText("10")
        end
    end
    target:layoutForm()
end

function TM42_MissionEditorWindow.onToggleTrailAdvanced(target)
    target.trailAdvanced = not target.trailAdvanced
    target:layoutForm()
end

function TM42_MissionEditorWindow:selectType(typeId)
    if self.typeCombo:getSelectedData() ~= typeId then
        self.typeCombo:setSelectedData(typeId)
        self:updateTypeFields()
    end
end

-- Etapa onde cada erro de validacao aparece (para saltar direto ao campo com problema).
local ERROR_STEPS = {
    invalid_type = 1, title_required = 1, description_required = 1,
    invalid_target = 2, invalid_required_item = 2,
    reward_required = 3, too_many_rewards = 3, invalid_reward_count = 3, invalid_reward_pool = 3,
    invalid_reward_item = 3, invalid_reward = 3, invalid_xp_perk = 3,
    invalid_prerequisite = 4,
}

function TM42_MissionEditorWindow:jumpToErrorStep(reason)
    local step = ERROR_STEPS[reason or ""]
    if step and not self.advanced then
        local message, color = self.statusText, self.statusColor
        self:goToStep(step)
        self.statusText, self.statusColor = message, color
    end
end

local function rewardItemName(fullType)
    local name = nil
    if getItemNameFromFullType then
        local ok, value = pcall(getItemNameFromFullType, fullType)
        if ok and value and value ~= "" then name = value end
    end
    if not name then
        name = tostring(fullType or ""):match("([^%.]+)$") or tostring(fullType or "")
    end
    return name
end

-- Quantos tipos de recompensa estao preenchidos (item, moeda, XP).
function TM42_MissionEditorWindow:countRewardKinds()
    local kinds = 0
    if #TM42.MissionCatalog.parseRewardSpec(self.rewardsEntry:getText()) > 0 then kinds = kinds + 1 end
    if (tonumber(self.coinsEntry:getText()) or 0) > 0 then kinds = kinds + 1 end
    if (self.xpPerkCombo:getSelectedData() or "") ~= "" and (tonumber(self.xpAmountEntry:getText()) or 0) > 0 then
        kinds = kinds + 1
    end
    return kinds
end

-- Partes da recompensa em texto simples: "Pe de cabra", "100 moedas", "150 XP de Mecanica".
function TM42_MissionEditorWindow:getRewardParts()
    local parts = {}
    for _, reward in ipairs(TM42.MissionCatalog.parseRewardSpec(self.rewardsEntry:getText())) do
        local name
        if reward.pool then
            name = L("Wiz_RewardPool", reward.pool)
        else
            name = rewardItemName(reward.type)
        end
        if (reward.count or 1) > 1 then
            name = name .. " x" .. tostring(reward.count)
        end
        parts[#parts + 1] = name
    end
    local coins = math.floor(tonumber(self.coinsEntry:getText()) or 0)
    if coins > 0 then
        parts[#parts + 1] = L("Wiz_RewardCoins", coins)
    end
    local perkId = self.xpPerkCombo:getSelectedData() or ""
    local xp = math.floor(tonumber(self.xpAmountEntry:getText()) or 0)
    if perkId ~= "" and xp > 0 then
        local perkName = perkId
        for _, perk in ipairs(TM42.getSelectableXpPerks()) do
            if perk.id == perkId then perkName = perk.name break end
        end
        parts[#parts + 1] = L("Wiz_RewardXp", xp, perkName)
    end
    return parts
end

local function wholeText(entry)
    local value = tonumber(entry:getText())
    return value and tostring(math.floor(value)) or nil
end

-- Texto do objetivo para o resumo.
function TM42_MissionEditorWindow:getObjectiveText()
    local typeId = self.typeCombo:getSelectedData() or "kill"
    local missing = L("Wiz_ObjMissing")
    if typeId == "kill" then
        local n = wholeText(self.targetEntry)
        return n and L("Wiz_ObjKill", n) or missing
    elseif typeId == "walk" then
        local n = wholeText(self.targetEntry)
        return n and L("Wiz_ObjWalk", n) or missing
    elseif typeId == "survive" then
        local n = wholeText(self.targetEntry)
        return n and L("Wiz_ObjSurvive", n) or missing
    elseif typeId == "gather" then
        local n = wholeText(self.targetEntry)
        local item = TM42_MissionEditorWindow.readItemField(self)
        if not n or item == "" then return missing end
        return L("Wiz_ObjGather", n, rewardItemName(item))
    elseif typeId == "refill" then
        local k, d = wholeText(self.killsEntry), wholeText(self.distanceEntry)
        return (k and d) and L("Wiz_ObjRefill", k, d) or missing
    elseif typeId == "reach" then
        local x, y = wholeText(self.reachXEntry), wholeText(self.reachYEntry)
        if not x or not y then return missing end
        local text = L("Wiz_ObjReach", x, y, wholeText(self.reachZEntry) or "0", wholeText(self.reachRadiusEntry) or "15")
        local count = math.floor(tonumber(self.ambushCountEntry:getText()) or 0)
        if self.ambushOn and count > 0 then
            text = text .. L("Wiz_ObjAmbush", count, wholeText(self.ambushDelayEntry) or "5")
        end
        return text
    end
    return missing
end

function TM42_MissionEditorWindow:getTrailText()
    local sequenceID = self:getChosenSequence()
    if sequenceID == "" then
        return L("Wiz_SumTrailNone")
    end
    local text = TM42.getSequenceDisplayName(sequenceID)
    local tier = self.tierCombo:getSelectedData() or 0
    if tier > 0 then
        text = L("Wiz_SumTrailValue", text, tier)
        local step = self.stepCombo:getSelectedData() or 0
        if step > 0 then text = text .. L("Wiz_SumTrailStep", step) end
    end
    return text
end

function TM42_MissionEditorWindow:buildSummaryRows()
    local title = self.titleEntry:getText()
    if title == "" then title = L("Wiz_SumNoTitle") end
    local parts = self:getRewardParts()
    return {
        { a = L("Wiz_SumMission"), b = title, tag = getMissionTypeName(self.typeCombo:getSelectedData() or "kill") },
        { a = L("Wiz_SumObjective"), b = self:getObjectiveText() },
        { a = L("Wiz_SumReward"), b = #parts > 0 and table.concat(parts, ", ") or L("Wiz_PreviewNone") },
        { a = L("Wiz_SumTrail"), b = self:getTrailText() },
    }
end

-- Lista da trilha escolhida, com a missao atual destacada na posicao em que vai ficar.
function TM42_MissionEditorWindow:buildTrailRows()
    local sequenceID = self:getChosenSequence()
    if sequenceID == "" then
        self.trailRows:setRows({})
        self.trailRows.text = L("Wiz_TrailNone")
        return
    end
    local list = {}
    for _, mission in ipairs(TM42.getMissionsBySequence(sequenceID, nil)) do
        if not self.originalMission or mission.id ~= self.originalMission.id then
            list[#list + 1] = {
                title = TM42.getMissionTitle(mission),
                kind = getMissionTypeName(mission.type),
                tier = mission.sequenceTier or 0,
                step = mission.sequenceStep or 1,
            }
        end
    end
    local tier = self.tierCombo:getSelectedData() or 0
    local step = self.stepCombo:getSelectedData() or 0
    local ownStep = step > 0 and step or 1000
    local position = #list + 1
    for index, entry in ipairs(list) do
        if tier < entry.tier or (tier == entry.tier and ownStep < entry.step) then
            position = index
            break
        end
    end
    local title = self.titleEntry:getText()
    if title == "" then title = L("Wiz_SumNoTitle") end
    local mark = self.originalMission and L("Wiz_TrailThis") or L("Wiz_TrailNew")
    table.insert(list, position, {
        title = title .. " " .. mark,
        kind = getMissionTypeName(self.typeCombo:getSelectedData() or "kill"),
        hl = true,
    })

    local first, last = 1, #list
    local maxRows = 7
    if #list > maxRows then
        first = math.max(1, math.min(position - 3, #list - maxRows + 1))
        last = first + maxRows - 1
    end
    local rows = {}
    if first > 1 then
        rows[#rows + 1] = { a = L("Wiz_TrailEarlier", first - 1), b = "" }
    end
    for index = first, last do
        local entry = list[index]
        rows[#rows + 1] = { a = L("Wiz_TrailStep", index, entry.title), b = entry.kind, hl = entry.hl }
    end
    self.trailRows:setRows(rows)
    self.trailRows.text = ""
end

-- Assinatura do que alimenta as previas: se mudar, refaz a etapa atual.
function TM42_MissionEditorWindow:getDynamicSignature()
    if self.advanced then
        return nil
    end
    local step = self.step or 1
    if step == 3 then
        return table.concat({
            self.rewardsEntry:getInternalText() or "", self.coinsEntry:getInternalText() or "",
            self.xpAmountEntry:getInternalText() or "", tostring(self.xpPerkCombo:getSelectedData() or ""),
        }, "|")
    elseif step == 4 then
        return table.concat({
            self.titleEntry:getInternalText() or "", tostring(self.sequenceCombo:getSelectedData() or ""),
            tostring(self.tierCombo:getSelectedData() or 0), tostring(self.stepCombo:getSelectedData() or 0),
        }, "|")
    elseif step == 5 then
        return table.concat({
            self.titleEntry:getInternalText() or "", self.targetEntry:getInternalText() or "",
            self.killsEntry:getInternalText() or "", self.distanceEntry:getInternalText() or "",
            self.itemEntry:getInternalText() or "", self.rewardsEntry:getInternalText() or "",
            self.coinsEntry:getInternalText() or "", self.xpAmountEntry:getInternalText() or "",
            tostring(self.xpPerkCombo:getSelectedData() or ""), tostring(self.sequenceCombo:getSelectedData() or ""),
            tostring(self.tierCombo:getSelectedData() or 0), tostring(self.stepCombo:getSelectedData() or 0),
            self.newSequenceEntry:getInternalText() or "",
        }, "|")
    end
    return nil
end

function TM42_MissionEditorWindow:getChosenSequence()
    local typed = self.newSequenceEntry and self.newSequenceEntry:getText() or ""
    typed = string.gsub(string.gsub(tostring(typed), "^%s+", ""), "%s+$", "")
    if typed ~= "" then
        return string.sub(typed, 1, 60)
    end
    return self.sequenceCombo and (self.sequenceCombo:getSelectedData() or "") or ""
end

function TM42_MissionEditorWindow:prerender()
    -- Reorganiza o formulario quando o nome de sequencia digitado muda (mostra/oculta o nivel).
    if self.newSequenceEntry then
        local typed = self.newSequenceEntry:getInternalText() or ""
        if typed ~= self.lastTypedSequence then
            self.lastTypedSequence = typed
            if self.sequenceChangeReady then
                if typed ~= "" and (self.tierCombo:getSelectedData() or 0) == 0 then
                    self.tierCombo:setSelectedData(1)
                end
                self:updateSequenceHint()
            end
        end
    end
    local signature = self:getDynamicSignature()
    if signature ~= self.lastDynamic then
        local first = self.lastDynamic == nil
        self.lastDynamic = signature
        if signature and not first then
            self:layoutForm(true)
        end
    end
    self:applyLayout(false)
    ISCollapsableWindow.prerender(self)
    TM42_Joypad.hint(self, "IGUI_TM42_Pad_Editor")

    drawStatus(self, self.saveButton.y)
end

function TM42_MissionEditorWindow:populateFields()
    local definition = self.definition or {}
    local typeId = definition.type or "kill"

    self.titleEntry:setText(tostring(definition.title or ""))
    self.descriptionEntry:setText(tostring(definition.description or ""))
    self.storyEntry:setText(tostring(definition.storyText or ""))
    self.storyImageEntry:setText(tostring(definition.storyImage or ""))
    self.summaryEntry:setText(tostring(definition.summary or ""))
    self.rewardsEntry:setText(tostring(definition.rewardSpec or ""))
    self.coinsEntry:setText((tonumber(definition.coins) or 0) > 0 and tostring(math.floor(definition.coins)) or "")
    local loadedXpPerk, loadedXpAmount = TM42.getMissionXp(definition)
    self.xpPerkCombo:setSelectedData(loadedXpPerk or "")
    self.xpAmountEntry:setText(loadedXpAmount > 0 and tostring(loadedXpAmount) or "")
    self.rewardModeCombo:setSelectedData(TM42.normalizeRewardMode(definition.rewardMode))
    self.targetEntry:setText(tostring(definition.targetCount or ""))
    self.killsEntry:setText(tostring(definition.targetKills or definition.targetCount or ""))
    self.distanceEntry:setText(tostring(definition.targetDistance or ""))
    self.reachXEntry:setText(definition.targetX ~= nil and tostring(definition.targetX) or "")
    self.reachYEntry:setText(definition.targetY ~= nil and tostring(definition.targetY) or "")
    self.reachZEntry:setText(tostring(definition.targetZ or 0))
    self.reachRadiusEntry:setText(tostring(definition.targetRadius or TM42.GotoRadiusDefault or 15))
    self.ambushCountEntry:setText(tostring(definition.ambushCount or 0))
    self.ambushDelayEntry:setText(tostring(definition.ambushDelay or TM42.AmbushDefaultDelay or 5))
    self.ambushRadiusEntry:setText(tostring(definition.ambushRadius or TM42.AmbushDefaultSpawnRadius or 4))
    self.ambushFailEntry:setText(tostring(definition.ambushFailRadius or 0))
    self.ambushOutfitEntry:setText(definition.ambushOutfit or "")
    self.itemEntry:setText((definition.exactItem == true and definition.requiredItem and "=" or "") .. tostring(definition.requiredItem or ""))
    self.letterEntry:setText(tostring(definition.letter or TM42.getMissionTypeData(typeId).fallbackLetter or "M"))

    self.typeCombo:setSelectedData(typeId)
    self.visibilityCombo:setSelectedData(definition.adminOnly == true and "admin" or "public")
    self.prerequisiteCombo:setSelectedData(definition.prerequisiteMissionID or "")
    self.repeatCombo:setSelectedData(definition.repeatable == true and "repeat" or "once")
    local sequenceID = definition.sequenceID or self.presetSequence or ""
    self.sequenceCombo:setSelectedData(sequenceID)
    self.kindCombo:setSelectedData(sequenceKindOf(sequenceID, definition.trailKind))
    self.tierCombo:setSelectedData(definition.sequenceTier or 0)
    self.stepCombo:setSelectedData(definition.sequenceStep or 0)
    self.sequenceChangeReady = true
    if not self.originalMission and sequenceID ~= "" then
        self:applySequenceOrder()
    else
        self:updateSequenceHint()
    end
    self.consumeCombo:setSelectedData(definition.consumeRequiredItems == true and "consume" or "keep")
    self.ambushOn = (tonumber(definition.ambushCount) or 0) > 0
    self.trailAdvanced = (definition.prerequisiteMissionID or "") ~= "" or (tonumber(definition.sequenceStep) or 0) > 0
    if self.originalMission then
        for index = 1, WIZARD_STEPS do self.visited[index] = true end
    end
    self:updateTypeFields()
end

function TM42_MissionEditorWindow:updateTypeFields()
    local typeId = self.typeCombo:getSelectedData() or "kill"

    if typeId == "kill" then
        self.targetLabel:setNameWithoutMoving(getText("IGUI_TM42_Config_Field_Kills"))
    elseif typeId == "walk" then
        self.targetLabel:setNameWithoutMoving(getText("IGUI_TM42_Config_Field_Distance"))
    elseif typeId == "gather" then
        self.targetLabel:setNameWithoutMoving(getText("IGUI_TM42_Config_Field_Quantity"))
    elseif typeId == "survive" then
        self.targetLabel:setNameWithoutMoving(getText("IGUI_TM42_Config_Field_Days"))
    end

    if typeId ~= "kill" and typeId ~= "gather" then
        self.globalOn = false
    end

    if not self.originalMission then
        self.letterEntry:setText(TM42.getMissionTypeData(typeId).fallbackLetter or "M")
    end

    self:layoutForm()
end

-- Ultima missao da sequencia (excluindo a que esta sendo editada).
function TM42_MissionEditorWindow:getLastMissionOfSequence(sequenceID)
    local last = nil
    for _, mission in ipairs(TM42.getMissionsBySequence(sequenceID, nil)) do
        if not self.originalMission or mission.id ~= self.originalMission.id then
            last = mission
        end
    end
    return last
end

function TM42_MissionEditorWindow:updateSequenceHint()
    local sequenceID = self:getChosenSequence()
    local text = ""
    if self.newSequenceEntry and (self.newSequenceEntry:getText() or "") ~= "" then
        text = L("Seq_NewHint")
    elseif sequenceID ~= "" then
        text = L("Seq_StageHint")
    end
    self.sequenceHint.text = text
    self:layoutForm()
end

-- Ao escolher uma sequencia, o pre-requisito vira a ultima missao dela (ordem automatica),
-- mas so se nenhum pre-requisito tinha sido escolhido; o admin pode trocar depois.
function TM42_MissionEditorWindow:applySequenceOrder()
    local sequenceID = self:getChosenSequence()
    -- Trilha ja existente: o tipo dela e herdado (nao mistura temporada com profissao).
    if sequenceID ~= "" and (self.newSequenceEntry:getText() or "") == "" and self:sequenceHasMissions(sequenceID) then
        self.kindCombo:setSelectedData(sequenceKindOf(sequenceID, nil))
    end
    -- Missao nova: herda o nivel da ultima da sequencia (ou comeca no nivel 1).
    if sequenceID ~= "" and self.kindCombo:getSelectedData() ~= "discovery"
        and not self.originalMission and (self.tierCombo:getSelectedData() or 0) == 0 then
        local last = self:getLastMissionOfSequence(sequenceID)
        self.tierCombo:setSelectedData(last and last.sequenceTier or 1)
    end
    self:updateSequenceHint()
end

-- A sequencia ja tem missoes (alem da que esta sendo editada)?
function TM42_MissionEditorWindow:sequenceHasMissions(sequenceID)
    local ownID = self.originalMission and self.originalMission.id or nil
    for _, mission in ipairs(TM42.Missions or {}) do
        if mission.sequenceID == sequenceID and mission.id ~= ownID then
            return true
        end
    end
    return false
end

function TM42_MissionEditorWindow.onKindChanged(target)
    -- Sequencia existente mantem o tipo dela: volta o combo se o admin tentar trocar.
    local sequenceID = target:getChosenSequence()
    if sequenceID ~= "" and (target.newSequenceEntry:getText() or "") == "" and target:sequenceHasMissions(sequenceID) then
        target.kindCombo:setSelectedData(sequenceKindOf(sequenceID, nil))
    end
end

function TM42_MissionEditorWindow.onSequenceChanged(target)
    if target.sequenceChangeReady then
        target:applySequenceOrder()
    end
end

function TM42_MissionEditorWindow.onTypeChanged(target)
    target:updateTypeFields()
end

function TM42_MissionEditorWindow:buildMissionPayload()
    local typeId = self.typeCombo:getSelectedData() or "kill"
    local title = self.titleEntry:getText()
    local summary = self.summaryEntry:getText()
    local description = self.descriptionEntry:getText()

    local storyText = self.storyEntry:getText()
    -- Keep existing translation keys when their displayed text was not edited.
    if self.definition then
        if storyText == tostring(self.definition.storyText or "") and self.definition.rawStory then
            storyText = self.definition.rawStory
        end
        if title == tostring(self.definition.title or "") and self.definition.rawTitle then
            title = self.definition.rawTitle
        end
        if summary == tostring(self.definition.summary or "") and self.definition.rawSummary then
            summary = self.definition.rawSummary
        end
        if description == tostring(self.definition.description or "") and self.definition.rawDescription then
            description = self.definition.rawDescription
        end
    end

    return {
        type = typeId,
        adminOnly = self.visibilityCombo:getSelectedData() == "admin",
        title = title,
        description = description,
        summary = summary,
        rewards = TM42.MissionCatalog.parseRewardSpec(self.rewardsEntry:getText()),
        coins = math.max(0, math.floor(tonumber(self.coinsEntry:getText()) or 0)),
        xpPerk = (self.xpPerkCombo:getSelectedData() or "") ~= "" and self.xpPerkCombo:getSelectedData() or nil,
        xpAmount = math.max(0, math.floor(tonumber(self.xpAmountEntry:getText()) or 0)),
        rewardMode = self.rewardModeCombo:getSelectedData() or TM42.DEFAULT_REWARD_MODE,
        targetCount = tonumber(self.targetEntry:getText()),
        targetKills = tonumber(self.killsEntry:getText()),
        targetDistance = tonumber(self.distanceEntry:getText()),
        targetX = tonumber(self.reachXEntry:getText()),
        targetY = tonumber(self.reachYEntry:getText()),
        targetZ = tonumber(self.reachZEntry:getText()),
        targetRadius = tonumber(self.reachRadiusEntry:getText()),
        ambushCount = math.max(0, math.floor(tonumber(self.ambushCountEntry:getText()) or 0)),
        ambushDelay = math.max(0, math.floor(tonumber(self.ambushDelayEntry:getText()) or 0)),
        ambushRadius = math.max(1, math.floor(tonumber(self.ambushRadiusEntry:getText()) or 1)),
        ambushFailRadius = math.max(0, math.floor(tonumber(self.ambushFailEntry:getText()) or 0)),
        ambushOutfit = self.ambushOutfitEntry:getText(),
        requiredItem = (TM42_MissionEditorWindow.readItemField(self)),
        exactItem = select(2, TM42_MissionEditorWindow.readItemField(self)),
        consumeRequiredItems = self.consumeCombo:getSelectedData() == "consume",
        prerequisiteMissionID = self.prerequisiteCombo:getSelectedData(),
        sequenceID = self:getChosenSequence(),
        trailKind = self:getChosenSequence() ~= "" and TM42.normalizeTrailKind(self.kindCombo:getSelectedData()) or nil,
        story = storyText,
        storyImage = self.storyImageEntry:getText(),
        sequenceTier = (self:getChosenSequence() ~= "" and (self.tierCombo:getSelectedData() or 0) > 0) and self.tierCombo:getSelectedData() or nil,
        sequenceStep = (self:getChosenSequence() ~= "" and (self.tierCombo:getSelectedData() or 0) > 0 and (self.stepCombo:getSelectedData() or 0) > 0) and self.stepCombo:getSelectedData() or nil,
        repeatable = self.repeatCombo:getSelectedData() == "repeat",
        letter = self.letterEntry:getText(),
        sortOrder = self.definition and self.definition.sortOrder or nil
    }
end

-- Flag "Missao Global": em vez de gravar no catalogo, inicia a missao cooperativa para todos.
function TM42_MissionEditorWindow:buildGlobalDefinition()
    return {
        title = self.titleEntry:getText() or "",
        description = self.descriptionEntry:getText() or "",
        target = math.max(0, math.floor(tonumber(self.globalKillsEntry:getText()) or 0)),
        needs = TM42.Global.parseNeedsSpec(self.globalNeedsEntry:getText()),
        days = tonumber(self.globalDaysEntry:getText()) or 0,
        coins = math.max(0, math.floor(tonumber(self.coinsEntry:getText()) or 0)),
        rewards = TM42.MissionCatalog.parseRewardSpec(self.rewardsEntry:getText())
    }
end

function TM42_MissionEditorWindow:sendGlobal()
    local def = self:buildGlobalDefinition()
    self.globalPending = true
    self.statusText, self.statusColor = L("Global_Sending"), COLORS.amber
    self.saveButton:setEnable(false)
    if not TM42.adminGlobalStart(def) then
        self.globalPending = false
        self.saveButton:setEnable(true)
    end
end

function TM42_MissionEditorWindow.onGlobalOverwriteConfirm(target, button)
    if button and button.internal == "YES" and target and not target.globalPending then
        target:sendGlobal()
    end
end

function TM42_MissionEditorWindow:saveGlobal()
    local def = self:buildGlobalDefinition()
    local _, reason = TM42.Global.sanitizeDefinition(def)
    if reason then
        local key = "Global_Err_" .. tostring(reason)
        local text = L(key)
        if text == key then text = L("Global_Err_unknown") end
        self.statusText, self.statusColor = text, COLORS.red or { r = 0.80, g = 0.35, b = 0.30 }
        local steps = { no_goal = 2, invalid_need = 2, too_many_needs = 2, no_reward = 3, invalid_item = 3, too_many_rewards = 3 }
        local step = steps[reason]
        if step and not self.advanced then
            local message, color = self.statusText, self.statusColor
            self:goToStep(step)
            self.statusText, self.statusColor = message, color
        end
        return
    end

    self:sendGlobal()
end

function TM42_MissionEditorWindow.onSave(target)
    if target:canBeGlobal() and target.globalOn then
        target:saveGlobal()
        return
    end
    local player = getPlayer()
    local payload = target:buildMissionPayload()
    local validated, validationError = TM42.MissionCatalog.sanitizeMission(
        payload, target.originalMission, target.originalMission and target.originalMission.id or "preview"
    )
    if not validated then
        target.statusText, target.statusColor = getResultText({ reason = validationError })
        target:jumpToErrorStep(validationError)
        return
    end
    target.statusText = getText("IGUI_TM42_Config_Saving")
    target.statusColor = COLORS.amber
    target.saveButton:setEnable(false)

    if isClient() then
        sendClientCommand(player, TM42.Module, "AdminSaveMission", {
            mission = payload,
            originalMissionID = target.originalMission and target.originalMission.id or nil
        })
        return
    end

    local executed, ok, result, snapshot = pcall(TM42.MissionCatalog.saveMission,
        payload,
        target.originalMission and target.originalMission.id or nil
    )
    if not executed then
        print("TM42: failed to save mission: " .. tostring(ok))
        ok, result = false, "storage_unavailable"
    end
    TM42.onMissionCatalogResult({
        ok = ok,
        reason = ok and nil or result,
        missionID = ok and result or nil,
        catalog = snapshot
    })
end

function TM42_MissionEditorWindow.onClose(target)
    target:close()
end

function TM42_MissionEditorWindow:close()
    TM42_MissionEditorWindow.lastWidth = math.floor(self:getWidth())
    TM42_MissionEditorWindow.lastHeight = math.floor(self:getHeight())

    TM42_Joypad.release(self)
    self:setVisible(false)
    self:removeFromUIManager()
    TM42_MissionEditorWindow.instance = nil
end

-- Keep an explicit form order: hidden type-specific fields and disabled controls
-- never receive focus. Preserve the actual control when a combo rebuilds the form.
function TM42_MissionEditorWindow:rebuildJoypadFields()
    local previous = self:getJoypadFocus()
    self:clearJoypadFocus(self.tm42JoypadData)
    self:clearJoypadButtonsList()
    local fields = {
        self.titleEntry, self.typeCombo, self.visibilityCombo, self.descriptionEntry, self.storyEntry, self.storyImageEntry,
        self.summaryEntry, self.targetEntry, self.killsEntry, self.distanceEntry,
        self.reachXEntry, self.reachYEntry, self.reachZEntry, self.reachRadiusEntry, self.reachHereButton,
        self.globalToggle, self.globalKillsEntry, self.globalNeedsEntry, self.globalNeedsPick, self.globalDaysEntry,
        self.ambushToggle, self.ambushCountEntry, self.ambushDelayEntry, self.ambushRadiusEntry, self.ambushFailEntry, self.ambushOutfitEntry,
        self.itemEntry, self.itemPickButton, self.consumeCombo, self.rewardsEntry, self.rewardsPickButton, self.coinsEntry, self.xpPerkCombo, self.xpAmountEntry, self.rewardModeCombo, self.prerequisiteCombo,
        self.sequenceCombo, self.kindCombo, self.tierCombo, self.advToggle, self.stepCombo, self.repeatCombo, self.letterEntry,
        self.modeButton, self.backButton, self.nextButton, self.saveButton
    }
    local found = false
    for _, field in ipairs(fields) do
        if TM42_Joypad.usable(field) then
            self:insertNewLineOfButtons(field)
            if field == previous then found = true end
        end
    end
    if self.joyfocus then
        self:setJoypadFocus(found and previous or self.titleEntry, self.joyfocus)
        self:ensureVisible()
    elseif found then
        self.joypadIndexY = self:getChildJoypadIndexY(previous)
        self.joypadIndex = 1
    end
end

function TM42_MissionEditorWindow:ensureVisible()
    local control = self:getJoypadFocus()
    if not control or control.parent ~= self.body then return end
    local body = self.body
    local top = control.y - FONT_SMALL - 8
    local bottom = control.y + control.height + 8
    local scroll = body:getYScroll()
    if top + scroll < 0 then scroll = -top
    elseif bottom + scroll > body.height then scroll = body.height - bottom end
    body:setYScroll(scroll)
    body:clampScroll()
    body:updateScrollbars()
end

function TM42_MissionEditorWindow:onGainJoypadFocus(data)
    TM42_Joypad.gain(self, data)
    self:rebuildJoypadFields()
    self:restoreJoypadFocus(data)
    self:ensureVisible()
    self.saveButton:setJoypadButton(Joypad.Texture.YButton)
end
function TM42_MissionEditorWindow:onLoseJoypadFocus(data)
    self.saveButton:clearJoypadButton()
    TM42_Joypad.lose(self, data)
end

function TM42_MissionEditorWindow:moveJoypadField(delta, data)
    local field = self:getJoypadFocus()
    if field and field.isCombobox and field.expanded then
        if delta < 0 then field:onJoypadDirUp(data) else field:onJoypadDirDown(data) end
        return
    end
    self:rebuildJoypadFields()
    local row = math.max(1, math.min(#self.joypadButtonsY, self.joypadIndexY + delta))
    local nextRow = self.joypadButtonsY[row]
    if nextRow then self:setJoypadFocus(nextRow[1], data) end
    self:ensureVisible()
end
function TM42_MissionEditorWindow:onJoypadDirUp(data) self:moveJoypadField(-1, data) end
function TM42_MissionEditorWindow:onJoypadDirDown(data) self:moveJoypadField(1, data) end
function TM42_MissionEditorWindow:onJoypadDirLeft(data) end
function TM42_MissionEditorWindow:onJoypadDirRight(data) end
function TM42_MissionEditorWindow:onJoypadDown(button, data)
    if not TM42_Joypad.isPrimary(data) then return end
    local field = self:getJoypadFocus()
    if button == Joypad.BButton then
        if field and field.isCombobox and field.expanded then
            ISPanelJoypad.onJoypadDown(self, button, data)
        else self:close() end
    elseif button == Joypad.YButton then
        if not (field and field.isCombobox and field.expanded) then TM42_Joypad.click(TM42_Joypad.usable(self.nextButton) and self.nextButton or self.saveButton) end
    elseif TM42_Joypad.usable(field) then
        -- Includes the game's own on-screen keyboard and combo popup lifecycle.
        ISPanelJoypad.onJoypadDown(self, button, data)
    end
end
function TM42_MissionEditorWindow:getAPrompt() return getText("IGUI_TM42_Config_Edit") end
function TM42_MissionEditorWindow:getBPrompt() return getText("IGUI_TM42_Btn_Close") end
function TM42_MissionEditorWindow:getYPrompt()
    if TM42_Joypad.usable(self.nextButton) then return L("Wiz_Next") end
    return TM42_Joypad.usable(self.saveButton) and getText("IGUI_TM42_Config_Save") or nil
end

function TM42_MissionEditorWindow.open(mission, joypadData, previous, presetSequence)
    if TM42_MissionEditorWindow.instance then
        TM42_MissionEditorWindow.instance:close()
    end

    local screenWidth, screenHeight = getScreenSize()
    local minWidth = math.min(EDITOR_MIN_WIDTH, screenWidth - 20)
    local minHeight = math.min(EDITOR_MIN_HEIGHT, screenHeight - 20)
    local width = math.max(minWidth, math.min(TM42_MissionEditorWindow.lastWidth or S(700), screenWidth - 20))
    local height = math.max(minHeight, math.min(TM42_MissionEditorWindow.lastHeight or S(660), screenHeight - 20))

    local window = TM42_MissionEditorWindow:new(math.floor((screenWidth - width) / 2), math.floor((screenHeight - height) / 2), width, height, mission)
    window.presetSequence = presetSequence
    window.minimumWidth = minWidth
    window.minimumHeight = minHeight
    window:initialise()
    window:instantiate()
    window:addToUIManager()
    window:setVisible(true)
    TM42_MissionEditorWindow.instance = window
    if joypadData then TM42_Joypad.focus(window, joypadData, previous) end
end

function TM42.refreshMissionConfigUI()
    if TM42_MissionConfigWindow.instance then
        TM42_MissionConfigWindow.instance:refreshMissions()
    end
end

-- Usado pela janela principal para nao tratar a tecla de atalho enquanto o admin digita.
function TM42.isAdminTextFocused()
    local function focused(entry)
        return entry and entry.isFocused and entry:isFocused() or false
    end

    local config = TM42_MissionConfigWindow.instance
    if config and focused(config.searchBox) then
        return true
    end

    local editor = TM42_MissionEditorWindow.instance
    if editor then
        for _, entry in ipairs({
            editor.titleEntry, editor.descriptionEntry, editor.storyEntry, editor.storyImageEntry, editor.summaryEntry, editor.targetEntry,
            editor.killsEntry, editor.distanceEntry, editor.reachXEntry, editor.reachYEntry, editor.reachZEntry, editor.reachRadiusEntry, editor.ambushCountEntry, editor.ambushDelayEntry, editor.ambushRadiusEntry, editor.ambushFailEntry, editor.ambushOutfitEntry, editor.itemEntry, editor.rewardsEntry, editor.coinsEntry, editor.xpAmountEntry, editor.letterEntry, editor.newSequenceEntry, editor.globalDaysEntry, editor.globalKillsEntry, editor.globalNeedsEntry
        }) do
            if focused(entry) then
                return true
            end
        end
    end
    return false
end

function TM42.onMissionCatalogResult(args)
    if args and args.catalog then
        TM42.MissionCatalog.applySnapshot(args.catalog)
    end

    local text, color = getResultText(args)
    if TM42_MissionConfigWindow.instance then
        TM42_MissionConfigWindow.instance:setStatus(text, color)
        TM42_MissionConfigWindow.instance:refreshMissions()
    end

    if TM42_MissionEditorWindow.instance then
        if args and args.ok == true then
            TM42_MissionEditorWindow.instance:close()
        else
            TM42_MissionEditorWindow.instance.statusText = text
            TM42_MissionEditorWindow.instance.statusColor = color
            TM42_MissionEditorWindow.instance.saveButton:setEnable(true)
            TM42_MissionEditorWindow.instance:jumpToErrorStep(args and args.reason)
        end
    end

    if TM42.refreshUIState then
        TM42.refreshUIState()
    end
end

local function onFillWorldObjectContextMenu(playerIndex, context, worldObjects, test)
    if test then
        return
    end

    local player = getSpecificPlayer(playerIndex)
    if playerIndex ~= 0 or player ~= getPlayer() or not isMissionConfigAllowed(player) then
        return
    end

    context:addOptionOnTop(getText("IGUI_TM42_Config_Context"), nil, function()
        TM42_MissionConfigWindow.open()
        local data = JoypadState and JoypadState.players[playerIndex + 1]
        if data and player:getJoypadBind() ~= -1 then TM42_Joypad.openConfig(playerIndex) end
    end)
end

Events.OnFillWorldObjectContextMenu.Add(onFillWorldObjectContextMenu)

-- ===========================================================================
-- Seletor de itens (recompensas e item exigido): busca por nome traduzido,
-- varios itens de uma vez, quantidade ajustavel e ID tecnico preenchido sozinho.
-- ===========================================================================
TM42_ItemPicker = ISCollapsableWindowJoypad:derive("TM42_ItemPicker")
TM42_ItemPickerCatalog = ISScrollingListBox:derive("TM42_ItemPickerCatalog")
TM42_ItemPickerSelected = ISScrollingListBox:derive("TM42_ItemPickerSelected")

TM42_ItemPicker.instance = nil
TM42_ItemPicker.catalog = nil

local PICKER_MIN_WIDTH = S(720)
local PICKER_MIN_HEIGHT = S(460)
local PICKER_MAX_RESULTS = 300

local function pickerSafeCall(target, method)
    if not target or not target[method] then return nil end
    local ok, value = pcall(target[method], target)
    if ok then return value end
    return nil
end

-- Lista de itens do jogo (carregada uma vez): { id, name, lname }.
local function getItemCatalog()
    if TM42_ItemPicker.catalog then
        return TM42_ItemPicker.catalog
    end

    local catalog = {}
    local manager = getScriptManager and getScriptManager() or nil
    local items = manager and manager.getAllItems and manager:getAllItems() or nil
    if items then
        for index = 0, items:size() - 1 do
            local scriptItem = items:get(index)
            local fullName = pickerSafeCall(scriptItem, "getFullName")
            if fullName and not pickerSafeCall(scriptItem, "getObsolete") and not pickerSafeCall(scriptItem, "isHidden") then
                local displayName = pickerSafeCall(scriptItem, "getDisplayName") or fullName
                displayName = (getTextOrNull and getTextOrNull(displayName)) or displayName
                catalog[#catalog + 1] = {
                    id = tostring(fullName),
                    name = tostring(displayName),
                    lname = string.lower(tostring(displayName)) .. " " .. string.lower(tostring(fullName))
                }
            end
        end
    end
    table.sort(catalog, function(left, right)
        if left.name ~= right.name then
            return string.lower(left.name) < string.lower(right.name)
        end
        return left.id < right.id
    end)
    TM42_ItemPicker.catalog = catalog
    return catalog
end

local function getPickerEntryName(entry)
    if entry.pool then
        return L("Picker_Pool", entry.pool)
    end
    local byId = TM42_ItemPicker.catalogById
    if not byId then
        byId = {}
        for _, catalogEntry in ipairs(getItemCatalog()) do byId[catalogEntry.id] = catalogEntry.name end
        TM42_ItemPicker.catalogById = byId
    end
    if byId[entry.type] then return byId[entry.type] end
    return TM42.getItemDisplayName and TM42.getItemDisplayName(entry.type) or tostring(entry.type)
end

-- ---------------------------------------------------------------------------
-- Lista do catalogo (esquerda)
-- ---------------------------------------------------------------------------
function TM42_ItemPickerCatalog:new(x, y, width, height, owner)
    local o = ISScrollingListBox:new(x, y, width, height)
    setmetatable(o, self)
    self.__index = self
    o.owner = owner
    o.itemheight = FONT_SMALL * 2 + S(16)
    o.font = UIFont.Small
    o.backgroundColor = COLORS.section
    o.borderColor = COLORS.line
    return o
end

function TM42_ItemPickerCatalog:doDrawItem(y, item, alt)
    local entry = item and item.item or nil
    local rowHeight = self.itemheight
    item.height = rowHeight
    if not entry then return y + rowHeight end

    local picked = self.owner and self.owner:findSelected(entry.id)
    local hover = (self.mouseoverselected == item.index) and not self:isMouseOverScrollBar()
    local fill = picked and COLORS.rowSelected or (hover and COLORS.rowHover or COLORS.row)
    local border = picked and COLORS.rowBorderSelected or COLORS.rowBorder
    local cardW = self.width - 12 - 14
    self:drawRect(6, y + 2, cardW, rowHeight - 4, fill.a, fill.r, fill.g, fill.b)
    self:drawRectBorder(6, y + 2, cardW, rowHeight - 4, 1, border.r, border.g, border.b)

    local badgeText = picked and ("x" .. tostring(picked.count)) or "+"
    local badgeW = math.max(S(28), textWidth(UIFont.Small, badgeText) + 12)
    local badgeColor = picked and COLORS.successText or COLORS.dim
    self:drawText(badgeText, 6 + cardW - badgeW + 4, y + 2 + math.floor((rowHeight - 4 - FONT_SMALL) / 2), badgeColor.r, badgeColor.g, badgeColor.b, 1, UIFont.Small)

    self:drawText(fitText(UIFont.Small, entry.name, cardW - badgeW - 24), 16, y + 6, COLORS.text.r, COLORS.text.g, COLORS.text.b, 1, UIFont.Small)
    self:drawText(fitText(UIFont.Small, entry.id, cardW - badgeW - 24), 16, y + 6 + FONT_SMALL + 2, COLORS.dim.r, COLORS.dim.g, COLORS.dim.b, 1, UIFont.Small)
    return y + rowHeight
end

-- ---------------------------------------------------------------------------
-- Lista dos itens escolhidos (direita) com - quantidade + e remover
-- ---------------------------------------------------------------------------
local function getSelectedLayout(width, rowHeight)
    local size = S(26)
    local gap = S(4)
    local right = width - 14 - 10
    local removeX = right - size
    local plusX = removeX - gap - size
    local qtyW = S(54)
    local qtyX = plusX - gap - qtyW
    local minusX = qtyX - gap - size
    return {
        size = size, y = math.floor((rowHeight - size) / 2),
        removeX = removeX, plusX = plusX, qtyX = qtyX, qtyW = qtyW, minusX = minusX,
        textRight = minusX - 10
    }
end

function TM42_ItemPickerSelected:new(x, y, width, height, owner)
    local o = ISScrollingListBox:new(x, y, width, height)
    setmetatable(o, self)
    self.__index = self
    o.owner = owner
    o.itemheight = FONT_SMALL * 2 + S(20)
    o.font = UIFont.Small
    o.backgroundColor = COLORS.section
    o.borderColor = COLORS.line
    return o
end

local function drawPickerButton(list, x, y, size, label, color, filled)
    list:drawRect(x, y, size, size, 1, filled and COLORS.danger.r or 0.12, filled and COLORS.danger.g or 0.12, filled and COLORS.danger.b or 0.13)
    list:drawRectBorder(x, y, size, size, 1, color.r, color.g, color.b)
    list:drawTextCentre(label, x + math.floor(size / 2), y + math.floor((size - FONT_SMALL) / 2), COLORS.text.r, COLORS.text.g, COLORS.text.b, 1, UIFont.Small)
end

function TM42_ItemPickerSelected:doDrawItem(y, item, alt)
    local entry = item and item.item or nil
    local rowHeight = self.itemheight
    item.height = rowHeight
    if not entry then return y + rowHeight end

    local layout = getSelectedLayout(self.width, rowHeight)
    local cardW = self.width - 12 - 14
    self:drawRect(6, y + 2, cardW, rowHeight - 4, 1, COLORS.row.r, COLORS.row.g, COLORS.row.b)
    self:drawRectBorder(6, y + 2, cardW, rowHeight - 4, 1, COLORS.rowBorder.r, COLORS.rowBorder.g, COLORS.rowBorder.b)
    self:drawRect(6, y + 2, 3, rowHeight - 4, 1, COLORS.amber.r, COLORS.amber.g, COLORS.amber.b)

    local textRight = layout.textRight - 16
    self:drawText(fitText(UIFont.Small, getPickerEntryName(entry), textRight), 16, y + 6, COLORS.text.r, COLORS.text.g, COLORS.text.b, 1, UIFont.Small)
    self:drawText(fitText(UIFont.Small, entry.pool and ("pool:" .. entry.pool) or entry.type, textRight), 16, y + 6 + FONT_SMALL + 2, COLORS.dim.r, COLORS.dim.g, COLORS.dim.b, 1, UIFont.Small)

    local by = y + layout.y
    drawPickerButton(self, layout.minusX - 8, by, layout.size, "-", COLORS.amber)
    self:drawRect(layout.qtyX - 8, by, layout.qtyW, layout.size, 1, 0.025, 0.026, 0.029)
    self:drawRectBorder(layout.qtyX - 8, by, layout.qtyW, layout.size, 1, 0.45, 0.45, 0.47)
    self:drawTextCentre(tostring(entry.count), layout.qtyX - 8 + math.floor(layout.qtyW / 2), by + math.floor((layout.size - FONT_SMALL) / 2), COLORS.text.r, COLORS.text.g, COLORS.text.b, 1, UIFont.Small)
    drawPickerButton(self, layout.plusX - 8, by, layout.size, "+", COLORS.amber)
    drawPickerButton(self, layout.removeX - 8, by, layout.size, "x", { r = 0.43, g = 0.19, b = 0.16 }, true)
    return y + rowHeight
end

function TM42_ItemPickerSelected:getActionAt(x, y)
    if self:isMouseOverScrollBar() then return nil end
    local row = self:rowAt(x, y)
    local listItem = row and self.items[row] or nil
    if not listItem or not listItem.item then return nil end

    local layout = getSelectedLayout(self.width, self.itemheight)
    local localY = y - self:topOfItem(row)
    if localY < layout.y or localY > layout.y + layout.size then return nil, row end

    local function inside(bx, bw)
        return x >= bx - 8 and x <= bx - 8 + bw
    end
    if inside(layout.minusX, layout.size) then return "minus", row end
    if inside(layout.qtyX, layout.qtyW) then return "qty", row end
    if inside(layout.plusX, layout.size) then return "plus", row end
    if inside(layout.removeX, layout.size) then return "remove", row end
    return nil, row
end

function TM42_ItemPickerSelected:onMouseDown(x, y)
    local action, row = self:getActionAt(x, y)
    if action then
        self.pressedAction, self.pressedRow = action, row
        return true
    end
    self.pressedAction = nil
    return true
end

function TM42_ItemPickerSelected:onMouseUp(x, y)
    local action, row = self:getActionAt(x, y)
    local pressedAction, pressedRow = self.pressedAction, self.pressedRow
    self.pressedAction, self.pressedRow = nil, nil
    if action and action == pressedAction and row == pressedRow then
        self.owner:onSelectedAction(action, row)
    end
    return true
end

function TM42_ItemPickerSelected:onMouseUpOutside(x, y)
    self.pressedAction, self.pressedRow = nil, nil
end

-- ---------------------------------------------------------------------------
-- Janela
-- ---------------------------------------------------------------------------
function TM42_ItemPicker:new(x, y, width, height, options)
    local o = ISCollapsableWindowJoypad:new(x, y, width, height)
    setmetatable(o, self)
    self.__index = self
    o.backgroundColor = COLORS.background
    o.borderColor = COLORS.border
    o.minimumWidth = PICKER_MIN_WIDTH
    o.minimumHeight = PICKER_MIN_HEIGHT
    o.title = options.title or L("Picker_Title")
    o.resizable = true
    o.pin = true
    o.options = options
    o.single = options.single == true
    o.selection = {}
    for _, entry in ipairs(options.initial or {}) do
        o.selection[#o.selection + 1] = { type = entry.type, pool = entry.pool, count = math.max(1, math.floor(tonumber(entry.count) or 1)) }
    end
    o.searchText = nil
    o.layoutWidth = -1
    o.layoutHeight = -1
    return o
end

function TM42_ItemPicker:initialise()
    ISCollapsableWindow.initialise(self)
end

function TM42_ItemPicker:findSelected(itemType)
    for _, entry in ipairs(self.selection) do
        if entry.type == itemType then return entry end
    end
    return nil
end

function TM42_ItemPicker:createChildren()
    ISCollapsableWindow.createChildren(self)

    self.searchBox = ISTextEntryBox:new("", PAD, self:titleBarHeight() + S(40), S(300), FONT_SMALL + S(10))
    self.searchBox.font = UIFont.Small
    self.searchBox:initialise()
    self.searchBox:instantiate()
    self.searchBox.placeholderText = L("Picker_Search")
    self.searchBox.backgroundColor = COLORS.input
    self.searchBox.borderColor = { r = 0.23, g = 0.23, b = 0.25, a = 1 }
    if self.searchBox.setClearButton then self.searchBox:setClearButton(true) end
    self:addChild(self.searchBox)

    self.catalogList = TM42_ItemPickerCatalog:new(PAD, 0, S(300), 100, self)
    self.catalogList.target = self
    self.catalogList.onmousedown = function(owner, entry)
        if entry then owner:addCatalogItem(entry) end
    end
    initChild(self, self.catalogList)

    self.selectedList = TM42_ItemPickerSelected:new(0, 0, S(300), 100, self)
    self.selectedList.target = self
    initChild(self, self.selectedList)

    self.confirmButton = addButton(self, 0, 0, S(160), BUTTON_HEIGHT, upperText(L("Picker_Confirm")), self, TM42_ItemPicker.onConfirmClick, "primary")
    self.cancelButton = addButton(self, 0, 0, S(120), BUTTON_HEIGHT, upperText(L("Picker_Cancel")), self, TM42_ItemPicker.onCancelClick, "default")

    configureNativeWindowChrome(self)
    self:applyLayout(true)
    self:refreshCatalog()
    self:refreshSelected()
end

function TM42_ItemPicker:applyLayout(force)
    if not self.catalogList or not self.confirmButton then return end
    local width, height = math.floor(self:getWidth()), math.floor(self:getHeight())
    if not force and self.layoutWidth == width and self.layoutHeight == height then return end
    self.layoutWidth, self.layoutHeight = width, height

    local titleHeight = self:titleBarHeight()
    local gap = S(10)
    local headerY = titleHeight + S(8)
    local searchY = headerY + FONT_SMALL + S(6)
    local listY = searchY + FONT_SMALL + S(10) + S(8)
    local footerY = height - PAD - BUTTON_HEIGHT
    local hintHeight = FONT_SMALL * 2 + S(6)
    local listBottom = footerY - hintHeight - S(6)

    local leftWidth = math.floor((width - PAD * 2 - gap) * 0.55)
    local rightX = PAD + leftWidth + gap
    local rightWidth = width - PAD - rightX

    self.searchBox:setX(PAD)
    self.searchBox:setY(searchY)
    self.searchBox:setWidth(leftWidth)
    self.searchBox:setHeight(FONT_SMALL + S(10))

    self.catalogList:setX(PAD)
    self.catalogList:setY(listY)
    self.catalogList:setWidth(leftWidth)
    self.catalogList:setHeight(math.max(S(80), listBottom - listY))

    self.selectedList:setX(rightX)
    self.selectedList:setY(searchY)
    self.selectedList:setWidth(rightWidth)
    self.selectedList:setHeight(math.max(S(80), listBottom - searchY))

    self.layoutInfo = { headerY = headerY, rightX = rightX, hintY = listBottom + S(4), leftWidth = leftWidth, rightWidth = rightWidth }

    self.cancelButton:setX(width - PAD - S(120))
    self.cancelButton:setY(footerY)
    self.cancelButton:setWidth(S(120))
    self.cancelButton:setHeight(BUTTON_HEIGHT)
    self.confirmButton:setX(PAD)
    self.confirmButton:setY(footerY)
    self.confirmButton:setWidth(width - PAD * 2 - S(120) - S(10))
    self.confirmButton:setHeight(BUTTON_HEIGHT)
end

function TM42_ItemPicker:refreshCatalog()
    local query = string.lower(string.gsub(string.gsub(tostring(self.searchBox:getInternalText() or ""), "^%s+", ""), "%s+$", ""))
    self.searchText = query
    self.catalogList:clear()
    local shown, matched = 0, 0
    for _, entry in ipairs(getItemCatalog()) do
        if query == "" or string.find(entry.lname, query, 1, true) then
            matched = matched + 1
            if shown < PICKER_MAX_RESULTS then
                self.catalogList:addItem(entry.name, entry)
                shown = shown + 1
            end
        end
    end
    self.matchedCount, self.shownCount = matched, shown
    self.catalogList.selected = -1
end

function TM42_ItemPicker:refreshSelected()
    self.selectedList:clear()
    for _, entry in ipairs(self.selection) do
        self.selectedList:addItem(getPickerEntryName(entry), entry)
    end
end

function TM42_ItemPicker:addCatalogItem(catalogEntry)
    if self.single then
        self.selection = { { type = catalogEntry.id, count = 1 } }
    else
        local existing = self:findSelected(catalogEntry.id)
        if existing then
            existing.count = math.min(1000, existing.count + (isShiftKeyDown and isShiftKeyDown() and 10 or 1))
        else
            self.selection[#self.selection + 1] = { type = catalogEntry.id, count = 1 }
        end
    end
    self:refreshSelected()
end

function TM42_ItemPicker:onSelectedAction(action, row)
    local entry = self.selection[row]
    if not entry then return end
    local step = (isShiftKeyDown and isShiftKeyDown()) and 10 or 1
    if action == "minus" then
        entry.count = math.max(1, entry.count - step)
    elseif action == "plus" then
        entry.count = math.min(1000, entry.count + step)
    elseif action == "remove" then
        table.remove(self.selection, row)
        self:refreshSelected()
    elseif action == "qty" then
        self:promptQuantity(entry)
    end
end

function TM42_ItemPicker:promptQuantity(entry)
    local screenWidth, screenHeight = getScreenSize()
    local width, height = S(380), S(160)
    local box = ISTextBox:new(
        math.floor((screenWidth - width) / 2),
        math.floor((screenHeight - height) / 2),
        width, height,
        L("Picker_QtyPrompt"),
        tostring(entry.count),
        self,
        TM42_ItemPicker.onQuantityConfirm,
        0,
        entry
    )
    box:initialise()
    box:addToUIManager()
    if box.entry and box.entry.setOnlyNumbers then box.entry:setOnlyNumbers(true) end
end

function TM42_ItemPicker.onQuantityConfirm(target, button, entry)
    if not button or button.internal ~= "OK" or not entry then return end
    local text = tostring(button.parent and button.parent.entry and button.parent.entry:getText() or "")
    local number = math.floor(tonumber(text) or entry.count)
    entry.count = math.max(1, math.min(1000, number))
end

function TM42_ItemPicker.onConfirmClick(target)
    local result = {}
    for _, entry in ipairs(target.selection) do
        result[#result + 1] = { type = entry.type, pool = entry.pool, count = entry.count }
    end
    local callback = target.options.onConfirm
    target:close()
    if callback then callback(result) end
end

function TM42_ItemPicker.onCancelClick(target)
    target:close()
end

function TM42_ItemPicker:update()
    ISCollapsableWindow.update(self)
    self:applyLayout(false)
    if self.searchBox then
        local text = string.lower(string.gsub(string.gsub(tostring(self.searchBox:getInternalText() or ""), "^%s+", ""), "%s+$", ""))
        if text ~= self.searchText then
            self:refreshCatalog()
        end
    end
end

function TM42_ItemPicker:prerender()
    self:applyLayout(false)
    ISCollapsableWindow.prerender(self)

    local info = self.layoutInfo
    if not info then return end
    self:drawText(upperText(L("Picker_AllItems")), PAD + 2, info.headerY, COLORS.dim.r, COLORS.dim.g, COLORS.dim.b, 1, UIFont.Small)
    local title = self.single and L("Picker_Chosen") or L("Picker_Chosen")
    self:drawText(upperText(title), info.rightX + 2, info.headerY, COLORS.dim.r, COLORS.dim.g, COLORS.dim.b, 1, UIFont.Small)

    if self.matchedCount and self.matchedCount > self.shownCount then
        local text = L("Picker_Refine", self.shownCount, self.matchedCount)
        self:drawText(fitText(UIFont.Small, text, info.leftWidth), PAD + 2, info.hintY + FONT_SMALL + 2, COLORS.amber.r, COLORS.amber.g, COLORS.amber.b, 1, UIFont.Small)
    end
    local hint = self.single and L("Picker_HintSingle") or L("Picker_HintMulti")
    local lines = wrapText(UIFont.Small, hint, info.leftWidth, 1)
    drawLines(self, UIFont.Small, lines, PAD + 2, info.hintY, COLORS.muted, FONT_SMALL)

    if #self.selection == 0 then
        local emptyLines = wrapText(UIFont.Small, L("Picker_Empty"), info.rightWidth - PAD * 2, 3)
        drawLines(self, UIFont.Small, emptyLines, self.selectedList.x + PAD, self.selectedList.y + PAD, COLORS.dim, FONT_SMALL)
    end
end

function TM42_ItemPicker:close()
    self:setVisible(false)
    if self.searchBox and self.searchBox.unfocus then self.searchBox:unfocus() end
    self:removeFromUIManager()
    if TM42_ItemPicker.instance == self then
        TM42_ItemPicker.instance = nil
    end
end

-- options: { title, single, initial = { {type|pool, count} }, onConfirm = function(list) end }
function TM42_ItemPicker.open(options)
    if TM42_ItemPicker.instance then
        TM42_ItemPicker.instance:close()
    end
    local screenWidth, screenHeight = getScreenSize()
    local width = math.min(math.max(PICKER_MIN_WIDTH, S(820)), screenWidth - 20)
    local height = math.min(math.max(PICKER_MIN_HEIGHT, S(560)), screenHeight - 20)
    local window = TM42_ItemPicker:new(math.floor((screenWidth - width) / 2), math.floor((screenHeight - height) / 2), width, height, options or {})
    window:initialise()
    window:instantiate()
    window:addToUIManager()
    window:setVisible(true)
    window:bringToTop()
    TM42_ItemPicker.instance = window
end

-- Mantem o seletor fora do caminho do texto digitado na janela principal.
local previousIsAdminTextFocused = TM42.isAdminTextFocused
function TM42.isAdminTextFocused()
    local picker = TM42_ItemPicker.instance
    if picker and picker.searchBox and picker.searchBox.isFocused and picker.searchBox:isFocused() then
        return true
    end
    return previousIsAdminTextFocused and previousIsAdminTextFocused() or false
end

-- ===========================================================================
-- Configuracao da loja (admin): itens a venda, quantidade entregue e preco
-- ===========================================================================
TM42_ShopConfigWindow = ISCollapsableWindowJoypad:derive("TM42_ShopConfigWindow")
TM42_ShopConfigWindow.instance = nil
TM42_ShopConfigList = ISScrollingListBox:derive("TM42_ShopConfigList")

local SHOP_DEFAULT_PRICE = 100

local function getShopRowLayout(width, rowHeight)
    local size = S(26)
    local gap = S(4)
    local right = width - 14 - 10
    local removeX = right - size
    local priceW = S(86)
    local priceX = removeX - gap * 2 - priceW
    local plusX = priceX - gap * 2 - size
    local qtyW = S(44)
    local qtyX = plusX - gap - qtyW
    local minusX = qtyX - gap - size
    return {
        size = size, y = math.floor((rowHeight - size) / 2),
        removeX = removeX, priceX = priceX, priceW = priceW,
        plusX = plusX, qtyX = qtyX, qtyW = qtyW, minusX = minusX,
        textRight = minusX - 10
    }
end

function TM42_ShopConfigList:new(x, y, width, height, owner)
    local o = ISScrollingListBox:new(x, y, width, height)
    setmetatable(o, self)
    self.__index = self
    o.owner = owner
    o.itemheight = FONT_SMALL * 2 + S(20)
    o.font = UIFont.Small
    o.backgroundColor = COLORS.section
    o.borderColor = COLORS.line
    return o
end

function TM42_ShopConfigList:doDrawItem(y, item, alt)
    local entry = item and item.item or nil
    local rowHeight = self.itemheight
    item.height = rowHeight
    if not entry then return y + rowHeight end

    local layout = getShopRowLayout(self.width, rowHeight)
    local cardW = self.width - 12 - 14
    self:drawRect(6, y + 2, cardW, rowHeight - 4, 1, COLORS.row.r, COLORS.row.g, COLORS.row.b)
    self:drawRectBorder(6, y + 2, cardW, rowHeight - 4, 1, COLORS.rowBorder.r, COLORS.rowBorder.g, COLORS.rowBorder.b)
    self:drawRect(6, y + 2, 3, rowHeight - 4, 1, COLORS.amber.r, COLORS.amber.g, COLORS.amber.b)

    local textRight = layout.textRight - 16
    local name = TM42.getItemDisplayName and TM42.getItemDisplayName(entry.type) or entry.type
    self:drawText(fitText(UIFont.Small, name, textRight), 16, y + 6, COLORS.text.r, COLORS.text.g, COLORS.text.b, 1, UIFont.Small)
    self:drawText(fitText(UIFont.Small, entry.type, textRight), 16, y + 6 + FONT_SMALL + 2, COLORS.dim.r, COLORS.dim.g, COLORS.dim.b, 1, UIFont.Small)

    local by = y + layout.y
    drawPickerButton(self, layout.minusX - 8, by, layout.size, "-", COLORS.amber)
    self:drawRect(layout.qtyX - 8, by, layout.qtyW, layout.size, 1, 0.025, 0.026, 0.029)
    self:drawRectBorder(layout.qtyX - 8, by, layout.qtyW, layout.size, 1, 0.45, 0.45, 0.47)
    self:drawTextCentre(tostring(entry.count), layout.qtyX - 8 + math.floor(layout.qtyW / 2), by + math.floor((layout.size - FONT_SMALL) / 2), COLORS.text.r, COLORS.text.g, COLORS.text.b, 1, UIFont.Small)
    drawPickerButton(self, layout.plusX - 8, by, layout.size, "+", COLORS.amber)

    self:drawRect(layout.priceX - 8, by, layout.priceW, layout.size, 1, 0.025, 0.026, 0.029)
    self:drawRectBorder(layout.priceX - 8, by, layout.priceW, layout.size, 1, COLORS.amber.r, COLORS.amber.g, COLORS.amber.b)
    self:drawTextCentre(fitText(UIFont.Small, TM42.formatCoins(entry.price), layout.priceW - 8), layout.priceX - 8 + math.floor(layout.priceW / 2), by + math.floor((layout.size - FONT_SMALL) / 2), COLORS.amber.r, COLORS.amber.g, COLORS.amber.b, 1, UIFont.Small)

    drawPickerButton(self, layout.removeX - 8, by, layout.size, "x", { r = 0.43, g = 0.19, b = 0.16 }, true)
    return y + rowHeight
end

function TM42_ShopConfigList:getActionAt(x, y)
    if self:isMouseOverScrollBar() then return nil end
    local row = self:rowAt(x, y)
    local listItem = row and self.items[row] or nil
    if not listItem or not listItem.item then return nil end

    local layout = getShopRowLayout(self.width, self.itemheight)
    local localY = y - self:topOfItem(row)
    if localY < layout.y or localY > layout.y + layout.size then return nil, row end

    local function inside(bx, bw) return x >= bx - 8 and x <= bx - 8 + bw end
    if inside(layout.minusX, layout.size) then return "minus", row end
    if inside(layout.qtyX, layout.qtyW) then return "qty", row end
    if inside(layout.plusX, layout.size) then return "plus", row end
    if inside(layout.priceX, layout.priceW) then return "price", row end
    if inside(layout.removeX, layout.size) then return "remove", row end
    return nil, row
end

function TM42_ShopConfigList:onMouseDown(x, y)
    local action, row = self:getActionAt(x, y)
    self.pressedAction, self.pressedRow = action, row
    return true
end

function TM42_ShopConfigList:onMouseUp(x, y)
    local action, row = self:getActionAt(x, y)
    local pressedAction, pressedRow = self.pressedAction, self.pressedRow
    self.pressedAction, self.pressedRow = nil, nil
    if action and action == pressedAction and row == pressedRow then
        self.owner:onRowAction(action, row)
    end
    return true
end

function TM42_ShopConfigList:onMouseUpOutside(x, y)
    self.pressedAction, self.pressedRow = nil, nil
end

-- ---------------------------------------------------------------------------
function TM42_ShopConfigWindow:new(x, y, width, height)
    local o = ISCollapsableWindowJoypad:new(x, y, width, height)
    setmetatable(o, self)
    self.__index = self
    o.backgroundColor = COLORS.background
    o.borderColor = COLORS.border
    o.minimumWidth = S(640)
    o.minimumHeight = S(420)
    o.title = L("Shop_ConfigTitle")
    o.resizable = true
    o.pin = true
    o.items = {}
    for _, entry in ipairs(TM42.getShopItems()) do
        o.items[#o.items + 1] = { id = entry.id, type = entry.type, count = entry.count, price = entry.price }
    end
    o.dirty = false
    o.statusText, o.statusColor = nil, nil
    o.pendingSave = false
    o.layoutWidth = -1
    o.layoutHeight = -1
    return o
end

function TM42_ShopConfigWindow:createChildren()
    ISCollapsableWindow.createChildren(self)

    self.list = TM42_ShopConfigList:new(PAD, 0, 300, 100, self)
    self.list.target = self
    initChild(self, self.list)

    self.addButton = addButton(self, 0, 0, S(180), BUTTON_HEIGHT, upperText(L("Shop_AddItems")), self, TM42_ShopConfigWindow.onAddItems, "default")
    self.saveButton = addButton(self, 0, 0, S(160), BUTTON_HEIGHT, upperText(L("Shop_Save")), self, TM42_ShopConfigWindow.onSaveClick, "primary")

    configureNativeWindowChrome(self)
    self:applyLayout(true)
    self:refreshList()
end

function TM42_ShopConfigWindow:applyLayout(force)
    if not self.list or not self.saveButton then return end
    local width, height = math.floor(self:getWidth()), math.floor(self:getHeight())
    if not force and self.layoutWidth == width and self.layoutHeight == height then return end
    self.layoutWidth, self.layoutHeight = width, height

    local top = self:titleBarHeight() + S(10) + FONT_SMALL * 2 + S(10)
    local footerY = height - PAD - BUTTON_HEIGHT
    local statusHeight = FONT_SMALL + S(8)
    self.list:setX(PAD)
    self.list:setY(top)
    self.list:setWidth(width - PAD * 2)
    self.list:setHeight(math.max(S(80), footerY - statusHeight - top - S(6)))

    self.addButton:setX(PAD)
    self.addButton:setY(footerY)
    self.addButton:setWidth(S(180))
    self.addButton:setHeight(BUTTON_HEIGHT)
    self.saveButton:setX(PAD + S(180) + S(10))
    self.saveButton:setY(footerY)
    self.saveButton:setWidth(width - PAD * 2 - S(180) - S(10))
    self.saveButton:setHeight(BUTTON_HEIGHT)
    self.statusY = footerY - statusHeight
end

function TM42_ShopConfigWindow:refreshList()
    self.list:clear()
    for _, entry in ipairs(self.items) do
        self.list:addItem(entry.type, entry)
    end
end

function TM42_ShopConfigWindow:markDirty()
    self.dirty = true
    self.statusText, self.statusColor = nil, nil
end

function TM42_ShopConfigWindow:onRowAction(action, row)
    local entry = self.items[row]
    if not entry then return end
    local step = (isShiftKeyDown and isShiftKeyDown()) and 10 or 1
    if action == "minus" then
        entry.count = math.max(1, entry.count - step)
        self:markDirty()
    elseif action == "plus" then
        entry.count = math.min(1000, entry.count + step)
        self:markDirty()
    elseif action == "remove" then
        table.remove(self.items, row)
        self:markDirty()
        self:refreshList()
    elseif action == "qty" then
        self:promptNumber(L("Picker_QtyPrompt"), entry.count, function(value)
            entry.count = math.max(1, math.min(1000, value))
            self:markDirty()
        end)
    elseif action == "price" then
        self:promptNumber(L("Shop_PricePrompt"), entry.price, function(value)
            entry.price = math.max(0, math.min(TM42.MAX_SHOP_PRICE, value))
            self:markDirty()
        end)
    end
end

function TM42_ShopConfigWindow:promptNumber(prompt, current, onValue)
    local screenWidth, screenHeight = getScreenSize()
    local width, height = S(380), S(160)
    local box = ISTextBox:new(
        math.floor((screenWidth - width) / 2),
        math.floor((screenHeight - height) / 2),
        width, height,
        prompt,
        tostring(current),
        self,
        TM42_ShopConfigWindow.onNumberConfirm,
        0,
        onValue
    )
    box:initialise()
    box:addToUIManager()
    if box.entry and box.entry.setOnlyNumbers then box.entry:setOnlyNumbers(true) end
end

function TM42_ShopConfigWindow.onNumberConfirm(target, button, onValue)
    if not button or button.internal ~= "OK" or not onValue then return end
    local text = tostring(button.parent and button.parent.entry and button.parent.entry:getText() or "")
    local number = tonumber(text)
    if number then onValue(math.floor(number)) end
end

function TM42_ShopConfigWindow.onAddItems(target)
    TM42_ItemPicker.open({
        title = L("Picker_Title"),
        single = false,
        initial = {},
        onConfirm = function(list)
            for _, entry in ipairs(list) do
                if entry.type then
                    target.items[#target.items + 1] = { type = entry.type, count = entry.count or 1, price = SHOP_DEFAULT_PRICE }
                end
            end
            target:markDirty()
            target:refreshList()
        end
    })
end

function TM42_ShopConfigWindow.onSaveClick(target)
    if not TM42.ShopEnabled then return end
    local payload = {}
    for _, entry in ipairs(target.items) do
        payload[#payload + 1] = { id = entry.id, type = entry.type, count = entry.count, price = entry.price }
    end

    target.statusText, target.statusColor = L("Shop_Saving"), COLORS.amber
    target.pendingSave = true

    if isClient() then
        sendClientCommand(getPlayer(), TM42.Module, "AdminSaveShop", { items = payload })
        return
    end

    local executed, ok, reason, snapshot = pcall(TM42.MissionCatalog.saveShop, payload)
    if not executed then
        ok, reason = false, "storage_unavailable"
    end
    target:onSaveResult({ ok = ok, reason = ok and nil or reason or ok })
end

function TM42_ShopConfigWindow:onSaveResult(args)
    if not self.pendingSave then return end
    self.pendingSave = false
    if args and args.ok == false then
        self.statusText = L("Shop_Failed", tostring(args.reason or "?"))
        self.statusColor = { r = 0.80, g = 0.35, b = 0.30 }
        return
    end
    self.dirty = false
    self.statusText, self.statusColor = L("Shop_Saved"), COLORS.successText
    self.items = {}
    for _, entry in ipairs(TM42.getShopItems()) do
        self.items[#self.items + 1] = { id = entry.id, type = entry.type, count = entry.count, price = entry.price }
    end
    self:refreshList()
end

-- Chamado pela logica quando o servidor responde ao salvamento.
function TM42.refreshShopConfigUI(args)
    local window = TM42_ShopConfigWindow.instance
    if window and args and args.ok ~= nil then
        window:onSaveResult(args)
    end
end

function TM42_ShopConfigWindow:update()
    ISCollapsableWindow.update(self)
    self:applyLayout(false)
end

function TM42_ShopConfigWindow:prerender()
    self:applyLayout(false)
    ISCollapsableWindow.prerender(self)

    local top = self:titleBarHeight() + S(8)
    local hintLines = wrapText(UIFont.Small, L("Shop_Hint"), self.width - PAD * 2 - 6, 2)
    drawLines(self, UIFont.Small, hintLines, PAD + 2, top, COLORS.muted, FONT_SMALL + 2)

    if self.statusY then
        local text, color = self.statusText, self.statusColor
        if not text and self.dirty then text, color = L("Shop_Unsaved"), COLORS.amber end
        if text then
            self:drawText(fitText(UIFont.Small, text, self.width - PAD * 2), PAD + 2, self.statusY + 2, color.r, color.g, color.b, 1, UIFont.Small)
        end
    end

    if #self.items == 0 then
        local lines = wrapText(UIFont.Small, L("Shop_EmptyAdmin"), self.width - PAD * 4, 3)
        drawLines(self, UIFont.Small, lines, self.list.x + PAD, self.list.y + PAD, COLORS.dim, FONT_SMALL + 2)
    end
end

function TM42_ShopConfigWindow:close()
    self:setVisible(false)
    self:removeFromUIManager()
    if TM42_ShopConfigWindow.instance == self then
        TM42_ShopConfigWindow.instance = nil
    end
end

function TM42_ShopConfigWindow.open()
    if not TM42.ShopEnabled then return end
    if TM42_ShopConfigWindow.instance then
        TM42_ShopConfigWindow.instance:bringToTop()
        return
    end
    local screenWidth, screenHeight = getScreenSize()
    local width = math.min(S(720), screenWidth - 40)
    local height = math.min(S(540), screenHeight - 40)
    local window = TM42_ShopConfigWindow:new(math.floor((screenWidth - width) / 2), math.floor((screenHeight - height) / 2), width, height)
    window:initialise()
    window:instantiate()
    window:addToUIManager()
    window:setVisible(true)
    window:bringToTop()
    TM42_ShopConfigWindow.instance = window
end

-- ===========================================================================
-- Carteiras (admin): saldo de todos os jogadores e ajuste (adicionar/retirar/definir)
-- ===========================================================================
TM42_WalletsWindow = ISCollapsableWindowJoypad:derive("TM42_WalletsWindow")
TM42_WalletsWindow.instance = nil
TM42_WalletsList = ISScrollingListBox:derive("TM42_WalletsList")
TM42_AdjustWindow = ISCollapsableWindowJoypad:derive("TM42_AdjustWindow")
TM42_AdjustWindow.instance = nil

local WALLET_REFRESH_MS = 20000

local function nowMs()
    if getTimestampMs then
        return getTimestampMs()
    end
    return math.floor(os.time() * 1000)
end
local WALLET_FILTERS = { "all", "online", "offline" }

local function shortKey(key)
    key = tostring(key or "")
    if #key > 18 then
        return string.sub(key, 1, 10) .. "..." .. string.sub(key, -4)
    end
    return key
end

local function formatAgo(timestamp)
    local now = TM42.getRealWorldTimestamp and TM42.getRealWorldTimestamp() or 0
    timestamp = tonumber(timestamp)
    if not timestamp or timestamp <= 0 then return nil end
    if timestamp > 100000000000 then timestamp = timestamp / 1000 end
    local diff = math.max(0, now - timestamp)
    if diff < 120 then return L("Wallets_Ago_Now") end
    if diff < 3600 then return L("Wallets_Ago_Min", math.floor(diff / 60)) end
    if diff < 86400 then return L("Wallets_Ago_Hour", math.floor(diff / 3600)) end
    return L("Wallets_Ago_Day", math.floor(diff / 86400))
end

local function getWalletDisplayName(entry)
    if entry.name and entry.name ~= "" then
        return entry.name, false
    end
    return L("Wallets_Unknown") .. " " .. shortKey(entry.key), true
end

local function getStateText(entry)
    if entry.online then return L("Wallets_Online") end
    local ago = formatAgo(entry.lastSeen)
    if ago then return L("Wallets_OfflineSince", ago) end
    return L("Wallets_Offline")
end

-- Larguras das colunas fixas (tudo medido, nada quebra com fonte maior).
local function getWalletColumns(width)
    local actionLabels = { upperText(L("Wallets_Add")), upperText(L("Wallets_Remove")), upperText(L("Wallets_Set")) }
    local gap = S(4)
    local btnW = {}
    local actionsW = 0
    for index, label in ipairs(actionLabels) do
        btnW[index] = textWidth(UIFont.Small, label) + S(18)
        actionsW = actionsW + btnW[index] + (index > 1 and gap or 0)
    end
    local stateW = math.max(S(150), textWidth(UIFont.Small, L("Wallets_OfflineSince", L("Wallets_Ago_Day", 99))) + S(30))
    local balW = math.max(S(86), textWidth(UIFont.Small, "999.999.999") + S(14))
    local missW = math.max(S(70), textWidth(UIFont.Small, upperText(L("Wallets_ColMissions"))) + S(14))
    local inner = width - 14 - 12 -- area do cartao
    local right = 6 + inner - 10
    local actionsX = right - actionsW
    local missX = actionsX - S(12) - missW
    local balX = missX - balW
    local stateX = balX - S(8) - stateW
    local nameX = 6 + 14
    return {
        nameX = nameX, nameW = stateX - nameX - S(8),
        stateX = stateX, stateW = stateW, balX = balX, balW = balW, missX = missX, missW = missW,
        actionsX = actionsX, actionsW = actionsW, btnW = btnW, gap = gap
    }, actionLabels
end

local function getWalletsMinWidth()
    local columns = getWalletColumns(0)
    -- getWalletColumns(0) usa width=0: soma das colunas fixas = distancia de nameX ate a direita.
    local fixed = (6 + (0 - 14 - 12) - 10) - columns.stateX
    return math.max(S(720), fixed + S(150) + 6 + 14 + 10 + 14 + 12 + PAD * 2)
end

-- ---------------------------------------------------------------------------
function TM42_WalletsList:new(x, y, width, height, owner)
    local o = ISScrollingListBox:new(x, y, width, height)
    setmetatable(o, self)
    self.__index = self
    o.owner = owner
    o.itemheight = math.max(S(34), FONT_SMALL + S(16))
    o.font = UIFont.Small
    o.backgroundColor = COLORS.section
    o.borderColor = COLORS.line
    return o
end

function TM42_WalletsList:doDrawItem(y, item, alt)
    local entry = item and item.item or nil
    local rowHeight = self.itemheight
    item.height = rowHeight
    if not entry then return y + rowHeight end

    local cols, labels = getWalletColumns(self.width)
    local cardW = self.width - 12 - 14
    local fill = (self.mouseoverselected == item.index and not self:isMouseOverScrollBar()) and COLORS.rowHover or (alt and COLORS.rowAlt or COLORS.row)
    self:drawRect(6, y + 2, cardW, rowHeight - 4, 1, fill.r, fill.g, fill.b)
    self:drawRectBorder(6, y + 2, cardW, rowHeight - 4, 1, COLORS.rowBorder.r, COLORS.rowBorder.g, COLORS.rowBorder.b)
    self:drawRect(6, y + 2, 3, rowHeight - 4, 1, (entry.online and COLORS.success or COLORS.dim).r, (entry.online and COLORS.success or COLORS.dim).g, (entry.online and COLORS.success or COLORS.dim).b)

    local textY = y + math.floor((rowHeight - FONT_SMALL) / 2)
    local name, unknown = getWalletDisplayName(entry)
    local nameColor = unknown and COLORS.dim or COLORS.text
    self:drawText(fitText(UIFont.Small, name, cols.nameW), cols.nameX, textY, nameColor.r, nameColor.g, nameColor.b, 1, UIFont.Small)

    local dot = math.max(6, math.floor(FONT_SMALL / 2))
    local dotColor = entry.online and COLORS.success or COLORS.dim
    self:drawRect(cols.stateX, y + math.floor((rowHeight - dot) / 2), dot, dot, 1, dotColor.r, dotColor.g, dotColor.b)
    self:drawText(fitText(UIFont.Small, getStateText(entry), cols.stateW - dot - 8), cols.stateX + dot + 8, textY, COLORS.muted.r, COLORS.muted.g, COLORS.muted.b, 1, UIFont.Small)

    local balText = TM42.formatCoins(entry.wallet)
    self:drawText(balText, cols.balX + cols.balW - textWidth(UIFont.Small, balText), textY, COLORS.amber.r, COLORS.amber.g, COLORS.amber.b, 1, UIFont.Small)
    local doneText = tostring(entry.done or 0)
    self:drawText(doneText, cols.missX + cols.missW - textWidth(UIFont.Small, doneText) - S(8), textY, COLORS.text.r, COLORS.text.g, COLORS.text.b, 1, UIFont.Small)

    local btnH = math.min(rowHeight - S(10), FONT_SMALL + S(10))
    local by = y + math.floor((rowHeight - btnH) / 2)
    local bx = cols.actionsX
    local styles = {
        { border = COLORS.success, fill = { r = 0.07, g = 0.12, b = 0.06 }, text = COLORS.successText },
        { border = COLORS.dangerHover, fill = { r = 0.17, g = 0.07, b = 0.06 }, text = { r = 0.91, g = 0.70, b = 0.66 } },
        { border = { r = 0.35, g = 0.35, b = 0.37 }, fill = { r = 0.094, g = 0.094, b = 0.102 }, text = COLORS.text }
    }
    local hoverAction = self.hoverRow == item.index and self.hoverAction or nil
    for index = 1, 3 do
        local st = styles[index]
        local f = st.fill
        local k = hoverAction == index and 1.7 or 1
        self:drawRect(bx, by, cols.btnW[index], btnH, 1, math.min(1, f.r * k), math.min(1, f.g * k), math.min(1, f.b * k))
        self:drawRectBorder(bx, by, cols.btnW[index], btnH, 1, st.border.r, st.border.g, st.border.b)
        self:drawTextCentre(labels[index], bx + math.floor(cols.btnW[index] / 2), by + math.floor((btnH - FONT_SMALL) / 2), st.text.r, st.text.g, st.text.b, 1, UIFont.Small)
        bx = bx + cols.btnW[index] + cols.gap
    end
    return y + rowHeight
end

-- Qual botao esta sob o mouse (1 adicionar, 2 retirar, 3 definir) e a linha.
function TM42_WalletsList:getActionAt(x, y)
    if self:isMouseOverScrollBar() then return nil end
    local row = self:rowAt(x, y)
    local listItem = row and self.items[row] or nil
    if not listItem or not listItem.item then return nil end
    local cols = getWalletColumns(self.width)
    local btnH = math.min(self.itemheight - S(10), FONT_SMALL + S(10))
    local localY = y - self:topOfItem(row)
    local top = math.floor((self.itemheight - btnH) / 2)
    if localY < top or localY > top + btnH then return nil, row end
    local bx = cols.actionsX
    for index = 1, 3 do
        if x >= bx and x <= bx + cols.btnW[index] then return index, row end
        bx = bx + cols.btnW[index] + cols.gap
    end
    return nil, row
end

function TM42_WalletsList:onMouseMove(dx, dy)
    ISScrollingListBox.onMouseMove(self, dx, dy)
    local action, row = self:getActionAt(self:getMouseX(), self:getMouseY())
    self.hoverAction, self.hoverRow = action, row
end

function TM42_WalletsList:onMouseMoveOutside(dx, dy)
    self.hoverAction, self.hoverRow = nil, nil
end

function TM42_WalletsList:onMouseDown(x, y)
    local action, row = self:getActionAt(x, y)
    self.pressedAction, self.pressedRow = action, row
    return true
end

function TM42_WalletsList:onMouseUp(x, y)
    local action, row = self:getActionAt(x, y)
    local pressedAction, pressedRow = self.pressedAction, self.pressedRow
    self.pressedAction, self.pressedRow = nil, nil
    if action and action == pressedAction and row == pressedRow then
        local listItem = self.items[row]
        if listItem and listItem.item then
            self.owner:onRowAction(action, listItem.item)
        end
    end
    return true
end

function TM42_WalletsList:onMouseUpOutside(x, y)
    self.pressedAction, self.pressedRow = nil, nil
end

-- ---------------------------------------------------------------------------
function TM42_WalletsWindow:new(x, y, width, height)
    local o = ISCollapsableWindowJoypad:new(x, y, width, height)
    setmetatable(o, self)
    self.__index = self
    o.backgroundColor = COLORS.background
    o.borderColor = COLORS.border
    o.title = L("Wallets_Title")
    o.resizable = true
    o.pin = true
    o.wallets = {}
    o.total = 0
    o.loaded = false
    o.filter = "all"
    o.sortKey = "wallet"
    o.sortDesc = true
    o.shownCount = 0
    o.lastRequestMs = 0
    o.statusText, o.statusColor = nil, nil
    o.signature = nil
    o.layoutWidth, o.layoutHeight = -1, -1
    return o
end

function TM42_WalletsWindow:getHeaderHeight()
    return FONT_MEDIUM + FONT_SMALL + S(18)
end

function TM42_WalletsWindow:createChildren()
    ISCollapsableWindow.createChildren(self)

    self.searchBox = addTextEntry(self, 0, 0, S(200), FONT_SMALL + S(10), false, L("Wallets_Search"))
    self.refreshButton = addButton(self, 0, 0, S(110), FONT_SMALL + S(10), upperText(L("Wallets_Refresh")), self, TM42_WalletsWindow.onRefresh, "default")
    self.filterButtons = {}
    for _, id in ipairs(WALLET_FILTERS) do
        local label = L(id == "all" and "Wallets_FilterAll" or (id == "online" and "Wallets_FilterOnline" or "Wallets_FilterOffline"))
        local button = addButton(self, 0, 0, textWidth(UIFont.Small, label) + S(24), FONT_SMALL + S(8), label, self, TM42_WalletsWindow.onFilter, "default")
        button.filterId = id
        self.filterButtons[#self.filterButtons + 1] = button
    end

    self.list = TM42_WalletsList:new(PAD, 0, 300, 100, self)
    self.list.target = self
    initChild(self, self.list)

    configureNativeWindowChrome(self)
    self.minimumWidth = getWalletsMinWidth()
    self.minimumHeight = S(420)
    self:applyLayout(true)
end

function TM42_WalletsWindow:applyLayout(force)
    if not self.list or not self.searchBox then return end
    local width, height = math.floor(self:getWidth()), math.floor(self:getHeight())
    if not force and self.layoutWidth == width and self.layoutHeight == height then return end
    self.layoutWidth, self.layoutHeight = width, height

    local titleH = self:titleBarHeight()
    local headerH = self:getHeaderHeight()
    local entryH = FONT_SMALL + S(10)
    local searchW = math.max(S(150), math.min(S(240), math.floor(width * 0.26)))

    self.searchBox:setX(width - PAD - searchW)
    self.searchBox:setY(titleH + math.floor((headerH - entryH) / 2))
    self.searchBox:setWidth(searchW)
    self.searchBox:setHeight(entryH)
    local refreshW = math.max(S(100), textWidth(UIFont.Small, self.refreshButton.title or "") + S(26))
    self.refreshButton:setWidth(refreshW)
    self.refreshButton:setHeight(entryH)
    self.refreshButton:setX(self.searchBox:getX() - 10 - refreshW)
    self.refreshButton:setY(self.searchBox:getY())

    -- Filtros: linha propria, alinhados a direita.
    local filterY = titleH + headerH + S(6)
    local fx = width - PAD
    for index = #self.filterButtons, 1, -1 do
        local button = self.filterButtons[index]
        button:setHeight(FONT_SMALL + S(8))
        fx = fx - button:getWidth()
        button:setX(fx)
        button:setY(filterY)
        fx = fx - 6
    end
    local filterRowH = FONT_SMALL + S(8) + S(6)

    local columnsY = filterY + filterRowH + S(4)
    local columnsH = FONT_SMALL + S(10)
    local footerH = FONT_SMALL * 2 + S(10)
    local listY = columnsY + columnsH
    self.list:setX(PAD)
    self.list:setY(listY)
    self.list:setWidth(width - PAD * 2)
    self.list:setHeight(math.max(S(80), height - listY - footerH - self:resizeWidgetHeight()))
    self.layout = { titleH = titleH, headerH = headerH, filterY = filterY, columnsY = columnsY, columnsH = columnsH, footerY = self.list:getY() + self.list:getHeight() + S(4) }
end

function TM42_WalletsWindow:requestData()
    self.lastRequestMs = nowMs()
    if not TM42.requestAdminWallets or not TM42.requestAdminWallets() then
        self.statusText, self.statusColor = L("Wallets_MP_Only"), COLORS.amber
    end
end

function TM42_WalletsWindow:onData(args)
    if args.ok == false then
        self.statusText = L("Wallets_Err_" .. tostring(args.reason or "unknown"))
        if self.statusText == "Wallets_Err_" .. tostring(args.reason or "unknown") then
            self.statusText = L("Wallets_Err_unknown")
        end
        self.statusColor = COLORS.successText
        self.statusColor = { r = 0.80, g = 0.35, b = 0.30 }
        self.pendingAdjust = false
        return
    end
    self.wallets = type(args.wallets) == "table" and args.wallets or {}
    self.total = tonumber(args.total) or 0
    self.loaded = true
    if self.pendingAdjust then
        self.pendingAdjust = false
        self.statusText, self.statusColor = L("Wallets_Done"), COLORS.successText
    end
    self.signature = nil
    self:rebuildList()
end

local function walletSorter(key, desc)
    return function(a, b)
        local va, vb
        if key == "name" then
            va, vb = string.lower(a.name or "~" .. tostring(a.key)), string.lower(b.name or "~" .. tostring(b.key))
        elseif key == "state" then
            va, vb = a.online and 1 or 0, b.online and 1 or 0
        elseif key == "done" then
            va, vb = tonumber(a.done) or 0, tonumber(b.done) or 0
        else
            va, vb = tonumber(a.wallet) or 0, tonumber(b.wallet) or 0
        end
        if va == vb then
            return string.lower(a.name or tostring(a.key)) < string.lower(b.name or tostring(b.key))
        end
        if desc then return va > vb end
        return va < vb
    end
end

function TM42_WalletsWindow:rebuildList()
    if not self.list then return end
    local filter = string.lower(tostring(self.searchBox and self.searchBox:getInternalText() or ""))
    local shown = {}
    for _, entry in ipairs(self.wallets) do
        local okFilter = self.filter == "all" or (self.filter == "online" and entry.online) or (self.filter == "offline" and not entry.online)
        if okFilter and filter ~= "" then
            local name = string.lower(tostring(entry.name or ""))
            okFilter = string.find(name, filter, 1, true) ~= nil or string.find(string.lower(tostring(entry.key)), filter, 1, true) ~= nil
        end
        if okFilter then shown[#shown + 1] = entry end
    end
    table.sort(shown, walletSorter(self.sortKey, self.sortDesc))
    self.list:clear()
    for _, entry in ipairs(shown) do
        self.list:addItem(tostring(entry.key), entry)
    end
    self.shownCount = #shown
end

function TM42_WalletsWindow:update()
    ISCollapsableWindow.update(self)
    self:applyLayout(false)
    local now = nowMs()
    if now - (self.lastRequestMs or 0) > WALLET_REFRESH_MS then
        self:requestData()
    end
    local filter = tostring(self.searchBox and self.searchBox:getInternalText() or "")
    local signature = filter .. "|" .. self.filter .. "|" .. self.sortKey .. "|" .. tostring(self.sortDesc)
    if signature ~= self.signature then
        self.signature = signature
        self:rebuildList()
    end
end

function TM42_WalletsWindow.onRefresh(window)
    window.statusText = nil
    window:requestData()
end

function TM42_WalletsWindow.onFilter(window, button)
    window.filter = button and button.filterId or "all"
end

function TM42_WalletsWindow:onRowAction(action, entry)
    local ops = { "add", "remove", "set" }
    TM42_AdjustWindow.open(self, entry, ops[action] or "add")
end

function TM42_WalletsWindow:onColumnClick(key)
    if self.sortKey == key then
        self.sortDesc = not self.sortDesc
    else
        self.sortKey = key
        self.sortDesc = key ~= "name"
    end
end

function TM42_WalletsWindow:onMouseDown(x, y)
    local lay = self.layout
    if lay and y >= lay.columnsY and y <= lay.columnsY + lay.columnsH then
        local cols = getWalletColumns(self.list:getWidth())
        local lx = x - self.list:getX()
        local key
        if lx >= cols.nameX and lx < cols.stateX - S(8) then key = "name"
        elseif lx >= cols.stateX and lx < cols.balX then key = "state"
        elseif lx >= cols.balX and lx < cols.missX then key = "wallet"
        elseif lx >= cols.missX and lx < cols.actionsX then key = "done" end
        if key then
            self:onColumnClick(key)
            return true
        end
    end
    return ISCollapsableWindow.onMouseDown(self, x, y)
end

function TM42_WalletsWindow:prerender()
    self:applyLayout(false)
    ISCollapsableWindow.prerender(self)
    local lay = self.layout
    if not lay then return end

    -- Faixa de resumo.
    self:drawRect(1, lay.titleH, self.width - 2, lay.headerH, COLORS.header.a, COLORS.header.r, COLORS.header.g, COLORS.header.b)
    self:drawRect(1, lay.titleH + lay.headerH - 1, self.width - 2, 1, 1, COLORS.line.r, COLORS.line.g, COLORS.line.b)

    local richest
    for _, entry in ipairs(self.wallets) do
        if not richest or (entry.wallet or 0) > (richest.wallet or 0) then richest = entry end
    end
    local stats = {
        { label = L("Wallets_Players"), value = tostring(#self.wallets), color = COLORS.text },
        { label = L("Wallets_Circulating"), value = TM42.formatCoins(self.total), color = COLORS.amber },
        { label = L("Wallets_Richest"), value = richest and ((richest.name or shortKey(richest.key)) .. "  " .. TM42.formatCoins(richest.wallet)) or "-", color = COLORS.text }
    }
    local limitX = self.refreshButton:getX() - 14
    local x = PAD + 4
    for _, stat in ipairs(stats) do
        local label = upperText(stat.label)
        local room = limitX - x - S(10)
        if room < textWidth(UIFont.Small, label) then break end
        local value = stat.value
        if textWidth(UIFont.Medium, value) > room then
            value = fitText(UIFont.Medium, value, room)
        end
        local w = math.max(textWidth(UIFont.Small, label), textWidth(UIFont.Medium, value))
        self:drawText(label, x, lay.titleH + S(7), COLORS.dim.r, COLORS.dim.g, COLORS.dim.b, 1, UIFont.Small)
        self:drawText(value, x, lay.titleH + S(7) + FONT_SMALL + 1, stat.color.r, stat.color.g, stat.color.b, 1, UIFont.Medium)
        x = x + w + S(26)
    end

    -- Realce do filtro ativo.
    for _, button in ipairs(self.filterButtons) do
        local active = button.filterId == self.filter
        button.borderColor = active and COLORS.amber or { r = 0.23, g = 0.23, b = 0.25, a = 1 }
        button.backgroundColor = active and { r = 0.23, g = 0.18, b = 0.08, a = 1 } or { r = 0.094, g = 0.094, b = 0.102, a = 0.98 }
        button.textColor = active and { r = 0.96, g = 0.86, b = 0.66, a = 1 } or { r = COLORS.text.r, g = COLORS.text.g, b = COLORS.text.b, a = 1 }
    end

    -- Titulos das colunas (clicaveis).
    local cols = getWalletColumns(self.list:getWidth())
    local base = self.list:getX()
    local arrow = self.sortDesc and " v" or " ^"
    local function header(key, text, x, w, right)
        local label = upperText(text) .. (self.sortKey == key and arrow or "")
        local color = self.sortKey == key and COLORS.amber or COLORS.dim
        if right then
            self:drawText(label, base + x + w - textWidth(UIFont.Small, label) - (key == "done" and S(8) or 0), lay.columnsY + S(5), color.r, color.g, color.b, 1, UIFont.Small)
        else
            self:drawText(fitText(UIFont.Small, label, w), base + x, lay.columnsY + S(5), color.r, color.g, color.b, 1, UIFont.Small)
        end
    end
    header("name", L("Wallets_ColPlayer"), cols.nameX, cols.nameW)
    header("state", L("Wallets_ColState"), cols.stateX, cols.stateW)
    header("wallet", L("Wallets_ColBalance"), cols.balX, cols.balW, true)
    header("done", L("Wallets_ColMissions"), cols.missX, cols.missW, true)
    self:drawText(fitText(UIFont.Small, upperText(L("Wallets_ColActions")), cols.actionsW), base + cols.actionsX, lay.columnsY + S(5), COLORS.dim.r, COLORS.dim.g, COLORS.dim.b, 1, UIFont.Small)

    -- Lista vazia / carregando.
    if #self.list.items == 0 then
        local text = self.loaded and L("Wallets_Empty") or L("Wallets_Loading")
        if self.statusText and not self.loaded then text = self.statusText end
        local lines = wrapText(UIFont.Small, text, self.width - PAD * 4, 3)
        drawLines(self, UIFont.Small, lines, self.list:getX() + PAD, self.list:getY() + PAD, COLORS.dim, FONT_SMALL + 2)
    end

    -- Rodape: contagem + status + nota.
    local fy = lay.footerY
    local count = L("Wallets_Showing", self.shownCount, #self.wallets)
    self:drawText(fitText(UIFont.Small, count, self.width - PAD * 2), PAD + 2, fy, COLORS.dim.r, COLORS.dim.g, COLORS.dim.b, 1, UIFont.Small)
    local text, color = self.statusText, self.statusColor
    if not text or not self.loaded then
        text, color = L("Wallets_Note"), COLORS.dim
    end
    self:drawText(fitText(UIFont.Small, text, self.width - PAD * 2), PAD + 2, fy + FONT_SMALL + 2, color.r, color.g, color.b, 1, UIFont.Small)
end

function TM42_WalletsWindow:close()
    self:setVisible(false)
    self:removeFromUIManager()
    if TM42_WalletsWindow.instance == self then
        TM42_WalletsWindow.instance = nil
    end
    if TM42_AdjustWindow.instance then
        TM42_AdjustWindow.instance:close()
    end
end

function TM42_WalletsWindow.open()
    if TM42_WalletsWindow.instance then
        TM42_WalletsWindow.instance:bringToTop()
        return
    end
    local screenWidth, screenHeight = getScreenSize()
    local minWidth = getWalletsMinWidth()
    local width = math.min(math.max(S(840), minWidth), screenWidth - 40)
    local height = math.min(S(560), screenHeight - 40)
    local window = TM42_WalletsWindow:new(math.floor((screenWidth - width) / 2), math.floor((screenHeight - height) / 2), width, height)
    window:initialise()
    window:instantiate()
    window:addToUIManager()
    window:setVisible(true)
    window:bringToTop()
    TM42_WalletsWindow.instance = window
    window:requestData()
end

-- Resposta do servidor (chamada pela logica do cliente).
function TM42.onAdminWalletsResult(args)
    local window = TM42_WalletsWindow.instance
    if window then window:onData(args or {}) end
end

-- ---------------------------------------------------------------------------
-- Popup: ajustar saldo de um jogador
-- ---------------------------------------------------------------------------
local function parseAdjustValue(entry)
    local text = string.gsub(tostring(entry and entry:getInternalText() or ""), "[^%d]", "")
    if text == "" or #text > 10 then return nil end
    return math.floor(tonumber(text) or 0)
end

function TM42_AdjustWindow:new(x, y, width, height, parentWindow, entry, op)
    local o = ISCollapsableWindowJoypad:new(x, y, width, height)
    setmetatable(o, self)
    self.__index = self
    o.backgroundColor = COLORS.background
    o.borderColor = COLORS.border
    o.parentWindow = parentWindow
    o.entry = entry
    o.op = op or "add"
    o.title = L("Adjust_Title", (getWalletDisplayName(entry)))
    o.resizable = false
    o.pin = true
    o.layoutWidth = -1
    return o
end

function TM42_AdjustWindow:createChildren()
    ISCollapsableWindow.createChildren(self)
    self.opButtons = {}
    for _, id in ipairs({ "add", "remove", "set" }) do
        local button = addButton(self, 0, 0, S(100), BUTTON_HEIGHT - S(4), upperText(L("Adjust_" .. (id == "add" and "Add" or (id == "remove" and "Remove" or "Set")))), self, TM42_AdjustWindow.onOp, "default")
        button.opId = id
        self.opButtons[#self.opButtons + 1] = button
    end
    self.valueEntry = addTextEntry(self, 0, 0, S(200), FONT_SMALL + S(12), false, nil)
    if self.valueEntry.setOnlyNumbers then self.valueEntry:setOnlyNumbers(true) end
    if self.valueEntry.setMaxTextLength then self.valueEntry:setMaxTextLength(10) end
    self.cancelButton = addButton(self, 0, 0, S(120), BUTTON_HEIGHT, upperText(L("Adjust_Cancel")), self, TM42_AdjustWindow.onCancel, "default")
    self.confirmButton = addButton(self, 0, 0, S(150), BUTTON_HEIGHT, upperText(L("Adjust_Confirm")), self, TM42_AdjustWindow.onConfirm, "primary")
    configureNativeWindowChrome(self)
    self:setResizable(false)
    self:applyLayout(true)
end

function TM42_AdjustWindow:applyLayout(force)
    if not self.valueEntry then return end
    local width, height = math.floor(self:getWidth()), math.floor(self:getHeight())
    if not force and self.layoutWidth == width and self.layoutHeight == height then return end
    self.layoutWidth, self.layoutHeight = width, height

    local titleH = self:titleBarHeight()
    local rowH = FONT_SMALL + S(6)
    local opY = titleH + PAD + rowH * 2 + S(6) + rowH
    local gap = S(4)
    local opW = math.floor((width - PAD * 2 - gap * 2) / 3)
    for index, button in ipairs(self.opButtons) do
        button:setX(PAD + (index - 1) * (opW + gap))
        button:setY(opY)
        button:setWidth(opW)
        button:setHeight(BUTTON_HEIGHT - S(4))
    end
    local valueLabelY = opY + BUTTON_HEIGHT - S(4) + S(8)
    self.valueEntry:setX(PAD)
    self.valueEntry:setY(valueLabelY + rowH)
    self.valueEntry:setWidth(width - PAD * 2)
    self.valueEntry:setHeight(FONT_SMALL + S(12))
    self.previewY = self.valueEntry:getY() + FONT_SMALL + S(12) + S(10)
    local btnY = height - PAD - BUTTON_HEIGHT
    local confirmW = math.max(S(130), math.floor((width - PAD * 3) / 2))
    self.confirmButton:setWidth(confirmW)
    self.confirmButton:setX(width - PAD - confirmW)
    self.confirmButton:setY(btnY)
    self.confirmButton:setHeight(BUTTON_HEIGHT)
    self.cancelButton:setWidth(width - PAD * 3 - confirmW)
    self.cancelButton:setX(PAD)
    self.cancelButton:setY(btnY)
    self.cancelButton:setHeight(BUTTON_HEIGHT)
    self.layout = { titleH = titleH, rowH = rowH, opY = opY, valueLabelY = valueLabelY }
end

function TM42_AdjustWindow:getResult()
    local value = parseAdjustValue(self.valueEntry)
    local current = tonumber(self.entry.wallet) or 0
    if value == nil then return nil, current end
    if (self.op == "add" or self.op == "remove") and value < 1 then return nil, current end
    local after
    if self.op == "add" then after = math.min(TM42.MAX_WALLET, current + value)
    elseif self.op == "remove" then after = math.max(0, current - value)
    else after = value end
    return value, current, after
end

function TM42_AdjustWindow:update()
    ISCollapsableWindow.update(self)
    self:applyLayout(false)
    self.confirmButton:setEnable((self:getResult()) ~= nil and not self.sending)
end

function TM42_AdjustWindow:prerender()
    self:applyLayout(false)
    ISCollapsableWindow.prerender(self)
    local lay = self.layout
    if not lay then return end
    local value, current, after = self:getResult()
    local y = lay.titleH + PAD
    self:drawText(L("Adjust_Current"), PAD + 2, y, COLORS.muted.r, COLORS.muted.g, COLORS.muted.b, 1, UIFont.Small)
    local cur = TM42.formatCoins(current)
    self:drawText(cur, self.width - PAD - 2 - textWidth(UIFont.Small, cur), y, COLORS.amber.r, COLORS.amber.g, COLORS.amber.b, 1, UIFont.Small)
    y = y + lay.rowH * 2 + S(6)
    self:drawText(upperText(L("Adjust_Operation")), PAD + 2, y, COLORS.dim.r, COLORS.dim.g, COLORS.dim.b, 1, UIFont.Small)
    self:drawText(upperText(L("Adjust_Value")), PAD + 2, lay.valueLabelY, COLORS.dim.r, COLORS.dim.g, COLORS.dim.b, 1, UIFont.Small)

    for _, button in ipairs(self.opButtons) do
        local active = button.opId == self.op
        local tone = button.opId == "add" and COLORS.success or (button.opId == "remove" and COLORS.dangerHover or COLORS.amber)
        button.borderColor = active and tone or { r = 0.23, g = 0.23, b = 0.25, a = 1 }
        button.backgroundColor = active and { r = tone.r * 0.30, g = tone.g * 0.30, b = tone.b * 0.30, a = 1 } or { r = 0.094, g = 0.094, b = 0.102, a = 0.98 }
    end

    -- Previa do saldo.
    local py = self.previewY
    self:drawRect(PAD, py, self.width - PAD * 2, FONT_SMALL + S(14), COLORS.section.a, COLORS.section.r, COLORS.section.g, COLORS.section.b)
    self:drawRectBorder(PAD, py, self.width - PAD * 2, FONT_SMALL + S(14), 1, COLORS.line.r, COLORS.line.g, COLORS.line.b)
    self:drawText(L("Adjust_After"), PAD + S(8), py + S(7), COLORS.muted.r, COLORS.muted.g, COLORS.muted.b, 1, UIFont.Small)
    local text, color
    if value == nil then
        text, color = "-", COLORS.dim
    else
        text = TM42.formatCoins(current) .. " > " .. TM42.formatCoins(after)
        color = self.op == "remove" and { r = 0.91, g = 0.70, b = 0.66 } or COLORS.successText
    end
    self:drawText(text, self.width - PAD - S(8) - textWidth(UIFont.Small, text), py + S(7), color.r, color.g, color.b, 1, UIFont.Small)
end

function TM42_AdjustWindow.onOp(window, button)
    if button and button.opId then window.op = button.opId end
end

function TM42_AdjustWindow.onCancel(window)
    window:close()
end

function TM42_AdjustWindow.onConfirm(window)
    local value = window:getResult()
    if value == nil then return end
    if window.parentWindow then
        window.parentWindow.pendingAdjust = true
        window.parentWindow.statusText, window.parentWindow.statusColor = L("Adjust_Sending"), COLORS.amber
    end
    TM42.adminAdjustWallet(window.entry.key, window.op, value)
    window:close()
end

function TM42_AdjustWindow:close()
    self:setVisible(false)
    self:removeFromUIManager()
    if TM42_AdjustWindow.instance == self then
        TM42_AdjustWindow.instance = nil
    end
end

function TM42_AdjustWindow.open(parentWindow, entry, op)
    if TM42_AdjustWindow.instance then
        TM42_AdjustWindow.instance:close()
    end
    local screenWidth, screenHeight = getScreenSize()
    local width = math.min(S(400), screenWidth - 40)
    local rowH = FONT_SMALL + S(6)
    local height = math.min(screenHeight - 40,
        S(24) + rowH * 3 + S(6) + (BUTTON_HEIGHT - S(4)) + S(8) + rowH + FONT_SMALL + S(12) + S(10) + FONT_SMALL + S(14) + S(14) + BUTTON_HEIGHT + PAD * 2 + S(10))
    local window = TM42_AdjustWindow:new(math.floor((screenWidth - width) / 2), math.floor((screenHeight - height) / 2), width, height, parentWindow, entry, op)
    window:initialise()
    window:instantiate()
    window:addToUIManager()
    window:setVisible(true)
    window:bringToTop()
    window:setAlwaysOnTop(true)
    TM42_AdjustWindow.instance = window
end

-- Nao dispara atalhos do jogo enquanto o admin digita nestas janelas.
local previousIsAdminTextFocusedWallets = TM42.isAdminTextFocused
function TM42.isAdminTextFocused()
    for _, entry in ipairs({
        TM42_WalletsWindow.instance and TM42_WalletsWindow.instance.searchBox or nil,
        TM42_AdjustWindow.instance and TM42_AdjustWindow.instance.valueEntry or nil
    }) do
        if entry and entry.isFocused and entry:isFocused() then
            return true
        end
    end
    return previousIsAdminTextFocusedWallets and previousIsAdminTextFocusedWallets() or false
end
-- ===========================================================================
-- Missao Global (admin): cria, reinicia e encerra a missao cooperativa do servidor.
-- Campos: titulo/descricao (opcionais), meta de zumbis, prazo em dias, moedas e itens.
-- ===========================================================================
TM42_GlobalWindow = ISCollapsableWindowJoypad:derive("TM42_GlobalWindow")
TM42_GlobalWindow.instance = nil

local function globalNumber(entry, default)
    local text = string.gsub(tostring(entry and entry:getInternalText() or ""), "[^%d]", "")
    if text == "" then return default end
    if #text > 9 then return nil end
    return math.floor(tonumber(text) or default)
end

function TM42_GlobalWindow:new(x, y, width, height)
    local o = ISCollapsableWindowJoypad:new(x, y, width, height)
    setmetatable(o, self)
    self.__index = self
    o.backgroundColor = COLORS.background
    o.borderColor = COLORS.border
    o.title = L("Global_Title")
    o.resizable = false
    o.pin = true
    o.statusText, o.statusColor = nil, nil
    o.sending = false
    o.layoutWidth, o.layoutHeight = -1, -1
    return o
end

function TM42_GlobalWindow:createChildren()
    ISCollapsableWindow.createChildren(self)
    local defaults = TM42.Global.defaultDefinition()

    self.titleEntry = addTextEntry(self, 0, 0, S(300), FONT_SMALL + S(10), false, L("Global_Field_Title"))
    self.descEntry = addTextEntry(self, 0, 0, S(300), FONT_SMALL * 4 + S(12), true, L("Global_Field_Desc"))
    self.targetEntry = addTextEntry(self, 0, 0, S(120), FONT_SMALL + S(10), false, nil)
    self.daysEntry = addTextEntry(self, 0, 0, S(120), FONT_SMALL + S(10), false, nil)
    self.coinsEntry = addTextEntry(self, 0, 0, S(120), FONT_SMALL + S(10), false, nil)
    self.itemsEntry = addTextEntry(self, 0, 0, S(300), FONT_SMALL + S(10), false, nil)
    for _, entry in ipairs({ self.targetEntry, self.daysEntry, self.coinsEntry }) do
        if entry.setOnlyNumbers then entry:setOnlyNumbers(true) end
        if entry.setMaxTextLength then entry:setMaxTextLength(9) end
    end
    self.targetEntry:setText(tostring(defaults.target))
    self.daysEntry:setText(tostring(defaults.days))
    self.coinsEntry:setText(tostring(defaults.coins))
    self.itemsEntry:setText(TM42.MissionCatalog.formatRewardSpec(defaults.rewards))

    self.needsEntry = addTextEntry(self, 0, 0, S(300), FONT_SMALL + S(10), false, nil)
    self.needsEntry:setText(TM42.Global.formatNeedsSpec(defaults.needs or {}))
    self.needsPickButton = addButton(self, 0, 0, S(110), FONT_SMALL + S(10), upperText(L("Global_Pick")), self, TM42_GlobalWindow.onPickNeeds, "default")
    self.pickButton = addButton(self, 0, 0, S(110), FONT_SMALL + S(10), upperText(L("Global_Pick")), self, TM42_GlobalWindow.onPick, "default")
    self.stopButton = addButton(self, 0, 0, S(150), BUTTON_HEIGHT, upperText(L("Global_Stop")), self, TM42_GlobalWindow.onStop, "danger")
    self.stopAllButton = addButton(self, 0, 0, S(150), BUTTON_HEIGHT, upperText(L("Global_StopAll")), self, TM42_GlobalWindow.onStopAll, "danger")
    self.startButton = addButton(self, 0, 0, S(200), BUTTON_HEIGHT, upperText(L("Global_Start")), self, TM42_GlobalWindow.onStart, "primary")

    configureNativeWindowChrome(self)
    self:setResizable(false)
    self:applyLayout(true)
end

function TM42_GlobalWindow:applyLayout(force)
    if not self.titleEntry then return end
    local width, height = math.floor(self:getWidth()), math.floor(self:getHeight())
    if not force and self.layoutWidth == width and self.layoutHeight == height then return end
    self.layoutWidth, self.layoutHeight = width, height

    local innerW = width - PAD * 2
    local labelH = FONT_SMALL + S(4)
    local entryH = FONT_SMALL + S(10)
    local y = self:titleBarHeight() + PAD
    self.rowH = FONT_SMALL + S(6)
    self.listRows = 6
    local statusH = self.rowH * (self.listRows + 2) + S(10)
    self.statusY, self.statusH = y, statusH
    y = y + statusH + S(10)

    self.labelTitleY = y
    y = y + labelH
    self.titleEntry:setX(PAD); self.titleEntry:setY(y); self.titleEntry:setWidth(innerW); self.titleEntry:setHeight(entryH)
    y = y + entryH + S(8)

    self.labelDescY = y
    y = y + labelH
    local descH = FONT_SMALL * 4 + S(12)
    self.descEntry:setX(PAD); self.descEntry:setY(y); self.descEntry:setWidth(innerW); self.descEntry:setHeight(descH)
    y = y + descH + S(8)

    local gap = S(10)
    local colW = math.floor((innerW - gap * 2) / 3)
    self.labelNumbersY = y
    y = y + labelH
    local entries = { self.targetEntry, self.daysEntry, self.coinsEntry }
    for index, entry in ipairs(entries) do
        entry:setX(PAD + (index - 1) * (colW + gap)); entry:setY(y); entry:setWidth(colW); entry:setHeight(entryH)
    end
    self.colW, self.colGap = colW, gap
    y = y + entryH + S(8)

    self.labelNeedsY = y
    y = y + labelH
    local needsPickW = math.max(S(100), textWidth(UIFont.Small, self.needsPickButton.title or "") + S(26))
    self.needsEntry:setX(PAD); self.needsEntry:setY(y); self.needsEntry:setWidth(innerW - needsPickW - S(8)); self.needsEntry:setHeight(entryH)
    self.needsPickButton:setX(width - PAD - needsPickW); self.needsPickButton:setY(y); self.needsPickButton:setWidth(needsPickW); self.needsPickButton:setHeight(entryH)
    y = y + entryH + S(8)

    self.labelItemsY = y
    y = y + labelH
    local pickW = math.max(S(100), textWidth(UIFont.Small, self.pickButton.title or "") + S(26))
    self.itemsEntry:setX(PAD); self.itemsEntry:setY(y); self.itemsEntry:setWidth(innerW - pickW - S(8)); self.itemsEntry:setHeight(entryH)
    self.pickButton:setX(width - PAD - pickW); self.pickButton:setY(y); self.pickButton:setWidth(pickW); self.pickButton:setHeight(entryH)
    y = y + entryH + S(8)

    self.hintY = y
    self.hintLines = wrapText(UIFont.Small, L("Global_Hint"), innerW, 6)
    y = y + #self.hintLines * (FONT_SMALL + 2) + S(8)

    self.feedbackY = y
    y = y + FONT_SMALL + S(10)

    local stopW = math.max(S(130), textWidth(UIFont.Small, self.stopButton.title or "") + S(28))
    local stopAllW = math.max(S(110), textWidth(UIFont.Small, self.stopAllButton.title or "") + S(28))
    self.stopButton:setX(PAD); self.stopButton:setY(y); self.stopButton:setWidth(stopW); self.stopButton:setHeight(BUTTON_HEIGHT)
    self.stopAllButton:setX(PAD + stopW + S(6)); self.stopAllButton:setY(y); self.stopAllButton:setWidth(stopAllW); self.stopAllButton:setHeight(BUTTON_HEIGHT)
    local startX = PAD + stopW + S(6) + stopAllW + S(10)
    self.startButton:setX(startX); self.startButton:setY(y)
    self.startButton:setWidth(width - PAD - startX); self.startButton:setHeight(BUTTON_HEIGHT)
    y = y + BUTTON_HEIGHT + PAD
    self.neededHeight = y + self:resizeWidgetHeight()
end

function TM42_GlobalWindow:getViews()
    return TM42.Global.getViews()
end

-- Missao selecionada na lista (a primeira, se nada foi escolhido ou a escolhida sumiu).
function TM42_GlobalWindow:getView()
    local views = self:getViews()
    if self.selectedSerial ~= nil then
        for _, view in ipairs(views) do
            if view.serial == self.selectedSerial then
                return view
            end
        end
    end
    local first = views[1]
    self.selectedSerial = first and first.serial or nil
    return first
end

function TM42_GlobalWindow:onMouseDown(x, y)
    local result = ISCollapsableWindow.onMouseDown(self, x, y)
    if not self.statusY or not self.rowH then return result end
    local firstRowY = self.statusY + S(7) + self.rowH
    if x < PAD or x > self.width - PAD or y < firstRowY then return result end
    local index = math.floor((y - firstRowY) / self.rowH) + 1
    local view = index >= 1 and index <= self.listRows and self:getViews()[index] or nil
    if view then
        self.selectedSerial = view.serial
    end
    return result
end

function TM42_GlobalWindow:update()
    ISCollapsableWindow.update(self)
    self:applyLayout(false)
    local view = self:getView()
    self.startButton:setEnable(not self.sending)
    self.stopButton:setEnable(view ~= nil and not self.sending)
    self.stopAllButton:setEnable(view ~= nil and not self.sending)
end

function TM42_GlobalWindow:prerender()
    self:applyLayout(false)
    ISCollapsableWindow.prerender(self)
    if not self.statusY then return end

    -- Caixa com a lista das missoes globais (clique para escolher qual encerrar).
    local views = self:getViews()
    local selected = self:getView()
    local innerW = self.width - PAD * 2
    self:drawRect(PAD, self.statusY, innerW, self.statusH, COLORS.section.a, COLORS.section.r, COLORS.section.g, COLORS.section.b)
    self:drawRectBorder(PAD, self.statusY, innerW, self.statusH, 1, COLORS.line.r, COLORS.line.g, COLORS.line.b)
    local activeCount = 0
    for _, view in ipairs(views) do
        if view.status == "active" then activeCount = activeCount + 1 end
    end
    local maxActive = TM42.Global.getMaxActive and TM42.Global.getMaxActive() or 5
    local headText, headColor = L("Global_Status_None"), COLORS.dim
    if #views > 0 then
        headText, headColor = L("Global_List_Header", #views, activeCount, maxActive), COLORS.muted
    end
    local textX = PAD + S(8)
    local rowY = self.statusY + S(7)
    self:drawText(fitText(UIFont.Small, headText, innerW - S(16)), textX, rowY, headColor.r, headColor.g, headColor.b, 1, UIFont.Small)
    for index = 1, math.min(#views, self.listRows) do
        local view = views[index]
        rowY = self.statusY + S(7) + self.rowH * index
        if selected and view.serial == selected.serial then
            self:drawRect(PAD + 2, rowY - 2, innerW - 4, self.rowH, 0.35, COLORS.amber.r, COLORS.amber.g, COLORS.amber.b)
        end
        local title = TM42.Global.buildMission(view).title
        local kills, target = TM42.formatCoins(view.kills or 0), TM42.formatCoins(view.target or 0)
        local text, color
        if view.status == "completed" then
            text, color = L("Global_List_Completed", title), COLORS.successText
        elseif view.status == "expired" then
            text, color = L("Global_List_Expired", title), { r = 0.91, g = 0.70, b = 0.66 }
        else
            local needs = type(view.needs) == "table" and view.needs or {}
            if #needs == 0 then
                text = L("Global_List_Active", title, kills, target, TM42.formatCoins(view.participants or 0))
            else
                local overall = TM42.Global.progressOf(tonumber(view.target) or 0, tonumber(view.kills) or 0, needs)
                text = L("Global_List_ActiveItems", title, math.floor(overall * 100), TM42.formatCoins(view.participants or 0))
            end
            local remaining = TM42.Global.remainingSeconds(view)
            text = text .. " | " .. (remaining and TM42.Global.formatDuration(remaining) or L("Global_NoDeadlineLine"))
            color = COLORS.amber
        end
        self:drawText(fitText(UIFont.Small, text, innerW - S(16)), textX, rowY, color.r, color.g, color.b, 1, UIFont.Small)
    end
    if #views > self.listRows then
        rowY = self.statusY + S(7) + self.rowH * self.listRows + self.rowH
        self:drawText("+" .. tostring(#views - self.listRows), textX, rowY, COLORS.muted.r, COLORS.muted.g, COLORS.muted.b, 1, UIFont.Small)
    end

    local function label(textKey, x, y)
        self:drawText(upperText(L(textKey)), x, y, COLORS.dim.r, COLORS.dim.g, COLORS.dim.b, 1, UIFont.Small)
    end
    label("Global_Field_Title", PAD + 2, self.labelTitleY)
    label("Global_Field_Desc", PAD + 2, self.labelDescY)
    label("Global_Field_Target", PAD + 2, self.labelNumbersY)
    label("Global_Field_Days", PAD + 2 + (self.colW + self.colGap), self.labelNumbersY)
    label("Global_Field_Coins", PAD + 2 + (self.colW + self.colGap) * 2, self.labelNumbersY)
    label("Global_Field_Needs", PAD + 2, self.labelNeedsY)
    label("Global_Field_Items", PAD + 2, self.labelItemsY)

    for index, line in ipairs(self.hintLines or {}) do
        self:drawText(line, PAD + 2, self.hintY + (index - 1) * (FONT_SMALL + 2), COLORS.muted.r, COLORS.muted.g, COLORS.muted.b, 1, UIFont.Small)
    end
    if self.statusText then
        local c = self.statusColor or COLORS.amber
        self:drawText(fitText(UIFont.Small, self.statusText, innerW), PAD + 2, self.feedbackY, c.r, c.g, c.b, 1, UIFont.Small)
    end
end

function TM42_GlobalWindow.onPick(window)
    local initial = TM42.MissionCatalog.parseRewardSpec(window.itemsEntry:getText())
    TM42_ItemPicker.open({
        title = L("Global_PickTitle"),
        single = false,
        initial = initial,
        onConfirm = function(list)
            window.itemsEntry:setText(TM42.MissionCatalog.formatRewardSpec(list))
        end
    })
end

function TM42_GlobalWindow.onPickNeeds(window)
    local initial = TM42.Global.parseNeedsSpec(window.needsEntry:getText())
    local exact = {}
    for _, entry in ipairs(initial) do if entry.variants == false then exact[entry.type] = true end end
    TM42_ItemPicker.open({
        title = L("Global_PickNeedsTitle"),
        single = false,
        initial = initial,
        onConfirm = function(list)
            for _, entry in ipairs(list) do if exact[entry.type] then entry.variants = false end end
            window.needsEntry:setText(TM42.Global.formatNeedsSpec(list))
        end
    })
end

function TM42_GlobalWindow:send()
    local def, reason = self:readDefinition()
    if not def then
        self.statusText, self.statusColor = L("Global_Err_" .. tostring(reason)), { r = 0.80, g = 0.35, b = 0.30 }
        return
    end
    self.sending = true
    self.statusText, self.statusColor = L("Global_Sending"), COLORS.amber
    if not TM42.adminGlobalStart(def) then
        self.sending = false
    end
end

function TM42_GlobalWindow:askConfirm(textKey, callback)
    local screenWidth, screenHeight = getScreenSize()
    local message = L(textKey)
    local width, height = ISModalDialog.CalcSize(420, 140, message)
    local modal = ISModalDialog:new((screenWidth - width) / 2, (screenHeight - height) / 2, width, height, message, true, self, callback, 0)
    modal:initialise()
    modal:addToUIManager()
    modal:setAlwaysOnTop(true)
end

function TM42_GlobalWindow.onStart(window)
    if window.sending then return end
    window:send()
end

function TM42_GlobalWindow.onStop(window)
    if window.sending or not window:getView() then return end
    window:askConfirm("Global_ConfirmStop", TM42_GlobalWindow.onStopConfirm)
end

function TM42_GlobalWindow.onStopConfirm(target, button)
    if not button or button.internal ~= "YES" or not target or target.sending then return end
    target.sending = true
    target.statusText, target.statusColor = L("Global_Sending"), COLORS.amber
    local view = target:getView()
    if not view or not TM42.adminGlobalStop(view.serial, false) then
        target.sending = false
    end
end

function TM42_GlobalWindow.onStopAll(window)
    if window.sending or not window:getView() then return end
    window:askConfirm("Global_ConfirmStopAll", TM42_GlobalWindow.onStopAllConfirm)
end

function TM42_GlobalWindow.onStopAllConfirm(target, button)
    if not button or button.internal ~= "YES" or not target or target.sending then return end
    target.sending = true
    target.statusText, target.statusColor = L("Global_Sending"), COLORS.amber
    if not TM42.adminGlobalStop(nil, true) then
        target.sending = false
    end
end

function TM42_GlobalWindow:close()
    self:setVisible(false)
    self:removeFromUIManager()
    if TM42_GlobalWindow.instance == self then
        TM42_GlobalWindow.instance = nil
    end
end

function TM42_GlobalWindow.open()
    if TM42_GlobalWindow.instance then
        TM42_GlobalWindow.instance:bringToTop()
        return
    end
    local screenWidth, screenHeight = getScreenSize()
    local width = math.min(S(560), screenWidth - 40)
    local window = TM42_GlobalWindow:new(0, 0, width, S(520))
    window:initialise()
    window:instantiate()
    window:applyLayout(true)
    local height = math.min(window.neededHeight or S(520), screenHeight - 40)
    window:setHeight(height)
    window:setX(math.floor((screenWidth - width) / 2))
    window:setY(math.floor((screenHeight - height) / 2))
    window:addToUIManager()
    window:setVisible(true)
    window:bringToTop()
    TM42_GlobalWindow.instance = window
    if TM42.requestGlobal then TM42.requestGlobal() end
end

-- Resposta do servidor/solo ao iniciar ou encerrar.
function TM42.onGlobalAdminResult(args)
    -- Criada pela flag "Missao Global" do editor: fecha o editor ao dar certo.
    local editor = TM42_MissionEditorWindow and TM42_MissionEditorWindow.instance or nil
    if editor and editor.globalPending then
        editor.globalPending = false
        if args and args.ok then
            editor:close()
            local config = TM42_MissionConfigWindow and TM42_MissionConfigWindow.instance or nil
            if config then config.statusText, config.statusColor = L("Global_Done_start"), COLORS.successText end
        else
            local key = "Global_Err_" .. tostring(args and args.reason or "unknown")
            local text = L(key)
            if text == key then text = L("Global_Err_unknown") end
            editor.statusText, editor.statusColor = text, { r = 0.80, g = 0.35, b = 0.30 }
            editor.saveButton:setEnable(true)
        end
    end

    local window = TM42_GlobalWindow.instance
    if not window then return end
    window.sending = false
    if args and args.ok then
        window.statusText, window.statusColor = L("Global_Done_" .. tostring(args.action or "start")), COLORS.successText
    else
        local key = "Global_Err_" .. tostring(args and args.reason or "unknown")
        local text = L(key)
        if text == key then text = L("Global_Err_unknown") end
        window.statusText, window.statusColor = text, { r = 0.80, g = 0.35, b = 0.30 }
    end
end

function TM42.refreshGlobalAdminUI()
    -- A janela le a visao atual a cada quadro; nada a reconstruir.
end

-- Nao dispara atalhos do jogo enquanto o admin digita nesta janela.
local previousIsAdminTextFocusedGlobal = TM42.isAdminTextFocused
function TM42.isAdminTextFocused()
    local window = TM42_GlobalWindow.instance
    if window then
        for _, entry in ipairs({ window.titleEntry, window.descEntry, window.targetEntry, window.daysEntry, window.coinsEntry, window.itemsEntry, window.needsEntry }) do
            if entry and entry.isFocused and entry:isFocused() then
                return true
            end
        end
    end
    return previousIsAdminTextFocusedGlobal and previousIsAdminTextFocusedGlobal() or false
end
