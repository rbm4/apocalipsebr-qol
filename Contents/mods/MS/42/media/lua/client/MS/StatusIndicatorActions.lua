StatusIndicatorActions = {}

StatusIndicatorActions.onDoubleClick = function(indicator)
    if not indicator or indicator.hidden == true or indicator._runtimeAutoHidden == true or indicator._matrixAutoHidden == true then return end

    local player = indicator.player
    if not player or player:isDead() then return end
    
    local indicatorType = indicator:getType()
    local inventory = player:getInventory()
    local bodyDamage = player:getBodyDamage()
    local playerNum = indicator.playerIndex

    if indicatorType == "ISThirstStatusIndicator" then
        StatusIndicatorActions.handleThirst(player, inventory)
    elseif indicatorType == "ISHungerStatusIndicator" then
        StatusIndicatorActions.handleHunger(player, inventory, playerNum)
    elseif indicatorType == "ISEnduranceStatusIndicator" then
        StatusIndicatorActions.handleEndurance(player)
    elseif indicatorType == "ISFatigueStatusIndicator" then
        StatusIndicatorActions.handleFatigue(player, inventory, playerNum)
    elseif indicatorType == "ISStressStatusIndicator" then
        StatusIndicatorActions.handleStress(player, inventory, playerNum)
    elseif indicatorType == "ISPanicStatusIndicator" then
        StatusIndicatorActions.handlePanic(player, inventory, playerNum)
    elseif indicatorType == "ISHealthStatusIndicator" or indicatorType == "ISBleedingStatusIndicator" then
        StatusIndicatorActions.handleHealth(player, inventory, bodyDamage, playerNum)
    elseif indicatorType == "ISSicknessStatusIndicator" then
        StatusIndicatorActions.handleSickness(player, inventory, playerNum)
    elseif indicatorType == "ISPainStatusIndicator" then
        StatusIndicatorActions.handlePain(player, inventory, playerNum)
    elseif indicatorType == "ISCalorieStatusIndicator" then
        StatusIndicatorActions.handleCalorie(player, inventory, playerNum)
    elseif indicatorType == "ISProteinsStatusIndicator" then
        StatusIndicatorActions.handleProteins(player, inventory, playerNum)
    elseif indicatorType == "ISLipidsStatusIndicator" then
        StatusIndicatorActions.handleLipids(player, inventory, playerNum)
    elseif indicatorType == "ISBoredomStatusIndicator" then
        StatusIndicatorActions.handleBoredom(player, inventory, playerNum)
    elseif indicatorType == "ISUnhappynessStatusIndicator" then
        StatusIndicatorActions.handleUnhappyness(player, inventory, playerNum)
    end
end

-- ------------------------------------------- --
-- Thirst -- Drink Function
-- ------------------------------------------- --
StatusIndicatorActions.handleThirst = function(player, inventory)
    local thirst = player:getStats():getThirst()
    if thirst <= 0 then return end
    
    local item = inventory:getFirstEvalRecurse(StatusIndicatorActions.evalDrinkableItems)
    if item then
        local fluidContainer = item:getFluidContainer()
        local amountThirst = math.abs(fluidContainer:getProperties():getThirstChange())
        local drinkRatio = 1 
        if amountThirst > 0 then
            local ratioForThirst = thirst/amountThirst
            if ratioForThirst < 1 then
                drinkRatio = ratioForThirst
            end
        end
        local baseThirst = fluidContainer:getAmount()/fluidContainer:getCapacity()
        if drinkRatio == 1 and baseThirst >= 0.5 then
            if thirst < 0.3 then
                drinkRatio = 0.5
            elseif thirst < 0.15 and baseThirst >= 0.25 then
                drinkRatio = 0.25
            end
        end
        ISInventoryPaneContextMenu.onDrinkFluid(item, drinkRatio, player)
    end
end

StatusIndicatorActions.evalDrinkableItems = function(item)
    if not item:getFluidContainer() then return false end
    local fluidContainer = item:getFluidContainer()
    if fluidContainer:isEmpty() then return false end
    if not fluidContainer:canPlayerEmpty() then return false end
    if fluidContainer:isPoisonous() then return false end
    if fluidContainer:isCategory(FluidCategory.Alcoholic) then return false end
    if fluidContainer:getCapacity() > 3.0 then return false end
    local thirstChange = fluidContainer:getProperties():getThirstChange()
    if thirstChange >= 0 then return false end
    if fluidContainer:getAmount() <= 0 then return false end
    if item:isFavorite() then return false end
    
    return true
end

