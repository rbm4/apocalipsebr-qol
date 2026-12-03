local distributionTable = VehicleDistributions[1]

VehicleDistributions.VAN63GloveBox = {
    rolls = 1,
    items = {
        "Base.63Type2VanMagazine", 60,
        "Base.Pen", 4,
        "Base.Pencil", 4,
        "Base.Cigarettes", 5,
        "Base.Lighter", 5,
        "Base.Matches", 3,
        "Base.Tissue", 2,
    },
    junk = ClutterTables.GloveBoxJunk,
}

VehicleDistributions.GermanTrunk = {
    rolls = 3,
    items ={
    	"Base.DuctTape", 5,
        "Base.EmptyPetrolCan", 4,
        "Base.EmptySandbag", 3,
        "Base.Garbagebag", 3,
        "Base.Plasticbag", 3,
        "Base.PopBottleEmpty", 3,
        "Base.PopEmpty", 2,
        "Base.RubberBand", 3,
        "Base.Tarp", 3,
        "Base.Tissue", 3,
        "Base.ToiletPaper", 3,
        "Base.Tote", 3,
        "Base.Twine", 3,
    	"Base.dasBootFull", 3,
    	"Base.dasBootEmpty", 2,
        "Base.CannedCabbage", 2,
        "Base.BeerBottle", 1,
        "Base.BeerCan", 1,
        "Base.Baloney", 1,
        "Base.BaloneySlice", 1,
        "Base.DehydrateMeatStick", 1,
        "Base.Salami", 1,
        "Base.SalamiSlice", 1,
        "Base.Sausage", 1.5,
        "Base.Shirt_HawaiianTINT", 1,
        "Base.Suitcase", 1,
    }
}

VehicleDistributions.HippieTrunk = {
    rolls = 4,
    items ={
    	"Base.DuctTape", 5,
        "Base.EmptyPetrolCan", 4,
        "Base.EmptySandbag", 3,
        "Base.Garbagebag", 3,
        "Base.Plasticbag", 3,
        "Base.PopBottleEmpty", 3,
        "Base.PopEmpty", 2,
        "Base.RubberBand", 3,
        "Base.Tarp", 3,
        "Base.Tissue", 3,
        "Base.ToiletPaper", 3,
        "Base.Tote", 3,
        "Base.Twine", 3,
    	"Base.greenGoo", 4,
    }
}

VehicleDistributions.VAN63A = {

	GloveBox = VehicleDistributions.VAN63GloveBox;
	VAN63InnerTrunk = VehicleDistributions.SurvivalistTruckBed;
	VAN63WeldedRoofrack = VehicleDistributions.TrunkHeavy;
	VAN63ToolBoxLeft = VehicleDistributions.AmbulanceGloveBox;
	VAN63ToolBoxRight = VehicleDistributions.MetalWelderGloveBox;
	VAN63UnderMiddleLeftSeat = VehicleDistributions.RangerGloveBox;
	VAN63UnderMiddleRightSeat = VehicleDistributions.RangerGloveBox;
}

VehicleDistributions.VAN63M = {

	GloveBox = VehicleDistributions.VAN63GloveBox;
	VAN63Trunk = VehicleDistributions.PoliceTruckBed;
	VAN63Roofrack = VehicleDistributions.TrunkHeavy;
	VAN63UnderMiddleLeftSeat = VehicleDistributions.FireGloveBox;
	VAN63UnderMiddleRightSeat = VehicleDistributions.FireGloveBox;
}

VehicleDistributions.VAN63G = {

	GloveBox = VehicleDistributions.VAN63GloveBox;
	VAN63Trunk = VehicleDistributions.TrunkHeavy;
	VAN63Roofrack = VehicleDistributions.TrunkHeavy;
	VAN63UnderMiddleLeftSeat = VehicleDistributions.TransitGloveBox;
	VAN63UnderMiddleRightSeat = VehicleDistributions.GermanTrunk;
	VAN63UnderRearLeftSeat = VehicleDistributions.MassGenFacGloveBox;
	VAN63UnderRearRightSeat = VehicleDistributions.GermanTrunk;
}

VehicleDistributions.VAN63H = {

	GloveBox = VehicleDistributions.VAN63GloveBox;
	VAN63Trunk = VehicleDistributions.HippieTrunk;
	VAN63Roofrack = VehicleDistributions.TrunkHeavy;
	VAN63UnderMiddleLeftSeat = VehicleDistributions.MassGenFacGloveBox;
	VAN63UnderMiddleRightSeat = VehicleDistributions.MassGenFacGloveBox;
	VAN63UnderRearLeftSeat = VehicleDistributions.TransitGloveBox;
	VAN63UnderRearRightSeat = VehicleDistributions.MassGenFacGloveBox;
}

distributionTable["63Type2Van"] = { Normal = VehicleDistributions.VAN63G; }
distributionTable["63Type2VanMilitary"] = { Normal = VehicleDistributions.VAN63M; }
distributionTable["63Type2VanApocalypse"] = { Normal = VehicleDistributions.VAN63A; }
distributionTable["63Type2VanHippie"] = { Normal = VehicleDistributions.VAN63H; }