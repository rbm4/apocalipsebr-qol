require "Definitions/FitnessExercises"

local fitnessXPMultiply = (SandboxVars and SandboxVars.FWOWorkingTreadmill and SandboxVars.FWOWorkingTreadmill.FitnessXPMultiply) or 1.0
local treadmillFitnessXPMod = 0.8 * fitnessXPMultiply
-- Vanilla FitnessExercise treats xpMod <= 0 as "use default 1.0", so keep the
-- value barely positive when disabled to make awarded Fitness XP effectively zero.
if treadmillFitnessXPMod <= 0 then treadmillFitnessXPMod = 0.000001 end

FitnessExercises.exercisesType.benchpress = {
		type = "benchpress",
		name=getText("IGUI_BenchPress"),
		tooltip=getText("IGUI_BenchPress_Tooltip"),
		stiffness="arms,chest",
		metabolics = Metabolics.FitnessHeavy,
		xpMod = 1.5,
	}

FitnessExercises.exercisesType.treadmill = {
		type = "treadmill",
		name=getText("IGUI_Treadmill"),
		tooltip=getText("IGUI_Treadmill_Tooltip"),
		stiffness="legs", 
		metabolics = Metabolics.Fitness,
		xpMod = treadmillFitnessXPMod,
	}
