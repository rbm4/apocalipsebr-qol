

local AmmoMakerJobs = require("ApocalipseBR_BPLib").Jobs.forMod("ammomaker");

--init loot

local table_insert = table.insert;

local ammoPartsRegularLocations = {};
local ammoPartsRegularTypes = {};

local ammoPartsShotgunLocations = {};
local ammoPartsShotgunTypes = {};

local ammoPartsBoxLocations = {};
local ammoPartsBoxTypes = {};

local ammoPartsBoxShotgunLocations = {};
local ammoPartsBoxShotgunTypes = {};

local ammoPartsOldLocations = {};
local ammoPartsOldTypes = {};

local ammoPartsBagLocations = {};
local ammoPartsBagTypes = {};

local ammoPartsMilLocations = {};
local ammoPartsMilTypes = {};

local magazineLocations = {};
local magazineTypes = {};

local function getAmmoPartsRegularTypes()

    local ammoPartsRegularTypesTemp = {};

    for partType, partData in pairs(ammoMakerAmmoPartsActive) do

        if ammoMakerAmmoParts[partType].partCat ~= "Grenade" and ammoMakerAmmoParts[partType].partClass ~= "Primer" then
            table_insert(ammoPartsRegularTypesTemp, partType);
        end

        if ammoMakerAmmoParts[partType].partClass == "Primer" and SandboxVars.ammomakerOptions.Primers == true then
            table_insert(ammoPartsRegularTypesTemp, partType);
        end

    end

    return ammoPartsRegularTypesTemp

end

local function getAmmoPartsShotgunTypes()

    local ammoPartsShotgunTypesTemp = {};

    for partType, partData in pairs(ammoMakerAmmoPartsActive) do

        if ammoMakerAmmoParts[partType].partCat == "Shotgun" then
            table_insert(ammoPartsShotgunTypesTemp, partType);
        end

    end

    return ammoPartsShotgunTypesTemp

end

local function getAmmoPartsBoxTypes()

    local ammoPartsBoxTypesTemp = {};

    for partType, partData in pairs(ammoMakerAmmoPartsActive) do

        if ammoMakerAmmoParts[partType].boxType and ammoMakerAmmoParts[partType].partClass ~= "Primer" then
            table_insert(ammoPartsBoxTypesTemp, ammoMakerAmmoParts[partType].boxType);
        end

        if ammoMakerAmmoParts[partType].boxType and ammoMakerAmmoParts[partType].partClass == "Primer" and SandboxVars.ammomakerOptions.Primers == true then
            table_insert(ammoPartsBoxTypesTemp, ammoMakerAmmoParts[partType].boxType);
        end

    end

    return ammoPartsBoxTypesTemp

end

local function getAmmoPartsBoxShotgunTypes()

    local ammoPartsBoxShotgunTypesTemp = {};

    for partType, partData in pairs(ammoMakerAmmoPartsActive) do

        if ammoMakerAmmoParts[partType].partCat == "Shotgun" then
            table_insert(ammoPartsBoxShotgunTypesTemp, ammoMakerAmmoParts[partType].boxType);
        end

    end

    return ammoPartsBoxShotgunTypesTemp

end

local function getAmmoPartsOldTypes()

    local ammoPartsOldTypesTemp = {};

    for partType, partData in pairs(ammoMakerAmmoPartsActive) do

        if ammoMakerAmmoParts[partType].partOld then
            table_insert(ammoPartsOldTypesTemp, ammoMakerAmmoParts[partType].partOld);
        end

    end

    return ammoPartsOldTypesTemp

end

local function getAmmoPartsBagTypes()

    local ammoPartsBagTypesTemp = {};

    for partType, partData in pairs(ammoMakerAmmoPartsActive) do

        if ammoMakerAmmoParts[partType].bagType then
            table_insert(ammoPartsBagTypesTemp, ammoMakerAmmoParts[partType].bagType);
        end

    end

    return ammoPartsBagTypesTemp

end

local function getAmmoPartsMilTypes()

    local ammoPartsMilTypesTemp = {};

    for partType, partData in pairs(ammoMakerAmmoPartsActive) do

        if ammoMakerAmmoParts[partType].partCat == "Grenade" then
            table_insert(ammoPartsMilTypesTemp, partType);
        end

    end

    return ammoPartsMilTypesTemp

end

