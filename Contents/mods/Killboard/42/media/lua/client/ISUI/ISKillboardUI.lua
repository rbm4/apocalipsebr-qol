--********************************************************************************
--**                 Based on code by: ALEKSANDR OPEKUNOV | ZUU                 **
--**                Based on ISMiniScoreboardUI by ROBERT JOHNSON               **
--********************************************************************************
--**                                 ArisThorn                                  **
--**                          Server: ♥ Before Death ♥                          **
--**                  Tabbed / responsive redesign — Killboard                  **
--********************************************************************************

require("ISKillboardUtils")

ISAsKillboardUI = ISPanel:derive("ISAsKillboardUI")

local AsKillboard = getAsKillboardInstance()

local getVar = AsKillboard.getSandboxVar
local tonumber = tonumber
local tostring = tostring
local string = string
local math = math
local getCore = getCore
local getTextManager = getTextManager
local drawText = ISPanel.drawText
local drawRect = ISPanel.drawRect
local drawRectBorder = ISPanel.drawRectBorder
local drawTextureScaledAspect2 = ISPanel.drawTextureScaledAspect2

local ROW = AsKillboard.ROW
local FROW = AsKillboard.FROW
local MROW = AsKillboard.MROW

local FONT = UIFont.NewSmall
local FONT_HGT = getTextManager():getFontHeight(FONT)

-- vertical bands
local TITLE_Y   = 7
local TAB_Y     = 28
local TAB_SIZE  = 26
local TAB_GAP   = 3
local HEADER_Y  = 60
local LIST_Y    = 78
local BOTTOM_H  = 18

-- horizontal metrics (within the list, relative to list left)
local PAD       = 8
local IDX_X     = 4
local RANK_X    = 20   -- icone (caveira/coroa) - afastado do # p/ nao encostar em 2 digitos
local NAME_X    = 38
local VALUE_PAD = 8       -- gap from right edge to value text
local SCROLLBAR_W = 17    -- reserved gutter for the list scrollbar
local FAC_MEMBERS_W = 72  -- reserved width for the faction "Members" column
local FAC_PVP_W     = 54  -- reserved width for the faction "PVP" column

local ROW_H     = 22
local MIN_H     = 170

local ALPHA_ACTIVE = 0.9
local ALPHA_INACTIVE = 0.6

local COLOR_WHITE = {r=1, g=1, b=1}
local COLOR_RED   = {r=1, g=0.55, b=0.55}
local COLOR_GOLD  = {r=0.96, g=0.81, b=0.37}
local COLOR_GREY  = {r=0.72, g=0.72, b=0.72}
local COLOR_DIM   = {r=0.6, g=0.6, b=0.6}

local CAT_ORDER = {"PVE", "PVP", "TIME", "DEATHS", "KD", "REC", "FACTION"}

-- maps a single-stat category to the payload list field it reads
local CAT_SRC = {
	PVE = "topPVE", PVP = "topPVP", TIME = "topTIME",
	DEATHS = "topDEATHS", KD = "topKD", REC = "topREC",
}

local DEFAULT_W = 330
local DEFAULT_H = 360

-------------------- helpers --------------------

local function fitText(font, text, maxW)
	if maxW <= 8 then return "" end
	local tm = getTextManager()
	if tm:MeasureStringX(font, text) <= maxW then return text end
	local n = #text
	while n > 1 do
		n = n - 1
		local s = string.sub(text, 1, n) .. ".."
		if tm:MeasureStringX(font, s) <= maxW then return s end
	end
	return ""
end

-- draws a small expand/collapse caret (► collapsed, ▼ expanded). p = the listbox.
local function drawCaret(p, x, y, expanded)
	local cr, cg, cb, a = 0.85, 0.78, 0.5, 0.9
	if expanded then
		local cy = y + 9
		for i = 0, 3 do
			local seg = 7 - i * 2
			if seg > 0 then drawRect(p, x + i, cy + i, seg, 1, a, cr, cg, cb) end
		end
	else
		local cy = y + 7
		for i = 0, 3 do
			local seg = 7 - i * 2
			if seg > 0 then drawRect(p, x + i, cy + i, 1, seg, a, cr, cg, cb) end
		end
	end
end

-------------------- Create --------------------

function ISAsKillboardUI:new(y, height, player)
	local w = DEFAULT_W
	local h = height or DEFAULT_H
	local o = ISPanel:new(0, 0, w, h)

	setmetatable(o, self)
	self.__index = self

	o.font = FONT
	o.player = player
	o.playerNum = player:getPlayerNum()
	o.showPvP    = getVar("ShowPVP")
	o.showTimeS  = getVar("ShowTimeSurvived")
	o.showDeaths = getVar("ShowDeaths")
	o.showKD     = getVar("ShowKD")
	o.showRec    = getVar("ShowRecord")
	o.showFac    = getVar("ShowFactions")

	o:buildCategories()

	o.activeCat = o.categories[1]
	o.filterMode = o.activeCat       -- kept for save/load compatibility
	o.currentSort = o.activeCat

	o.width  = w
	o.height = h
	o.x = getCore():getScreenWidth() - o.width
	o.y = y or (getCore():getScreenHeight() * 0.355)

	o:loadLayout()
	o:validateCategory()

	o.moveWithMouse = true
	o.resizing = false
	o.resizeMode = nil
	o.borderColor = {r=0.4, g=0.4, b=0.4, a=1}
	o.backgroundColor = {r=0, g=0, b=0, a=0.78}
	o.titleBarColor = {r=0.12, g=0.12, b=0.12, a=0.9}

	o.topPVE, o.topPVP, o.topTIME = nil, nil, nil
	o.topDEATHS, o.topKD, o.topREC, o.topFAC = nil, nil, nil, nil

	ISAsKillboardUI.instance = o
	return o
