local bigTrailerZones = require "metazones/TSARBigTrailerZones"

Events.OnLoadMapZones.Add(function()
    local world = getWorld()
    for _, zone in ipairs(bigTrailerZones) do
        local vehicleZone = world:registerVehiclesZone(
            zone.name, zone.type, zone.x, zone.y, zone.z, zone.width, zone.height, zone.properties
        )
        if vehicleZone == nil then
            world:registerZone(zone.name, zone.type, zone.x, zone.y, zone.z, zone.width, zone.height)
        end
    end
    world:checkVehiclesZones()
end)
