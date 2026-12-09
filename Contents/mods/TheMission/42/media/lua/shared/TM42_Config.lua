---@meta
-- TheMission - nucleo compartilhado de configuracao, registro, estado e regras das missoes.
-- Este arquivo roda no cliente e no servidor, entao evita depender de UI ou APIs exclusivas de um lado.
TM42 = TM42 or {}
require "TM42_Ambush"

TM42.Module = "TM42"
TM42.ShopEnabled = false
TM42.GlobalHistoryKey = "TM42_MissionHistory"
TM42.MissionCatalogKey = "TM42_AdminMissionCatalog"
TM42.KeybindName = "TM42_OpenMissionPanel"
TM42.KeybindSection = "[The Mission]"
TM42.MaxMissionSlots = 11
TM42.CustomHudIconTexturePath = "media/ui/tm42_mission_icon.png"
TM42.DefaultHudIconTextures = {
    "Item_Notebook",
    "Item_Book"
}

TM42.Keys = {
    activeMissionID = "TM42_ActiveMissionID",
    surviveMissionID = "TM42_SurviveMissionID",
    completedMissions = "TM42_CompletedMissions",
    completedResetAt = "TM42_CompletedResetAt",
    refillCooldowns = "TM42_RefillCooldowns",
    pendingRewardClaims = "TM42_PendingRewardClaims",
    discoveries = "TM42_Discoveries",
    rewardClaims = "TM42_RewardClaims",
    wallet = "TM42_Wallet",
    persistenceRevision = "TM42_PersistenceRevision",
    persistenceSavedAt = "TM42_PersistenceSavedAt",
    progress = "TM42_Progress",
    secondaryProgress = "TM42_SecondaryProgress",
    startKills = "TM42_StartKills",
    secondaryStartKills = "TM42_SecondaryStartKills",
    primaryStartHours = "TM42_PrimaryStartHours",
    startHours = "TM42_StartHours",
    primaryAcceptedAt = "TM42_PrimaryAcceptedAt",
    surviveAcceptedAt = "TM42_SurviveAcceptedAt",
    lastX = "TM42_LastX",
    lastY = "TM42_LastY",
    secondaryLastX = "TM42_SecondaryLastX",
    secondaryLastY = "TM42_SecondaryLastY"
}

TM42.MissionSlotDefs = {
    {
        missionID = "activeMissionID",
        progress = "progress",
        startKills = "startKills",
        startHours = "primaryStartHours",
        acceptedAt = "primaryAcceptedAt",
        lastX = "lastX",
        lastY = "lastY"
    },
    {
        missionID = "surviveMissionID",
        progress = "secondaryProgress",
        startKills = "secondaryStartKills",
        startHours = "startHours",
        acceptedAt = "surviveAcceptedAt",
        lastX = "secondaryLastX",
        lastY = "secondaryLastY"
    }
}

for slotIndex = #TM42.MissionSlotDefs + 1, TM42.MaxMissionSlots do
    TM42.MissionSlotDefs[slotIndex] = {
        missionID = "TM42_ActiveMissionID_" .. tostring(slotIndex),
        progress = "TM42_Progress_" .. tostring(slotIndex),
        startKills = "TM42_StartKills_" .. tostring(slotIndex),
        startHours = "TM42_StartHours_" .. tostring(slotIndex),
        acceptedAt = "TM42_AcceptedAt_" .. tostring(slotIndex),
        lastX = "TM42_LastX_" .. tostring(slotIndex),
        lastY = "TM42_LastY_" .. tostring(slotIndex)
    }
end

-- Additive field: old saves continue to use their existing slot keys.
for slotIndex, slotDef in ipairs(TM42.MissionSlotDefs) do
    slotDef.killProgress = "TM42_KillProgress_" .. tostring(slotIndex)
end

-- Executa 'safeRequire' com protecoes para evitar erro fatal quando API/item/container falha.
local function safeRequire(moduleName)
    local ok, err = pcall(require, moduleName)
    if not ok then
        print("TM42: optional module load failed for " .. tostring(moduleName) .. ": " .. tostring(err))
    end
    return ok
end

TM42.DefaultMissionDefs = {}
TM42.CustomMissionDefs = {}

safeRequire("TM42_MissionAuthoring")
safeRequire("TM42_Missions_Default")
safeRequire("TM42_Missions_Custom")
safeRequire("TM42_Missions_Mechanic")
safeRequire("TM42_Missions_Professions")
safeRequire("TM42_Missions_Crafts")
safeRequire("TM42_Missions_Morrison")

-- Trilhas de profissao: aparecem no grupo "Missoes de profissoes" do menu.
-- As demais trilhas (exterminio, exploracao...) ficam em "Missoes da temporada".
TM42.ProfessionSequences = TM42.ProfessionSequences or {
    ["IGUI_TM42_Seq_Mecanico"] = true,
    ["IGUI_TM42_Seq_Agricultor"] = true,
    ["IGUI_TM42_Seq_Culinaria"] = true,
    ["IGUI_TM42_Seq_Costura"] = true,
    ["IGUI_TM42_Seq_Ceramica"] = true,
    ["IGUI_TM42_Seq_Alvenaria"] = true,
}

-- Trilhas de profissao criadas pelo editor (campo trailKind das missoes), refeito a cada rebuild.
TM42.DynamicProfessionSequences = TM42.DynamicProfessionSequences or {}
TM42.DiscoverySequences = TM42.DiscoverySequences or {}

function TM42.isProfessionSequence(sequenceID)
    return TM42.ProfessionSequences[sequenceID] == true
        or TM42.DynamicProfessionSequences[sequenceID] == true
end

-- A missao pertence a uma trilha de profissao?
function TM42.isProfessionMission(mission)
    return type(mission) == "table" and mission.sequenceID ~= nil
        and TM42.isProfessionSequence(mission.sequenceID)
end

TM42.Protection = TM42.Protection or {
    owner = (TM42.DefaultMissionPackMeta and TM42.DefaultMissionPackMeta.author) or "Unknown",
    builtInPackVerified = TM42.DefaultMissionPackVerified ~= false,
    mode = (TM42.DefaultMissionPackMeta and TM42.DefaultMissionPackMeta.protection) or "none"
}

local KEYBOARD = rawget(_G, "Keyboard")

-- Funcao auxiliar 'keyboardCode' usada pelo fluxo do TheMission.
local function keyboardCode(name, fallback)
    if KEYBOARD and KEYBOARD[name] ~= nil then
        return KEYBOARD[name]
    end

    return fallback or 0
end

TM42.DefaultHotkeyCode = keyboardCode("KEY_G", 34)

-- Verifica uma condicao e devolve true/false para controlar a regra da missao.
local function hasKeyBindingEntry(bindValue)
    local bindings = rawget(_G, "keyBinding")
    if type(bindings) ~= "table" then
        return false
    end

    for _, bind in ipairs(bindings) do
        if bind and bind.value == bindValue then
            return true
        end
    end

    return false
end

-- Registra este recurso no sistema do jogo ou no registro interno do TheMission.
function TM42.registerKeyBinding()
    local bindings = rawget(_G, "keyBinding")
    if type(bindings) ~= "table" then
        return false
    end

    if not hasKeyBindingEntry(TM42.KeybindSection) then
        table.insert(bindings, { value = TM42.KeybindSection })
    end

    if not hasKeyBindingEntry(TM42.KeybindName) then
        table.insert(bindings, {
            value = TM42.KeybindName,
            key = TM42.DefaultHotkeyCode
        })
    end

    return true
end

TM42.registerKeyBinding()

TM42.Categories = {
    {
        id = "kill",
        nameKey = "IGUI_TM42_Cat_Kill",
        descKey = "IGUI_TM42_Cat_Kill_Desc",
        sandboxOption = "EnableKillCategory"
    },
    {
        id = "walk",
        nameKey = "IGUI_TM42_Cat_Walk",
        descKey = "IGUI_TM42_Cat_Walk_Desc",
        sandboxOption = "EnableWalkCategory"
    },
    {
        id = "gather",
        nameKey = "IGUI_TM42_Cat_Gather",
        descKey = "IGUI_TM42_Cat_Gather_Desc",
        sandboxOption = "EnableGatherCategory"
    },
    {
        id = "survive",
        nameKey = "IGUI_TM42_Cat_Survive",
        descKey = "IGUI_TM42_Cat_Survive_Desc",
        sandboxOption = "EnableSurviveCategory"
    },
    {
        id = "refill",
        nameKey = "IGUI_TM42_Cat_Refill",
        descKey = "IGUI_TM42_Cat_Refill_Desc",
        sandboxOption = "EnableRefillCategory"
    },
    {
        id = "reach",
        nameKey = "IGUI_TM42_Cat_Reach",
        descKey = "IGUI_TM42_Cat_Reach_Desc",
        sandboxOption = "EnableReachCategory"
    }
}

TM42.MissionTypeData = {
    kill = {
        targetTextKey = "IGUI_TM42_Target_Kill",
        progressTextKey = "IGUI_TM42_Progress_Kill",
        badgeColor = { r = 0.76, g = 0.25, b = 0.21, a = 1 },
        fallbackLetter = "A",
        displayDecimals = 0
    },
    walk = {
        targetTextKey = "IGUI_TM42_Target_Walk",
        progressTextKey = "IGUI_TM42_Progress_Walk",
        badgeColor = { r = 0.21, g = 0.58, b = 0.79, a = 1 },
        fallbackLetter = "B",
        displayDecimals = 0
    },
    gather = {
        targetTextKey = "IGUI_TM42_Target_Gather",
        progressTextKey = "IGUI_TM42_Progress_Gather",
        badgeColor = { r = 0.49, g = 0.66, b = 0.26, a = 1 },
        fallbackLetter = "C",
        displayDecimals = 0
    },
    survive = {
        targetTextKey = "IGUI_TM42_Target_Survive",
        progressTextKey = "IGUI_TM42_Progress_Survive",
        badgeColor = { r = 0.83, g = 0.68, b = 0.23, a = 1 },
        fallbackLetter = "D",
        displayDecimals = 1
    },
    refill = {
        targetTextKey = "IGUI_TM42_Target_Refill",
        progressTextKey = "IGUI_TM42_Progress_Refill",
        badgeColor = { r = 0.22, g = 0.74, b = 0.52, a = 1 },
        fallbackLetter = "R",
        displayDecimals = 0
    },
    reach = {
        targetTextKey = "IGUI_TM42_Target_Reach",
        progressTextKey = "IGUI_TM42_Progress_Reach",
        badgeColor = { r = 0.66, g = 0.45, b = 0.86, a = 1 },
        fallbackLetter = "L",
        displayDecimals = 0
    }
}

TM42.RewardPools = {
    tool = {
        label = "Ferramenta aleatoria",
        items = {
            "Base.Hammer",
            "Base.Wrench",
            "Base.Screwdriver",
            "Base.Crowbar",
            "Base.Saw",
            "Base.HandAxe",
            "Base.PipeWrench"
        }
    },
    magazine = {
        label = "Revista aleatoria",
        items = {
            "Base.Magazine",
            "Base.Magazine_Art",
            "Base.Magazine_Business",
            "Base.Magazine_Car",
            "Base.Magazine_Fashion",
            "Base.Magazine_Gaming",
            "Base.Magazine_Health",
            "Base.Magazine_Hobby",
            "Base.Magazine_Outdoors",
            "Base.Magazine_Popular",
            "Base.XPBoostMagGreen",
            "Base.XPBoostMagBlue",
            "Base.XPBoostMagRed",
            "Base.XPBoostMagGold"
        }
    },
    book = {
        label = "Livro aleatorio",
        items = {
            "Base.Book",
            "Base.Book_History",
            "Base.Book_Science",
            "Base.Book_Fantasy",
            "Base.Book_Horror",
            "Base.Book_Travel",
            "Base.Book_Fiction",
            "Base.Book_Classic"
        }
    },
    boot = {
        label = "Bota aleatoria",
        items = {
            "Base.Shoes_WorkBoots",
            "Base.Shoes_HikingBoots",
            "Base.Shoes_BlackBoots",
            "Base.Shoes_ArmyBoots",
            "Base.Shoes_RidingBoots",
            "Base.Shoes_CowboyBoots"
        }
    },
    clothing = {
        label = "Roupa aleatoria",
        items = {
            "Base.Shirt_Denim",
            "Base.Shirt_Lumberjack",
            "Base.Hat_BaseballCap",
            "Base.Hat_Bandana",
            "Base.Vest_Hunting_Orange",
            "Base.Vest_Trucker"
        }
    },
    accessory = {
        label = "Acessorio aleatorio",
        items = {
            "Base.Necklace_DogTag",
            "Base.Necklace_Silver",
            "Base.Necklace_SilverCrucifix",
            "Base.Ring_Right_MiddleFinger_Gold",
            "Base.Bracelet_ChainRightSilver",
            "Base.Earring_LoopLrg_Silver"
        }
    },
    bag = {
        label = "Bolsa aleatoria",
        items = {
            "Base.Bag_Satchel",
            "Base.Bag_Satchel_Leather",
            "Base.Bag_DuffelBag",
            "Base.Bag_NormalHikingBag",
            "Base.Bag_ToolBag"
        }
    }
}