local function initLoot()

    --regular ammo parts
    ammoPartsRegularLocations = {

        ["gunstorage"] = {
            containers = {
                ["militarycrate"]   = true,
                ["militarylocker"]  = true,
                ["locker"]          = true,
                ["cardboardbox"]    = true,
            },
            rolls   = SandboxVars.ammomakerOptions.RollsRegularGunstorage,
            chance  = SandboxVars.ammomakerOptions.ChanceRegularGunstorage,
            max     = SandboxVars.ammomakerOptions.MaxRegularGunstorage
        },

        ["gunstore"] = {
            containers = {
                ["metal_shelves"]   = true,
                ["militarylocker"]  = true,
                ["locker"]          = true,
                ["cardboardbox"]    = true,
            },
            rolls   = SandboxVars.ammomakerOptions.RollsRegularGunstore,
            chance  = SandboxVars.ammomakerOptions.ChanceRegularGunstore,
            max     = SandboxVars.ammomakerOptions.MaxRegularGunstore
        },

        ["gunstorestorage"] = {
            containers = {
                ["militarylocker"]  = true,
                ["locker"]          = true,
                ["cardboardbox"]    = true,
            },
            rolls   = SandboxVars.ammomakerOptions.RollsRegularGunstorestorage,
            chance  = SandboxVars.ammomakerOptions.ChanceRegularGunstorestorage,
            max     = SandboxVars.ammomakerOptions.MaxRegularGunstorestorage
        },

        ["policearchive"] = {
            containers = {
                ["metal_shelves"]   = true,
            },
            rolls   = SandboxVars.ammomakerOptions.RollsRegularPolicearchive,
            chance  = SandboxVars.ammomakerOptions.ChanceRegularPolicearchive,
            max     = SandboxVars.ammomakerOptions.MaxRegularPolicearchive
        },

        ["policegunstorage"] = {
            containers = {
                ["metal_shelves"]   = true,
                ["militarylocker"]  = true,
                ["locker"]          = true,
            },
            rolls   = SandboxVars.ammomakerOptions.RollsRegularPolicegunstorage,
            chance  = SandboxVars.ammomakerOptions.ChanceRegularPolicegunstorage,
            max     = SandboxVars.ammomakerOptions.MaxRegularPolicegunstorage
        },

        ["SafehouseLoot"] = {
            containers = {
                ["crate"]           = true,
                ["metal_shelves"]   = true,
            },
            rolls   = SandboxVars.ammomakerOptions.RollsRegularSafehouseLoot,
            chance  = SandboxVars.ammomakerOptions.ChanceRegularSafehouseLoot,
            max     = SandboxVars.ammomakerOptions.MaxRegularSafehouseLoot
        },

        ["SafehouseLoot_Late"] = {
            containers = {
                ["crate"]           = true,
                ["metal_shelves"]   = true,
            },
            rolls   = SandboxVars.ammomakerOptions.RollsRegularSafehouseLootLate,
            chance  = SandboxVars.ammomakerOptions.ChanceRegularSafehouseLootLate,
            max     = SandboxVars.ammomakerOptions.MaxRegularSafehouseLootLate
        },

        ["SafehouseLoot_Mid"] = {
            containers = {
                ["crate"]           = true,
                ["metal_shelves"]   = true,
            },
            rolls   = SandboxVars.ammomakerOptions.RollsRegularSafehouseLootMid,
            chance  = SandboxVars.ammomakerOptions.ChanceRegularSafehouseLootMid,
            max     = SandboxVars.ammomakerOptions.MaxRegularSafehouseLootMid
        },

    };

    ammoPartsRegularTypes = getAmmoPartsRegularTypes();

    --shotgun ammo parts
    ammoPartsShotgunLocations = {

        ["outdoorsupply"] = {
            containers = {
                ["displaycase"]     = true,
            },
            rolls   = SandboxVars.ammomakerOptions.RollsRegularOutdoorsupply,
            chance  = SandboxVars.ammomakerOptions.ChanceRegularOutdoorsupply,
            max     = SandboxVars.ammomakerOptions.MaxRegularOutdoorsupply
        },

    };

    ammoPartsShotgunTypes = getAmmoPartsShotgunTypes();

    --boxed ammo parts
    ammoPartsBoxLocations = {

        ["gunstorage"] = {
            containers = {
                ["militarycrate"]   = true,
                ["militarylocker"]  = true,
                ["locker"]          = true,
            },
            rolls   = SandboxVars.ammomakerOptions.RollsBoxGunstorage,
            chance  = SandboxVars.ammomakerOptions.ChanceBoxGunstorage,
            max     = SandboxVars.ammomakerOptions.MaxBoxGunstorage
        },

        ["gunstore"] = {
            containers = {
                ["counter"]         = true,
                ["metal_shelves"]   = true,
                ["militarycrate"]   = true,
                ["militarylocker"]  = true,
                ["locker"]          = true,
                ["cardboardbox"]    = true,
            },
            rolls   = SandboxVars.ammomakerOptions.RollsBoxGunstore,
            chance  = SandboxVars.ammomakerOptions.ChanceBoxGunstore,
            max     = SandboxVars.ammomakerOptions.MaxBoxGunstore
        },

        ["gunstorestorage"] = {
            containers = {
                ["militarycrate"]   = true,
                ["militarylocker"]  = true,
                ["locker"]          = true,
            },
            rolls   = SandboxVars.ammomakerOptions.RollsBoxGunstorestorage,
            chance  = SandboxVars.ammomakerOptions.ChanceBoxGunstorestorage,
            max     = SandboxVars.ammomakerOptions.MaxBoxGunstorestorage
        },

    };

    ammoPartsBoxTypes = getAmmoPartsBoxTypes();

    --boxed shotgun ammo parts
    ammoPartsBoxShotgunLocations = {

        ["outdoorsupply"] = {
            containers = {
                ["displaycase"]     = true,
            },
            rolls   = SandboxVars.ammomakerOptions.RollsBoxOutdoorsupply,
            chance  = SandboxVars.ammomakerOptions.ChanceBoxOutdoorsupply,
            max     = SandboxVars.ammomakerOptions.MaxBoxOutdoorsupply
        },

    };

    ammoPartsBoxShotgunTypes = getAmmoPartsBoxShotgunTypes();

    --old ammo parts
    ammoPartsOldLocations = {

        ["armytent"] = {
            containers = {
                ["locker"]    = true,
            },
            rolls   = SandboxVars.ammomakerOptions.RollsOldArmytent,
            chance  = SandboxVars.ammomakerOptions.ChanceOldArmytent,
            max     = SandboxVars.ammomakerOptions.MaxOldArmytent
        },

        ["gunstorage"] = {
            containers = {
                ["cardboardbox"]    = true,
            },
            rolls   = SandboxVars.ammomakerOptions.RollsOldGunstorage,
            chance  = SandboxVars.ammomakerOptions.ChanceOldGunstorage,
            max     = SandboxVars.ammomakerOptions.MaxOldGunstorage
        },

        ["gunstorestorage"] = {
            containers = {
                ["cardboardbox"]    = true,
            },
            rolls   = SandboxVars.ammomakerOptions.RollsOldGunstorestorage,
            chance  = SandboxVars.ammomakerOptions.ChanceOldGunstorestorage,
            max     = SandboxVars.ammomakerOptions.MaxOldGunstorestorage
        },

        ["policearchive"] = {
            containers = {
                ["metal_shelves"]   = true,
            },
            rolls   = SandboxVars.ammomakerOptions.RollsOldPolicearchive,
            chance  = SandboxVars.ammomakerOptions.ChanceOldPolicearchive,
            max     = SandboxVars.ammomakerOptions.MaxOldPolicearchive
        },

        ["policegunstorage"] = {
            containers = {
                ["metal_shelves"]   = true,
                ["militarylocker"]  = true,
                ["locker"] = true,
            },
            rolls   = SandboxVars.ammomakerOptions.RollsOldPolicegunstorage,
            chance  = SandboxVars.ammomakerOptions.ChanceOldPolicegunstorage,
            max     = SandboxVars.ammomakerOptions.MaxOldPolicegunstorage
        },

    };

    ammoPartsOldTypes = getAmmoPartsOldTypes();

    --bagged ammo parts
    ammoPartsBagLocations = {

        ["gunstorage"] = {
            containers = {
                ["cardboardbox"]    = true,
            },
            rolls   = SandboxVars.ammomakerOptions.RollsBagGunstorage,
            chance  = SandboxVars.ammomakerOptions.ChanceBagGunstorage,
            max     = SandboxVars.ammomakerOptions.MaxBagGunstorage
        },

        ["gunstorestorage"] = {
            containers = {
                ["cardboardbox"]    = true,
            },
            rolls   = SandboxVars.ammomakerOptions.RollsBagGunstorestorage,
            chance  = SandboxVars.ammomakerOptions.ChanceBagGunstorestorage,
            max     = SandboxVars.ammomakerOptions.MaxBagGunstorestorage
        },

        ["policearchive"] = {
            containers = {
                ["metal_shelves"]   = true,
            },
            rolls   = SandboxVars.ammomakerOptions.RollsBagPolicearchive,
            chance  = SandboxVars.ammomakerOptions.ChanceBagPolicearchive,
            max     = SandboxVars.ammomakerOptions.MaxBagPolicearchive
        },

        ["policegunstorage"] = {
            containers = {
                ["metal_shelves"]   = true,
                ["militarylocker"]  = true,
                ["locker"] = true,
            },
            rolls   = SandboxVars.ammomakerOptions.RollsBagPolicegunstorage,
            chance  = SandboxVars.ammomakerOptions.ChanceBagPolicegunstorage,
            max     = SandboxVars.ammomakerOptions.MaxBagPolicegunstorage
        },

    };

    ammoPartsBagTypes = getAmmoPartsBagTypes();

    --military ammo parts
    ammoPartsMilLocations = {

        ["armystorage"] = {
            containers = {
                ["metal_shelves"]   = true,
                ["militarycrate"]   = true,
                ["militarylocker"]  = true,
            },
            rolls   = SandboxVars.ammomakerOptions.RollsMilitaryArmystorage,
            chance  = SandboxVars.ammomakerOptions.ChanceMilitaryArmystorage,
            max     = SandboxVars.ammomakerOptions.MaxMilitaryArmystorage
        },

        ["armysurplus"] = {
            containers = {
                ["locker"] = true,
                ["metal_shelves"]   = true,
                ["militarycrate"]   = true,
                ["militarylocker"]  = true,
            },
            rolls   = SandboxVars.ammomakerOptions.RollsMilitaryArmysurplus,
            chance  = SandboxVars.ammomakerOptions.ChanceMilitaryArmysurplus,
            max     = SandboxVars.ammomakerOptions.MaxMilitaryArmysurplus
        },

    };

    ammoPartsMilTypes = getAmmoPartsMilTypes();

    --ammo world magazines
    magazineLocations = {

        ["all"] = {
            containers = {
                ["shelvesmag"]      = true,
            },
            rolls   = 1,
            chance  = 3,
            max     = 1
        },

        ["armytent"] = {
            containers = {
                ["locker"]          = true,
            },
            rolls   = 1,
            chance  = 3,
            max     = 1
        },

        ["conveniencestore"] = {
            containers = {
                ["shelvesmag"]      = true,
            },
            rolls   = 1,
            chance  = 3,
            max     = 1
        },

        ["cornerstore"] = {
            containers = {
                ["shelvesmag"]      = true,
            },
            rolls   = 1,
            chance  = 3,
            max     = 1
        },

        ["cornerstorecounter"] = {
            containers = {
                ["shelvesmag"]      = true,
            },
            rolls   = 1,
            chance  = 3,
            max     = 1
        },

        ["fossoil"] = {
            containers = {
                ["shelvesmag"]      = true,
            },
            rolls   = 1,
            chance  = 4,
            max     = 1
        },

        ["gas2go"] = {
            containers = {
                ["shelvesmag"]      = true,
            },
            rolls   = 1,
            chance  = 4,
            max     = 1
        },

        ["gasstore"] = {
            containers = {
                ["shelvesmag"]      = true,
            },
            rolls   = 1,
            chance  = 4,
            max     = 1
        },

        ["gigamart"] = {
            containers = {
                ["shelvesmag"]      = true,
            },
            rolls   = 1,
            chance  = 2,
            max     = 1
        },

        ["grocery"] = {
            containers = {
                ["shelvesmag"]      = true,
            },
            rolls   = 1,
            chance  = 4,
            max     = 1
        },

        ["gunstore"] = {
            containers = {
                ["shelvesmag"]      = true,
            },
            rolls   = 2,
            chance  = 10,
            max     = 1
        },

        ["hunting"] = {
            containers = {
                ["shelvesmag"]      = true,
            },
            rolls   = 2,
            chance  = 6,
            max     = 1
        },

        ["outdoorsupply"] = {
            containers = {
                ["shelvesmag"]      = true,
            },
            rolls   = 1,
            chance  = 5,
            max     = 1
        },

        ["policelibrary"] = {
            containers = {
                ["shelves"]         = true,
            },
            rolls   = 2,
            chance  = 8,
            max     = 1
        },

        ["rangerhall"] = {
            containers = {
                ["shelvesmag"]      = true,
            },
            rolls   = 1,
            chance  = 5,
            max     = 1
        },

        ["SafehouseLoot"] = {
            containers = {
                ["shelves"]         = true,
            },
            rolls   = 1,
            chance  = 6,
            max     = 1
        },

        ["SafehouseLoot_Late"] = {
            containers = {
                ["shelves"]         = true,
            },
            rolls   = 1,
            chance  = 6,
            max     = 1
        },

        ["SafehouseLoot_Mid"] = {
            containers = {
                ["shelves"]         = true,
            },
            rolls   = 1,
            chance  = 6,
            max     = 1
        },

        ["zippeestore"] = {
            containers = {
                ["shelvesmag"]      = true,
            },
            rolls   = 1,
            chance  = 3,
            max     = 1
        },

    };

    magazineTypes = {
    	"ammomaker.ammomaker_MagAmmoWorldJune93",
        "ammomaker.ammomaker_MagAmmoWorldMay93",
        "ammomaker.ammomaker_MagAmmoWorldApril93",
        "ammomaker.ammomaker_MagAmmoWorldMarch93",
        "ammomaker.ammomaker_MagAmmoWorldFebruary93",
        "ammomaker.ammomaker_MagAmmoWorldJanuary93"
    };

