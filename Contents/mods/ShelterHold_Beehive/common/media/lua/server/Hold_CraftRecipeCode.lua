require "ShelterHold/Hold_BeehiveCompat"
require "Hold_BeeswaxOnTest"

Hold_CraftRecipeCode = Hold_CraftRecipeCode or {}
Hold_CraftRecipeCode.OnCreate = {}

function Hold_CraftRecipeCode.OnCreate.ModifyHiveFrameUses(craftRecipeData, character)
	local inputItems = craftRecipeData:getAllConsumedItems()
	local targetItem = nil
	for i = 0, inputItems:size() - 1 do
		local item = inputItems:get(i)
		if HoldBeehiveCompat.isHiveFrame(item) then
			targetItem = item
		end
	end

	local createdItems = craftRecipeData:getAllCreatedItems()

	for i = 0, createdItems:size() - 1 do
		local item = createdItems:get(i)

		if HoldBeehiveCompat.isHiveFrame(item) then
			item:setCurrentUsesFloat(0.0)
			if targetItem then
				item:setCondition(targetItem:getCondition())
			end

            -- ISHandcraftAction adds/syncs created outputs before luaCallOnCreate().
            -- Send the corrected drainable state afterwards so MP clients do not
            -- keep the default 100% uses value for a newly-created empty frame.
            if isServer() and sendItemStats then
                sendItemStats(item)
            end
		end
	end
end

function Hold_CraftRecipeCode.OnCreate.Add2HoneytoFood(craftRecipeData, character)
	local inputItems = craftRecipeData:getAllConsumedItems()
	local hungChange = 0
	local calories = 0
	local carbohydrates = 0
	local unhappiness = 0
	local thirstChange = 0
	local lipids = 0
	local proteins = 0
	for i = 0, inputItems:size() - 1 do
		local item = inputItems:get(i)
		if item and item:isFood() then
			hungChange = item:getHungChange()
			calories = item:getCalories()
			carbohydrates = item:getCarbohydrates()
			unhappiness = item:getUnhappyChange()
			thirstChange = item:getThirstChange()
			lipids = item:getLipids()
			proteins = item:getProteins()
		end
	end

	local createdItems = craftRecipeData:getAllCreatedItems()

	for i = 0, createdItems:size() - 1 do
		local item = createdItems:get(i)

		if item and item:isFood() then
			item:setHungChange(hungChange - 0.05)
			item:setCalories(calories + 200)
			item:setCarbohydrates(carbohydrates + 60)
			item:setUnhappyChange(unhappiness)
			item:setThirstChange(thirstChange)
			item:setLipids(lipids)
			item:setProteins(proteins)
		end
	end
end


-- Report the result on the owning client so feedback is localized correctly in MP.
local function showBeeswaxMaintenanceResult(character, succeeded)
    if not character then return end
    if isServer() then
        sendServerCommand(character, "ShelterHoldBeehive", "WaxMaintenanceResult", {
            succeeded = succeeded,
            playerOnlineID = character:getOnlineID(),
        })
    elseif HaloTextHelper then
        local key = succeeded and "IGUI_Hold_BeeswaxMaintenanceSuccess"
            or "IGUI_Hold_BeeswaxMaintenanceFailure"
        HaloTextHelper.addText(character, getText(key))
    end
end

function Hold_CraftRecipeCode.OnCreate.MaintenanceWeapon(craftRecipeData, character)
    local item = craftRecipeData and craftRecipeData:getFirstInputItemWithFlag("Prop1")
    if not item then return end

    -- Waxing reduces the general repair history. It does not repair the head,
    -- restore Condition or sharpen the item, including composite weapons.
    local repairCount = item:getHaveBeenRepaired()
    if not repairCount or repairCount <= 0 then
        -- A stale selection can become ineligible between recipe display and commit.
        showBeeswaxMaintenanceResult(character, false)
        return
    end

    local skill = craftRecipeData:getRecipe():getHighestRelevantSkillLevel(character)
    local failChance = 25 - (skill * 2) + (repairCount * 3)
    local succeeded = ZombRand(100) >= failChance
    if succeeded then
        item:setHaveBeenRepaired(repairCount - 1)
        item:syncItemFields()
    end

    -- Failures intentionally consume wax but leave the item undamaged.
    showBeeswaxMaintenanceResult(character, succeeded)
end
