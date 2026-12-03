require "TimedActions/ISBaseTimedAction"
require "ShelterHold/Hold_BeehiveCompat"

Hold_RemoveQueenAction = ISBaseTimedAction:derive("Hold_RemoveQueenAction")

function Hold_RemoveQueenAction:isValid()
    if not self.resource or self.resource:isEmpty() then return false end
	return true
end

function Hold_RemoveQueenAction:update()
    self.character:setMetabolicTarget(Metabolics.LightWork)
    self.character:faceThisObject(self.entity)
end

function Hold_RemoveQueenAction:start()
	if not self.resource or self.resource:isEmpty() then
		self:stop()
		return
	end

    if self.queenSlot then
        self.queenSlot.actionRemove = self
    end

    self.item = HoldBeehiveCompat.getResourceItemByTarget(self.resource, self.targetItem)
    if not self.item then
        self:stop()
        return
    end
	self:setActionAnim("Loot")
	self:setAnimVariable("LootPosition", "")
	self:setOverrideHandModels(nil, nil)
	if self.item:getStaticModel() then
		self:setOverrideHandModels(nil, self.item:getStaticModel())
	end
    local craftBenchSounds = self.entity:getComponent(ComponentType.CraftBenchSounds)
    if craftBenchSounds ~= nil then
        local soundName = craftBenchSounds:getSoundName("RemoveInput", nil)
        if soundName ~= nil and soundName ~= "" then
            self.sound = self.character:playSound(soundName)
        end
    end
end

function Hold_RemoveQueenAction:stop()
    ISBaseTimedAction.stop(self)
    self:stopSound()
    if self.item ~= nil then
        self.item:setJobDelta(0.0)
	end
    if self.queenSlot then
        self.queenSlot.actionRemove = nil
    end
end

function Hold_RemoveQueenAction:perform()
    self:stopSound()
    if self.item then
		ISInventoryPage.dirtyUI()
    end
    if self.queenSlot then
        self.queenSlot.actionRemove = nil
    end
	ISBaseTimedAction.perform(self)
end

function Hold_RemoveQueenAction:complete()
    if not self.resource or self.resource:isEmpty() then return false end
    if not self.entity or not self.entity:getSquare() then return false end

    -- Resolve (or restore) the Beehive GlobalObject before removing the Queen
    -- from the Resource so a transient/missing GlobalObject cannot leave the
    -- Resource and saved queen state out of sync.
    local beehiveObject = HoldBeehiveCompat.getOrRestoreServerBeehiveObject(self.entity)
    if not beehiveObject then return false end

    -- Preserve the queen type before removeQueen() clears modData. The sting
    -- check needs this value to keep the original day/night and Zombee rules.
    local queenType = self.entity:getModData().queenBee

    local removedItem = HoldBeehiveCompat.removeResourceItemByTarget(self.resource, self.targetItem)
    if not removedItem then return false end

    self.character:getInventory():AddItem(removedItem)
    sendAddItemToContainer(self.character:getInventory(), removedItem)

    beehiveObject:removeQueen()

    self:checkBeeSting(queenType)
    return true
end

function Hold_RemoveQueenAction:checkBeeSting(queenType)
    if not queenType then return end

    local zombeeInside = queenType == "Zombee"
    if not zombeeInside and not getGameTime():isDay() then return end

    if self:isWearingProtectSuit() then return end

    local baseChance = 40
    local skillLevel = self.character:getPerkLevel(Perks.Husbandry)
    local chance = math.max(0, (baseChance - (baseChance / 10) * skillLevel))
    if ZombRand(100) < chance then
        local bodyPart = self.character:getBodyDamage():getBodyPart(BodyPartType.getRandom())
        if bodyPart and bodyPart:getType() ~= BodyPartType.Neck then
            local bleedingTime = bodyPart:getBleedingTime()
            local oldScratchTime = bodyPart:getScratchTime()
            -- Bee stings must not transmit the Knox infection.
            bodyPart:setScratched(true, true)
            bodyPart:setBleedingTime(bleedingTime)
            local newScratchTime = bodyPart:getScratchTime()
            if oldScratchTime > 0 then
                bodyPart:setScratchTime((newScratchTime - oldScratchTime) * 0.02 + oldScratchTime)
            else
                bodyPart:setScratchTime(newScratchTime * 0.02)
            end
            HoldBeehiveCompat.addBeeStingPain(bodyPart)
        end

        HoldBeehiveCompat.playCharacterSound(self.character, "Hold_BeePrick")
    end
end

function Hold_RemoveQueenAction:isWearingProtectSuit()
    local wornItems = self.character:getWornItems()
    if not wornItems then return false end

    local hasSpiffoSuit = false
    local hasSpiffoHat = false
    
    for i = 0, wornItems:size() - 1 do
        local wornItem = wornItems:get(i)
        local item = wornItem:getItem()
        if HoldBeehiveCompat.isHazmatSuit(item) then
            return true
        end
		local itemType = item:getFullType()
		if itemType == "Base.SpiffoSuit" then
			hasSpiffoSuit = true
		elseif itemType == "Base.Hat_Spiffo" then
			hasSpiffoHat = true
		end
    end
    
    return hasSpiffoSuit and hasSpiffoHat
end

function Hold_RemoveQueenAction:getDuration()
    local base = 100
    local level = self.character:getPerkLevel(Perks.Husbandry)
    local duration = base - (level * 5)
    if duration < 1 then duration = 1 end
    return duration
end

function Hold_RemoveQueenAction:stopSound()
	if self.sound and self.character:getEmitter():isPlaying(self.sound) then
		self.character:stopOrTriggerSound(self.sound)
	end
end

-- NetTimedAction serializes constructor arguments by parameter name.
-- Keep targetItem named exactly like the field sent by the MP client.
function Hold_RemoveQueenAction:new(character, entity, resource, targetItem)
    local o = ISBaseTimedAction.new(self, character)
    o.entity = entity
    o.resource = resource
    o.queenSlot = nil
    -- Match B42.20 vanilla ISItemSlotRemoveAction. Resource-held items have no
    -- normal ItemContainer, so passing the InventoryItem through NetTimedAction
    -- is unreliable in MP. Send only the stable item ID from the client.
    if isClient() then
        o.targetItem = targetItem and targetItem:getID() or -1
    else
        o.targetItem = targetItem
    end
    o.maxTime = o:getDuration()
    return o
end
