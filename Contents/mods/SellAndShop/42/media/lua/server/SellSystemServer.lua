-- ============================================================
--  SellAndShop | server/SellSystemServer.lua
--  Laeuft NUR auf dem Server. (Mit Datei-basierter Persistenz & Logs)
-- ============================================================

local BASE_LOG_DIR = "ShopLogs"
local DATA_DIR = "ShopData"

local function normalizePath(path)
    return tostring(path or ""):gsub("\\", "/")
end

local function pathJoin(...)
    local parts = {...}
    local out = {}
    for i = 1, #parts do
        local p = tostring(parts[i] or "")
        p = normalizePath(p):gsub("^/+", ""):gsub("/+$", "")
        if p ~= "" then
            table.insert(out, p)
        end
    end
    return table.concat(out, "/")
end

local function getParentDir(path)
    path = normalizePath(path)
    return path:match("^(.*)/[^/]+$") or ""
end

local function ensureDirectory(dir)
    dir = normalizePath(dir)
    if dir == "" then return true end

    local current = ""
    for part in dir:gmatch("[^/]+") do
        current = (current == "") and part or (current .. "/" .. part)
        pcall(createFolder, current)
    end
    return true
end

local function getNowStamp()
    if os and os.date then return os.date("%Y-%m-%d %H:%M:%S") end
    local gt = GameTime.getInstance()
    return string.format("%d-%02d-%02d %02d:00:00", gt:getYear(), gt:getMonth() + 1, gt:getDay() + 1, gt:getHour())
end

local function getTodayFolder()
    if os and os.date then return os.date("%Y-%m-%d") end
    local gt = GameTime.getInstance()
    return string.format("%d-%02d-%02d", gt:getYear(), gt:getMonth() + 1, gt:getDay() + 1)
end

local function makeSafeFileName(s)
    s = tostring(s or "unknown")
    s = s:gsub("[^%w%-%._]", "_")
    if s == "" then s = "unknown" end
    if #s > 64 then s = s:sub(1, 64) end
    return s
end

local function getPlayerSteamID(p)
    if p and p.getSteamIDString then
        local ok, v = pcall(p.getSteamIDString, p)
        if ok and v and v ~= "" then return tostring(v) end
    end
    if p and p.getSteamID then
        local ok, v = pcall(p.getSteamID, p)
        if ok and v ~= nil then return tostring(v) end
    end
    return "0"
end

local function writeLineToFile(path, line)
    path = normalizePath(path)
    ensureDirectory(getParentDir(path))
    local ok, writer = pcall(getFileWriter, path, true, true)
    if ok and writer then
        pcall(writer.write, writer, line .. "\r\n")
        pcall(writer.close, writer)
        return true
    end
    return false
end

-- ============================================================
--  Datei-basierte Punktestpeicherung (100% Neustart-Sicher)
-- ============================================================

local function getPlayerFilePath(username)
    local safeName = username:gsub("[^%w%-%._]", "_")
    return pathJoin(DATA_DIR, "Punkte_" .. safeName .. ".json")
end

local function loadPlayerPointsFile(username)
    local path = getPlayerFilePath(username)
    local ok, reader = pcall(getFileReader, path, false)
    if ok and reader then
        local lines = ""
        local line = reader:readLine()
        while line do
            lines = lines .. line
            line = reader:readLine()
        end
        pcall(reader.close, reader)

        if lines ~= "" then
            local pts = lines:match('"points":%s*(%d+)')
            if pts then return tonumber(pts) or 0 end
        end
    end
    return nil
end

local function savePlayerPointsFile(username, points)
    local path = getPlayerFilePath(username)
    ensureDirectory(getParentDir(path))
    local ok, writer = pcall(getFileWriter, path, true, false)
    if ok and writer then
        local jsonStr = string.format('{\n  "username": "%s",\n  "points": %d\n}', username, points)
        pcall(writer.write, writer, jsonStr)
        pcall(writer.close, writer)
        return true
    end
    print("[SellAndShop] SCHWERWIEGENDER FEHLER: Konnte Punktedatei nicht schreiben fuer " .. tostring(username))
    return false
end

-- ============================================================
--  Hilfsfunktionen fuer Logging
-- ============================================================

local function logPlayerBalance(player, action, details, currentBalance)
    if not player then return end

    local day = getTodayFolder()
    local username = makeSafeFileName(player:getUsername())
    local steamID = getPlayerSteamID(player)
    local stamp = getNowStamp()

    local msg = string.format(
        "[%s] [SteamID: %s] Spieler: %s | TYP: %s | %s | Kontostand: %s Z-Punkte.",
        stamp, steamID, player:getUsername(), tostring(action), tostring(details or ""), tostring(currentBalance or 0)
    )

    local targetPath = pathJoin(BASE_LOG_DIR, day, username, "Balance.log")
    writeLineToFile(targetPath, msg)
