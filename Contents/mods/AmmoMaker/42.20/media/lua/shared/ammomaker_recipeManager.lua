

ammoMakerCasingsActive = {}; --also used for foraging definition
ammoMakerAmmoPartsActive = {}; --also used for item distributions

local table_insert = table.insert;
local table_sort = table.sort;
local table_concat = table.concat;
local table_remove = table.remove;

local baseCraftingTimes = {
	["MakeBrassSheet"]						= 200,
	["MakeReloadingPressBase"]				= 500,
	["MakeReloadingPressDiePlate"]			= 400,
	["MakeReloadingPressDieSet"]			= 200,
	["MakeReloadingPressLinkage"]			= 200,
	["MakeReloadingPressHandle"]			= 300,
	["MakeBulletsRifleS"]					= 200,
	["MakeBulletsRifleSAP"]					= 200,
	["MakeBulletsRifleM"]					= 200,
	["MakeBulletsRifleMAP"]					= 200,
	["MakeBulletsRifleL"]					= 200,
	["MakeBulletsRifleLAP"]					= 200,
	["MakeBulletsHandgunS"]					= 200,
	["MakeBulletsHandgunSAP"]				= 200,
	["MakeBulletsHandgunM"]					= 200,
	["MakeBulletsHandgunMAP"]				= 200,
	["MakeBulletsHandgunL"]					= 200,
	["MakeBulletsHandgunLAP"]				= 200,
	["MakeBalls00"]							= 200,
	["MakeSlugs12"]							= 200,
	["ProduceBulletsRifleS"]				= 150,
	["ProduceBulletsRifleSAP"]				= 150,
	["ProduceBulletsRifleM"]				= 150,
	["ProduceBulletsRifleMAP"]				= 150,
	["ProduceBulletsRifleL"]				= 150,
	["ProduceBulletsRifleLAP"]				= 150,
	["ProduceBulletsHandgunS"]				= 150,
	["ProduceBulletsHandgunSAP"]			= 150,
	["ProduceBulletsHandgunM"]				= 150,
	["ProduceBulletsHandgunMAP"]			= 150,
	["ProduceBulletsHandgunL"]				= 150,
	["ProduceBulletsHandgunLAP"]			= 150,
	["ProduceBalls00"]						= 150,
	["ProduceSlugs12"]						= 150,
	["MakeProjectile40HE"]					= 400,
	["MakeProjectile40INC"]					= 400,
	["MakeProjectile40MPB"]					= 200,
	["MakeCasingsBottleneckS"]				= 200,
	["MakeCasingsBottleneckM"]				= 200,
	["MakeCasingsBottleneckL"]				= 200,
	["MakeCasingsBottleneckMRim"]			= 200,
	["MakeCasingsStraightS"]				= 200,
	["MakeCasingsStraightM"]				= 200,
	["MakeCasingsStraightL"]				= 200,
	["MakeCasingsStraightSRim"]				= 200,
	["MakeCasingsStraightMRim"]				= 200,
	["MakeCasingsStraightLRim"]				= 200,
	["MakeHullsShotgunS"]					= 200,
	["MakeHullsShotgunL"]					= 200,
	["MakeCasingGrenade"]					= 200,
	["DissolveBirdExcrement"]				= 100,
	["ExtractNitre"]						= 300,
	["MakeFilterPaper"]						= 30,
	["ExtractSulfurFromStones"]				= 300,
	["MakeCharcoalPowder"]					= 100,
	["MakeGunpowder"]						= 500,
	["WeighGunpowderGrains"]				= 200,
	["WeighGunpowderUnit"]					= 200,
	["MakeGunpowderScale"]					= 500,
	["MakeReloadingPress"]					= 500,
	["RepaintReloadingPress"]				= 100,
	["MakeBrassCatcherImprovised"]			= 100,
	["MakeBrassCatcherAdvanced"]			= 300,
	["MakeMold"]							= 100,
	["MakeMoldBullets"]						= 200,
	["DisassembleAmmo"]						= 15,
	["PackAmmoParts"]						= 15,
	["UnpackAmmoParts"]						= 15,
	["PolishCasing"]						= 10,
	["MakePolishingCompound"]				= 50,
	["MakeHollowPointBullet"]				= 10,
	["MakeTracerBullet"]					= 10,
	["RecycleBulletsShots"] 				= 50,
	["RecycleCasings"]						= 50,
	["RecycleHulls"]						= 50,
	["RecycleJewelryChain"]					= 50,
	["RecycleBrass"]						= 50,
	["RecyclePlastic"]						= 50,
	["RepairHullsFiredShotgunS"]			= 80,
	["RepairHullsFiredShotgunL"]			= 80,
	["MakeWoodAsh"]							= 50,
	["DissolveWoodAsh"]						= 100,
	["ExtractPotash"]						= 300,
	["DissolveSalt"]						= 100,
	["GenerateChlorate"]					= 18000,
	["MakePotassiumChlorate"]				= 200,
	["MakePrimerCompound"]					= 200,
	["MakePrimerCupsS"]						= 200,
	["MakePrimerCupsM"]						= 200,
	["MakePrimerCupsL"]						= 200,
};

local recipeIcons = {
    ["MakeGunpowder"]						= "media/textures/Item_ammomaker_GunpowderJar.png",
    ["WeighGunpowderUnit"]					= "media/textures/Item_ammomaker_GunpowderJar.png",
    ["ExtractNitre"]						= "media/textures/Item_ammomaker_Nitre.png",
    ["RecycleBulletsShots"]					= "media/textures/Item_ammomaker_RecycleBulletsShots.png",
    ["RecycleCasings"]						= "media/textures/Item_ammomaker_RecycleCasings.png",
    ["RecycleHulls"]						= "media/textures/Item_ammomaker_RecycleHulls.png",
    ["RecycleBrass"]						= "media/textures/Item_ammomaker_RecycleBrass.png",
    ["RecyclePlastic"]						= "media/textures/Item_ammomaker_RecyclePlastic.png",
    ["RecycleJewelryChain"]					= "media/textures/Item_ammomaker_RecycleJewelryChain.png",
    ["DisassembleAmmo"]						= "media/textures/Item_ammomaker_DisassembleAmmo.png",
    ["DisassembleAmmoBulk"]					= "media/textures/Item_ammomaker_DisassembleAmmoBulk.png",
    ["ProduceBulletsRifleS"]                = "media/textures/Item_ammomaker_ProduceBulletsRifleS.png",
    ["ProduceBulletsRifleSAP"]              = "media/textures/Item_ammomaker_ProduceBulletsRifleSAP.png",
    ["ProduceBulletsRifleM"]                = "media/textures/Item_ammomaker_ProduceBulletsRifleM.png",
    ["ProduceBulletsRifleMAP"]              = "media/textures/Item_ammomaker_ProduceBulletsRifleMAP.png",
    ["ProduceBulletsRifleL"]                = "media/textures/Item_ammomaker_ProduceBulletsRifleL.png",
    ["ProduceBulletsRifleLAP"]              = "media/textures/Item_ammomaker_ProduceBulletsRifleLAP.png",
    ["ProduceBulletsHandgunS"]              = "media/textures/Item_ammomaker_ProduceBulletsHandgunS.png",
    ["ProduceBulletsHandgunSAP"]            = "media/textures/Item_ammomaker_ProduceBulletsHandgunSAP.png",
    ["ProduceBulletsHandgunM"]              = "media/textures/Item_ammomaker_ProduceBulletsHandgunM.png",
    ["ProduceBulletsHandgunMAP"]            = "media/textures/Item_ammomaker_ProduceBulletsHandgunMAP.png",
    ["ProduceBulletsHandgunL"]              = "media/textures/Item_ammomaker_ProduceBulletsHandgunL.png",
    ["ProduceBulletsHandgunLAP"]            = "media/textures/Item_ammomaker_ProduceBulletsHandgunLAP.png",
    ["ProduceBalls00"]                      = "media/textures/Item_ammomaker_ProduceBalls00.png",
    ["ProduceSlugs12"]                      = "media/textures/Item_ammomaker_ProduceSlugs12.png",
};

