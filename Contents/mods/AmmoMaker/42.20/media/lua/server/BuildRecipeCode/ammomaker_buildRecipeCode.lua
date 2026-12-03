

local modDataIds = require("ammomaker_modDataIds");
local entityNames = require("ammomaker_entityNames");

local table_insert = table.insert;

BuildRecipeCode = BuildRecipeCode or {};

BuildRecipeCode.birdFeeder = {};
BuildRecipeCode.nitreBed = {};
BuildRecipeCode.electrolysisSetup = {};

local function registerEntity(params, modDataId, buildType)

    local thumpable = params.thumpable;
    thumpable:setIsDismantable(true);

    local gridSquare = thumpable:getSquare();

    local modDataTable = ModData.getOrCreate(modDataId);

    local x = gridSquare:getX();
    local y = gridSquare:getY();
    local z = gridSquare:getZ();

    local locationNew = x .. "," .. y .. "," .. z;

    if buildType == entityNames.nitreBeds then
        locationNew = locationNew .. ",0";
    end

    local locationFound = false;

    for i, location in ipairs(modDataTable) do

        local locationX, locationY, locationZ = string.match(location, "^(%-?%d+),(%-?%d+),(%-?%d+)");

        if tonumber(locationX) == x and tonumber(locationY) == y and tonumber(locationZ) == z then

            modDataTable[i] = locationNew;
            locationFound = true;
            break;

        end
    end

    if not locationFound then

        table_insert(modDataTable, locationNew);

    end

    ModData.add(modDataId, modDataTable);

end

function BuildRecipeCode.birdFeeder.OnCreate(params)

    registerEntity(params, modDataIds.birdFeeder, entityNames.birdFeeder);

end

function BuildRecipeCode.nitreBed.OnCreate(params)

    registerEntity(params, modDataIds.nitreBeds, entityNames.nitreBeds);

end

function BuildRecipeCode.electrolysisSetup.OnCreate(params)

    registerEntity(params, modDataIds.electrolysisSetups, entityNames.electrolysisSetups);

end