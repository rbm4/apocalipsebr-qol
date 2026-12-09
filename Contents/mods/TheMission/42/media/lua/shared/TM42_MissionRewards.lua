-- TheMission - pools e definicoes de recompensas reutilizaveis.
-- O registro principal resolve estes pools quando precisa mostrar ou entregar premios.
TM42 = TM42 or {}

-- Central reward pools used by default and custom missions.
-- Mission files should reference these pools by id instead of duplicating
-- random reward lists in each mission.

TM42.RewardPools = TM42.RewardPools or {}

TM42.RewardPools.tool = {
    label = "Ferramenta aleatoria",
    items = {
        "Base.Hammer",
        "Base.Wrench",
        "Base.Screwdriver",
        "Base.Crowbar",
        "Base.Saw",
        "Base.HandAxe",
        "Base.PipeWrench"
    }
}

TM42.RewardPools.magazine = {
    label = "Revista aleatoria",
    items = {
        "Base.Magazine",
        "Base.Magazine_Art",
        "Base.Magazine_Business",
        "Base.Magazine_Car",
        "Base.Magazine_Fashion",
        "Base.Magazine_Gaming",
        "Base.Magazine_Health",
        "Base.Magazine_Hobby",
        "Base.Magazine_Outdoors",
        "Base.Magazine_Popular",
        "Base.XPBoostMagGreen",
        "Base.XPBoostMagBlue",
        "Base.XPBoostMagRed",
        "Base.XPBoostMagGold"
    }
}

TM42.RewardPools.book = {
    label = "Livro aleatorio",
    items = {
        "Base.Book",
        "Base.Book_History",
        "Base.Book_Science",
        "Base.Book_Fantasy",
        "Base.Book_Horror",
        "Base.Book_Travel",
        "Base.Book_Fiction",
        "Base.Book_Classic"
    }
}

TM42.RewardPools.boot = {
    label = "Bota aleatoria",
    items = {
        "Base.Shoes_WorkBoots",
        "Base.Shoes_HikingBoots",
        "Base.Shoes_BlackBoots",
        "Base.Shoes_ArmyBoots",
        "Base.Shoes_RidingBoots",
        "Base.Shoes_CowboyBoots"
    }
}

TM42.RewardPools.clothing = {
    label = "Roupa aleatoria",
    items = {
        "Base.Shirt_Denim",
        "Base.Shirt_Lumberjack",
        "Base.Hat_BaseballCap",
        "Base.Hat_Bandana",
        "Base.Vest_Hunting_Orange",
        "Base.Vest_Trucker"
    }
}

TM42.RewardPools.accessory = {
    label = "Acessorio aleatorio",
    items = {
        "Base.Necklace_DogTag",
        "Base.Necklace_Silver",
        "Base.Necklace_SilverCrucifix",
        "Base.Ring_Right_MiddleFinger_Gold",
        "Base.Bracelet_ChainRightSilver",
        "Base.Earring_LoopLrg_Silver"
    }
}

TM42.RewardPools.bag = {
    label = "Bolsa aleatoria",
    items = {
        "Base.Bag_Satchel",
        "Base.Bag_Satchel_Leather",
        "Base.Bag_DuffelBag",
        "Base.Bag_NormalHikingBag",
        "Base.Bag_ToolBag"
    }
}

TM42.RewardPools.gas_mask_protection = {
    label = "Protecao toxica aleatoria",
    items = {
        "Base.Hat_BuildersRespirator_nofilter",
        "Base.Hat_ImprovisedGasMask_nofilter",
        "Base.Hat_GasMask_nofilter",
        "Base.Hat_NBCmask_nofilter",
        "Base.Hat_DustMask",
        "Base.Hat_Bandana",
        "Base.Hat_Bandana_Green",
        "Base.Hat_BandanaTINT",
        "Base.Hat_BandanaTied",
        "Base.Hat_BandanaTied_Green",
        "Base.Hat_BandanaTiedTINT",
        "Base.Hat_BandanaMask",
        "Base.Hat_BandanaMask_Green",
        "Base.Hat_BandanaMaskTINT",
        "Base.Hat_RagBandana",
        "Base.Hat_RagBandanaTied",
        "Base.Hat_RagBandanaMask"
    }
}

TM42.RewardPools.gas_filter_replacement = {
    label = "Filtro de mascara aleatorio",
    items = {
        "Base.GasmaskFilter",
        "Base.GasmaskFilterCrafted",
        "Base.RespiratorFilters",
        "Base.RespiratorFiltersRecharged"
    }
}

TM42.RewardPools.xp_refill_clean = {
    label = "Refil XP aleatorio",
    items = {
        { type = "Base.XPRefillGreen", weight = 99 },
        { type = "Base.XPRefillBlue", weight = 1 }
    }
}

TM42.RewardPools.xp_refill_clean_plus = {
    label = "Refil XP aleatorio",
    items = {
        { type = "Base.XPRefillGreen", weight = 90 },
        { type = "Base.XPRefillBlue", weight = 9 },
        { type = "Base.XPRefillRed", weight = 1 }
    }
}

TM42.RewardPools.xp_refill_clean_plus_plus = {
    label = "Refil XP aleatorio",
    items = {
        { type = "Base.XPRefillGreen", weight = 75 },
        { type = "Base.XPRefillBlue", weight = 15 },
        { type = "Base.XPRefillRed", weight = 9 },
        { type = "Base.XPRefillGold", weight = 1 }
    }
}

TM42.RewardPools.xp_refill_clean_max = {
    label = "Refil XP aleatorio",
    items = {
        { type = "Base.XPRefillGreen", weight = 55 },
        { type = "Base.XPRefillBlue", weight = 25 },
        { type = "Base.XPRefillRed", weight = 15 },
        { type = "Base.XPRefillGold", weight = 5 }
    }
}
