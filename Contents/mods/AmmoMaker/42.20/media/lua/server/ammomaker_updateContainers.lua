

local AmmoMakerJobs = require("ApocalipseBR_BPLib").Jobs.forMod("ammomaker");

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

local function migrateBirdFeeders()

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
    return birdFeederTable;

end

local function updateBirdFeeder(birdFeederLocation, birdExYield)

    --get bird feeder coordinates
    local birdFeederX, birdFeederY, birdFeederZ = string.match(birdFeederLocation, "^(%-?%d+),(%-?%d+),(%-?%d+)$");

    birdFeederX = tonumber(birdFeederX);
    birdFeederY = tonumber(birdFeederY);
    birdFeederZ = tonumber(birdFeederZ);

    --get container and container items of current bird feeder
    local birdFeederContainer, birdFeederContainerItems = getContainerItems(birdFeederX, birdFeederY, birdFeederZ, entityNames.birdFeeder);

    if birdFeederContainer and birdFeederContainerItems then

        --iterate through all bird feeder container items and find items with 'is seed' tag
        for j=0,birdFeederContainerItems:size()-1 do

            local birdFeederContainerItem = birdFeederContainerItems:get(j);

            if (birdFeederContainerItem:hasTag(ItemTag.IS_SEED) or (birdFeederContainerItem:IsFood() and birdFeederContainerItem:getFoodType() == "Insect") or birdFeederContainerItem:getFullType() == "Base.Ladybug") then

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

                break;
            end
        end
    end

end

local function updateNitreBed(nitreBedData, state)

    local nitreBedDays = state.nitreBedDays;
    local nitreBedYield = state.nitreBedYield;
    local currentTime = state.currentTime;
    local nitreItemType = "ammomaker.ammomaker_Nitre";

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

                return table_concat(updatedNitreBedData);

            end
        end
    end

end

local function snapshotEntries(entries)

    local snapshot = {};
    for i = 1, #(entries or {}) do
        snapshot[i] = entries[i];
    end
    return snapshot;

end

local function findEntry(entries, index, entry)

    if entries[index] == entry then
        return index;
    end

    -- Building or dismantling an entity can shift the live indices between job units.
    for i = #entries, 1, -1 do
        if entries[i] == entry then
            return i;
        end
    end

end

local function updateContainerUnit(state)

    if not state.birdFeeders then
        local birdFeeders = migrateBirdFeeders();
        if state.gameTime > 5 and state.gameTime < 21 then
            state.birdFeeders = snapshotEntries(birdFeeders);
        else
            state.birdFeeders = {};
        end
        state.index = #state.birdFeeders;
        return false;
    end

    if state.index == 0 then
        if state.nitreBeds then
            return true;
        end
        state.nitreBeds = snapshotEntries(ModData.get(modDataIds.nitreBeds));
        state.index = #state.nitreBeds;
        return state.index == 0;
    end

    local index = state.index;
    state.index = index - 1;

    if state.nitreBeds then
        local entry = state.nitreBeds[index];
        local liveEntries = ModData.get(modDataIds.nitreBeds);
        local liveIndex = liveEntries and findEntry(liveEntries, index, entry);
        if liveIndex then
            local updated = updateNitreBed(entry, state);
            if updated then
                liveEntries[liveIndex] = updated;
            end
        end
    else
        local entry = state.birdFeeders[index];
        local liveEntries = ModData.get(modDataIds.birdFeeder);
        if liveEntries and findEntry(liveEntries, index, entry) then
            updateBirdFeeder(entry, state.birdExYield);
        end
    end

    -- Yield only after inventory changes and the matching ModData update have completed.
    return state.nitreBeds ~= nil and state.index == 0;

end

local function updateContainers()

    if getWorld():getGameMode() == "Multiplayer" and not isServer() then
        return;
    end

    local options = SandboxVars.ammomakerOptions;
    AmmoMakerJobs.yielding(updateContainerUnit, {
        gameTime = getGameTime():getTimeOfDay(),
        currentTime = getWorld():getWorldAgeDays(),
        birdExYield = options.BirdExYield,
        nitreBedDays = options.NitreBedDays,
        nitreBedYield = options.NitreBedYield,
    });

end

Events.EveryTenMinutes.Add(updateContainers);
