-- Shared by the original cosplay mods. Each mod registers its own item IDs.
if ApocBRCosplayWearGuard then return end

require "TimedActions/ISWearClothing"

local restricted = {}
local guard = {}

function guard.register(fullType)
    restricted[fullType] = true
end

function guard.blocks(character, item)
    return item and character and instanceof(character, "IsoPlayer") and not character:isNpc()
        and restricted[item:getFullType()] == true
end

local originalIsValid = ISWearClothing.isValid
function ISWearClothing:isValid()
    if guard.blocks(self.character, self.item) then return false end
    return originalIsValid(self)
end

-- B42 timed actions also complete on the server.
local originalComplete = ISWearClothing.complete
function ISWearClothing:complete()
    if guard.blocks(self.character, self.item) then return false end
    return originalComplete(self)
end

ApocBRCosplayWearGuard = guard
