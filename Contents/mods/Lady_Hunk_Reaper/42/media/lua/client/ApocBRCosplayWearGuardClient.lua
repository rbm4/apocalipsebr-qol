require "ApocBRCosplayWearGuard"
require "ISUI/ISInventoryPaneContextMenu"

if ApocBRCosplayWearGuard.clientInstalled then return end
ApocBRCosplayWearGuard.clientInstalled = true

local guard = ApocBRCosplayWearGuard
local originalWearMenu = ISInventoryPaneContextMenu.doWearClothingMenu
function ISInventoryPaneContextMenu.doWearClothingMenu(player, clothing, ...)
    if guard.blocks(getSpecificPlayer(player), clothing) then return end
    return originalWearMenu(player, clothing, ...)
end

local function removeOriginals(character)
    if not character or not instanceof(character, "IsoPlayer") or not character:isLocalPlayer()
        or character:isNpc() then return end

    local wornItems = character:getWornItems()
    if not wornItems then return end
    for index = wornItems:size() - 1, 0, -1 do
        local item = wornItems:getItemByIndex(index)
        if guard.blocks(character, item) then
            character:removeWornItem(item, false)
        end
    end
end

Events.OnClothingUpdated.Add(removeOriginals)
Events.OnCreatePlayer.Add(function(_, character)
    removeOriginals(character)
end)