-- ------------------------------------------- --
-- Eat Function
-- ------------------------------------------- --
StatusIndicatorActions.handleEating = function(player, inventory, playerNum)
    local hunger = player:getStats():getHunger()
    if player:getMoodles():getMoodleLevel(MoodleType.FoodEaten) >= 3 then 
        return 
    end
    
    local item = inventory:getFirstEvalRecurse(StatusIndicatorActions.evalFoodItems)
    if item then
        local hungerChange = item:getHungerChange()
        local hungerReduction = math.abs(hungerChange)
        local eatRatio = 1
        
        if hungerReduction > 0 then
            eatRatio = hunger / hungerReduction

            if eatRatio > 1 then
                eatRatio = 1
            elseif eatRatio < 0.1 then
                eatRatio = 0.1
            end
        end
        ISInventoryPaneContextMenu.onEatItems({item}, eatRatio, playerNum)
    end
end

StatusIndicatorActions.evalFoodItems = function(item)
    if not item:IsFood() then return false end
    local scriptItem = item:getScriptItem()
    if scriptItem:isCantEat() then return false end
    if item:getHungerChange() >= 0 then return false end
    if item:isAlcoholic() then return false end
    if item:isSpice() then return false end
    if item:isTainted() then return false end
    if item:isRotten() then return false end
    if item:isCookable() and item:isbDangerousUncooked() and not item:isCooked() then return false end
    if item:isFrozen() then return false end
    if item:isBurnt() then return false end
    if item:isPoison() or item:getPoisonPower() > 0 then return false end
    if item:isFavorite() then return false end
    return true
end

-- ------------------------------------------- --
-- Calorie
-- ------------------------------------------- --
StatusIndicatorActions.handleCalorie = function(player, inventory, playerNum)
    StatusIndicatorActions.handleEating(player, inventory, playerNum)
end

-- ------------------------------------------- --
-- Proteins
-- ------------------------------------------- --
StatusIndicatorActions.handleProteins = function(player, inventory, playerNum)
    StatusIndicatorActions.handleEating(player, inventory, playerNum)
end

-- ------------------------------------------- --
-- Lipids
-- ------------------------------------------- --
StatusIndicatorActions.handleLipids = function(player, inventory, playerNum)
    StatusIndicatorActions.handleEating(player, inventory, playerNum)
end

-- ------------------------------------------- --
-- Hunger
-- ------------------------------------------- --
StatusIndicatorActions.handleHunger = function(player, inventory, playerNum)
    StatusIndicatorActions.handleEating(player, inventory, playerNum)
end

-- ------------------------------------------- --
-- Endurance -- sit down
-- ------------------------------------------- --
StatusIndicatorActions.handleEndurance = function(player)
    if not player:isSitOnGround() and not player:isSittingOnFurniture() then
        player:reportEvent("EventSitOnGround")
    end
end

-- ------------------------------------------- --
-- Fatigue
-- ------------------------------------------- --
StatusIndicatorActions.handleFatigue = function(player, inventory, playerNum)
    -- 1.Vitamins
    local item = inventory:getFirstTypeRecurse("Base.PillsVitamins")
    if item then
        ISInventoryPaneContextMenu.onPillsItems({item}, playerNum)
        return
    end

    -- 2.hotdrink
    local liquidItem = inventory:getFirstEvalRecurse(StatusIndicatorActions.evalCoffeeOrTeaItems)
    if liquidItem then
        ISInventoryPaneContextMenu.onDrinkFluid(liquidItem, 1, player)
        return
    end

    -- 3.Teabag
    item = inventory:getFirstTypeRecurse("Base.Teabag2")
    if item then
        ISInventoryPaneContextMenu.onEatItems({item}, 1, playerNum)
        return
    end
    
    -- 4.Coffee
    item = inventory:getFirstTypeRecurse("Base.Coffee2")
    if item then
        ISInventoryPaneContextMenu.onEatItems({item}, 1, playerNum)
        return
    end
end

StatusIndicatorActions.evalCoffeeOrTeaItems = function(item)
    if not item:getFluidContainer() then return false end
    local fluidContainer = item:getFluidContainer()
    if fluidContainer:isEmpty() then return false end
    if not fluidContainer:canPlayerEmpty() then return false end
    if fluidContainer:getCapacity() > 3.0 then return false end
    if fluidContainer:getAmount() <= 0 then return false end
    if item:isFavorite() then return false end
    local primaryFluid = fluidContainer:getPrimaryFluid()
    if primaryFluid then
        local fluidType = primaryFluid:getFluidType()
        if fluidType == FluidType.Coffee or fluidType == FluidType.Tea then
            return true
        end
    end
    
    return false
end

-- ------------------------------------------- --
-- Boredom -- read book
-- ------------------------------------------- --
StatusIndicatorActions.handleBoredom = function(player, inventory, playerNum)
    local evalBoredomItems = function(item)
        local scriptItem = item:getScriptItem()
        if scriptItem:getType() ~= Type.Literature then return false end
        if scriptItem:getBoredomChange() >= 0 then return false end
        local literatureTitle = item:getModData().literatureTitle
        if literatureTitle and player:isLiteratureRead(literatureTitle) then return false end
        return true
    end
    
    local item = inventory:getFirstEvalRecurse(evalBoredomItems)
    if item then
        ISInventoryPaneContextMenu.onLiteratureItems({item}, playerNum)
    end
