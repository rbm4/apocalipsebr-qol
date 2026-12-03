HoldBeehiveEnvironment = HoldBeehiveEnvironment or {}

local function getOptions()
    return SandboxVars and SandboxVars.ShelterHoldBeehive or nil
end

local function getNumber(name, fallback)
    local options = getOptions()
    local value = options and tonumber(options[name]) or nil
    if value == nil then return fallback end
    return value
end

function HoldBeehiveEnvironment.getLocalTemperature(square)
    local climate = getClimateManager()
    if square then
        return climate:getAirTemperatureForSquare(square)
    end
    return climate:getTemperature()
end

function HoldBeehiveEnvironment.getTemperatureRange(beeType)
    if beeType == "Zombee" then
        return nil, nil
    end

    local minTemp, maxTemp
    if beeType == "Bumblebee" then
        minTemp = getNumber("BumblebeeMinTemperature", 5)
        maxTemp = getNumber("BumblebeeMaxTemperature", 35)
    else
        minTemp = getNumber("HoneybeeMinTemperature", 12)
        maxTemp = getNumber("HoneybeeMaxTemperature", 32)
    end

    if minTemp > maxTemp then
        minTemp, maxTemp = maxTemp, minTemp
    end
    return minTemp, maxTemp
end

function HoldBeehiveEnvironment.isTemperatureGood(beeType, temperature)
    if beeType == "Zombee" then return true end
    local minTemp, maxTemp = HoldBeehiveEnvironment.getTemperatureRange(beeType)
    return temperature >= minTemp and temperature <= maxTemp
end

function HoldBeehiveEnvironment.getTemperatureState(beeType, temperature)
    if beeType == "Zombee" then return "Good" end
    local minTemp, maxTemp = HoldBeehiveEnvironment.getTemperatureRange(beeType)
    if temperature < minTemp then return "Cold" end
    if temperature > maxTemp then return "Hot" end
    return "Good"
end

function HoldBeehiveEnvironment.getProductionSpeedMultiplier()
    return math.max(0, getNumber("HoneyProductionSpeedMultiplier", 1.0))
end

function HoldBeehiveEnvironment.getPlantBoostRadius()
    return math.max(0, math.floor(getNumber("PlantGrowthBoostRadius", 2)))
end

function HoldBeehiveEnvironment.getPlantBoostAreaSize()
    local radius = HoldBeehiveEnvironment.getPlantBoostRadius()
    return radius * 2 + 1
end

function HoldBeehiveEnvironment.getForagingAbundanceMultiplier()
    return math.max(0, getNumber("BeeForagingAbundanceMultiplier", 1.0))
end

return HoldBeehiveEnvironment
