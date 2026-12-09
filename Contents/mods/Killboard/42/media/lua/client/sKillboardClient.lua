--************************************************************
--**       Based on code by: ALEKSANDR OPEKUNOV | ZUU       **
--************************************************************
--**                       ArisThorn                        **
--**                Server: ♥ Before Death ♥                **
--************************************************************

if isServer() then 
	return
end

require ("ISUI/ISKillboardUI")

local AsKillboard = getAsKillboardInstance()
local getVar = AsKillboard.getSandboxVar
local LOG = AsKillboard.log

---------- NEW DRAGGABLE BUTTON (ISUIElement) -----------
local textureOff = getTexture("media/textures/Icon_Rank_off.png")
local textureOn = getTexture("media/textures/Icon_Rank_on.png")
local FILE = "Killboard_Settings.ini"
local bSIZE = 46
local DEFAULT_X = 11
local DEFAULT_Y = 740

-------------------------- TABLE ------------------------
local tHEIGHT = 346
local tY = getCore():getScreenHeight() * 0.355

----------------------- ModOptions ----------------------
local OPTIONS = PZAPI.ModOptions:create("Killboard42", "Killboard")
OPTIONS:addKeyBind("ToggleWindow", getText("UI_Killboard_ToggleWindow"), Keyboard.KEY_PERIOD)
local cachedToggleKey = Keyboard.KEY_PERIOD

local timeFormatOpt = OPTIONS:addComboBox("TimeFormat", getText("UI_Killboard_TimeFormat"))
timeFormatOpt:addItem(getText("UI_Killboard_TimeFormat_Cmpt"), true)
timeFormatOpt:addItem(getText("UI_Killboard_TimeFormat_Cmpt2"))
timeFormatOpt:addItem(getText("UI_Killboard_TimeFormat_Days"))


Events.OnGameStart.Add(function()
	local toggleOpt = OPTIONS:getOption("ToggleWindow")
	if toggleOpt and toggleOpt.key then
		cachedToggleKey = toggleOpt.key
	end
	AsKillboard.cachedTimeFormat = timeFormatOpt:getValue() or 1
end)

OPTIONS.apply = function(self)
	local toggleOpt = self.dict["ToggleWindow"]
	if toggleOpt and toggleOpt.element then
		cachedToggleKey = toggleOpt.element.keyCode
	end
	
	local tmfOpt = self.dict["TimeFormat"]
	if tmfOpt and tmfOpt.element then
		 local newTmf = tmfOpt.element.selected or 1
		 if newTmf ~= AsKillboard.cachedTimeFormat then
			AsKillboard.cachedTimeFormat = newTmf
			local ui = ISAsKillboardUI.instance
			if ui then ui:updateList() end
		end
	end
end

---------------------------------------------------------
KillboardButton = ISUIElement:derive("KillboardButton")

function KillboardButton:new(x, y, size)
	local o = ISUIElement:new(x, y, size, size)
	setmetatable(o, self)
	self.__index = self
	o.size = size
	o.isLocked = false
	o.dragging = false
	o.dragOffsetX = 0
	o.dragOffsetY = 0
	o.mousePressX = 0
	o.mousePressY = 0
	o.currentTex = textureOff
	return o
end

function KillboardButton:initialise()
	ISUIElement.initialise(self)
	local panel = getPlayerData(0) and getPlayerData(0).equipped
	if not panel then return end
	
	local function hookMouseDown(element)
		if not element then return end
		local origMouseDown = element.onMouseDown
		element.onMouseDown = function(target, x, y)
			local result = origMouseDown and origMouseDown(target, x, y)
			if self:getIsVisible() then
				if self:getAbsoluteX() < panel:getAbsoluteX() + panel:getWidth() and
					self:getAbsoluteY() < panel:getAbsoluteY() + panel:getHeight() then
					self:bringToTop()
				end
			end
			return result
		end
	end
	
	hookMouseDown(panel)
	if panel.children then
		for _, child in pairs(panel.children) do
			hookMouseDown(child)
		end
	end
end


function KillboardButton:onMouseDown(x, y)
	self.mousePressX = getMouseX()
	self.mousePressY = getMouseY()
	if not self.isLocked then
		self.dragging = true
		self.dragOffsetX = getMouseX() - self:getX()
		self.dragOffsetY = getMouseY() - self:getY()
		self:setCapture(true)
	end
	return true
end

function KillboardButton:onMouseMove(dx, dy)
	if not self.dragging or self.isLocked then return end
	self:setX(getMouseX() - self.dragOffsetX)
	self:setY(getMouseY() - self.dragOffsetY)
end

function KillboardButton:onMouseUp(x, y)
	self:setCapture(false)
	self.dragging = false
	local dist = math.abs(getMouseX() - (self.mousePressX or 0)) +
				 math.abs(getMouseY() - (self.mousePressY or 0))
	if dist < 5 then
		self:onLeftClick()
	end
	return true
