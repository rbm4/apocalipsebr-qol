--Ammo Maker by STIMP_TM, based on Project Zomboid forageItemDefs by eris

--[[

This mod can only be added to and extended with the express permission from the original creator.
If no permission is received you may not alter the mod, and it must be treated as a mod that is 'On Lockdown'.
It is prohibited to share any assets or code of this mod with AI tools of any kind.
You are not allowed to repack and publish this mod or variations of it under any circumstances, ever.

https://theindiestone.com/forums/topic/2530-mod-permissions/#comment-36478

Respect intellectual property of creators that have spent thousands of hours on development for the community free of charge.

Copyright © njb design llc. All rights reserved.

--]]

require "Foraging/forageDefinitions"
require 'Foraging/forageSystem'

local function ammoMakerAddForageItemDefs()

	local items = {

		ammomaker_birdExcrement = {
			type = "ammomaker.ammomaker_BirdExcrement",
			snowChance = -50,
			minCount = SandboxVars.ammomakerOptions.BirdExSpawnMin,
			maxCount = SandboxVars.ammomakerOptions.BirdExSpawnMax,
			xp = 2,
			categories = { "BirdProducts" },
			zones = {
                BirchForest     = 5,
			    PHForest        = 5,
			    PRForest        = 5,
                DeepForest      = 5,
                FarmLand        = 5,
                ForagingNav     = 5,
                Forest          = 5,
			    OrganicForest	= 5,
                TownZone        = 5,
                TrailerPark     = 5,
                Vegitation      = 5,
			},
			itemSizeModifier = 0.6,
		},

		ammomaker_birdFeather = {
			type = "ammomaker.ammomaker_BirdFeather",
			snowChance = -50,
			minCount = SandboxVars.ammomakerOptions.BirdFeatherSpawnMin,
			maxCount = SandboxVars.ammomakerOptions.BirdFeatherSpawnMax,
			xp = 2,
			categories = { "BirdProducts" },
			zones = {
                BirchForest     = 1,
			    PHForest        = 1,
			    PRForest        = 1,
                DeepForest      = 1,
                FarmLand        = 1,
                ForagingNav     = 1,
                Forest          = 1,
			    OrganicForest	= 1,
                TownZone        = 1,
                TrailerPark     = 1,
                Vegitation      = 1,
			},
			itemSizeModifier = 0.6,
		},

	};

	if ammoMakerCasingsActive["ammomaker.ammomaker_CasingBottleneckS"] then

		items.ammomaker_casingBottleneckS = {
			type = "ammomaker.ammomaker_CasingBottleneckSOld",
			snowChance = -50,
			minCount = SandboxVars.ammomakerOptions.CasingsSpawnMin,
			maxCount = SandboxVars.ammomakerOptions.CasingsSpawnMax,
			xp = 5,
			categories = { "Casings" },
			zones = {
                BirchForest     = 1,
			    PHForest        = 1,
			    PRForest        = 1,
                DeepForest      = 1,
                FarmLand        = 3,
                ForagingNav     = 5,
                Forest          = 1,
			    OrganicForest	= 1,
                TownZone        = 5,
                TrailerPark     = 4,
                Vegitation      = 1,
			},
			itemSizeModifier = 0.3,
		};

	end

	if ammoMakerCasingsActive["ammomaker.ammomaker_CasingBottleneckM"] then

		items.ammomaker_casingBottleneckM = {
			type = "ammomaker.ammomaker_CasingBottleneckMOld",
			snowChance = -50,
			minCount = SandboxVars.ammomakerOptions.CasingsSpawnMin,
			maxCount = SandboxVars.ammomakerOptions.CasingsSpawnMax,
			xp = 5,
			categories = { "Casings" },
			zones = {
                BirchForest     = 1,
			    PHForest        = 1,
			    PRForest        = 1,
                DeepForest      = 1,
                FarmLand        = 3,
                ForagingNav     = 5,
                Forest          = 1,
			    OrganicForest	= 1,
                TownZone        = 5,
                TrailerPark     = 4,
                Vegitation      = 1,

			},
			itemSizeModifier = 0.3,
		};

	end

	if ammoMakerCasingsActive["ammomaker.ammomaker_CasingBottleneckL"] then

		items.ammomaker_casingBottleneckL = {
			type = "ammomaker.ammomaker_CasingBottleneckLOld",
			snowChance = -50,
			minCount = SandboxVars.ammomakerOptions.CasingsSpawnMin,
			maxCount = SandboxVars.ammomakerOptions.CasingsSpawnMax,
			xp = 5,
			categories = { "Casings" },
			zones = {
                BirchForest     = 1,
			    PHForest        = 1,
			    PRForest        = 1,
                DeepForest      = 1,
                FarmLand        = 2,
                ForagingNav     = 4,
                Forest          = 1,
			    OrganicForest	= 1,
                TownZone        = 4,
                TrailerPark     = 3,
                Vegitation      = 1,

			},
			itemSizeModifier = 0.3,
		};

	end

	if ammoMakerCasingsActive["ammomaker.ammomaker_CasingBottleneckMRim"] then

		items.ammomaker_casingBottleneckMRim = {
			type = "ammomaker.ammomaker_CasingBottleneckMRimOld",
			snowChance = -50,
			minCount = SandboxVars.ammomakerOptions.CasingsSpawnMin,
			maxCount = SandboxVars.ammomakerOptions.CasingsSpawnMax,
			xp = 5,
			categories = { "Casings" },
			zones = {
                BirchForest     = 1,
			    PHForest        = 1,
			    PRForest        = 1,
                DeepForest      = 1,
                FarmLand        = 3,
                ForagingNav     = 5,
                Forest          = 1,
			    OrganicForest	= 1,
                TownZone        = 5,
                TrailerPark     = 4,
                Vegitation      = 1,
			},
			itemSizeModifier = 0.3,
		};

	end

	if ammoMakerCasingsActive["ammomaker.ammomaker_CasingStraightS"] then

		items.ammomaker_casingStraightS = {
			type = "ammomaker.ammomaker_CasingStraightSOld",
			snowChance = -50,
			minCount = SandboxVars.ammomakerOptions.CasingsSpawnMin,
			maxCount = SandboxVars.ammomakerOptions.CasingsSpawnMax,
			xp = 5,
			categories = { "Casings" },
			zones = {
                BirchForest     = 1,
			    PHForest        = 1,
			    PRForest        = 1,
                DeepForest      = 1,
                FarmLand        = 3,
                ForagingNav     = 5,
                Forest          = 1,
			    OrganicForest	= 1,
                TownZone        = 5,
                TrailerPark     = 4,
                Vegitation      = 1,
			},
			itemSizeModifier = 0.3,
		};

	end

	if ammoMakerCasingsActive["ammomaker.ammomaker_CasingStraightM"] then

		items.ammomaker_casingStraightM = {
			type = "ammomaker.ammomaker_CasingStraightMOld",
			snowChance = -50,
			minCount = SandboxVars.ammomakerOptions.CasingsSpawnMin,
			maxCount = SandboxVars.ammomakerOptions.CasingsSpawnMax,
			xp = 5,
			categories = { "Casings" },
			zones = {
                BirchForest     = 1,
			    PHForest        = 1,
			    PRForest        = 1,
                DeepForest      = 1,
                FarmLand        = 3,
                ForagingNav     = 5,
                Forest          = 1,
			    OrganicForest	= 1,
                TownZone        = 5,
                TrailerPark     = 4,
                Vegitation      = 1,
			},
			itemSizeModifier = 0.3,
		};

	end

	if ammoMakerCasingsActive["ammomaker.ammomaker_CasingStraightL"] then

		items.ammomaker_casingStraightL = {
			type = "ammomaker.ammomaker_CasingStraightLOld",
			snowChance = -50,
			minCount = SandboxVars.ammomakerOptions.CasingsSpawnMin,
			maxCount = SandboxVars.ammomakerOptions.CasingsSpawnMax,
			xp = 5,
			categories = { "Casings" },
			zones = {
                BirchForest     = 1,
			    PHForest        = 1,
			    PRForest        = 1,
                DeepForest      = 1,
                FarmLand        = 3,
                ForagingNav     = 5,
                Forest          = 1,
			    OrganicForest	= 1,
                TownZone        = 5,
                TrailerPark     = 4,
                Vegitation      = 1,
			},
			itemSizeModifier = 0.3,
		};

	end

	if ammoMakerCasingsActive["ammomaker.ammomaker_CasingStraightSRim"] then

		items.ammomaker_casingStraightSRim = {
			type = "ammomaker.ammomaker_CasingStraightSRimOld",
			snowChance = -50,
			minCount = SandboxVars.ammomakerOptions.CasingsSpawnMin,
			maxCount = SandboxVars.ammomakerOptions.CasingsSpawnMax,
			xp = 5,
			categories = { "Casings" },
			zones = {
                BirchForest     = 1,
			    PHForest        = 1,
			    PRForest        = 1,
                DeepForest      = 1,
                FarmLand        = 3,
                ForagingNav     = 5,
                Forest          = 1,
			    OrganicForest	= 1,
                TownZone        = 5,
                TrailerPark     = 4,
                Vegitation      = 1,
			},
			itemSizeModifier = 0.3,
		};

	end

	if ammoMakerCasingsActive["ammomaker.ammomaker_CasingStraightMRim"] then

		items.ammomaker_casingStraightMRim = {
			type = "ammomaker.ammomaker_CasingStraightMRimOld",
			snowChance = -50,
			minCount = SandboxVars.ammomakerOptions.CasingsSpawnMin,
			maxCount = SandboxVars.ammomakerOptions.CasingsSpawnMax,
			xp = 5,
			categories = { "Casings" },
			zones = {
                BirchForest     = 1,
			    PHForest        = 1,
			    PRForest        = 1,
                DeepForest      = 1,
                FarmLand        = 3,
                ForagingNav     = 5,
                Forest          = 1,
			    OrganicForest	= 1,
                TownZone        = 5,
                TrailerPark     = 4,
                Vegitation      = 1,
			},
			itemSizeModifier = 0.3,
		};

	end

	if ammoMakerCasingsActive["ammomaker.ammomaker_CasingStraightLRim"] then

		items.ammomaker_casingStraightLRim = {
			type = "ammomaker.ammomaker_CasingStraightLRimOld",
			snowChance = -50,
			minCount = SandboxVars.ammomakerOptions.CasingsSpawnMin,
			maxCount = SandboxVars.ammomakerOptions.CasingsSpawnMax,
			xp = 5,
			categories = { "Casings" },
			zones = {
				BirchForest     = 1,
			    PHForest        = 1,
			    PRForest        = 1,
                DeepForest      = 1,
                FarmLand        = 4,
                ForagingNav     = 5,
                Forest          = 1,
			    OrganicForest	= 1,
                TownZone        = 5,
                TrailerPark     = 4,
                Vegitation      = 1,
			},
			itemSizeModifier = 0.3,
		};

	end

	if ammoMakerCasingsActive["ammomaker.ammomaker_HullShotgunS"] then

		items.ammomaker_hullFiredShotgunS = {
			type = "ammomaker.ammomaker_HullFiredShotgunS",
			snowChance = -50,
			minCount = SandboxVars.ammomakerOptions.CasingsSpawnMin,
			maxCount = SandboxVars.ammomakerOptions.CasingsSpawnMax,
			xp = 5,
			categories = { "Casings" },
			zones = {
				BirchForest     = 2,
			    PHForest        = 2,
			    PRForest        = 2,
                DeepForest      = 2,
                FarmLand        = 4,
                ForagingNav     = 4,
                Forest          = 2,
			    OrganicForest	= 2,
                TownZone        = 4,
                TrailerPark     = 5,
                Vegitation      = 2,
			},
			itemSizeModifier = 0.3,
		};

	end

	if ammoMakerCasingsActive["ammomaker.ammomaker_HullShotgunL"] then

		items.ammomaker_hullFiredShotgunL = {
			type = "ammomaker.ammomaker_HullFiredShotgunL",
			snowChance = -50,
			minCount = SandboxVars.ammomakerOptions.CasingsSpawnMin,
			maxCount = SandboxVars.ammomakerOptions.CasingsSpawnMax,
			xp = 5,
			categories = { "Casings" },
			zones = {
				BirchForest     = 2,
			    PHForest        = 2,
			    PRForest        = 2,
                DeepForest      = 2,
                FarmLand        = 4,
                ForagingNav     = 4,
                Forest          = 2,
			    OrganicForest	= 2,
                TownZone        = 4,
                TrailerPark     = 5,
                Vegitation      = 2,
			},
			itemSizeModifier = 0.3,
		};

	end

	if ammoMakerCasingsActive["ammomaker.ammomaker_CasingGrenade"] then

		items.ammomaker_casingGrenade = {
			type = "ammomaker.ammomaker_CasingGrenadeOld",
			snowChance = -50,
			minCount = SandboxVars.ammomakerOptions.CasingsSpawnMin,
			maxCount = SandboxVars.ammomakerOptions.CasingsSpawnMax,
			xp = 5,
			categories = { "Casings" },
			zones = {
				BirchForest     = 1,
			    PHForest        = 1,
			    PRForest        = 1,
                DeepForest      = 1,
                FarmLand        = 2,
                ForagingNav     = 3,
                Forest          = 1,
			    OrganicForest	= 1,
                TownZone        = 2,
                TrailerPark     = 2,
                Vegitation      = 1,
			},
			itemSizeModifier = 0.3,
		};

	end

	if ammoMakerCasingsActive["ammomaker.ammomaker_CasingRar"] then

		items.ammomaker_casingGrenade = {
			type = "ammomaker.ammomaker_CasingRarOld",
			snowChance = -50,
			minCount = SandboxVars.ammomakerOptions.CasingsSpawnMin,
			maxCount = SandboxVars.ammomakerOptions.CasingsSpawnMax,
			xp = 5,
			categories = { "Casings" },
			zones = {
				BirchForest     = 1,
			    PHForest        = 1,
			    PRForest        = 1,
                DeepForest      = 1,
                FarmLand        = 1,
                ForagingNav     = 1,
                Forest          = 1,
			    OrganicForest	= 1,
                TownZone        = 1,
                TrailerPark     = 1,
                Vegitation      = 1,
			},
			itemSizeModifier = 0.3,
		};

	end

	if SandboxVars.ammomakerOptions.Primers == true then

		items.ammomaker_Salt = {
			type = "ammomaker.ammomaker_Salt",
			snowChance = -50,
			minCount = 1,
			maxCount = 2,
			xp = 3,
			categories = { "Minerals" },
			zones = {
                BirchForest     = 1,
			    PHForest        = 1,
			    PRForest        = 1,
                DeepForest      = 1,
                FarmLand        = 2,
                ForagingNav     = 3,
                Forest          = 1,
			    OrganicForest	= 1,
                TownZone        = 2,
                TrailerPark     = 2,
                Vegitation      = 1,
			},
			itemSizeModifier = 0.3,
		};

		items.ammomaker_Stibnite = {
			type = "ammomaker.ammomaker_Stibnite",
			snowChance = -50,
			minCount = 1,
			maxCount = 1,
			xp = 3,
			categories = { "Minerals" },
			zones = {
                BirchForest     = 1,
			    PHForest        = 1,
			    PRForest        = 1,
                DeepForest      = 1,
                FarmLand        = 2,
                ForagingNav     = 1,
                Forest          = 1,
			    OrganicForest	= 1,
                TownZone        = 1,
                TrailerPark     = 1,
                Vegitation      = 1,
			},
			itemSizeModifier = 0.3,
		};

	end

	forageSystem.populateItemDefs(items);

end

Events.preAddItemDefs.Add(ammoMakerAddForageItemDefs);