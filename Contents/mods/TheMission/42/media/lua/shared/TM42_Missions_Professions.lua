TM42 = TM42 or {}

-- ============================================================================
-- The Mission - trilhas de profissao de teste: Agricultor e Culinaria
-- ============================================================================
-- Mesmo molde da trilha Mecanico (TM42_Missions_Mechanic): 4 passos no nivel 1,
-- cada passo libera quando o anterior termina, pagam XP da habilidade e o ultimo
-- passo traz o premio final. Arquivo separado para nao mexer em missoes existentes
-- (mudar missoes ja criadas poderia resetar a progressao dos jogadores).
-- Valores de XP/moedas sao de teste; ajustar depois de validar no jogo.
-- Textos em Translate/<LANG>/IG_UI.json (IGUI_TM42_Custom_tm_agr_* / tm_coz_*).

require "TM42_Missions_Custom"

TM42.CustomMissionDefs = TM42.CustomMissionDefs or {}

local PROFESSION_MISSIONS = {
    {
        id = "tm_agr_shovel",
        enabled = true,
        type = "gather",
        letter = "A",
        title = "IGUI_TM42_Custom_tm_agr_shovel_Title",
        description = "IGUI_TM42_Custom_tm_agr_shovel_Desc",
        sequenceID = "IGUI_TM42_Seq_Agricultor",
        sequenceTier = 1,
        sequenceStep = 1,
        targetCount = 1,
        requiredItem = "Base.HandShovel",
        consumeRequiredItems = true,
        sortOrder = 1610,
        rewards = {
            { type = "Base.HandFork", count = 1 },
        },
        coins = 50,
        xpPerk = "Farming",
        xpAmount = 300,
        rewardMode = "all",
        repeatable = false
    },
    {
        id = "tm_agr_tomato",
        enabled = true,
        type = "gather",
        letter = "A",
        title = "IGUI_TM42_Custom_tm_agr_tomato_Title",
        description = "IGUI_TM42_Custom_tm_agr_tomato_Desc",
        sequenceID = "IGUI_TM42_Seq_Agricultor",
        sequenceTier = 1,
        sequenceStep = 2,
        targetCount = 5,
        requiredItem = "Base.Tomato",
        consumeRequiredItems = true,
        sortOrder = 1620,
        rewards = {
            { type = "Base.BucketEmpty", count = 1 },
        },
        coins = 100,
        xpPerk = "Farming",
        xpAmount = 700,
        rewardMode = "all",
        repeatable = false
    },
    {
        id = "tm_agr_survive",
        enabled = true,
        type = "survive",
        letter = "A",
        title = "IGUI_TM42_Custom_tm_agr_survive_Title",
        description = "IGUI_TM42_Custom_tm_agr_survive_Desc",
        sequenceID = "IGUI_TM42_Seq_Agricultor",
        sequenceTier = 1,
        sequenceStep = 3,
        targetCount = 3,
        sortOrder = 1630,
        rewards = {
            { type = "Base.Shovel", count = 1 },
        },
        coins = 250,
        xpPerk = "Farming",
        xpAmount = 1300,
        rewardMode = "all",
        repeatable = false
    },
    {
        id = "tm_agr_harvest",
        enabled = true,
        type = "gather",
        letter = "A",
        title = "IGUI_TM42_Custom_tm_agr_harvest_Title",
        description = "IGUI_TM42_Custom_tm_agr_harvest_Desc",
        sequenceID = "IGUI_TM42_Seq_Agricultor",
        sequenceTier = 1,
        sequenceStep = 4,
        targetCount = 10,
        requiredItem = "Base.Corn",
        consumeRequiredItems = true,
        sortOrder = 1640,
        rewards = {
            { type = "Base.HandShovel", count = 1 },
        },
        coins = 1500,
        xpPerk = "Farming",
        xpAmount = 2000,
        rewardMode = "all",
        repeatable = false
    },
    {
        id = "tm_coz_pan",
        enabled = true,
        type = "gather",
        letter = "C",
        title = "IGUI_TM42_Custom_tm_coz_pan_Title",
        description = "IGUI_TM42_Custom_tm_coz_pan_Desc",
        sequenceID = "IGUI_TM42_Seq_Culinaria",
        sequenceTier = 1,
        sequenceStep = 1,
        targetCount = 1,
        requiredItem = "Base.Pan",
        consumeRequiredItems = true,
        sortOrder = 1710,
        rewards = {
            { type = "Base.Spatula", count = 1 },
        },
        coins = 50,
        xpPerk = "Cooking",
        xpAmount = 300,
        rewardMode = "all",
        repeatable = false
    },
    {
        id = "tm_coz_eggs",
        enabled = true,
        type = "gather",
        letter = "C",
        title = "IGUI_TM42_Custom_tm_coz_eggs_Title",
        description = "IGUI_TM42_Custom_tm_coz_eggs_Desc",
        sequenceID = "IGUI_TM42_Seq_Culinaria",
        sequenceTier = 1,
        sequenceStep = 2,
        targetCount = 6,
        requiredItem = "Base.Egg",
        consumeRequiredItems = true,
        sortOrder = 1720,
        rewards = {
            { type = "Base.RollingPin", count = 1 },
        },
        coins = 100,
        xpPerk = "Cooking",
        xpAmount = 700,
        rewardMode = "all",
        repeatable = false
    },
    {
        id = "tm_coz_steak",
        enabled = true,
        type = "gather",
        letter = "C",
        title = "IGUI_TM42_Custom_tm_coz_steak_Title",
        description = "IGUI_TM42_Custom_tm_coz_steak_Desc",
        sequenceID = "IGUI_TM42_Seq_Culinaria",
        sequenceTier = 1,
        sequenceStep = 3,
        targetCount = 3,
        requiredItem = "Base.Steak",
        consumeRequiredItems = true,
        sortOrder = 1730,
        rewards = {
            { type = "Base.KitchenKnife", count = 1 },
        },
        coins = 250,
        xpPerk = "Cooking",
        xpAmount = 1300,
        rewardMode = "all",
        repeatable = false
    },
    {
        id = "tm_coz_guard",
        enabled = true,
        type = "kill",
        letter = "C",
        title = "IGUI_TM42_Custom_tm_coz_guard_Title",
        description = "IGUI_TM42_Custom_tm_coz_guard_Desc",
        sequenceID = "IGUI_TM42_Seq_Culinaria",
        sequenceTier = 1,
        sequenceStep = 4,
        targetCount = 20,
        sortOrder = 1740,
        rewards = {
            { type = "Base.Saucepan", count = 1 },
        },
        coins = 1500,
        xpPerk = "Cooking",
        xpAmount = 2000,
        rewardMode = "all",
        repeatable = false
    },
}

for _, mission in ipairs(PROFESSION_MISSIONS) do
    TM42.CustomMissionDefs[#TM42.CustomMissionDefs + 1] = mission
end