end

function KillboardButton:onMouseUpOutside(x, y)
	self:setCapture(false)
	self.dragging = false
end

function KillboardButton:setActiveState(isActive)
	self.currentTex = isActive and textureOn or textureOff
end

function KillboardButton:prerender()
	if self.currentTex then
		self:drawTextureScaled(self.currentTex, 0, 0, self.width, self.height, 1, 1, 1, 1)
	end
end

function KillboardButton:onRightMouseUp(x, y)
	local context = ISContextMenu.get(0, getMouseX(), getMouseY())
	local player = getPlayer()
	local isDebugOrAdmin = getCore():getDebug() or (player and player:getAccessLevel() == "admin")
	
	local lockLabel = self.isLocked and getText("IGUI_AsKillboard_Unlock") or getText("IGUI_AsKillboard_Lock")
	context:addOption(lockLabel, self, function() self.isLocked = not self.isLocked end)
	
	context:addOption(getText("IGUI_AsKillboard_ResetButton"), self, function()
		self:setX(DEFAULT_X)
		self:setY(DEFAULT_Y)
		self.isLocked = false
	end)
	
	context:addOption(getText("IGUI_AsKillboard_ResetTable"), self, function()
		local ui = ISAsKillboardUI.instance
		if ui then
			ui:resetSize()
			ui:syncUIWithMode()
			ui:setX(getCore():getScreenWidth() - ui.width)
			ui:setY(tY)
		end
	end)
	
	if isDebugOrAdmin then
		context:addOption(getText("IGUI_AsKillboard_Clear"), self, function()
			local modal = ISModalDialog:new(0, 0, 350, 150, getText("IGUI_AsKillboard_ClearConfirm"), true, nil, function(_, btn)
				if btn.internal == "YES" then
					sendClientCommand("AsKillboardModule", "clearKillboard", {})
				end
			end)
			modal:initialise()
			modal:addToUIManager()
		end)
	end
	return true
end

local function toggleWindow()
	local win = ISAsKillboardUI.instance
	if not win then
		LOG("CL", "toggleWindow | no UI instance!")
		return
	end

	if win:getIsVisible() then
		getSoundManager():playUISound("UISelectListItem")
		win:setVisible(false)
		win:removeFromUIManager()
		LOG("CL", "window CLOSED")
	else
		getSoundManager():playUISound("UIActivateButton")
		win:addToUIManager()
		win:setVisible(true)
		LOG("CL", string.format("window OPENED | dirty=%s hasData=%s",
			tostring(AsKillboard.rankDataDirty), tostring(AsKillboard.rankData ~= nil)))
	end
end

function KillboardButton:onLeftClick()
	toggleWindow()
end

Events.OnKeyPressed.Add(function(key)
	if key == cachedToggleKey then toggleWindow() end
end)

---------------------- SAVE / LOAD ----------------------
local function saveKillboardSettings()
	if getCore():getGameMode() == "Tutorial" then return end
	if not (AsKillboard.ISUI_Button or ISAsKillboardUI.instance) then return end
	
	local writer = getFileWriter(FILE, true, false)
	if not writer then return end
	
	if AsKillboard.ISUI_Button and type(AsKillboard.ISUI_Button) == "table" then
		writer:write("windowKey:KillboardButton\r\n")
		writer:write("x=" .. tostring(math.floor(AsKillboard.ISUI_Button.x)) .. "\r\n")
		writer:write("y=" .. tostring(math.floor(AsKillboard.ISUI_Button.y)) .. "\r\n")
		writer:write("locked=" .. tostring(AsKillboard.ISUI_Button.isLocked) .. "\r\n")
	end
	
	if ISAsKillboardUI.instance and type(ISAsKillboardUI.instance) == "table" then
		local ui = ISAsKillboardUI.instance
		writer:write("windowKey:KillboardTable\r\n")
		writer:write("x=" .. tostring(math.floor(ui.x)) .. "\r\n")
		writer:write("y=" .. tostring(math.floor(ui.y)) .. "\r\n")
		writer:write("width=" .. tostring(math.floor(ui.width)) .. "\r\n")
		writer:write("height=" .. tostring(math.floor(ui.height)) .. "\r\n")
		writer:write("filter=" .. tostring(ui.filterMode or "PVE") .. "\r\n")
	end
	
	writer:close()
end
Events.OnPostSave.Add(saveKillboardSettings)

