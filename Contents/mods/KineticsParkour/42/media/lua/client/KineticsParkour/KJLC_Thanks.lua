-- KINETICS - Parkour 1.2.10 (user, 2026-12-03): one small dialog a few seconds after the game starts,
-- asking for a thumbs-up on the Workshop page. Two buttons: open the page, or close it forever. Either
-- answer is written to Zomboid/Lua/KJKineticsParkour_thumbs.txt and the dialog never shows again
-- (delete that file to see it once more).
require "KineticsParkour/KJLC_Core"
require "ISUI/ISModalDialog"

KJLC.THANKS = { id = "3849888641", file = "KJKineticsParkour_thumbs.txt", delayMs = 8000 }
local T = KJLC.THANKS
local done = false          -- answered (or shown) in this run of the game
local startedAt

local function answered()
    if done then return true end
    local ok, res = pcall(function()
        local r = getFileReader(T.file, false)
        if not r then return false end
        local line = r:readLine()
        r:close()
        return line ~= nil
    end)
    return ok and res == true
end

local function remember(what)
    done = true
    pcall(function()
        local w = getFileWriter(T.file, true, false)
        if not w then return end
        w:write(tostring(what) .. "\r\n")
        w:close()
    end)
end

local function openPage()
    local url = "https://steamcommunity.com/sharedfiles/filedetails/?id=" .. T.id
    local ok = pcall(function()
        if isSteamOverlayEnabled() then activateSteamOverlayToWorkshopItem(T.id) else openUrl(url) end
    end)
    if not ok then pcall(function() openUrl(url) end) end
end

local function onClick(_, button)
    if button and button.internal == "YES" then
        remember("opened")
        openPage()
        KJLC.log("thumbs-up dialog: Workshop page opened")
    else
        remember("closed")
        KJLC.log("thumbs-up dialog: closed forever")
    end
end

local function show()
    local text = KJLC.L("Enjoying KINETICS - Parkour? Consider leaving a thumbs-up on the Workshop!",
        "Curtindo o KINETICS - Parkour? Considere deixar um joinha na Workshop!")
    local yesText = KJLC.L("Open Workshop page", "Abrir a pagina da Workshop")
    local noText = KJLC.L("Close this forever", "Fechar para sempre")
    local tm = getTextManager()
    local bw = math.max(tm:MeasureStringX(UIFont.Small, yesText), tm:MeasureStringX(UIFont.Small, noText)) + 24
    local width = math.max(tm:MeasureStringX(UIFont.Small, text) + 40, bw * 2 + 40)
    local core = getCore()
    local x = math.max(1, (core:getScreenWidth() - width) / 2)
    local y = math.max(1, core:getScreenHeight() * 0.25)
    local modal = ISModalDialog:new(x, y, width, 0, text, true, nil, onClick, 0)
    modal:initialise()
    -- the dialog's Yes / No buttons, renamed and widened to fit the two labels
    modal.yes:setTitle(yesText)
    modal.no:setTitle(noText)
    modal.yes:setWidth(bw)
    modal.no:setWidth(bw)
    modal.yes:setX(modal:getWidth() / 2 - 5 - bw)
    modal.no:setX(modal:getWidth() / 2 + 5)
    modal:addToUIManager()
    -- on a controller the dialog takes the focus: A opens the page, B closes it forever
    if JoypadState and JoypadState.players and JoypadState.players[1] then
        modal.prevFocus = JoypadState.players[1].focus      -- given back when the dialog closes
        setJoypadFocus(0, modal)
    end
    done = true
end

local function onTick()
    if not startedAt then return end
    if getTimestampMs() - startedAt < T.delayMs then return end
    local p = getSpecificPlayer(0)
    if not p or p:isDead() then return end
    if KJLC.isClimbing and KJLC.isClimbing(p) then return end      -- not in the middle of a move
    startedAt = nil
    Events.OnTick.Remove(onTick)
    if answered() then return end
    local ok, err = pcall(show)
    if not ok then done = true; KJLC.log("thumbs-up dialog failed: " .. tostring(err)) end
end

Events.OnGameStart.Add(function()
    if answered() then return end
    if startedAt then return end
    startedAt = getTimestampMs()
    Events.OnTick.Add(onTick)
end)
