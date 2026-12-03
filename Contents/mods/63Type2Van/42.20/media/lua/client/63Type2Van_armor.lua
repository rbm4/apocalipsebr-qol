require "DAMN_Armor_Shared";

--***********************************************************
--**                   KI5 / bikinihorst                   **
--***********************************************************
--v2.0.0

VAN63 = VAN63 or {};

local rearProtectedParts = {
    "TrunkDoor", "WindshieldRear", "HeadlightRearLeft", "HeadlightRearRight",
}

local function protectRearParts(vehicle)
    local bumper = vehicle:getPartById("DAMNBumperRear");
    if not bumper or not bumper:getInventoryItem() or bumper:getCondition() <= 0 then
        return;
    end

    -- The fork runs its generic armor pass after this handler. Consume the
    -- condition loss here so covered damage always costs bumper condition.
    local largestLoss = 0;
    for _, partId in ipairs(rearProtectedParts) do
        local part = vehicle:getPartById(partId);
        if part and part:getInventoryItem() then
            local data = part:getModData();
            local savedCondition = tonumber(data["damn:savedCondition"] or data.saveCond);
            if savedCondition and part:getCondition() < savedCondition then
                largestLoss = math.max(largestLoss, savedCondition - part:getCondition());
                DAMN.Armor:setPartCondition(part, savedCondition);
            end
        end
    end

    if largestLoss > 0 then
        DAMN.Armor:setPartCondition(bumper, math.max(0, bumper:getCondition() - largestLoss));
    end
end

