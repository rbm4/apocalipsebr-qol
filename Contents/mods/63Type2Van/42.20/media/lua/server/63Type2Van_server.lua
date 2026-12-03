require "DAMN_Parts";
require "DAMN_Spawns";

--***********************************************************
--**                   KI5 / bikinihorst                   **
--***********************************************************

DAMN.Parts:processConfigV2("VAN63", {
	["FrontBumper"] = {
		partId = "DAMNBumperFront",
		itemToModel = {
			["Base.63Type2VanBumperFront0"] = "FrontBumper0",
			["Base.63Type2VanBumperFront1"] = "FrontBumper1",
			["Base.63Type2VanBullbarFrontA"] = "FrontBullbarA",
		},
		default = "first",
	},
	["FrontBumperM"] = {
		partId = "DAMNBumperFront",
		itemToModel = {
			["Base.63Type2VanBumperFront1"] = "FrontBumper1",
			["Base.63Type2VanBumperFront0"] = "FrontBumper0",
			["Base.63Type2VanBullbarFrontA"] = "FrontBullbarA",
		},
		default = "first",
	},
	["FrontBumperA"] = {
		partId = "DAMNBumperFront",
		itemToModel = {
			["Base.63Type2VanBullbarFrontA"] = "FrontBullbarA",
			["Base.63Type2VanBumperFront0"] = "FrontBumper0",
			["Base.63Type2VanBumperFront1"] = "FrontBumper1",
		},
		default = "first",
	},
	["RearBumper"] = {
		partId = "DAMNBumperRear",
		itemToModel = {
			["Base.63Type2VanBumperRear0"] = "RearBumper0",
			["Base.63Type2VanBumperRear1"] = "RearBumper1",
		},
		default = "first",
	},
	["RearBumperM"] = {
		partId = "DAMNBumperRear",
		itemToModel = {
			["Base.63Type2VanBumperRear1"] = "RearBumper1",
			["Base.63Type2VanBumperRear0"] = "RearBumper0",
		},
		default = "first",
	},
	["RearBumperA"] = {
		partId = "DAMNBumperRear",
		itemToModel = {
			["Base.63Type2VanCageRear1"] = "RearCage1",
			["Base.63Type2VanBumperRear1"] = "RearBumper1",
			["Base.63Type2VanBumperRear0"] = "RearBumper0",
		},
		default = "first",
	},
	["WindshieldArmor"] = {
		partId = "DAMNWindshieldArmor",
		itemToModel = {
			["Base.63Type2VanWindshieldArmor"] = "VAN63winda",
		},
	},
	["WindshieldRearArmor"] = {
		partId = "DAMNWindshieldRearArmor",
		itemToModel = {
			["Base.63Type2VanWindshieldRearArmor"] = "VAN63windra",
		},
	},
	["WindshieldRearCage"] = {
		partId = "VAN63WindshieldRearCage",
		itemToModel = {
			["Base.63Type2VanWindshieldRearCage"] = "VAN63windrc",
		},
	},
	["FrontLeftArmor"] = {
		partId = "DAMNFrontLeftArmor",
		itemToModel = {
			["Base.63Type2VanFrontWindowArmor"] = "VAN63fla",
		},
	},
	["FrontRightArmor"] = {
		partId = "DAMNFrontRightArmor",
		itemToModel = {
			["Base.63Type2VanFrontWindowArmor"] = "VAN63fra",
		},
	},
	["RearLeftArmor"] = {
		partId = "DAMNRearLeftArmor",
		itemToModel = {
			["Base.63Type2VanDoubleRearWindowArmor"] = "VAN63rla",
		},
	},
	["RearLeftArmorM"] = {
		partId = "DAMNRearLeftArmor",
		itemToModel = {
			["Base.63Type2VanRearWindowArmor"] = "VAN63rlma",
		},
	},
	["RearRightArmor"] = {
		partId = "DAMNRearRightArmor",
		itemToModel = {
			["Base.63Type2VanDoubleRearWindowArmor"] = "VAN63rra",
		},
	},
	["RearRightArmorM"] = {
		partId = "DAMNRearRightArmor",
		itemToModel = {
			["Base.63Type2VanRearWindowArmor"] = "VAN63rrma",
		},
	},
	["BackLeftArmor"] = {
		partId = "DAMNBackLeftArmor",
		itemToModel = {
			["Base.63Type2VanRearWindowArmor"] = "VAN63rla",
		},
	},
	["BackRightArmor"] = {
		partId = "DAMNBackRightArmor",
		itemToModel = {
			["Base.63Type2VanRearWindowArmor"] = "VAN63rra",
		},
	},
	["Sidesteps"] = {
		partId = "DAMNSideSteps",
		itemToModel = {
			["Base.63Type2VanSidesteps0"] = "VAN63step0",
		},
		default = "trve_random",
		noPartChance = 5,
	},
	["SpareTireStockCab"] = {
		partId = "DAMNSpareTire",
		itemToModel = {
			["Base.63vwStockTire1"] = "VAN63spare0",
            ["damnCraft.SmallTire1"] = "VAN63spare1",
		},
		default = "trve_random",
		noPartChance = 10,
	},
    ["SpareTireStockRoof"] = {
		partId = "DAMNSpareTireRoof",
		itemToModel = {
			["Base.63vwStockTire1"] = "VAN63spare0",
            ["damnCraft.SmallTire1"] = "VAN63spare1",
		},
	},
	["SpareTireOffroadRoof"] = {
		partId = "DAMNSpareTireRoof",
		itemToModel = {
			["Base.63Type2VanTireOffroad2"] = "VAN63ApocspareRoof1",
		},
		default = "trve_random",
		noPartChance = 10,
	},
	["Roofrack"] = {
		partId = "VAN63Roofrack",
		itemToModel = {
			["Base.63Type2VanRoofrackSmall1"] = "VAN63Roofrack0",
			["Base.63Type2VanRoofrackLarge1"] = "VAN63Roofrack1",
		},
		default = "trve_random",
		noPartChance = 95,
	},
	["RoofrackM"] = {
		partId = "VAN63Roofrack",
		itemToModel = {
			["Base.63Type2VanRoofrackSmall1"] = "VAN63Roofrack0",
		},
		default = "trve_random",
		noPartChance = 95,
	},
	["Mudflaps"] = {
		partId = "DAMNMudflaps",
		itemToModel = {
			["Base.63Type2VanMudflaps0"] = "VAN63mud0",
		},
		default = "trve_random",
		noPartChance = 50,
	},
	["TarpCover"] = {
		partId = "VAN63Tarp",
		itemToModel = {
			["Base.63Type2VanTarpCover0"] = "VAN63tarp0",
		},
		default = "trve_random",
		noPartChance = 50,
	},
    ["TireFrontLeft"] = {
		partId = "TireFrontLeft",
		itemToModel = {
			["Base.63vwStockTire1"] = "Tire1",
            ["damnCraft.SmallTire1"] = "Tire2",
		},
	},
	["TireFrontRight"] = {
		partId = "TireFrontRight",
		itemToModel = {
			["Base.63vwStockTire1"] = "Tire1",
            ["damnCraft.SmallTire1"] = "Tire2",
		},
	},
	["TireRearLeft"] = {
		partId = "TireRearLeft",
		itemToModel = {
			["Base.63vwStockTire1"] = "Tire1",
            ["damnCraft.SmallTire1"] = "Tire2",
		},
	},
	["TireRearRight"] = {
		partId = "TireRearRight",
		itemToModel = {
			["Base.63vwStockTire1"] = "Tire1",
            ["damnCraft.SmallTire1"] = "Tire2",
		},
	},
});

