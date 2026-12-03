

local modDataIds = require("ammomaker_modDataIds");
local entityNames = require("ammomaker_entityNames");

function RecipeCodeOnTest.ammoMakerElectrolysisSetup(item, character)

    if getSpecificPlayer(0) then

        local gridSquare = getSpecificPlayer(0):getSquare();

        return gridSquare:haveElectricity() or (gridSquare:hasGridPower() and gridSquare:isInARoom())

    else

        return true

    end
end