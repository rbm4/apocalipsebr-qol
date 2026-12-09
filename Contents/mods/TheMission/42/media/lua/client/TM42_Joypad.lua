-- Shared controller plumbing. Mission actions still use the existing UI callbacks.
require "ISUI/ISCollapsableWindowJoypad"
require "ISUI/ISDPadWheels"

TM42_Joypad = {}
local JP = TM42_Joypad

function JP.isPrimary(data)
    return data and data.player == 0 and getSpecificPlayer(0) ~= nil
        and getSpecificPlayer(0) == getPlayer()
end

function JP.usable(control)
    return control and control:getIsVisible() and control.enable ~= false and control.disabled ~= true
end

function JP.click(control)
    if JP.usable(control) then control:forceClick() end
end

-- The singleton mission system belongs to local player zero. Never route another
-- split-screen player's pad into getPlayer()-based mission actions.
function JP.focus(window, data, previous)
    if not window or not JP.isPrimary(data) then return end
    window.tm42JoypadData = data
    window.tm42PreviousFocus = previous
    window:bringToTop()
    setJoypadFocus(data.player, window)
end

function JP.release(window)
    local data = window.tm42JoypadData
    if not data then return end
    local keyboard = OnScreenKeyboard and OnScreenKeyboard.instance
    if keyboard and data.focus == keyboard and keyboard.prevFocus == window then
        -- A mouse close or an asynchronous save can close the editor while its
        -- native keyboard is open. Hide only our keyboard before restoring focus.
        OnScreenKeyboard.Hide()
        if keyboard.textEntryBox then keyboard.textEntryBox:unfocus() end
    end
    -- setJoypadFocus is deferred by the engine. Close combo popups and blur
    -- native entries now, before their window is removed from the UI manager.
    window:clearJoypadFocus(data)
    if data.focus == window then
        local previous = window.tm42PreviousFocus
        if previous and not previous:getIsVisible() then previous = nil end
        setJoypadFocus(data.player, previous)
    end
    window.tm42JoypadData = nil
    window.tm42PreviousFocus = nil
end

function JP.gain(window, data)
    ISPanelJoypad.onGainJoypadFocus(window, data)
    window.tm42JoypadData = data
end

function JP.lose(window, data)
    window:clearJoypadFocus(data)
    ISPanelJoypad.onLoseJoypadFocus(window, data)
end

function JP.selectList(list, delta)
    local count = #list.items
    if count == 0 then return end
    local old = list.selected or -1
    local index = old < 1 and 1 or math.max(1, math.min(count, old + delta))
    list.selected = index
    list:ensureVisible(index)
    if index ~= old and list.onmousedown then
        list.onmousedown(list.target, list.items[index].item)
    end
end

function JP.hint(window, key)
    if not window.joyfocus then return end
    local text = getText(key)
    local manager = getTextManager()
    -- Small screens retain the full text in the native controller prompts.
    if manager:MeasureStringX(UIFont.Small, text) <= window.width - 16 then
        window:drawTextCentre(text, window.width / 2,
            window.height - window:resizeWidgetHeight() - manager:getFontHeight(UIFont.Small) - 3,
            0.85, 0.85, 0.85, 1, UIFont.Small)
    end
end

function JP.openMissions(playerIndex)
    local data = JoypadState.players[playerIndex + 1]
    if not JP.isPrimary(data) then return end
    TM42_Window.open()
    JP.focus(TM42_Window.instance, data, nil)
end

function JP.openConfig(playerIndex)
    local data = JoypadState.players[playerIndex + 1]
    if not JP.isPrimary(data) or not TM42.isMissionAdmin(getPlayer()) then return end
    TM42_MissionConfigWindow.open()
    local editor = TM42_MissionEditorWindow.instance
    JP.focus(editor or TM42_MissionConfigWindow.instance, data,
        editor and TM42_MissionConfigWindow.instance or nil)
end

function JP.toggleTracker(playerIndex)
    if JP.isPrimary(JoypadState.players[playerIndex + 1]) then TM42_MiniTracker.toggle() end
end

function JP.cycleTracker(playerIndex)
    if not JP.isPrimary(JoypadState.players[playerIndex + 1]) then return end
    TM42_MiniTracker.open(true)
    if TM42_MiniTracker.instance then TM42_MiniTracker.instance:cycleMission() end
end

-- Append after the native wheel (and any earlier mod wrapper) has populated it.
-- Paused/blocked native calls must not mutate a stale radial menu.
local originalDisplayRight = ISDPadWheels.onDisplayRight
function ISDPadWheels.onDisplayRight(data)
    originalDisplayRight(data)
    if not JP.isPrimary(data) then return end
    local speed = UIManager.getSpeedControls()
    if speed and speed:getCurrentGameSpeed() == 0 then return end
    local menu = getPlayerRadialMenu(data.player)
    if not menu or not menu:getIsVisible() or data.focus ~= menu then return end
    local icon = TM42.getHudIconTexture()
    menu:addSlice(getText("IGUI_TM42_Title"), icon, JP.openMissions, data.player)
    local modData = TM42.getModData(getPlayer())
    if modData and TM42.hasAnyActiveMission(modData) then
        menu:addSlice(getText("IGUI_TM42_Pad_Tracker"), icon, JP.toggleTracker, data.player)
        if #TM42.getActiveMissions(modData) > 1 then
            menu:addSlice(getText("IGUI_TM42_Btn_NextShort"), icon, JP.cycleTracker, data.player)
        end
    end
    if TM42_MissionConfigWindow and TM42.isMissionAdmin(getPlayer()) then
        menu:addSlice(getText("IGUI_TM42_Config_Context"), icon, JP.openConfig, data.player)
    end
end