function VAN63.UninstallComplete.RearBumper(vehicle, part)
    part:setAllModelsVisible(false);
    vehicle:doDamageOverlay();
end

function VAN63.ContainerAccess.UnderSeatsMiddle(vehicle, part, chr)
	if chr:getVehicle() == vehicle then
		local seat = vehicle:getSeat(chr)
		return seat == 3 or seat == 2;
	elseif chr:getVehicle() then
		return false
	else
		if not vehicle:isInArea(part:getArea(), chr) then return false end
		local doorPart = vehicle:getPartById("DoorRearRight")
		if doorPart and doorPart:getDoor() and not doorPart:getDoor():isOpen() then
			return false
		end
		return true
	end
end

function VAN63.ContainerAccess.UnderSeatsRear(vehicle, part, chr)
	if chr:getVehicle() == vehicle then
		local seat = vehicle:getSeat(chr)
		return seat == 5 or seat == 4;
	elseif chr:getVehicle() then
		return false
	else
		if not vehicle:isInArea(part:getArea(), chr) then return false end
		local doorPart = vehicle:getPartById("DoorRearRight")
		if doorPart and doorPart:getDoor() and not doorPart:getDoor():isOpen() then
			return false
		end
		return true
	end
end

function VAN63.ContainerAccess.TrunkInner(vehicle, part, chr)
    if chr:getVehicle() == vehicle then
        local seat = vehicle:getSeat(chr)
        return seat >= 0;
    elseif chr:getVehicle() then
        return false
    else
        if not vehicle:isInArea(part:getArea(), chr) then return false end
        local doorPart = vehicle:getPartById("TrunkDoor")
        if doorPart and doorPart:getInventoryItem() then
            if doorPart:getDoor() and not doorPart:getDoor():isOpen() then
                return false
            end
        end
        local rearDoor = vehicle:getPartById("DoorRearRight")
        if rearDoor and rearDoor:getInventoryItem() then
            if rearDoor:getDoor() and not rearDoor:getDoor():isOpen() then
                return false
            end
        end
        return true
    end
end