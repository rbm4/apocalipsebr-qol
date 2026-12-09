--************************************************************
--**                       ArisThorn                        **
--**                Server: ♥ Before Death ♥                **
--************************************************************

local AsKillboard = getAsKillboardInstance()

local string = string
local math = math

local SECONDS_IN_HOUR = 3600 -- 60 * 60
local SECONDS_IN_DAY = 86400 -- 24 * 3600

local MINUTES_IN_HOUR = 60
local HOURS_IN_DAY = 24
local INGAME_HOURS_IN_MONTH = 720 -- 30 * 24
local INGAME_HOURS_IN_YEAR = 8640 -- 12 * 720


local currentLang = Translator.getLanguage():toString()
local currentLangRU = currentLang == "RU"

local txtTsUpdated = getText("IGUI_AsKillboard_Updated") .. " "
local txtTsLessHour = getText("IGUI_AsKillboard_Less_Hour")
local txtTsHours = " " .. getText("IGUI_AsKillboard_Hours")
local txtTsDays  = " " .. getText("IGUI_AsKillboard_Days")

local txtDeleteIn = getText("IGUI_AsKillboard_DeleteIn") .. " "
local txtNoAutoDelete = getText("IGUI_AsKillboard_NoAutoDelete")
local txtDeletePending = getText("IGUI_AsKillboard_DeletePending")
local txtDeleteInGmHours = " " .. getText("IGUI_AsKillboard_DeleteInGmHours")

local txtMonth = " " .. getText("IGUI_AsKillboard_Short_Month")
local txtDay   = " " .. getText("IGUI_AsKillboard_Short_Day")
local txtHour  = " " .. getText("IGUI_AsKillboard_Short_Hour")
local txtMins  = " " .. getText("IGUI_AsKillboard_Short_Min")
local txtYear1 = " " .. getText("IGUI_AsKillboard_Short_Year1")
local txtYear2 = " " .. getText("IGUI_AsKillboard_Short_Year2")

local txtDayLong1 = " " .. getText("IGUI_AsKillboard_Long_Day1")
local txtDayLong2 = " " .. getText("IGUI_AsKillboard_Long_Day2")
local txtDayLong3 = " " .. getText("IGUI_AsKillboard_Long_Day3")

AsKillboard.timeDiffInString = function(tsNow, ts)
	-- timestamp desconhecido (ex.: entrada de Mortes/Recorde sem registro vivo) -> nao
	-- mostra "atualizado ha X" (evitava aparecer ~20612 dias = epoch inteiro)
	if not tsNow or tsNow <= 0 or not ts or ts <= 0 then
		return ""
	end
	local diff = tsNow - ts
	if diff < SECONDS_IN_HOUR then
		return txtTsUpdated .. txtTsLessHour
	elseif diff < SECONDS_IN_DAY then
		diff = math.floor(diff / SECONDS_IN_HOUR)
		return txtTsUpdated .. diff .. txtTsHours
	else
		diff = math.floor(diff / SECONDS_IN_DAY)
		return txtTsUpdated .. diff .. txtTsDays
	end
end


AsKillboard.getDeathTimeoutString = function(deathTimeGameHours, deadExpireTime, nowGameHours)
	if not deathTimeGameHours or deathTimeGameHours <= 0 then
		return nil
	end
	
	if deadExpireTime == -1 then
		return txtDeleteIn .. txtNoAutoDelete
	end
	
	local remaining = deadExpireTime - (nowGameHours - deathTimeGameHours)
	if remaining <= 0 then
		return txtDeleteIn .. txtDeletePending
	end
	
	local formattedHours = string.format("%.1f", remaining)
	return txtDeleteIn .. formattedHours .. txtDeleteInGmHours
end


local function getDayStr(n)
	local num = n % 100
	if num >= 11 and num <= 19 then
		return txtDayLong2
	end
	local lastDigit = num % 10
	if lastDigit == 1 then
		return txtDayLong1
	elseif lastDigit >= 2 and lastDigit <= 4 then
		return txtDayLong3
	end
	return txtDayLong2
end


local function getYearStr(n)
	local num = n % 100
	if num >= 11 and num <= 19 then
		return txtYear2
	end
	local lastDigit = num % 10
	if lastDigit >= 1 and lastDigit <= 4 then
		return txtYear1
	end
	return txtYear2
end


AsKillboard.formatSurvivedTime = function(allHours, fmt)
	if not allHours or allHours <= 0 then
		return ""
	end
	
	if fmt == 3 then
		local totalDays = math.floor(allHours / HOURS_IN_DAY)
		local dayStr = currentLangRU and getDayStr(totalDays) or (totalDays == 1 and txtDayLong1 or txtDayLong2)
		return totalDays .. dayStr
	end
	
	local dot = (fmt == 1) and "." or ""
	local space = (fmt == 1) and " " or "  "
	
	local tempHours = math.floor(allHours)
	local years = math.floor(tempHours / INGAME_HOURS_IN_YEAR)
	tempHours = tempHours % INGAME_HOURS_IN_YEAR
	local months = math.floor(tempHours / INGAME_HOURS_IN_MONTH)
	tempHours = tempHours % INGAME_HOURS_IN_MONTH
	local days = math.floor(tempHours / HOURS_IN_DAY)
	local hours = tempHours % HOURS_IN_DAY
	local minutes = math.floor((allHours * MINUTES_IN_HOUR) % MINUTES_IN_HOUR)
	
	if years > 0 then
		local txtYear = currentLangRU and getYearStr(years) or txtYear1
		local second = months > 0 and (months .. txtMonth .. dot) or (days > 0 and (days .. txtDay .. dot) or (hours .. txtHour .. dot))
		return years .. txtYear .. dot .. space .. second
		
	elseif months > 0 then
		local second = days > 0 and (days .. txtDay .. dot) or (hours .. txtHour .. dot)
		return months .. txtMonth .. dot .. space .. second
		
	elseif days > 0 then
		local second = hours > 0 and (hours .. txtHour .. dot) or (minutes .. txtMins .. dot)
		return days .. txtDay .. dot .. space .. second
		
	elseif hours > 0 then
		return hours .. txtHour .. dot .. space .. minutes .. txtMins .. dot
		
	else
		return minutes .. txtMins .. dot
	end
end