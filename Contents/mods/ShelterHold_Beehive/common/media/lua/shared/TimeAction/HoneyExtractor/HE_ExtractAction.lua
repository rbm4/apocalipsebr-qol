require "TimedActions/ISBaseTimedAction"
require "ShelterHold/Hold_BeehiveCompat"

Hold_ExtractHoneyAction = ISBaseTimedAction:derive("Hold_ExtractHoneyAction")

-- Extraction time is intentionally longer than a simple fluid transfer and scales
-- with the number of frames being processed. With four extractor slots this gives
-- 240 / 320 / 400 / 480 timed-action units for one through four frames.
local EXTRACT_SPIN_UP_TIME = 160
local EXTRACT_TIME_PER_FRAME = 80

local function Hold_GetExtractableFrameCount(entity)
    if not entity or not entity:hasComponent(ComponentType.Resources) then
        return 1
    end

    local resources = entity:getComponent(ComponentType.Resources)
    local inputResources = resources and resources:getResourcesForGroup("input_slot")
    if not inputResources then
        return 1
    end

    local frameCount = 0
    for i = 0, inputResources:size() - 1 do
        local resource = inputResources:get(i)
        if resource and not resource:isEmpty() then
            local item = resource:peekItem()
            if item and item:getCurrentUsesFloat() >= 0.5 and item:getCondition() > 0 then
                frameCount = frameCount + 1
            end
        end
    end

    return math.max(frameCount, 1)
end

local function Hold_SyncHoneyExtractorEntity(entity)
    if isServer() and entity then
        entity:sendSyncEntity(nil)
    end
end

local function Hold_ClearExtractUIAction(action)
    if action.UItarget and action.UItarget.actionExtract == action then
        action.UItarget.actionExtract = nil
    end
end

function Hold_ExtractHoneyAction:isValid()
    if not self.entity then return false end
    if not self.entity:getFluidContainer() then return false end
    if not self.entity:hasComponent(ComponentType.Resources) then return false end
    
    return true
end

function Hold_ExtractHoneyAction:update()
    self.character:faceThisObject(self.entity)
    self.character:setMetabolicTarget(Metabolics.LightDomestic)
end

function Hold_ExtractHoneyAction:start()
    if self.UItarget then
        self.UItarget.actionExtract = self
    end

    self:setActionAnim("disassemble")
    self:setOverrideHandModels(nil, nil)
    self.sound = self.character:playSound("CraftingSound")
end


function Hold_ExtractHoneyAction:forceCancel()
    -- Called when this queued action is removed before it has started.
    Hold_ClearExtractUIAction(self)
end

function Hold_ExtractHoneyAction:stop()
    if self.sound and self.character:getEmitter():isPlaying(self.sound) then
        self.character:stopOrTriggerSound(self.sound)
    end

    Hold_ClearExtractUIAction(self)
    ISBaseTimedAction.stop(self)
end

function Hold_ExtractHoneyAction:complete()
    if not self.entity or not self.entity:hasComponent(ComponentType.Resources) then
        Hold_ClearExtractUIAction(self)
        return false
    end

    local resources = self.entity:getComponent(ComponentType.Resources)
    local fluidContainer = self.entity:getFluidContainer()
    if not resources or not fluidContainer then
        Hold_ClearExtractUIAction(self)
        return false
    end

    -- Reject incompatible fluids before modifying any frame. Some older B42
    -- builds expose a different fluid API, so keep the capacity check as a
    -- fallback rather than introducing a branch-specific dependency.
    if Fluid and Fluid.Get and fluidContainer.canAddFluid then
        local rawHoney = Fluid.Get("RawHoney")
        if not rawHoney or not fluidContainer:canAddFluid(rawHoney) then
            Hold_ClearExtractUIAction(self)
            return false
        end
    end

    local inputResources = resources:getResourcesForGroup("input_slot")
    local freeCapacity = fluidContainer:getFreeCapacity()
    local fluidToAdd = 0
    local convertedFrames = 0
    local damageChance = 20
    local isAddDamage = ZombRand(100) < damageChance

    if inputResources and freeCapacity > 0 then
        for i = 0, inputResources:size() - 1 do
            local resource = inputResources:get(i)
            local item = resource and resource:peekItem() or nil
            if item and item:getCurrentUsesFloat() >= 0.5 and item:getCondition() > 0 then
                local yield = (item:getCurrentUsesFloat() - 0.25) * 2
                -- Preserve the whole frame if its complete yield cannot fit.
                if yield > 0 and yield <= freeCapacity + 0.00001 then
                    local newCondition = item:getCondition() - (isAddDamage and 1 or 0)
                    local newType = newCondition > 0
                        and "Hold.HiveFrame_Wax" or "Hold.HiveFrame_Basic"
                    local newProgress = newCondition > 0 and 0.25 or 0
                    local newItem = instanceItem(newType)
                    if newItem then
                        newItem:setCondition(newCondition)
                        newItem:setCurrentUsesFloat(newProgress)
                        if HoldBeehiveCompat.replaceResourceFrame(
                            resource, item, newItem, self.entity:getSquare()) then
                            convertedFrames = convertedFrames + 1
                            fluidToAdd = fluidToAdd + yield
                            freeCapacity = freeCapacity - yield
                        end
                    end
                end
            end
        end
    end

    if convertedFrames > 0 then
        fluidContainer:addFluid("RawHoney", fluidToAdd)
        Hold_SyncHoneyExtractorEntity(self.entity)
    end

    Hold_ClearExtractUIAction(self)
    return convertedFrames > 0
end

function Hold_ExtractHoneyAction:perform()
    if self.sound and self.character:getEmitter():isPlaying(self.sound) then
        self.character:stopOrTriggerSound(self.sound)
    end

    Hold_ClearExtractUIAction(self)
    ISBaseTimedAction.perform(self)
end

function Hold_ExtractHoneyAction:getDuration()
    local frameCount = Hold_GetExtractableFrameCount(self.entity)
    return EXTRACT_SPIN_UP_TIME + (EXTRACT_TIME_PER_FRAME * frameCount)
end

function Hold_ExtractHoneyAction:new(character, entity)
    local o = ISBaseTimedAction.new(self, character)
    
    o.entity = entity
    o.character = character
    o.maxTime = o:getDuration()
    
    return o
end