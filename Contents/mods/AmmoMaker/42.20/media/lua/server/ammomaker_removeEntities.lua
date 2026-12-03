

local modDataIds = require("ammomaker_modDataIds");
local entityNames = require("ammomaker_entityNames");

local function removeModDataEntry(modDataId, x, y, z)

    local modDataTable = ModData.get(modDataId);

    if modDataTable then

        for i, location in ipairs(modDataTable) do

            local locationX, locationY, locationZ = string.match(location, "^(%-?%d+),(%-?%d+),(%-?%d+)");

            if tonumber(locationX) == x and tonumber(locationY) == y and tonumber(locationZ) == z then

                table.remove(modDataTable, i);
                ModData.add(modDataId, modDataTable);

                return;

            end
        end
    end
end

local function returnItemsToWorld(gridSquare, itemType, count)

    for i = 1, count do

        local instance = instanceItem(itemType);
        ammoMakerAddItemToWorld(gridSquare, instance, false);

    end
end

local function removeCustomEntities(module, command, player, args)

    if module == "ammomaker" then

        if command == "removeCustomEntity" then

            local gridSquare = getWorld():getCell():getGridSquare(args.x, args.y, args.z);

            if args.objectName == entityNames.birdFeeder then

                removeModDataEntry(modDataIds.birdFeeder, args.x, args.y, args.z);

            elseif args.objectName == entityNames.nitreBeds then

                removeModDataEntry(modDataIds.nitreBeds, args.x, args.y, args.z);

                returnItemsToWorld(gridSquare, "Base.TreeBranch2", 1);

            elseif args.objectName == entityNames.electrolysisSetups then

                removeModDataEntry(modDataIds.electrolysisSetups, args.x, args.y, args.z);

                returnItemsToWorld(gridSquare, "Base.EmptyJar", 4);
                returnItemsToWorld(gridSquare, "Base.CarBatteryCharger", 1);
                returnItemsToWorld(gridSquare, "Base.ElectricWire", 2);
                returnItemsToWorld(gridSquare, "Base.SteelRodQuarter", 2);
                returnItemsToWorld(gridSquare, "Base.Pencil", 8);

            end
        end
    end
end

Events.OnClientCommand.Add(removeCustomEntities);