end

Events.OnInitGlobalModData.Add(initLoot);

--fill containers

local function addItems(container, itemData, itemTypes)

    for i = 1, itemData.rolls do
        local randomInst0 = newrandom();
        local randomChance = randomInst0:random(10);

        if randomChance <= itemData.chance then
            local randomInst1 = newrandom();
            local randomPick = randomInst1:random(#itemTypes);

            local randomCount = 1;
            if itemData.max > 1 then
                local randomInst2 = newrandom();
                randomCount = randomInst2:random(itemData.max);
            end

            ammoMakerAddItemTypeToInventory(container, itemTypes[randomPick], randomCount);
        end
    end

end

local function addLootToContainer(roomType, containerType, container)

    local batches = {};
    local function addBatch(enabled, locations, itemTypes)
        local itemData = locations[roomType];
        if enabled == true and itemData and itemData.containers[containerType] and #itemTypes > 0 then
            batches[#batches + 1] = { itemData = itemData, itemTypes = itemTypes };
        end
    end

    local options = SandboxVars.ammomakerOptions;
    addBatch(options.SpawnRegularAmmoParts, ammoPartsRegularLocations, ammoPartsRegularTypes);
    addBatch(options.SpawnRegularAmmoParts, ammoPartsShotgunLocations, ammoPartsShotgunTypes);
    addBatch(options.SpawnBoxedAmmoParts, ammoPartsBoxLocations, ammoPartsBoxTypes);
    addBatch(options.SpawnBoxedAmmoParts, ammoPartsBoxShotgunLocations, ammoPartsBoxShotgunTypes);
    addBatch(options.SpawnOldAmmoParts, ammoPartsOldLocations, ammoPartsOldTypes);
    addBatch(options.SpawnBaggedAmmoParts, ammoPartsBagLocations, ammoPartsBagTypes);
    addBatch(options.SpawnMilitaryAmmoParts, ammoPartsMilLocations, ammoPartsMilTypes);
    addBatch(options.SpawnRecipeMagazines, magazineLocations, magazineTypes);

    if #batches == 0 or not instanceof(container, "ItemContainer") then
        return;
    end

    local function fillContainer()
        for _, batch in ipairs(batches) do
            addItems(container, batch.itemData, batch.itemTypes);
        end
    end

    local parent = container:getParent();
    local square = parent and parent:getSquare();
    if square and parent:getObjectIndex() >= 0 and parent:getContainerIndex(container) >= 0 then
        local x, y, z = square:getX(), square:getY(), square:getZ();

        -- One complete container per job. BP Lib can pause before the next fill.
        local ticket = AmmoMakerJobs.defer(function()
            local liveSquare = getWorld():getCell():getGridSquare(x, y, z);
            if liveSquare == square and parent:getSquare() == square
                and parent:getObjectIndex() >= 0 and parent:getContainerIndex(container) >= 0 then
                fillContainer();
            end
        end);
        if ticket then
            return;
        end
    end

    -- Containers still being created need their loot before vanilla attaches or publishes them.
    -- Fill inline also when the queue is full so the loot roll is preserved.
    fillContainer();

end

Events.OnFillContainer.Add(addLootToContainer);
