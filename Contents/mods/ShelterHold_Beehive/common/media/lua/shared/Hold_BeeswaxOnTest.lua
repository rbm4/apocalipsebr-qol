-- Shared OnTest callback for the beeswax maintenance recipe.
-- B42 calls OnTest for every candidate ingredient, not just the maintained item.
Hold_CraftRecipeCode = Hold_CraftRecipeCode or {}
Hold_CraftRecipeCode.OnTest = Hold_CraftRecipeCode.OnTest or {}

function Hold_CraftRecipeCode.OnTest.MaintenanceWeapon(item, character)
    if not item then return false end

    -- The tags mirror vanilla glue/tape fixing, which affects general Condition
    -- (handle Condition on composite weapons), never HeadCondition or sharpness.
    local repairable = item:hasTag(ItemTag.REPAIR_WITH_GLUE)
        or item:hasTag(ItemTag.REPAIR_WITH_TAPE)
    if repairable then
        return item:getHaveBeenRepaired() > 0
    end

    -- Do not reject beeswax or fire starters: vanilla tests each ingredient.
    return true
end
