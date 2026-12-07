require "lKC/Core"
require "ISUI/ISToolTip"
require "TimedActions/ISBaseTimedAction"
require "TimedActions/ISTimedActionQueue"
if not isClient() then require "lKC/Authority" end
local function command(p,cmd,args)
    if isClient() then sendClientCommand(p,"KC",cmd,args) else KC.serverCommand(p,cmd,args) end
end
local Read=ISBaseTimedAction:derive("KCReadDocument")
function Read:isValid()
    return KC.find(self.character,self.id)==self.item and not self.character:isDead()
end
function Read:start()
    self.started=getTimestampMs()
    self:setActionAnim("Read")
    self.item:setJobType(getText("ContextMenu_KC_Read"))
    self.item:setJobDelta(0)
    command(self.character,"begin",{id=self.id,skill=self.skill})
end
function Read:update()
    self.item:setJobDelta(math.min(1,(getTimestampMs()-self.started)/KC.duration()))
    if getTimestampMs()-self.started>=KC.duration()+500 then self:forceComplete() end
    -- Server uses wall time; acceleration cannot shorten reading.
end
function Read:stop()
    self.item:setJobDelta(0)
    command(self.character,"cancel",{id=self.id})
    ISBaseTimedAction.stop(self)
end
function Read:perform()
    self.item:setJobDelta(0)
    if getTimestampMs()-self.started>=KC.duration() then command(self.character,"finish",{id=self.id}) else command(self.character,"cancel",{id=self.id}) end
    ISBaseTimedAction.perform(self)
end
function Read:getDuration() return -1 end
function Read:new(p,item,skill)
    local o=ISBaseTimedAction.new(self,p)
    o.item=item;o.id=item:getID();o.skill=skill;o.stopOnWalk=true;o.stopOnRun=true;o.maxTime=-1
    return o
end
local function read(p,item,skill) ISTimedActionQueue.add(Read:new(p,item,skill)) end
local function disableOption(option,message)
    option.notAvailable=true
    local tooltip=ISToolTip:new()
    tooltip:initialise()
    tooltip.description=message
    option.toolTip=tooltip
end
local function menu(playerNum,context,items)
    local p=getSpecificPlayer(playerNum)
    if not p then return end
    for _,entry in ipairs(items) do
        local item=entry
        if type(entry)=="table" then item=entry.items and entry.items[1] end
        if item then
            local d=KC.items[item:getFullType()]
            if d and KC.find(p,item:getID())==item then
                local label=getText("ContextMenu_KC_ReadXP",tostring(d.amount))
                if d.skill=="Universal" or d.skill=="Random" then
                    local skills=KC.available(p,d)
                    if #skills==0 then
                        disableOption(context:addOption(label,nil,nil),getText("ContextMenu_KC_NoSkill"))
                    elseif d.skill=="Universal" then
                        local option=context:addOption(label,nil,nil)
                        local sub=ISContextMenu:getNew(context)
                        context:addSubMenu(option,sub)
                        for _,id in ipairs(skills) do
                            sub:addOption(KC.perk(id):getName(),p,read,item,id)
                        end
                    else
                        context:addOption(label,p,read,item)
                    end
                else
                    local perk=KC.perk(d.skill)
                    local option=context:addOption(label,p,read,item,d.skill)
                    if not KC.canStudy(p,d,perk) then
                        local message=getText("ContextMenu_KC_NoSkill")
                        if perk then
                            local required=KC.requirement(d,perk)
                            if p:getPerkLevel(required)<d.level then
                                message=getText("ContextMenu_KC_Requires",required:getName(),tostring(d.level))
                            end
                        end
                        disableOption(option,message)
                    end
                end
                return
            end
        end
    end
end
Events.OnFillInventoryObjectContextMenu.Add(menu)
Events.OnServerCommand.Add(function(module,commandName,args)
    if module=="KC" and commandName=="result" then
        local p=getPlayer()
        if p then p:Say(KC.resultText(args.ok,args.amount)) end
    end
end)