end

function ISAsKillboardUI:initialise()
	ISPanel.initialise(self)

	self.starTex1 = getTexture("media/textures/UI_Icon_Star_1.png")
	self.starTex2 = getTexture("media/textures/UI_Icon_Star_2.png")
	self.starTex3 = getTexture("media/textures/UI_Icon_Star_3.png")
	self.skulldead = getTexture("media/textures/SkullDead.png")
	self.icoUp = getTexture("media/textures/Icon_TrendUp.png")
	self.icoDown = getTexture("media/textures/Icon_TrendDown.png")

	self.catIcon = {
		PVE     = getTexture("media/textures/Icon_PVE.png"),
		PVP     = getTexture("media/textures/Icon_PVP.png"),
		TIME    = getTexture("media/textures/Icon_Lifetime.png"),
		DEATHS  = getTexture("media/textures/Icon_Deaths.png"),
		KD      = getTexture("media/textures/Icon_KD.png"),
		REC     = getTexture("media/textures/Icon_Record.png"),
		FACTION = getTexture("media/textures/Icon_Faction.png"),
	}

	self.catName = {
		PVE     = getText("IGUI_AsKillboard_PVEKills"),
		PVP     = getText("IGUI_AsKillboard_PVPKills"),
		TIME    = getText("IGUI_AsKillboard_TimeSurvived"),
		DEATHS  = getText("IGUI_AsKillboard_Deaths"),
		KD      = getText("IGUI_AsKillboard_KD"),
		REC     = getText("IGUI_AsKillboard_Record"),
		FACTION = getText("IGUI_AsKillboard_Faction"),
	}

	self.catColor = {
		PVE = COLOR_WHITE, PVP = COLOR_RED, TIME = COLOR_WHITE,
		DEATHS = COLOR_RED, KD = COLOR_GOLD, REC = COLOR_WHITE, FACTION = COLOR_WHITE,
	}

	self.txtName = getText("IGUI_AsKillboard_Name")
	self.txtFaction = getText("IGUI_AsKillboard_Faction")
	self.txtKills = getText("IGUI_AsKillboard_PVEKills")
	self.txtPVP = getText("IGUI_AsKillboard_PVPKills")
	self.txtMembers = getText("IGUI_AsKillboard_Members")
	self.txtEmpty = getText("IGUI_AsKillboard_Empty")
	self.txtLoading = getText("IGUI_AsKillboard_Loading")
	self.titleBaseText = getText("IGUI_AsKillboard_Rank_Title")

	self.itemDataPool = {}
	self.listItemPool = {}
	self.reusableItems = {}
	self.tabRects = {}
end

function ISAsKillboardUI:createChildren()
	ISPanel.createChildren(self)

	local list = ISScrollingListBox:new(PAD, LIST_Y, self.width - 2 * PAD, 100)
	list:initialise()
	list:instantiate()
	list.itemheight = ROW_H
	list.selected = -1
	list.joypadParent = self
	list.font = self.font
	list.doDrawItem = self.drawPlayers
	list.drawBorder = true
	list.onRightMouseUp = ISAsKillboardUI.onRightMousePlayerList
	list.icoUp = self.icoUp
	list.icoDown = self.icoDown
	self.playerList = list
	self:addChild(list)

	-- toggle selection off when clicking an already-selected row
	local originalOnMouseDown = list.onMouseDown
	list.onMouseDown = function(listbox, x, y)
		local count = #listbox.items
		if count == 0 then
			return originalOnMouseDown and originalOnMouseDown(listbox, x, y)
		end
		local row = listbox:rowAt(x, y)

		-- clicking a faction header expands / collapses its member list
		if row >= 1 and row <= count then
			local it = listbox.items[row]
			local d = it and it.item
			if d and d.isFaction and d.hasMembers then
				self.expandedFactions = self.expandedFactions or {}
				self.expandedFactions[d.user] = (not self.expandedFactions[d.user]) or nil
				getSoundManager():playUISound("UISelectListItem")
				self:updateList()
				return
			end
		end

		if row >= 1 and row <= count and listbox.selected == row then
			getSoundManager():playUISound("UISelectListItem")
			listbox.selected = -1
			self.lastSelectedUser = nil
			return
		end
		return originalOnMouseDown and originalOnMouseDown(listbox, x, y)
	end

	local closeBtn = ISButton:new(self.width - 22, 4, 18, 18, "X", self, ISAsKillboardUI.onClick)
	closeBtn.internal = "CLOSE"
	closeBtn:initialise()
	closeBtn:instantiate()
	closeBtn.backgroundColor = {r=0, g=0, b=0, a=0}
	closeBtn.backgroundColorMouseOver = {r=0.8, g=0.2, b=0.2, a=0.5}
	closeBtn.borderColor = {r=0.4, g=0.4, b=0.4, a=0}
	self.closeBtn = closeBtn
	self:addChild(closeBtn)

	self:layout()
	self:updateList()
