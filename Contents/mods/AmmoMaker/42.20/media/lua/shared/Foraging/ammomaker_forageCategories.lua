--Ammo Maker by STIMP_TM, based on Project Zomboid forageCategories by eris

--[[

This mod can only be added to and extended with the express permission from the original creator.
If no permission is received you may not alter the mod, and it must be treated as a mod that is 'On Lockdown'.
It is prohibited to share any assets or code of this mod with AI tools of any kind.
You are not allowed to repack and publish this mod or variations of it under any circumstances, ever.

https://theindiestone.com/forums/topic/2530-mod-permissions/#comment-36478

Respect intellectual property of creators that have spent thousands of hours on development for the community free of charge.

Copyright © njb design llc. All rights reserved.

--]]

require 'Foraging/forageSystem'

local function ammoMakerAddForageCatDefs()

    local categories = {
    
        ["BirdProducts"] = {
            name                    = "BirdProducts",
            typeCategory            = "Materials",
            identifyCategoryPerk    = "PlantScavenging",
            identifyCategoryLevel   = 0,
            categoryHidden          = false,
            validFloors             = { "ANY" },
            zones                   = {
                BirchForest     = 30,
                DeepForest      = 30,
                FarmLand        = 60,
                ForagingNav     = 80,
                Forest          = 30,
			    OrganicForest	= 30,
			    PHForest        = 30,
			    PRForest        = 30,
                TownZone        = 80,
                TrailerPark     = 80,
                Vegitation      = 30,
            },
            chanceToMoveIcon        = 20.0,
            chanceToCreateIcon      = 10.0,
            focusChanceMin			= 25.0,
            focusChanceMax			= 40.0,
        },
        ["Casings"] = {
            name                    = "Casings",
            typeCategory            = "Materials",
            identifyCategoryPerk    = "PlantScavenging",
            identifyCategoryLevel   = 0,
            categoryHidden          = false,
            validFloors             = { "ANY" },
            zones                   = {
                BirchForest     = 5,
                DeepForest      = 5,
                FarmLand        = 7,
                ForagingNav     = 30,
                Forest          = 5,
			    OrganicForest	= 5,
			    PHForest        = 5,
			    PRForest        = 5,
                TownZone        = 30,
                TrailerPark     = 20,
                Vegitation      = 5,
            },
            chanceToMoveIcon        = 20.0,
            chanceToCreateIcon      = 10.0,
            focusChanceMin			= 25.0,
            focusChanceMax			= 40.0,
        },

    };

    if SandboxVars.ammomakerOptions.Primers == true then

        categories.Minerals = {
            name                    = "Minerals",
            typeCategory            = "Materials",
            identifyCategoryPerk    = "PlantScavenging",
            identifyCategoryLevel   = 0,
            categoryHidden          = false,
            validFloors             = { "ANY" },
            zones                   = {
                BirchForest     = 15,
                DeepForest      = 5,
                FarmLand        = 20,
                ForagingNav     = 10,
                Forest          = 15,
			    OrganicForest	= 15,
			    PHForest        = 15,
			    PRForest        = 15,
                TownZone        = 5,
                TrailerPark     = 5,
                Vegitation      = 15,
            },
            spriteAffinities        = forageSystem.spriteAffinities.stones,
            chanceToMoveIcon        = 20.0,
            chanceToCreateIcon      = 10.0,
            focusChanceMin			= 25.0,
            focusChanceMax			= 40.0,
        };

    end

    forageSystem.populateCatDefs(categories);

end

Events.preAddCatDefs.Add(ammoMakerAddForageCatDefs);