require "TimedActions/ISBaseTimedAction"

Hold_AddBaitHiveWaxAction = ISBaseTimedAction:derive("Hold_AddBaitHiveWaxAction")

function Hold_AddBaitHiveWaxAction:isValid()
    self.trap:updateFromIsoObject()
    return self.trap:getIsoObject() ~= nil
        and not self.trap.bait
        and not (self.trap.animal and self.trap.animal.type)
        and self.character:getInventory():contains(self.bait)
end

function Hold_AddBaitHiveWaxAction:waitToStart()
    self.character:faceThisObject(self.trap:getIsoObject())
    return self.character:shouldBeTurning()
end

function Hold_AddBaitHiveWaxAction:update()
    self.character:faceThisObject(self.trap:getIsoObject())
    self.character:setMetabolicTarget(Metabolics.LightDomestic)
end

function Hold_AddBaitHiveWaxAction:start()
    self:setActionAnim("Loot")
    self.character:SetVariable("LootPosition", "Low")
    self:setOverrideHandModels(nil, nil)
end

function Hold_AddBaitHiveWaxAction:stop()
    ISBaseTimedAction.stop(self)
end

function Hold_AddBaitHiveWaxAction:perform()
    ISBaseTimedAction.perform(self)
end

function Hold_AddBaitHiveWaxAction:complete()
    local trap = STrapSystem.instance:getLuaObjectAt(self.trap.x, self.trap.y, self.trap.z)
    if not trap or trap.bait or (trap.animal and trap.animal.type) then
        return false
    end

    local inventory = self.character:getInventory()
    inventory:Remove(self.bait)
    sendRemoveItemFromContainer(inventory, self.bait)

    -- Beeswax is non-perishable, so age zero remains valid for the trap freshness check.
    trap:addBait("Hold.Beeswax", 0, 0, self.character)
    return true
end

function Hold_AddBaitHiveWaxAction:getDuration()
    if self.character:isTimedActionInstant() then
        return 1
    end
    return 20
end

function Hold_AddBaitHiveWaxAction:new(character, bait, trap)
    local o = ISBaseTimedAction.new(self, character)
    o.bait = bait
    o.trap = trap
    o.stopOnWalk = false
    o.stopOnRun = false
    o.maxTime = o:getDuration()
    return o
end