local magazineLearnedRecipes = {
    ["ammomaker_MagAmmoWorldMay93"]         = { "MakeCasingsStraightS", "MakeCasingsStraightM", "MakeCasingsStraightL" },
    ["ammomaker_MagAmmoWorldApril93"]       = { "MakeCasingsStraightSRim", "MakeCasingsStraightMRim", "MakeCasingsStraightLRim" },
    ["ammomaker_MagAmmoWorldMarch93"]       = { "MakeCasingsBottleneckS", "MakeCasingsBottleneckM", "MakeCasingsBottleneckL" },
    ["ammomaker_MagAmmoWorldFebruary93"]    = { "MakeCasingsBottleneckMRim" },
    ["ammomaker_MagAmmoWorldJanuary93"]     = { "MakeHullsShotgunS", "MakeHullsShotgunL" },
};

local magazineRecipesSkillParams = {
    ["MakeCasingsStraightSRim"] = {
        [false] = "{ NeedToBeLearn = False, SkillRequired = Blacksmith:5, xpAward = Blacksmith:55, }",
        [true] = "{ NeedToBeLearn = True, AutoLearnAny = Blacksmith:5, SkillRequired = Blacksmith:2, xpAward = Blacksmith:25, }",
    },
    ["MakeCasingsStraightMRim"] = {
        [false] = "{ NeedToBeLearn = False, SkillRequired = Blacksmith:5, xpAward = Blacksmith:55, }",
        [true] = "{ NeedToBeLearn = True, AutoLearnAny = Blacksmith:5, SkillRequired = Blacksmith:2, xpAward = Blacksmith:25, }",
    },
    ["MakeCasingsStraightLRim"] = {
        [false] = "{ NeedToBeLearn = False, SkillRequired = Blacksmith:5, xpAward = Blacksmith:55, }",
        [true] = "{ NeedToBeLearn = True, AutoLearnAny = Blacksmith:5, SkillRequired = Blacksmith:2, xpAward = Blacksmith:25, }",
    },
    ["MakeCasingsStraightS"] = {
        [false] = "{ NeedToBeLearn = False, SkillRequired = Blacksmith:6, xpAward = Blacksmith:65, }",
        [true] = "{ NeedToBeLearn = True, AutoLearnAny = Blacksmith:6, SkillRequired = Blacksmith:3, xpAward = Blacksmith:35, }",
    },
    ["MakeCasingsStraightM"] = {
        [false] = "{ NeedToBeLearn = False, SkillRequired = Blacksmith:6, xpAward = Blacksmith:65, }",
        [true] = "{ NeedToBeLearn = True, AutoLearnAny = Blacksmith:6, SkillRequired = Blacksmith:3, xpAward = Blacksmith:35, }",
    },
    ["MakeCasingsStraightL"] = {
        [false] = "{ NeedToBeLearn = False, SkillRequired = Blacksmith:6, xpAward = Blacksmith:65, }",
        [true] = "{ NeedToBeLearn = True, AutoLearnAny = Blacksmith:6, SkillRequired = Blacksmith:3, xpAward = Blacksmith:35, }",
    },
    ["MakeCasingsBottleneckMRim"] = {
        [false] = "{ NeedToBeLearn = False, SkillRequired = Blacksmith:7, xpAward = Blacksmith:75, }",
        [true] = "{ NeedToBeLearn = True, AutoLearnAny = Blacksmith:7, SkillRequired = Blacksmith:4, xpAward = Blacksmith:45, }",
    },
    ["MakeCasingsBottleneckS"] = {
        [false] = "{ NeedToBeLearn = False, SkillRequired = Blacksmith:8, xpAward = Blacksmith:85, }",
        [true] = "{ NeedToBeLearn = True, AutoLearnAny = Blacksmith:8, SkillRequired = Blacksmith:5, xpAward = Blacksmith:55, }",
    },
    ["MakeCasingsBottleneckM"] = {
        [false] = "{ NeedToBeLearn = False, SkillRequired = Blacksmith:8, xpAward = Blacksmith:85, }",
        [true] = "{ NeedToBeLearn = True, AutoLearnAny = Blacksmith:8, SkillRequired = Blacksmith:5, xpAward = Blacksmith:55, }",
    },
    ["MakeCasingsBottleneckL"] = {
        [false] = "{ NeedToBeLearn = False, SkillRequired = Blacksmith:8, xpAward = Blacksmith:85, }",
        [true] = "{ NeedToBeLearn = True, AutoLearnAny = Blacksmith:8, SkillRequired = Blacksmith:5, xpAward = Blacksmith:55, }",
    },
    ["MakeHullsShotgunS"] = {
        [false] = "{ NeedToBeLearn = False, SkillRequired = Blacksmith:5, xpAward = Blacksmith:55, }",
        [true] = "{ NeedToBeLearn = True, AutoLearnAny = Blacksmith:5, SkillRequired = Blacksmith:2, xpAward = Blacksmith:25, }",
    },
    ["MakeHullsShotgunL"] = {
        [false] = "{ NeedToBeLearn = False, SkillRequired = Blacksmith:6, xpAward = Blacksmith:65, }",
        [true] = "{ NeedToBeLearn = True, AutoLearnAny = Blacksmith:6, SkillRequired = Blacksmith:3, xpAward = Blacksmith:35, }",
    },
    ["MakeReloadingPressBase"] = {
        [false] = "{ NeedToBeLearn = False, SkillRequired = Blacksmith:5, xpAward = Blacksmith:55, }",
        [true] = "{ NeedToBeLearn = True, AutoLearnAny = Blacksmith:5, SkillRequired = Blacksmith:2, xpAward = Blacksmith:25, }",
    },
    ["MakeReloadingPressDiePlate"] = {
        [false] = "{ NeedToBeLearn = False, SkillRequired = Blacksmith:5, xpAward = Blacksmith:55, }",
        [true] = "{ NeedToBeLearn = True, AutoLearnAny = Blacksmith:5, SkillRequired = Blacksmith:2, xpAward = Blacksmith:25, }",
    },
    ["MakeReloadingPressDieSet"] = {
        [false] = "{ NeedToBeLearn = False, SkillRequired = Blacksmith:5, xpAward = Blacksmith:55, }",
        [true] = "{ NeedToBeLearn = True, AutoLearnAny = Blacksmith:5, SkillRequired = Blacksmith:2, xpAward = Blacksmith:25, }",
    },
    ["MakeReloadingPressLinkage"] = {
        [false] = "{ NeedToBeLearn = False, SkillRequired = Blacksmith:5, xpAward = Blacksmith:55, }",
        [true] = "{ NeedToBeLearn = True, AutoLearnAny = Blacksmith:5, SkillRequired = Blacksmith:2, xpAward = Blacksmith:25, }",
    },
    ["MakeReloadingPressHandle"] = {
        [false] = "{ NeedToBeLearn = False, SkillRequired = Blacksmith:5, xpAward = Blacksmith:55, }",
        [true] = "{ NeedToBeLearn = True, AutoLearnAny = Blacksmith:5, SkillRequired = Blacksmith:2, xpAward = Blacksmith:25, }",
    },
};

