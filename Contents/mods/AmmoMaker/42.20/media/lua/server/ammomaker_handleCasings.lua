

local modDataIds = require("ammomaker_modDataIds");

local HBVCEF = false;
local SpentCasingPhysics;

if getActivatedMods():contains('HBVCEFb42') then
    HBVCEF = true
    SpentCasingPhysics = require("SpentCasingPhysics/Init");
end

--get ammo maker spent round count for specific weapon by id
local function getSpendtRoundCount(weaponID)

    local spentRoundTable = ModData.get(modDataIds.spentRoundCounts);

    if spentRoundTable and spentRoundTable[weaponID] then

        return spentRoundTable[weaponID]

    else

        return 0

    end

end

--set ammo maker spent round count for specific weapon by id
local function setSpendtRoundCount(weaponID, count)

    local spentRoundTable = ModData.getOrCreate(modDataIds.spentRoundCounts);

    spentRoundTable[weaponID] = count;

    ModData.add(modDataIds.spentRoundCounts, spentRoundTable);

end

--increment ammo maker spent round count for specific weapon
local function incrementSpendtRoundCount(args)

    local weaponID = args.weapon:getID();
    local count = getSpendtRoundCount(weaponID);

    count = count + 1;

    setSpendtRoundCount(weaponID, count);

    --register possible weapon ammo type
    local ammoItemType = args.ammo;
    local weaponAmmoTypesTable = ModData.getOrCreate(modDataIds.weaponAmmoTypes);
    
    if not weaponAmmoTypesTable[weaponID] then
        weaponAmmoTypesTable[weaponID] = {}
    end

    if not weaponAmmoTypesTable[weaponID][ammoItemType] then
        weaponAmmoTypesTable[weaponID][ammoItemType] = true;
        ModData.add(modDataIds.weaponAmmoTypes, weaponAmmoTypesTable);
    end

end

--add casing (and optional item) to the world inventory at player location
local function addCasingToWorld(player, args, casingInstance, optionalType)

    local weapon = args.weapon;

    if HBVCEF == true then

        local params = SpentCasingPhysics.WeaponEjectionPortParams[weapon:getFullType()] or SpentCasingPhysics.DefaultEjectionPortParams[weapon:getWeaponReloadType()];

        SpentCasingPhysics.doSpawnCasing(player, weapon, params, false, casingInstance);

        if optionalType then

            SpentCasingPhysics.doSpawnCasing(player, weapon, params, false, optionalType);

        end

    else

        local square = player:getCurrentSquare();

        ammoMakerAddItemToWorld(square, casingInstance, true);

        if optionalType then

            local optionalInstance = instanceItem(optionalType);
            ammoMakerAddItemToWorld(square, optionalInstance, true);

        end

    end

end

--add casing (and optional item) to specific inventory (e.g. brass catcher)
local function addCasingToInventory(inventory, casingInstance, optionalType)

    ammoMakerAddItemToInventory(inventory, casingInstance);

    if optionalType then

        local optionalInstance = instanceItem(optionalType);
        ammoMakerAddItemToInventory(inventory, optionalInstance);

    end

end

--randomly return item types of fired casings and old variants (ratio based on sandbox option), and return optional item types for given weapon
local function getItemsForSpawn(args)

    local ammoItemType = args.ammo;
    local ammoData = ammoMakerGetAmmoData(ammoItemType);
    local optionalType = ammoMakerGetDropExtraDataItemType(ammoData.dropExtraData, args.weapon:getFullType());

    local randomInstance = newrandom();
    local randomPercentage = randomInstance:random(100);

    if randomPercentage <= SandboxVars.ammomakerOptions.OldCasingsPercentage or ammoMakerAmmoParts[ammoData.casingType].partClass == "Hull" then

        local casingInstanceOld = instanceItem(ammoMakerAmmoParts[ammoData.casingType].partOld);

        if SandboxVars.ammomakerOptions.CasingModelsCalibre == true then
            casingInstanceOld:getModData().worldStaticModel = ammoData.casingModelOld;
        end

        if SandboxVars.ammomakerOptions.CasingIconsCalibre == true then
            casingInstanceOld:getModData().customInventoryIcon = ammoData.casingIconOld;
        end

        return casingInstanceOld, optionalType

    else

        local casingInstanceFired = instanceItem(ammoMakerAmmoParts[ammoData.casingType].partFired);

        if SandboxVars.ammomakerOptions.CasingModelsCalibre == true then
            casingInstanceFired:getModData().worldStaticModel = ammoData.casingModel;
        end

        if SandboxVars.ammomakerOptions.CasingIconsCalibre == true then
            casingInstanceFired:getModData().customInventoryIcon = ammoData.casingIcon;
        end

        return casingInstanceFired, optionalType

    end

