--************************************************************
--**       Based on code by: ALEKSANDR OPEKUNOV | ZUU       **
--************************************************************
--**                       ArisThorn                        **
--**                Server: ♥ Before Death ♥                **
--************************************************************

if isClient() then
	return
end

local AsKillboard = getAsKillboardInstance()

local getVar = AsKillboard.getSandboxVar
local LOG = AsKillboard.log
local CNT = AsKillboard.count
local pairs = pairs
local table = table
local math = math

local toDelete = {}
local sortPlayers = {}
local topPVE  = {}
local topPVP  = {}
local topTIME = {}
local topDEATHS = {}
local topKD   = {}
local topREC  = {}
local topFAC  = {}
local keepSet = {}
local factionAgg = {}

local EMPTY_PAYLOAD = { topPVE = {}, topPVP = {}, topTIME = {}, topDEATHS = {}, topKD = {}, topREC = {}, topFAC = {} }

local DB  = AsKillboard.DB
local ROW = AsKillboard.ROW
local FROW = AsKillboard.FROW
local MROW = AsKillboard.MROW

local memberCompar = function(a, b)
	local a2, b2 = a[MROW.Z], b[MROW.Z]
	if a2 ~= b2 then return a2 > b2 end
	return (a[MROW.P] or 0) > (b[MROW.P] or 0)
end

local deadThreshPVE = 0
local deadThreshPVP = 0
local deadThreshTimeS = 0

local killboardDB      -- per-character rotating rows
local deathsDB         -- persistent: username -> death count
local recordDB         -- persistent: username -> best lifetime hours
local adminDB          -- persistent: username -> true (staff, hidden from all boards)

local function getkillboardDB()
	local modData = getGameTime():getModData()
	modData.AsKillboard = modData.AsKillboard or {}
	modData.AsKillboardDeaths = modData.AsKillboardDeaths or {}
	modData.AsKillboardRecord = modData.AsKillboardRecord or {}
	modData.AsKillboardAdmins = modData.AsKillboardAdmins or {}
	killboardDB = modData.AsKillboard
	deathsDB    = modData.AsKillboardDeaths
	recordDB    = modData.AsKillboardRecord
	adminDB     = modData.AsKillboardAdmins
	LOG("SV", string.format("modData ready | killboardDB=%d deaths=%d record=%d", CNT(killboardDB), CNT(deathsDB), CNT(recordDB)))
end
Events.OnInitGlobalModData.Add(getkillboardDB)

-- Staff (admin / moderator / overseer / gm) sao ocultados de TODOS os rankings.
local STAFF_LEVELS = { admin = true, moderator = true, overseer = true, gm = true }
local function isStaff(player)
	if AsKillboard.isSinglePlayer() then return false end
	if not player or not player.getAccessLevel then return false end
	local lvl = player:getAccessLevel()
	return lvl ~= nil and STAFF_LEVELS[string.lower(tostring(lvl))] == true
end


-- Reads the player's faction tag + tag color (or nil). Cheap, guarded.
local function readFaction(player)
	if not Faction or not Faction.getPlayerFaction then return nil end
	local ok, f = pcall(Faction.getPlayerFaction, player)
	if not ok or not f then return nil end
	local tag = f.getTag and f:getTag()
	if not tag or tag == "" then tag = f.getName and f:getName() end
	if not tag or tag == "" then return nil end
	local r, g, b = 0.8, 0.8, 0.8
	local col = f.getTagColor and f:getTagColor()
	if col then r, g, b = col:getR(), col:getG(), col:getB() end
	return { tag = tag, r = r, g = g, b = b }
end


-------------------- Comparators --------------------

local pvePvpCompar = function(a, b)
	local a2, b2 = a[ROW.Z], b[ROW.Z]
	if a2 ~= b2 then return a2 > b2 end
	return a[ROW.P] > b[ROW.P]
end

local pveTimeCompar = function(a, b)
	local a2, b2 = a[ROW.Z], b[ROW.Z]
	if a2 ~= b2 then return a2 > b2 end
	return a[ROW.TIME] > b[ROW.TIME]
end

local pvpCompar = function(a, b)
	local a3, b3 = a[ROW.P], b[ROW.P]
	if a3 ~= b3 then return a3 > b3 end
	return a[ROW.Z] > b[ROW.Z]
end

local timeCompar = function(a, b)
	local a2, b2 = a[ROW.TIME], b[ROW.TIME]
	if a2 ~= b2 then return a2 > b2 end
	return a[ROW.Z] > b[ROW.Z]
