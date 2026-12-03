require "TimedActions/ISBaseTimedAction"
require "ShelterHold/Hold_BeehiveCompat"

HE_ItemSlotRemoveAction = ISBaseTimedAction:derive("HE_ItemSlotRemoveAction")

function HE_ItemSlotRemoveAction:isValid()
    if not self.resource or self.resource:isEmpty() then return false end
	return true
end

function HE_ItemSlotRemoveAction:update()
	self.character:setMetabolicTarget(Metabolics.LightWork)
	self.character:faceThisObject(self.entity)
end

function HE_ItemSlotRemoveAction:start()
	if not self.resource or self.resource:isEmpty() then
		self:stop()
		return
	end
    if self.itemSlot then
        self.itemSlot.actionRemove = self
    end
    -- The client transports an item ID to the authoritative server.
    if type(self.targetItem) == "number" then
        self.item = HoldBeehiveCompat.getExactResourceItem(
            self.resource, self.targetItem)
    else
        self.item = self.targetItem
    end
    if not self.item then
        self:stop()
        return
    end
    self.maxTime = 30+(self.item:getWeight()*3)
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

function HE_ItemSlotRemoveAction:stop()
    ISBaseTimedAction.stop(self)
    self:stopSound()
    if self.item ~= nil then
        self.item:setJobDelta(0.0)
	end
    if self.itemSlot then
        self.itemSlot.actionRemove = nil
    end
end

function HE_ItemSlotRemoveAction:perform()
    self:stopSound()
    if self.item then
		ISInventoryPage.dirtyUI()
    end
    if self.itemSlot then
        self.itemSlot.actionRemove = nil
    end
	ISBaseTimedAction.perform(self)
end

function HE_ItemSlotRemoveAction:complete()
    if not self.resource or not self.entity or not self.entity:getSquare() then return false end
    if not self.targetItem then return false end

    -- A stale ID must never remove a different frame via pollItem().
    local removedItem = nil
    if type(self.targetItem) == "number" then
        removedItem = HoldBeehiveCompat.removeExactResourceItem(
            self.resource, self.targetItem)
    else
        removedItem = HoldBeehiveCompat.removeExactResourceItem(
            self.resource, self.targetItem:getID())
    end
    if not removedItem then return false end

    self.resource:sync()
    self.character:getInventory():AddItem(removedItem)
    sendAddItemToContainer(self.character:getInventory(), removedItem)
    return true
end

function HE_ItemSlotRemoveAction:getDuration()
	return 30
end

function HE_ItemSlotRemoveAction:stopSound()
	if self.sound and self.character:getEmitter():isPlaying(self.sound) then
		self.character:stopOrTriggerSound(self.sound)
	end
end

-- NetTimedAction serializes constructor arguments by parameter name.
-- Keep targetItem named exactly like the field sent by the MP client.
function HE_ItemSlotRemoveAction:new(character, entity, resource, targetItem)
	local o = ISBaseTimedAction.new(self, character)
	o.entity = entity
	o.resource = resource
    o.itemSlot = nil
	-- Match vanilla ISItemSlotRemoveAction: only send an ID in MP client.
    o.targetItem = (isClient() and targetItem) and targetItem:getID() or targetItem
	o.maxTime = o:getDuration()
	return o
end