end

-------------------- Categories / state --------------------

function ISAsKillboardUI:buildCategories()
	local enabled = {
		PVE = true,
		PVP = self.showPvP,
		TIME = self.showTimeS,
		DEATHS = self.showDeaths,
		KD = self.showKD,
		REC = self.showRec,
		FACTION = self.showFac,
	}
	self.categories = {}
	for _, k in ipairs(CAT_ORDER) do
		if enabled[k] then self.categories[#self.categories + 1] = k end
	end
end

function ISAsKillboardUI:hasCategory(key)
	for i = 1, #self.categories do
		if self.categories[i] == key then return true end
	end
	return false
end

function ISAsKillboardUI:validateCategory()
	if not self:hasCategory(self.activeCat) then
		self.activeCat = self.categories[1]
	end
	self.filterMode = self.activeCat
	self.currentSort = self.activeCat
end

function ISAsKillboardUI:setCategory(key)
	if key == self.activeCat or not self:hasCategory(key) then return end
	self.activeCat = key
	self.filterMode = key
	self.currentSort = key
	getSoundManager():playUISound("UISelectListItem")
	self:layoutColumns()
	self:updateList()
end

-- external callers (settings reset) use this name
function ISAsKillboardUI:syncUIWithMode()
	self:validateCategory()
	self:layout()
	self:updateList()
end

-------------------- Layout --------------------

function ISAsKillboardUI:minWidth()
	local tabs = #self.categories * (TAB_SIZE + TAB_GAP) + 2 * PAD + 28
	-- faction view needs room for name + Kills + PVP + Members columns
	local facMin = NAME_X + 60 + FAC_PVP_W + FAC_MEMBERS_W + 2 * PAD
	return math.max(270, tabs, facMin)
end

function ISAsKillboardUI:layout()
	if self.closeBtn then
		self.closeBtn:setX(self.width - 22)
		self.closeBtn:setY(4)
	end

	local list = self.playerList
	if list then
		list:setX(PAD)
		list:setY(LIST_Y)
		list:setWidth(self.width - 2 * PAD)
		list:setHeight(math.max(ROW_H, self.height - LIST_Y - BOTTOM_H))
		local vscroll = list.vscroll
		if vscroll then
			-- largura fixa: getWidth() pode retornar 0 durante o resize, o que jogava
			-- a barra pra fora do painel (setX = list.width - 0 = borda direita)
			vscroll:setWidth(SCROLLBAR_W)
			vscroll:setHeight(list.height)
			vscroll:setX(list.width - SCROLLBAR_W)
		end
	end

	-- tab hit rects (centered horizontally)
	self.tabRects = {}
	local n = #self.categories
	local totalW = n * TAB_SIZE + (n - 1) * TAB_GAP
	local startX = math.max(PAD, math.floor((self.width - totalW) / 2))
	for i, key in ipairs(self.categories) do
		self.tabRects[i] = {
			key = key,
			x = startX + (i - 1) * (TAB_SIZE + TAB_GAP),
			y = TAB_Y,
			w = TAB_SIZE,
			h = TAB_SIZE,
		}
	end

	self:layoutColumns()
end

function ISAsKillboardUI:layoutColumns()
	local lw = self.playerList and self.playerList.width or (self.width - 2 * PAD)
	-- reserva uma faixa fixa para a barra de rolagem, p/ os valores (abates / mortes /
	-- tempo) nao ficarem cortados embaixo dela quando a lista ganha scroll
	lw = lw - SCROLLBAR_W
	local cols = { listW = lw, nameX = NAME_X }

	if self.activeCat == "FACTION" then
		cols.membersR = lw - VALUE_PAD
		if self.showPvP then
			cols.pvpR = cols.membersR - FAC_MEMBERS_W
			cols.killsR = cols.pvpR - FAC_PVP_W
		else
			cols.pvpR = nil
			cols.killsR = cols.membersR - FAC_MEMBERS_W
		end
		cols.nameRight = cols.killsR
	else
		cols.valueR = lw - VALUE_PAD
		cols.nameRight = cols.valueR
	end

	self.kbCols = cols
	if self.playerList then self.playerList.kbCols = cols end
end

function ISAsKillboardUI:resetSize()
	self.width = DEFAULT_W
	self.height = DEFAULT_H
	self:setWidth(DEFAULT_W)
	self:setHeight(DEFAULT_H)
	self:layout()
	self:updateList()
end

-------------------- Settings load --------------------

function ISAsKillboardUI:loadLayout()
	local reader = getFileReader("Killboard_Settings.ini", false)
	if not reader then return end

	local currentKey = nil
	while true do
		local line = reader:readLine()
		if not line then break end
		line = string.trim(line)

		if luautils.stringStarts(line, "windowKey") then
			currentKey = string.split(line, ":")[2]
		elseif currentKey == "KillboardTable" then
			local v = string.split(line, "=")
			if #v == 2 then
				local val = string.trim(v[2])
				if v[1] == "x" then self:setX(tonumber(val) or self.x) end
				if v[1] == "y" then self:setY(tonumber(val) or self.y) end
				if v[1] == "width" then
					local nw = tonumber(val)
					if nw then self.width = nw; self:setWidth(nw) end
				end
				if v[1] == "height" then
					local nh = tonumber(val)
					if nh then self.height = nh; self:setHeight(nh) end
				end
				if v[1] == "filter" then
					self.activeCat = val
				end
			end
		end
	end
	reader:close()
end

-------------------- Data --------------------

-- returns text, color, alpha  (or nil to skip the row in this category)
function ISAsKillboardUI:valueForRow(row, timeFmt)
	local cat = self.activeCat
	if cat == "PVE" then
		local z = row[ROW.Z] or 0
		if z <= 0 then return nil end
		return tostring(z), COLOR_WHITE
	elseif cat == "PVP" then
		local p = row[ROW.P] or 0
		if p <= 0 then return nil end
		return tostring(p), COLOR_RED
	elseif cat == "TIME" then
		local t = row[ROW.TIME] or 0
		if t <= 0 then return nil end
		return AsKillboard.formatSurvivedTime(t, timeFmt), COLOR_WHITE
	elseif cat == "DEATHS" then
		local d = row[ROW.DEATHS] or 0
		if d <= 0 then return nil end
		return tostring(d), COLOR_RED
	elseif cat == "KD" then
		local z = row[ROW.Z] or 0
		if z <= 0 then return nil end
		local ratio = z / math.max(1, row[ROW.DEATHS] or 0)
		return string.format(ratio >= 10 and "%.1f" or "%.2f", ratio), COLOR_GOLD
	elseif cat == "REC" then
		local r = row[ROW.REC] or 0
		if r <= 0 then return nil end
		return AsKillboard.formatSurvivedTime(r, timeFmt), COLOR_WHITE
	end
	return nil
end

-- compares each entry's current rank with the previous payload to flag up/down movement
function ISAsKillboardUI:computeTrends(data)
	AsKillboard.prevRank = AsKillboard.prevRank or {}
	AsKillboard.trend = AsKillboard.trend or {}
	local prev = AsKillboard.prevRank
	local trendAll = AsKillboard.trend

	for cat, field in pairs(CAT_SRC) do
		local list = data[field]
		local newRank, trend = {}, {}
		local pcat = prev[cat]
		if list then
			for i = 1, #list do
				local name = list[i][ROW.NAME]
				if name then
					newRank[name] = i
					local old = pcat and pcat[name]
					if old then
						if i < old then trend[name] = "up"
						elseif i > old then trend[name] = "down" end
					end
				end
			end
		end
		prev[cat] = newRank
		trendAll[cat] = trend
	end

	-- factions are keyed by their tag
	local flist = data.topFAC
	local fnew, ftrend = {}, {}
	local pf = prev.FACTION
	if flist then
		for i = 1, #flist do
			local tag = flist[i][FROW.TAG]
			if tag then
				fnew[tag] = i
				local old = pf and pf[tag]
				if old then
					if i < old then ftrend[tag] = "up"
					elseif i > old then ftrend[tag] = "down" end
				end
			end
		end
	end
	prev.FACTION = fnew
	trendAll.FACTION = ftrend
end


function ISAsKillboardUI:updateList(data)
	if data then
		self.topPVE = data.topPVE or {}
		self.topPVP = data.topPVP or {}
		self.topTIME = data.topTIME or {}
		self.topDEATHS = data.topDEATHS or {}
		self.topKD = data.topKD or {}
		self.topREC = data.topREC or {}
		self.topFAC = data.topFAC or {}
		self:computeTrends(data)
	end

	local list = self.playerList
	if list.selected ~= -1 and list.items and list.items[list.selected] then
		self.lastSelectedUser = list.items[list.selected].item.user
	end
	list.selected = -1

	table.wipe(self.reusableItems)

	if self.activeCat == "FACTION" then
		self:buildFactionItems(self.topFAC)
	else
		self:buildPlayerItems()
	end

	list.items = self.reusableItems
	self:refreshTitle()
	-- reposiciona a barra de rolagem agora que a lista tem itens (ela so "ativa"
	-- com conteudo; sem isto a barra ficava fora do lugar ate o 1o resize)
	self:layout()

	local base = (self.activeCat == "FACTION") and self.topFAC or self[CAT_SRC[self.activeCat]]
	AsKillboard.log("CL", string.format("UI:updateList | cat=%s base=%d rows=%d gotData=%s",
		tostring(self.activeCat), AsKillboard.count(base), #self.reusableItems, tostring(data ~= nil)))
end

function ISAsKillboardUI:buildPlayerItems()
	local baseData = self[CAT_SRC[self.activeCat]]
	local maxDisplay = getVar("PlayersPerPage")
	local deadExpireTime = getVar("DeadDeleteInGmHours")
	local timeFmt = AsKillboard.cachedTimeFormat or 1
	local isDebugOrAdmin = getCore():getDebug() or (self.player and self.player:getAccessLevel() == "admin")
	local tsNow = isDebugOrAdmin and getTimestamp()
	local nowGameHours = isDebugOrAdmin and GameTime.getInstance():getWorldAgeHours()
	local font = self.font
	local tm = getTextManager()
	local trendMap = AsKillboard.trend and AsKillboard.trend[self.activeCat]

	if not baseData then
		self:addMessageItem(self.txtLoading)
		return
	end
	if #baseData == 0 then
		self:addMessageItem(self.txtEmpty)
		return
	end

	local count = 0
	for i = 1, #baseData do
		if count >= maxDisplay then break end
		local row = baseData[i]
		local valText, valColor = self:valueForRow(row, timeFmt)
		if valText then
			count = count + 1

			local d = self.itemDataPool[count] or {}
			self.itemDataPool[count] = d
			table.wipe(d)

			local listItem = self.listItemPool[count] or {}
			self.listItemPool[count] = listItem

			local isDead = (type(row[ROW.DEATH]) == "number")
			local deathMult = isDead and 0.8 or 1.0
			local mainAlpha = isDead and 0.7 or ALPHA_ACTIVE

			d.user = row[ROW.NAME] or "Unknown"
			d.indexStr = tostring(count)
			d.isDead = isDead
			d.mainAlpha = mainAlpha

			-- rank / dead icon
			if isDead then
				d.preIcon = self.skulldead
			elseif count == 1 then d.preIcon = self.starTex1
			elseif count == 2 then d.preIcon = self.starTex2
			elseif count == 3 then d.preIcon = self.starTex3
			else d.preIcon = nil end

			-- faction tag
			local fac = row[ROW.FAC]
			if fac and fac.tag then
				d.facTag = "[" .. fac.tag .. "]"
				d.facR, d.facG, d.facB = fac.r or 0.8, fac.g or 0.8, fac.b or 0.8
				d.facW = tm:MeasureStringX(font, d.facTag)
			else
				d.facTag = nil
				d.facW = 0
			end

			d.valueText = valText
			d.valueColor = valColor
			d.valueAlpha = ALPHA_ACTIVE * deathMult
			d.valueW = tm:MeasureStringX(font, valText)
			d.trend = trendMap and trendMap[d.user] or nil

			listItem.text = d.user
			listItem.item = d
			listItem.index = count

			if isDebugOrAdmin then
				local timeStr = AsKillboard.timeDiffInString(tsNow, row[ROW.TS] or 0)
				local deathVal = row[ROW.DEATH]
				local deleteStr = (type(deathVal) == "number") and AsKillboard.getDeathTimeoutString(deathVal, deadExpireTime, nowGameHours) or nil
				listItem.tooltip = (timeStr ~= "" and deleteStr and (timeStr .. "\n" .. deleteStr))
					or (timeStr ~= "" and timeStr) or deleteStr or nil
			else
				listItem.tooltip = nil
			end

			if self.lastSelectedUser and d.user == self.lastSelectedUser then
				self.playerList.selected = count
			end

			self.reusableItems[count] = listItem
		end
	end

	if count == 0 then
		self:addMessageItem(self.txtEmpty)
	end
end

function ISAsKillboardUI:buildFactionItems(baseData)
	if not baseData then self:addMessageItem(self.txtLoading); return end
	if #baseData == 0 then self:addMessageItem(self.txtEmpty); return end

	local maxDisplay = getVar("PlayersPerPage")
	local showPvP = self.showPvP
	local font = self.font
	local tm = getTextManager()
	local trendMap = AsKillboard.trend and AsKillboard.trend.FACTION
	self.expandedFactions = self.expandedFactions or {}

	local rank = 0    -- faction position (capped, drives star + numbering)
	local slot = 0    -- physical row index (faction headers + expanded members)

	for i = 1, #baseData do
		if rank >= maxDisplay then break end
		local f = baseData[i]
		rank = rank + 1
		slot = slot + 1

		local d = self.itemDataPool[slot] or {}
		self.itemDataPool[slot] = d
		table.wipe(d)

		local listItem = self.listItemPool[slot] or {}
		self.listItemPool[slot] = listItem

		local tag = f[FROW.TAG] or "?"
		local members = f[FROW.LIST]
		d.isFaction = true
		d.user = tag
		d.indexStr = tostring(rank)
		d.facTag = "[" .. tag .. "]"
		d.facR, d.facG, d.facB = f[FROW.R] or 0.8, f[FROW.G] or 0.8, f[FROW.B] or 0.8
		d.facW = tm:MeasureStringX(font, d.facTag)
		d.mainAlpha = ALPHA_ACTIVE
		d.hasMembers = members and #members > 0
		d.expanded = self.expandedFactions[tag] and true or false

		if rank == 1 then d.preIcon = self.starTex1
		elseif rank == 2 then d.preIcon = self.starTex2
		elseif rank == 3 then d.preIcon = self.starTex3
		else d.preIcon = nil end

		d.killsText = tostring(f[FROW.Z] or 0)
		d.killsW = tm:MeasureStringX(font, d.killsText)
		if showPvP then
			d.pvpText = tostring(f[FROW.P] or 0)
			d.pvpW = tm:MeasureStringX(font, d.pvpText)
		end
		d.membersText = tostring(f[FROW.MEMBERS] or 0)
		d.membersW = tm:MeasureStringX(font, d.membersText)
		d.trend = trendMap and trendMap[tag] or nil

		listItem.text = tag
		listItem.item = d
		listItem.index = slot
		listItem.tooltip = nil
		self.reusableItems[slot] = listItem

		-- expanded: insert this faction's members below it
		if d.expanded and members then
			for m = 1, #members do
				slot = slot + 1
				local md = self.itemDataPool[slot] or {}
				self.itemDataPool[slot] = md
				table.wipe(md)

				local mli = self.listItemPool[slot] or {}
				self.listItemPool[slot] = mli

				local mem = members[m]
				md.isMember = true
				md.user = mem[MROW.NAME] or "?"
				md.memberIndex = tostring(m)
				md.mainAlpha = 0.85
				md.killsText = tostring(mem[MROW.Z] or 0)
				md.killsW = tm:MeasureStringX(font, md.killsText)
				if showPvP then
					md.pvpText = tostring(mem[MROW.P] or 0)
					md.pvpW = tm:MeasureStringX(font, md.pvpText)
				end

				mli.text = md.user
				mli.item = md
				mli.index = slot
				mli.tooltip = nil
				self.reusableItems[slot] = mli
			end
		end
	end

	if slot == 0 then self:addMessageItem(self.txtEmpty) end
end

function ISAsKillboardUI:addMessageItem(msg)
	local d = self.itemDataPool[1] or {}
	self.itemDataPool[1] = d
	table.wipe(d)
	d.user = msg
	d.mainAlpha = ALPHA_ACTIVE
	d.isMessage = true

	local listItem = self.listItemPool[1] or {}
	self.listItemPool[1] = listItem
	listItem.text = msg
	listItem.item = d
	listItem.index = 1
	listItem.tooltip = nil
	self.reusableItems[1] = listItem
end

function ISAsKillboardUI:refreshTitle()
	local maxDisplay = getVar("PlayersPerPage")
	local name = self.catName[self.activeCat] or ""
	if self.activeCat == "FACTION" then
		self.titleText = name
	else
		self.titleText = self.titleBaseText .. " " .. tostring(maxDisplay) .. " - " .. name
	end
	self.titleWidth = getTextManager():MeasureStringX(self.font, self.titleText)
end

-------------------- Interaction --------------------

function ISAsKillboardUI:onClick(button)
	if button.internal == "CLOSE" then self:close() end
end

function ISAsKillboardUI:tabAt(x, y)
	for i = 1, #self.tabRects do
		local r = self.tabRects[i]
		if x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h then
			return r.key
		end
	end
	return nil
end

function ISAsKillboardUI:onMouseDown(x, y)
	local w, h = self.width, self.height

	-- resize zones (corner / right edge / bottom edge)
	if x >= w - 14 and y >= h - 14 then
		self.resizing, self.resizeMode = true, "both"
	elseif x >= w - 8 then
		self.resizing, self.resizeMode = true, "w"
	elseif y >= h - 10 then
		self.resizing, self.resizeMode = true, "h"
	end
	if self.resizing then
		self:setCapture(true)
		return true
	end

	-- tab click
	local tab = self:tabAt(x, y)
	if tab then
		self:setCategory(tab)
		return true
	end

	ISPanel.onMouseDown(self, x, y)
end

function ISAsKillboardUI:onMouseUp(x, y)
	if self.resizing then
		self.resizing = false
		self.resizeMode = nil
		self:setCapture(false)
		return
	end
	ISPanel.onMouseUp(self, x, y)
end

function ISAsKillboardUI:onMouseUpOutside(x, y)
	if self.resizing then
		self.resizing = false
		self.resizeMode = nil
		self:setCapture(false)
	end
	ISPanel.onMouseUpOutside(self, x, y)
end

function ISAsKillboardUI:onMouseMove(dx, dy)
	if self.resizing and not Mouse:isLeftDown() then
		self.resizing = false
		self.resizeMode = nil
		self:setCapture(false)
		return
	end

	if self.resizing then
		local screenW, screenH = getCore():getScreenWidth(), getCore():getScreenHeight()
		local changed = false

		if self.resizeMode == "w" or self.resizeMode == "both" then
			local minW = self:minWidth()
			local maxW = screenW - self.x - 4
			local nw = self.width + dx
			if nw < minW then nw = minW elseif nw > maxW then nw = maxW end
			if nw ~= self.width then self.width = nw; self:setWidth(nw); changed = true end
		end

		if self.resizeMode == "h" or self.resizeMode == "both" then
			local maxH = screenH - self.y - 4
			local nh = self.height + dy
			if nh < MIN_H then nh = MIN_H elseif nh > maxH then nh = maxH end
			if nh ~= self.height then self.height = nh; self:setHeight(nh); changed = true end
		end

		if changed then self:layout() end
		return
	end

	ISPanel.onMouseMove(self, dx, dy)
end

function ISAsKillboardUI:onRightMousePlayerList(x, y)
	local row = self:rowAt(x, y)
	if row < 1 or row > #self.items then return end
	self.selected = row
	self.parent:doPlayerListContextMenu(self.items[row].item, getMouseX(), getMouseY())
end

function ISAsKillboardUI:doPlayerListContextMenu(player, x, y)
	if not player or player.isFaction or player.isMessage then return end
	if getCore():getDebug() or (self.player and self.player:getAccessLevel() == "admin") then
		local context = ISContextMenu.get(self.playerNum, x, y)

		context:addOption(getText("IGUI_AsKillboard_ResetPVP"), self, function()
			local modal = ISModalDialog:new(0, 0, 350, 150, getText("IGUI_AsKillboard_ResetPVPConfirm"), true, nil, function(_, btn)
				if btn.internal == "YES" then
					sendClientCommand("AsKillboardModule", "playerResetPVP", { targetName = player.user })
				end
			end)
			modal:initialise()
			modal:addToUIManager()
		end)

		context:addOption(getText("IGUI_AsKillboard_Remove"), self, function()
			local modal = ISModalDialog:new(0, 0, 350, 150, getText("IGUI_AsKillboard_RemoveConfirm"), true, nil, function(_, btn)
				if btn.internal == "YES" then
					sendClientCommand("AsKillboardModule", "playerRemove", { targetName = player.user })
				end
			end)
			modal:initialise()
			modal:addToUIManager()
		end)
	end
end

function ISAsKillboardUI:close()
	self:setVisible(false)
	self:removeFromUIManager()
	if self.onClose and type(self.onClose) == "function" then self:onClose() end
end

local originalSetVisible = ISAsKillboardUI.setVisible
function ISAsKillboardUI:setVisible(visible)
	originalSetVisible(self, visible)
	if AsKillboard.ISUI_Button then
		AsKillboard.ISUI_Button:setActiveState(visible)
	end
	if visible and AsKillboard.rankDataDirty and AsKillboard.rankData then
		self:updateList(AsKillboard.rankData)
		AsKillboard.rankDataDirty = false
	end
	if visible then
		self:layout()   -- garante lista/barra posicionadas ao abrir
	end
end

-------------------- Rendering --------------------

-- doDrawItem: 'self' is the ISScrollingListBox
function ISAsKillboardUI:drawPlayers(y, item, alt)
	local d = item.item
	local cols = self.kbCols
	if not d or not cols then return y + self.itemheight end

	local h = self.itemheight
	local w = self.width
	local font = self.font
	local textY = y + 2
	local tm = getTextManager()

	if self.selected == item.index then
		drawRect(self, 1, y, w - 2, h - 1, 0.16, 0.7, 0.9, 0.4)
	end
	drawRect(self, 0, y + h - 1, w, 1, 0.25, 1, 1, 1)

	if d.isMessage then
		drawText(self, d.user or "", NAME_X, textY, 0.8, 0.8, 0.8, d.mainAlpha or 1, font)
		return y + h
	end

	-- faction member sub-row (indented under its faction)
	if d.isMember then
		drawRect(self, 0, y, w, h - 1, 0.10, 1, 1, 1)
		drawRect(self, NAME_X + 6, y + 11, 5, 1, 0.5, 0.6, 0.6, 0.6)
		local indentX = NAME_X + 16
		local nameMax = (cols.killsR or cols.membersR) - indentX - 8
		drawText(self, fitText(font, d.user or "?", nameMax), indentX, textY, 0.82, 0.82, 0.82, d.mainAlpha or 1, font)
		drawText(self, d.killsText, (cols.killsR or 0) - d.killsW, textY, 0.92, 0.92, 0.92, ALPHA_ACTIVE, font)
		if cols.pvpR and d.pvpText then
			drawText(self, d.pvpText, cols.pvpR - d.pvpW, textY, COLOR_RED.r, COLOR_RED.g, COLOR_RED.b, 0.8, font)
		end
		return y + h
	end

	-- index + rank icon
	drawText(self, d.indexStr or "", IDX_X, textY, 1, 1, 1, 0.75, font)
	if d.preIcon then
		drawTextureScaledAspect2(self, d.preIcon, RANK_X, y + 3, 16, 16, 1, 1, 1, 1)
	end

	if d.isFaction then
		if d.hasMembers then drawCaret(self, NAME_X, y, d.expanded) end
		local tagX = NAME_X + 14
		local trendTex = d.trend and (d.trend == "up" and self.icoUp or self.icoDown) or nil
		local trendW = trendTex and 14 or 0
		local nameMax = (cols.killsR or cols.membersR) - tagX - 8 - trendW
		local tagStr = fitText(font, d.facTag, nameMax)
		drawText(self, tagStr, tagX, textY, d.facR, d.facG, d.facB, d.mainAlpha or 1, font)
		if trendTex then
			drawTextureScaledAspect2(self, trendTex, tagX + tm:MeasureStringX(font, tagStr) + 5, y + 6, 11, 11, 1, 1, 1, 1)
		end
		drawText(self, d.killsText, (cols.killsR or 0) - d.killsW, textY, 1, 1, 1, ALPHA_ACTIVE, font)
		if cols.pvpR and d.pvpText then
			drawText(self, d.pvpText, cols.pvpR - d.pvpW, textY, COLOR_RED.r, COLOR_RED.g, COLOR_RED.b, ALPHA_ACTIVE, font)
		end
		drawText(self, d.membersText, cols.membersR - d.membersW, textY, COLOR_GREY.r, COLOR_GREY.g, COLOR_GREY.b, ALPHA_ACTIVE, font)
		return y + h
	end

	-- player row: name (clipped) + faction tag + trend arrow + right-aligned value
	local valueLeft = cols.valueR - (d.valueW or 0)
	local trendTex = d.trend and (d.trend == "up" and self.icoUp or self.icoDown) or nil
	local trendW = trendTex and 14 or 0
	local nameMax = valueLeft - NAME_X - 10 - (d.facW or 0) - trendW
	local nameStr = fitText(font, d.user or "?", nameMax)
	drawText(self, nameStr, NAME_X, textY, 1, 1, 1, d.mainAlpha or 1, font)

	local cx = NAME_X + tm:MeasureStringX(font, nameStr)
	if d.facTag then
		drawText(self, d.facTag, cx + 5, textY, d.facR, d.facG, d.facB, (d.mainAlpha or 1) * 0.95, font)
		cx = cx + 5 + (d.facW or 0)
	end

	if trendTex then
		drawTextureScaledAspect2(self, trendTex, cx + 5, y + 6, 11, 11, 1, 1, 1, 1)
	end

	if d.valueText then
		local c = d.valueColor or COLOR_WHITE
		drawText(self, d.valueText, valueLeft, textY, c.r, c.g, c.b, d.valueAlpha or 1, font)
	end

	return y + h
end

function ISAsKillboardUI:prerender()
	local bg, bdr = self.backgroundColor, self.borderColor
	local w, h = self.width, self.height

	drawRect(self, 0, 0, w, h, bg.a, bg.r, bg.g, bg.b)
	-- title bar strip
	local tbc = self.titleBarColor
	drawRect(self, 0, 0, w, TAB_Y - 4, tbc.a, tbc.r, tbc.g, tbc.b)
	drawRectBorder(self, 0, 0, w, h, bdr.a, bdr.r, bdr.g, bdr.b)

	-- title (centered)
	if self.titleText then
		drawText(self, self.titleText, (w - (self.titleWidth or 0)) / 2, TITLE_Y, 1, 1, 1, 1, self.font)
	end

	-- tabs
	for i = 1, #self.tabRects do
		local r = self.tabRects[i]
		local active = (r.key == self.activeCat)
		if active then
			drawRect(self, r.x, r.y, r.w, r.h, 0.22, 0.95, 0.8, 0.35)
			drawRectBorder(self, r.x, r.y, r.w, r.h, 0.9, 0.96, 0.81, 0.37)
			drawRect(self, r.x, r.y + r.h, r.w, 2, 0.9, 0.96, 0.81, 0.37)
		else
			drawRect(self, r.x, r.y, r.w, r.h, 0.25, 0.18, 0.18, 0.18)
			drawRectBorder(self, r.x, r.y, r.w, r.h, 0.35, 0.5, 0.5, 0.5)
		end
		local ico = self.catIcon[r.key]
		if ico then
			local a = active and 1 or 0.7
			drawTextureScaledAspect2(self, ico, r.x + 4, r.y + 4, 18, 18, 1, 1, 1, a)
		end
	end

	-- column header row
	local list = self.playerList
	local cols = self.kbCols
	if list and cols then
		local lx = list.x
		local font = self.font
		local tm = getTextManager()
		drawText(self, "#", lx + IDX_X, HEADER_Y, 1, 1, 1, 0.85, font)

		if self.activeCat == "FACTION" then
			drawText(self, self.txtFaction, lx + NAME_X, HEADER_Y, 1, 1, 1, 0.85, font)
			local kt = self.txtKills
			drawText(self, kt, lx + (cols.killsR or 0) - tm:MeasureStringX(font, kt), HEADER_Y, 1, 1, 1, 0.85, font)
			if cols.pvpR then
				local pt = self.txtPVP
				drawText(self, pt, lx + cols.pvpR - tm:MeasureStringX(font, pt), HEADER_Y, COLOR_RED.r, COLOR_RED.g, COLOR_RED.b, 0.85, font)
			end
			local mt = self.txtMembers
			drawText(self, mt, lx + cols.membersR - tm:MeasureStringX(font, mt), HEADER_Y, COLOR_GREY.r, COLOR_GREY.g, COLOR_GREY.b, 0.85, font)
		else
			drawText(self, self.txtName, lx + NAME_X, HEADER_Y, 1, 1, 1, 0.85, font)
			local vt = self.catName[self.activeCat] or ""
			local c = self.catColor[self.activeCat] or COLOR_WHITE
			drawText(self, vt, lx + (cols.valueR or 0) - tm:MeasureStringX(font, vt), HEADER_Y, c.r, c.g, c.b, 0.95, font)
		end
	end

	-- resize grip (bottom-right) — diagonal pips
	for i = 1, 3 do
		local d = i * 3
		drawRect(self, w - d, h - 4, 2, 2, 0.7, 0.65, 0.65, 0.65)
		drawRect(self, w - 4, h - d, 2, 2, 0.7, 0.65, 0.65, 0.65)
	end
end
