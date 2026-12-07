require "lKC/Core"
if isClient() then return end
if KC.authorityLoaded then return end
KC.authorityLoaded=true
local pending={}
local function log(p,msg)
    if KC.option("Log",true) then
        local line=tostring(p and p:getUsername() or "world").." "..msg
        print("[KnowledgeCollectibles] "..line)
        if writeLog then writeLog("KnowledgeCollectibles",line) end
    end
end
local function reply(p,ok,amount)
    if isServer() then sendServerCommand(p,"KC","result",{ok=ok,amount=amount or 0})
    elseif p then p:Say(KC.resultText(ok, amount)) end
end
local function ledger()
    local d=ModData.getOrCreate("KC_Consumed_v1")
    d.used=d.used or {}
    return d.used
end
local function key(item) return tostring(item:getID())..":"..item:getFullType() end
local function validate(p,id)
    if not p or p:isDead() then return end
    local item=KC.find(p,id)
    if not item then return end
    local d=KC.items[item:getFullType()]
    if not d or ledger()[key(item)] then return end
    return item,d
end
-- Match the XP Boost percentages displayed by the B42 Skills panel.
local traitBoosts = {[1] = 0.75, [2] = 1, [3] = 1.25}
local function awardXP(player, perk, base)
    local xp = player:getXp()
    local bt = KC.masteryAPI(perk)
    local ranks = bt and bt.GetMasteryRanks(player, perk) or 0
    local traitBoost = traitBoosts[xp:getPerkBoost(perk)] or 0
    local bookMultiplier = math.max(1, xp:getMultiplier(perk))
    local amount = base * (1 + traitBoost) * bookMultiplier * (1 + 0.05 * ranks)
    if bt then return bt.AddRecoveredXP(player, perk, amount) end

    local before = xp:getXP(perk)
    local grant = math.min(amount, perk:getTotalXpForLevel(10) - before)
    if grant <= 0 then return 0 end
    addXpNoMultiplier(player, perk, grant)
    return math.max(0, xp:getXP(perk) - before)
end

local function playerKey(p) return tostring(p:getUsername())..":"..tostring(p:getOnlineID()) end
function KC.serverCommand(p,command,args)
    if not p or type(args)~="table" then return end
    local pk=playerKey(p)
    if command=="cancel" then if pending[pk] and pending[pk].id==args.id then pending[pk]=nil end; return end
    if command=="begin" then
        local now=getTimestampMs()
        if pending[pk] and now-pending[pk].start<KC.duration()+30000 then return end
        local item,d=validate(p,args.id)
        if not item then reply(p,false); return end
        local target=d.skill
        if target=="Universal" then target=args.skill
        elseif target=="Random" then
            local list=KC.available(p,d)
            if #list==0 then reply(p,false);return end
            target=list[ZombRand(#list)+1]
        end
        local perk=KC.perk(target)
        if not KC.canStudy(p,d,perk) then reply(p,false); return end
        pending[pk]={id=args.id,full=item:getFullType(),target=target,start=now,x=p:getX(),y=p:getY(),z=p:getZ(),player=p}
        return
    end
    if command~="finish" then return end
    local s=pending[pk]
    pending[pk]=nil
    if not s or s.player~=p or s.id~=args.id then reply(p,false);return end
    local elapsed=getTimestampMs()-s.start
    if elapsed<KC.duration() or elapsed>KC.duration()+30000 or math.abs(p:getX()-s.x)>0.7 or math.abs(p:getY()-s.y)>0.7 or p:getZ()~=s.z then reply(p,false);return end
    local item,d=validate(p,s.id)
    local perk=KC.perk(s.target)
    if not item or item:getFullType()~=s.full or not KC.canStudy(p,d,perk) then reply(p,false);return end
    if p:isAsleep() or (perk == Perks.Fitness and p:getPerkLevel(perk) < 10 and not p:getNutrition():canAddFitnessXp()) then
        reply(p,false)
        return
    end

    local used=ledger()
    local k=key(item)
    used[k]=true -- reserve before issuing XP; fail closed on error
    local ok,applied=pcall(awardXP,p,perk,d.amount)
    if not ok then log(p,"ERROR reserved "..k.." "..tostring(applied));reply(p,false);return end
    if applied<=0 and not KC.masteryAPI(perk) then used[k]=nil;reply(p,false);return end
    if KC.option("Destroy",true) then
        local c=item:getContainer()
        if isServer() then sendRemoveItemFromContainer(c,item) end
        c:Remove(item)
    end
    log(p,"READ "..k.." skill="..s.target.." requested="..d.amount.." applied="..applied)
    reply(p,true,applied)
end
local function onCommand(module,command,player,args)
    if module=="KC" and player then KC.serverCommand(player,command,args) end
end
Events.OnClientCommand.Add(onCommand)
local function monitor()
    local now=getTimestampMs()
    for k,v in pairs(pending) do
        local p=v.player
        if now-v.start>KC.duration()+30000 or p:isDead() or math.abs(p:getX()-v.x)>0.7 or math.abs(p:getY()-v.y)>0.7 or p:getZ()~=v.z or not KC.find(p,v.id) then pending[k]=nil end
    end
end
Events.EveryOneMinute.Add(monitor)