end

local deathsCompar = function(a, b)
	local a2, b2 = a[ROW.DEATHS], b[ROW.DEATHS]
	if a2 ~= b2 then return a2 > b2 end
	return a[ROW.TIME] > b[ROW.TIME]
end

local recCompar = function(a, b)
	local a2, b2 = a[ROW.REC], b[ROW.REC]
	if a2 ~= b2 then return a2 > b2 end
	return a[ROW.Z] > b[ROW.Z]
end

local function kdRatio(entry)
	return entry[ROW.Z] / math.max(1, entry[ROW.DEATHS] or 0)
end

local kdCompar = function(a, b)
	local ra, rb = kdRatio(a), kdRatio(b)
	if ra ~= rb then return ra > rb end
	return a[ROW.Z] > b[ROW.Z]
end

local factionCompar = function(a, b)
	local at = a[FROW.Z] + a[FROW.P]
	local bt = b[FROW.Z] + b[FROW.P]
	if at ~= bt then return at > bt end
	return a[FROW.Z] > b[FROW.Z]
end


-- Generic "take top N into outList + mark keepSet" helper for the rotating boards.
local function takeTop(comparator, outList, maxUI, dbLimit, predicate)
	table.sort(sortPlayers, comparator)
	for i = 1, math.min(#sortPlayers, dbLimit) do
		local entry = sortPlayers[i]
		keepSet[entry[ROW.NAME]] = true
		if i <= maxUI and predicate(entry) then
			outList[#outList + 1] = entry
		end
	end
end


local function buildFactions(maxUI)
	table.wipe(topFAC)
	for k in pairs(factionAgg) do factionAgg[k] = nil end

	for i = 1, #sortPlayers do
		local entry = sortPlayers[i]
		local fac = entry[ROW.FAC]
		if fac and fac.tag then
			local agg = factionAgg[fac.tag]
			if not agg then
				agg = { fac.tag, 0, 0, 0, fac.r or 0.8, fac.g or 0.8, fac.b or 0.8, {} }
				factionAgg[fac.tag] = agg
			end
			agg[FROW.Z] = agg[FROW.Z] + (entry[ROW.Z] or 0)
			agg[FROW.P] = agg[FROW.P] + (entry[ROW.P] or 0)
			agg[FROW.MEMBERS] = agg[FROW.MEMBERS] + 1
			local members = agg[FROW.LIST]
			members[#members + 1] = { entry[ROW.NAME], entry[ROW.Z] or 0, entry[ROW.P] or 0 }
		end
	end

	for _, agg in pairs(factionAgg) do
		if (agg[FROW.Z] + agg[FROW.P]) > 0 then
			topFAC[#topFAC + 1] = agg
		end
	end

	table.sort(topFAC, factionCompar)
	for i = #topFAC, maxUI + 1, -1 do
		topFAC[i] = nil
	end

	-- sort each surviving faction's members by kills and cap the list
	for i = 1, #topFAC do
		local members = topFAC[i][FROW.LIST]
		if members then
			table.sort(members, memberCompar)
			for j = #members, maxUI + 1, -1 do
				members[j] = nil
			end
		end
	end
end


-- Builds the persistent (deaths / record) boards by iterating their own maps,
-- so players pruned from the rotating DB still appear.
local function buildPersistentBoard(srcMap, rowIdx, threshold, comparator, outList, maxUI)
	table.wipe(outList)
	local tmp = {}
	for name, val in pairs(srcMap) do
		if val and val >= threshold and not adminDB[name] then
			local live = killboardDB[name]
			local fac = live and live[DB.FAC] or nil
			local row = {
				name,                                   -- NAME
				live and live[DB.Z] or 0,               -- Z
				live and live[DB.P] or 0,               -- P
				live and live[DB.TS] or 0,              -- TS
				live and live[DB.DEATH] or "alive",     -- DEATH
				live and live[DB.TIME] or 0,            -- TIME
				deathsDB[name] or 0,                    -- DEATHS
				recordDB[name] or 0,                    -- REC
				fac                                     -- FAC
			}
			tmp[#tmp + 1] = row
		end
	end
	table.sort(tmp, comparator)
	for i = 1, math.min(#tmp, maxUI) do
		outList[i] = tmp[i]
	end
end


local function prepareAndClearKillboard(killboardDB)
	local maxUI       = getVar("PlayersPerPage")
	local dbLimit     = getVar("ExtraDatabaseSlots") + maxUI
	local deadExpTime = getVar("DeadDeleteInGmHours")
	local showPvP     = getVar("ShowPVP")
	local showTimeS   = getVar("ShowTimeSurvived")
	local showDeaths  = getVar("ShowDeaths")
	local showKD      = getVar("ShowKD")
	local showRec     = getVar("ShowRecord")
	local showFac     = getVar("ShowFactions")
	local minPVE      = getVar("MinKillsPVE")
	local minPVP      = getVar("MinKillsPVP")
	local minTimeS    = getVar("MinHoursSurvived")
	local minDeaths   = getVar("MinDeaths")
	local nowGmHours  = GameTime.getInstance():getWorldAgeHours()

	table.wipe(toDelete)
	table.wipe(sortPlayers)
	table.wipe(topPVE)
	table.wipe(topPVP)
	table.wipe(topTIME)
	table.wipe(topKD)
	table.wipe(keepSet)

	for username, data in pairs(killboardDB) do
		if adminDB[username] then
			-- staff: oculto de TODOS os rankings; preserva o registro (nao remove/poda)
			keepSet[username] = true
		else
		-- compat --
		if data[DB.Z] == nil then data[DB.Z] = 0 end
		if data[DB.P] == nil then data[DB.P] = 0 end
		if data[DB.DEATH] == nil then data[DB.DEATH] = "alive" end
		if data[DB.TIME] == nil then data[DB.TIME] = 0 end
		------------
		local deathTime = data[DB.DEATH]
		if type(deathTime) == "number" and deadExpTime >= 0 and (nowGmHours - deathTime) > deadExpTime then
			toDelete[#toDelete + 1] = username
		else
			sortPlayers[#sortPlayers + 1] = {
				username,
				data[DB.Z] < minPVE and 0 or data[DB.Z],
				data[DB.P] < minPVP and 0 or data[DB.P],
				data[DB.TS] or 0,
				deathTime,
				data[DB.TIME] < minTimeS and 0 or data[DB.TIME],
				deathsDB[username] or 0,
				recordDB[username] or 0,
				data[DB.FAC]
			}
		end
		end
	end

	for i = #toDelete, 1, -1 do
		killboardDB[toDelete[i]] = nil
	end

	-- PVE
	local pveComparator = showPvP and pvePvpCompar or pveTimeCompar -- acceptable compromise
	table.sort(sortPlayers, pveComparator)
	deadThreshPVE = math.max(minPVE, sortPlayers[maxUI] and sortPlayers[maxUI][ROW.Z] or 0)
	for i = 1, math.min(#sortPlayers, dbLimit) do
		local entry = sortPlayers[i]
		keepSet[entry[ROW.NAME]] = true
		if i <= maxUI and (entry[ROW.Z] > 0 or (showPvP and entry[ROW.P] > 0) or (showTimeS and entry[ROW.TIME] > 0)) then
			topPVE[#topPVE + 1] = entry
		end
	end

	-- PVP
	if showPvP then
		table.sort(sortPlayers, pvpCompar)
		deadThreshPVP = math.max(minPVP, sortPlayers[maxUI] and sortPlayers[maxUI][ROW.P] or 0)
		for i = 1, math.min(#sortPlayers, dbLimit) do
			local entry = sortPlayers[i]
			keepSet[entry[ROW.NAME]] = true
			if i <= maxUI and (entry[ROW.Z] > 0 or entry[ROW.P] > 0) then
				topPVP[#topPVP + 1] = entry
			end
		end
	end

	-- TIME
	if showTimeS then
		table.sort(sortPlayers, timeCompar)
		deadThreshTimeS = math.max(minTimeS, sortPlayers[maxUI] and sortPlayers[maxUI][ROW.TIME] or 0)
		for i = 1, math.min(#sortPlayers, dbLimit) do
			local entry = sortPlayers[i]
			keepSet[entry[ROW.NAME]] = true
			if i <= maxUI and (entry[ROW.TIME] > 0 or entry[ROW.Z] > 0) then
				topTIME[#topTIME + 1] = entry
			end
		end
	end

	-- K/D (zombie kills per death) - built from the same rotating snapshot
	if showKD then
		takeTop(kdCompar, topKD, maxUI, dbLimit, function(e) return (e[ROW.Z] or 0) > 0 end)
	end

	-- FACTIONS (aggregate of every snapshotted member)
	if showFac then
		buildFactions(maxUI)
	end

	-- prune rotating DB to top + buffer of the kill/time boards
	for name in pairs(killboardDB) do
		if not keepSet[name] then
			killboardDB[name] = nil
		end
	end

	-- DEATHS / RECORD (persistent, independent of the rotating prune)
	if showDeaths then
		buildPersistentBoard(deathsDB, ROW.DEATHS, math.max(1, minDeaths), deathsCompar, topDEATHS, maxUI)
	else
		table.wipe(topDEATHS)
	end

	if showRec then
		-- the Record board lists the longest lifetimes ever, independent of the
		-- "Lifetime" entry threshold (MinHoursSurvived) — any positive record qualifies
		buildPersistentBoard(recordDB, ROW.REC, 0.01, recCompar, topREC, maxUI)
	else
		table.wipe(topREC)
	end

	LOG("SV", string.format("build | sortPlayers=%d -> PVE=%d PVP=%d TIME=%d DEATHS=%d KD=%d REC=%d FAC=%d",
		#sortPlayers, #topPVE, #topPVP, #topTIME, #topDEATHS, #topKD, #topREC, #topFAC))

	return {
		topPVE = topPVE,
		topPVP = showPvP and topPVP or {},
		topTIME = showTimeS and topTIME or {},
		topDEATHS = topDEATHS,
		topKD = showKD and topKD or {},
		topREC = topREC,
		topFAC = showFac and topFAC or {}
	}
end


local function buildAndBroadcastRankings()
	if not killboardDB then getkillboardDB() end

	local isEmpty = table.isempty(killboardDB) and table.isempty(deathsDB) and table.isempty(recordDB)
	local payload
	if isEmpty then
		payload = EMPTY_PAYLOAD
		LOG("SV", "broadcast | all databases empty -> sending EMPTY_PAYLOAD")
	else
		local ok, result = pcall(prepareAndClearKillboard, killboardDB)
		if not ok then
			LOG("SV", "!!! ERROR building rankings: " .. tostring(result))
			return
		end
		payload = result
	end

	local sp = AsKillboard.isSinglePlayer()
	LOG("SV", string.format("broadcast | SP=%s PVE=%d PVP=%d TIME=%d DEATHS=%d KD=%d REC=%d FAC=%d",
		tostring(sp), #(payload.topPVE or {}), #(payload.topPVP or {}), #(payload.topTIME or {}),
		#(payload.topDEATHS or {}), #(payload.topKD or {}), #(payload.topREC or {}), #(payload.topFAC or {})))

	if sp then
		triggerEvent("OnServerCommand", "AsKillboardModule", "updateRankTable", payload)
	else
		sendServerCommand("AsKillboardModule", "updateRankTable", payload)
	end
end
Events.OnServerStarted.Add(function()
	LOG("SV", "OnServerStarted -> building initial rankings")
	buildAndBroadcastRankings()
end)


local function updatePlayerStats(player, showPvP, showTimeS, minPVE, minPVP, minTimeS, ts, onDeath)
	local playerName = player and (onDeath or player:isAlive()) and player:getUsername()
	if playerName then
		local newZ = player:getZombieKills() or 0
		local newP = player:getSurvivorKills() or 0
		local newT = player:getHoursSurvived() or 0

		-- persistent longest-life record (tracked for everyone we observe)
		if newT > (recordDB[playerName] or 0) then
			recordDB[playerName] = newT
		end

		-- staff status (admins/mods sao ocultados de todos os rankings)
		if isStaff(player) then adminDB[playerName] = true else adminDB[playerName] = nil end

		local fac = readFaction(player)

		local isRanked = (newZ >= minPVE) or (showPvP and newP >= minPVP) or (showTimeS and newT >= minTimeS)
		local existsInDB = killboardDB[playerName] ~= nil

		LOG("SV", string.format("stat %s | Z=%d P=%d T=%.1f | ranked=%s inDB=%s onDeath=%s (minZ=%d minP=%d minT=%.0f)",
			playerName, newZ, newP, newT, tostring(isRanked), tostring(existsInDB), tostring(onDeath), minPVE, minPVP, minTimeS))

		if not isRanked and not existsInDB then return end

		local oldData = killboardDB[playerName]
		local wasInTop
		local isNowInTop

		if oldData and type(oldData[DB.DEATH]) == "number" then
			local oldZ = oldData[DB.Z]
			local oldP = oldData[DB.P]
			local oldT = oldData[DB.TIME]
			wasInTop = (oldZ and oldZ >= deadThreshPVE) or (showPvP and oldP and oldP >= deadThreshPVP) or (showTimeS and oldT and oldT >= deadThreshTimeS)
			isNowInTop = (newZ > deadThreshPVE) or (showPvP and newP > deadThreshPVP) or (showTimeS and newT > deadThreshTimeS)
		end

		if not wasInTop or isNowInTop then
			local deathTime = onDeath and GameTime.getInstance():getWorldAgeHours() or "alive"
			killboardDB[playerName] = { newZ, newP, ts, deathTime, newT, fac }
		elseif oldData and fac then
			-- keep faction fresh even when the frozen-dead snapshot is preserved
			oldData[DB.FAC] = fac
		end
	end
end


local function collectOnlinePlayersStats()
	local isSP = AsKillboard.isSinglePlayer()
	local onlineplayers = not isSP and getOnlinePlayers()
	local count = isSP and getNumActivePlayers() or (onlineplayers and onlineplayers:size() or 0)

	LOG("SV", string.format("collectOnlinePlayersStats | SP=%s players=%d", tostring(isSP), count))

	if count <= 0 then return end
	if not killboardDB then getkillboardDB() end

	local showPvP = getVar("ShowPVP")
	local showTimeS = getVar("ShowTimeSurvived")
	local minPVE = getVar("MinKillsPVE")
	local minPVP = getVar("MinKillsPVP")
	local minTimeS = getVar("MinHoursSurvived")
	local ts = getTimestamp()

	for i = 0, count - 1 do
		local player = isSP and getSpecificPlayer(i) or onlineplayers:get(i)
		updatePlayerStats(player, showPvP, showTimeS, minPVE, minPVP, minTimeS, ts, false)
	end

	LOG("SV", string.format("collect done | killboardDB now has %d entries", CNT(killboardDB)))
end


local function setupKbUpdateEvents()
	LOG("SV", string.format("setupKbUpdateEvents | SP=%s PlayerTickRate=%s ServerTickRate=%s",
		tostring(AsKillboard.isSinglePlayer()), tostring(getVar("PlayerTickRate")), tostring(getVar("ServerTickRate"))))

	if AsKillboard.isSinglePlayer() then
		buildAndBroadcastRankings()
	end

	local playersSyncFreq = getVar("PlayerTickRate")
	if playersSyncFreq == 1 then
		Events.EveryTenMinutes.Add(collectOnlinePlayersStats)
	else
		Events.EveryHours.Add(collectOnlinePlayersStats)
	end

	local serverRankUpdateFreq = getVar("ServerTickRate")
	if serverRankUpdateFreq == 1 then
		Events.EveryTenMinutes.Add(buildAndBroadcastRankings)
	elseif serverRankUpdateFreq == 2 then
		Events.EveryHours.Add(buildAndBroadcastRankings)
	else
		Events.EveryDays.Add(buildAndBroadcastRankings)
	end
end
Events.OnInitGlobalModData.Add(setupKbUpdateEvents)



local function onClientCommandKb(module, command, player, args)
	if module ~= "AsKillboardModule" then return end
	if not killboardDB then getkillboardDB() end

	if command == "requestCurrentTable" then
		local showPvP = getVar("ShowPVP")
		local showTimeS = getVar("ShowTimeSurvived")
		local minPVE = getVar("MinKillsPVE")
		local minPVP = getVar("MinKillsPVP")
		local minTimeS = getVar("MinHoursSurvived")
		local ts = getTimestamp()
		updatePlayerStats(player, showPvP, showTimeS, minPVE, minPVP, minTimeS, ts, false)

		-- rebuild immediately so the requesting client sees up-to-date data on open
		if not (table.isempty(killboardDB) and table.isempty(deathsDB) and table.isempty(recordDB)) then
			local ok, err = pcall(prepareAndClearKillboard, killboardDB)
			if not ok then LOG("SV", "!!! ERROR build on request: " .. tostring(err)) end
		end

		local payload = {
			topPVE = topPVE, topPVP = topPVP, topTIME = topTIME,
			topDEATHS = topDEATHS, topKD = topKD, topREC = topREC, topFAC = topFAC
		}
		LOG("SV", string.format("requestCurrentTable from %s | replying PVE=%d PVP=%d TIME=%d DEATHS=%d KD=%d REC=%d FAC=%d",
			tostring(player and player:getUsername()), #topPVE, #topPVP, #topTIME, #topDEATHS, #topKD, #topREC, #topFAC))
		if AsKillboard.isSinglePlayer() then
			triggerEvent("OnServerCommand", "AsKillboardModule", "updateRankTable", payload)
		else
			sendServerCommand(player, "AsKillboardModule", "updateRankTable", payload)
		end

	elseif command == "playerRemove" then
		if getCore():getDebug() or player:getAccessLevel() == "admin" then
			local targetName = args.targetName
			if targetName and (killboardDB[targetName] or deathsDB[targetName] or recordDB[targetName]) then
				killboardDB[targetName] = nil
				deathsDB[targetName] = nil
				recordDB[targetName] = nil
				print("[Killboard] Player " .. targetName .. " removed by Admin: " .. player:getUsername())
				buildAndBroadcastRankings()
			end
		else
			print("!!! [Killboard] Unauthorized remove attempt! Target: " .. tostring(args.targetName) .. " | By: " .. player:getUsername())
		end

	elseif command == "playerResetPVP" then
		local targetName = args.targetName
		if getCore():getDebug() or player:getAccessLevel() == "admin" then
			if targetName then
				local data = killboardDB[targetName]
				if data then
					data[DB.P] = 0
					data[DB.TS] = getTimestamp()
				end

				local isSP = AsKillboard.isSinglePlayer()
				local onlineplayers = not isSP and getOnlinePlayers()
				local count = isSP and getNumActivePlayers() or (onlineplayers and onlineplayers:size() or 0)

				local found = false
				for i = 0, count - 1 do
					local p = isSP and getSpecificPlayer(i) or onlineplayers:get(i)
					if p and p:getUsername() == targetName then
						p:setSurvivorKills(0)
						sendServerCommand(p, "AsKillboardModule", "syncSurvivorKills", { killerName = targetName, newTotalKills = 0 })
						found = true
						break
					end
				end

				local status = found and "Online - synced" or "Offline - DB only"
				print("[Killboard] PVP reset for: " .. targetName .. " | " .. status .. " | By Admin: " .. player:getUsername())

				buildAndBroadcastRankings()
			end
		else
			print("!!! [Killboard] Unauthorized PVP reset attempt by " .. player:getUsername())
		end

	elseif command == "clearKillboard" then
		if getCore():getDebug() or player:getAccessLevel() == "admin" then
			table.wipe(killboardDB)
			table.wipe(deathsDB)
			table.wipe(recordDB)
			print("[Killboard] Killboard cleared by Admin: " .. player:getUsername())
			buildAndBroadcastRankings()
		else
			print("!!! [Killboard] Unauthorized clear attempt by " .. player:getUsername())
		end
	end
end
Events.OnClientCommand.Add(onClientCommandKb)


local function onCharacterDeathKb(character)
	if not instanceof(character, "IsoPlayer") or instanceof(character, "IsoAnimal") then return end

	local playerName = character:getUsername()

	if not killboardDB then getkillboardDB() end

	-- persistent lifetime counters (kept regardless of the rotating board)
	if playerName then
		deathsDB[playerName] = (deathsDB[playerName] or 0) + 1
		local finalHours = character:getHoursSurvived() or 0
		if finalHours > (recordDB[playerName] or 0) then
			recordDB[playerName] = finalHours
		end
		LOG("SV", string.format("death %s | deaths=%d record=%.1f", playerName, deathsDB[playerName], recordDB[playerName] or 0))
	end

	if getVar("EnablePvPTracking") then
		local killer = character:getAttackedBy()
		if killer and instanceof(killer, "IsoPlayer") and not instanceof(killer, "IsoAnimal") then
			local killerName = killer:getUsername()
			if killerName and killerName ~= playerName then
				local newTotalKills = killer:getSurvivorKills() + 1
				killer:setSurvivorKills(newTotalKills)
				sendServerCommand(killer, "AsKillboardModule", "syncSurvivorKills", { killerName = killerName, newTotalKills = newTotalKills })
			end
		end
	end

	local deadExpTime = getVar("DeadDeleteInGmHours") or 24
	if deadExpTime ~= -1 and deadExpTime <= 0 then
		killboardDB[playerName] = nil
	else
		local showPvP = getVar("ShowPVP")
		local showTimeS = getVar("ShowTimeSurvived")
		local minPVE = getVar("MinKillsPVE")
		local minPVP = getVar("MinKillsPVP")
		local minTimeS = getVar("MinHoursSurvived")
		local ts = getTimestamp()
		updatePlayerStats(character, showPvP, showTimeS, minPVE, minPVP, minTimeS, ts, true)
	end
end
Events.OnCharacterDeath.Add(onCharacterDeathKb)