end

-- ------------------------------------------- --
-- Stress -- read book
-- ------------------------------------------- --
StatusIndicatorActions.handleStress = function(player, inventory, playerNum)
    local evalStressItems = function(item)
        local scriptItem = item:getScriptItem()
        if scriptItem:getType() ~= Type.Literature then return false end
        if scriptItem:getStressChange() >= 0 then return false end
        local literatureTitle = item:getModData().literatureTitle
        if literatureTitle and player:isLiteratureRead(literatureTitle) then return false end
        return true
    end
    
    local item = inventory:getFirstEvalRecurse(evalStressItems)
    if item then
        ISInventoryPaneContextMenu.onLiteratureItems({item}, playerNum)
    end
end

-- ------------------------------------------- --
-- Panic
-- ------------------------------------------- --
StatusIndicatorActions.handlePanic = function(player, inventory, playerNum)
    -- 1.PillsBeta
    local item = inventory:getFirstTypeRecurse("Base.PillsBeta")
    if item then
        ISInventoryPaneContextMenu.onPillsItems({item}, playerNum)
        return
    end
    
    -- 2.Alcoholic
    local alcoholItem = inventory:getFirstEvalRecurse(StatusIndicatorActions.evalAlcoholicItems)
    if alcoholItem then
        ISInventoryPaneContextMenu.onDrinkFluid(alcoholItem, 0.25, player)
    end
end

-- ------------------------------------------- --
-- Health -- use Bandage
-- ------------------------------------------- --
StatusIndicatorActions.handleHealth = function(player, inventory, bodyDamage, playerNum)
    local bandage = inventory:getFirstEvalRecurse(StatusIndicatorActions.evalBandageItems)
    if bandage then
        local targetPart = nil
        for i=0, BodyPartType.MAX:index() - 1 do
            local bodyPartType = BodyPartType.FromIndex(i)
            local bodyPart = bodyDamage:getBodyPart(bodyPartType)
            if bodyPart:bleeding() or bodyPart:getDeepWoundTime() > 0 or bodyPart:haveBullet() then
                targetPart = bodyPart
                break
            end
        end
        
        if targetPart then
            ISInventoryPaneContextMenu.applyBandage(bandage, targetPart, playerNum)
        end
    end
end

StatusIndicatorActions.evalBandageItems = function(item)
    return item:getBandagePower() > 0
end

-- ------------------------------------------- --
-- Sickness
-- ------------------------------------------- --
StatusIndicatorActions.handleSickness = function(player, inventory, playerNum)
    -- Antibiotics
    local item = inventory:getFirstTypeRecurse("Base.Antibiotics")
    if item then
        ISInventoryPaneContextMenu.onEatItems({item}, 1, playerNum)
    end
end

-- ------------------------------------------- --
-- Unhappy
-- ------------------------------------------- --
StatusIndicatorActions.handleUnhappyness = function(player, inventory, playerNum)
    -- AntiDep
    local item = inventory:getFirstTypeRecurse("Base.PillsAntiDep")
    if item then
        ISInventoryPaneContextMenu.onPillsItems({item}, playerNum)
    end
end

-- ------------------------------------------- --
-- Pain
-- ------------------------------------------- --
StatusIndicatorActions.handlePain = function(player, inventory, playerNum)
    -- 1.Painkiller
    local item = inventory:getFirstTypeRecurse("Base.Pills")
    if item then
        ISInventoryPaneContextMenu.onPillsItems({item}, playerNum)
        return
    end
    
    -- 2.Alcoholic
    local alcoholItem = inventory:getFirstEvalRecurse(StatusIndicatorActions.evalAlcoholicItems)
    if alcoholItem then
        ISInventoryPaneContextMenu.onDrinkFluid(alcoholItem, 0.25, player)
    end
end

-- ------------------------------------------- --
-- Eval Alcoholic Items
-- ------------------------------------------- --
StatusIndicatorActions.evalAlcoholicItems = function(item)
    if not item:getFluidContainer() then return false end
    local fluidContainer = item:getFluidContainer()
    if fluidContainer:isEmpty() then return false end
    if not fluidContainer:canPlayerEmpty() then return false end
    if not fluidContainer:isCategory(FluidCategory.Alcoholic) then return false end
    if fluidContainer:getCapacity() > 3.0 then return false end
    if fluidContainer:getAmount() <= 0 then return false end
    if item:isFavorite() then return false end
    
    return true
end

return StatusIndicatorActions