require "ISUI/ISPanel"
require "ShelterHold/UI/Hold_JoypadSupport"
require "ShelterHold/Hold_BeehiveCompat"

Hold_ExtWindow = ISPanel:derive("Hold_ExtWindow")

local FONT_HGT_SMALL = getTextManager():getFontHeight(UIFont.Small)
local FONT_HGT_MEDIUM = getTextManager():getFontHeight(UIFont.Medium)

-- ----------------------------------------------------------------------------------------------------- --
-- initialise
-- ----------------------------------------------------------------------------------------------------- --
function Hold_ExtWindow:initialise()
    ISPanel.initialise(self)
    if HoldBeehiveCompat.canSyncUsingPlayer(self.entity) then
        self.entity:setUsingPlayer(self.player)
    end
end

function Hold_ExtWindow:new(x, y, width, height, player, entity, entityUiStyle)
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

function Hold_ExtWindow:calculateLayout(_preferredWidth, _preferredHeight)
    local width = self.width or 0
    local height = self.height or 0

    if self.header then
        self.header:calculateLayout(0, 0)
    end

    if self.extPanel then
        self.extPanel:setY(self.header:getHeight())
        self.extPanel:calculateLayout(0, 0)
    end

    width = math.max(width, self.header:getWidth(), self.extPanel:getWidth())
    height = math.max(height, self.header:getHeight() + self.extPanel:getHeight())

    self.header:calculateLayout(width, 0)
    self.extPanel:calculateLayout(width, 0)
    
    self:setWidth(width)
    self:setHeight(height)
end

-- ----------------------------------------------------------------------------------------------------- --
-- createChildren
-- ----------------------------------------------------------------------------------------------------- --

function Hold_ExtWindow:createChildren()
    -- Header
    self.header = Hold_ExtWindowHeader:new(0, 0, 10, 10, self)
    self.header:initialise()
    self:addChild(self.header)

    -- Extractor Panel
    self.extPanel = Hold_ExtPanel:new(0, 0, 10, 10, self.entity, self)
    self.extPanel:initialise()
    self:addChild(self.extPanel)
end

-- ----------------------------------------------------------------------------------------------------- --
-- entityUiStyle
-- ----------------------------------------------------------------------------------------------------- --

function Hold_ExtWindow:getWindowTitle()
    if self.entityUiStyle and self.entityUiStyle:getDisplayName() then
        return self.entityUiStyle:getDisplayName()
    end
    return ""
end

function Hold_ExtWindow:getWindowIcon()
    if self.entityUiStyle and self.entityUiStyle:getIcon() then
        return self.entityUiStyle:getIcon()
    end
    return nil
end

-- ----------------------------------------------------------------------------------------------------- --
-- KeyBoard Function
-- ----------------------------------------------------------------------------------------------------- --

function Hold_ExtWindow:onKeyRelease(key)
    if key == Keyboard.KEY_ESCAPE then
        self:close()
        return true
    end
    return false
end

function Hold_ExtWindow:isKeyConsumed(key)
    return key == Keyboard.KEY_ESCAPE
end

-- ----------------------------------------------------------------------------------------------------- --
-- Controller / Joypad
-- ----------------------------------------------------------------------------------------------------- --

function Hold_ExtWindow:getJoypadControls()
    local controls = {}

    local inputPanel = self.extPanel and self.extPanel.inputPanel or nil
    if inputPanel and inputPanel.inputSlots then
        for i = 0, inputPanel.slotCount - 1 do
            if inputPanel.inputSlots[i] then
                table.insert(controls, inputPanel.inputSlots[i])
            end
        end
    end

    local productCell = self.extPanel and self.extPanel.productCellPanel or nil
    local faucet = productCell and productCell.fluidContainerPanel and productCell.fluidContainerPanel.faucet or nil
    local extractButton = productCell and productCell.infoPanel and productCell.infoPanel.extButton or nil
    if faucet then table.insert(controls, faucet) end
    if extractButton then table.insert(controls, extractButton) end

    return controls
end

function Hold_ExtWindow:onGainJoypadFocus(joypadData)
    ISPanel.onGainJoypadFocus(self, joypadData)
    local controls = self:getJoypadControls()
    if controls and controls[1] then
        Hold_JoypadSupport.focus(self.playerNum, controls[1], joypadData)
    end
end

function Hold_ExtWindow:onLoseJoypadFocus(joypadData)
    ISPanel.onLoseJoypadFocus(self, joypadData)
end

function Hold_ExtWindow:onJoypadDown(button, joypadData)
    if button == Joypad.BButton then
        self:close()
        return
    end
    ISPanel.onJoypadDown(self, button, joypadData)
end

function Hold_ExtWindow:onJoypadDown_Descendant(descendant, button, joypadData)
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

function Hold_ExtWindow:onJoypadDirUp_Descendant(descendant, joypadData)
    Hold_JoypadSupport.moveFocus(self, descendant, 0, -1, joypadData)
end

function Hold_ExtWindow:onJoypadDirDown_Descendant(descendant, joypadData)
    Hold_JoypadSupport.moveFocus(self, descendant, 0, 1, joypadData)
end

function Hold_ExtWindow:onJoypadDirLeft_Descendant(descendant, joypadData)
    Hold_JoypadSupport.moveFocus(self, descendant, -1, 0, joypadData)
end

function Hold_ExtWindow:onJoypadDirRight_Descendant(descendant, joypadData)
    Hold_JoypadSupport.moveFocus(self, descendant, 1, 0, joypadData)
end

-- ----------------------------------------------------------------------------------------------------- --
-- Other
-- ----------------------------------------------------------------------------------------------------- --

function Hold_ExtWindow:update()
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

function Hold_ExtWindow:close()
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