TM42.RewardPools.gas_mask_protection = {
    label = "Protecao toxica aleatoria",
    items = {
        "Base.Hat_BuildersRespirator_nofilter",
        "Base.Hat_ImprovisedGasMask_nofilter",
        "Base.Hat_GasMask_nofilter",
        "Base.Hat_NBCmask_nofilter",
        "Base.Hat_DustMask",
        "Base.Hat_Bandana",
        "Base.Hat_Bandana_Green",
        "Base.Hat_BandanaTINT",
        "Base.Hat_BandanaTied",
        "Base.Hat_BandanaTied_Green",
        "Base.Hat_BandanaTiedTINT",
        "Base.Hat_BandanaMask",
        "Base.Hat_BandanaMask_Green",
        "Base.Hat_BandanaMaskTINT",
        "Base.Hat_RagBandana",
        "Base.Hat_RagBandanaTied",
        "Base.Hat_RagBandanaMask"
    }
}

TM42.RewardPools.gas_filter_replacement = {
    label = "Filtro de mascara aleatorio",
    items = {
        "Base.GasmaskFilter",
        "Base.GasmaskFilterCrafted",
        "Base.RespiratorFilters",
        "Base.RespiratorFiltersRecharged"
    }
}

TM42.RewardPools.xp_refill_clean = {
    label = "Refil XP aleatorio",
    items = {
        { type = "Base.XPRefillGreen", weight = 99 },
        { type = "Base.XPRefillBlue", weight = 1 }
    }
}

TM42.RewardPools.xp_refill_clean_plus = {
    label = "Refil XP aleatorio",
    items = {
        { type = "Base.XPRefillGreen", weight = 90 },
        { type = "Base.XPRefillBlue", weight = 9 },
        { type = "Base.XPRefillRed", weight = 1 }
    }
}

TM42.RewardPools.xp_refill_clean_plus_plus = {
    label = "Refil XP aleatorio",
    items = {
        { type = "Base.XPRefillGreen", weight = 75 },
        { type = "Base.XPRefillBlue", weight = 15 },
        { type = "Base.XPRefillRed", weight = 9 },
        { type = "Base.XPRefillGold", weight = 1 }
    }
}

TM42.RewardPools.xp_refill_clean_max = {
    label = "Refil XP aleatorio",
    items = {
        { type = "Base.XPRefillGreen", weight = 55 },
        { type = "Base.XPRefillBlue", weight = 25 },
        { type = "Base.XPRefillRed", weight = 15 },
        { type = "Base.XPRefillGold", weight = 5 }
    }
}

-- Legacy pools above are kept as a safe fallback for older saves/load orders.
-- The canonical reward pool definitions live in TM42_MissionRewards.
safeRequire("TM42_MissionRewards")

TM42.DefaultMissionDefs = TM42.DefaultMissionDefs or {}
TM42.CustomMissionDefs = TM42.CustomMissionDefs or {}
TM42.RuntimeMissionDefs = TM42.RuntimeMissionDefs or {}
TM42.RuntimeDisabledMissionIds = TM42.RuntimeDisabledMissionIds or {}
TM42.RuntimeCatalogRevision = tonumber(TM42.RuntimeCatalogRevision) or 0
TM42.CategoryById = {}
TM42.Missions = {}
TM42.MissionsById = {}
TM42.MissionsByType = {}
TM42.RegistryState = TM42.RegistryState or {
    initialized = false,
    ready = false,
    building = false,
    error = nil,
    errorReported = false
}

-- Normaliza ou formata valores para manter dados e texto dentro do padrao esperado.
local function clamp(value, minValue, maxValue)
    if value < minValue then
        return minValue
    end
    if value > maxValue then
        return maxValue
    end
    return value
end

-- Normaliza ou formata valores para manter dados e texto dentro do padrao esperado.
local function round(value, decimals)
    local power = 10 ^ (decimals or 0)
    return math.floor((value * power) + 0.5) / power
end

-- Normaliza ou formata valores para manter dados e texto dentro do padrao esperado.
local function formatNumber(value, decimals)
    if (decimals or 0) <= 0 then
        return tostring(math.floor(round(value, 0)))
    end

    local formatted = string.format("%." .. tostring(decimals) .. "f", round(value, decimals))
    formatted = formatted:gsub("(%..-)0+$", "%1")
    formatted = formatted:gsub("%.$", "")
    return formatted
end

-- Copia dados sem reutilizar a mesma tabela original.
local function deepCopy(value)
    if type(value) ~= "table" then
        return value
    end

    local copy = {}
    for key, nestedValue in pairs(value) do
        copy[key] = deepCopy(nestedValue)
    end
    return copy
end

-- Replaces the runtime catalog received from the server (or loaded from an SP save).
-- Only plain mission data is retained here; executable handlers remain file-defined.
function TM42.applyRuntimeMissionCatalog(snapshot, rebuildNow)
    snapshot = type(snapshot) == "table" and snapshot or {}

    TM42.RuntimeMissionDefs = deepCopy(type(snapshot.missions) == "table" and snapshot.missions or {})
    TM42.RuntimeDisabledMissionIds = deepCopy(type(snapshot.disabled) == "table" and snapshot.disabled or {})
    TM42.RuntimeCatalogRevision = math.max(0, math.floor(tonumber(snapshot.revision) or 0))

    if rebuildNow ~= false and TM42.rebuildMissionRegistry then
        return TM42.rebuildMissionRegistry(true)
    end

    return true
end

function TM42.getRuntimeMissionCatalog()
    return {
        version = 1,
        revision = TM42.RuntimeCatalogRevision or 0,
        missions = deepCopy(TM42.RuntimeMissionDefs or {}),
        disabled = deepCopy(TM42.RuntimeDisabledMissionIds or {})
    }
end

-- Funcao auxiliar 'assignTableValues' usada pelo fluxo do TheMission.
local function assignTableValues(target, source)
    for key, value in pairs(source or {}) do
        target[key] = deepCopy(value)
    end
    return target
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
local function getInventoryCount(inventory, itemType, recurse)
    if not inventory or not itemType then
        return 0
    end

    if inventory.getItemCount then
        return inventory:getItemCount(itemType, recurse == true) or 0
    end

    if recurse and inventory.getItemCountRecurse then
        return inventory:getItemCountRecurse(itemType) or 0
    end

    if recurse and inventory.getCountTypeRecurse then
        return inventory:getCountTypeRecurse(itemType) or 0
    end

    return 0
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
local function getSandboxGroup()
    if SandboxVars and type(SandboxVars.TM42) == "table" then
        return SandboxVars.TM42
    end

    return nil
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
local function getScriptManagerSafe()
    local manager = nil

    if getScriptManager then
        manager = getScriptManager()
    end

    if not manager and ScriptManager then
        manager = ScriptManager.instance
    end

    return manager
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
local function getSandboxBool(optionName, defaultValue)
    local sandboxGroup = getSandboxGroup()
    if not optionName or not sandboxGroup or sandboxGroup[optionName] == nil then
        return defaultValue ~= false
    end

    local value = sandboxGroup[optionName]
    if type(value) == "boolean" then
        return value
    end
    if type(value) == "number" then
        return value ~= 0
    end
    if type(value) == "string" then
        local lowered = string.lower(value)
        if lowered == "true" or lowered == "1" then
            return true
        end
        if lowered == "false" or lowered == "0" then
            return false
        end
    end

    return defaultValue ~= false
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
local function getSandboxNumber(optionName, defaultValue, minValue, maxValue)
    local sandboxGroup = getSandboxGroup()
    local value = sandboxGroup and sandboxGroup[optionName] or nil
    value = tonumber(value)

    if not value then
        value = tonumber(defaultValue) or 0
    end

    if minValue ~= nil and value < minValue then
        value = minValue
    end

    if maxValue ~= nil and value > maxValue then
        value = maxValue
    end

    return value
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getMaxActiveMissions()
    local maxSlots = tonumber(TM42.MaxMissionSlots) or #(TM42.MissionSlotDefs or {})
    maxSlots = math.max(1, math.floor(maxSlots))
    -- Um espaco a mais fica reservado para a trilha de profissao (ver getTotalSlotCount).
    return math.floor(getSandboxNumber("MaxActiveMissions", 3, 1, math.max(1, maxSlots - 1)))
end

