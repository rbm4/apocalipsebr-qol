

--recipe on create disasseble ammo incl. bulk

function RecipeCodeOnCreate.DisassembleAmmo(craftRecipeData, character)

	local table_insert = table.insert;

	--get craft recipe data
	local inventory = character:getInventory();
	local outputItems = craftRecipeData:getAllCreatedItems();

	local outputBulletInstances = {};
	local outputCasingInstances = {};
	local outputGrainsInstances = {};

	for i = 0, outputItems:size() - 1 do

		local outputItemFullType = outputItems:get(i):getFullType();

		if ammoMakerAmmoParts[outputItemFullType] then

			if ammoMakerAmmoParts[outputItemFullType].partClass == "Projectile" then

				table_insert(outputBulletInstances, outputItems:get(i));

			elseif ammoMakerAmmoParts[outputItemFullType].partClass == "Casing" or ammoMakerAmmoParts[outputItemFullType].partClass == "Hull" then

				table_insert(outputCasingInstances, outputItems:get(i));

			end

		else

			table_insert(outputGrainsInstances, outputItems:get(i));

		end

	end

	--get ammo data
	local ammoItemType = craftRecipeData:getAllConsumedItems():get(0):getFullType();
	local ammoData = ammoMakerGetAmmoData(ammoItemType);

	--set model and icon on output casing instances
	for _, outputCasingInstance in ipairs(outputCasingInstances) do

    	if SandboxVars.ammomakerOptions.CasingModelsCalibre == true then
			outputCasingInstance:getModData().worldStaticModel = ammoData.casingModel;
    	end
    	if SandboxVars.ammomakerOptions.CasingIconsCalibre == true then
			outputCasingInstance:getModData().customInventoryIcon = ammoData.casingIcon;
    	end

		outputCasingInstance:syncItemFields();

	end

	--remove original outputGrainsInstances
	for i = #outputGrainsInstances, 1, -1 do
		outputGrainsInstances[i]:Remove();
	end

	--get grains amount for ammo type
	local grainsAmount = ammoData.grainsAmount / 100;

	--multiply grains amount if bulk disassembly
	if #outputCasingInstances > 1 then
		grainsAmount = grainsAmount * #outputCasingInstances;
	end

	--get total output grains items and units
	local grainsItemCount = math.floor(grainsAmount);
	local grainsUnitCount = grainsAmount - grainsItemCount;

	if grainsItemCount > 0 then
		ammoMakerAddItemTypeToInventory(inventory, "ammomaker.ammomaker_GunPowderGrains", grainsItemCount);
	end

	if grainsUnitCount > 0 then
		local grainsInstance = instanceItem("ammomaker.ammomaker_GunPowderGrains", grainsUnitCount);
		ammoMakerAddItemToInventory(inventory, grainsInstance);
	end

	--add additional bullets to player inventory if bullets count > 1 and consolidate shots if bulk disassembly
	if ammoData.bulletCount > 1 then

		local bulletType = ammoData.bulletType;
		local bulletCount = ammoData.bulletCount / 100;

		--remove original outputBulletInstances
		for i = #outputBulletInstances, 1, -1 do
			outputBulletInstances[i]:Remove();
		end

		--multiply bullet count if bulk disassembly
		if #outputCasingInstances > 1 then
			bulletCount = bulletCount * #outputCasingInstances;
		end

		--get total output bullet items and units
		local bulletItemCount = math.floor(bulletCount);
		local bulletUnitCount = bulletCount - bulletItemCount;

		if bulletItemCount > 0 then
			ammoMakerAddItemTypeToInventory(inventory, bulletType, bulletItemCount);
		end

		if bulletUnitCount > 0 then
			local bulletInstance = instanceItem(bulletType, bulletUnitCount);
			ammoMakerAddItemToInventory(inventory, bulletInstance);
		end

	end

end

--recipe on create items