function VAN63.activeArmor(player, vehicle)

		-- 

			for i, tirePart in ipairs ({"TireFrontLeft", "TireFrontRight", "TireRearLeft", "TireRearRight"})
				do
					if vehicle:getPartById(tirePart) then
						local part = vehicle:getPartById(tirePart)
						local inventoryItem = part:getInventoryItem();
							if inventoryItem and inventoryItem:getFullType() == "Base.63Type2VanTireOffroad2" then
								local tireCond = 20;
							   	if part:getCondition() < tireCond then
						    		DAMN.Armor:setPartCondition(part, tireCond);
								end
							end
					end
			end
   
		--

			local protection = vehicle:getPartById("DAMNBumperFront")
			local inventoryItem = protection:getInventoryItem();
			local part = vehicle:getPartById("EngineDoor")
				if part and protection and part:getInventoryItem() and inventoryItem and part:getModData()
				then 
					if inventoryItem:getFullType() ~= "Base.63Type2VanBumperFront0" and inventoryItem:getFullType() ~= "Base.63Type2VanBumperFront1" then
						local partCond = tonumber(part:getModData().saveCond)
						if protection:getCondition() > 0 and partCond
						then
							if part:getCondition() < partCond
							then
								DAMN.Armor:setPartCondition(part, partCond);
								local cond = protection:getCondition() - (ZombRandBetween(0,100) <= 30 and ZombRandBetween(0,4) or 0);
								DAMN.Armor:setPartCondition(protection, cond);
							end
						end
					elseif inventoryItem:getFullType() == "Base.63Type2VanBumperFront0" or inventoryItem:getFullType() == "Base.63Type2VanBumperFront1" then
						local partCond = tonumber(part:getModData().saveCond)
						if protection:getCondition() > 0 and partCond
						then
							if part:getCondition() < partCond
							then
								DAMN.Armor:setPartCondition(part, partCond);
								local cond = protection:getCondition() - ZombRandBetween(1,12);
								DAMN.Armor:setPartCondition(protection, cond);
							end
						end
					end
					else
						local protection = vehicle:getPartById("DAMNBumperFront")
						local inventoryItem = protection:getInventoryItem();
						local part = vehicle:getPartById("Engine")
							if protection and inventoryItem and part and part:getModData()
							then
								if inventoryItem:getFullType() ~= "Base.63Type2VanBumperFront0" and inventoryItem:getFullType() ~= "Base.63Type2VanBumperFront1" then
									local partCond = tonumber(part:getModData().saveCond)
									if protection:getCondition() > 0 and partCond
									then
										if part:getCondition() < partCond
										then
											DAMN.Armor:setPartCondition(part, partCond);
											local cond = protection:getCondition() - ZombRandBetween(1,3);
											DAMN.Armor:setPartCondition(protection, cond);
										end
									end
								end
							end
				end

			--

			protectRearParts(vehicle);

		--

			for partId, armorPartId in pairs({
				["WindowFrontLeft"] = "DAMNFrontLeftArmor",
				["WindowFrontRight"] = "DAMNFrontRightArmor",
				["WindowRearLeft"] = "DAMNRearLeftArmor",
				["WindowRearRight"] = "DAMNRearRightArmor",
				["WindowBackLeft"] = "DAMNBackLeftArmor",
				["WindowBackRight"] = "DAMNBackRightArmor",
			}) do
				local part = vehicle:getPartById(partId);
				local protection = vehicle:getPartById(armorPartId);
				if protection and protection:getInventoryItem() and part and part:getModData()
				then
					local partCond = tonumber(part:getModData().saveCond);
					if protection:getCondition() > 0 and partCond and part:getCondition() < partCond
					then
						DAMN.Armor:setPartCondition(part, partCond);
                        local cond = protection:getCondition() - ZombRandBetween(0,2)
						DAMN.Armor:setPartCondition(protection, cond);
					end
				end
			end

		--

			for partId, armorPartId in pairs({
				["HeadlightLeft"] = "VAN63HeadlightGuardLeft",
				["HeadlightRight"] = "VAN63HeadlightGuardLeft",
			}) do
				local part = vehicle:getPartById(partId);
				local protection = vehicle:getPartById(armorPartId);
				if protection and protection:getInventoryItem() and part and part:getModData()
				then
					local partCond = tonumber(part:getModData().saveCond);
					if protection:getCondition() > 0 and partCond and part:getCondition() < partCond
					then
						DAMN.Armor:setPartCondition(part, partCond);
					end
				end
			end

		--

			for partId, armorPartId in pairs({
				["Windshield"] = "DAMNWindshieldArmor",
				["WindshieldRear"] = "DAMNWindshieldRearArmor",
			}) do
				local part = vehicle:getPartById(partId);
				local protection = vehicle:getPartById(armorPartId);
				if protection and protection:getInventoryItem() and part and part:getModData()
				then
					local partCond = tonumber(part:getModData().saveCond);
					if protection:getCondition() > 0 and partCond and part:getCondition() < partCond
					then
						DAMN.Armor:setPartCondition(part, partCond);
						local cond = protection:getCondition() - ZombRand(4);
						DAMN.Armor:setPartCondition(protection, cond);
					end
				end
			end

		--

		for i, freezeState in ipairs ({"VAN63Roofrack", "VAN63WeldedRoofrack", "DAMNTent", "DAMNGasCanOne", "DAMNGasCanTwo", "DAMNGasCanThree", "DAMNGenerator", "DAMNSpareTire", "DAMNSpareTireRoof", "VAN63ToolBoxLeft", "VAN63ToolBoxRight"})
				do
					if vehicle:getPartById(freezeState) then
						local part = vehicle:getPartById(freezeState)
						local freezeCond = tonumber(part:getModData().saveCond)
					    	if freezeCond and part:getCondition() < freezeCond then
					    		DAMN.Armor:setPartCondition(part, freezeCond)
							end
					end
			end

end

DAMN.Armor:add("Base.63Type2Van", VAN63.activeArmor);
DAMN.Armor:add("Base.63Type2VanApocalypse", VAN63.activeArmor);
DAMN.Armor:add("Base.63Type2VanHippie", VAN63.activeArmor);
DAMN.Armor:add("Base.63Type2VanMilitary", VAN63.activeArmor);