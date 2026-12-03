-- Display server-authoritative beeswax-maintenance results only to the player.
local function onBeeswaxMaintenanceCommand(module, command, args)
    if module ~= "ShelterHoldBeehive" or command ~= "WaxMaintenanceResult" then return end
    if not args or args.succeeded == nil then return end

    local player = nil
    for index = 0, 3 do
        local candidate = getSpecificPlayer(index)
        if candidate and candidate:getOnlineID() == args.playerOnlineID then
            player = candidate
            break
        end
    end
    if not player then return end

    local key = args.succeeded and "IGUI_Hold_BeeswaxMaintenanceSuccess"
        or "IGUI_Hold_BeeswaxMaintenanceFailure"
    if HaloTextHelper then
        HaloTextHelper.addText(player, getText(key))
    end
end

Events.OnServerCommand.Add(onBeeswaxMaintenanceCommand)