function RecipeCodeOnCreate.MakeGunpowder(craftRecipeData, character)

	local inventory = character:getInventory();
	local outputItems = craftRecipeData:getAllCreatedItems();

	for i = 0, outputItems:size() - 1 do
		outputItems:get(i):Remove();
	end

	local gunpowderInstance = instanceItem("Base.GunPowder", 0.4);
	ammoMakerAddItemToInventory(inventory, gunpowderInstance);

end

function RecipeCodeOnCreate.SetPotConditionOnReturn(craftRecipeData, character)

	local inventory = character:getInventory();
	local inputPot = craftRecipeData:getAllConsumedItems():get(0);
	local inputPotCondition = inputPot:getCondition();

	local outputItems = craftRecipeData:getAllCreatedItems()
	local outputPot = outputItems:get(outputItems:size() - 1);

	outputPot:setCondition(inputPotCondition);

	ammoMakerAddItemToInventory(inventory, outputPot);

end

function RecipeCodeOnCreate.MakeBrassCatcher(craftRecipeData, character)

	sendServerCommand("ammomaker", "updateInventoryPage", {});

end

function RecipeCodeOnCreate.MakeBullets(craftRecipeData, character)

	local inputMold = craftRecipeData:getAllConsumedItems():get(0);
	local outputMold = craftRecipeData:getAllCreatedItems():get(craftRecipeData:getAllCreatedItems():size() - 1);

	if inputMold:getWorldItem() then

		ammoMakerWorldAddItemAtItemPos(outputMold, inputMold);

	end

end

function RecipeCodeOnCreate.MakeMoldBullets(craftRecipeData, character)

	local inputMold = craftRecipeData:getAllConsumedItems():get(0);
	local outputMold = craftRecipeData:getAllCreatedItems():get(0);

	if inputMold:getWorldItem() then

		ammoMakerWorldAddItemAtItemPos(outputMold, inputMold);

	end

end

function RecipeCodeOnCreate.RecycleBrass(craftRecipeData, character)

	local inventory = character:getInventory();
	local itemType = craftRecipeData:getAllConsumedItems():get(0):getType();

	local brassData = {
		["ToyBadge"]										= 1,
		["Badge"]											= 1,
		["Medal_Bronze"]									= 2,
		["Medal_Silver"]									= 2,
		["Medal_Gold"]										= 2,
		["Padlock"]											= 2,
		["BrassScrap"]										= 4,
		["BrassNameplate"]									= 9,
		["Doorknob"]										= 9,
		["Trumpet"]											= 9,
		["Saxophone"]										= 29,
		["TrophyBronze"]									= 29,
		["TrophySilver"]									= 29,
		["TrophyGold"]										= 29,
	};

	if brassData[itemType] then

		ammoMakerAddItemTypeToInventory(inventory, "ammomaker.ammomaker_RecBrass", brassData[itemType]);

	end

end

