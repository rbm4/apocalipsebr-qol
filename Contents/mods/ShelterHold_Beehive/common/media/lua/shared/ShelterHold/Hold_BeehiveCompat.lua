-- Hold_BeehiveCompat.lua
-- Small compatibility helpers for ShelterHold: Beehive.
-- Build 42.15+ moved many item-tag checks toward ItemTag objects, while older
-- B42 builds and older mod code often used string tags.  For this mod's own
-- items we use full item types, which is stable across B42.12 -> B42.21.

HoldBeehiveCompat = HoldBeehiveCompat or {}

local QUEEN_BEE_TYPES = {
    ["Hold.Honeybee"] = true,
    ["Hold.Bumblebee"] = true,
    ["Hold.Zombee"] = true,
}

local HIVE_FRAME_TYPES = {
    ["Hold.HiveFrame_Basic"] = "empty",
    ["Hold.HiveFrame_Wax"] = "wax",
    ["Hold.HiveFrame_Full"] = "full",
}

local function getFullTypeSafe(item)
    if not item or type(item.getFullType) ~= "function" then return nil end
    local ok, value = pcall(function() return item:getFullType() end)
    if ok then return value end
    return nil
end

function HoldBeehiveCompat.areZombeesEnabled()
    -- Preserve the legacy behavior if the sandbox option is unavailable.
    local options = SandboxVars and SandboxVars.ShelterHoldBeehive
    if not options or options.EnableZombees == nil then
        return true
    end
    return options.EnableZombees ~= false
end

function HoldBeehiveCompat.isQueenBee(item)
    local fullType = getFullTypeSafe(item)
    if fullType == "Hold.Zombee" and not HoldBeehiveCompat.areZombeesEnabled() then
        return false
    end
    return QUEEN_BEE_TYPES[fullType] == true
end

function HoldBeehiveCompat.isHiveFrame(item)
    return HIVE_FRAME_TYPES[getFullTypeSafe(item)] ~= nil
end

function HoldBeehiveCompat.isEmptyHiveFrame(item)
    return HIVE_FRAME_TYPES[getFullTypeSafe(item)] == "empty"
end

function HoldBeehiveCompat.isWaxHiveFrame(item)
    return HIVE_FRAME_TYPES[getFullTypeSafe(item)] == "wax"
end

function HoldBeehiveCompat.isFullHiveFrame(item)
    return HIVE_FRAME_TYPES[getFullTypeSafe(item)] == "full"
end

function HoldBeehiveCompat.isHazmatSuit(item)
    if not item then return false end

    -- ItemTag.HAZMAT_SUIT and InventoryItem:hasTag(ItemTag) are available
    -- throughout the supported B42.12.3 -> B42.21.x range. Using the typed
    -- tag directly avoids the String overload removed in B42.13+.
    return item:hasTag(ItemTag.HAZMAT_SUIT) == true
end

-- Return whether an entity can safely synchronize its UsingPlayer state.
-- IsoObject:getEntityNetID() returns -1 after the object has been removed from
-- its square; calling setUsingPlayer() in that state tries to send an invalid
-- GameEntity packet in MP. Keep this check shared by all SHB entity windows.
function HoldBeehiveCompat.canSyncUsingPlayer(entity)
    if not entity or not entity:getSquare() then return false end
    if entity:getObjectIndex() == -1 then return false end

    local ok, entityNetID = pcall(function()
        return entity:getEntityNetID()
    end)
    return ok and entityNetID ~= nil and entityNetID >= 0
end

-- Bee-sting checks run from NetTimedAction:complete(), which is authoritative
-- on the server in MP. SoundManager:playUISound() is client/UI-only and has no
-- uiEmitter on a Dedicated Server. Use the vanilla networked sound path on the
-- server and the character emitter in SP/client contexts.
function HoldBeehiveCompat.playCharacterSound(character, soundName)
    if not character or not soundName or soundName == "" then return end

    if isServer() then
        sendPlaySound(soundName, false, character)
    else
        character:playSound(soundName)
    end
end

-- Add short-lived pain for a bee sting without changing clothing protection.
-- BodyPart:DamageUpdate() reduces AdditionalPain by 0.005 * GameTime multiplier
-- per update. At normal 60-FPS simulation speed in B42.21 this is about
-- 0.24 pain points per real second, so 18..72 points correspond to roughly
-- 75..300 real seconds. With the default 1-hour day this is approximately
-- 30 in-game minutes to 2 in-game hours.
function HoldBeehiveCompat.addBeeStingPain(bodyPart)
    if not bodyPart then return 0 end

    -- Preserve beta2 behavior if the new sandbox option is unavailable in an
    -- older save/configuration. Only an explicit false disables sting pain.
    local options = SandboxVars and SandboxVars.ShelterHoldBeehive
    if options and options.EnableBeeStingPain == false then
        return 0
    end

    local stingPain = ZombRandFloat(18.0, 72.0)
    bodyPart:setAdditionalPain(bodyPart:getAdditionalPain() + stingPain)
    return stingPain
