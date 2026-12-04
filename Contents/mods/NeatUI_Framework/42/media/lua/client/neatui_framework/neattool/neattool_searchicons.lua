-- Shared search action textures used by the Neat Crafting and Neat Building UIs.
-- The source icons are distributed unchanged in NeatUI Framework; no mod-specific variants.
NeatTool = NeatTool or {}

local SearchIcons = NeatTool.SearchIcons or {}
NeatTool.SearchIcons = SearchIcons

local ICON_PATHS = {
    RecipeName = "media/ui/NeatUI/Search/neat_recipe_name.png",
    InputName = "media/ui/NeatUI/Search/neat_input_items.png",
    OutputName = "media/ui/NeatUI/Search/neat_output_items.png",
}

function SearchIcons.getTexture(mode)
    local path = ICON_PATHS[mode]
    if not path then return nil end
    -- Use the game's texture cache; a missing texture can be retried after UI load.
    return getTexture(path)
end

return SearchIcons
