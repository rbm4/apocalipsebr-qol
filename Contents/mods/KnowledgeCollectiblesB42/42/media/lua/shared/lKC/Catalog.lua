KC = KC or {}
KC.skills = {
    Fitness = "Physical",
    Strength = "Physical",
    Sprinting = "Agility",
    Lightfoot = "Agility",
    Nimble = "Agility",
    Sneak = "Agility",
    Axe = "Melee",
    Blunt = "Melee",
    SmallBlunt = "Melee",
    LongBlade = "Melee",
    SmallBlade = "Melee",
    Spear = "Melee",
    Maintenance = "Melee",
    Aiming = "Firearm",
    Reloading = "Firearm",
    Woodwork = "Crafting",
    Cooking = "Crafting",
    Electricity = "Crafting",
    Mechanics = "Crafting",
    MetalWelding = "Crafting",
    Blacksmith = "Crafting",
    Melting = "Crafting",
    Tailoring = "Crafting",
    Masonry = "Crafting",
    Pottery = "Crafting",
    Carving = "Crafting",
    Glassmaking = "Crafting",
    FlintKnapping = "Crafting",
    Farming = "Farming",
    Husbandry = "Farming",
    Butchering = "Farming",
    Fishing = "Survival",
    Trapping = "Survival",
    PlantScavenging = "Survival",
    Tracking = "Survival",
    Doctor = "Survival",
    Swimming = "Physical",
    Art = "Lifestyle",
    Cleaning = "Lifestyle",
    Dancing = "Lifestyle",
    Meditation = "Lifestyle",
    Music = "Lifestyle",
    Side_L = "Medical",
    Side_R = "Medical",
    ProstFamiliarity = "Medical",
    MartialArts = "Melee",
}

-- Keep tier indexes stable for existing item IDs and sandbox spawn weights.
local tiers = {
    {amount = 5, level = 0, rarity = "Common", icon = "Newspaper"},
    {amount = 10, level = 0, rarity = "Common", icon = "Newspaper"},
    {amount = 25, level = 0, rarity = "Common", icon = "Newspaper"},
    {amount = 50, level = 0, rarity = "Common", icon = "Newspaper"},
    {amount = 75, level = 0, rarity = "Uncommon", icon = "Magazine"},
    {amount = 100, level = 0, rarity = "Uncommon", icon = "Magazine"},
    {amount = 150, level = 4, rarity = "Uncommon", icon = "Magazine"},
    {amount = 250, level = 4, rarity = "Rare", icon = "Notebook"},
    {amount = 350, level = 4, rarity = "Rare", icon = "Notebook"},
    {amount = 500, level = 6, rarity = "Rare", icon = "Notebook"},
    {amount = 750, level = 6, rarity = "Epic", icon = "Notebook"},
    {amount = 1000, level = 6, rarity = "Epic", icon = "Notebook"},
    {amount = 1250, level = 8, rarity = "Epic", icon = "Notebook"},
    {amount = 1500, level = 8, rarity = "Legendary", icon = "Book"},
    {amount = 1750, level = 8, rarity = "Legendary", icon = "Book"},
    {amount = 2000, level = 8, rarity = "Exceptional", icon = "Book"},
}

local function addDocuments(skill, category)
    for index, tier in ipairs(tiers) do
        local id = string.format("KnowledgeCollectibles.%s_XP%02d", skill, index)
        KC.items[id] = {
            skill = skill, category = category, tier = index,
            amount = tier.amount, level = tier.level, rarity = tier.rarity, icon = tier.icon,
        }
    end
end

KC.items = {}
for skill, category in pairs(KC.skills) do
    addDocuments(skill, category)
end
addDocuments("Universal", "Special")
addDocuments("Random", "Special")

KC.locations = {
  ["Library"] = "library,bookstore,bookshop,school,classroom",
  ["Medical"] = "medical,hospital,clinic,pharmacy",
  ["Industrial"] = "factory,warehouse,workshop,garage,mechanic",
  ["Rural"] = "farm,barn,stable",
  ["Food"] = "kitchen,restaurant,diner",
  ["Police"] = "police,armory,gunstore",
  ["Fitness"] = "gym,fitness",
  ["Outdoor"] = "camp,hunting,fishing",
  ["Residential"] = "livingroom,bedroom,house",
  ["Other"] = "",
}
