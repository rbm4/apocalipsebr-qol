

local modDataIds = require("ammomaker_modDataIds");
local entityNames = require("ammomaker_entityNames");

local table_insert = table.insert;
local table_sort = table.sort;
local table_concat = table.concat;
local table_remove = table.remove;

--get container and container items of current nitre bed
local function getContainerItems(x, y, z, containerType)

    local cell = getWorld():getCell();

    if cell:getGridSquare(x, y, z) then

        local gridSquare = cell:getGridSquare(x, y, z);
        local gridSquareObjects = gridSquare:getObjects();

        if gridSquare:isOutside() then

            for i=0,gridSquareObjects:size()-1 do

                local gridSquareObject = gridSquareObjects:get(i);

                if gridSquareObject and gridSquareObject:getContainer() then

                    if gridSquareObject:getContainer():getType() == containerType then

                        local container = gridSquareObject:getContainer();
                        local containerItems = container:getItems();

                        return container, containerItems                     

                    end
                end
            end
        end
    end

    return nil, nil

end

--function that runs every ten minutes (in-game) on the server and updates the contents of specific containers (e.g. bird feeders)
local function updateContainers()

    --check if multipayer server or singleplayer
    if (getWorld():getGameMode() == "Multiplayer" and isServer()) or getWorld():getGameMode() ~= "Multiplayer" then

        local gameTime = getGameTime():getTimeOfDay();

        local birdFeederTable = ModData.get(modDataIds.birdFeeder);

        --*****Temporary code 2026-10-01 to move data stored under old bird feeder save ID to new storage as one-time operation
        local birdFeederSaveIDOld = "birdFeeder";
        local birdFeederTableOld = ModData.get(birdFeederSaveIDOld);

        if type(birdFeederTableOld) == "table" and birdFeederTableOld[1] ~= "obsolete" then
            birdFeederTable = birdFeederTable or {};

            local knownBirdFeederLocations = {};
            for _, birdFeederLocation in ipairs(birdFeederTable) do
                knownBirdFeederLocations[birdFeederLocation] = true;
            end

            for _, birdFeederLocation in ipairs(birdFeederTableOld) do
                if not knownBirdFeederLocations[birdFeederLocation] then
                    table_insert(birdFeederTable, birdFeederLocation);
                    knownBirdFeederLocations[birdFeederLocation] = true;
                end
            end

            ModData.add(modDataIds.birdFeeder, birdFeederTable);

            for key in pairs(birdFeederTableOld) do
                birdFeederTableOld[key] = nil;
            end
            table_insert(birdFeederTableOld, "obsolete");
            ModData.add(birdFeederSaveIDOld, birdFeederTableOld);
        end
        --*****End temporary code

        --check if bird feeder mod data is available and daytime
        if birdFeederTable and gameTime < 21 and gameTime > 5 then

            local birdExYield = SandboxVars.ammomakerOptions.BirdExYield;

            --iterate through all bird feeder mod data entries and check if bird feeder exists at location
            for birdFeederIndex = #birdFeederTable, 1, -1 do

                local birdFeederLocation = birdFeederTable[birdFeederIndex];

                --get bird feeder coordinates
                local birdFeederX, birdFeederY, birdFeederZ = string.match(birdFeederLocation, "^(%-?%d+),(%-?%d+),(%-?%d+)$");

                birdFeederX = tonumber(birdFeederX);
                birdFeederY = tonumber(birdFeederY);
                birdFeederZ = tonumber(birdFeederZ);

                --get container and container items of current bird feeder
                local birdFeederContainer, birdFeederContainerItems = getContainerItems(birdFeederX, birdFeederY, birdFeederZ, entityNames.birdFeeder);

                if birdFeederContainer and birdFeederContainerItems then

                    --iterate through all bird feeder container items and find items with 'is seed' tag
                    local containedFood = false;

                    for j=0,birdFeederContainerItems:size()-1 do

                        local birdFeederContainerItem = birdFeederContainerItems:get(j);

                        if (birdFeederContainerItem:hasTag(ItemTag.IS_SEED) or (birdFeederContainerItem:IsFood() and birdFeederContainerItem:getFoodType() == "Insect") or birdFeederContainerItem:getFullType() == "Base.Ladybug") and containedFood == false then

                            containedFood = true;

                            local seedWeight = getScriptManager():FindItem(birdFeederContainerItem:getFullType()):getActualWeight();

                            local birdExAmount = math.max(1, math.floor(seedWeight / 0.02 + 0.5));
                            birdExAmount = birdExAmount * birdExYield;

                            ammoMakerRemoveItemFromInventory(birdFeederContainer, birdFeederContainerItem);
                            ammoMakerAddItemTypeToInventory(birdFeederContainer, "ammomaker.ammomaker_BirdExcrement", birdExAmount);

                            local randomInstance = newrandom();
                            local randomInt = randomInstance:random(10);

                            if randomInt == 5 then

                                ammoMakerAddItemTypeToInventory(birdFeederContainer, "ammomaker.ammomaker_BirdFeather", 1);

                            end
                        end
                    end
                end
            end

            --save updated bird feeder data
            ModData.add(modDataIds.birdFeeder, birdFeederTable);

        end

        local nitreBedTable = ModData.get(modDataIds.nitreBeds);

        --check if nitre bed mod data is available
        if nitreBedTable then

            local nitreBedDays = SandboxVars.ammomakerOptions.NitreBedDays;
            local nitreBedYield = SandboxVars.ammomakerOptions.NitreBedYield;
            local currentTime = getWorld():getWorldAgeDays();

            local nitreItemType = "ammomaker.ammomaker_Nitre";

            local nitreBedResources = {
                ["Base.Dung_Cow"]       = 0.8,
                ["Base.Dung_Deer"]      = 0.5,
                ["Base.Dung_Mouse"]     = 0.1,
                ["Base.Dung_Pig"]       = 0.7,
                ["Base.Dung_Rabbit"]    = 0.3,
                ["Base.Dung_Raccoon"]   = 0.3,
                ["Base.Dung_Rat"]       = 0.1,
                ["Base.Dung_Sheep"]     = 0.5,
                ["Base.Nettles"]        = 0.1,
                ["Base.Comfrey"]        = 0.1,
            };

            --iterate through all nitre bed mod data entries
            for nitreBedIndex = #nitreBedTable, 1, -1 do

                local nitreBedData = nitreBedTable[nitreBedIndex];

                --get nitre bed coordinates, remainder and registered items
                local location, items = string.match(nitreBedData, "^([^;]+);?(.*)$");

                if location then

                    --parse coordinates and nitre remainder
                    local nitreBedX, nitreBedY, nitreBedZ, nitreBedRemainder = string.match(location, "^(%-?%d+),(%-?%d+),(%-?%d+),(%d+%.?%d*)$");

                    if not nitreBedX then

                        nitreBedX, nitreBedY, nitreBedZ = string.match(location, "^(%-?%d+),(%-?%d+),(%-?%d+)$");

                    end

                    nitreBedX = tonumber(nitreBedX);
                    nitreBedY = tonumber(nitreBedY);
                    nitreBedZ = tonumber(nitreBedZ);
                    nitreBedRemainder = tonumber(nitreBedRemainder) or 0;

                    if nitreBedX and nitreBedY and nitreBedZ then

                        --get container and container items of current nitre bed
                        local nitreBedContainer, nitreBedContainerItems = getContainerItems(nitreBedX, nitreBedY, nitreBedZ, entityNames.nitreBeds);

                        if nitreBedContainer and nitreBedContainerItems then

                            --map registered items with timestamps
                            local nitreBedContents = {};

                            for itemEntry in string.gmatch(items, "([^;]+)") do

                                local itemType, timestamp = string.match(itemEntry, "^([^=]+)=([^=]+)$");
                                timestamp = tonumber(timestamp);

                                if itemType and timestamp then

                                    table_insert(nitreBedContents, { itemType = itemType, timestamp = timestamp });

                                end
                            end

                            --count accepted items in the actual container
                            local actualCounts = {};

                            for j=0,nitreBedContainerItems:size()-1 do

                                local item = nitreBedContainerItems:get(j);

                                if item then

                                    local itemType = item:getFullType();

                                    if nitreBedResources[itemType] then

                                        actualCounts[itemType] = (actualCounts[itemType] or 0) + 1;
 
                                    end
                                end
                            end

                            --count registered accepted items
                            local registeredCounts = {};

                            for _, itemRecord in ipairs(nitreBedContents) do

                                local itemType = itemRecord.itemType;

                                if nitreBedResources[itemType] then

                                    registeredCounts[itemType] = (registeredCounts[itemType] or 0) + 1;

                                end
                            end

                            --sort by timestamp, oldest first
                            table_sort(nitreBedContents, function(a, b)
                                return a.timestamp < b.timestamp;
                            end);

                            --remove unsupported and excess records, newest first
                            for i=#nitreBedContents,1,-1 do

                                local itemType = nitreBedContents[i].itemType;

                                if not nitreBedResources[itemType] then

                                    table_remove(nitreBedContents, i);

                                elseif (registeredCounts[itemType] or 0) > (actualCounts[itemType] or 0) then

                                    table_remove(nitreBedContents, i);
                                    registeredCounts[itemType] = registeredCounts[itemType] - 1;

                                end
                            end

                            --register additional items with current timestamp
                            for itemType in pairs(nitreBedResources) do

                                local missing = (actualCounts[itemType] or 0) - (registeredCounts[itemType] or 0);

                                for i=1,missing do

                                    table_insert(nitreBedContents, { itemType = itemType, timestamp = currentTime });

                                end
                            end

                            --process resources that have finished decomposing
                            local i = 1;

                            while i <= #nitreBedContents do

                                local itemRecord = nitreBedContents[i];

                                if currentTime - itemRecord.timestamp >= nitreBedDays then

                                    --find a matching item in the actual container
                                    local containedItem = nil;

                                    for j=0,nitreBedContainerItems:size()-1 do

                                        local item = nitreBedContainerItems:get(j);

                                        if item and item:getFullType() == itemRecord.itemType then

                                            containedItem = item;
                                            break;

                                        end
                                    end

                                    if containedItem then

                                        --accumulate fractional nitre yield
                                        nitreBedRemainder = nitreBedRemainder + nitreBedResources[itemRecord.itemType];

                                        --produce nitre items and calculate remainder
                                        local nitreAmount = math.floor(nitreBedRemainder);
                                        nitreBedRemainder = math.floor((nitreBedRemainder - nitreAmount) * 10 + 0.5) / 10;

                                        --apply yield multiplier to nitre items
                                        nitreAmount = nitreAmount * nitreBedYield;

                                        --consume decomposed resource
                                        ammoMakerRemoveItemFromInventory(nitreBedContainer, containedItem);

                                        --add produced nitre, if any
                                        if nitreAmount > 0 then

                                            ammoMakerAddItemTypeToInventory(nitreBedContainer, nitreItemType, nitreAmount);

                                        end

                                        --remove processed record
                                        table_remove(nitreBedContents, i);

                                    else
                                        i = i + 1;
                                    end

                                else
                                    i = i + 1;
                                end
                            end

                            --rebuild nitre bed ModData entry
                            local updatedNitreBedData = { nitreBedX .. "," .. nitreBedY .. "," .. nitreBedZ .. "," .. tostring(nitreBedRemainder) };

                            for _, itemRecord in ipairs(nitreBedContents) do

                                table_insert(updatedNitreBedData, ";" .. itemRecord.itemType .. "=" .. tostring(itemRecord.timestamp) );

                            end

                            nitreBedTable[nitreBedIndex] = table_concat(updatedNitreBedData);

                        end
                    end
                end
            end

            --save updated nitre bed data
            ModData.add(modDataIds.nitreBeds, nitreBedTable);

        end
    end
end

Events.EveryTenMinutes.Add(updateContainers);