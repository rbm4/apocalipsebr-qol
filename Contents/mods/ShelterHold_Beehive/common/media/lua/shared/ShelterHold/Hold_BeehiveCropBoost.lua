HoldBeehiveCropBoost = HoldBeehiveCropBoost or {}

local function isTrue(value)
    return value == true or value == "true"
end

-- Keep crop eligibility identical on the authoritative server and in the client UI.
-- Crops that are already harvestable or seed-bearing are intentionally excluded.
function HoldBeehiveCropBoost.isEligibleCrop(crop)
    return crop ~= nil
        and crop.nextGrowing ~= nil
        and not isTrue(crop.hasVegetable)
        and not isTrue(crop.hasSeed)
end

return HoldBeehiveCropBoost