function KillboardButton:loadSettings()
	local reader = getFileReader(FILE, false)
	if not reader then return end
	
	local currentKey = nil
	while true do
		local line = reader:readLine()
		if line == nil then break end
		line = string.trim(line)
		
		if luautils.stringStarts(line, "windowKey") then
			currentKey = string.split(line, ":")[2]
		elseif currentKey == "KillboardButton" then
			local v = string.split(line, "=")
			if #v == 2 then
				if v[1] == "x" then self:setX(tonumber(v[2]) or DEFAULT_X) end
				if v[1] == "y" then self:setY(tonumber(v[2]) or DEFAULT_Y) end
				if v[1] == "locked" then self.isLocked = (v[2] == "true") end
			end
		end
	end
	reader:close()
end
---------------------------------------------------------

function ISAsKillboardUI.initUIWindow(isVisible)
	if ISAsKillboardUI.instance then
		saveKillboardSettings()
		ISAsKillboardUI.instance:removeFromUIManager()
		ISAsKillboardUI.instance = nil
	end
	
	local player = getPlayer()
	if not player or not player:isLocalPlayer() then return end
	
	local ui = ISAsKillboardUI:new(tY, tHEIGHT, player)
	ui:initialise()
	ui:instantiate()
	ui:setVisible(isVisible or false)
	if isVisible then
		ui:addToUIManager()
	end
	
	ISAsKillboardUI.instance = ui
	
	return ui
end

local function initKillboardButton()
	ISAsKillboardUI.initUIWindow(false)
	
	if AsKillboard.ISUI_Button then
		AsKillboard.ISUI_Button:removeFromUIManager()
		AsKillboard.ISUI_Button = nil
	end
	
	AsKillboard.ISUI_Button = KillboardButton:new(DEFAULT_X, DEFAULT_Y, bSIZE)
	AsKillboard.ISUI_Button:initialise()
	AsKillboard.ISUI_Button:loadSettings()
	AsKillboard.ISUI_Button:addToUIManager()
end


-------- syncStatOnFirstUpdate --------
Events.OnCreatePlayer.Add(function()
	initKillboardButton()
	
	local started = false
	local endTime = 0
	
	local function syncStatOnFirstUpdate()
		if not started then
			started = true
			endTime = getTimestamp() + 5
			return
		end
		if getTimestamp() < endTime then return end
		Events.OnPlayerUpdate.Remove(syncStatOnFirstUpdate)
		LOG("CL", "sending requestCurrentTable to server")
		sendClientCommand("AsKillboardModule", "requestCurrentTable", {})
	end
	
	Events.OnPlayerUpdate.Add(syncStatOnFirstUpdate)
end)


------------------- OnServerCommand -------------------
local function onServerCommandKb(module, command, args)
	if module ~= "AsKillboardModule" then return end
	
	if command == "updateRankTable" then
		AsKillboard.rankData = args
		AsKillboard.rankDataDirty = true
		local ui = ISAsKillboardUI.instance
		local cnt = AsKillboard.count
		LOG("CL", string.format("recv updateRankTable | PVE=%d PVP=%d TIME=%d DEATHS=%d KD=%d REC=%d FAC=%d | ui=%s visible=%s",
			cnt(args and args.topPVE), cnt(args and args.topPVP), cnt(args and args.topTIME),
			cnt(args and args.topDEATHS), cnt(args and args.topKD), cnt(args and args.topREC), cnt(args and args.topFAC),
			tostring(ui ~= nil), tostring(ui and ui:getIsVisible())))
		if ui then
			if ui.showPvP ~= getVar("ShowPVP") or ui.showTimeS ~= getVar("ShowTimeSurvived")
				or ui.showDeaths ~= getVar("ShowDeaths") or ui.showKD ~= getVar("ShowKD")
				or ui.showRec ~= getVar("ShowRecord") or ui.showFac ~= getVar("ShowFactions") then
				LOG("CL", "sandbox toggles changed -> rebuilding window")
				ISAsKillboardUI.initUIWindow(ui:getIsVisible())
			elseif ui:getIsVisible() then
				ui:updateList(AsKillboard.rankData)
				AsKillboard.rankDataDirty = false
			end
		end
		
	elseif command == "syncSurvivorKills" then
		if not args.killerName or not args.newTotalKills then return end
		for i = 0, getNumActivePlayers() - 1 do
			local player = getSpecificPlayer(i)
			if player and player:getUsername() == args.killerName then
				player:setSurvivorKills(args.newTotalKills)
				break
			end
		end
	end
end
Events.OnServerCommand.Add(onServerCommandKb)


------------ OnPlayerDeath ------------
local function onPlayerDeathKb(player)
	if not player or not player:isLocalPlayer() then return end
	saveKillboardSettings()
	if AsKillboard.ISUI_Button then
		AsKillboard.ISUI_Button:removeFromUIManager()
		AsKillboard.ISUI_Button = nil
	end
	
	local ui = ISAsKillboardUI.instance
	if ui then
		if ui:getIsVisible() then
			ui:removeFromUIManager()
		end
		ISAsKillboardUI.instance = nil
	end
end
Events.OnPlayerDeath.Add(onPlayerDeathKb)