end

-- Resolve the server-side GlobalObject for a Beehive. If the IsoObject is
-- present but its GlobalObject is temporarily missing, use the vanilla
-- SGlobalObjectSystem recovery path to rebuild it from the IsoObject modData.
function HoldBeehiveCompat.getOrRestoreServerBeehiveObject(entity)
    if not entity then return nil end

    local square = entity:getSquare()
    if not square then return nil end

    local system = SBeehiveSystem and SBeehiveSystem.instance
    if not system then return nil end

    local beehiveObject = system:getLuaObjectOnSquare(square)
    if beehiveObject then return beehiveObject end

    if not system:isValidIsoObject(entity) then return nil end

    -- Vanilla SGlobalObjectSystem:loadIsoObject() recreates a missing
    -- GlobalObject and calls stateFromIsoObject(), preserving saved modData.
    system:loadIsoObject(entity)
    return system:getLuaObjectOnSquare(square)
end

-- Resource items inside an entity do not belong to a normal ItemContainer.
-- B42.20 therefore sends an item ID for remove-slot actions instead of trying
-- to serialize the InventoryItem itself. These helpers keep that behavior while
-- falling back to the single stored item on older supported B42 Resources.
function HoldBeehiveCompat.getResourceItemByTarget(resource, targetItem)
    if not resource then return nil end

    if type(targetItem) == "number" then
        local ok, item = pcall(function()
            return resource:getItemById(targetItem)
        end)
        if ok and item then return item end
    elseif targetItem then
        return targetItem
    end

    return resource:peekItem()
end

function HoldBeehiveCompat.removeResourceItemByTarget(resource, targetItem)
    if not resource then return nil end

    local removedItem = nil

    if type(targetItem) == "number" then
        local ok, item = pcall(function()
            return resource:removeItemById(targetItem)
        end)
        if ok then removedItem = item end
    elseif targetItem then
        local ok, item = pcall(function()
            return resource:removeItem(targetItem)
        end)
        if ok then removedItem = item end
    end

    if not removedItem then
        removedItem = resource:pollItem()
    end

    -- B42.20 vanilla explicitly syncs the Resource after a slot removal.
    -- Older Resources also expose sync(), so keep the client state authoritative.
    if removedItem then
        resource:sync()
    end

    return removedItem
end


-- Resolve only the requested frame, even on older B42 Resources that have
-- no getItemById/removeItemById methods. All SHB frame slots hold one item.
function HoldBeehiveCompat.getExactResourceItem(resource, targetID)
    if not resource or type(targetID) ~= "number" then return nil end

    local ok, item = pcall(function() return resource:getItemById(targetID) end)
    if ok and item then return item end

    local candidate = resource:peekItem()
    if candidate and candidate:getID() == targetID then return candidate end
    return nil
end

function HoldBeehiveCompat.removeExactResourceItem(resource, targetID)
    local current = HoldBeehiveCompat.getExactResourceItem(resource, targetID)
    if not current then return nil end

    -- Newer vanilla exposes an ID-native API; older builds remove by reference.
    local ok, removed = pcall(function()
        return resource:removeItemById(targetID)
    end)
    if not ok then
        removed = resource:removeItem(current)
    end
    return removed
end

-- Replace a ResourceItem without discarding the original when insertion fails.
-- Invoked by server-authoritative production/extraction only; it does not make
-- removal and insertion an atomic network transaction.
function HoldBeehiveCompat.replaceResourceFrame(resource, oldItem, newItem, square)
    if not resource or not oldItem or not newItem or isClient() then return false end

    local current = HoldBeehiveCompat.getExactResourceItem(resource, oldItem:getID())
    if not current then return false end

    local okRemove, removed = pcall(function() return resource:removeItem(current) end)
    if not okRemove or not removed then
        print("[SHB] Frame replacement: failed to remove original item safely")
        return false
    end

    local okInsert, rejected = pcall(function() return resource:offerItem(newItem) end)
    if okInsert and rejected == nil then
        return true
    end

    -- Restore the exact old frame. Never fall back to pollItem() here: a second
    -- player might have changed the slot while the first action was queued.
    local okRestore, restoreRejected = pcall(function()
        return resource:offerItem(removed)
    end)
    if okRestore and restoreRejected == nil then
        print("[SHB] Frame replacement rejected; original frame restored")
        return false
    end

    -- Extremely defensive last resort: leave the original on the ground rather
    -- than silently destroying it if even the rollback cannot reoccupy the slot.
    if square then
        local okDrop, result = pcall(function()
            return square:AddWorldInventoryItem(removed, 0.5, 0.5, 0)
        end)
        if okDrop and result then
            print("[SHB] Frame rollback failed; original dropped on ground")
            return false
        end
    end
    print("[SHB] ERROR: Frame rollback and ground drop both failed; investigate Resource state")
    return false
end
