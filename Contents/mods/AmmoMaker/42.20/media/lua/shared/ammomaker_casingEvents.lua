

function ammoMakerHandleCasingEvents(player, weapon, action)

    if player and player:isAlive() then

        if weapon and weapon:isRanged() then

            local ammoItemType = weapon:getAmmoType():getItemKey();

            --*****Temporary fix for GoM 2026-08-28
            if ammoItemType:find("MarzGuns") and getActivatedMods():contains("GunsOfMarz") then
                ammoItemType = ammoItemType:gsub("MarzGuns", "SWMG");
            end
            --*****End temporary code

            if ammoMakerAmmoTypes[ammoItemType] then

                local weaponReloadType = weapon:getWeaponReloadType();
                local args = { weapon = weapon, ammo = ammoItemType, };

                if weaponReloadType == WeaponReloadType.REVOLVER or weaponReloadType == WeaponReloadType.DOUBLE_BARREL_SHOTGUN_SAWN or weaponReloadType == WeaponReloadType.DOUBLE_BARREL_SHOTGUN then

                    if action == "firing" then

                        sendClientCommand(player, "ammomaker", "incrementSpendtRoundCount", args);

                    elseif action == "reloading" then

                        sendClientCommand(player, "ammomaker", "returnCasingsOnReloading", args);

                    elseif action == "racking" then

                        sendClientCommand(player, "ammomaker", "returnCasingsOnRacking", args);

                    end

                else

                    if action == "firing" then

                        sendClientCommand(player, "ammomaker", "returnCasingsOnAttack", args);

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