end

local function logPlayerAction(player, action, details, currentBalance, adminPlayer)
    if not player then return end

    local day = getTodayFolder()
    local username = makeSafeFileName(player:getUsername())
    local steamID = getPlayerSteamID(player)
    local stamp = getNowStamp()

    local msg = string.format("[%s] [SteamID: %s] Spieler: %s | AKTION: %s", stamp, steamID, player:getUsername(), tostring(action))
    if details and details ~= "" then msg = msg .. " | DETAILS: " .. tostring(details) end
    if adminPlayer then msg = msg .. string.format(" | (Ausgefuehrt von Admin: %s)", adminPlayer:getUsername()) end
    if currentBalance ~= nil then msg = msg .. " | Kontostand danach: " .. tostring(currentBalance) .. " Z-Punkte." end

    local targetPath = pathJoin(BASE_LOG_DIR, day, username, "Movements.log")
    writeLineToFile(targetPath, msg)
    print("[ShopLogs] " .. msg)
end

-- ============================================================
--  Punkte lesen / schreiben (Schnittstellen)
-- ============================================================

local function getPoints(player)
    if not player then return 0 end
    local username = player:getUsername()

    local pts = loadPlayerPointsFile(username)

    if not pts then
        local md = player:getModData()
        pts = tonumber(md.SAS_Points) or 0
        savePlayerPointsFile(username, pts)
        print(string.format("[SellAndShop] MIGRATION: %s -> %d Z-Punkte. aus ModData in JSON-Datei uebernommen.", username, pts))
    end

    player:getModData().SAS_Points = pts
    return pts
end

local function setPoints(player, amount, action, details, adminPlayer)
    if not player then return end
    local pts = math.max(0, math.floor(amount))
    local username = player:getUsername()

    local md = player:getModData()
    md.SAS_Points = pts
    player:transmitModData()

    savePlayerPointsFile(username, pts)

    if action then
        logPlayerBalance(player, action, details, pts)
    end

    print(string.format("[SellAndShop] GESPEICHERT: %s = %d Z-Punkte. (JSON-Datei OK)", username, pts))
end

-- ============================================================
--  Live-Update beim Spawn des Spielers (Verhindert Lade-Verlust)
-- ============================================================

local function syncPlayerPointsOnSpawn(player)
    if not player then return end

    local md = player:getModData()
    if md.SAS_LoginSynced then return end

    local pts = getPoints(player)

    md.SAS_Points = pts
    md.SAS_LoginSynced = true
    player:transmitModData()

    sendServerCommand(player, "SellAndShop", "GetPoints", { points = pts })
    print(string.format("[SellAndShop] Spieler %s ist vollstaendig gespawnt. Punkte aus JSON geladen: %d Z-Punkte.", player:getUsername(), pts))
end

Events.OnPlayerUpdate.Add(syncPlayerPointsOnSpawn)

local function resetPlayerSyncStatus(player)
    if player and player.getModData then
        local md = player:getModData()
        if md then md.SAS_LoginSynced = nil end
    end
end
Events.OnPlayerDeath.Add(resetPlayerSyncStatus)

-- ============================================================
--  Inventar-Such-Algorithmen
-- ============================================================

local function findItemByIDRecursive(container, targetId)
    if not container then return nil end
    local items = container:getItems()
    if not items or items:isEmpty() then return nil end

    for i = 0, items:size() - 1 do
        local item = items:get(i)
        if item then
            if item:getID() == targetId then return item end
            if item:IsInventoryContainer() then
                local found = findItemByIDRecursive(item:getInventory(), targetId)
                if found then return found end
            end
        end
    end
    return nil
end

local function findItemByTypeRecursive(container, fullType)
    if not container then return nil end
    local items = container:getItems()
    if not items or items:isEmpty() then return nil end

    for i = 0, items:size() - 1 do
        local item = items:get(i)
        if item then
            if item:getFullType() == fullType then return item end
            if item:IsInventoryContainer() then
                local found = findItemByTypeRecursive(item:getInventory(), fullType)
                if found then return found end
            end
        end
    end
    return nil
end

local function collectItemsByType(container, fullType, result)
    local items = container:getItems()

    for i = 0, items:size() - 1 do
        local item = items:get(i)

        if item:getFullType() == fullType then
            table.insert(result, item)
        end

        if instanceof(item, "InventoryContainer") then
            collectItemsByType(item:getInventory(), fullType, result)
        end
    end
