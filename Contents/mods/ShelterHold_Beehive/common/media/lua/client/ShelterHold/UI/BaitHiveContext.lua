require "ISUI/ISInventoryPaneContextMenu"
require "luautils"
require "TimedActions/ISTimedActionQueue"
require "Traps/TimedActions/ISAddBaitAction"
require "TimeAction/Trap/Hold_AddBaitHiveWaxAction"

local VALID_BAIT_HIVE_BAITS = {
    ["Base.Honey"] = true,
    ["Hold.Beeswax"] = true,
    ["Base.Sugar"] = true,
    ["Base.SugarBrown"] = true,
    ["Base.SugarCubes"] = true,
    ["Base.SugarPacket"] = true,
}

local function getBaitHive(worldobjects)
    for _, worldObject in ipairs(worldobjects) do
        local trap = CTrapSystem.instance:getLuaObjectAt(worldObject:getX(), worldObject:getY(), worldObject:getZ())
        if trap and trap.trapType == "Hold.BaitHive" then
            return trap
        end
    end
    return nil
end

local function shouldHideInvalidBait()
    local options = SandboxVars and SandboxVars.ShelterHoldBeehive
    return options and options.HideInvalidBaitHiveBaits == true
end

local function getItemFullType(item)
    if not item then return nil end
    local ok, fullType = pcall(function()
        return item:getFullType()
    end)
    if ok then return fullType end
    return nil
end

local function getTrapDisplayName(trap)
    local trapItem = instanceItem(trap.trapType)
    if trapItem then
        return trapItem:getDisplayName()
    end
    return getText("ContextMenu_Trap")
end

local function getSubMenu(parentMenu, option)
    if not parentMenu or not option or not option.subOption then return nil end
    return parentMenu:getSubMenu(option.subOption)
end

local function findVanillaBaitMenu(context, trap)
    -- B42.13+ groups trap actions below a top-level option named after the trap.
    local trapOption = context:getOptionFromName(getTrapDisplayName(trap))
    local trapMenu = getSubMenu(context, trapOption)
    if trapMenu then
        local baitOption = trapMenu:getOptionFromName(getText("ContextMenu_Add_Bait"))
        return trapMenu, baitOption, getSubMenu(trapMenu, baitOption)
    end

    -- B42.12 keeps Add Bait directly on the world context menu.
    local baitOption = context:getOptionFromName(getText("ContextMenu_Add_Bait"))
    return context, baitOption, getSubMenu(context, baitOption)
end

local function createBaitMenu(parentMenu, worldobjects)
    local baitOption = parentMenu:addOption(getText("ContextMenu_Add_Bait"), worldobjects, nil)
    local baitMenu = ISContextMenu:getNew(parentMenu)
    parentMenu:addSubMenu(baitOption, baitMenu)
    return baitOption, baitMenu
end

local function removeInvalidVanillaBaits(baitMenu)
    if not baitMenu then return end

    -- Vanilla deliberately allows many normal foods to be inserted into traps even
    -- when they cannot catch this trap's animal. This optional filter only changes
    -- Hold.BaitHive and leaves every vanilla/other-mod trap untouched.
    for i = #baitMenu.options, 1, -1 do
        local option = baitMenu.options[i]
        local fullType = getItemFullType(option and option.param1)
        if fullType and not VALID_BAIT_HIVE_BAITS[fullType] then
            baitMenu:removeOptionByName(option.name)
        end
    end
end

local function baitMenuHasItem(baitMenu, fullType)
    if not baitMenu then return false end
    for _, option in ipairs(baitMenu.options) do
        if getItemFullType(option.param1) == fullType then
            return true
        end
    end
    return false
end

local function addHoneyBait(player, bait, trap)
    if not luautils.walkAdj(player, trap:getSquare()) then
        return
    end
    ISInventoryPaneContextMenu.transferIfNeeded(player, bait)
    ISTimedActionQueue.add(ISAddBaitAction:new(player, bait, trap))
end

local function addWaxBait(player, bait, trap)
    if not luautils.walkAdj(player, trap:getSquare()) then
        return
    end
    ISInventoryPaneContextMenu.transferIfNeeded(player, bait)
    ISTimedActionQueue.add(Hold_AddBaitHiveWaxAction:new(player, bait, trap))
end

local function addSpecialBaits(baitMenu, player, trap, honey, beeswax)
    if honey and not baitMenuHasItem(baitMenu, "Base.Honey") then
        local honeyOption = baitMenu:addOption(honey:getDisplayName(), player, addHoneyBait, honey, trap)
        honeyOption.iconTexture = honey:getTex()
    end

    if beeswax and not baitMenuHasItem(baitMenu, "Hold.Beeswax") then
        local waxOption = baitMenu:addOption(beeswax:getDisplayName(), player, addWaxBait, beeswax, trap)
        waxOption.iconTexture = beeswax:getTex()
    end
end

local function onFillWorldObjectContextMenu(playerNum, context, worldobjects)
    local trap = getBaitHive(worldobjects)
    if not trap or trap.bait or (trap.animal and trap.animal.type) then
        return
    end

    local player = getSpecificPlayer(playerNum)
    if not player then return end

    local inventory = player:getInventory()
    local honey = inventory:getFirstTypeRecurse("Honey")
    local beeswax = inventory:getFirstTypeRecurse("Beeswax")

    local parentMenu, baitOption, baitMenu = findVanillaBaitMenu(context, trap)

    if baitMenu and shouldHideInvalidBait() then
        removeInvalidVanillaBaits(baitMenu)
    end

    if (honey or beeswax) and not baitMenu then
        baitOption, baitMenu = createBaitMenu(parentMenu, worldobjects)
    end

    if baitMenu then
        addSpecialBaits(baitMenu, player, trap, honey, beeswax)

        -- If filtering removed every vanilla entry and there are no supported baits
        -- available, remove the now-empty Add Bait entry as well.
        if #baitMenu.options == 0 and baitOption then
            parentMenu:removeOptionByName(baitOption.name)
        end
    end
end

Events.OnFillWorldObjectContextMenu.Add(onFillWorldObjectContextMenu)