end

--return casings (and optional items) for all firearms to world or player inventories, dependent on brass catchers, inventory space, and reload or attack actions
local function handleCasingSpawn(player, args, reload)

    local inventory = player:getInventory();

    local casingInstance, optionalType = getItemsForSpawn(args);

    local weight = getScriptManager():FindItem(casingInstance:getFullType()):getActualWeight();
    if optionalType then
        weight = weight + getScriptManager():FindItem(optionalType):getActualWeight();
    end

    if SandboxVars.ammomakerOptions.DropCasingsReload == true and reload then

        addCasingToWorld(player, args, casingInstance, optionalType);

    elseif (inventory:getCapacity() > inventory:getCapacityWeight() + weight) then

        local brassCatcherAdvanced = ammoMakerGetContainerWithSpace(inventory:FindAll("ammomaker_BrassCatcherAdvanced"), weight);
        local brassCatcherImprovised = ammoMakerGetContainerWithSpace(inventory:FindAll("ammomaker_BrassCatcherImprovised"), weight);

        if brassCatcherAdvanced then

            addCasingToInventory(brassCatcherAdvanced, casingInstance, optionalType);

        elseif brassCatcherImprovised then

            local randomInstance = newrandom();
            local randomInt = randomInstance:random(2);

            if randomInt == 1 or reload then

                addCasingToInventory(brassCatcherImprovised, casingInstance, optionalType);

            else

                addCasingToWorld(player, args, casingInstance, optionalType);

            end

        elseif reload then

            addCasingToInventory(inventory, casingInstance, optionalType);

        else

            addCasingToWorld(player, args, casingInstance, optionalType);

        end

    else

        addCasingToWorld(player, args, casingInstance, optionalType);

    end

end

--return casings on reload for revolvers and break action firearms, and reset ammo maker spent round count for weapons without native counter
local function returnCasingsOnUnload(player, args, action)

    local ammoItemType = args.ammo;
    local playerInventory = player:getInventory();
    local weaponID = args.weapon:getID();
    local hasReloadAmmo = false;
    local weaponAmmoTypesTable = ModData.get(modDataIds.weaponAmmoTypes);

    if ammoMakerItemCountInInventory(playerInventory, ammoItemType) > 0 then

        hasReloadAmmo = true;

    elseif weaponAmmoTypesTable and type(weaponAmmoTypesTable) == "table" and weaponAmmoTypesTable[weaponID] then

        for registeredAmmoType, registeredAmmoData in pairs(weaponAmmoTypesTable[weaponID]) do
            if ammoMakerItemCountInInventory(playerInventory, registeredAmmoType) > 0 then
                hasReloadAmmo = true;
            end
        end

    end

    local spendtRoundCount = getSpendtRoundCount(weaponID);

	if (spendtRoundCount > 0 and hasReloadAmmo == true and action == "reloading") or (spendtRoundCount > 0 and action == "racking") then

		for i=1,spendtRoundCount do

            handleCasingSpawn(player, args, true);

		end

        setSpendtRoundCount(weaponID, 0);

	end

end

--call server functions on client command, to return casings (and optional items) on reload or attack actions, and to update ammo maker spent round count
local function handleCasings(module, command, player, args)

    if module == "ammomaker" then

        if command == "returnCasingsOnAttack" then

            handleCasingSpawn(player, args, nil);

        elseif command == "incrementSpendtRoundCount" then

            incrementSpendtRoundCount(args);

        elseif command == "returnCasingsOnReloading" then

            returnCasingsOnUnload(player, args, "reloading");

        elseif command == "returnCasingsOnRacking" then

            returnCasingsOnUnload(player, args, "racking");

        end

    end

end

Events.OnClientCommand.Add(handleCasings);