-- One read-only export after startup to <server cache>/mod_storage/apocalisebr_pack/.
-- Columns are tab-separated. Creation costs and grants are for manual store review.
if not isServer() then return end

local function sortedList(list)
    local values = {}
    for index = 0, list:size() - 1 do
        values[#values + 1] = tostring(list:get(index))
    end
    table.sort(values)
    return table.concat(values, ";")
end

local function tabSeparated(fields)
    for index = 1, #fields do
        fields[index] = tostring(fields[index]):gsub("[\t\r\n]", " ")
    end
    return table.concat(fields, "\t")
end

local function buildReport()
    local rows = {}
    local definedTraits = {}
    local traits = CharacterTraitDefinition.getTraits()
    for index = 0, traits:size() - 1 do
        local trait = traits:get(index)
        local id = tostring(trait:getType())
        definedTraits[id] = true
        rows[#rows + 1] = tabSeparated({
            "trait", id, trait:getUIName() or "", trait:getCost(), trait:isFree(),
            trait:isDisabledInMultiplayer(), sortedList(trait:getMutuallyExclusiveTraits()),
            sortedList(trait:getGrantedTraits()), sortedList(trait:getGrantedRecipes()),
        })
    end

    local registeredTraits = Registries.CHARACTER_TRAIT:values()
    for index = 0, registeredTraits:size() - 1 do
        local id = tostring(registeredTraits:get(index))
        if not definedTraits[id] then
            rows[#rows + 1] = tabSeparated({ "registry_only", id, "", "", "", "", "", "", "" })
        end
    end

    local professions = CharacterProfessionDefinition.getProfessions()
    for index = 0, professions:size() - 1 do
        local profession = professions:get(index)
        rows[#rows + 1] = tabSeparated({
            "profession", profession:getType(), profession:getUIName() or "", profession:getCost(),
            "", "", "", sortedList(profession:getGrantedTraits()),
            sortedList(profession:getGrantedRecipes()),
        })
    end

    table.sort(rows)
    table.insert(rows, 1, "kind\tid\tlabel\tcreation_cost\tprofession_only\tdisabled_in_multiplayer"
        .. "\tconflicts\tgranted_traits\tgranted_recipes")
    return table.concat(rows, "\n") .. "\n", traits:size(), professions:size()
end

local function exportTraits()
    local report, traitCount, professionCount = buildReport()
    local serverName = getServerName():gsub("[^%w_%-]", "_")
    local filename = "trait-diagnostics-" .. serverName .. ".txt"
    local path = "mod_storage/apocalisebr_pack/" .. filename
    local writer = getModStorage():writer(filename)
    if not writer then
        error("Could not open " .. path)
    end
    local ok, failure = pcall(function() writer:write(report) end)
    writer:close()
    if not ok then error(failure) end
    print("[ApocBR/TraitDiagnostics] Exported " .. traitCount .. " trait definitions and "
        .. professionCount .. " professions to " .. path)
end

local function exportAfterStartup()
    Events.OnTickEvenPaused.Remove(exportAfterStartup)
    local ok, failure = pcall(exportTraits)
    if not ok then print("[ApocBR/TraitDiagnostics] Export failed: " .. tostring(failure)) end
end

Events.OnServerStarted.Add(function()
    Events.OnTickEvenPaused.Add(exportAfterStartup)
end)