-- Espacos fisicos de missao ativa: os slots comuns/temporada + 1 espaco proprio da trilha de profissao.
function TM42.getTotalSlotCount()
    local maxSlots = tonumber(TM42.MaxMissionSlots) or #(TM42.MissionSlotDefs or {})
    return math.min(math.max(1, math.floor(maxSlots)), TM42.getMaxActiveMissions() + 1)
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getMissionSlotDefs()
    local slotDefs = {}
    local maxActive = TM42.getTotalSlotCount()

    for slotIndex = 1, maxActive do
        local slotDef = TM42.MissionSlotDefs and TM42.MissionSlotDefs[slotIndex] or nil
        if slotDef then
            slotDefs[#slotDefs + 1] = slotDef
        end
    end

    return slotDefs
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
local function getRealTimestamp()
    if getTimestamp then
        local ok, value = pcall(getTimestamp)
        if ok and type(value) == "number" and value > 0 then
            return math.floor(value)
        end
    end

    if os and os.time then
        local ok, value = pcall(os.time)
        if ok and type(value) == "number" and value > 0 then
            return math.floor(value)
        end
    end

    return 0
end

-- Normaliza ou formata valores para manter dados e texto dentro do padrao esperado.
local function sanitizeTimestamp(value)
    value = tonumber(value)
    if not value or value <= 0 then
        return nil
    end

    return math.floor(value)
end

-- Garante que o estado necessario exista antes de continuar o fluxo.
local function ensureCompletedTableRaw(modData)
    if not modData then
        return {}
    end

    local completedKey = TM42.Keys.completedMissions
    if type(modData[completedKey]) ~= "table" then
        modData[completedKey] = {}
    end

    return modData[completedKey]
end

-- Copia dados sem reutilizar a mesma tabela original.
local function copyCompletedHistory(source)
    local completed = {}
    if type(source) ~= "table" then
        return completed
    end

    for missionID, value in pairs(source) do
        if value == true then
            completed[missionID] = true
        end
    end

    return completed
end

-- Monta uma estrutura usada posteriormente pelo sistema de missoes.
local function buildCategoryIndex()
    TM42.CategoryById = {}
    for _, category in ipairs(TM42.Categories or {}) do
        if category and category.id then
            TM42.CategoryById[category.id] = category
        end
    end
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
local function findCategoryById(id)
    if not id then
        return nil
    end

    local category = TM42.CategoryById and TM42.CategoryById[id] or nil
    if category then
        return category
    end

    for _, categoryData in ipairs(TM42.Categories or {}) do
        if categoryData and categoryData.id == id then
            return categoryData
        end
    end

    return nil
end

-- Remove ou limpa estado temporario/permanente ligado as missoes.
local function resetMissionRegistry()
    TM42.DiscoverySequences = {}
    TM42.Missions = {}
    TM42.MissionsById = {}
    TM42.MissionsByType = {}

    for _, category in ipairs(TM42.Categories or {}) do
        if category and category.id then
            TM42.MissionsByType[category.id] = {}
        end
    end
end

-- Funcao auxiliar 'setRegistryFailure' usada pelo fluxo do TheMission.
local function setRegistryFailure(err)
    local state = TM42.RegistryState
    state.initialized = true
    state.ready = false
    state.building = false
    state.error = tostring(err or "Unknown registry error")
    resetMissionRegistry()

    if not state.errorReported then
        state.errorReported = true
        print("TM42: mission registry initialization failed: " .. state.error)
    end

    return false
end

-- Funcao auxiliar 'setRegistryReady' usada pelo fluxo do TheMission.
local function setRegistryReady()
    local state = TM42.RegistryState
    state.initialized = true
    state.ready = true
    state.building = false
    state.error = nil
    state.errorReported = false
    return true
end

TM42.GotoRadiusMin = 3
TM42.GotoRadiusMax = 200
TM42.GotoRadiusDefault = 15

-- Limita o raio de chegada de uma missao "reach" a uma faixa segura.
function TM42.clampGotoRadius(value)
    local radius = tonumber(value) or TM42.GotoRadiusDefault
    return math.max(TM42.GotoRadiusMin, math.min(TM42.GotoRadiusMax, math.floor(radius)))
end

-- Verifica se o jogador esta dentro do raio (e no andar) de uma missao "reach".
function TM42.isPlayerAtGotoTarget(player, mission)
    if not player or not mission or mission.type ~= "reach" then
        return false
    end
    local tx = tonumber(mission.targetX)
    local ty = tonumber(mission.targetY)
    if not tx or not ty then
        return false
    end
    local radius = TM42.clampGotoRadius(mission.targetRadius)
    local dx = player:getX() - (tx + 0.5)
    local dy = player:getY() - (ty + 0.5)
    if (dx * dx) + (dy * dy) > (radius * radius) then
        return false
    end
    local tz = tonumber(mission.targetZ) or 0
    return math.abs((player:getZ() or 0) - tz) <= 0.5
end

-- Normaliza ou formata valores para manter dados e texto dentro do padrao esperado.
function TM42.normalizeTrailKind(kind)
    if kind == "profession" or kind == "story" or kind == "weekly" or kind == "discovery" then
        return kind
    end
    return nil
end

local function normalizeMissionDefinition(sourceMission, sourceName)
    if type(sourceMission) ~= "table" then
        return nil
    end

    local mission = deepCopy(sourceMission)
    local objective = mission.objective or {}
    local conditions = mission.conditions or {}

    mission.id = mission.id or mission.missionId
    mission.type = mission.type or mission.category or objective.type or objective.category
    mission.targetCount = tonumber(mission.targetCount or objective.count or objective.targetCount or conditions.targetCount) or 0
    mission.targetKills = tonumber(mission.targetKills or objective.kills or objective.targetKills or conditions.targetKills) or mission.targetCount
    mission.targetDistance = tonumber(mission.targetDistance or objective.distance or objective.targetDistance or conditions.targetDistance) or 0
    mission.requiredItem = mission.requiredItem or objective.item or objective.requiredItem or objective.fullType or conditions.requiredItem
    mission.exactItem = mission.exactItem == true or objective.exactItem == true or conditions.exactItem == true
    mission.consumeRequiredItems = mission.consumeRequiredItems == true
        or objective.consumeRequiredItems == true
        or objective.consume == true
        or conditions.consumeRequiredItems == true
        or conditions.consume == true
    mission.title = mission.title or mission.titleKey or mission.name or mission.id or ""
    mission.description = mission.description or mission.descriptionKey or mission.desc or ""
    mission.summary = mission.summary or mission.shortDescription or mission.description
    mission.enabled = mission.enabled ~= false
    mission.adminOnly = mission.adminOnly == true
    mission.sortOrder = tonumber(mission.sortOrder) or 1000
    local sequenceValue = mission.sequenceID or mission.sequenceId or mission.sequence
    if type(sequenceValue) == "string" and sequenceValue ~= "" then
        mission.sequenceID = sequenceValue
    else
        mission.sequenceID = nil
    end
    -- Tipo da trilha: "profession" = trilha de profissao; vazio = missao de temporada.
    mission.trailKind = mission.sequenceID and TM42.normalizeTrailKind(mission.trailKind) or nil
    -- Historia: anotacao narrativa (texto) e imagem do capitulo (caminho de textura).
    if type(mission.story) ~= "string" then
        mission.story = nil
    elseif mission.story == "" then
        mission.story = nil
    end
    if type(mission.storyImage) ~= "string" or mission.storyImage == "" then
        mission.storyImage = nil
    end
    local tierValue = math.floor(tonumber(mission.sequenceTier or mission.tier) or 0)
    if mission.sequenceID and tierValue >= 1 and tierValue <= 9 then
        mission.sequenceTier = tierValue
    else
        mission.sequenceTier = nil
    end
    local stepValue = math.floor(tonumber(mission.sequenceStep) or 0)
    if mission.sequenceTier and stepValue >= 1 and stepValue <= 9 then
        mission.sequenceStep = stepValue
    else
        mission.sequenceStep = nil
    end
    mission.conditions = conditions
    mission.prerequisiteMissionID = mission.prerequisiteMissionID
        or mission.prerequisiteMissionId
        or mission.requiredMissionID
        or mission.requiredMissionId
        or mission.previousMissionID
        or mission.previousMissionId
        or mission.requiresMission
        or objective.prerequisiteMissionID
        or objective.prerequisiteMissionId
        or conditions.prerequisiteMissionID
        or conditions.prerequisiteMissionId
        or conditions.requiredMissionID
        or conditions.requiredMissionId

    if mission.repeatable ~= nil then
        mission.isOneTime = not mission.repeatable
    end
    mission.isOneTime = mission.isOneTime ~= false

    if mission.reward and not mission.rewards then
        mission.rewards = {
            { type = mission.reward, count = mission.rewardCount or 1 }
        }
    end

    mission.rewards = mission.rewards or {}
    mission.coins = math.max(0, math.min(1000000, math.floor(tonumber(mission.coins) or 0)))
    if TM42.sanitizeXpAmount then
        mission.xpAmount = TM42.sanitizeXpAmount(mission.xpAmount)
        mission.xpPerk = mission.xpAmount > 0 and TM42.sanitizeXpPerkId(mission.xpPerk) or nil
        if mission.xpPerk == nil then
            mission.xpAmount = 0
        end
        mission.rewardMode = TM42.isValidRewardMode(mission.rewardMode) and mission.rewardMode or nil
    end
    mission.source = sourceName or "custom"
    mission.isBuiltIn = mission.source == "builtin"

    local typeData = TM42.MissionTypeData[mission.type]
    mission.letter = tostring(mission.letter or (typeData and typeData.fallbackLetter) or "M")
    mission.letter = mission.letter:sub(1, 1)
    if mission.letter == "" then
        mission.letter = (typeData and typeData.fallbackLetter) or "M"
    end
    mission.letter = string.upper(mission.letter)

    if not mission.id or mission.id == "" then
        return nil
    end

    if not mission.type or not typeData then
        return nil
    end

    if mission.type == "gather" and not mission.requiredItem then
        return nil
    end

    if mission.type == "reach" then
        local gx = tonumber(mission.targetX or objective.x)
        local gy = tonumber(mission.targetY or objective.y)
        if not gx or not gy then
            return nil
        end
        mission.targetX = math.floor(gx)
        mission.targetY = math.floor(gy)
        mission.targetZ = math.max(0, math.min(7, math.floor(tonumber(mission.targetZ or objective.z) or 0)))
        mission.targetRadius = TM42.clampGotoRadius(mission.targetRadius or objective.radius)
        mission.targetCount = 1
        TM42.sanitizeAmbushFields({
            ambushCount = mission.ambushCount or objective.ambushCount,
            ambushDelay = mission.ambushDelay or objective.ambushDelay,
            ambushRadius = mission.ambushRadius or objective.ambushRadius,
            ambushFailRadius = mission.ambushFailRadius or objective.ambushFailRadius,
            ambushOutfit = mission.ambushOutfit or objective.ambushOutfit
        }, mission)
    end

    if mission.type == "refill" then
        mission.targetKills = math.max(0, tonumber(mission.targetKills) or 0)
        mission.targetDistance = math.max(0, tonumber(mission.targetDistance) or 0)
        mission.targetCount = mission.targetKills
        if mission.targetKills <= 0 or mission.targetDistance < 0 then
            return nil
        end
    end

    return mission
end

-- Atualiza listas, cache, UI ou registro de missoes com os dados atuais.
local function collapseMissionList(sourceList, sourceName)
    if type(sourceList) ~= "table" then
        return {}
    end

    local collapsed = {}
    local indexById = {}

    for _, sourceMission in ipairs(sourceList) do
        local mission = normalizeMissionDefinition(sourceMission, sourceName)
        if mission then
            local existingIndex = indexById[mission.id]
            if existingIndex then
                collapsed[existingIndex] = mission
            else
                indexById[mission.id] = #collapsed + 1
                collapsed[#collapsed + 1] = mission
            end
        end
    end

    return collapsed
end

-- Atualiza listas, cache, UI ou registro de missoes com os dados atuais.
local function mergeMissionDefinitions(baseMission, overrideMission, sourceName)
    local merged = deepCopy(baseMission or {})
    assignTableValues(merged, overrideMission or {})
    return normalizeMissionDefinition(merged, sourceName)
end

-- Verifica uma condicao e devolve true/false para controlar a regra da missao.
local function shouldRegisterMission(mission)
    if not mission or not mission.enabled then
        return false
    end

    if not TM42.isCategoryEnabled(mission.type) then
        return false
    end

    if mission.isBuiltIn and mission.sandboxOption and not getSandboxBool(mission.sandboxOption, true) then
        return false
    end

    return true
end

-- Atualiza listas, cache, UI ou registro de missoes com os dados atuais.
local function sortMissionList(list)
    if type(list) ~= "table" or #list <= 1 then
        return
    end

    table.sort(list, function(left, right)
        if left.sortOrder ~= right.sortOrder then
            return left.sortOrder < right.sortOrder
        end

        return tostring(left.id) < tostring(right.id)
    end)
end

-- Adiciona uma entrada ao estado, lista, UI ou inventario relacionado a missao.
local function addMissionToRegistry(mission)
    if TM42.MissionsById[mission.id] then
        return
    end

    TM42.Missions[#TM42.Missions + 1] = mission
    TM42.MissionsById[mission.id] = mission
    TM42.MissionsByType[mission.type] = TM42.MissionsByType[mission.type] or {}
    TM42.MissionsByType[mission.type][#TM42.MissionsByType[mission.type] + 1] = mission
end

-- Funcao auxiliar 'areDefaultMissionsEnabled' usada pelo fluxo do TheMission.
function TM42.areDefaultMissionsEnabled()
    return getSandboxBool("EnableDefaultMissions", true)
end

-- Verifica uma condicao e devolve true/false para controlar a regra da missao.
function TM42.isDefaultMissionPackVerified()
    return TM42.DefaultMissionPackVerified ~= false
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getProtectionMeta()
    return TM42.DefaultMissionPackMeta or {
        author = "Unknown",
        protection = "none",
        checksum = 0,
        reason = nil
    }
end

-- Verifica uma condicao e devolve true/false para controlar a regra da missao.
function TM42.shouldLoadCustomMissions()
    return getSandboxBool("LoadCustomMissions", true)
end

-- Verifica uma condicao e devolve true/false para controlar a regra da missao.
function TM42.isCategoryEnabled(typeId)
    local category = findCategoryById(typeId)
    if not category then
        return false
    end

    return getSandboxBool(category.sandboxOption, true)
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getEnabledCategories()
    local categories = {}
    for _, category in ipairs(TM42.Categories or {}) do
        if TM42.isCategoryEnabled(category.id) then
            categories[#categories + 1] = category
        end
    end
    return categories
end

-- Atualiza listas, cache, UI ou registro de missoes com os dados atuais.
function TM42.rebuildMissionRegistry(force)
    local state = TM42.RegistryState
    if state.building then
        return state.ready == true
    end

    if not force and state.initialized and state.ready then
        return true
    end

    state.building = true

    local ok, err = pcall(function()
        buildCategoryIndex()
        resetMissionRegistry()

        local builtInMissions = collapseMissionList(TM42.DefaultMissionDefs, "builtin")
        local customMissions = collapseMissionList(TM42.CustomMissionDefs, "custom")
        local runtimeMissions = collapseMissionList(TM42.RuntimeMissionDefs, "runtime")
        local disabledMissionIds = type(TM42.RuntimeDisabledMissionIds) == "table" and TM42.RuntimeDisabledMissionIds or {}
        local mergedCustomIds = {}
        local mergedRuntimeIds = {}
        local customById = {}
        local runtimeById = {}

        for _, mission in ipairs(customMissions) do
            customById[mission.id] = mission
        end

        for _, mission in ipairs(runtimeMissions) do
            runtimeById[mission.id] = mission
        end

        if TM42.areDefaultMissionsEnabled() then
            for _, builtInMission in ipairs(builtInMissions) do
                local finalMission = builtInMission
                local customOverride = customById[builtInMission.id]

                if customOverride then
                    mergedCustomIds[builtInMission.id] = true
                    finalMission = mergeMissionDefinitions(builtInMission, customOverride, "builtin")
                end


                local runtimeOverride = runtimeById[builtInMission.id]
                if runtimeOverride then
                    mergedRuntimeIds[builtInMission.id] = true
                    finalMission = mergeMissionDefinitions(finalMission, runtimeOverride, "builtin")
                    finalMission.runtimeManaged = true
                end

                if disabledMissionIds[finalMission.id] ~= true and shouldRegisterMission(finalMission) then
                    addMissionToRegistry(finalMission)
                end
            end
        end

        if TM42.shouldLoadCustomMissions() then
            for _, customMission in ipairs(customMissions) do
                if not mergedCustomIds[customMission.id] or not TM42.areDefaultMissionsEnabled() then
                    local finalMission = customMission
                    local runtimeOverride = runtimeById[customMission.id]
                    if runtimeOverride then
                        mergedRuntimeIds[customMission.id] = true
                        finalMission = mergeMissionDefinitions(customMission, runtimeOverride, "custom")
                        finalMission.runtimeManaged = true
                    end

                    if disabledMissionIds[finalMission.id] ~= true and shouldRegisterMission(finalMission) then
                        addMissionToRegistry(finalMission)
                    end
                end
            end
        end


        for _, runtimeMission in ipairs(runtimeMissions) do
            if not mergedRuntimeIds[runtimeMission.id]
                and disabledMissionIds[runtimeMission.id] ~= true
                and shouldRegisterMission(runtimeMission) then
                runtimeMission.runtimeManaged = true
                addMissionToRegistry(runtimeMission)
            end
        end

        sortMissionList(TM42.Missions)
        for _, missionList in pairs(TM42.MissionsByType or {}) do
            sortMissionList(missionList)
        end

        -- Missao que serve de passo de uma trilha (nivel/subnivel) ou de pre-requisito de outra so libera a
        -- seguinte se a conclusao ficar gravada, e isso so acontece em missao de uso unico. Se o admin
        -- marcou "repetivel", a trilha travava para sempre; aqui ela e tratada como de uso unico.
        local prerequisiteIds = {}
        for _, mission in ipairs(TM42.Missions or {}) do
            local prerequisiteId = TM42.getMissionPrerequisiteId and TM42.getMissionPrerequisiteId(mission) or nil
            if prerequisiteId then
                prerequisiteIds[prerequisiteId] = true
            end
        end
        for _, mission in ipairs(TM42.Missions or {}) do
            if mission.type ~= "refill" and (mission.sequenceTier or prerequisiteIds[mission.id]) then
                mission.isOneTime = true
                mission.repeatable = false
            end
        end

        local dynamic = {}
        for _, mission in ipairs(TM42.Missions or {}) do
            if mission.sequenceID and mission.trailKind == "profession" then
                dynamic[mission.sequenceID] = true
            elseif mission.sequenceID and mission.trailKind == "discovery" then
                TM42.DiscoverySequences[mission.sequenceID] = true
            end
        end
        TM42.DynamicProfessionSequences = dynamic
    end)

    if not ok then
        return setRegistryFailure(err)
    end

    return setRegistryReady()
end

-- Garante que o estado necessario exista antes de continuar o fluxo.
function TM42.ensureRegistryReady()
    local state = TM42.RegistryState
    if state.ready then
        return true
    end

    if state.initialized then
        return false
    end

    return TM42.rebuildMissionRegistry(false)
end

-- Verifica uma condicao e devolve true/false para controlar a regra da missao.
function TM42.isRegistryReady()
    return TM42.RegistryState and TM42.RegistryState.ready == true
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getRegistryError()
    return TM42.RegistryState and TM42.RegistryState.error or nil
end

-- Remove ou limpa estado temporario/permanente ligado as missoes.
function TM42.resetRegistryErrorState()
    local state = TM42.RegistryState
    state.initialized = false
    state.ready = false
    state.building = false
    state.error = nil
    state.errorReported = false
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getMissionTypeData(typeId)
    return TM42.MissionTypeData[typeId] or {}
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getMissionById(id)
    return id and TM42.MissionsById[id] or nil
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getCategoryById(id)
    return findCategoryById(id)
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getMissionsByType(typeId)
    return TM42.MissionsByType[typeId] or {}
end

-- B42.21 exposes Role; keep the access-level fallback for existing servers.
function TM42.isMissionAdmin(player)
    if not player then return false end
    if not isClient() and not isServer() then
        return isDebugEnabled and isDebugEnabled() == true
    end
    if player.getRole then
        local ok, name = pcall(function()
            local role = player:getRole()
            return role and role:getName()
        end)
        if ok and string.lower(tostring(name or "")) == "admin" then return true end
    end
    if player.isAccessLevel then
        local ok, allowed = pcall(function() return player:isAccessLevel("admin") end)
        if ok and allowed == true then return true end
    end
    if player.getAccessLevel then
        local ok, name = pcall(function() return player:getAccessLevel() end)
        if ok and string.lower(tostring(name or "")) == "admin" then return true end
    end
    return false
end

function TM42.isMissionVisibleToPlayer(mission, player)
    return mission ~= nil and (mission.adminOnly ~= true or TM42.isMissionAdmin(player))
end

-- Sequencias: grupos de missoes (abas) definidos pelo campo sequenceID da missao.
function TM42.getMissionSequenceId(mission)
    local value = mission and mission.sequenceID or nil
    if type(value) == "string" and value ~= "" then
        return value
    end
    return nil
end

function TM42.getSequenceDisplayName(sequenceID)
    return TM42.resolveTextValue(sequenceID, tostring(sequenceID or ""))
end

-- Missoes de uma sequencia, na ordem (sortOrder, id). player = nil => sem filtro de visibilidade.
function TM42.getMissionsBySequence(sequenceID, player)
    local result = {}
    for _, mission in ipairs(TM42.Missions or {}) do
        if mission.sequenceID == sequenceID and (player == nil or TM42.isMissionVisibleToPlayer(mission, player)) then
            result[#result + 1] = mission
        end
    end
    table.sort(result, function(left, right)
        local leftTier = left.sequenceTier or 0
        local rightTier = right.sequenceTier or 0
        if leftTier ~= rightTier then
            return leftTier < rightTier
        end
        local leftStep = left.sequenceStep or 1
        local rightStep = right.sequenceStep or 1
        if leftStep ~= rightStep then
            return leftStep < rightStep
        end
        if left.sortOrder ~= right.sortOrder then
            return left.sortOrder < right.sortOrder
        end
        return tostring(left.id) < tostring(right.id)
    end)
    return result
end

function TM42.isDiscoverySequence(sequenceID)
    return sequenceID ~= nil and TM42.DiscoverySequences[sequenceID] == true
end

function TM42.copyDiscoveries(source)
    source = type(source) == "table" and source or {}
    local discoveries = { missions = {}, sequences = {} }
    for key, target in pairs(discoveries) do
        for id, value in pairs(type(source[key]) == "table" and source[key] or {}) do
            if type(id) == "string" and value == true then target[id] = true end
        end
    end
    return discoveries
end

function TM42.getMissionDiscoveryState(modData, mission)
    if not TM42.isDiscoverySequence(mission.sequenceID) then return "open" end
    local discoveries = modData and modData[TM42.Keys.discoveries]
    if not discoveries or not discoveries.sequences or not discoveries.sequences[mission.sequenceID] then
        return "hidden"
    end
    return discoveries.missions and discoveries.missions[mission.id] and "open" or "unknown"
end

-- Without player modData this also serves the admin editor's full catalog.
function TM42.getSequences(player, modData)
    local order, byId = {}, {}
    for _, mission in ipairs(TM42.Missions or {}) do
        local sequenceID = mission.sequenceID
        if sequenceID and (player == nil or TM42.isMissionVisibleToPlayer(mission, player))
            and (modData == nil or TM42.getMissionDiscoveryState(modData, mission) ~= "hidden") then
            local entry = byId[sequenceID]
            if not entry then
                entry = { id = sequenceID, name = TM42.getSequenceDisplayName(sequenceID), count = 0, first = mission.sortOrder }
                byId[sequenceID] = entry
                order[#order + 1] = entry
            end
            entry.count = entry.count + 1
            if mission.sortOrder < entry.first then
                entry.first = mission.sortOrder
            end
        end
    end
    table.sort(order, function(left, right)
        if left.first ~= right.first then
            return left.first < right.first
        end
        return left.name < right.name
    end)
    return order
end

-- Sequencia semanal: missoes que reiniciam a cada MissionResetDays (grupo "Semanais" do menu).
-- Marcada por trailKind = "weekly" nas missoes.
function TM42.isWeeklySequence(sequenceID)
    if not sequenceID then
        return false
    end
    for _, mission in ipairs(TM42.Missions or {}) do
        if mission.sequenceID == sequenceID and mission.trailKind == "weekly" then
            return true
        end
    end
    return false
end

function TM42.isWeeklyMission(mission)
    return mission ~= nil and mission.sequenceID ~= nil and mission.trailKind == "weekly"
end

-- Segundos ate o proximo reinicio periodico (nil quando o reinicio esta desligado).
function TM42.getSecondsUntilReset(modData)
    local interval = TM42.getMissionResetIntervalSeconds()
    if interval <= 0 or not modData then
        return nil
    end
    local resetAt = tonumber(modData[TM42.Keys.completedResetAt])
    if not resetAt then
        return interval
    end
    local left = (resetAt + interval) - TM42.getRealWorldTimestamp()
    return math.max(0, math.floor(left))
end

-- Dias ate o proximo reinicio semanal (nil quando o reinicio esta desligado).
function TM42.getDaysUntilWeeklyReset(modData)
    local seconds = TM42.getSecondsUntilReset(modData)
    if seconds == nil then
        return nil
    end
    return math.ceil(seconds / 86400)
end

-- "2d 5h 30min", "5h 30min", "30min" (letras curtas iguais em todos os idiomas). Menos de 1 min vira "1min".
function TM42.formatResetCountdown(seconds)
    seconds = math.max(0, math.floor(tonumber(seconds) or 0))
    local days = math.floor(seconds / 86400)
    local hours = math.floor((seconds % 86400) / 3600)
    local minutes = math.floor((seconds % 3600) / 60)
    if days > 0 then
        return days .. "d " .. hours .. "h " .. minutes .. "min"
    end
    if hours > 0 then
        return hours .. "h " .. minutes .. "min"
    end
    return math.max(1, minutes) .. "min"
end

-- O reinicio periodico vale para as missoes semanais (trailKind = "weekly") E para as trilhas de
-- profissao (Mecanico, Agricultor, etc.): as duas voltam ao inicio a cada MissionResetDays, e a trava
-- de trilha escolhida ("@trail:...") tambem e liberada, para o jogador poder escolher outra trilha.
-- O historico das demais (missoes comuns, historia Morrison) nunca e apagado por ele.
function TM42.isResetExemptKey(key)
    if type(key) ~= "string" then
        return false
    end
    if TM42.isTrailLockKey and TM42.isTrailLockKey(key) then
        return false
    end
    local mission = TM42.getMissionById and TM42.getMissionById(key) or nil
    if mission == nil then
        return true
    end
    if mission.trailKind == "weekly" then
        return false
    end
    if TM42.isProfessionMission and TM42.isProfessionMission(mission) then
        return false
    end
    return true
end

-- Historico de concluidas depois do reinicio: saem as semanais e as trilhas de profissao; o resto permanece.
function TM42.keepPermanentCompleted(completed)
    local kept = {}
    if type(completed) == "table" then
        for key, value in pairs(completed) do
            if value and TM42.isResetExemptKey(key) then
                kept[key] = value
            end
        end
    end
    return kept
end

-- Sequencia de historia: capitulos em cadeia; so o capitulo atual aparece por completo e o
-- seguinte vira um cartao "???". Marcada por trailKind = "story" nas missoes.
function TM42.isStorySequence(sequenceID)
    if not sequenceID then
        return false
    end
    for _, mission in ipairs(TM42.Missions or {}) do
        if mission.sequenceID == sequenceID and mission.trailKind == "story" then
            return true
        end
    end
    return false
end

function TM42.isStoryMission(mission)
    return mission ~= nil and mission.sequenceID ~= nil and mission.trailKind == "story"
end

-- Estado de um capitulo para o jogador: "open" (concluido, ativo ou atual), "next" (o proximo,
-- mostrado como ???) ou "hidden" (mais adiante, nao aparece em lugar nenhum). Missoes fora de
-- historia sao sempre "open".
function TM42.getStoryChapterState(modData, mission, player)
    if not TM42.isStoryMission(mission) then
        return "open"
    end
    local chapters = TM42.getMissionsBySequence(mission.sequenceID, player) or {}
    local currentIndex = nil
    for index, chapter in ipairs(chapters) do
        if not (modData and TM42.isMissionCompleted(modData, chapter.id)) then
            currentIndex = index
            break
        end
    end
    if not currentIndex then
        return "open"
    end
    for index, chapter in ipairs(chapters) do
        if chapter.id == mission.id then
            if index <= currentIndex then
                return "open"
            end
            if index == currentIndex + 1 then
                return "next"
            end
            return "hidden"
        end
    end
    return "open"
end

function TM42.getVisibleMissionsByType(typeId, player)
    local visible = {}
    for _, mission in ipairs(TM42.getMissionsByType(typeId)) do
        if TM42.isMissionVisibleToPlayer(mission, player) then
            visible[#visible + 1] = mission
        end
    end
    return visible
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getModData(player)
    return player and player:getModData() or nil
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getRealWorldTimestamp()
    return getRealTimestamp()
end

-- Verifica uma condicao e devolve true/false para controlar a regra da missao.
function TM42.isMissionResetEnabled()
    return getSandboxBool("EnableMissionReset", true)
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getMissionResetDays()
    return getSandboxNumber("MissionResetDays", 7, 1, 365)
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getMissionResetIntervalSeconds()
    if not TM42.isMissionResetEnabled() then
        return 0
    end

    return TM42.getMissionResetDays() * 86400
end

-- Verifica uma condicao e devolve true/false para controlar a regra da missao.
function TM42.shouldResetCompletedMissions(resetAt, nowTimestamp)
    local interval = TM42.getMissionResetIntervalSeconds()
    if interval <= 0 then
        return false
    end

    local baseTime = sanitizeTimestamp(resetAt)
    if not baseTime then
        return false
    end

    local now = sanitizeTimestamp(nowTimestamp) or TM42.getRealWorldTimestamp()
    return now >= (baseTime + interval)
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getCompletedResetAt(modData)
    if not modData then
        return TM42.getRealWorldTimestamp()
    end

    local resetKey = TM42.Keys.completedResetAt
    local resetAt = sanitizeTimestamp(modData[resetKey])

    if not resetAt then
        resetAt = TM42.getRealWorldTimestamp()
        modData[resetKey] = resetAt
    end

    return resetAt
end

-- Sincroniza, salva, aplica ou restaura estado entre cliente, servidor e modData.
function TM42.applyCompletedMissionReset(modData, nowTimestamp)
    if not modData then
        return false
    end

    local now = sanitizeTimestamp(nowTimestamp) or TM42.getRealWorldTimestamp()
    local resetKey = TM42.Keys.completedResetAt
    local resetAt = sanitizeTimestamp(modData[resetKey])
    local completed = ensureCompletedTableRaw(modData)

    if not resetAt then
        modData[resetKey] = now
        return false
    end

    if not TM42.shouldResetCompletedMissions(resetAt, now) then
        return false
    end

    modData[TM42.Keys.completedMissions] = TM42.keepPermanentCompleted(completed)
    modData[resetKey] = now

    if type(completed) ~= "table" then
        return false
    end

    for _ in pairs(completed) do
        return true
    end

    return false
end

-- Remove ou limpa estado temporario/permanente ligado as missoes.
function TM42.resetCompletedHistory(modData, resetAt)
    if not modData then
        return {}
    end

    modData[TM42.Keys.completedMissions] = {}
    modData[TM42.Keys.completedResetAt] = sanitizeTimestamp(resetAt) or TM42.getRealWorldTimestamp()
    return modData[TM42.Keys.completedMissions]
end

-- Sincroniza, salva, aplica ou restaura estado entre cliente, servidor e modData.
function TM42.replaceCompletedHistory(modData, completedHistory, resetAt)
    if not modData then
        return {}
    end

    modData[TM42.Keys.completedMissions] = copyCompletedHistory(completedHistory)
    modData[TM42.Keys.completedResetAt] = sanitizeTimestamp(resetAt) or TM42.getRealWorldTimestamp()
    TM42.applyCompletedMissionReset(modData)
    return modData[TM42.Keys.completedMissions]
end

-- Garante que o estado necessario exista antes de continuar o fluxo.
function TM42.ensureCompletedTable(modData)
    if not modData then
        return {}
    end

    TM42.applyCompletedMissionReset(modData)
    return ensureCompletedTableRaw(modData)
end

-- Verifica uma condicao e devolve true/false para controlar a regra da missao.
function TM42.isMissionCompleted(modData, missionID)
    if not modData or not missionID then
        return false
    end

    local completed = TM42.ensureCompletedTable(modData)
    return completed[missionID] == true
end

-- Executa uma acao de gameplay da missao, como aceitar, concluir, entregar ou consumir itens.
function TM42.markMissionCompleted(modData, missionID)
    if not modData or not missionID then
        return
    end

    TM42.applyCompletedMissionReset(modData)
    TM42.ensureCompletedTable(modData)[missionID] = true
end

-- Copia dados sem reutilizar a mesma tabela original.
local function copyCooldownTable(source, nowTimestamp)
    local cooldowns = {}
    if type(source) ~= "table" then
        return cooldowns
    end

    local now = sanitizeTimestamp(nowTimestamp) or TM42.getRealWorldTimestamp()
    for missionID, expiresAt in pairs(source) do
        local expiry = sanitizeTimestamp(expiresAt)
        if expiry and expiry > now then
            cooldowns[missionID] = expiry
        end
    end

    return cooldowns
end

-- Copia dados sem reutilizar a mesma tabela original.
function TM42.copyRefillCooldowns(source)
    return copyCooldownTable(source)
end

-- Garante que o estado necessario exista antes de continuar o fluxo.
function TM42.ensureRefillCooldowns(modData)
    if not modData then
        return {}
    end

    local key = TM42.Keys.refillCooldowns
    modData[key] = copyCooldownTable(modData[key])
    return modData[key]
end

-- Sincroniza, salva, aplica ou restaura estado entre cliente, servidor e modData.
function TM42.replaceRefillCooldowns(modData, source)
    if not modData then
        return {}
    end

    modData[TM42.Keys.refillCooldowns] = copyCooldownTable(source)
    return modData[TM42.Keys.refillCooldowns]
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getRefillMissionResetDays()
    return getSandboxNumber("RefillMissionResetDays", 3, 1, 365)
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getRefillMissionResetIntervalSeconds()
    return TM42.getRefillMissionResetDays() * 86400
end

-- Verifica uma condicao e devolve true/false para controlar a regra da missao.
function TM42.isRefillMission(mission)
    return mission and mission.type == "refill"
end

-- Executa uma acao de gameplay da missao, como aceitar, concluir, entregar ou consumir itens.
function TM42.markMissionCooldown(modData, mission)
    if not modData or not TM42.isRefillMission(mission) then
        return
    end

    local cooldowns = TM42.ensureRefillCooldowns(modData)
    cooldowns[mission.id] = TM42.getRealWorldTimestamp() + TM42.getRefillMissionResetIntervalSeconds()
end

-- Verifica uma condicao e devolve true/false para controlar a regra da missao.
function TM42.isMissionCoolingDown(modData, mission)
    if not modData or not TM42.isRefillMission(mission) then
        return false
    end

    local cooldowns = TM42.ensureRefillCooldowns(modData)
    return sanitizeTimestamp(cooldowns[mission.id]) ~= nil
end

local MISSION_SLOT_FIELDS = { "missionID", "progress", "killProgress", "startKills", "startHours", "acceptedAt", "lastX", "lastY" }

-- Retorna ou resolve o dado usado pelo sistema de missoes.
local function getSlotKey(slotDef, fieldName)
    local keyId = slotDef and slotDef[fieldName]
    return keyId and (TM42.Keys[keyId] or keyId) or nil
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
local function getSlotValue(modData, slotDef, fieldName)
    local key = getSlotKey(slotDef, fieldName)
    if not modData or not key then
        return nil
    end

    return modData[key]
end

-- Funcao auxiliar 'setSlotValue' usada pelo fluxo do TheMission.
local function setSlotValue(modData, slotDef, fieldName, value)
    local key = getSlotKey(slotDef, fieldName)
    if not modData or not key then
        return
    end

    modData[key] = value
end

-- Remove ou limpa estado temporario/permanente ligado as missoes.
local function clearSlotState(modData, slotDef)
    if not modData or not slotDef then
        return
    end

    setSlotValue(modData, slotDef, "missionID", nil)
    setSlotValue(modData, slotDef, "progress", 0)
    setSlotValue(modData, slotDef, "killProgress", 0)
    setSlotValue(modData, slotDef, "startKills", 0)
    setSlotValue(modData, slotDef, "startHours", 0)
    setSlotValue(modData, slotDef, "acceptedAt", nil)
    setSlotValue(modData, slotDef, "lastX", nil)
    setSlotValue(modData, slotDef, "lastY", nil)
end

-- Copia dados sem reutilizar a mesma tabela original.
local function copySlotState(modData, slotDef)
    local state = {}
    for _, fieldName in ipairs(MISSION_SLOT_FIELDS) do
        state[fieldName] = getSlotValue(modData, slotDef, fieldName)
    end
    return state
end

-- Sincroniza, salva, aplica ou restaura estado entre cliente, servidor e modData.
local function restoreSlotState(modData, slotDef, state)
    if not modData or not slotDef then
        return
    end

    for _, fieldName in ipairs(MISSION_SLOT_FIELDS) do
        setSlotValue(modData, slotDef, fieldName, state and state[fieldName] or nil)
    end
end

-- Funcao auxiliar 'swapSlotState' usada pelo fluxo do TheMission.
local function swapSlotState(modData, leftSlot, rightSlot)
    if not modData or not leftSlot or not rightSlot then
        return
    end

    local leftState = copySlotState(modData, leftSlot)
    local rightState = copySlotState(modData, rightSlot)
    restoreSlotState(modData, leftSlot, rightState)
    restoreSlotState(modData, rightSlot, leftState)
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
local function getMissionFromSlot(modData, slotDef)
    local missionID = getSlotValue(modData, slotDef, "missionID")
    if not missionID then
        return nil
    end

    local mission = TM42.getMissionById(missionID)
    if mission then
        return mission
    end

    clearSlotState(modData, slotDef)
    return nil
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
local function getMissionSlotDefInternal(modData, missionOrId)
    local missionID = type(missionOrId) == "table" and missionOrId.id or missionOrId
    if not modData or not missionID then
        return nil
    end

    TM42.normalizeActiveMissionSlots(modData)

    for _, slotDef in ipairs(TM42.getMissionSlotDefs()) do
        if getSlotValue(modData, slotDef, "missionID") == missionID then
            return slotDef
        end
    end

    return nil
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getMissionSlotDef(index)
    return TM42.MissionSlotDefs[index]
end

-- Remove ou limpa estado temporario/permanente ligado as missoes.
function TM42.clearActiveMissionState(modData)
    if not modData then
        return
    end

    for _, slotDef in ipairs(TM42.MissionSlotDefs or {}) do
        clearSlotState(modData, slotDef)
    end
end

-- Remove ou limpa estado temporario/permanente ligado as missoes.
function TM42.clearPrimaryMissionState(modData)
    clearSlotState(modData, TM42.getMissionSlotDef(1))
end

-- Remove ou limpa estado temporario/permanente ligado as missoes.
function TM42.clearSurviveMissionState(modData)
    clearSlotState(modData, TM42.getMissionSlotDef(2))
end

-- Normaliza ou formata valores para manter dados e texto dentro do padrao esperado.
function TM42.normalizeActiveMissionSlots(modData)
    if not modData then
        return
    end

    local allSlotDefs = TM42.MissionSlotDefs or {}
    local slotDefs = TM42.getMissionSlotDefs()
    local states = {}

    for _, slotDef in ipairs(allSlotDefs) do
        if getMissionFromSlot(modData, slotDef) then
            states[#states + 1] = copySlotState(modData, slotDef)
        end
    end

    for _, slotDef in ipairs(allSlotDefs) do
        clearSlotState(modData, slotDef)
    end

    for index, state in ipairs(states) do
        local slotDef = slotDefs[index]
        if slotDef then
            restoreSlotState(modData, slotDef, state)
        end
    end
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getActiveMissions(modData)
    local missions = {}
    if not modData then
        return missions
    end

    TM42.normalizeActiveMissionSlots(modData)

    for _, slotDef in ipairs(TM42.getMissionSlotDefs()) do
        local mission = getMissionFromSlot(modData, slotDef)
        if mission then
            missions[#missions + 1] = mission
        end
    end

    return missions
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getActiveMissionCount(modData)
    return #TM42.getActiveMissions(modData)
end

-- Verifica uma condicao e devolve true/false para controlar a regra da missao.
function TM42.hasAnyActiveMission(modData)
    return TM42.getActiveMissionCount(modData) > 0
end

-- Executa uma acao de gameplay da missao, como aceitar, concluir, entregar ou consumir itens.
function TM42.startMission(player, mission, modData)
    if not player or not mission or not modData then
        return
    end

    TM42.normalizeActiveMissionSlots(modData)

    if TM42.isMissionActive(mission.id, modData) then
        return
    end

    local targetSlot = nil
    for _, slotDef in ipairs(TM42.getMissionSlotDefs()) do
        if not getMissionFromSlot(modData, slotDef) then
            targetSlot = slotDef
            break
        end
    end

    if not targetSlot then
        return
    end

    clearSlotState(modData, targetSlot)
    setSlotValue(modData, targetSlot, "missionID", mission.id)
    setSlotValue(modData, targetSlot, "acceptedAt", TM42.getRealWorldTimestamp())
    setSlotValue(modData, targetSlot, "progress", 0)
    setSlotValue(modData, targetSlot, "startKills", player:getZombieKills() or 0)
    setSlotValue(modData, targetSlot, "startHours", 0)

    -- Aceitou missao de trilha de profissao: fica nessa trilha ate terminar ou abandonar.
    if TM42.isProfessionMission(mission) then
        TM42.setTrailLock(modData, mission.sequenceID)
    end

    if mission.type == "walk" or mission.type == "refill" then
        setSlotValue(modData, targetSlot, "lastX", player:getX())
        setSlotValue(modData, targetSlot, "lastY", player:getY())
    else
        setSlotValue(modData, targetSlot, "lastX", nil)
        setSlotValue(modData, targetSlot, "lastY", nil)
    end
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getPrimaryMission(modData)
    if not modData then
        return nil
    end

    TM42.normalizeActiveMissionSlots(modData)
    return getMissionFromSlot(modData, TM42.getMissionSlotDef(1))
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getSurviveMission(modData)
    if not modData then
        return nil
    end

    TM42.normalizeActiveMissionSlots(modData)
    return getMissionFromSlot(modData, TM42.getMissionSlotDef(2))
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getActiveMission(modData)
    return TM42.getPrimaryMission(modData)
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getPreferredActiveMission(player, modData)
    if not modData then
        return nil
    end

    local missions = TM42.getActiveMissions(modData)
    for _, mission in ipairs(missions) do
        if player and TM42.isMissionReady(player, mission, modData) then
            return mission
        end
    end

    return missions[1]
end

-- Verifica uma condicao e devolve true/false para controlar a regra da missao.
function TM42.isMissionActive(missionID, modData)
    return getMissionSlotDefInternal(modData, missionID) ~= nil
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getMissionAcceptedAt(modData, mission)
    local slotDef = getMissionSlotDefInternal(modData, mission)
    if not slotDef then
        return nil
    end

    return sanitizeTimestamp(getSlotValue(modData, slotDef, "acceptedAt"))
end

function TM42.getMissionStartKills(modData, mission)
    return tonumber(getSlotValue(modData, getMissionSlotDefInternal(modData, mission), "startKills"))
end

function TM42.getMissionStartHours(modData, mission)
    return tonumber(getSlotValue(modData, getMissionSlotDefInternal(modData, mission), "startHours"))
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
local function getMissionProgressTarget(mission, progressKind)
    if not mission then
        return 0
    end

    if mission.type == "refill" and progressKind == "kills" then
        return tonumber(mission.targetKills or mission.targetCount) or 0
    end

    if mission.type == "refill" and progressKind == "distance" then
        return tonumber(mission.targetDistance) or 0
    end

    return tonumber(mission.targetCount) or 0
end

-- Normaliza ou formata valores para manter dados e texto dentro do padrao esperado.
local function clampProgressToTarget(value, target)
    local progress = math.max(0, tonumber(value) or 0)
    local maxProgress = tonumber(target) or 0
    if maxProgress > 0 then
        return math.min(progress, maxProgress)
    end

    return progress
end

-- Funcao auxiliar 'exportMissionState' usada pelo fluxo do TheMission.
function TM42.exportMissionState(player, modData)
    local state = {}
    if not player or not modData then
        return state
    end

    for _, mission in ipairs(TM42.getActiveMissions(modData)) do
        local slotDef = getMissionSlotDefInternal(modData, mission)
        local snapshot = {
            missionID = mission.id,
            progress = TM42.getMissionProgressValue(player, mission, modData),
            startKills = TM42.getMissionStartKills(modData, mission),
            startHours = TM42.getMissionStartHours(modData, mission),
            lastX = getSlotValue(modData, slotDef, "lastX"),
            lastY = getSlotValue(modData, slotDef, "lastY"),
            acceptedAt = TM42.getMissionAcceptedAt(modData, mission)
        }

        if mission.type == "refill" then
            local kills, _, distance = TM42.getRefillMissionProgress(player, mission, modData)
            snapshot.killProgress = kills
            snapshot.distanceProgress = distance
            snapshot.progress = distance
        end

        state[#state + 1] = snapshot
    end

    return state
end

-- Sincroniza, salva, aplica ou restaura estado entre cliente, servidor e modData.
function TM42.applyMissionState(player, modData, state)
    if not modData then
        return
    end

    TM42.clearActiveMissionState(modData)

    if type(state) ~= "table" then
        return
    end

    local currentKills = player and (player:getZombieKills() or 0) or 0
    local currentHours = player and (player:getHoursSurvived() or 0) or 0
    local currentX = player and player.getX and player:getX() or nil
    local currentY = player and player.getY and player:getY() or nil
    local slotIndex = 1

    for _, snapshot in ipairs(state) do
        local mission = snapshot and snapshot.missionID and TM42.getMissionById(snapshot.missionID) or nil
        local slotDef = TM42.getMissionSlotDef(slotIndex)

        if mission and slotDef then
            local progress = clampProgressToTarget(snapshot.progress, getMissionProgressTarget(mission))
            clearSlotState(modData, slotDef)
            setSlotValue(modData, slotDef, "missionID", mission.id)
            setSlotValue(modData, slotDef, "acceptedAt", sanitizeTimestamp(snapshot.acceptedAt) or TM42.getRealWorldTimestamp())

            if mission.type == "kill" then
                setSlotValue(modData, slotDef, "startKills", tonumber(snapshot.startKills) or (currentKills - progress))
                setSlotValue(modData, slotDef, "progress", progress)
            elseif mission.type == "walk" then
                setSlotValue(modData, slotDef, "progress", progress)
                setSlotValue(modData, slotDef, "lastX", tonumber(snapshot.lastX) or currentX)
                setSlotValue(modData, slotDef, "lastY", tonumber(snapshot.lastY) or currentY)
            elseif mission.type == "refill" then
                local killProgress = clampProgressToTarget(snapshot.killProgress, getMissionProgressTarget(mission, "kills"))
                local distanceProgress = clampProgressToTarget(snapshot.distanceProgress or snapshot.progress, getMissionProgressTarget(mission, "distance"))
                setSlotValue(modData, slotDef, "startKills", tonumber(snapshot.startKills) or (currentKills - killProgress))
                setSlotValue(modData, slotDef, "killProgress", killProgress)
                setSlotValue(modData, slotDef, "progress", distanceProgress)
                setSlotValue(modData, slotDef, "lastX", tonumber(snapshot.lastX) or currentX)
                setSlotValue(modData, slotDef, "lastY", tonumber(snapshot.lastY) or currentY)
            elseif mission.type == "survive" then
                setSlotValue(modData, slotDef, "startHours", tonumber(snapshot.startHours) or (currentHours - (progress * 24)))
                setSlotValue(modData, slotDef, "progress", progress)
            elseif mission.type == "reach" then
                setSlotValue(modData, slotDef, "progress", progress)
            end

            slotIndex = slotIndex + 1
            if slotIndex > TM42.getTotalSlotCount() then
                break
            end
        end
    end

    TM42.normalizeActiveMissionSlots(modData)
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getMissionPrerequisiteId(mission)
    if not mission then
        return nil
    end

    local prerequisiteMissionID = mission.prerequisiteMissionID
    if prerequisiteMissionID == nil or prerequisiteMissionID == "" then
        return nil
    end

    return prerequisiteMissionID
end

-- Niveis e subniveis de uma sequencia: a missao do nivel N so libera quando TODAS as
-- missoes dos niveis menores estiverem concluidas. Dentro do mesmo nivel, a missao do
-- subnivel S (sequenceStep, vazio = 1) so libera quando todas dos subniveis menores
-- do mesmo nivel estiverem concluidas.
-- Retorna o rotulo do que ainda bloqueia ("2" para nivel, "1.2" para subnivel) ou nil.
function TM42.getBlockingTier(modData, mission)
    if not mission or not mission.sequenceID or not mission.sequenceTier then
        return nil
    end
    local tier = mission.sequenceTier
    local step = mission.sequenceStep or 1
    if not modData then
        if tier > 1 then return 1 end
        if step > 1 then return tier .. ".1" end
        return nil
    end

    local blockingTier = nil
    local blockingStep = nil
    for _, other in ipairs(TM42.Missions or {}) do
        if other.sequenceID == mission.sequenceID
            and other.sequenceTier
            and other.id ~= mission.id
            and not TM42.isMissionCompleted(modData, other.id) then
            if other.sequenceTier < tier then
                if blockingTier == nil or other.sequenceTier < blockingTier then
                    blockingTier = other.sequenceTier
                end
            elseif other.sequenceTier == tier and (other.sequenceStep or 1) < step then
                local otherStep = other.sequenceStep or 1
                if blockingStep == nil or otherStep < blockingStep then
                    blockingStep = otherStep
                end
            end
        end
    end
    if blockingTier then return blockingTier end
    if blockingStep then return tier .. "." .. blockingStep end
    return nil
end

-- Verifica uma condicao e devolve true/false para controlar a regra da missao.
function TM42.isMissionUnlocked(modData, mission)
    if not mission or TM42.getMissionDiscoveryState(modData, mission) ~= "open" then
        return false
    end

    if TM42.getBlockingTier(modData, mission) then
        return false
    end

    local prerequisiteMissionID = TM42.getMissionPrerequisiteId(mission)
    if not prerequisiteMissionID then
        return true
    end

    if not modData then
        return false
    end

    if TM42.isMissionCompleted(modData, prerequisiteMissionID) then
        return true
    end

    return TM42.getMissionById(prerequisiteMissionID) == nil
end

-- Trilha de profissao escolhida: guardada como uma chave reservada ("@trail:<trilha>") na tabela
-- de missoes concluidas, que ja e salva e sincronizada entre servidor e cliente.
local TRAIL_LOCK_PREFIX = "@trail:"

function TM42.isTrailLockKey(key)
    return type(key) == "string" and string.sub(key, 1, #TRAIL_LOCK_PREFIX) == TRAIL_LOCK_PREFIX
end

-- Todas as missoes (unicas) da trilha ja foram concluidas?
function TM42.isTrailCompleted(modData, sequenceID)
    local found = false
    for _, mission in ipairs(TM42.Missions or {}) do
        if mission.sequenceID == sequenceID and mission.isOneTime ~= false then
            found = true
            if not TM42.isMissionCompleted(modData, mission.id) then
                return false
            end
        end
    end
    -- Trilha inexistente (apagada) tambem libera.
    return true
end

-- Trilha de profissao em que o jogador esta preso (nil = livre para escolher qualquer uma).
function TM42.getTrailLock(modData)
    if not modData then
        return nil
    end
    for key, value in pairs(TM42.ensureCompletedTable(modData)) do
        if value == true and TM42.isTrailLockKey(key) then
            local sequenceID = string.sub(key, #TRAIL_LOCK_PREFIX + 1)
            if not TM42.isTrailCompleted(modData, sequenceID) then
                return sequenceID
            end
        end
    end
    return nil
end

function TM42.clearTrailLock(modData)
    if not modData then
        return
    end
    local completed = TM42.ensureCompletedTable(modData)
    for key in pairs(completed) do
        if TM42.isTrailLockKey(key) then
            completed[key] = nil
        end
    end
end

function TM42.setTrailLock(modData, sequenceID)
    if not modData or not sequenceID then
        return
    end
    TM42.clearTrailLock(modData)
    TM42.ensureCompletedTable(modData)[TRAIL_LOCK_PREFIX .. tostring(sequenceID)] = true
end

-- Abandonar a missao de trilha libera o jogador para escolher outra trilha.
function TM42.releaseTrailLockOnAbandon(modData, mission)
    if TM42.isProfessionMission(mission) then
        TM42.clearTrailLock(modData)
    end
end

-- Missoes concluidas de verdade (sem a chave reservada da trilha).
function TM42.countCompletedMissions(modData)
    local total = 0
    if not modData then
        return total
    end
    for key, value in pairs(TM42.ensureCompletedTable(modData) or {}) do
        if value == true and not TM42.isTrailLockKey(key) then
            total = total + 1
        end
    end
    return total
end

-- Quantas missoes ativas ocupam os slots comuns/temporada e quantas ocupam o espaco da trilha.
function TM42.getActiveSlotUsage(modData)
    local normal, trail = 0, 0
    for _, mission in ipairs(TM42.getActiveMissions(modData)) do
        if TM42.isProfessionMission(mission) then
            trail = trail + 1
        else
            normal = normal + 1
        end
    end
    return normal, trail
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getMissionAcceptBlockReason(modData, mission)
    if not modData or not mission then
        return "invalid"
    end

    TM42.normalizeActiveMissionSlots(modData)

    if TM42.isMissionActive(mission.id, modData) then
        return "slot"
    end

    if mission.isOneTime and TM42.isMissionCompleted(modData, mission.id) then
        return "done"
    end

    if TM42.isMissionCoolingDown(modData, mission) then
        return "cooldown"
    end

    if not TM42.isMissionUnlocked(modData, mission) then
        return "locked"
    end

    local normalCount, trailCount = TM42.getActiveSlotUsage(modData)
    if TM42.isProfessionMission(mission) then
        -- Trilha de profissao: espaco proprio (1 por vez) e uma trilha escolhida por vez.
        if trailCount >= 1 then
            return "trail_slot"
        end
        local lock = TM42.getTrailLock(modData)
        if lock and lock ~= mission.sequenceID then
            return "trail_locked"
        end
    elseif normalCount >= TM42.getMaxActiveMissions() then
        return "slot"
    end

    return nil
end

-- Verifica uma condicao e devolve true/false para controlar a regra da missao.
function TM42.canAcceptMission(modData, mission)
    return TM42.getMissionAcceptBlockReason(modData, mission) == nil
end

-- Verifica uma condicao e devolve true/false para controlar a regra da missao.
function TM42.hasMissionOpenSlot(modData, mission)
    if not modData then
        return true
    end

    TM42.normalizeActiveMissionSlots(modData)
    local normalCount, trailCount = TM42.getActiveSlotUsage(modData)
    if mission and TM42.isProfessionMission(mission) then
        return trailCount < 1
    end
    return normalCount < TM42.getMaxActiveMissions()
end

-- Remove ou limpa estado temporario/permanente ligado as missoes.
function TM42.clearMissionStateForMission(modData, mission)
    if not modData or not mission then
        return
    end

    local slotDef = getMissionSlotDefInternal(modData, mission)
    if not slotDef then
        return
    end

    clearSlotState(modData, slotDef)
    TM42.normalizeActiveMissionSlots(modData)
end

-- Marca a emboscada como concluida no estado local (usado no modo solo).
function TM42.markAmbushComplete(modData, mission)
    local slot = modData and mission and getMissionSlotDefInternal(modData, mission) or nil
    if slot then
        setSlotValue(modData, slot, "progress", 1)
        return true
    end
    return false
end

-- Atualiza listas, cache, UI ou registro de missoes com os dados atuais.
function TM42.updatePassiveProgress(player, mission, modData)
    if not player or not mission or not modData then
        return
    end

    if mission.type == "reach" then
        local gotoSlot = getMissionSlotDefInternal(modData, mission)
        -- Emboscada: chegar no ponto so inicia a contagem; quem conclui e a morte dos zumbis.
        if gotoSlot and not TM42.isAmbushMission(mission)
            and (tonumber(getSlotValue(modData, gotoSlot, "progress")) or 0) < 1
            and TM42.isPlayerAtGotoTarget(player, mission) then
            setSlotValue(modData, gotoSlot, "progress", 1)
        end
        return
    end

    if mission.type ~= "walk" and mission.type ~= "refill" then
        return
    end

    local slotDef = getMissionSlotDefInternal(modData, mission)
    if not slotDef then
        return
    end

    local currentX = player:getX()
    local currentY = player:getY()
    local lastX = getSlotValue(modData, slotDef, "lastX")
    local lastY = getSlotValue(modData, slotDef, "lastY")

    if lastX and lastY and not player:getVehicle() then
        local dx = currentX - lastX
        local dy = currentY - lastY
        local distance = math.sqrt((dx * dx) + (dy * dy))

        if distance > 0 and distance < 10 then
            local currentProgress = tonumber(getSlotValue(modData, slotDef, "progress")) or 0
            local targetDistance = mission.type == "refill" and getMissionProgressTarget(mission, "distance") or getMissionProgressTarget(mission)
            setSlotValue(modData, slotDef, "progress", clampProgressToTarget(currentProgress + distance, targetDistance))
        end
    end

    setSlotValue(modData, slotDef, "lastX", currentX)
    setSlotValue(modData, slotDef, "lastY", currentY)
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getRefillMissionProgress(player, mission, modData)
    if not player or not mission then
        return 0, mission and mission.targetKills or 0, 0, mission and mission.targetDistance or 0
    end

    modData = modData or TM42.getModData(player)
    if not modData then
        return 0, mission.targetKills or 0, 0, mission.targetDistance or 0
    end

    local slotDef = getMissionSlotDefInternal(modData, mission)
    if not slotDef then
        return 0, mission.targetKills or mission.targetCount or 0, 0, mission.targetDistance or 0
    end
    local startKills = tonumber(getSlotValue(modData, slotDef, "startKills")) or 0
    local savedKills = tonumber(getSlotValue(modData, slotDef, "killProgress")) or 0
    local killProgress = clampProgressToTarget(math.max(savedKills, (player:getZombieKills() or 0) - startKills), getMissionProgressTarget(mission, "kills"))
    setSlotValue(modData, slotDef, "killProgress", killProgress)
    local distanceProgress = clampProgressToTarget(slotDef and tonumber(getSlotValue(modData, slotDef, "progress")) or 0, getMissionProgressTarget(mission, "distance"))

    return killProgress, mission.targetKills or mission.targetCount or 0, distanceProgress, mission.targetDistance or 0
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getMissionProgressValue(player, mission, modData)
    if not player or not mission then
        return 0
    end

    modData = modData or TM42.getModData(player)
    if not modData then
        return 0
    end

    local slotDef = getMissionSlotDefInternal(modData, mission)

    if mission.type == "kill" then
        if not slotDef then return 0 end
        local startKills = tonumber(getSlotValue(modData, slotDef, "startKills")) or 0
        local savedProgress = tonumber(getSlotValue(modData, slotDef, "progress")) or 0
        local progress = clampProgressToTarget(math.max(savedProgress, (player:getZombieKills() or 0) - startKills), getMissionProgressTarget(mission))
        setSlotValue(modData, slotDef, "progress", progress)
        return progress
    end

    if mission.type == "walk" then
        local progress = slotDef and tonumber(getSlotValue(modData, slotDef, "progress")) or 0
        return clampProgressToTarget(progress, getMissionProgressTarget(mission))
    end

    if mission.type == "gather" then
        local owned
        if TM42.missionAcceptsVariants and TM42.countInventoryItemsByType then
            -- Itens de cor/lado diferentes mas mesmo nome (ex.: relogio digital) contam juntos (salvo item exato).
            local variants = TM42.missionAcceptsVariants(mission)
            if mission.consumeRequiredItems == true then
                -- Missao que consome: so conta o que pode ser entregue (nada vestido, nada com conteudo).
                owned = TM42.countInventoryItemsByType(player, mission.requiredItem, variants, false)
            else
                -- Conta pelo mesmo criterio da entrega (ignora comida podre); a contagem simples do jogo
                -- (getItemCount) nao distingue comida estragada.
                owned = TM42.countInventoryItemsByType(player, mission.requiredItem, variants, true)
            end
        else
            owned = getInventoryCount(player:getInventory(), mission.requiredItem, false)
        end
        return clampProgressToTarget(owned, getMissionProgressTarget(mission))
    end

    if mission.type == "survive" then
        local survivedHours = math.max(0, player:getHoursSurvived() or 0)
        local startHours = slotDef and tonumber(getSlotValue(modData, slotDef, "startHours")) or 0
        local savedProgress = slotDef and tonumber(getSlotValue(modData, slotDef, "progress")) or 0
        local progress = clampProgressToTarget(math.max(savedProgress, (survivedHours - startHours) / 24), getMissionProgressTarget(mission))
        if slotDef then setSlotValue(modData, slotDef, "progress", progress) end
        return progress
    end

    if mission.type == "refill" then
        local kills = TM42.getRefillMissionProgress(player, mission, modData)
        return kills
    end

    local progress = slotDef and tonumber(getSlotValue(modData, slotDef, "progress")) or 0
    return clampProgressToTarget(progress, getMissionProgressTarget(mission))
end

-- Verifica uma condicao e devolve true/false para controlar a regra da missao.
function TM42.isMissionReady(player, mission, modData)
    local pendingClaims = modData and modData[TM42.Keys.pendingRewardClaims] or nil
    if mission and type(pendingClaims) == "table" and pendingClaims[mission.id] == true then
        return true
    end

    if mission and mission.type == "refill" then
        local kills, targetKills, distance, targetDistance = TM42.getRefillMissionProgress(player, mission, modData)
        return kills + 0.001 >= targetKills and distance + 0.001 >= targetDistance
    end

    return TM42.getMissionProgressValue(player, mission, modData) + 0.001 >= (mission.targetCount or 0)
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getMissionProgressRatio(player, mission, modData)
    if not mission then
        return 0
    end

    if mission.type == "refill" then
        local kills, targetKills, distance, targetDistance = TM42.getRefillMissionProgress(player, mission, modData)
        local killRatio = targetKills > 0 and kills / targetKills or 0
        if targetDistance <= 0 then
            return clamp(killRatio, 0, 1)
        end
        local distanceRatio = targetDistance > 0 and distance / targetDistance or 0
        return clamp(math.min(killRatio, distanceRatio), 0, 1)
    end

    if not mission.targetCount or mission.targetCount <= 0 then
        return 0
    end

    local ratio = TM42.getMissionProgressValue(player, mission, modData) / mission.targetCount
    return clamp(ratio, 0, 1)
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.findScriptItem(fullType)
    if not fullType then
        return nil
    end

    local manager = getScriptManagerSafe()
    if not manager or not manager.FindItem then
        return nil
    end

    return manager:FindItem(fullType)
end

-- Verifica uma condicao e devolve true/false para controlar a regra da missao.
function TM42.isValidItemType(fullType)
    return TM42.findScriptItem(fullType) ~= nil
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getRewardPool(poolId)
    if not poolId then
        return nil
    end

    return TM42.RewardPools[poolId]
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getRewardPoolItems(poolId)
    local pool = TM42.getRewardPool(poolId)
    if not pool or type(pool.items) ~= "table" then
        return {}
    end

    local validItems = {}
    for _, entry in ipairs(pool.items) do
        local itemType = entry
        local weight = 1
        if type(entry) == "table" then
            itemType = entry.type or entry.item
            weight = math.max(1, tonumber(entry.weight) or 1)
        end

        if TM42.isValidItemType(itemType) then
            validItems[#validItems + 1] = {
                type = itemType,
                weight = weight
            }
        end
    end

    return validItems
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getItemDisplayName(fullType)
    if not fullType then
        return "???"
    end

    local scriptItem = TM42.findScriptItem(fullType)
    if not scriptItem then
        return tostring(fullType)
    end

    local displayName = scriptItem:getDisplayName()
    return getTextOrNull(displayName) or displayName or tostring(fullType)
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getMissionRewards(mission)
    local rewards = (mission and mission.rewards) or {}
    if #rewards == 0 then
        return rewards
    end

    local validRewards = {}
    for _, reward in ipairs(rewards) do
        local poolItems = reward and reward.pool and TM42.getRewardPoolItems(reward.pool) or nil
        if reward and reward.type and TM42.isValidItemType(reward.type) then
            validRewards[#validRewards + 1] = reward
        elseif reward and reward.pool and poolItems and #poolItems > 0 then
            validRewards[#validRewards + 1] = reward
        end
    end

    return validRewards
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.resolveTextValue(value, fallback)
    if value == nil then
        return fallback or ""
    end

    if type(value) ~= "string" then
        return tostring(value)
    end

    local translated = getTextOrNull and getTextOrNull(value) or nil
    if translated and translated ~= "" then
        return translated
    end

    return value
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getRewardDisplayName(reward)
    if not reward then
        return "???"
    end

    if reward.label ~= nil then
        return TM42.resolveTextValue(reward.label, "???")
    end

    if reward.type then
        return TM42.getItemDisplayName(reward.type)
    end

    if reward.pool then
        local pool = TM42.getRewardPool(reward.pool)
        if pool and pool.label then
            return TM42.resolveTextValue(pool.label, tostring(reward.pool))
        end
    end

    return "???"
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.resolveRewardItemType(reward)
    if not reward then
        return nil
    end

    if reward.type and TM42.isValidItemType(reward.type) then
        return reward.type
    end

    if not reward.pool then
        return nil
    end

    local items = TM42.getRewardPoolItems(reward.pool)
    if #items == 0 then
        return nil
    end

    local totalWeight = 0
    for _, item in ipairs(items) do
        totalWeight = totalWeight + (tonumber(item.weight) or 1)
    end

    local roll = ZombRand and ZombRand(totalWeight) or (math.random(1, totalWeight) - 1)
    local cursor = 0
    for _, item in ipairs(items) do
        cursor = cursor + (tonumber(item.weight) or 1)
        if roll < cursor then
            return item.type
        end
    end

    return items[#items].type
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.resolveMissionRewards(mission)
    local resolvedRewards = {}
    for _, reward in ipairs(TM42.getMissionRewards(mission)) do
        local itemType = TM42.resolveRewardItemType(reward)
        if itemType then
            resolvedRewards[#resolvedRewards + 1] = {
                type = itemType,
                count = math.max(1, tonumber(reward.count) or 1)
            }
        end
    end

    return resolvedRewards
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getMissionTitle(mission)
    return TM42.resolveTextValue(mission and mission.title or nil, "")
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getMissionDescription(mission)
    return TM42.resolveTextValue(mission and mission.description or nil, "")
end

-- Anotacao narrativa da missao (diario, carta, bilhete); vazio quando nao existe.
function TM42.getMissionStory(mission)
    if not mission or not mission.story then
        return ""
    end
    return TM42.resolveTextValue(mission.story, "")
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getMissionLetter(mission)
    if not mission then
        return getTextOrNull("IGUI_TM42_Marker_Default") or "M"
    end

    local typeData = TM42.getMissionTypeData(mission.type)
    return mission.letter or typeData.fallbackLetter or "M"
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getPanelMarkerLetter()
    return TM42.getHotkeyName()
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getHotkeyCode()
    local core = getCore and getCore() or nil
    if core and TM42.KeybindName then
        local ok, code = pcall(function()
            return core:getKey(TM42.KeybindName)
        end)
        if ok then
            code = tonumber(code)
            if code ~= nil then
                return code
            end
        end
    end

    return TM42.DefaultHotkeyCode or keyboardCode("KEY_G", 0)
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getHotkeyName()
    local code = TM42.getHotkeyCode()
    if not code or code == 0 then
        return getTextOrNull("UI_optionscreen_bindingUnassigned") or "Unassigned"
    end

    if getKeyName then
        local keyName = getKeyName(code)
        if keyName and keyName ~= "" then
            return keyName
        end
    end

    return "G"
end

-- Verifica uma condicao e devolve true/false para controlar a regra da missao.
function TM42.isHotkeyKey(key)
    if key == nil then
        return false
    end

    local core = getCore and getCore() or nil
    if core and TM42.KeybindName then
        local ok, matches = pcall(function()
            return core:isKey(TM42.KeybindName, key)
        end)
        if ok and matches then
            return true
        end
    end

    local hotkeyCode = TM42.getHotkeyCode()
    return hotkeyCode ~= nil and hotkeyCode > 0 and key == hotkeyCode
end

-- Verifica uma condicao e devolve true/false para controlar a regra da missao.
function TM42.shouldShowHudIcon()
    return getSandboxBool("ShowHudIcon", true)
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getHudIconTexture()
    if not getTexture then
        return nil
    end

    if TM42.CustomHudIconTexturePath then
        local customTexture = getTexture(TM42.CustomHudIconTexturePath)
        if customTexture then
            return customTexture
        end
    end

    for _, textureName in ipairs(TM42.DefaultHudIconTextures) do
        local texture = getTexture(textureName)
        if texture then
            return texture
        end
    end

    return nil
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getMissionTargetText(mission)
    if not mission then
        return ""
    end

    local typeData = TM42.getMissionTypeData(mission.type)
    if mission.type == "reach" then
        return getText(typeData.targetTextKey)
    end

    if mission.type == "gather" then
        return getText(typeData.targetTextKey, mission.targetCount, TM42.getItemDisplayName(mission.requiredItem))
    end

    if mission.type == "refill" then
        if (mission.targetDistance or 0) <= 0 then
            return getText("IGUI_TM42_Target_Kill", mission.targetKills or mission.targetCount or 0)
        end
        return getText(typeData.targetTextKey, mission.targetKills or mission.targetCount or 0, mission.targetDistance or 0)
    end

    return getText(typeData.targetTextKey, mission.targetCount)
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getMissionProgressDisplay(player, mission, modData)
    if not mission then
        return "0", "0"
    end

    local typeData = TM42.getMissionTypeData(mission.type)
    local decimals = typeData.displayDecimals or 0
    local current = TM42.getMissionProgressValue(player, mission, modData)

    return formatNumber(current, decimals), formatNumber(mission.targetCount or 0, decimals)
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getMissionProgressText(player, mission, modData)
    if not mission then
        return ""
    end

    local typeData = TM42.getMissionTypeData(mission.type)
    local current, target = TM42.getMissionProgressDisplay(player, mission, modData)

    if mission.type == "gather" then
        return getText(typeData.progressTextKey, current, target, TM42.getItemDisplayName(mission.requiredItem))
    end

    if mission.type == "refill" then
        local kills, targetKills, distance, targetDistance = TM42.getRefillMissionProgress(player, mission, modData)
        if targetDistance <= 0 then
            return getText("IGUI_TM42_Progress_Kill", formatNumber(kills, 0), formatNumber(targetKills, 0))
        end
        return getText(
            typeData.progressTextKey,
            formatNumber(kills, 0),
            formatNumber(targetKills, 0),
            formatNumber(distance, 0),
            formatNumber(targetDistance, 0)
        )
    end

    return getText(typeData.progressTextKey, current, target)
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getMissionRewardText(mission, itemsOnly)
    local rewards = TM42.getMissionRewards(mission)
    local coins = (itemsOnly ~= true) and math.max(0, math.floor(tonumber(mission and mission.coins) or 0)) or 0
    local xpText = (itemsOnly ~= true and TM42.getXpRewardText) and TM42.getXpRewardText(mission) or nil
    if #rewards == 0 and coins == 0 and not xpText then
        return "-"
    end

    local parts = {}
    for _, reward in ipairs(rewards) do
        local itemName = TM42.getRewardDisplayName(reward)
        local count = reward.count or 1

        if count > 1 then
            parts[#parts + 1] = getText("IGUI_TM42_Reward_Count", count, itemName)
        else
            parts[#parts + 1] = itemName
        end
    end

    if coins > 0 then
        local unit = getTextOrNull and getTextOrNull("IGUI_TM42_UI_Coins_Unit") or nil
        parts[#parts + 1] = (TM42.formatCoins and TM42.formatCoins(coins) or tostring(coins)) .. " " .. (unit or "coins")
    end

    if xpText then
        parts[#parts + 1] = xpText
    end

    return table.concat(parts, ", ")
end

-- Adiciona uma entrada ao estado, lista, UI ou inventario relacionado a missao.
local function appendHistoryKey(keys, seen, value, prefix, addRaw)
    if value == nil then
        return
    end

    local text = tostring(value)
    if text == "" or text == "0" or text == "-1" then
        return
    end

    -- Adiciona uma entrada ao estado, lista, UI ou inventario relacionado a missao.
    local function push(candidate)
        if candidate and candidate ~= "" and not seen[candidate] then
            seen[candidate] = true
            keys[#keys + 1] = candidate
        end
    end

    if prefix and prefix ~= "" then
        push(prefix .. ":" .. text)
    end

    if addRaw then
        push(text)
    end
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getHistoryKeyCandidates(player)
    local keys = {}
    local seen = {}

    if not player then
        keys[1] = "player"
        return keys
    end

    local steamID = player.getSteamID and player:getSteamID() or nil
    appendHistoryKey(keys, seen, steamID, "steam", true)

    if #keys == 0 and isClient() and player.isLocalPlayer and player:isLocalPlayer() and getCurrentUserSteamID then
        appendHistoryKey(keys, seen, getCurrentUserSteamID(), "steam", true)
    end

    local username = player.getUsername and player:getUsername() or nil
    appendHistoryKey(keys, seen, username, "user", true)

    local displayName = player.getDisplayName and player:getDisplayName() or nil
    appendHistoryKey(keys, seen, displayName, "display", true)

    local onlineID = player.getOnlineID and player:getOnlineID() or nil
    appendHistoryKey(keys, seen, onlineID, "online", false)

    if #keys == 0 then
        keys[1] = "player"
    end

    return keys
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.resolveHistoryKey(globalHistory, player)
    local keys = TM42.getHistoryKeyCandidates(player)
    local primaryKey = keys[1] or "player"

    if type(globalHistory) ~= "table" then
        return primaryKey, nil
    end

    if globalHistory[primaryKey] ~= nil then
        return primaryKey, globalHistory[primaryKey]
    end

    for index = 2, #keys do
        local legacyKey = keys[index]
        if legacyKey and globalHistory[legacyKey] ~= nil then
            local legacyRecord = globalHistory[legacyKey]
            globalHistory[primaryKey] = legacyRecord
            globalHistory[legacyKey] = nil
            print("TM42: migrated mission history from " .. tostring(legacyKey) .. " to " .. tostring(primaryKey))
            return primaryKey, legacyRecord
        end
    end

    return primaryKey, nil
end

-- Retorna ou resolve o dado usado pelo sistema de missoes.
function TM42.getHistoryKey(player)
    local keys = TM42.getHistoryKeyCandidates(player)
    return keys[1] or "player"
end

TM42.rebuildMissionRegistry(true)
