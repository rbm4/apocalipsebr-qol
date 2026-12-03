Hold_JoypadSupport = Hold_JoypadSupport or {}

local function getJoypadData(playerNum)
    if not JoypadState or not JoypadState.players or playerNum == nil then
        return nil
    end
    return JoypadState.players[playerNum + 1]
end

function Hold_JoypadSupport.hasJoypad(playerNum)
    return getJoypadData(playerNum) ~= nil
end

function Hold_JoypadSupport.focus(playerNum, element, joypadData)
    if not element then return false end

    joypadData = joypadData or getJoypadData(playerNum)
    if not joypadData then return false end

    joypadData.focus = element
    updateJoypadFocus(joypadData)
    return true
end

function Hold_JoypadSupport.clearWindowFocus(window)
    if not window or window.playerNum == nil then return end

    local joypadData = getJoypadData(window.playerNum)
    if not joypadData then return end

    local focus = getFocusForPlayer(window.playerNum)
    if focus and isJoypadFocusOnElementOrDescendant(window.playerNum, window) then
        setJoypadFocus(window.playerNum, nil)
        updateJoypadFocus(joypadData)
    end
end

function Hold_JoypadSupport.focusContext(playerNum, context, joypadData)
    if not context then return end

    joypadData = joypadData or getJoypadData(playerNum)
    if not joypadData then return end

    context.origin = joypadData.focus
    setJoypadFocus(playerNum, context)
    updateJoypadFocus(joypadData)
end

local function isVisibleControl(control)
    return control and control.isReallyVisible and control:isReallyVisible()
end

function Hold_JoypadSupport.findDirectionalControl(current, controls, dx, dy)
    if not current or not controls then return nil end

    local cx = current:getAbsoluteX() + current:getWidth() / 2
    local cy = current:getAbsoluteY() + current:getHeight() / 2
    local best = nil
    local bestScore = nil

    for _, control in ipairs(controls) do
        if control ~= current and isVisibleControl(control) then
            local tx = control:getAbsoluteX() + control:getWidth() / 2
            local ty = control:getAbsoluteY() + control:getHeight() / 2
            local vx = tx - cx
            local vy = ty - cy
            local primary = vx * dx + vy * dy

            if primary > 0 then
                local lateral = math.abs(vx * dy - vy * dx)
                -- Prefer the nearest element in the requested direction while strongly
                -- preferring controls that are aligned with the current one.
                local score = primary + lateral * 2.5
                if not bestScore or score < bestScore then
                    best = control
                    bestScore = score
                end
            end
        end
    end

    return best
end

function Hold_JoypadSupport.moveFocus(window, current, dx, dy, joypadData)
    if not window or not window.getJoypadControls then return false end

    local controls = window:getJoypadControls()
    if not controls or #controls == 0 then return false end

    if not current then
        return Hold_JoypadSupport.focus(window.playerNum, controls[1], joypadData)
    end

    local target = Hold_JoypadSupport.findDirectionalControl(current, controls, dx, dy)
    if target then
        return Hold_JoypadSupport.focus(window.playerNum, target, joypadData)
    end

    return false
end

return Hold_JoypadSupport