local recipesInactive = {};

local externalConvertRecipes = {
    "Convert308to762x51",                    --B42RainsFirearmsAndGunParts4220
    "Convert762x51to308",                    --B42RainsFirearmsAndGunParts4220
    "Convert223to556",                       --B42RainsFirearmsAndGunParts4220
    "Convert556to223",                       --B42RainsFirearmsAndGunParts4220
    "Convert223to55650",                     --B42RainsFirearmsAndGunParts4220
    "Convert556to22350",                     --B42RainsFirearmsAndGunParts4220
    "Convert50308to762x51",                  --B42RainsFirearmsAndGunParts4220
    "Convert50762x51to308",                  --B42RainsFirearmsAndGunParts4220
    "GatherGunpowder76251",                  --B42RainsFirearmsAndGunParts4220
    "GatherGunpowder76239",                  --B42RainsFirearmsAndGunParts4220
    "ConvertVanilla9mmToPSA9x19mm",          --PostSovietArmoryB42
    "ConvertVanillaShotgunShellsToPSA12x70", --PostSovietArmoryB42
    "ConvertVanilla556ToPSA545x39",          --PostSovietArmoryB42
    "ConvertVanilla308ToPSA762x54R",         --PostSovietArmoryB42
    "ConvertVanilla3030ToPSA762x39",         --PostSovietArmoryB42
    "ConvertVanilla45ToPSA9x18mm",           --PostSovietArmoryB42
    "ConvertVanilla357ToPSA762x25",          --PostSovietArmoryB42
    "ConvertVanilla38ToPSA762x38R",          --PostSovietArmoryB42
    "ConvertVanilla44ToPSA9x39mm",           --PostSovietArmoryB42
    "ConvertVanilla9mmToPSA765x21mm",        --PostSovietArmoryB42
    "ConvertVanilla38ToPSA22LR",             --PostSovietArmoryB42
    "ConvertVanillaShotgunShellsToPSA23x75", --PostSovietArmoryB42
};        

local function calculateCraftingTime(baseCraftingTime)

    local craftingTime = math.floor(baseCraftingTime / SandboxVars.ammomakerOptions.CraftingSpeed + 0.5);

    if craftingTime < 10 then

        craftingTime = 10;

    end

    return craftingTime;

end

local function updateCraftingTimes()

    for recipeName, baseCraftingTime in pairs(baseCraftingTimes) do

        local craftingTime = calculateCraftingTime(baseCraftingTime);
        ScriptManager.instance:getCraftRecipe(recipeName):Load(recipeName, "{ Time = " .. craftingTime .. ", }");

    end

end

