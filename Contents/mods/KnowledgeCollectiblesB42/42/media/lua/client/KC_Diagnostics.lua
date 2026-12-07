require "lKC/Core"
function KC.diagnostics()
    local missing=0
    for id in pairs(KC.skills) do
        if not KC.perk(id) then print("[KC] missing perk "..id);missing=missing+1 end
    end
    local sm=getScriptManager()
    local fallback=nil
    for _,id in ipairs({"Base.Book","Base.Notebook","Base.Magazine","Base.Newspaper"}) do
        local source=sm:FindItem(id)
        if source then
            local icon=source:getIcon()
            if icon and getTexture("Item_"..icon) then fallback=icon;break end
        end
    end
    local fixed=0
    for name,d in pairs(KC.items) do
        local item=sm:FindItem(name)
        if not item then print("[KC] missing script "..name);missing=missing+1
        elseif not getTexture("Item_"..d.icon) then
            if fallback then item:setIcon(fallback);fixed=fixed+1
            else print("[KC] missing texture "..d.icon);missing=missing+1 end
        end
    end
    print("[KC] diagnostics missing="..missing.." fallback="..fixed)
end
Events.OnGameStart.Add(KC.diagnostics)