end

local function findItemInInventory(player, rawId, fullType)
    local inv = player:getInventory()
    if not inv then return nil end

    if rawId then
        local targetId = tonumber(rawId)
        if targetId then
            local item = findItemByIDRecursive(inv, targetId)
            if item then return item end
        end
    end

    if fullType then
        local item = findItemByTypeRecursive(inv, fullType)
        if item then return item end
    end

    return nil
end

local function reply(player, command, args)
    sendServerCommand(player, "SellAndShop", command, args)
end

-- ============================================================
--  Client-Befehlsverarbeitung (Netcode)
-- ============================================================

local function onClientCommand(module, command, player, args)
    if module ~= "SellAndShop" then return end
    if not player or not args then return end

    local role = player:getAccessLevel()
    local isAdmin = (role == "Admin" or role == "admin")

    if command == "AdminGetPoints" and isAdmin then
        local targetName = args.username
        if targetName then
            local targetPlayer = nil
            local players = getOnlinePlayers()
            if players then
                for i = 0, players:size() - 1 do
                    local p = players:get(i)
                    if p and p:getUsername() == targetName then
                        targetPlayer = p
                        break
                    end
                end
            end

            if targetPlayer then
                local pts = getPoints(targetPlayer)
                reply(player, "AdminReplyPoints", { username = targetName, points = pts })
            else
                local pts = loadPlayerPointsFile(targetName) or 0
                reply(player, "AdminReplyPoints", { username = targetName, points = pts })
            end
        end
        return
    end

    if command == "AdminAddPoints" and isAdmin then
        local targetName = args.username
        local amount = tonumber(args.amount) or 0
        if targetName then
            local targetPlayer = nil
            local players = getOnlinePlayers()
            if players then
                for i = 0, players:size() - 1 do
                    local p = players:get(i)
                    if p and p:getUsername() == targetName then
                        targetPlayer = p
                        break
                    end
                end
            end

            if targetPlayer then
                local current = getPoints(targetPlayer)
                local newPoints = math.max(0, math.floor(current + amount))
                setPoints(targetPlayer, newPoints, "ADMIN_MODIFICATION", string.format("Menge: %d durch Admin %s", amount, player:getUsername()), player)

                reply(player, "AdminReplyPoints", { username = targetName, points = newPoints })
                reply(targetPlayer, "GetPoints", { points = newPoints })

                local logAction = amount >= 0 and "ADMIN_GIVE_POINTS" or "ADMIN_TAKE_POINTS"
                logPlayerAction(targetPlayer, logAction, string.format("%d Punkte veraendert", amount), newPoints, player)
            else
                local current = loadPlayerPointsFile(targetName) or 0
                local newPoints = math.max(0, math.floor(current + amount))
                savePlayerPointsFile(targetName, newPoints)
                reply(player, "AdminReplyPoints", { username = targetName, points = newPoints })
            end
        end
        return
    end

    if command == "GetPoints" then
        local pts = getPoints(player)
        reply(player, "GetPoints", { points = pts })

    elseif command == "SellItem" then
        if not args.fullType then
            reply(player, "SellResult", { success = false, reason = "Dados invalidos." })
            return
        end

        local amount = tonumber(args.amount) or 1
        local foundItems = {}
        collectItemsByType(player:getInventory(), args.fullType, foundItems)

        if #foundItems == 0 then
            reply(player, "SellResult", { success = false, reason = "Item nao encontrado no inventario ou mochila.", points = getPoints(player) })
            return
        end

        local sellCount = math.min(amount, #foundItems)
        local price = SellAndShop.SellPrices[args.fullType] or 0
        local totalPrice = price * sellCount

        for i = 1, sellCount do
            local item = foundItems[i]
            local itemInv = item:getContainer()
            if itemInv then
                itemInv:Remove(item)
                sendRemoveItemFromContainer(itemInv, item)
            end
        end

        local currentPoints = getPoints(player)
        local newPoints = currentPoints + totalPrice
        setPoints(player, newPoints, "SELL", string.format("%s x%d verkauft fuer +%d Z-Punkte.", args.fullType, sellCount, totalPrice))
        logPlayerAction(player, "VERKAUF", string.format("%d x %s verkauft", sellCount, args.fullType), newPoints)

        reply(player, "SellResult", {
            success = true,
            sold = sellCount,
            earned = totalPrice,
            points = newPoints,
            itemName = args.fullType
        })

    elseif command == "BuyItem" then
        local idx = tonumber(args.catalogId)
        local entry = idx and SellAndShop.ShopCatalog[idx]

        if not entry then
            reply(player, "BuyResult", { success = false, reason = "Entrada de loja invalida.", points = getPoints(player) })
            return
        end

        local current = getPoints(player)
        if current < entry.cost then
            reply(player, "BuyResult", { success = false, reason = "Pontos insuficientes! (Necessario: "..entry.cost..")", points = current })
            return
        end

        local inv = player:getInventory()
        if not inv then
            reply(player, "BuyResult", { success = false, reason = "Inventario do jogador nao esta pronto.", points = current })
            return
        end

        -- Detecta veiculo pelo script (nao depende do nome traduzido da categoria).
        local sm = getScriptManager()
        local isVehicle = sm ~= nil and sm:getVehicle(entry.id) ~= nil
        if isVehicle then
            local square = player:getSquare()
            if not square then
                reply(player, "BuyResult", { success = false, reason = "Erro: Posicao nao encontrada.", points = current })
                return
            end

            if not square:isOutside() then
                reply(player, "BuyResult", { success = false, reason = "Voce precisa estar ao ar livre para comprar um veiculo!", points = current })
                return
            end

            local forwardX = square:getX()
            local forwardY = square:getY()
            local pDir = player:getDir()

            if pDir == IsoDirections.N then forwardY = forwardY - 3
            elseif pDir == IsoDirections.S then forwardY = forwardY + 3
            elseif pDir == IsoDirections.W then forwardX = forwardX - 3
            elseif pDir == IsoDirections.E then forwardX = forwardX + 3
            elseif pDir == IsoDirections.NW then forwardX = forwardX - 2; forwardY = forwardY - 2
            elseif pDir == IsoDirections.NE then forwardX = forwardX + 2; forwardY = forwardY - 2
            elseif pDir == IsoDirections.SW then forwardX = forwardX - 2; forwardY = forwardY + 2
            elseif pDir == IsoDirections.SE then forwardX = forwardX + 2; forwardY = forwardY + 2
            end

            local cell = square:getCell()
            local spawnSquare = cell:getGridSquare(forwardX, forwardY, square:getZ())
            if not spawnSquare or not spawnSquare:isOutside() then
                spawnSquare = square
            end

            local vehicle = nil
            if addVehicleDebug then
                vehicle = addVehicleDebug(entry.id, player:getDir(), nil, spawnSquare)
            elseif addVehicle then
                vehicle = addVehicle(entry.id, player:getDir(), nil, spawnSquare)
            end

            if not vehicle then
                reply(player, "BuyResult", { success = false, reason = "Erro ao criar o veiculo.", points = current })
                return
            end

            -- Isenta o carro comprado do "Real Abandoned Cars" (nao danificar carro de loja).
            local vdata = vehicle:getModData()
            vdata.RealAbandonedCarsExempt = true
            vehicle:transmitModData()

            local key = vehicle:createVehicleKey()
            if key then
                local addedKey = inv:AddItem(key)
                if addedKey then
                    sendAddItemToContainer(inv, addedKey)
                end
            end

            for i = 0, vehicle:getPartCount() - 1 do
                local part = vehicle:getPartByIndex(i)
                if part and part:getDoor() then
                    part:getDoor():setLocked(false)
                end
            end

            local newPoints = current - entry.cost
            setPoints(player, newPoints, "BUY", string.format("Fahrzeug %s fuer -%d Z-Punkte.", entry.id, entry.cost))
            local vehicleName = entry.name or entry.id
            logPlayerAction(player, "GEKAUFT (FAHRZEUG)", string.format("%s (%s) fuer -%d Z-Punkte. bei Koord X:%d Y:%d", vehicleName, entry.id, entry.cost, forwardX, forwardY), newPoints)

            reply(player, "BuyResult", {
                success = true,
                points = newPoints,
                itemName = vehicleName,
            })
        else
            local newPoints = current - entry.cost
            setPoints(player, newPoints, "BUY", string.format("%s (%s) fuer -%d Z-Punkte.", entry.name or entry.id, entry.id, entry.cost))

            local count = entry.count or 1
            for i = 1, count do
                local item = inv:AddItem(entry.id)
                if item then
                    sendAddItemToContainer(inv, item)
                end
            end

            local itemName = entry.name or entry.id
            logPlayerAction(player, "GEKAUFT", string.format("%d x %s (%s) fuer -%d Z-Punkte.", count, itemName, entry.id, entry.cost), newPoints)

            reply(player, "BuyResult", {
                success = true,
                points = newPoints,
                itemName = itemName,
            })
        end
    end
end

Events.OnClientCommand.Add(onClientCommand)
