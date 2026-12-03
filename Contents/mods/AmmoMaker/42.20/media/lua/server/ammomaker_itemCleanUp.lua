

local AmmoMakerJobs = require("ApocalipseBR_BPLib").Jobs.forMod("ammomaker");

local modDataIds = require("ammomaker_modDataIds");

--public function to add an item to the ammo maker clean up table, with full item type (e.g. "Base.Pot") and square coordinates
function ammoMakerItemCleanUpAddModData(itemType, squareX, squareY, squareZ)

    if type(itemType) ~= "string" then
        itemType = itemType:getFullType();
    end

    local currentTime = getWorld():getWorldAgeDays();

    local droppedCasingsTable = ModData.getOrCreate(modDataIds.droppedCasings);

    --[1]item type; [2]square X; [3]square Y; [4]square Z; [5]drop time
    local droppedCasingDataNew = itemType .. ";" .. squareX .. ";" .. squareY .. ";" .. squareZ .. ";" .. currentTime;

    table.insert(droppedCasingsTable, droppedCasingDataNew);

    ModData.add(modDataIds.droppedCasings, droppedCasingsTable);

end

local function migrateDroppedCasings()

    --*****Temporary code 2026-10-01 to move data stored under old dropped casings save ID to new storage as one-time operation
    local droppedCasingsSaveIDOld = "droppedCasings";
    local droppedCasingsTableOld = ModData.get(droppedCasingsSaveIDOld);

    if type(droppedCasingsTableOld) == "table" and droppedCasingsTableOld[1] ~= "obsolete" then

        local droppedCasingsTable = ModData.getOrCreate(modDataIds.droppedCasings);

        for _, droppedCasingData in pairs(droppedCasingsTableOld) do
            table.insert(droppedCasingsTable, droppedCasingData);
        end

        ModData.add(modDataIds.droppedCasings, droppedCasingsTable);

        for key in pairs(droppedCasingsTableOld) do
            droppedCasingsTableOld[key] = nil;
        end
        table.insert(droppedCasingsTableOld, "obsolete");
        ModData.add(droppedCasingsSaveIDOld, droppedCasingsTableOld);

    end

end

local function removeExpiredCasing(data, state)

    local itemType, x, y, z, dropTime = string.match(data, "^([^;]+);([^;]+);([^;]+);([^;]+);([^;]+)$");
    x, y, z, dropTime = tonumber(x), tonumber(y), tonumber(z), tonumber(dropTime);
    if not x or not y or not z or not dropTime or state.currentTime - dropTime <= state.lifetime then
        return false;
    end

    local square = getWorld():getCell():getGridSquare(x, y, z);
    if not square then
        return false;
    end

    local objects = square:getWorldObjects();
    if objects:size() == 0 then
        return true;
    end

    for i = objects:size() - 1, 0, -1 do
        local object = objects:get(i);
        if itemType == "ammomaker." .. object:getItem():getType() then
            square:transmitRemoveItemFromSquare(object);
            object:removeFromWorld();
            object:removeFromSquare();
            return true;
        end
    end

    return false;

end

local function cleanUpCasingUnit(state)

    if not state.entries then
        migrateDroppedCasings();
        if state.lifetime == 0 then
            return true;
        end

        -- Cleanup data can already contain holes. Snapshot keys before processing removals.
        state.entries = {};
        for key, data in pairs(ModData.get(modDataIds.droppedCasings) or {}) do
            state.entries[#state.entries + 1] = { key = key, data = data };
        end
        state.index = 1;
        return #state.entries == 0;
    end

    local entry = state.entries[state.index];
    local liveEntries = ModData.get(modDataIds.droppedCasings);
    if liveEntries and liveEntries[entry.key] == entry.data and removeExpiredCasing(entry.data, state) then
        -- Update the live record in the same unit as the world removal.
        liveEntries[entry.key] = nil;
    end

    state.index = state.index + 1;
    return state.index > #state.entries;

end

local function itemCleanUp()

    if getWorld():getGameMode() == "Multiplayer" and not isServer() then
        return;
    end

    AmmoMakerJobs.yielding(cleanUpCasingUnit, {
        currentTime = getWorld():getWorldAgeDays(),
        lifetime = SandboxVars.ammomakerOptions.DroppedCasingsLifetime / 24,
    });

end

Events.EveryTenMinutes.Add(itemCleanUp);
