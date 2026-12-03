--[[
		Developed by Codename280
		Working Bench press 41.78+
]]

FWOUseBenchPressMenu = {};
FWOUseBenchPressMenu.doBuildMenu = function(player, context, worldobjects)

	local benchObject = nil
	local benchGroupName = nil

	for _,object in ipairs(worldobjects) do
		local square = object:getSquare()
		if not square then
			return
		end
		
		for i=1,square:getObjects():size() do
			local thisObject = square:getObjects():get(i-1)
			
			if thisObject:getSprite() then
				local properties = thisObject:getSprite():getProperties()
				if properties == nil then
					return
				end
				
				local groupName = nil
				local customName = nil	
				
				if properties:Is("GroupName") or properties:Is("CustomName") then
					groupName = properties:Val("GroupName")
					customName = properties:Val("CustomName")
				end
				
				if customName == "Contraption" then				
					benchObject = thisObject
					FWOObject = thisObject
					benchGroupName = groupName
					break
				end
				
			end 
		end 
	end

	if not benchObject then 
		return 
	end
	
	local contextMenu = nil
	local actionType = nil
	
	if benchGroupName == "Fitness" then
		local spriteName = benchObject:getSprite():getName()
	
	
		if (spriteName == "recreational_sports_01_45") or (spriteName == "recreational_sports_01_40") or (spriteName == "recreational_sports_01_43") or (spriteName == "recreational_sports_01_46") then
			--print("Ignore half Bench")
			return 
		end
	
		contextMenu = getText("IGUI_BenchPress_Tooltip") .. " ("..math.floor(getSpecificPlayer(player):getFitness():getRegularity("benchpress"))..")"
		actionType = "benchpress"
	else
		return
	end

	context:addOption(getText(contextMenu),
					  worldobjects,
					  FWOUseBenchPressMenu.onUseBench,
					  getSpecificPlayer(player),
					  benchObject,
					  actionType,
					  5760)
	
end

FWOUseBenchPressMenu.getFrontSquare = function(square, facing)
	local value = nil
	
	if facing == "S" then
		value = square:getS()
	elseif facing == "E" then
		value = square:getE()
	elseif facing == "W" then
		value = square:getW()
	elseif facing == "N" then
		value = square:getN()
	end
	
	return value
end

FWOUseBenchPressMenu.getFacing = function(properties)

	local facing = nil
	
	if properties:Is("Facing") then
		facing = properties:Val("Facing")
	end
	return facing
end

function FWOUseBenchPressMenu.walkToFront(thisPlayer, benchObject)

	local controllerSquare = nil
	local spriteName = benchObject:getSprite():getName()
	if not spriteName then
		return false
	end

	local properties = benchObject:getSprite():getProperties()
	local facing = FWOUseBenchPressMenu.getFacing(properties)
	if facing == nil then
		return false
	end
	
	local frontSquare = FWOUseBenchPressMenu.getFrontSquare(benchObject:getSquare(), facing)
	local turn = FWOUseBenchPressMenu.getFrontSquare(frontSquare, facing)
	
	if not frontSquare then
		return false
	end
	if not controllerSquare then
		controllerSquare = benchObject:getSquare()
	end
	if AdjacentFreeTileFinder.privTrySquare(controllerSquare, frontSquare) then
		ISTimedActionQueue.add(ISWalkToTimedAction:new(thisPlayer, frontSquare))
		thisPlayer:faceLocation(turn:getX(), turn:getY())
		return true
	end
	return false
end

local function collectInventoryItemsByType(inventory, itemTypes)
	local result = {}
	for _,itemType in ipairs(itemTypes) do
		local items = inventory:getAllTypeRecurse(itemType)
		if items then
			for i=0,items:size()-1 do
				table.insert(result, items:get(i))
			end
		end
	end
	return result
end

local function getBenchPressEquipment(player)
	local inventory = player:getInventory()
	local barbells = collectInventoryItemsByType(inventory, { "BarBell" })
	if #barbells > 0 then
		return { mode = "barbell", primary = barbells[1] }
	end

	local dumbbells = collectInventoryItemsByType(inventory, { "DumbBell" })
	if #dumbbells >= 2 then
		return {
			mode = "dumbbells",
			primary = dumbbells[1],
			secondary = dumbbells[2],
		}
	end

	return nil
end

local function equipBenchPressEquipment(player, equipment)
	if equipment.mode == "barbell" then
		ISWorldObjectContextMenu.equip(player, player:getPrimaryHandItem(), equipment.primary, true, true)
		return
	end

	ISWorldObjectContextMenu.equip(player, player:getPrimaryHandItem(), equipment.primary, true, false)
	ISWorldObjectContextMenu.equip(player, player:getSecondaryHandItem(), equipment.secondary, false, false)
end

function FWOUseBenchPressMenu.onUseBench(worldobjects, player, machine, actionType, length)
	if FWOUseBenchPressMenu.walkToFront(player, machine) then
	
		forceDropHeavyItems(player)
		
		local equipment = getBenchPressEquipment(player)
		if not equipment then
			player:Say(getText("IGUI_need_barbell"))
			return
		end
		if player:getMoodles():getMoodleLevel(MoodleType.Endurance) > 2 then
			player:Say(getText("IGUI_low_endurance"))
			return
		end
		if player:getMoodles():getMoodleLevel(MoodleType.Pain) > 3 then
			player:Say(getText("IGUI_pain"))
			return
		end
		
		if not SandboxVars.FWOWorkingTreadmill.BenchTreadKeepBagsOn then
			for i=0,player:getWornItems():size()-1 do
				local item = player:getWornItems():get(i):getItem();
				if item and instanceof(item, "InventoryContainer") then
					ISTimedActionQueue.add(ISUnequipAction:new(player, item, 50));
					if SandboxVars.FWOWorkingTreadmill.BenchpressDropBags then
						-- ISDropItemAction doesn't exist as a class; vanilla drops items to the
						-- floor via an inventory transfer to the floor container instead (see
						-- ISInventoryPaneContextMenu.dropItem).
						ISTimedActionQueue.add(ISInventoryTransferUtil.newInventoryTransferAction(player, item, item:getContainer(), ISInventoryPage.GetFloorContainer(player:getPlayerNum())));
					end
				end
			end
		end
		
		if player:getMoodles():getMoodleLevel(MoodleType.HeavyLoad) > 2 then
			player:Say(getText("IGUI_heavy"))
			return
		end
		
		equipBenchPressEquipment(player, equipment)

		ISTimedActionQueue.add(ISFitnessAction:new(player, actionType, length , ISFitnessUI:new(0,0, 600, 350, player) , FitnessExercises.exercisesType.benchpress ))
	end
end

Events.OnPreFillWorldObjectContextMenu.Add(FWOUseBenchPressMenu.doBuildMenu);
