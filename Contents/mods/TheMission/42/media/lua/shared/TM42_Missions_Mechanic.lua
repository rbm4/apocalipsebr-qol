TM42 = TM42 or {}

-- ============================================================================
-- The Mission - trilha "Mecanico" (piloto de 4 missoes)
-- ============================================================================
-- Trilha tematica que mistura tipos de missao e paga XP de Mecanica.
-- Fica em arquivo separado: TM42_Missions_Custom.lua e gerado por script e nao
-- deve ser alterado (mudar missoes existentes poderia resetar progressao).
-- Ordem: nivel 1, passos 1 a 4 (cada passo libera quando o anterior termina).
-- Textos em Translate/<LANG>/IG_UI.json (IGUI_TM42_Custom_tm_mec_*).
-- Valores de XP/moedas sao de teste; ajustar depois de validar no jogo.

require "TM42_Missions_Custom"

TM42.CustomMissionDefs = TM42.CustomMissionDefs or {}

local MECHANIC_MISSIONS = {
    {
        id = "tm_mec_tools",
        enabled = true,
        type = "gather",
        letter = "M",
        title = "IGUI_TM42_Custom_tm_mec_tools_Title",
        description = "IGUI_TM42_Custom_tm_mec_tools_Desc",
        sequenceID = "IGUI_TM42_Seq_Mecanico",
        sequenceTier = 1,
        sequenceStep = 1,
        targetCount = 1,
        requiredItem = "Base.Screwdriver",
        consumeRequiredItems = true,
        sortOrder = 1510,
        rewards = {
            { type = "Base.Wrench", count = 1 },
        },
        coins = 50,
        xpPerk = "Mechanics",
        xpAmount = 300,
        rewardMode = "all",
        repeatable = false
    },
    {
        id = "tm_mec_garage",
        enabled = true,
        type = "kill",
        letter = "M",
        title = "IGUI_TM42_Custom_tm_mec_garage_Title",
        description = "IGUI_TM42_Custom_tm_mec_garage_Desc",
        sequenceID = "IGUI_TM42_Seq_Mecanico",
        sequenceTier = 1,
        sequenceStep = 2,
        targetCount = 30,
        sortOrder = 1520,
        rewards = {
            { type = "Base.Crowbar", count = 1 },
        },
        coins = 100,
        xpPerk = "Mechanics",
        xpAmount = 700,
        rewardMode = "all",
        repeatable = false
    },
    {
        id = "tm_mec_engine",
        enabled = true,
        type = "gather",
        letter = "M",
        title = "IGUI_TM42_Custom_tm_mec_engine_Title",
        description = "IGUI_TM42_Custom_tm_mec_engine_Desc",
        sequenceID = "IGUI_TM42_Seq_Mecanico",
        sequenceTier = 1,
        sequenceStep = 3,
        targetCount = 3,
        requiredItem = "Base.EngineParts",
        consumeRequiredItems = true,
        sortOrder = 1530,
        rewards = {
            { type = "Base.PipeWrench", count = 1 },
        },
        coins = 250,
        xpPerk = "Mechanics",
        xpAmount = 1300,
        rewardMode = "all",
        repeatable = false
    },
    {
        id = "tm_mec_drive",
        enabled = true,
        type = "walk",
        letter = "M",
        title = "IGUI_TM42_Custom_tm_mec_drive_Title",
        description = "IGUI_TM42_Custom_tm_mec_drive_Desc",
        sequenceID = "IGUI_TM42_Seq_Mecanico",
        sequenceTier = 1,
        sequenceStep = 4,
        targetCount = 2000,
        sortOrder = 1540,
        rewards = {
            { type = "Base.Bag_ToolBag", count = 1 },
        },
        coins = 1500,
        xpPerk = "Mechanics",
        xpAmount = 2000,
        rewardMode = "all",
        repeatable = false
    },
}

for _, mission in ipairs(MECHANIC_MISSIONS) do
    TM42.CustomMissionDefs[#TM42.CustomMissionDefs + 1] = mission
end