function RecipeCodeOnCreate.RecyclePlastic(craftRecipeData, character)

	local inventory = character:getInventory();
	local itemType = craftRecipeData:getAllConsumedItems():get(0):getType();

	local plasticData = {
		["CatToy"]											= 1,
		["Comb"]											= 1,
		["Dice"]											= 1,
		["PokerChips"]										= 1,
		["Razor"]											= 1,
		["Toothbrush"]										= 1,
		["MeasuringTape"]									= 1,
		["Yoyo"]											= 1,
		["PonchoGarbageBag"]								= 1,
		["Skirt_Normal_Garbage"]							= 1,
		["Skirt_Long_Garbage"]								= 1,
		["Bleach"]											= 1,
		["Hat_DustMask"]									= 1,
		["MarkerBlack"]										= 1,
		["MarkerBlue"]										= 1,
		["MarkerGreen"]										= 1,
		["MarkerRed"]										= 1,
		["Disc_Retail"]										= 2,
		["Funnel"]											= 2,
		["TakeoutBox_Styrofoam"]							= 2,
		["DogChew"]											= 2,
		["CleaningLiquid2"]									= 2,
		["Cube"]											= 4,
		["VHS_Retail"]										= 4,
		["VHS_Home"]										= 4,
		["ToiletBrush"]										= 5,
		["Bag_FluteCase"]									= 9,
		["Bag_ProtectiveCase"]								= 9,
		["Bag_ProtectiveCase_Survivalist"]					= 9,
		["Bag_ProtectiveCase_Tools"]						= 9,
		["Bag_ProtectiveCaseBulky"]							= 9,
		["Bag_ProtectiveCaseBulky_Audio"]					= 9,
		["Bag_ProtectiveCaseBulky_HAMRadio1"]				= 9,
		["Bag_ProtectiveCaseBulky_SCBA"]					= 9,
		["Bag_ProtectiveCaseBulky_Survivalist"]				= 9,
		["Bag_ProtectiveCaseBulkyAmmo"]						= 9,
		["Bag_ProtectiveCaseBulkyAmmo_308"]					= 9,
		["Bag_ProtectiveCaseBulkyAmmo_38"]					= 9,
		["Bag_ProtectiveCaseBulkyAmmo_44"]					= 9,
		["Bag_ProtectiveCaseBulkyAmmo_45"]					= 9,
		["Bag_ProtectiveCaseBulkyAmmo_556"]					= 9,
		["Bag_ProtectiveCaseBulkyAmmo_9mm"]					= 9,
		["Bag_ProtectiveCaseBulkyAmmo_Hunting"]				= 9,
		["Bag_ProtectiveCaseBulkyAmmo_ShotgunShells"]		= 9,
		["Bag_ProtectiveCaseBulkyHazard"]					= 9,
		["Bag_ProtectiveCaseBulkyMilitary"]					= 9,
		["Bag_ProtectiveCaseBulkyMilitary_HAMRadio2"]		= 9,
		["Bag_ProtectiveCaseMilitary"]						= 9,
		["Bag_ProtectiveCaseMilitary_Medical"]				= 9,
		["Bag_ProtectiveCaseMilitary_Tools"]				= 9,
		["Bag_ProtectiveCaseSmall"]							= 9,
		["Bag_ProtectiveCaseSmall_Armorer"]					= 9,
		["Bag_ProtectiveCaseSmall_Electronics"]				= 9,
		["Bag_ProtectiveCaseSmall_FirstAid"]				= 9,
		["Bag_ProtectiveCaseSmall_KeyCutting"]				= 9,
		["Bag_ProtectiveCaseSmall_Pistol1"]					= 9,
		["Bag_ProtectiveCaseSmall_Pistol2"]					= 9,
		["Bag_ProtectiveCaseSmall_Pistol3"]					= 9,
		["Bag_ProtectiveCaseSmall_Revolver1"]				= 9,
		["Bag_ProtectiveCaseSmall_Revolver2"]				= 9,
		["Bag_ProtectiveCaseSmall_Revolver3"]				= 9,
		["Bag_ProtectiveCaseSmall_Survivalist"]				= 9,
		["Bag_ProtectiveCaseSmall_WalkieTalkie"]			= 9,
		["Bag_ProtectiveCaseSmall_WalkieTalkiePolice"]		= 9,
		["Bag_ProtectiveCaseSmallMilitary"]					= 9,
		["Bag_ProtectiveCaseSmallMilitary_FirstAid"]		= 9,
		["Bag_ProtectiveCaseSmallMilitary_Pistol1"]			= 9,
		["Bag_ProtectiveCaseSmallMilitary_WalkieTalkie"]	= 9,
		["Bag_RifleCase"]									= 9,
		["Bag_RifleCase_Police"]							= 9,
		["Bag_RifleCase_Police2"]							= 9,
		["Bag_RifleCase_Police3"]							= 9,
		["Bag_RifleCaseGreen"]								= 9,
		["Bag_RifleCaseGreen2"]								= 9,
		["Bag_SaxophoneCase"]								= 9,
		["Bag_ShotgunCase_Police"]							= 9,
		["Bag_ShotgunCaseGreen"]							= 9,
		["Bag_TrumpetCase"]									= 9,
		["Bag_ViolinCase"]									= 9,
		["Lunchbox"]										= 9,
		["Lunchbox2"]										= 9,
		["Pipe"]											= 9,
		["PlasticTray"]										= 9,
		["RifleCase1"]										= 9,
		["RifleCase2"]										= 9,
		["RifleCase3"]										= 9,
		["RifleCase4"]										= 9,
		["ShotgunCase1"]									= 9,
		["ShotgunCase2"]									= 9,
		["CuttingBoardPlastic"]								= 9,
		["Cooler"]											= 14,
		["Cooler_Beer"]										= 14,
		["Cooler_Meat"]										= 14,
		["Cooler_Seafood"]									= 14,
		["Cooler_Soda"]										= 14,
		["Tacklebox"]										= 14,
		["PetrolCan"]										= 15,
		["ShinKneeGuard_L"]									= 19,
		["ShinKneeGuard_L_Baseball"]						= 19,
		["ShinKneeGuard_L_Baseball"]						= 19,
		["ShinKneeGuard_L_IceHockey"]						= 19,
		["ShinKneeGuard_L_Protective"]						= 19,
		["ShinKneeGuard_L_TINT"]							= 19,
		["ShinKneeGuard_R"]									= 19,
		["ShinKneeGuard_R_Baseball"]						= 19,
		["ShinKneeGuard_R_Baseball"]						= 19,
		["ShinKneeGuard_R_IceHockey"]						= 19,
		["ShinKneeGuard_R_Protective"]						= 19,
		["ShinKneeGuard_R_TINT"]							= 19,
	};

	if plasticData[itemType] then

		ammoMakerAddItemTypeToInventory(inventory, "ammomaker.ammomaker_RecPlastic", plasticData[itemType]);

	end

