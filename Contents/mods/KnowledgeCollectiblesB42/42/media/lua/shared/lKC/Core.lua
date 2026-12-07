require "lKC/Catalog"
function KC.option(k, fallback)
    local s = SandboxVars and SandboxVars.KC
    if s and s[k] ~= nil then return s[k] end
    return fallback
end
function KC.weight(k, fallback)
    if not KC.option(k.."Enabled", true) then return 0 end
    return math.max(0.01, math.min(100, tonumber(KC.option(k,fallback or 100)) or 0.01))/100
end
function KC.perk(id)
    if type(id) ~= "string" or not KC.skills[id] then return nil end
    local perk = Perks.FromString(id)
    if perk and perk ~= Perks.None and perk ~= Perks.MAX and perk:getXp10() > 0 then
        return perk
    end
end

local physicalByCategory = {
    Melee = "Strength",
    Firearm = "Nimble",
    Crafting = "Nimble",
    Farming = "Strength",
    Survival = "Fitness",
    Lifestyle = "Nimble",
    Medical = "Nimble",
}
local physicalBySkill = {Doctor = "Nimble", Dancing = "Fitness", Meditation = "Fitness"}

function KC.requirement(document, perk)
    if document.level == 4 then
        local id = perk:getId()
        local physical = physicalBySkill[id] or physicalByCategory[KC.skills[id]]
        if physical then return KC.perk(physical) end
    end
    return perk
end

function KC.masteryAPI(perk)
    local bt = BeyondTen
    if bt and bt.AddRecoveredXP and bt.IsTrainablePerk and bt.IsTrainablePerk(perk) then
        return bt
    end
end

function KC.canStudy(player, document, perk)
    if not perk then return false end
    if document.level > 0 and player:getPerkLevel(KC.requirement(document, perk)) < document.level then return false end
    local level = player:getPerkLevel(perk)
    if level < 10 then return true end
    local bt = KC.masteryAPI(perk)
    return bt and bt.GetEffectiveLevel(player, perk) < bt.MAX_LEVEL
end

function KC.resultText(ok, amount)
    if not ok then return getText("ContextMenu_KC_Rejected") end
    if amount <= 0 then return getText("ContextMenu_KC_Queued") end
    return getText("ContextMenu_KC_Result", tostring(tonumber(string.format("%.2f", amount))))
end
function KC.find(player,id)
    if type(id)~="number" or id~=math.floor(id) then return nil end
    return player:getInventory():getItemWithIDRecursiv(id)
end
function KC.duration()
    return math.max(5,math.min(180,tonumber(KC.option("Seconds",12)) or 12))*1000
end
function KC.roll(pool, unit)
    local total=0
    for _,v in ipairs(pool) do total=total+v.weight end
    if total<=0 then return nil end
    local roll=unit*total
    for _,v in ipairs(pool) do
        roll=roll-v.weight
        if roll<0 then return v.id end
    end
    return pool[#pool].id
end
function KC.location(room)
    room=string.lower(tostring(room or ""))
    for k,patterns in pairs(KC.locations) do
        for p in string.gmatch(patterns,"[^,]+") do
            if string.find(room,p,1,true) then return k end
        end
    end
    return "Other"
end
local affinity={Library={},Medical={Doctor=true,Medical=true},Industrial={Crafting=true},Rural={Farming=true},Food={Cooking=true,Butchering=true},Police={Firearm=true,Melee=true},Fitness={Physical=true,Agility=true},Outdoor={Survival=true,Swimming=true},Residential={},Other={}}
local rarityDefaults={Common=100,Uncommon=50,Rare=30,Epic=20,Legendary=10,Exceptional=1}
function KC.pool(loc)
    local pool={}
    for id,d in pairs(KC.items) do
        if KC.perk(d.skill) or d.category=="Special" then
            local w=KC.weight("Category_"..d.category)*KC.weight("Skill_"..d.skill)*KC.weight("Rarity_"..d.rarity,rarityDefaults[d.rarity])*KC.weight("XP_"..d.tier)
            local a=affinity[loc] or {}
            if a[d.skill] or a[d.category] then w=w*4 end
            if w>0 then pool[#pool+1]={id=id,weight=w} end
        end
    end
    return pool
end
function KC.available(player, document)
    local list={}
    for id in pairs(KC.skills) do
        local perk=KC.perk(id)
        if KC.canStudy(player, document, perk) then list[#list+1]=id end
    end
    table.sort(list)
    return list
end