local function constructMultiCountInput(typeBulkTable)

    local itemTypeGroups = {};
    local bulkSizes = {};

    for itemType, bulkSize in pairs(typeBulkTable) do

        itemTypeGroups[bulkSize] = itemTypeGroups[bulkSize] or {};
        itemTypeGroups[bulkSize][#itemTypeGroups[bulkSize] + 1] = itemType;

    end

    for bulkSize, itemTypes in pairs(itemTypeGroups) do

        table_concat(itemTypes);
        bulkSizes[#bulkSizes + 1] = bulkSize;

    end

    table_concat(bulkSizes, function(a, b)
        return a > b
    end)

    local highestBulkSize = bulkSizes[1];
    local resultParts = {};

    for _, itemType in ipairs(itemTypeGroups[highestBulkSize]) do

        resultParts[#resultParts + 1] = itemType;

    end

    for i = 2, #bulkSizes do

        local bulkSize = bulkSizes[i];

        for _, itemType in ipairs(itemTypeGroups[bulkSize]) do

            resultParts[#resultParts + 1] = bulkSize .. ":" .. itemType;

        end
    end

    return highestBulkSize .. " [" .. table_concat(resultParts, ";") .. "]";

end

local function updateCraftRecipes()

    local makeAmmoScripts = {};
    local produceAmmoScripts = {};

    local ammoPartsRecipesActive = {};

    local disAmmoInputItems = "";
    local disAmmoCasingTypeMap = {};
    local disAmmoBulletTypeMap = {};
    local disAmmoPrimerTypeMap = {};

    local packAmmoPartsInputItems = "";
    local packAmmoPartsTypeMap = {};

    local unpackAmmoPartsInputItems = "";
    local unpackAmmoPartsTypeMap = {};

    local polCasingInputItems = "";
    local polCasingCasingTypeMap = {};

    local recycleBulletsShotsTypeBulk = {};
    local recycleBulletsShotsTypeMap = {};

    local recycleCasingsTypeBulk = {};
    local recycleCasingsTypeMap = {};

    local recycleHullsTypeBulk = {};

    local makeMoldBulletsBulletInputItems = "";
    local makeMoldBulletsMoldInputItems = "";
    local makeMoldBulletsTypeMap = {};

    local makeHollowPointBulletInputItems = "";
    local makeHollowPointBulletTypeMap = {};

    local makeTracerBulletInputItems = "";
    local makeTracerBulletTypeMap = {};

    for ammoItemType, ammoItemData in pairs(ammoMakerAmmoTypes) do

        if ammoMakerGetAmmoTypeActive(ammoItemType) == true then

            local ammoType = ammoItemData.ammoTypes[ammoMakerGetAmmoTypeIndexActive(ammoItemType)];
            local ammoData = ammoMakerAmmoData[ammoType];
            local bulletData = ammoMakerAmmoParts[ammoData.bulletType];
            local casingData = ammoMakerAmmoParts[ammoData.casingType];
            local primerData = ammoMakerAmmoParts[ammoData.primerType];

            --add casing type to ammoMakerCasingsActive
            if not ammoMakerCasingsActive[ammoData.casingType] then
                ammoMakerCasingsActive[ammoData.casingType] = true;
            end

            --add ammo parts type to ammoMakerAmmoPartsActive
            if not ammoMakerAmmoPartsActive[ammoData.bulletType] then
                ammoMakerAmmoPartsActive[ammoData.bulletType] = true;
            end
            if not ammoMakerAmmoPartsActive[ammoData.casingType] then
                ammoMakerAmmoPartsActive[ammoData.casingType] = true;
            end
            if not ammoMakerAmmoPartsActive[ammoData.primerType] and SandboxVars.ammomakerOptions.Primers == true then
                ammoMakerAmmoPartsActive[ammoData.primerType] = true;
            end

            --add all ammo type related ammo parts recipes to ammoPartsRecipesActive table
            if bulletData.makeRecipe and not ammoPartsRecipesActive[bulletData.makeRecipe] then
                ammoPartsRecipesActive[bulletData.makeRecipe] = true;
            end
            if bulletData.produceRecipe and not ammoPartsRecipesActive[bulletData.produceRecipe] then
                ammoPartsRecipesActive[bulletData.produceRecipe] = true;
            end
            if bulletData.recycleRecipe and not ammoPartsRecipesActive[bulletData.recycleRecipe] then
                ammoPartsRecipesActive[bulletData.recycleRecipe] = true;
            end
            if casingData.makeRecipe and not ammoPartsRecipesActive[casingData.makeRecipe] then
                ammoPartsRecipesActive[casingData.makeRecipe] = true;
            end
            if casingData.recycleRecipe and not ammoPartsRecipesActive[casingData.recycleRecipe] then
                ammoPartsRecipesActive[casingData.recycleRecipe] = true;
            end
            if casingData.repairRecipe and not ammoPartsRecipesActive[casingData.repairRecipe] then
                ammoPartsRecipesActive[casingData.repairRecipe] = true;
            end
            if primerData.makeRecipe and not ammoPartsRecipesActive[primerData.makeRecipe] and SandboxVars.ammomakerOptions.Primers == true then
                ammoPartsRecipesActive[primerData.makeRecipe] = true;
            end
            if primerData.cupRecipe and not ammoPartsRecipesActive[primerData.cupRecipe] and SandboxVars.ammomakerOptions.Primers == true then
                ammoPartsRecipesActive[primerData.cupRecipe] = true;
            end

            --get disassemble ammo recipe data
            disAmmoInputItems = disAmmoInputItems .. ammoItemType .. ";";
            table_insert(disAmmoCasingTypeMap, ammoData.casingType .. " = " .. ammoItemType .. ",");
            table_insert(disAmmoBulletTypeMap, ammoData.bulletType .. " = " .. ammoItemType .. ",");
            table_insert(disAmmoPrimerTypeMap, ammoData.primerType .. " = " .. ammoItemType .. ",");

            --get polish casing recipe data
            if casingData.partClass == "Casing" then

                local polCasingCasingTypeMapNew = ammoData.casingType .. " = " ..casingData.partOld .. ",";
                if not ammoMakerIsValueInTable(polCasingCasingTypeMap, polCasingCasingTypeMapNew) then

                    polCasingInputItems = polCasingInputItems ..casingData.partOld .. ";";
                    table_insert(polCasingCasingTypeMap, polCasingCasingTypeMapNew);

                end

            end

            --get pack and unpack ammo parts recipe data
            if bulletData.boxType then

                local packAmmoPartsTypeMapNew = bulletData.boxType .. " = " .. ammoData.bulletType .. ",";
                if not ammoMakerIsValueInTable(packAmmoPartsTypeMap, packAmmoPartsTypeMapNew) then

                    packAmmoPartsInputItems = packAmmoPartsInputItems .. ammoData.bulletType .. ";";
                    table_insert(packAmmoPartsTypeMap, packAmmoPartsTypeMapNew);

                end

                local unpackAmmoPartsTypeMapNew = ammoData.bulletType .. " = " .. bulletData.boxType .. ",";
                if not ammoMakerIsValueInTable(unpackAmmoPartsTypeMap, unpackAmmoPartsTypeMapNew) then

                    unpackAmmoPartsInputItems = unpackAmmoPartsInputItems .. bulletData.boxType .. ";";
                    table_insert(unpackAmmoPartsTypeMap, unpackAmmoPartsTypeMapNew);

                end

            end

            if casingData.boxType then

                local packAmmoPartsTypeMapNew = casingData.boxType .. " = " .. ammoData.casingType .. ",";
                if not ammoMakerIsValueInTable(packAmmoPartsTypeMap, packAmmoPartsTypeMapNew) then

                    packAmmoPartsInputItems = packAmmoPartsInputItems .. ammoData.casingType .. ";";
                    table_insert(packAmmoPartsTypeMap, packAmmoPartsTypeMapNew);

                end

                local unpackAmmoPartsTypeMapNew = ammoData.casingType .. " = " .. casingData.boxType .. ",";
                if not ammoMakerIsValueInTable(unpackAmmoPartsTypeMap, unpackAmmoPartsTypeMapNew) then

                    unpackAmmoPartsInputItems = unpackAmmoPartsInputItems .. casingData.boxType .. ";";
                    table_insert(unpackAmmoPartsTypeMap, unpackAmmoPartsTypeMapNew);

                end

            end

            if casingData.bagType then

                local packAmmoPartsTypeMapNew = casingData.bagType .. " = " ..casingData.partOld .. ",";
                if not ammoMakerIsValueInTable(packAmmoPartsTypeMap, packAmmoPartsTypeMapNew) then

                    packAmmoPartsInputItems = packAmmoPartsInputItems ..casingData.partOld .. ";";
                    table_insert(packAmmoPartsTypeMap, packAmmoPartsTypeMapNew);

                end

                local unpackAmmoPartsTypeMapNew =casingData.partOld .. " = " .. casingData.bagType .. ",";
                if not ammoMakerIsValueInTable(unpackAmmoPartsTypeMap, unpackAmmoPartsTypeMapNew) then

                    unpackAmmoPartsInputItems = unpackAmmoPartsInputItems .. casingData.bagType .. ";";
                    table_insert(unpackAmmoPartsTypeMap, unpackAmmoPartsTypeMapNew);

                end

            end

            if primerData.boxType and SandboxVars.ammomakerOptions.Primers == true then

                local packAmmoPartsTypeMapNew = primerData.boxType .. " = " .. ammoData.primerType .. ",";
                if not ammoMakerIsValueInTable(packAmmoPartsTypeMap, packAmmoPartsTypeMapNew) then

                    packAmmoPartsInputItems = packAmmoPartsInputItems .. ammoData.primerType .. ";";
                    table_insert(packAmmoPartsTypeMap, packAmmoPartsTypeMapNew);

                end

                local unpackAmmoPartsTypeMapNew = ammoData.primerType .. " = " .. primerData.boxType .. ",";
                if not ammoMakerIsValueInTable(unpackAmmoPartsTypeMap, unpackAmmoPartsTypeMapNew) then

                    unpackAmmoPartsInputItems = unpackAmmoPartsInputItems .. primerData.boxType .. ";";
                    table_insert(unpackAmmoPartsTypeMap, unpackAmmoPartsTypeMapNew);

                end

            end

            --get make mold bullets recipe data
            if bulletData.moldType then

                local makeMoldBulletsTypeMapNew = bulletData.moldType .. " = " .. ammoData.bulletType .. ",";
                if not ammoMakerIsValueInTable(makeMoldBulletsTypeMap, makeMoldBulletsTypeMapNew) then

                    makeMoldBulletsBulletInputItems = makeMoldBulletsBulletInputItems .. ammoData.bulletType .. ";";
                    makeMoldBulletsMoldInputItems = makeMoldBulletsMoldInputItems .. bulletData.moldType .. ";";
                    table_insert(makeMoldBulletsTypeMap, makeMoldBulletsTypeMapNew);

                end

            end

            --get make hollow point bullet recipe data
            if bulletData.partExtraClass == "HollowPoint" then

                local makeHollowPointBulletTypeMapNew = ammoData.bulletType .. " = " .. bulletData.baseType .. ",";
                if not ammoMakerIsValueInTable(makeHollowPointBulletTypeMap, makeHollowPointBulletTypeMapNew) then

                    makeHollowPointBulletInputItems = makeHollowPointBulletInputItems .. bulletData.baseType .. ";";
                    table_insert(makeHollowPointBulletTypeMap, makeHollowPointBulletTypeMapNew);

                end

            end

            --get make tracer bullet recipe data
            if bulletData.partExtraClass == "Tracer" then

                local makeTracerBulletTypeMapNew = ammoData.bulletType .. " = " .. bulletData.baseType .. ",";
                if not ammoMakerIsValueInTable(makeTracerBulletTypeMap, makeTracerBulletTypeMapNew) then

                    makeTracerBulletInputItems = makeTracerBulletInputItems .. bulletData.baseType .. ";";
                    table_insert(makeTracerBulletTypeMap, makeTracerBulletTypeMapNew);

                end

            end

            --get recycle bullets recipe data
            if bulletData.partCat ~= "Grenade" then

                if not recycleBulletsShotsTypeBulk[ammoData.bulletType] then

                    recycleBulletsShotsTypeBulk[ammoData.bulletType] = bulletData.bulkSize;

                    local outputMapNew = bulletData.recycleMaterial .. " = " .. ammoData.bulletType .. ",";
                    table_insert(recycleBulletsShotsTypeMap, outputMapNew);

                end

            end

            --get recycle casings recipe data
            if casingData.partClass == "Casing" then

                if not recycleCasingsTypeBulk[ammoData.casingType] then

                    recycleCasingsTypeBulk[ammoData.casingType] = casingData.bulkSize;
                    recycleCasingsTypeBulk[casingData.partOld] = casingData.bulkSize;

                    local outputMapNew = casingData.recycleMaterial .. " = " .. ammoData.casingType .. ",";
                    table_insert(recycleCasingsTypeMap, outputMapNew);
                    outputMapNew = casingData.recycleMaterial .. " = " .. casingData.partOld .. ",";
                    table_insert(recycleCasingsTypeMap, outputMapNew);

                end

            end

            --get recycle hulls recipe data
            if casingData.partClass == "Hull" then

                if not recycleHullsTypeBulk[ammoData.casingType] then

                    recycleHullsTypeBulk[ammoData.casingType] = casingData.bulkSize;
                    recycleHullsTypeBulk[casingData.partOld] = casingData.bulkSize;

                end

            end

            --get primer input line for ammo make and produce recipes
            local primerInputMake = ""
            local primerInputProduce = ""

			local produceAmmoBulkSize = SandboxVars.ammomakerOptions.ProduceAmmoBulkSize;

            if SandboxVars.ammomakerOptions.Primers then
                primerInputMake = "\n item 1 [" .. ammoData.primerType .. "],"
                primerInputProduce = "\n item " .. produceAmmoBulkSize .. " [" .. ammoData.primerType .. "],"
            end

            --get make ammo recipe data
            local makeAmmoScript = [[
                {
                    Time = ]] .. calculateCraftingTime(30) .. [[,
                    inputs
                    {
                        item ]] .. ammoData.grainsAmount .. [[ [ammomaker.ammomaker_GunPowderGrains],
                        item 1 []] .. ammoData.casingType .. [[],
                        item ]] .. ammoData.bulletCount .. [[ []] .. ammoData.bulletType .. [[],]] .. primerInputMake .. [[
                        item 1 tags[base:hammer] mode:keep flags[MayDegradeLight],
                    }
                    outputs
                    {
                        item 1 ]] .. ammoItemType .. [[,
                    }
                }
            ]];

            makeAmmoScripts["Make" .. ammoType] = makeAmmoScript;

            --get produce ammo recipe data
            if ammoData.bulkCrafting == true then

                local produceAmmoScript = [[
                    {
                        Time = ]] .. calculateCraftingTime(10 * produceAmmoBulkSize) .. [[,
                        inputs
                        {
                            item ]] .. ammoData.grainsAmount * produceAmmoBulkSize .. [[ [ammomaker.ammomaker_GunPowderGrains],
                            item ]] .. produceAmmoBulkSize .. [[ []] .. ammoData.casingType .. [[],
                            item ]] .. ammoData.bulletCount * produceAmmoBulkSize .. [[ []] .. ammoData.bulletType .. [[],]] .. primerInputProduce .. [[
                            item 1 tags[ammomaker:reloadingpress] mode:keep,
                        }
                        outputs
                        {
                            item ]] .. produceAmmoBulkSize .. [[ ]] .. ammoItemType .. [[,
                        }
                    }
                ]];

                produceAmmoScripts["Produce" .. ammoType] = produceAmmoScript;

            end

        end

    end

    --add inactive make and produce ammo recipes to recipesInactive table
    for ammoType, ammoData in pairs(ammoMakerAmmoData) do

        if not makeAmmoScripts["Make" .. ammoType] then
            recipesInactive["Make" .. ammoType] = true;
        end
        if not produceAmmoScripts["Produce" .. ammoType] and ammoData.bulkCrafting == true then
            recipesInactive["Produce" .. ammoType] = true;
        end

    end

    --add inactive ammo parts recipes to recipesInactive table
    for partType, partData in pairs(ammoMakerAmmoParts) do

        if partData.makeRecipe and not ammoPartsRecipesActive[partData.makeRecipe] then
            recipesInactive[partData.makeRecipe] = true;
        end
        if partData.produceRecipe and not ammoPartsRecipesActive[partData.produceRecipe] then
            recipesInactive[partData.produceRecipe] = true;
        end
        if partData.recycleRecipe and not ammoPartsRecipesActive[partData.recycleRecipe] then
            recipesInactive[partData.recycleRecipe] = true;
        end
        if partData.repairRecipe and not ammoPartsRecipesActive[partData.repairRecipe] then
            recipesInactive[partData.repairRecipe] = true;
        end
        if partData.cupRecipe and not ammoPartsRecipesActive[partData.cupRecipe] then
            recipesInactive[partData.cupRecipe] = true;
        end

    end

    --set make and produce ammo recipe data
	for makeAmmoRecipeName, makeAmmoScript in pairs(makeAmmoScripts) do

        local makeAmmoRecipe = ScriptManager.instance:getCraftRecipe(makeAmmoRecipeName);
        makeAmmoRecipe:Load(makeAmmoRecipeName, makeAmmoScript);

    end

    for produceAmmoRecipeName, produceAmmoScript in pairs(produceAmmoScripts) do

        local produceAmmoRecipe = ScriptManager.instance:getCraftRecipe(produceAmmoRecipeName);
        produceAmmoRecipe:Load(produceAmmoRecipeName, produceAmmoScript);

    end

    --set disassemble ammo recipe data
    disAmmoInputItems = disAmmoInputItems:sub(1, -2);
    disAmmoCasingTypeMap = table_concat(disAmmoCasingTypeMap, "\n");
    disAmmoBulletTypeMap = table_concat(disAmmoBulletTypeMap, "\n");

    local disAmmoBulkSize = SandboxVars.ammomakerOptions.DisassembleAmmoBulkSize;
    local disAmmoInputMapper = "casingType;bulletType";
    local disAmmoPrimerOutput = "";
    local disAmmoPrimerOutputBulk = "";
    local disAmmoPrimerItemMap = [[]];

    if SandboxVars.ammomakerOptions.Primers == true then

        disAmmoPrimerTypeMap = table_concat(disAmmoPrimerTypeMap, "\n");

        disAmmoInputMapper = disAmmoInputMapper .. ";primerType";
        disAmmoPrimerOutput = "\n item 1 mapper:primerType,"
        disAmmoPrimerOutputBulk = "\n item " .. disAmmoBulkSize .. " mapper:primerType,"
        disAmmoPrimerItemMap = [[
            itemMapper primerType
            {
                ]] .. disAmmoPrimerTypeMap .. [[
            }
        ]];

    end

    local disAmmoScript = [[
        {
            inputs
            {
                item 1 []] .. disAmmoInputItems .. [[] mappers[]] .. disAmmoInputMapper .. [[] mode:destroy,
                item 1 tags[base:pliers;base:visegrips] mode:keep,
            }
            outputs
            {
                item 1 mapper:casingType,
                item 1 mapper:bulletType,]] .. disAmmoPrimerOutput .. [[
                item 1 ammomaker.ammomaker_GunPowderGrains,
            }
            itemMapper casingType
            {
                ]] .. disAmmoCasingTypeMap .. [[
            }
            itemMapper bulletType
            {
                ]] .. disAmmoBulletTypeMap .. [[
            }]] .. disAmmoPrimerItemMap .. [[
        }
    ]];

    ScriptManager.instance:getCraftRecipe("DisassembleAmmo"):Load("DisassembleAmmo", disAmmoScript);

    --set disassemble ammo bulk recipe data
    local disAmmoBulkScript = [[
        {
            Time = ]] .. calculateCraftingTime(5 * disAmmoBulkSize) .. [[,
            inputs
            {
                item ]] .. disAmmoBulkSize .. [[ []] .. disAmmoInputItems .. [[] flags[IsExclusive] mappers[]] .. disAmmoInputMapper .. [[] mode:destroy,
                item 1 tags[ammomaker:reloadingpress] mode:keep,
            }
            outputs
            {
                item ]] .. disAmmoBulkSize .. [[ mapper:casingType,
                item ]] .. disAmmoBulkSize .. [[ mapper:bulletType,]] .. disAmmoPrimerOutputBulk .. [[
                item 1 ammomaker.ammomaker_GunPowderGrains,
            }
            itemMapper casingType
            {
                ]] .. disAmmoCasingTypeMap .. [[
            }
            itemMapper bulletType
            {
                ]] .. disAmmoBulletTypeMap .. [[
            }]] .. disAmmoPrimerItemMap .. [[
        }
    ]];

    ScriptManager.instance:getCraftRecipe("DisassembleAmmoBulk"):Load("DisassembleAmmoBulk", disAmmoBulkScript);

    --set pack ammo parts recipe data
    packAmmoPartsInputItems = packAmmoPartsInputItems:sub(1, -2);
    packAmmoPartsTypeMap = table_concat(packAmmoPartsTypeMap, "\n");

    local packAmmoPartsScript = [[
        {
            inputs
            {
                item 25 []] .. packAmmoPartsInputItems .. [[] flags[IsFull;ItemCount;IsExclusive] mappers[ammoPartType] mode:destroy,
            }
            outputs
            {
                item 1 mapper:ammoPartType,
            }
            itemMapper ammoPartType
            {
                ]] .. packAmmoPartsTypeMap .. [[
            }
        }
    ]];

    ScriptManager.instance:getCraftRecipe("PackAmmoParts"):Load("PackAmmoParts", packAmmoPartsScript);

    --set unpack ammo parts recipe data
    unpackAmmoPartsInputItems = unpackAmmoPartsInputItems:sub(1, -2);
    unpackAmmoPartsTypeMap = table_concat(unpackAmmoPartsTypeMap, "\n");

    local unpackAmmoPartsScript = [[
        {
            inputs
            {
                item 1 []] .. unpackAmmoPartsInputItems .. [[] mappers[ammoPackType] mode:destroy,
            }
            outputs
            {
                item 25 mapper:ammoPackType,
            }
            itemMapper ammoPackType
            {
                ]] .. unpackAmmoPartsTypeMap .. [[
            }
        }
    ]];

    ScriptManager.instance:getCraftRecipe("UnpackAmmoParts"):Load("UnpackAmmoParts", unpackAmmoPartsScript);

    --set polish casing recipe data
    polCasingInputItems = polCasingInputItems:sub(1, -2);
    polCasingCasingTypeMap = table_concat(polCasingCasingTypeMap, "\n");

    local polCasingScript = [[
        {
            inputs
            {
                item 1 []] .. polCasingInputItems .. [[] mappers[casingType] mode:destroy,
                item 1 [ammomaker.ammomaker_PolishingCompound],
                item 1 [Base.Toothbrush;Base.GrillBrush;Base.SteelWool] mode:keep,
            }
            outputs
            {
                item 1 mapper:casingType,
            }
            itemMapper casingType
            {
                ]] .. polCasingCasingTypeMap .. [[
            }
        }
    ]];

    ScriptManager.instance:getCraftRecipe("PolishCasing"):Load("PolishCasing", polCasingScript);

    --set make mold bullets recipe data
    makeMoldBulletsBulletInputItems = makeMoldBulletsBulletInputItems:sub(1, -2);
    makeMoldBulletsMoldInputItems = makeMoldBulletsMoldInputItems:sub(1, -2);
    makeMoldBulletsTypeMap = table_concat(makeMoldBulletsTypeMap, "\n");

    local makeMoldBulletsScript = [[
        {
		    inputs
		    {
		    	item 1 [ammomaker.ammomaker_Mold;]] .. makeMoldBulletsMoldInputItems .. [[] mode:destroy,
		    	item 1 []] .. makeMoldBulletsBulletInputItems .. [[] flags[ItemCount] mappers[bulletType] mode:keep,
                item 1 [*] mode:keep flags[ItemIsFluid;HandcraftOnly],
		    	-fluid 0.5 categories[Water] mode:mixture,
		    }
		    outputs
		    {
		    	item 1 mapper:bulletType,
		    }
		    itemMapper bulletType
		    {
		    	]] .. makeMoldBulletsTypeMap .. [[
		    }
        }
    ]];

    ScriptManager.instance:getCraftRecipe("MakeMoldBullets"):Load("MakeMoldBullets", makeMoldBulletsScript);

    --set make hollow point bullet recipe data
    if not recipesInactive["MakeHollowPointBullet"] then

        makeHollowPointBulletInputItems = makeHollowPointBulletInputItems:sub(1, -2);
        makeHollowPointBulletTypeMap = table_concat(makeHollowPointBulletTypeMap, "\n");

        local makeHollowPointBulletScript = [[
            {
	    	    inputs
	    	    {
	    	    	item 1 []] .. makeHollowPointBulletInputItems .. [[] mappers[bulletType] mode:destroy,
                    item 1 [Base.SmallFileSet] mode:keep,
	    	    }
	    	    outputs
	    	    {
	    	    	item 1 mapper:bulletType,
	    	    }
	    	    itemMapper bulletType
	    	    {
	    	    	]] .. makeHollowPointBulletTypeMap .. [[
	    	    }
            }
        ]];

        ScriptManager.instance:getCraftRecipe("MakeHollowPointBullet"):Load("MakeHollowPointBullet", makeHollowPointBulletScript);

    end
    
    --set make tracer bullet recipe data
    if not recipesInactive["MakeTracerBullet"] then

        makeTracerBulletInputItems = makeTracerBulletInputItems:sub(1, -2);
        makeTracerBulletTypeMap = table_concat(makeTracerBulletTypeMap, "\n");

        local makeTracerBulletScript = [[
            {
	    	    inputs
	    	    {
	    	    	item 1 []] .. makeTracerBulletInputItems .. [[] mappers[bulletType] mode:destroy,
                    item 1 [ammomaker.ammomaker_PyroPaste],
                    item 1 [Base.SmallFileSet] mode:keep,
	    	    }
	    	    outputs
	    	    {
	    	    	item 1 mapper:bulletType,
	    	    }
	    	    itemMapper bulletType
	    	    {
	    	    	]] .. makeTracerBulletTypeMap .. [[
	    	    }
            }
        ]];

        ScriptManager.instance:getCraftRecipe("MakeTracerBullet"):Load("MakeTracerBullet", makeTracerBulletScript);

    end

    --set recycle bullets / shots recipe data
    recycleBulletsShotsTypeMap = table_concat(recycleBulletsShotsTypeMap, "\n");

    local recycleBulletsShotsScript = [[
        {
		    inputs
		    {
		        item ]] .. constructMultiCountInput(recycleBulletsShotsTypeBulk) .. [[ mappers[bulletType] mode:destroy flags[IsExclusive],
		        item 1 tags[base:hammer] mode:keep flags[MayDegradeLight],
		    }
		    outputs
		    {
		    	item 1 mapper:bulletType,
		    }
		    itemMapper bulletType
		    {
		    	]] .. recycleBulletsShotsTypeMap .. [[
		    }
        }
    ]];

    ScriptManager.instance:getCraftRecipe("RecycleBulletsShots"):Load("RecycleBulletsShots", recycleBulletsShotsScript);

    --set recycle casings recipe data
    recycleCasingsTypeMap = table_concat(recycleCasingsTypeMap, "\n");

    local recycleCasingsScript = [[
        {
		    inputs
		    {
		        item ]] .. constructMultiCountInput(recycleCasingsTypeBulk) .. [[ mappers[casingType] mode:destroy flags[IsExclusive],
		        item 1 tags[base:hammer] mode:keep flags[MayDegradeLight],
                item 1 tags[base:metalworkingchisel] mode:keep flags[MayDegradeLight],
		    }
		    outputs
		    {
		    	item 2 mapper:casingType,
		    }
		    itemMapper casingType
		    {
		    	]] .. recycleCasingsTypeMap .. [[
		    }
        }
    ]];

    ScriptManager.instance:getCraftRecipe("RecycleCasings"):Load("RecycleCasings", recycleCasingsScript);

    --set recycle hulls recipe data
    local recycleHullsScript = [[
        {
		    inputs
		    {
		        item ]] .. constructMultiCountInput(recycleHullsTypeBulk) .. [[ mode:destroy flags[IsExclusive],
		        item 1 tags[base:hammer] mode:keep flags[MayDegradeLight],
                item 1 tags[base:metalworkingchisel] mode:keep flags[MayDegradeLight],
		    }
		    outputs
		    {
			    item 2 ammomaker.ammomaker_RecBrass,
			    item 1 ammomaker.ammomaker_RecPlastic,
		    }
        }
    ]];

    ScriptManager.instance:getCraftRecipe("RecycleHulls"):Load("RecycleHulls", recycleHullsScript);

    --set dissolve bird excrement recipe data
    local dissBirdExInputItems = "ammomaker.ammomaker_BirdExcrement;Base.Dung_Chicken;Base.Dung_Turkey"

    if getActivatedMods():contains('CTPigeons') then
        dissBirdExInputItems = dissBirdExInputItems .. ";CTPigeons.Dung_Pigeon";
    end

    local dissBirdExScript = [[
        {
		    inputs
		    {
		    	item 1 [Base.Pot;Base.PotForged] flags[InheritCondition;ItemIsFluid;HandcraftOnly] mappers[potType] mode:destroy,
		    	-fluid 1.5 categories[Water] mode:mixture,
		    	item 100 []] .. dissBirdExInputItems .. [[],
		    }
		    outputs
		    {
		    	item 1 mapper:potType,
		    }
		    itemMapper potType
		    {
		    	ammomaker.ammomaker_PotOfBirdExcrement = Base.Pot,
		    	ammomaker.ammomaker_PotForgedOfBirdExcrement = Base.PotForged,
		    }
        }
    ]];

    ScriptManager.instance:getCraftRecipe("DissolveBirdExcrement"):Load("DissolveBirdExcrement", dissBirdExScript);

    --set extract nitre recipe data
    local extNitreScript = [[
        {
            inputs
		    {
		    	item 1 [ammomaker.ammomaker_PotOfBirdExcrement;ammomaker.ammomaker_PotForgedOfBirdExcrement] mappers[potType],
		    	item 2 [ammomaker.ammomaker_FilterPaper],
		    	item 2 [Base.RippedSheets],
		    }
		    outputs
		    {
                item ]] .. SandboxVars.ammomakerOptions.NitreYield .. [[ ammomaker.ammomaker_Nitre,
                item 2 Base.RippedSheetsDirty,
                item 1 mapper:potType,
		    }
		    itemMapper potType
		    {
		    	Base.Pot = ammomaker.ammomaker_PotOfBirdExcrement,
		    	Base.PotForged = ammomaker.ammomaker_PotForgedOfBirdExcrement,
		    }
        }
    ]];

    ScriptManager.instance:getCraftRecipe("ExtractNitre"):Load("ExtractNitre", extNitreScript);

    --set make primer recipe data
    local makePrimerBulkSize = SandboxVars.ammomakerOptions.MakePrimerBulkSize;

    local makePrimerSScript = [[
        {
            Time = ]] .. calculateCraftingTime(5 * makePrimerBulkSize) .. [[,
		    inputs
		    {
		    	item ]] .. makePrimerBulkSize .. [[ [ammomaker.ammomaker_PrimerCupsS],
		    	item ]] .. makePrimerBulkSize .. [[ [ammomaker.ammomaker_PrimerCompound],
		    }
		    outputs
		    {
		    	item ]] .. makePrimerBulkSize .. [[ ammomaker.ammomaker_PrimerS,
		    }
        }
    ]];

    ScriptManager.instance:getCraftRecipe("MakePrimerS"):Load("MakePrimerS", makePrimerSScript);

    local makePrimerMScript = [[
        {
            Time = ]] .. calculateCraftingTime(5 * makePrimerBulkSize) .. [[,
		    inputs
		    {
		    	item ]] .. makePrimerBulkSize .. [[ [ammomaker.ammomaker_PrimerCupsM],
		    	item ]] .. makePrimerBulkSize * 2 .. [[ [ammomaker.ammomaker_PrimerCompound],
		    }
		    outputs
		    {
		    	item ]] .. makePrimerBulkSize .. [[ ammomaker.ammomaker_PrimerM,
		    }
        }
    ]];

    ScriptManager.instance:getCraftRecipe("MakePrimerM"):Load("MakePrimerM", makePrimerMScript);

    local makePrimerLScript = [[
        {
            Time = ]] .. calculateCraftingTime(5 * makePrimerBulkSize) .. [[,
		    inputs
		    {
		    	item ]] .. makePrimerBulkSize .. [[ [ammomaker.ammomaker_PrimerCupsL],
		    	item ]] .. makePrimerBulkSize * 4 .. [[ [ammomaker.ammomaker_PrimerCompound],
		    }
		    outputs
		    {
		    	item ]] .. makePrimerBulkSize .. [[ ammomaker.ammomaker_PrimerL,
		    }
        }
    ]];

    ScriptManager.instance:getCraftRecipe("MakePrimerL"):Load("MakePrimerL", makePrimerLScript);    

    --set make pipe bomb recipe data
    local makePipeBombScript = [[
        {
            inputs
		    {
                item 3 [Base.ElectronicsScrap],
                item 1 [Base.MetalPipe;Base.MetalPipe_Broken],
                item 250 [ammomaker.ammomaker_GunPowderGrains],
                item 1 [Base.Twine],
                item 1 tags[base:metalsaw;base:smallsaw] mode:keep flags[MayDegradeLight],
		    }
		    outputs
		    {
                item 1 Base.PipeBomb,
		    }
        }
    ]];

    local makePipeBombRecipe = ScriptManager.instance:getCraftRecipe("MakePipeBomb");
    makePipeBombRecipe:getInputs():clear();
    makePipeBombRecipe:getOutputs():clear();
    makePipeBombRecipe:Load("MakePipeBomb", makePipeBombScript);

    --set make firecracker recipe data
    local makeFirecrackerScript = [[
        {
            inputs
            {
                item 1 tags[base:scissors] mode:keep flags[IsNotDull],
                item 1 [Base.Glue],
                item 2 [ammomaker.ammomaker_GunPowderGrains],
                item 1 [Base.SheetPaper2;Base.GraphPaper;Base.Brochure;Base.Flier;Base.Paperwork;Base.LetterHandwritten;Base.Doodle;Base.DoodleKids;Base.GenericMail],
                item 1 [Base.Twine],
            }
            outputs
            {
                item 1 Base.Firecracker_Crafted,
            }
        }
    ]];

    local makeFirecrackerRecipe = ScriptManager.instance:getCraftRecipe("MakeFirecracker");
    makeFirecrackerRecipe:getInputs():clear();
    makeFirecrackerRecipe:getOutputs():clear();
    makeFirecrackerRecipe:Load("MakeFirecracker", makeFirecrackerScript);

    --set recycle brass and forge door knob recipe data
    local recBrassInputItems = "Base.ToyBadge;Base.Badge;Base.Medal_Bronze;Base.Medal_Silver;Base.Medal_Gold;Base.Padlock;Base.BrassScrap;Base.BrassNameplate;Base.Trumpet;Base.Saxophone;Base.TrophyBronze;Base.TrophySilver;Base.TrophyGold"

    if SandboxVars.ammomakerOptions.BrassDoorknobs == true then

        recBrassInputItems = recBrassInputItems .. ";Base.Doorknob";

        local forgeDoorKnobScript = [[
            {
                inputs
                {
                    item 2 tags[base:charcoal],
                    item 10 [ammomaker.ammomaker_RecBrass],
                    item 1 tags[base:ballpeenhammer] mode:keep flags[MayDegradeLight],
                    item 1 tags[base:metalworkingpliers] mode:keep flags[MayDegradeLight],
                    item 1 tags[base:smallpunch] mode:keep,
                    item 1 tags[base:smallfiles] mode:keep,
                }
                outputs
                {
                    item 1 Base.Doorknob,
                }
            }
        ]];

        local forgeDoorKnobRecipe = ScriptManager.instance:getCraftRecipe("Forge_Door_Knob");
        forgeDoorKnobRecipe:getInputs():clear();
        forgeDoorKnobRecipe:getOutputs():clear();
        forgeDoorKnobRecipe:Load("Forge_Door_Knob", forgeDoorKnobScript);

    end

    local recBrassScript = [[
        {
	        inputs
	        {
	        	item 1 []] .. recBrassInputItems ..[[] flags[IsEmpty;ItemCount] mode:destroy,
	        	item 1 tags[base:hammer] mode:keep flags[MayDegradeLight],
	        	item 1 tags[base:metalworkingchisel] mode:keep flags[MayDegradeLight],
	        }
	        outputs
	        {
	        	item 1 ammomaker.ammomaker_RecBrass,
	        	/* add more recycled brass depending on input via recipeCode */
	        }
        }
    ]];

    local recBrassRecipe = ScriptManager.instance:getCraftRecipe("RecycleBrass");
    recBrassRecipe:Load("RecycleBrass", recBrassScript);

    --set collect seeds recipe data
    if SandboxVars.ammomakerOptions.CollectAdditionalSeeds == true then

        local collectSeedsScript = "{ OnCreate = RecipeCodeOnCreate.CollectAdditionalSeeds, }";
        local collectSeedsRecipe = ScriptManager.instance:getCraftRecipe("CollectSeeds");
        collectSeedsRecipe:Load("CollectSeeds", collectSeedsScript);
    
    end

    --set recipe icons
    for recipeName, iconPath in pairs(recipeIcons) do

        local recipe = ScriptManager.instance:getCraftRecipe(recipeName);

        if recipe then recipe:overrideIconTexture(getTexture(iconPath)) end

    end

    --set recipe skill parameters
    for recipeName, skillParams in pairs(magazineRecipesSkillParams) do

        local recipeScript = skillParams[SandboxVars.ammomakerOptions.SpawnRecipeMagazines];
        local recipe = ScriptManager.instance:getCraftRecipe(recipeName);

        recipe:Load(recipeName, recipeScript);

    end

    --set learned recipes for casing related ammo world magazines
    for magazineName, magazineRecipes in pairs(magazineLearnedRecipes) do

        for i = #magazineRecipes, 1, -1 do

            if recipesInactive[magazineRecipes[i]] then
                table_remove(magazineRecipes, i);
            end

        end

        ScriptManager.instance:getSpecificItem("ammomaker." .. magazineName):Load(magazineName, "{ LearnedRecipes = " .. table_concat(magazineRecipes, ";") .. ", }");

    end

end

local function updateRecipesInactive()

    --add base game gather gunpowder recipe to inactive recipes table
    recipesInactive["GatherGunpowder"]				    = true;

    --add make pyro paste recipe to inactive recipes table if not used
    if recipesInactive["MakeTracerBullet"] and recipesInactive["MakePyroFiller12"] then

        recipesInactive["MakePyroPaste"]			    = true;

    end

	--add primer recipes to inactive recipes table if primers are inactive
	if SandboxVars.ammomakerOptions.Primers == false then

        --craft recipes
		recipesInactive["MakeWoodAsh"]				    = true;
		recipesInactive["DissolveWoodAsh"]			    = true;
		recipesInactive["ExtractPotash"]			    = true;
		recipesInactive["DissolveSalt"]				    = true;
		recipesInactive["GenerateChlorate"]			    = true;
		recipesInactive["MakePotassiumChlorate"]	    = true;
		recipesInactive["MakePrimerCompound"]		    = true;
		recipesInactive["MakePrimerCupsS"]			    = true;
		recipesInactive["MakePrimerCupsM"]			    = true;
		recipesInactive["MakePrimerCupsL"]			    = true;
		recipesInactive["MakePrimerS"]				    = true;
		recipesInactive["MakePrimerM"]				    = true;
		recipesInactive["MakePrimerL"]				    = true;

        --entity recipes
        recipesInactive["ammomaker_ElectrolysisSetup"]  = true;

	end

    --add convert ammo recipes from supported mods to inactive recipes table dependent on sandbox option
    if SandboxVars.ammomakerOptions.AllowConvertRecipes == false then

        for _, recipe in ipairs(externalConvertRecipes) do

            recipesInactive[recipe]					    = true;

        end

    end

    --deactivate inactive recipes
    local deactivatedRecipe = "{ NeedToBeLearn = True, inputs {item 1 [ammomaker.ammomaker_NA],} outputs {} }";
    local hiddenRecipe = "{ OnAddToMenu = False, NeedToBeLearn = True, inputs {item 1 [ammomaker.ammomaker_NA],} outputs {} }";

    for recipeName, recipeInactive in pairs(recipesInactive) do

        local recipe = ScriptManager.instance:getCraftRecipe(recipeName);

        if recipe then

            recipe:overrideIconTexture(getTexture(""));
            recipe:getInputs():clear();
            recipe:getOutputs():clear();

            if SandboxVars.ammomakerOptions.ShowHiddenRecipes == false then

                recipe:Load(recipeName, hiddenRecipe);

            else

                recipe:Load(recipeName, deactivatedRecipe);

            end

            recipe:overrideTranslationName("_ N/A _ " .. recipe:getTranslationName());

        end

    end
    
end

local function initRecipes()

    updateCraftingTimes();
    updateCraftRecipes();
    updateRecipesInactive();

end

Events.OnInitGlobalModData.Add(initRecipes);