end

function RecipeCodeOnCreate.MakeFilterPaper(craftRecipeData, character)

	local inventory = character:getInventory();
	local itemType = craftRecipeData:getAllConsumedItems():get(0):getType();

	local paperData = {
		["Notepad"]											= 1,
		["Notebook"]										= 9,
		["Journal"]											= 19,
	};

	if paperData[itemType] then

		ammoMakerAddItemTypeToInventory(inventory, "ammomaker.ammomaker_FilterPaper", paperData[itemType]);

	end

end

function RecipeCodeOnCreate.RecycleJewelryChain(craftRecipeData, character)

	local inventory = character:getInventory();
	local itemType = craftRecipeData:getAllConsumedItems():get(0):getType();

	local jewelryChainData = {
		["Necklace_Gold"]									= 1,
		["NecklaceLong_Gold"]								= 2,
		["Necklace_Silver"]									= 1,
		["Necklace_SilverCrucifix"]							= 1,
		["NecklaceLong_Silver"]								= 2,
		["Necklace_DogTag"]									= 1,
		["Necklace_DogTag_Female"]							= 1,
		["Necklace_DogTag_Male"]							= 1,
	};

	if jewelryChainData[itemType] then

		ammoMakerAddItemTypeToInventory(inventory, "ammomaker.ammomaker_JewelryChain", jewelryChainData[itemType]);

	end

end

function RecipeCodeOnCreate.CollectAdditionalSeeds(craftRecipeData, character)

	local inventory = character:getInventory();
	local itemType = craftRecipeData:getAllCreatedItems():get(0):getType();

	print(itemType);

	local seedsData = {
		["BellPepperSeed"]									= 8,
		["CucumberSeed"]									= 10,
		["HabaneroSeed"]									= 5,
		["JalapenoSeed"]									= 5,
		["PumpkinSeed"]										= 20,
		["StrewberrieSeed"]									= 4,
		["TomatoSeed"]										= 10,
		["WatermelonSeed"]									= 20,
		["ZucchiniSeed"]									= 10,
	};

	if seedsData[itemType] then

		local randomInstance = newrandom();
		local seedsAmount = randomInstance:random(seedsData[itemType]);

		ammoMakerAddItemTypeToInventory(inventory, itemType, seedsAmount);

	end

end