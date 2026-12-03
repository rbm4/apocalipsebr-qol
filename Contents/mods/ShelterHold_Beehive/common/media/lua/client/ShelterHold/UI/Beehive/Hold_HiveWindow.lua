require "ISUI/ISPanel"
require "ShelterHold/UI/Hold_JoypadSupport"
require "ShelterHold/Hold_BeehiveCompat"

Hold_HiveWindow = ISPanel:derive("Hold_HiveWindow")

local FONT_HGT_SMALL = getTextManager():getFontHeight(UIFont.Small)
local FONT_HGT_MEDIUM = getTextManager():getFontHeight(UIFont.Medium)

-- ----------------------------------------------------------------------------------------------------- --
-- initialise
-- ----------------------------------------------------------------------------------------------------- --
function Hold_HiveWindow:initialise()
    ISPanel.initialise(self)
    if HoldBeehiveCompat.canSyncUsingPlayer(self.entity) then
        self.entity:setUsingPlayer(self.player)
    end
end

function Hold_HiveWindow:new(x, y, width, height, player, entity, entityUiStyle)
    local o = ISPanel:new(x, y, width, height)
    setmetatable(o, self)
    self.__index = self
    
    o:noBackground()
    o.player = player
    o.playerNum = player:getPlayerNum()
    o.entity = entity
    o.entityUiStyle = entityUiStyle
    o:setWantKeyEvents(true)
    o.overrideBPrompt = true

    o.padding = math.floor(FONT_HGT_SMALL * 0.4)
    
    return o
end

function Hold_HiveWindow:calculateLayout(_preferredWidth, _preferredHeight)
    local width = 0 or self.width
    local height = 0 or self.height

    if self.header then
        self.header:calculateLayout(0, 0)
    end

    if self.hivePanel then
        self.hivePanel:setX(0)
        self.hivePanel:setY(self.header:getHeight())
        self.hivePanel:calculateLayout(0, 0)
    end

    width = math.max(width, self.header:getWidth(), self.hivePanel:getWidth())
    height = math.max(height, self.header:getHeight() + self.hivePanel:getHeight())

    self.header:calculateLayout(width, 0)
    
    self:setWidth(width)
    self:setHeight(height)
end

-- ----------------------------------------------------------------------------------------------------- --
-- createChildren
-- ----------------------------------------------------------------------------------------------------- --

function Hold_HiveWindow:createChildren()
    -- Header
    self.header = Hold_HiveWindowHeader:new(0, 0, 10, 10, self)
    self.header:initialise()
    self:addChild(self.header)

    -- CraftPanel
    self.hivePanel = Hold_HivePanel:new(0, 0, 10, 10, self.entity, self)
    self.hivePanel:initialise()
    self:addChild(self.hivePanel)
end

-- ----------------------------------------------------------------------------------------------------- --
-- entityUiStyle
-- ----------------------------------------------------------------------------------------------------- --

function Hold_HiveWindow:getWindowTitle()
    if self.entityUiStyle and self.entityUiStyle:getDisplayName() then
        return self.entityUiStyle:getDisplayName()
    end
    return getText("IGUI_HiveUI_Title")
end

function Hold_HiveWindow:getWindowIcon()
    if self.entityUiStyle and self.entityUiStyle:getIcon() then
        return self.entityUiStyle:getIcon()
    end
    return nil
end

-- ----------------------------------------------------------------------------------------------------- --
-- KeyBoard Function
-- ----------------------------------------------------------------------------------------------------- --

function Hold_HiveWindow:onKeyRelease(key)
    if key == Keyboard.KEY_ESCAPE then
        self:close()
        return true
    end
    return false
end

function Hold_HiveWindow:isKeyConsumed(key)
    return key == Keyboard.KEY_ESCAPE
end

-- ----------------------------------------------------------------------------------------------------- --
-- Controller / Joypad
-- ----------------------------------------------------------------------------------------------------- --

