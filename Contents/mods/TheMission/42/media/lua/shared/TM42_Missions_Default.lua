-- TheMission - readable built-in missions for Build 42.21.
-- IDs, sandbox options, translation keys, objectives and rewards match the legacy pack.
TM42 = TM42 or {}

TM42.DefaultMissionDefs = {
    {
        id = "kill_01",
        enabled = false,
        sandboxOption = "EnableMissionKill01",
        type = "kill",
        letter = "A",
        sortOrder = 10,
        targetCount = 100,
        title = "IGUI_TM42_Kill01_Title",
        description = "IGUI_TM42_Kill01_Desc",
        repeatable = false,
        rewards = {
            { type = "Base.BaseballBat", count = 1 },
        }
    },
    {
        id = "kill_02",
        enabled = false,
        type = "kill",
        prerequisiteMissionID = "kill_01",
        letter = "E",
        sortOrder = 20,
        targetCount = 200,
        title = "IGUI_TM42_Kill02_Title",
        description = "IGUI_TM42_Kill02_Desc",
        repeatable = false,
        rewards = {
            { type = "Base.KitchenKnife", count = 1 },
            { type = "Base.Bandage", count = 2 },
        }
    },
    {
        id = "kill_03",
        enabled = false,
        type = "kill",
        prerequisiteMissionID = "kill_02",
        letter = "F",
        sortOrder = 30,
        targetCount = 400,
        title = "IGUI_TM42_Kill03_Title",
        description = "IGUI_TM42_Kill03_Desc",
        repeatable = false,
        rewards = {
            { type = "Base.Crowbar", count = 1 },
        }
    },
    {
        id = "kill_04",
        enabled = false,
        type = "kill",
        prerequisiteMissionID = "kill_03",
        letter = "G",
        sortOrder = 40,
        targetCount = 800,
        title = "IGUI_TM42_Kill04_Title",
        description = "IGUI_TM42_Kill04_Desc",
        repeatable = false,
        rewards = {
            { type = "Base.Bullets9mmBox", count = 1 },
        }
    },
    {
        id = "kill_05",
        enabled = false,
        type = "kill",
        prerequisiteMissionID = "kill_04",
        letter = "H",
        sortOrder = 50,
        targetCount = 1200,
        title = "IGUI_TM42_Kill05_Title",
        description = "IGUI_TM42_Kill05_Desc",
        repeatable = false,
        rewards = {
            { type = "Base.Machete", count = 1 },
        }
    },
    {
        id = "walk_01",
        enabled = false,
        sandboxOption = "EnableMissionWalk01",
        type = "walk",
        letter = "B",
        sortOrder = 20,
        targetCount = 1000,
        title = "IGUI_TM42_Walk01_Title",
        description = "IGUI_TM42_Walk01_Desc",
        repeatable = false,
        rewards = {
            { type = "Base.Chocolate", count = 1 },
            { type = "Base.WaterBottle", count = 1 },
        }
    },
    {
        id = "walk_02",
        enabled = false,
        type = "walk",
        prerequisiteMissionID = "walk_01",
        letter = "I",
        sortOrder = 40,
        targetCount = 2000,
        title = "IGUI_TM42_Walk02_Title",
        description = "IGUI_TM42_Walk02_Desc",
        repeatable = false,
        rewards = {
            { type = "Base.CannedSardines", count = 1 },
            { type = "Base.WaterBottle", count = 1 },
        }
    },
    {
        id = "walk_03",
        enabled = false,
        type = "walk",
        prerequisiteMissionID = "walk_02",
        letter = "J",
        sortOrder = 60,
        targetCount = 4000,
        title = "IGUI_TM42_Walk03_Title",
        description = "IGUI_TM42_Walk03_Desc",
        repeatable = false,
        rewards = {
            { type = "Base.Torch", count = 1 },
            { type = "Base.Crisps", count = 1 },
        }
    },
    {
        id = "walk_04",
        enabled = false,
        type = "walk",
        prerequisiteMissionID = "walk_03",
        letter = "K",
        sortOrder = 80,
        targetCount = 8000,
        title = "IGUI_TM42_Walk04_Title",
        description = "IGUI_TM42_Walk04_Desc",
        repeatable = false,
        rewards = {
            { type = "Base.Hammer", count = 1 },
            { type = "Base.Bandage", count = 4 },
        }
    },
    {
        id = "walk_05",
        enabled = false,
        type = "walk",
        prerequisiteMissionID = "walk_04",
        letter = "L",
        sortOrder = 100,
        targetCount = 12000,
        title = "IGUI_TM42_Walk05_Title",
        description = "IGUI_TM42_Walk05_Desc",
        repeatable = false,
        rewards = {
            { type = "Base.Saw", count = 1 },
            { type = "Base.CannedBolognese", count = 1 },
        }
    },
    {
        id = "gather_01",
        enabled = false,
        sandboxOption = "EnableMissionGather01",
        type = "gather",
        letter = "C",
        sortOrder = 30,
        targetCount = 10,
        requiredItem = "Base.Plank",
        title = "IGUI_TM42_Gather01_Title",
        description = "IGUI_TM42_Gather01_Desc",
        repeatable = false,
        rewards = {
            { type = "Base.Axe", count = 1 },
        }
    },
    {
        id = "gather_02",
        enabled = false,
        type = "gather",
        prerequisiteMissionID = "gather_01",
        letter = "M",
        sortOrder = 50,
        targetCount = 2,
        requiredItem = "Base.NailsBox",
        title = "IGUI_TM42_Gather02_Title",
        description = "IGUI_TM42_Gather02_Desc",
        repeatable = false,
        rewards = {
            { type = "Base.Hammer", count = 1 },
        }
    },
    {
        id = "gather_03",
        enabled = false,
        type = "gather",
        prerequisiteMissionID = "gather_02",
        letter = "N",
        sortOrder = 70,
        targetCount = 4,
        requiredItem = "Base.SheetRope",
        title = "IGUI_TM42_Gather03_Title",
        description = "IGUI_TM42_Gather03_Desc",
        repeatable = false,
        rewards = {
            { type = "Base.Saw", count = 1 },
        }
    },
    {
        id = "gather_04",
        enabled = false,
        type = "gather",
        prerequisiteMissionID = "gather_03",
        letter = "O",
        sortOrder = 90,
        targetCount = 3,
        requiredItem = "Base.Log",
        title = "IGUI_TM42_Gather04_Title",
        description = "IGUI_TM42_Gather04_Desc",
        repeatable = false,
        rewards = {
            { type = "Base.Woodglue", count = 2 },
            { type = "Base.NailsBox", count = 1 },
        }
    },
    {
        id = "gather_05",
        enabled = false,
        type = "gather",
        prerequisiteMissionID = "gather_04",
        letter = "P",
        sortOrder = 110,
        targetCount = 8,
        requiredItem = "Base.RippedSheets",
        title = "IGUI_TM42_Gather05_Title",
        description = "IGUI_TM42_Gather05_Desc",
        repeatable = false,
        rewards = {
            { type = "Base.Disinfectant", count = 1 },
            { type = "Base.Bandage", count = 6 },
        }
    },
    {
        id = "survive_01",
        enabled = false,
        sandboxOption = "EnableMissionSurvive01",
        type = "survive",
        letter = "D",
        sortOrder = 40,
        targetCount = 2,
        title = "IGUI_TM42_Survive01_Title",
        description = "IGUI_TM42_Survive01_Desc",
        repeatable = false,
        rewards = {
            { type = "Base.FirstAidKit", count = 1 },
        }
    },
    {
        id = "survive_02",
        enabled = false,
        type = "survive",
        prerequisiteMissionID = "survive_01",
        letter = "Q",
        sortOrder = 60,
        targetCount = 4,
        title = "IGUI_TM42_Survive02_Title",
        description = "IGUI_TM42_Survive02_Desc",
        repeatable = false,
        rewards = {
            { type = "Base.CannedCornedBeef", count = 1 },
            { type = "Base.WaterBottle", count = 1 },
        }
    },
    {
        id = "survive_03",
        enabled = false,
        type = "survive",
        prerequisiteMissionID = "survive_02",
        letter = "R",
        sortOrder = 80,
        targetCount = 7,
        title = "IGUI_TM42_Survive03_Title",
        description = "IGUI_TM42_Survive03_Desc",
        repeatable = false,
        rewards = {
            { type = "Base.TunaTin", count = 2 },
            { type = "Base.Bandage", count = 4 },
        }
    },
    {
        id = "survive_04",
        enabled = false,
        type = "survive",
        prerequisiteMissionID = "survive_03",
        letter = "S",
        sortOrder = 100,
        targetCount = 10,
        title = "IGUI_TM42_Survive04_Title",
        description = "IGUI_TM42_Survive04_Desc",
        repeatable = false,
        rewards = {
            { type = "Base.Disinfectant", count = 1 },
            { type = "Base.Chocolate", count = 2 },
        }
    },
    {
        id = "survive_05",
        enabled = false,
        type = "survive",
        prerequisiteMissionID = "survive_04",
        letter = "T",
        sortOrder = 120,
        targetCount = 14,
        title = "IGUI_TM42_Survive05_Title",
        description = "IGUI_TM42_Survive05_Desc",
        repeatable = false,
        rewards = {
            { type = "Base.ShotgunShellsBox", count = 1 },
            { type = "Base.FirstAidKit", count = 1 },
        }
    },
}

-- Compatibility metadata for integrations which read the old pack status.
TM42.DefaultMissionPackVerified = true
TM42.DefaultMissionPackMeta = {
    author = "Malaio / The Mission 42",
    protection = "none"
}
