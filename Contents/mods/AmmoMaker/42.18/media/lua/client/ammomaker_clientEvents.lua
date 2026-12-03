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

local function onReloading(player, weapon)

	ammoMakerHandleCasingEvents(player, weapon, "reloading");

end

local function onRacking(player, weapon)

	ammoMakerHandleCasingEvents(player, weapon, "racking");

end

Events.OnPressReloadButton.Add(onReloading);
Events.OnPressRackButton.Add(onRacking);