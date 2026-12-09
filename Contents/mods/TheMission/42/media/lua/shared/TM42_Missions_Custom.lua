TM42 = TM42 or {}

-- ============================================================================
-- The Mission 42.21 - custom mission authoring
-- ============================================================================
--
-- Use este arquivo para criar ou alterar missoes sem editar o pacote padrao.
-- TM42_Missions_Default.lua agora contem tabelas Lua legiveis, sem ofuscacao.
--
-- Este arquivo continua sendo a camada de conteudo custom que acompanha o mod.
-- O editor dentro do jogo salva apenas sobrescritas por save em ModData; ele nao
-- substitui estas definicoes globais. Remover este arquivo tambem remove as
-- missoes custom abaixo de saves novos ou sem uma sobrescrita persistente.
--
-- CAMPOS PRINCIPAIS DE MISSAO
-- id           = identificador unico. Reusar um id padrao sobrescreve a missao.
-- enabled      = true/false.
-- adminOnly    = true para testar somente com admins; false/nil publica para todos.
-- type         = kill / walk / gather / survive ou um tipo custom registrado.
-- letter       = letra curta mostrada como marcador da missao.
-- title        = chave de traducao ou texto direto.
-- description  = chave de traducao ou texto direto.
-- targetCount  = alvo numerico da missao.
-- requiredItem = item completo para missoes gather, ex: "Base.Fork".
-- sortOrder    = ordem dentro da lista.
-- prerequisiteMissionID = id da missao que precisa ter sido concluida antes.
-- repeatable   = true para repetir; false para completar uma unica vez.
-- rewards      = lista de recompensas.
--
-- RECOMPENSAS
-- Item fixo:
--     { type = "Base.Hammer", count = 1 }
--
-- Pool aleatorio ja existente:
--     { pool = "tool", count = 1 }
--
-- Pools padrao disponiveis:
-- tool, magazine, book, boot, clothing, accessory, bag
--
-- EXEMPLO DE MISSAO NOVA
-- Copie um bloco como este para dentro de TM42.CustomMissionDefs:
--[[
    {
        id = "custom_gather_10_bandages",
        enabled = true,
        type = "gather",
        letter = "M",
        title = "Estoque Medico",
        description = "Tenha 10 bandagens no inventario ou nas mochilas.",
        targetCount = 10,
        requiredItem = "Base.Bandage",
        sortOrder = 2501,
        rewards = {
            { type = "Base.AlcoholWipes", count = 2 }
        },
        repeatable = false
    },
]]
--
-- EXEMPLO DE SOBRESCRITA
-- Para alterar uma missao existente, crie uma missao com o mesmo id e informe
-- apenas os campos que deseja substituir.
--[[
    {
        id = "custom_kill_001",
        title = "Primeira Caca",
        description = "Mate 1 zumbi para receber uma recompensa inicial.",
        rewards = {
            { type = "Base.Jujubes", count = 2 }
        }
    },
]]
--
-- CUSTOM REWARD POOLS
-- Para criar pools proprios, preencha TM42.CustomRewardPools antes da lista.
--[[
TM42.CustomRewardPools.medical = {
    label = "Kit medico aleatorio",
    items = {
        "Base.Bandage",
        "Base.AlcoholWipes",
        "Base.Disinfectant"
    }
}
]]
--
-- CUSTOM MECHANICS
-- Para um tipo de missao novo, defina:
-- 1. TM42.CustomCategories[typeId]
-- 2. TM42.CustomMissionTypes[typeId]
-- 3. TM42.CustomMissionHandlers[typeId]
--
-- O handler roda em client e server, entao use somente APIs seguras nos dois
-- lados ou proteja chamadas client-only com isClient().
--[[
TM42.CustomCategories.fitness = {
    id = "fitness",
    nameKey = "Treino",
    descKey = "Missoes de esforco fisico"
}

TM42.CustomMissionTypes.fitness = {
    targetTextKey = "Treinos",
    progressTextKey = "%s / %s treinos",
    badgeColor = { r = 0.60, g = 0.35, b = 0.85, a = 1 },
    fallbackLetter = "T",
    displayDecimals = 0
}

TM42.CustomMissionHandlers.fitness = {
    updatePassiveProgress = function(player, mission, modData, slotDef)
        -- Atualize o progresso aqui se a missao depender de algo passivo.
    end,
    getProgressValue = function(player, mission, modData, slotDef)
        -- Retorne o progresso numerico atual.
        return 0
    end
}
]]

