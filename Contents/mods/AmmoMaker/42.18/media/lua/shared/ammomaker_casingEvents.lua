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

function ammoMakerHandleCasingEvents(player, weapon, action)

    if player and player:isAlive() then

        if weapon and weapon:isRanged() then

            local ammoItemType = weapon:getAmmoType():getItemKey();

            if ammoMakerAmmoTypes[ammoItemType] then

                local weaponReloadType = weapon:getWeaponReloadType();

                if weaponReloadType == WeaponReloadType.REVOLVER or weaponReloadType == WeaponReloadType.DOUBLE_BARREL_SHOTGUN_SAWN or weaponReloadType == WeaponReloadType.DOUBLE_BARREL_SHOTGUN then

                    if action == "firing" then

                        sendClientCommand(player, "ammomaker", "incrementSpendtRoundCount", { weapon });

                    elseif action == "reloading" then

                        sendClientCommand(player, "ammomaker", "returnCasingsOnReloading", { weapon });

                    elseif action == "racking" then

                        sendClientCommand(player, "ammomaker", "returnCasingsOnRacking", { weapon });

                    end

                else

                    if action == "firing" then

                        sendClientCommand(player, "ammomaker", "returnCasingsOnAttack", { weapon });

                    end

                end

            end

        end

    end

end

local function onFiring(player, weapon)

	ammoMakerHandleCasingEvents(player, weapon, "firing");

end

Events.OnPlayerAttackFinished.Add(onFiring);