function Hold_HiveWindow:getJoypadControls()
    local controls = {}

    local queenSlot = self.hivePanel and self.hivePanel.beesPanel and self.hivePanel.beesPanel.queenSlot or nil
    if queenSlot then table.insert(controls, queenSlot) end

    local framePanel = self.hivePanel and self.hivePanel.hiveFramePanel or nil
    if framePanel and framePanel.frameSlots then
        for i = 0, 5 do
            if framePanel.frameSlots[i] then
                table.insert(controls, framePanel.frameSlots[i])
            end
        end
    end

    return controls
end

function Hold_HiveWindow:onGainJoypadFocus(joypadData)
    ISPanel.onGainJoypadFocus(self, joypadData)
    local controls = self:getJoypadControls()
    if controls and controls[1] then
        Hold_JoypadSupport.focus(self.playerNum, controls[1], joypadData)
    end
end

function Hold_HiveWindow:onLoseJoypadFocus(joypadData)
    ISPanel.onLoseJoypadFocus(self, joypadData)
end

function Hold_HiveWindow:onJoypadDown(button, joypadData)
    if button == Joypad.BButton then
        self:close()
        return
    end
    ISPanel.onJoypadDown(self, button, joypadData)
end

function Hold_HiveWindow:onJoypadDown_Descendant(descendant, button, joypadData)
    if button == Joypad.BButton then
        self:close()
        return
    end

    if button == Joypad.AButton then
        if descendant and descendant.onJoypadActivate then
            descendant:onJoypadActivate(joypadData)
            return
        end
        if descendant and descendant.isButton and descendant.forceClick then
            descendant:forceClick()
            return
        end
    end
end

function Hold_HiveWindow:onJoypadDirUp_Descendant(descendant, joypadData)
    Hold_JoypadSupport.moveFocus(self, descendant, 0, -1, joypadData)
end

function Hold_HiveWindow:onJoypadDirDown_Descendant(descendant, joypadData)
    Hold_JoypadSupport.moveFocus(self, descendant, 0, 1, joypadData)
end

function Hold_HiveWindow:onJoypadDirLeft_Descendant(descendant, joypadData)
    Hold_JoypadSupport.moveFocus(self, descendant, -1, 0, joypadData)
end

function Hold_HiveWindow:onJoypadDirRight_Descendant(descendant, joypadData)
    Hold_JoypadSupport.moveFocus(self, descendant, 1, 0, joypadData)
end

-- ----------------------------------------------------------------------------------------------------- --
-- Other
-- ----------------------------------------------------------------------------------------------------- --

function Hold_HiveWindow:update()
    ISPanel.update(self)
    
    -- Match vanilla B42.21 ISBaseEntityWindow behavior: close the UI if the
    -- backing IsoObject was removed while the window was open.
    if self.entity and self.entity:getObjectIndex() == -1 then
        self:close()
        return
    end
    
    local valid = false
    
    if self.entity and self.player then
        local dist = 4

        if self.player:DistToProper(self.entity) <= dist then
            valid = true
        end
        
        if (not self.entity:getUsingPlayer()) or (self.entity:getUsingPlayer() ~= self.player) then
            valid = false
        end

        if self.player and self.player:getVehicle() then
            valid = false
        end
    else
        valid = false
    end
    
    if not valid then
        self:close()
    end
end

function Hold_HiveWindow:close()
    if self.hasClosedWindowInstance then
        return
    end
    self.hasClosedWindowInstance = true

    ISEntityUI.OnCloseWindow(self)
    Hold_JoypadSupport.clearWindowFocus(self)

    -- Do not send UpdateUsingPlayer for an IsoObject that has already
    -- been removed/despawned; its EntityNetID is invalid in that state.
    if HoldBeehiveCompat.canSyncUsingPlayer(self.entity) then
        self.entity:setUsingPlayer(nil)
    end
    
    self:removeFromUIManager()
end