--************************************************************
--**                       ArisThorn                        **
--**                Server: ♥ Before Death ♥                **
--************************************************************

local AsKillboard = {}

-- Per-character rotating record stored in modData (current character stats)
AsKillboard.DB  = { Z=1, P=2, TS=3, DEATH=4, TIME=5, FAC=6 }
-- Row broadcast to clients / used while sorting (carries the persistent stats too)
AsKillboard.ROW = { NAME=1, Z=2, P=3, TS=4, DEATH=5, TIME=6, DEATHS=7, REC=8, FAC=9 }
-- Aggregated faction row (LIST = array of member rows, see MROW)
AsKillboard.FROW = { TAG=1, Z=2, P=3, MEMBERS=4, R=5, G=6, B=7, LIST=8 }
-- A single faction member row
AsKillboard.MROW = { NAME=1, Z=2, P=3 }

local Sand_Defaults = {
	PlayersPerPage = 30,
	ExtraDatabaseSlots = 10,
	MinKillsPVE = 1,
	MinKillsPVP = 1,
	MinHoursSurvived = 0,
	MinDeaths = 1,
	PlayerTickRate = 1,
	ServerTickRate = 1,
	DeadDeleteInGmHours = 24,
	EnablePvPTracking = true,
	ShowPVP = true,
	ShowTimeSurvived = true,
	ShowDeaths = true,
	ShowKD = true,
	ShowRecord = true,
	ShowFactions = true
}

AsKillboard.getSandboxVar = function(name)
	local vars = SandboxVars.AsKillboardTable
	local val = vars and vars[name]

	if val == nil then
		return Sand_Defaults[name]
	end

	return val
end

AsKillboard.isSinglePlayer = function()
	return not isClient() and not isServer()
end

------------------------- DEBUG / LOG -------------------------
-- Set to false to silence all Killboard diagnostic logging.
AsKillboard.DEBUG = true

AsKillboard.log = function(tag, msg)
	if AsKillboard.DEBUG then
		print("[Killboard][" .. tostring(tag) .. "] " .. tostring(msg))
	end
end

-- counts entries in any table (array or hash map)
AsKillboard.count = function(t)
	local n = 0
	if t then
		for _ in pairs(t) do n = n + 1 end
	end
	return n
end

function getAsKillboardInstance()
	return AsKillboard
end
