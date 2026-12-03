

local entityNames = require("ammomaker_entityNames");

local function onReloading(player, weapon)

	ammoMakerHandleCasingEvents(player, weapon, "reloading");

end

local function onRacking(player, weapon)

	ammoMakerHandleCasingEvents(player, weapon, "racking");

end

local function onCustomTileRemoved(object)

    local objectName = object:getName();
    local gridSquare = object:getSquare();

    if not gridSquare then
        return
    end

    for _, entityName in pairs(entityNames) do

        if objectName == entityName then

            local args = { objectName = objectName, x = gridSquare:getX(), y = gridSquare:getY(), z = gridSquare:getZ() };
            sendClientCommand(getPlayer(), "ammomaker", "removeCustomEntity", args);

        end
    end
end

Events.OnPressReloadButton.Add(onReloading);
Events.OnPressRackButton.Add(onRacking);
Events.OnTileRemoved.Add(onCustomTileRemoved);