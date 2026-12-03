--Ammo Maker by STIMP_TM

--[[

This mod can only be added to and extended with the express permission from the original creator.
If no permission is received you may not alter the mod, and it must be treated as a mod that is 'On Lockdown'.
It is prohibited to share any assets or code of this mod with AI tools of any kind.
You are not allowed to repack and publish this mod or variations of it under any circumstances, ever.

https://theindiestone.com/forums/topic/2530-mod-permissions/#comment-36478

Respect intellectual property of creators that have spent thousands of hours on development for the community free of charge.

Copyright © njb design llc. All rights reserved.

--]]

local function refreshInventoryContainers(inventoryPage, reason)

    local function addContainerButton()

        local character = getSpecificPlayer(inventoryPage.player);

        local characterInventoryItems = character:getInventory():getItems();

        for i = 0, characterInventoryItems:size()-1 do

            local item = characterInventoryItems:get(i);
            local ammomakerRegistries = require("ammomaker_Registries");

            if item:hasTag(ammomakerRegistries.tags.BRASSCATCHER) then

                inventoryPage:addContainerButton(item:getInventory(), item:getTex(), item:getName(), item:getName());

            end

        end
    
    end

    --do not add container buttons if other mods are active that are doing it
    if not getActivatedMods():contains('AccessibleContainers') then

        --add container buttons OnRefreshInventoryWindowContainers 'beforeFloor' if UI enhancing mods are active
        if reason == "beforeFloor" and inventoryPage.onCharacter and (getActivatedMods():contains('REORDER_CONTAINERS') or getActivatedMods():contains('CleanUI')) then

            addContainerButton();

        --add container buttons OnRefreshInventoryWindowContainers 'buttonsAdded' for pure vanilla UI
        elseif reason == "buttonsAdded" and inventoryPage.onCharacter then

            addContainerButton();

        end

    end

end

Events.OnRefreshInventoryWindowContainers.Add(refreshInventoryContainers);