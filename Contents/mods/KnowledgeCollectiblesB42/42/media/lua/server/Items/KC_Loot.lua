require "Items/ProceduralDistributions"
require "lKC/Core"
-- Native loot registration. Do not also generate via OnFillContainer.
local patterns={
    {"Library","bookstore,library,school,bookshop,bookshelf,book"},
    {"Medical","medical,hospital,clinic,pharmacy"},
    {"Industrial","mechanic,garage,tool,industrial,warehouse,workshop"},
    {"Rural","farm,barn,stable"},
    {"Food","kitchen,restaurant,diner"},
    {"Police","police,gunstore,armory"},
    {"Fitness","gym,fitness,sport"},
    {"Outdoor","camp,hunting,fishing"},
    {"Residential","livingroom,bedroom,house,desk,office,mail"}
}
local function location(name)
    name=string.lower(name)
    for _,v in ipairs(patterns) do
        for word in string.gmatch(v[2],"[^,]+") do
            if string.find(name,word,1,true) then return v[1] end
        end
    end
    return "Other"
end
local function eligible(name,dist)
    if type(dist)~="table" or type(dist.items)~="table" or (tonumber(dist.rolls) or 0)<=0 then return false end
    local lower=string.lower(name)
    for _,excluded in ipairs({"zombie","corpse","bag","purse","backpack","vehicle","glovebox","trunk"}) do
        if string.find(lower,excluded,1,true) then return false end
    end
    -- Restrict to lists already containing vanilla reading material.
    for i=1,#dist.items,2 do
        local id=tostring(dist.items[i]):gsub("^Base%.","")
        if id=="Book" or id=="Notebook" or id=="Magazine" or id=="Newspaper" or id=="SheetPaper" or id=="OfficialDocument" or id=="Notepad" or id:match("^Book[A-Z]") or id:match("^Magazine[A-Z]") or id:match("^Newspaper[A-Z]") then
            return true
        end
    end
    return false
end
function KC.registerLoot()
    local lists=ProceduralDistributions and ProceduralDistributions.list
    if not lists then print("[KC] procedural lists unavailable"); return end
    local pools={}
    local count,entries=0,0
    for name,dist in pairs(lists) do
        if type(name)=="string" and type(dist)=="table" and type(dist.items)=="table" then
            -- Idempotent; preserve all other mods and vanilla entries.
            for i=#dist.items-1,1,-2 do
                if KC.items[dist.items[i]] then table.remove(dist.items,i+1);table.remove(dist.items,i) end
            end
            if eligible(name,dist) then
                local loc=location(name)
                local budget=KC.weight("Global",0.01)*100*KC.weight("Location_"..loc)
                if budget>0 then
                    if not pools[loc] then pools[loc]=KC.pool(loc) end
                    local pool=pools[loc]
                    local total=0
                    for _,v in ipairs(pool) do total=total+v.weight end
                    if total>0 then
                        local perRoll=budget/math.max(1,tonumber(dist.rolls) or 1)
                        for _,v in ipairs(pool) do
                            table.insert(dist.items,v.id)
                            table.insert(dist.items,perRoll*v.weight/total)
                            entries=entries+1
                        end
                        count=count+1
                    end
                end
            end
        end
    end
    print("[KC] native loot: "..count.." lists, "..entries.." entries")
end
Events.OnPostDistributionMerge.Add(KC.registerLoot)