TM42.CustomCategories = TM42.CustomCategories or {}
TM42.CustomMissionTypes = TM42.CustomMissionTypes or {}
TM42.CustomMissionHandlers = TM42.CustomMissionHandlers or {}
TM42.CustomRewardPools = TM42.CustomRewardPools or {}

-- Missoes SEMANAIS (trailKind = "weekly"): as antigas missoes de temporada, agora em 3 niveis
-- (Iniciante, Intermediaria, Avancada) com os temas misturados (agricultura, exterminio,
-- exploracao, coleta, animais). Reiniciam a cada MissionResetDays (padrao 7 dias).
-- A temporada oficial e a historia "A Familia Morrison" (TM42_Missions_Morrison.lua).
-- Gerado por /home/claude/gen/weekly.py a partir das missoes antigas.
TM42.CustomMissionDefs = {
    {

        id = "tm_ag_radish",
        enabled = true,
        type = "gather",
        letter = "A",
        title = "IGUI_TM42_Custom_tm_ag_radish_Title",
        description = "IGUI_TM42_Custom_tm_ag_radish_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalIniciante",
        trailKind = "weekly",
        targetCount = 20,
        requiredItem = "Base.RedRadish",
        consumeRequiredItems = true,
        sortOrder = 3100,
        rewards = {
            { type = "Base.CannedSardines", count = 2 },
        },
        coins = 125,
        xpPerk = "Farming",
        xpAmount = 50,
        repeatable = false
    },
    {

        id = "tm_ex_first",
        enabled = true,
        type = "kill",
        letter = "E",
        title = "IGUI_TM42_Custom_tm_ex_first_Title",
        description = "IGUI_TM42_Custom_tm_ex_first_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalIniciante",
        trailKind = "weekly",
        targetCount = 1,
        sortOrder = 3105,
        rewards = {
            { type = "Base.Bandage", count = 2 },
        },
        coins = 5,
        xpPerk = "Strength",
        xpAmount = 50,
        repeatable = false
    },
    {

        id = "tm_xp_hood",
        enabled = true,
        type = "walk",
        letter = "X",
        title = "IGUI_TM42_Custom_tm_xp_hood_Title",
        description = "IGUI_TM42_Custom_tm_xp_hood_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalIniciante",
        trailKind = "weekly",
        targetCount = 100,
        sortOrder = 3110,
        rewards = {
            { type = "Base.Torch", count = 1 },
        },
        coins = 5,
        xpPerk = "Fitness",
        xpAmount = 50,
        repeatable = false
    },
    {

        id = "tm_co_tools",
        enabled = true,
        type = "gather",
        letter = "C",
        title = "IGUI_TM42_Custom_tm_co_tools_Title",
        description = "IGUI_TM42_Custom_tm_co_tools_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalIniciante",
        trailKind = "weekly",
        targetCount = 1,
        requiredItem = "Base.Screwdriver",
        consumeRequiredItems = true,
        sortOrder = 3115,
        rewards = {
            { type = "Base.NailsBox", count = 1 },
        },
        coins = 20,
        xpPerk = "Mechanics",
        xpAmount = 50,
        repeatable = false
    },
    {

        id = "tm_an_chicken",
        enabled = true,
        type = "gather",
        letter = "N",
        title = "IGUI_TM42_Custom_tm_an_chicken_Title",
        description = "IGUI_TM42_Custom_tm_an_chicken_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalIniciante",
        trailKind = "weekly",
        targetCount = 1,
        requiredItem = "Base.Egg",
        consumeRequiredItems = true,
        sortOrder = 3120,
        rewards = {
            { type = "Base.Crisps", count = 2 },
        },
        coins = 10,
        xpPerk = "Husbandry",
        xpAmount = 50,
        repeatable = false
    },
    {

        id = "tm_ag_potato",
        enabled = true,
        type = "gather",
        letter = "A",
        title = "IGUI_TM42_Custom_tm_ag_potato_Title",
        description = "IGUI_TM42_Custom_tm_ag_potato_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalIniciante",
        trailKind = "weekly",
        targetCount = 20,
        requiredItem = "Base.Potato",
        consumeRequiredItems = true,
        sortOrder = 3125,
        rewards = {
            { type = "Base.CannedBolognese", count = 2 },
        },
        coins = 300,
        xpPerk = "Farming",
        xpAmount = 50,
        repeatable = false
    },
    {

        id = "tm_ex_street",
        enabled = true,
        type = "kill",
        letter = "E",
        title = "IGUI_TM42_Custom_tm_ex_street_Title",
        description = "IGUI_TM42_Custom_tm_ex_street_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalIniciante",
        trailKind = "weekly",
        targetCount = 200,
        sortOrder = 3130,
        rewards = {
            { type = "Base.BaseballBat", count = 1 },
        },
        coins = 100,
        xpPerk = "Strength",
        xpAmount = 50,
        repeatable = false
    },
    {

        id = "tm_xp_shops",
        enabled = true,
        type = "walk",
        letter = "X",
        title = "IGUI_TM42_Custom_tm_xp_shops_Title",
        description = "IGUI_TM42_Custom_tm_xp_shops_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalIniciante",
        trailKind = "weekly",
        targetCount = 1000,
        sortOrder = 3135,
        rewards = {
            { type = "Base.Bag_Satchel", count = 1 },
        },
        coins = 20,
        xpPerk = "Fitness",
        xpAmount = 50,
        repeatable = false
    },
    {

        id = "tm_co_medic",
        enabled = true,
        type = "gather",
        letter = "C",
        title = "IGUI_TM42_Custom_tm_co_medic_Title",
        description = "IGUI_TM42_Custom_tm_co_medic_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalIniciante",
        trailKind = "weekly",
        targetCount = 5,
        requiredItem = "Base.Bandage",
        consumeRequiredItems = true,
        sortOrder = 3140,
        rewards = {
            { type = "Base.Disinfectant", count = 1 },
        },
        coins = 40,
        xpPerk = "Doctor",
        xpAmount = 50,
        repeatable = false
    },
    {

        id = "tm_an_eggs",
        enabled = true,
        type = "gather",
        letter = "N",
        title = "IGUI_TM42_Custom_tm_an_eggs_Title",
        description = "IGUI_TM42_Custom_tm_an_eggs_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalIniciante",
        trailKind = "weekly",
        targetCount = 15,
        requiredItem = "Base.Egg",
        consumeRequiredItems = true,
        sortOrder = 3145,
        rewards = {
            { type = "Base.CannedCornedBeef", count = 2 },
        },
        coins = 150,
        xpPerk = "Husbandry",
        xpAmount = 50,
        repeatable = false
    },
    {

        id = "tm_ag_carrot",
        enabled = true,
        type = "gather",
        letter = "A",
        title = "IGUI_TM42_Custom_tm_ag_carrot_Title",
        description = "IGUI_TM42_Custom_tm_ag_carrot_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalIniciante",
        trailKind = "weekly",
        targetCount = 20,
        requiredItem = "Base.Carrots",
        consumeRequiredItems = true,
        sortOrder = 3150,
        rewards = {
            { type = "Base.Crisps", count = 3 },
        },
        coins = 400,
        xpPerk = "Farming",
        xpAmount = 50,
        repeatable = false
    },
    {

        id = "tm_co_canned",
        enabled = true,
        type = "gather",
        letter = "C",
        title = "IGUI_TM42_Custom_tm_co_canned_Title",
        description = "IGUI_TM42_Custom_tm_co_canned_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalIniciante",
        trailKind = "weekly",
        targetCount = 5,
        requiredItem = "Base.CannedSardines",
        consumeRequiredItems = true,
        sortOrder = 3155,
        rewards = {
            { type = "Base.Chocolate", count = 3 },
        },
        coins = 80,
        xpPerk = "Cooking",
        xpAmount = 50,
        repeatable = false
    },
    {

        id = "tm_an_feed",
        enabled = true,
        type = "gather",
        letter = "N",
        title = "IGUI_TM42_Custom_tm_an_feed_Title",
        description = "IGUI_TM42_Custom_tm_an_feed_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalIniciante",
        trailKind = "weekly",
        targetCount = 5,
        requiredItem = "Base.Corn",
        consumeRequiredItems = true,
        sortOrder = 3160,
        rewards = {
            { type = "Base.TunaTin", count = 3 },
        },
        coins = 150,
        xpPerk = "Husbandry",
        xpAmount = 50,
        repeatable = false
    },
    {

        id = "tm_ag_lemongrass",
        enabled = true,
        type = "gather",
        letter = "A",
        title = "IGUI_TM42_Custom_tm_ag_lemongrass_Title",
        description = "IGUI_TM42_Custom_tm_ag_lemongrass_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalIntermediaria",
        trailKind = "weekly",
        targetCount = 40,
        requiredItem = "Base.LemonGrass",
        consumeRequiredItems = true,
        sortOrder = 3200,
        rewards = {
            { type = "Base.Bag_Satchel", count = 1 },
        },
        coins = 600,
        xpPerk = "Farming",
        xpAmount = 100,
        repeatable = false
    },
    {

        id = "tm_ex_police",
        enabled = true,
        type = "kill",
        letter = "E",
        title = "IGUI_TM42_Custom_tm_ex_police_Title",
        description = "IGUI_TM42_Custom_tm_ex_police_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalIntermediaria",
        trailKind = "weekly",
        targetCount = 500,
        sortOrder = 3205,
        rewards = {
            { type = "Base.Bullets9mmBox", count = 1 },
        },
        coins = 500,
        xpPerk = "Strength",
        xpAmount = 100,
        repeatable = false
    },
    {

        id = "tm_xp_bunker",
        enabled = true,
        type = "walk",
        letter = "X",
        title = "IGUI_TM42_Custom_tm_xp_bunker_Title",
        description = "IGUI_TM42_Custom_tm_xp_bunker_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalIntermediaria",
        trailKind = "weekly",
        targetCount = 2500,
        sortOrder = 3210,
        rewards = {
            { type = "Base.Shoes_HikingBoots", count = 1 },
        },
        coins = 150,
        xpPerk = "Fitness",
        xpAmount = 100,
        repeatable = false
    },
    {

        id = "tm_co_guns",
        enabled = true,
        type = "gather",
        letter = "C",
        title = "IGUI_TM42_Custom_tm_co_guns_Title",
        description = "IGUI_TM42_Custom_tm_co_guns_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalIntermediaria",
        trailKind = "weekly",
        targetCount = 1,
        requiredItem = "Base.Pistol",
        consumeRequiredItems = true,
        sortOrder = 3215,
        rewards = {
            { type = "Base.Bullets9mmBox", count = 2 },
        },
        coins = 200,
        xpPerk = "Aiming",
        xpAmount = 100,
        repeatable = false
    },
    {

        id = "tm_an_fish",
        enabled = true,
        type = "gather",
        letter = "N",
        title = "IGUI_TM42_Custom_tm_an_fish_Title",
        description = "IGUI_TM42_Custom_tm_an_fish_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalIntermediaria",
        trailKind = "weekly",
        targetCount = 8,
        requiredItem = "Base.Bluegill",
        consumeRequiredItems = true,
        sortOrder = 3220,
        rewards = {
            { type = "Base.WaterBottle", count = 2 },
        },
        coins = 400,
        xpPerk = "Fishing",
        xpAmount = 100,
        repeatable = false
    },
    {

        id = "tm_ag_compost",
        enabled = true,
        type = "gather",
        letter = "A",
        title = "IGUI_TM42_Custom_tm_ag_compost_Title",
        description = "IGUI_TM42_Custom_tm_ag_compost_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalIntermediaria",
        trailKind = "weekly",
        targetCount = 8,
        requiredItem = "Base.CompostBag",
        consumeRequiredItems = true,
        sortOrder = 3225,
        rewards = {
            { type = "Base.Woodglue", count = 2 },
            { type = "Base.NailsBox", count = 1 },
        },
        coins = 400,
        xpPerk = "Farming",
        xpAmount = 100,
        repeatable = false
    },
    {

        id = "tm_ex_horde_m",
        enabled = true,
        type = "kill",
        letter = "E",
        title = "IGUI_TM42_Custom_tm_ex_horde_m_Title",
        description = "IGUI_TM42_Custom_tm_ex_horde_m_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalIntermediaria",
        trailKind = "weekly",
        targetCount = 1000,
        sortOrder = 3230,
        rewards = {
            { type = "Base.Machete", count = 1 },
        },
        coins = 1000,
        xpPerk = "Strength",
        xpAmount = 150,
        repeatable = false
    },
    {

        id = "tm_xp_hospital",
        enabled = true,
        type = "walk",
        letter = "X",
        title = "IGUI_TM42_Custom_tm_xp_hospital_Title",
        description = "IGUI_TM42_Custom_tm_xp_hospital_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalIntermediaria",
        trailKind = "weekly",
        targetCount = 5000,
        sortOrder = 3235,
        rewards = {
            { type = "Base.FirstAidKit", count = 1 },
            { type = "Base.Disinfectant", count = 1 },
        },
        coins = 250,
        xpPerk = "Fitness",
        xpAmount = 100,
        repeatable = false
    },
    {

        id = "tm_co_parts",
        enabled = true,
        type = "gather",
        letter = "C",
        title = "IGUI_TM42_Custom_tm_co_parts_Title",
        description = "IGUI_TM42_Custom_tm_co_parts_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalIntermediaria",
        trailKind = "weekly",
        targetCount = 4,
        requiredItem = "Base.EngineParts",
        consumeRequiredItems = true,
        sortOrder = 3240,
        rewards = {
            { type = "Base.Wrench", count = 1 },
            { type = "Base.Crowbar", count = 1 },
        },
        coins = 200,
        xpPerk = "Mechanics",
        xpAmount = 100,
        repeatable = false
    },
    {

        id = "tm_an_pork",
        enabled = true,
        type = "gather",
        letter = "N",
        title = "IGUI_TM42_Custom_tm_an_pork_Title",
        description = "IGUI_TM42_Custom_tm_an_pork_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalIntermediaria",
        trailKind = "weekly",
        targetCount = 5,
        requiredItem = "Base.Pork",
        consumeRequiredItems = true,
        sortOrder = 3245,
        rewards = {
            { type = "Base.Saw", count = 1 },
        },
        coins = 1200,
        xpPerk = "Butchering",
        xpAmount = 175,
        repeatable = false
    },
    {

        id = "tm_co_generator",
        enabled = true,
        type = "gather",
        letter = "C",
        title = "IGUI_TM42_Custom_tm_co_generator_Title",
        description = "IGUI_TM42_Custom_tm_co_generator_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalIntermediaria",
        trailKind = "weekly",
        targetCount = 1,
        requiredItem = "Base.Generator",
        consumeRequiredItems = true,
        sortOrder = 3250,
        rewards = {
            { type = "Base.Bag_ToolBag", count = 1 },
            { type = "Base.PipeWrench", count = 1 },
        },
        coins = 1500,
        xpPerk = "Electricity",
        xpAmount = 225,
        repeatable = false
    },
    {

        id = "tm_an_hunt",
        enabled = true,
        type = "gather",
        letter = "N",
        title = "IGUI_TM42_Custom_tm_an_hunt_Title",
        description = "IGUI_TM42_Custom_tm_an_hunt_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalIntermediaria",
        trailKind = "weekly",
        targetCount = 3,
        requiredItem = "Base.DeadRabbit",
        consumeRequiredItems = true,
        sortOrder = 3255,
        rewards = {
            { type = "Base.KitchenKnife", count = 1 },
            { type = "Base.HandAxe", count = 1 },
        },
        coins = 300,
        xpPerk = "Trapping",
        xpAmount = 100,
        repeatable = false
    },
    {

        id = "tm_ag_tobacco",
        enabled = true,
        type = "gather",
        letter = "A",
        title = "IGUI_TM42_Custom_tm_ag_tobacco_Title",
        description = "IGUI_TM42_Custom_tm_ag_tobacco_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalAvancada",
        trailKind = "weekly",
        targetCount = 30,
        requiredItem = "Base.Tobacco",
        consumeRequiredItems = true,
        sortOrder = 3300,
        rewards = {
            { type = "Base.Bag_NormalHikingBag", count = 1 },
        },
        coins = 1000,
        xpPerk = "Farming",
        xpAmount = 250,
        repeatable = false
    },
    {

        id = "tm_ex_horde_l",
        enabled = true,
        type = "kill",
        letter = "E",
        title = "IGUI_TM42_Custom_tm_ex_horde_l_Title",
        description = "IGUI_TM42_Custom_tm_ex_horde_l_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalAvancada",
        trailKind = "weekly",
        targetCount = 2000,
        sortOrder = 3305,
        rewards = {
            { type = "Base.ShotgunShellsBox", count = 2 },
        },
        coins = 4000,
        xpPerk = "Strength",
        xpAmount = 600,
        repeatable = false
    },
    {

        id = "tm_xp_secret",
        enabled = true,
        type = "walk",
        letter = "X",
        title = "IGUI_TM42_Custom_tm_xp_secret_Title",
        description = "IGUI_TM42_Custom_tm_xp_secret_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalAvancada",
        trailKind = "weekly",
        targetCount = 12000,
        sortOrder = 3310,
        rewards = {
            { type = "Base.Bag_NormalHikingBag", count = 1 },
        },
        coins = 600,
        xpPerk = "Fitness",
        xpAmount = 250,
        repeatable = false
    },
    {

        id = "tm_co_military",
        enabled = true,
        type = "gather",
        letter = "C",
        title = "IGUI_TM42_Custom_tm_co_military_Title",
        description = "IGUI_TM42_Custom_tm_co_military_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalAvancada",
        trailKind = "weekly",
        targetCount = 3,
        requiredItem = "Base.Hat_Army",
        consumeRequiredItems = true,
        sortOrder = 3315,
        rewards = {
            { type = "Base.Vest_Trucker", count = 1 },
        },
        coins = 1600,
        xpPerk = "Reloading",
        xpAmount = 250,
        repeatable = false
    },
    {

        id = "tm_an_butter",
        enabled = true,
        type = "gather",
        letter = "N",
        title = "IGUI_TM42_Custom_tm_an_butter_Title",
        description = "IGUI_TM42_Custom_tm_an_butter_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalAvancada",
        trailKind = "weekly",
        targetCount = 5,
        requiredItem = "Base.Butter",
        consumeRequiredItems = true,
        sortOrder = 3320,
        rewards = {
            { type = "Base.BookCooking2", count = 1 },
        },
        coins = 5000,
        xpPerk = "Cooking",
        xpAmount = 750,
        repeatable = false
    },
    {

        id = "tm_ex_base",
        enabled = true,
        type = "kill",
        letter = "E",
        title = "IGUI_TM42_Custom_tm_ex_base_Title",
        description = "IGUI_TM42_Custom_tm_ex_base_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalAvancada",
        trailKind = "weekly",
        targetCount = 5000,
        sortOrder = 3325,
        rewards = {
            { type = "Base.Shoes_ArmyBoots", count = 1 },
            { type = "Base.Bag_DuffelBag", count = 1 },
        },
        coins = 10000,
        xpPerk = "Strength",
        xpAmount = 1200,
        repeatable = false
    },
    {

        id = "tm_xp_base",
        enabled = true,
        type = "walk",
        letter = "X",
        title = "IGUI_TM42_Custom_tm_xp_base_Title",
        description = "IGUI_TM42_Custom_tm_xp_base_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalAvancada",
        trailKind = "weekly",
        targetCount = 20000,
        sortOrder = 3330,
        rewards = {
            { type = "Base.Bag_DuffelBag", count = 1 },
            { type = "Base.Necklace_DogTag", count = 1 },
        },
        coins = 1000,
        xpPerk = "Fitness",
        xpAmount = 250,
        repeatable = false
    },
    {

        id = "tm_co_radios",
        enabled = true,
        type = "gather",
        letter = "C",
        title = "IGUI_TM42_Custom_tm_co_radios_Title",
        description = "IGUI_TM42_Custom_tm_co_radios_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalAvancada",
        trailKind = "weekly",
        targetCount = 5,
        requiredItem = "Base.WalkieTalkie5",
        consumeRequiredItems = true,
        sortOrder = 3335,
        rewards = {
            { type = "Base.RespiratorFilters", count = 2 },
        },
        coins = 850,
        xpPerk = "Electricity",
        xpAmount = 250,
        repeatable = false
    },
    {

        id = "tm_an_milk",
        enabled = true,
        type = "gather",
        letter = "N",
        title = "IGUI_TM42_Custom_tm_an_milk_Title",
        description = "IGUI_TM42_Custom_tm_an_milk_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalAvancada",
        trailKind = "weekly",
        targetCount = 5,
        requiredItem = "Base.MilkBottle",
        consumeRequiredItems = true,
        sortOrder = 3340,
        rewards = {
            { type = "Base.FirstAidKit", count = 1 },
        },
        coins = 1000,
        xpPerk = "Husbandry",
        xpAmount = 250,
        repeatable = false
    },
    {

        id = "tm_co_books",
        enabled = true,
        type = "gather",
        letter = "C",
        title = "IGUI_TM42_Custom_tm_co_books_Title",
        description = "IGUI_TM42_Custom_tm_co_books_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalAvancada",
        trailKind = "weekly",
        targetCount = 1,
        requiredItem = "Base.ElectronicsMag4",
        consumeRequiredItems = true,
        sortOrder = 3345,
        rewards = {
            { type = "Base.BookElectrician2", count = 1 },
        },
        coins = 10000,
        xpPerk = "Electricity",
        xpAmount = 1200,
        repeatable = false
    },
    {

        id = "tm_an_venison",
        enabled = true,
        type = "gather",
        letter = "N",
        title = "IGUI_TM42_Custom_tm_an_venison_Title",
        description = "IGUI_TM42_Custom_tm_an_venison_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalAvancada",
        trailKind = "weekly",
        targetCount = 3,
        requiredItem = "Base.Venison",
        consumeRequiredItems = true,
        sortOrder = 3350,
        rewards = {
            { type = "Base.Axe", count = 1 },
        },
        coins = 600,
        xpPerk = "Trapping",
        xpAmount = 250,
        repeatable = false
    },
    {
        id = "tm_xp_airport",
        enabled = true,
        type = "reach",
        letter = "X",
        title = "IGUI_TM42_Custom_tm_xp_airport_Title",
        description = "IGUI_TM42_Custom_tm_xp_airport_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalAvancada",
        trailKind = "weekly",
        targetX = 15446,
        targetY = 3039,
        targetZ = 0,
        targetRadius = 50,
        targetCount = 1,
        sortOrder = 3395,
        rewards = {
            { type = "Base.Bag_ALICEpack_Army", count = 1 },
            { type = "Base.Hat_Army", count = 1 },
            { type = "Base.Shirt_CamoGreen", count = 1 },
            { type = "Base.Jacket_ArmyCamoGreen", count = 1 },
            { type = "Base.Trousers_CamoGreen", count = 1 },
            { type = "Base.Shoes_ArmyBoots", count = 1 },
            { type = "Base.Vest_BulletArmy", count = 1 },
            { type = "Base.AssaultRifle", count = 1 },
            { type = "Base.556Clip", count = 3 },
            { type = "Base.556Box", count = 3 },
            { type = "Base.Bandage", count = 5 },
            { type = "Base.WaterBottle", count = 2 },
        },
        coins = 1000,
        xpPerk = "Fitness",
        xpAmount = 250,
        rewardMode = "all",
        repeatable = false
    },
    {
        id = "tm_xp_trainyard",
        enabled = true,
        type = "reach",
        letter = "X",
        title = "IGUI_TM42_Custom_tm_xp_trainyard_Title",
        description = "IGUI_TM42_Custom_tm_xp_trainyard_Desc",
        sequenceID = "IGUI_TM42_Seq_SemanalAvancada",
        trailKind = "weekly",
        targetX = 11636,
        targetY = 9922,
        targetZ = 0,
        targetRadius = 50,
        targetCount = 1,
        sortOrder = 3390,
        rewards = {
            { type = "Base.Bag_ALICEpack_DesertCamo", count = 1 },
            { type = "Base.Hat_ArmyDesert", count = 1 },
            { type = "Base.Shirt_CamoDesert", count = 1 },
            { type = "Base.Jacket_ArmyCamoDesert", count = 1 },
            { type = "Base.Trousers_CamoDesert", count = 1 },
            { type = "Base.Shoes_ArmyBootsDesert", count = 1 },
            { type = "Base.Vest_BulletDesert", count = 1 },
            { type = "Base.AssaultRifle2", count = 1 },
            { type = "Base.M14Clip", count = 3 },
            { type = "Base.308Box", count = 3 },
            { type = "Base.Bandage", count = 5 },
            { type = "Base.WaterBottle", count = 2 },
        },
        coins = 1000,
        xpPerk = "Fitness",
        xpAmount = 250,
        rewardMode = "all",
        repeatable = false
    }
}
