require "Moveables/ISMoveableSpriteProps"
require "Moveables/ISMoveablesAction"

local requiredCarpentryLevel = 20
local fuelPumpSprites = {
    shisan_furniture_2_94 = true,
    shisan_furniture_2_95 = true,
    shisan_furniture_2_100 = true,
    shisan_furniture_2_101 = true,
    shisan_wasteland_104 = true,
    shisan_wasteland_105 = true,
    shisan_wasteland_106 = true,
    shisan_wasteland_107 = true,
}

local function isFuelPumpPickup(mode, moveProps)
    return mode == "pickup" and moveProps and fuelPumpSprites[moveProps.spriteName] == true
end

local function getCarpentryLevel(character)
    if not character then
        return 0
    end

    local perk = Perks.Woodwork
    local nativeLevel = character:getPerkLevel(perk)
    local getEffectiveLevel = BeyondTen and BeyondTen.GetEffectiveLevel
    if nativeLevel < 10 or not getEffectiveLevel then
        return nativeLevel
    end

    return getEffectiveLevel(character, perk) or nativeLevel
end

local function canPerform(action)
    return not isFuelPumpPickup(action.mode, action.moveProps)
        or getCarpentryLevel(action.character) >= requiredCarpentryLevel
end

local originalIsValid = ISMoveablesAction.isValid
function ISMoveablesAction:isValid()
    return canPerform(self) and originalIsValid(self)
end

local originalComplete = ISMoveablesAction.complete
function ISMoveablesAction:complete()
    -- Single-player and the multiplayer server remove the pump in complete().
    if not canPerform(self) then
        return false
    end
    return originalComplete(self)
end

local originalHasRequiredSkill = ISMoveableSpriteProps.hasRequiredSkill
function ISMoveableSpriteProps:hasRequiredSkill(player, mode)
    if isFuelPumpPickup(mode, self) then
        local perk = Perks.Woodwork
        return getCarpentryLevel(player) >= requiredCarpentryLevel, PerkFactory.getPerkName(perk), perk
    end
    return originalHasRequiredSkill(self, player, mode)
end

local originalGetInfoPanelFlagsGeneral = ISMoveableSpriteProps.getInfoPanelFlagsGeneral
function ISMoveableSpriteProps:getInfoPanelFlagsGeneral(square, object, player, mode)
    originalGetInfoPanelFlagsGeneral(self, square, object, player, mode)
    if isFuelPumpPickup(mode, self) then
        -- The vanilla skill formatter uses the native perk level.
        InfoPanelFlags.nameSkill = PerkFactory.getPerkName(Perks.Woodwork)
            .. " " .. getCarpentryLevel(player) .. "/" .. requiredCarpentryLevel
        InfoPanelFlags.levelSkill = nil
        InfoPanelFlags.breakChance = nil
    end
end
