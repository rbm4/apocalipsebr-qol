-- ============================================================
--  SellAndShop | client/SellSystem.lua (Clean Text Edition)
-- ============================================================

if isServer() then return end

SellAndShop        = SellAndShop or {}
SellAndShop.Points = 0

-- Das ist der Code, der die Text-Benachrichtigung uber dem Charakter aktiviert.
function SellAndShop.notify(text, isSuccess)
    local playerObj = getPlayer()
    if playerObj and not playerObj:isDead() then
        playerObj:setHaloNote(text)
    end
end

local function onGameStart()
    sendClientCommand("SellAndShop", "GetPoints", {})
end
Events.OnGameStart.Add(onGameStart)

local function onServerCommand(module, command, args)
    if module ~= "SellAndShop" then return end
    if not args then args = {} end

    if command == "AdminReplyPoints" and SellShopAdminPanel and SellShopAdminPanel.instance then
        local selectedPlayer = SellShopAdminPanel.instance.playerSelect:getSelectedText()
        if args.username and args.username == selectedPlayer then
            local pts = tonumber(args.points) or 0
            SellShopAdminPanel.instance.balanceLabel:setName("Pontos Z na conta: " .. tostring(pts))
        end
    end

    if args.points ~= nil then
        SellAndShop.Points = tonumber(args.points) or 0
        local playerObj = getPlayer()
        if playerObj then
            playerObj:getModData().SAS_Points = SellAndShop.Points
        end
        if SellAndShop.ShopWindow and SellAndShop.ShopWindow:isVisible() then
            SellAndShop.ShopWindow:refreshPoints()
        end
    end

    if command == "SellResult" then
        if args.success then
            -- Sound abspielen beim erfolgreichen Verkauf
            local playerObj = getPlayer()
            if playerObj then
                local square = playerObj:getSquare()
                 if square then
                    pcall(function()
                         playerObj:playSound("Shop_Purchase")
                    end)                   
                end
            end

            local displayName = tostring(args.itemName or args.fullType or "Item")
            local sold = tonumber(args.sold) or 1
            local earned = tonumber(args.earned) or 0
            if SellAndShop.notify then
                SellAndShop.notify("Vendido: " .. displayName .. " x" .. tostring(sold) .. " (+" .. tostring(earned) .. " Pts.)", true)
            end
        else
            if args.reason and SellAndShop.notify then
                SellAndShop.notify(args.reason, false)
            end
        end
    end

    if command == "BuyResult" then
        if args.success then
            -- Sound abspielen beim erfolgreichen Kauf
            local playerObj = getPlayer()
            if playerObj then
                local square = playerObj:getSquare()
                if square then
                    pcall(function()
                        playerObj:playSound("Shop_Purchase")
                    end)
                end
            end

            if args.itemName and SellAndShop.notify then
                SellAndShop.notify("Comprado: " .. tostring(args.itemName), true)
            end
        else
            if args.reason and SellAndShop.notify then
                SellAndShop.notify(args.reason, false)
            end
        end
    end
end
Events.OnServerCommand.Add(onServerCommand)

local function doClientSellItem(fulltype, amount)
    if not fulltype then return end
    sendClientCommand("SellAndShop", "SellItem", {
        fullType = fulltype,
        amount   = amount or 1
    })
end

local function addSellOption(context, label, fullType, amount, tooltipText)
    local option = context:addOption(label, nil, function()
        doClientSellItem(fullType, amount)
    end)

    if ISToolTip and ISToolTip.new and tooltipText then
        local tooltip = ISToolTip:new()
        tooltip:initialise()
        tooltip:setVisible(false)
        tooltip.description = tooltipText
        option.toolTip = tooltip
    end

    return option
end

local function onInventoryContext(playerNum, context, items)
    if playerNum ~= 0 then return end

    local item = nil
    if items then
        for _, v in ipairs(items) do
            if type(v) == "table" and v.items and v.items[1] then
                item = v.items[1]
            elseif instanceof(v, "InventoryItem") then
                item = v
            end
            if item then break end
        end
    end

    if item and not item:isEquipped() and SellAndShop.SellPrices then
        local fullType = item:getFullType()
        if SellAndShop.SellPrices[fullType] then
            local price = SellAndShop.SellPrices[fullType]
            local playerObj = getPlayer()
            local playerInv = playerObj and playerObj:getInventory() or nil
            local itemCount = playerInv and playerInv:getCountTypeRecurse(fullType) or 1

            -- Das ist der Code, der die 1/5/Alle-Verkaufsoptionen im Kontextmenu aktiviert.
            local onePoints = price
            local fivePoints = price * 5
            local allPoints = price * itemCount

            addSellOption(
                context,
                "Vender 1 (+" .. tostring(onePoints) .. " Pontos Z)",
                fullType,
                1,
                "Ao vender 1x " .. tostring(fullType) .. ", voce ganha +" .. tostring(onePoints) .. " pontos."
            )

            if itemCount >= 5 then
                addSellOption(
                    context,
                    "Vender 5 (+" .. tostring(fivePoints) .. " Pontos Z)",
                    fullType,
                    5,
                    "Ao vender 5x " .. tostring(fullType) .. " de uma vez, voce ganha +" .. tostring(fivePoints) .. " pontos."
                )
            end

            addSellOption(
                context,
                "Vender tudo (" .. tostring(itemCount) .. ") (+" .. tostring(allPoints) .. " Pontos Z)",
                fullType,
                itemCount,
                "Ao vender todos os " .. tostring(itemCount) .. "x " .. tostring(fullType) .. ", voce ganha +" .. tostring(allPoints) .. " pontos."
            )
        end
    end
end
Events.OnFillInventoryObjectContextMenu.Add(onInventoryContext)

local function onWorldContext(playerNum, context, worldObjects, test)
    if playerNum ~= 0 or test then return end

    local playerObj = getPlayer()
    if playerObj and playerObj:getModData() and playerObj:getModData().SAS_Points then
        SellAndShop.Points = playerObj:getModData().SAS_Points
    end

    context:addOption("Abrir Loja  [" .. tostring(SellAndShop.Points) .. " Pontos Z]", nil, SellAndShop.toggleShop)
end
Events.OnFillWorldObjectContextMenu.Add(onWorldContext)

local function onKeyPressed(key)
    if key == 80 or key == 25 then
        local playerObj = getPlayer()
        if playerObj and not playerObj:isDead() then
            SellAndShop.toggleShop()
        end
    end
end
Events.OnKeyPressed.Add(onKeyPressed)

-- ============================================================
--  Uberarbeitete Toggle-Funktion mit erzwungenem UI-Refresh
-- ============================================================
function SellAndShop.toggleShop()
    local win = SellAndShop.ShopWindow
    if not win then return end

    if win:isVisible() then
        win:setVisible(false)
        win:removeFromUIManager()
    else
        -- 1. Frische Punkte beim Server anfordern (asynchron fur Folgebefehle)
        sendClientCommand("SellAndShop", "GetPoints", {})

        -- 2. Sofort die synchronisierten Charakter-Daten auslesen
        local playerObj = getPlayer()
        if playerObj and playerObj:getModData() and playerObj:getModData().SAS_Points then
            SellAndShop.Points = playerObj:getModData().SAS_Points
        end

        -- 3. Shop anzeigen
        win:setVisible(true)
        win:addToUIManager()

        -- 4. Punkte-Anzeige im UI sofort aktualisieren
        if win.refreshPoints then
            win:refreshPoints()
        end
    end
end
