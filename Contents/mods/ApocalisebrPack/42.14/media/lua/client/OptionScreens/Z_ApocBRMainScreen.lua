-- Client title-screen presentation for ApocBR. Keeping a distinct filename
-- lets the vanilla MainScreen.lua load and register its own callbacks first.
local function hasApocBRClientApi()
    -- The title state runs before GameClient.client becomes true, so isClient()
    -- is false here even in the client application. The agent exposes this API
    -- only in client processes, making its presence the client-side gate.
    return true
end

local function supportsProxy()
    local api = ApocBRClientApi
    if not hasApocBRClientApi() or not api.requestProxyStatus or not api.requestProxyActivation
            or not api.pollProxy or not api.releaseProxyQuery then
        return false
    end
    local major, minor = getCore():getVersion():match("^(%d+)%.(%d+)")
    major, minor = tonumber(major), tonumber(minor)
    return major ~= nil and (major > 42 or (major == 42 and minor >= 23))
end

local PROXY_PREFERENCE_FILE = "ApocBRProxyPreference.txt"
local preferenceStorage = hasApocBRClientApi() and getModStorage and getModStorage("APOCALISEBR_PACK")

local function loadProxyPreference()
    local reader
    if preferenceStorage then
        reader = preferenceStorage:reader(PROXY_PREFERENCE_FILE)
    else
        reader = getFileReader(PROXY_PREFERENCE_FILE, false)
    end
    if not reader then return false end
    local enabled = reader:readLine() == "true"
    reader:close()
    return enabled
end

ApocBRMainMenu = ApocBRMainMenu or {}
if ApocBRMainMenu.proxyEnabled == nil then
    ApocBRMainMenu.proxyEnabled = hasApocBRClientApi() and loadProxyPreference()
end

local function setProxyPreference(_, index, selected)
    if ApocBRMainMenu.proxyEnabled == selected then return end
    ApocBRMainMenu.proxyEnabled = selected
    local writer
    if preferenceStorage then
        writer = preferenceStorage:writer(PROXY_PREFERENCE_FILE)
    else
        writer = getFileWriter(PROXY_PREFERENCE_FILE, true, false)
    end
    if not writer then return end
    writer:write(tostring(selected))
    writer:close()
end

local SERVER_THEMES = {
    ["apoc-1"] = { r = 0.35, g = 0.74, b = 0.98 },
    ["apoc-2"] = { r = 0.98, g = 0.34, b = 0.31 },
    ["apoc-extraction"] = { r = 1, g = 0.68, b = 0.3 },
    default = { r = 0.66, g = 0.84, b = 1 },
}
ApocBRMainMenu.servers = ApocBRMainMenu.servers or {
    { id = "apoc-1", name = "UI_ApocBR_Server_One", descriptionKey = "UI_ApocBR_Server_One_Description",
        ip = "apocalipse.cloud", port = "16261", proxyPort = 16261 },
    { id = "apoc-2", name = "UI_ApocBR_Server_Two", descriptionKey = "UI_ApocBR_Server_Two_Description",
        ip = "server2.apocalipse.cloud", port = "16261", proxyPort = 16265 },
    { id = "apoc-extraction", name = "UI_ApocBR_Server_Three", descriptionKey = "UI_ApocBR_Server_Extraction_Description",
        ip = "extracao.apocalipse.cloud", port = "16263", proxyPort = 16263 },
}

function ApocBRMainMenu.registerServers(servers)
    ApocBRMainMenu.servers = {}
    for index, server in ipairs(servers or {}) do
        local registered = {}
        for key, value in pairs(server) do
            registered[key] = value
        end
        registered.themeColor = registered.themeColor or SERVER_THEMES[registered.id] or SERVER_THEMES.default
        if registered.descriptionKey then
            registered.description = getText(registered.descriptionKey)
        end
        if registered.name then
            registered.name = getText(registered.name)
        end
        ApocBRMainMenu.servers[index] = registered
    end
    local screen = MainScreen and MainScreen.instance
    if screen and screen.apocBRCustomMenu then
        screen.apocBRRebuildCards = true
    end
end

for _, server in ipairs(ApocBRMainMenu.servers) do
    server.themeColor = server.themeColor or SERVER_THEMES[server.id] or SERVER_THEMES.default
    if server.descriptionKey and not server.description then
        server.description = getText(server.descriptionKey)
    end
    if server.name then
        server.name = getText(server.name)
    end
end

-- Must match SteamLoginPacketPayload.AUTH_TYPE in the client and server agent.
local STEAM_LOGIN_AUTH_TYPE = 0x41504252
local PROXY_POLL_MS = 5000
local PROXY_TIMEOUT_MS = 360000
local LOGIN_TRANSITION_MS = 280
local LOGIN_STATUS_MIN_MS = 1000
local authorization
local pendingAuthorization
local cancelledAuthorizationId

local function queueLoginMessage(attempt, message)
    local queue = attempt.messages
    if message and message ~= "" and message ~= (queue[#queue] or attempt.message) then
        queue[#queue + 1] = message
    end
end

local function advanceLoginMessage(attempt, now)
    if not attempt.messageShownAt then
        attempt.messageShownAt = now
    elseif #attempt.messages > 0 and now - attempt.messageShownAt >= LOGIN_STATUS_MIN_MS then
        attempt.message = table.remove(attempt.messages, 1)
        attempt.messageShownAt = now
    end
    if attempt.stage == "handoff" and #attempt.messages == 0 and not attempt.handoffAt then
        attempt.handoffAt = attempt.messageShownAt + LOGIN_STATUS_MIN_MS
    end
end

local function failLogin(attempt, message)
    queueLoginMessage(attempt, message)
    attempt.stage = "failed"
    attempt.handoffAt = nil
    attempt.failed = true
    pendingAuthorization = nil
end

local function loginServerName(attempt)
    local name = attempt.server.name
    if not name or name == "" then name = attempt.server.ip or "" end
    if attempt.proxyVerified then return getText("UI_ApocBR_Proxy_ServerName", name) end
    return name
end

local function authorizationFailure(attempt, error, status)
    local reason = error or "REQUEST_FAILED"
    if status and status ~= 0 then reason = reason .. " " .. tostring(status) end
    failLogin(attempt, getText("UI_ApocBR_Auth_Failed", reason))
end

local function cancelLogin(attempt)
    if attempt.nativeLogin then
        attempt.nativeLogin:onBackButton()
        return
    end
    if attempt == pendingAuthorization then
        pendingAuthorization = nil
        if attempt.authId then cancelledAuthorizationId = attempt.authId end
        if attempt.stage == "probe" then
            ApocBRClientApi.releaseProxyQuery(attempt.proxyIp, attempt.proxyPort)
        end
    end
    attempt.closing = true
end

function ApocBRMainMenu.connectToServer(server, card)
    local screen = MainScreen and MainScreen.instance
    if not hasApocBRClientApi() or pendingAuthorization or not screen or screen.apocBRLogin then return end

    local api = ApocBRClientApi
    local status = api.status()
    if not status.steamReady or not status.steamId then
        card.ticketState = getText("UI_ApocBR_Auth_SteamUnavailable")
        return
    end
    if not status.apiConfigured or not api.requestSteamAuthorization or not api.pollSteamAuthorization
            or not api.requestSteamUsername or not api.pollSteamUsername then
        card.ticketState = getText("UI_ApocBR_Auth_BackendUnavailable")
        return
    end

    local attempt = { server = server, steamId = status.steamId, stage = "username",
        deadline = getTimestampMs() + 45000, message = getText("UI_ApocBR_Auth_Pending"), messages = {} }
    if server ~= screen.apocBRLocalServer and ApocBRMainMenu.proxyEnabled then
        local port = tonumber(server.proxyPort)
        if server.proxyPort == nil and type(server.proxyUrl) == "string" then
            port = tonumber(server.proxyUrl:match(":(%d+)$"))
        end
        if not port or port < 1 or port > 65535 or port % 1 ~= 0 then
            card.ticketState = getText("UI_ApocBR_Proxy_Unavailable")
            return
        end
        attempt.proxyPort = port
        attempt.stage = "status"
        attempt.deadline = getTimestampMs() + PROXY_TIMEOUT_MS
    end
    card.ticketState = nil
    pendingAuthorization = attempt
    screen.apocBRLogin = attempt
end

local function presentNativeLogin(screen, attempt, connectScreen)
    local stock = {
        setVisible = connectScreen.setVisible,
        getIsVisible = connectScreen.getIsVisible,
        onBackButton = connectScreen.onBackButton,
        onSendButton = connectScreen.onSendButton,
        OnConnectionStateChanged = connectScreen.OnConnectionStateChanged,
        OnConnectFailed = connectScreen.OnConnectFailed,
        OnConnected = connectScreen.OnConnected,
        OnGoogleAuthRequest = connectScreen.OnGoogleAuthRequest,
    }
    local onStockBack = connectScreen.backBtn.onclick
    local onStockSend = connectScreen.googleAuthButton.onclick
    attempt.nativeLogin = connectScreen

    local function restore()
        for name, method in pairs(stock) do connectScreen[name] = method end
        connectScreen.backBtn.onclick = onStockBack
        connectScreen.googleAuthButton.onclick = onStockSend
        attempt.nativeLogin = nil
        attempt.nativeVisible = false
        attempt.nativePrompt = false
    end

    local function hidePrompt(self)
        if attempt.nativePrompt then
            attempt.nativePrompt = false
            stock.setVisible(self, false)
        end
    end

    -- Keep the stock controller visible to its event handlers and Workshop flow.
    connectScreen.getIsVisible = function() return attempt.nativeVisible == true end
    connectScreen.setVisible = function(self, visible)
        attempt.nativeVisible = visible
        if not visible then
            attempt.messageShownAt = nil
            hidePrompt(self)
            screen.apocBRLoginPanel:setVisible(false)
        end
    end
    connectScreen.OnConnectionStateChanged = function(self, ...)
        local previous = self.connectLabel.name
        stock.OnConnectionStateChanged(self, ...)
        if attempt.nativeVisible and not attempt.failed and self.connectLabel.name ~= previous then
            queueLoginMessage(attempt, self.connectLabel.name)
        end
    end
    connectScreen.OnConnectFailed = function(self, ...)
        stock.OnConnectFailed(self, ...)
        if attempt.nativeVisible and not attempt.closing then
            hidePrompt(self)
            failLogin(attempt, self.connectLabel.name)
        end
    end
    connectScreen.OnConnected = function(self, ...)
        stock.OnConnected(self, ...)
        if not attempt.nativeVisible then
            restore()
            screen.apocBRLogin = nil
            screen.apocBRLoginBlend = 0
        end
    end
    connectScreen.onBackButton = function(self, ...)
        attempt.closing = true
        stock.onBackButton(self, ...)
        restore()
    end
    connectScreen.OnGoogleAuthRequest = function(self, ...)
        attempt.nativePrompt = true
        attempt.messageShownAt = nil
        screen.apocBRLoginPanel:setVisible(false)
        stock.setVisible(self, true, JoypadState.getMainMenuJoypad())
        stock.OnGoogleAuthRequest(self, ...)
    end
    connectScreen.onSendButton = function(self, ...)
        stock.onSendButton(self, ...)
        hidePrompt(self)
    end
    connectScreen.backBtn.onclick = function(target, ...) target:onBackButton(...) end
    connectScreen.googleAuthButton.onclick = function(target, ...) target:onSendButton(...) end
end

if Events.OnServerWorkshopItems then
    Events.OnServerWorkshopItems.Add(function(flag)
        local screen = MainScreen and MainScreen.instance
        local attempt = screen and screen.apocBRLogin
        if flag == "Success" and attempt and attempt.nativeLogin and not attempt.nativeVisible then
            attempt.nativeLogin:setVisible(true)
        end
    end)
end

local function startMultiplayerLogin(screen, attempt, username)
    local server = attempt.server
    local connectScreen = screen.connectToServer
    local host = attempt.proxyVerified and attempt.proxyIp or server.ip
    local port = attempt.proxyPort or tonumber(server.port)
    if not connectScreen or type(host) ~= "string" or host == ""
            or (attempt.proxyPort and not attempt.proxyVerified)
            or not port or port < 1 or port > 65535 or port % 1 ~= 0 then
        authorizationFailure(attempt, "CONNECTION_UNAVAILABLE")
        return
    end
    local token = authorization.token
    authorization = nil -- The game server redeems this token once.
    pendingAuthorization = nil
    attempt.stage = "connecting"
    attempt.handoffAt = nil
    attempt.connectedUsername = username
    queueLoginMessage(attempt, getText("UI_servers_Connecting"))
    presentNativeLogin(screen, attempt, connectScreen)
    getCore():setNoSave(false)
    local localIP = attempt.proxyVerified and "" or (server.localIP or "")
    local relay = not attempt.proxyVerified and server.useSteamRelay == true
    connectScreen:connect(screen.bottomPanel, server.name or "", username,
        token, host, localIP, tostring(port), server.serverPassword or "", relay, false, STEAM_LOGIN_AUTH_TYPE)
    if attempt.proxyVerified and connectScreen.serverName then
        connectScreen.serverName:setName(loginServerName(attempt))
    end
end

local function scheduleProxyStatus(attempt, now)
    attempt.stage = "status"
    attempt.nextPoll = now + PROXY_POLL_MS
end

local function probeProxy(attempt, ip, now)
    attempt.stage = "probe"
    attempt.proxyIp = ip
    attempt.probeDeadline = now + 15000
    queueLoginMessage(attempt, getText("UI_ApocBR_Proxy_Checking"))
    if not steamRequestServerDetails(ip, attempt.proxyPort) then
        scheduleProxyStatus(attempt, now)
    end
end

local function retryProxyProbe(attempt, now)
    ApocBRClientApi.releaseProxyQuery(attempt.proxyIp, attempt.proxyPort)
    scheduleProxyStatus(attempt, now)
end

local function handleProxyResult(attempt, result, now)
    if attempt.stage == "activate" then
        -- A transport failure can occur after the charge. Check status instead of resubmitting.
        local uncertain = result.status == 0 or result.status >= 500
        if result.ok or result.status == 409 or uncertain then
            attempt.waitingForProxy = true
            if uncertain then attempt.activationGraceUntil = now + 30000 end
            scheduleProxyStatus(attempt, now)
        elseif result.status == 402 then
            failLogin(attempt, getText("UI_ApocBR_Proxy_InsufficientCredits"))
        else
            failLogin(attempt, getText("UI_ApocBR_Proxy_Unavailable"))
        end
    elseif not result.ok then
        if result.status == 0 or result.status == 429 or result.status >= 500 then
            scheduleProxyStatus(attempt, now)
        else
            failLogin(attempt, getText("UI_ApocBR_Proxy_Unavailable"))
        end
    elseif result.state == "ACTIVE" then
        attempt.waitingForProxy = true
        if result.ip then
            probeProxy(attempt, result.ip, now)
        else
            queueLoginMessage(attempt, getText("UI_ApocBR_Proxy_Waiting"))
            scheduleProxyStatus(attempt, now)
        end
    elseif result.state == "STARTING" or result.state == "STOPPING" then
        if result.state == "STARTING" then attempt.waitingForProxy = true end
        queueLoginMessage(attempt, getText("UI_ApocBR_Proxy_Waiting"))
        scheduleProxyStatus(attempt, now)
    elseif result.state == "STOPPED" and not attempt.waitingForProxy then
        attempt.quote = result
        attempt.stage = "activate"
        attempt.deadline = now + PROXY_TIMEOUT_MS
        queueLoginMessage(attempt, getText("UI_ApocBR_Proxy_Waiting"))
    elseif result.state == "STOPPED" and attempt.activationGraceUntil and now < attempt.activationGraceUntil then
        scheduleProxyStatus(attempt, now)
    else
        failLogin(attempt, getText("UI_ApocBR_Proxy_Unavailable"))
    end
end

local function pollAuthorization(screen)
    local api = ApocBRClientApi
    if cancelledAuthorizationId then
        if not api.pollSteamAuthorization(cancelledAuthorizationId) then return end
        cancelledAuthorizationId = nil
    end
    local attempt = pendingAuthorization
    if not attempt then return end

    local now = getTimestampMs()
    if attempt.authId then
        local result = api.pollSteamAuthorization(attempt.authId)
        if not result then return end
        attempt.authId = nil
        if not result.ok then
            authorizationFailure(attempt, result.error, result.status)
            return
        end
        authorization = { token = result.token, steamId = attempt.steamId,
            expiresAt = now + result.expiresInSeconds * 1000 }
    end
    if attempt.stage ~= "handoff" and now >= attempt.deadline then
        if attempt.stage == "probe" then
            api.releaseProxyQuery(attempt.proxyIp, attempt.proxyPort)
        end
        failLogin(attempt, getText(attempt.proxyPort and "UI_ApocBR_Proxy_TimedOut" or "UI_ApocBR_Auth_TimedOut"))
        return
    end
    if attempt.stage == "probe" then
        if now >= attempt.probeDeadline then retryProxyProbe(attempt, now) end
        return
    end
    if not screen.bottomPanel:isVisible() or (attempt.nextPoll and now < attempt.nextPoll) then return end
    if attempt.stage == "handoff" then
        if not attempt.handoffAt or now < attempt.handoffAt then return end
        if authorization and now < authorization.expiresAt then
            startMultiplayerLogin(screen, attempt, attempt.username)
            return
        end
        attempt.stage = "username"
        attempt.handoffAt = nil
    end

    if attempt.requestId then
        local result = attempt.stage == "username" and api.pollSteamUsername(attempt.requestId)
        if attempt.stage ~= "username" then result = api.pollProxy(attempt.requestId) end
        if not result then return end
        attempt.requestId = nil
        if result.status == 401 and not attempt.retriedAuth then
            authorization = nil
            attempt.retriedAuth = true
            return
        end
        attempt.retriedAuth = false
        if attempt.stage == "username" then
            if result.ok and authorization and now < authorization.expiresAt then
                attempt.username = result.username
                attempt.stage = "handoff"
                queueLoginMessage(attempt, getText("UI_ApocBR_Auth_UsernameReady", result.username))
            elseif result.ok then
                authorization = nil
            else
                authorizationFailure(attempt, result.error, result.status)
            end
        else
            handleProxyResult(attempt, result, now)
        end
        return
    end

    if not authorization or authorization.steamId ~= attempt.steamId or now + 3000 >= authorization.expiresAt then
        authorization = nil
        attempt.authId = api.requestSteamAuthorization()
        if not attempt.authId then authorizationFailure(attempt, api.status().steamTicketRequest) end
        return
    end
    if attempt.stage == "username" then
        queueLoginMessage(attempt, getText("UI_ApocBR_Auth_UsernamePending"))
        attempt.requestId = api.requestSteamUsername(attempt.steamId, authorization.token)
    elseif attempt.stage == "activate" then
        attempt.requestId = api.requestProxyActivation(attempt.steamId, authorization.token,
            attempt.quote.hours, attempt.quote.credits)
    else
        if not attempt.proxyStatusRequested then
            attempt.proxyStatusRequested = true
            queueLoginMessage(attempt, getText("UI_ApocBR_Proxy_StatusPending"))
        end
        attempt.requestId = api.requestProxyStatus(attempt.steamId, authorization.token)
    end
    if not attempt.requestId then authorizationFailure(attempt, "REQUEST_NOT_STARTED") end
end

Events.OnSteamServerResponded2.Add(function(host, port)
    local attempt = pendingAuthorization
    if attempt and attempt.stage == "probe" and host == attempt.proxyIp and port == attempt.proxyPort then
        attempt.proxyVerified = true
        attempt.stage = "username"
        attempt.nextPoll = nil
    end
end)

Events.OnSteamServerFailedToRespond2.Add(function(host, port)
    local attempt = pendingAuthorization
    if attempt and attempt.stage == "probe" and host == attempt.proxyIp and port == attempt.proxyPort then
        retryProxyProbe(attempt, getTimestampMs())
    end
end)

local function wrapText(text, font, maxWidth)
    local lines = {}
    local textManager = getTextManager()
    maxWidth = math.max(1, maxWidth)
    text = tostring(text or ""):gsub("<[bB][rR]>", "\n")

    for paragraph in string.gmatch(text .. "\n", "(.-)\n") do
        local line = ""
        for word in string.gmatch(paragraph, "%S+") do
            local candidate = line == "" and word or line .. " " .. word
            if textManager:MeasureStringX(font, candidate) <= maxWidth then
                line = candidate
            else
                if line ~= "" then lines[#lines + 1] = line end
                line = ""
                -- Hostnames and translated words can be wider than an entire card.
                for index = 1, #word do
                    local character = word:sub(index, index)
                    if line ~= "" and textManager:MeasureStringX(font, line .. character) > maxWidth then
                        lines[#lines + 1] = line
                        line = ""
                    end
                    line = line .. character
                end
            end
        end
        lines[#lines + 1] = line
    end

    return lines
end

local function measureServerCard(server, width, compact)
    local textManager = getTextManager()
    local padding = compact and 16 or 24
    local gap = compact and 6 or 12
    local textWidth = width - padding * 2 - 6
    local titleFont = compact and UIFont.Medium or UIFont.Large
    local bodyFont = compact and UIFont.Small or UIFont.Medium
    local title = wrapText(server.name or "Server", titleFont, textWidth)
    local description = server.description or ""
    if compact then description = description:gsub("<[bB][rR]>", "\n"):gsub("\n\n+", "\n\n") end
    local body = description ~= "" and wrapText(description, bodyFont, textWidth) or {}
    local info = wrapText("IP: " .. tostring(server.ip or "Not configured") .. "\nPorta: "
        .. tostring(server.port or "Not configured"), UIFont.Small, textWidth)
    local connect = wrapText(getText("UI_ApocBR_Server_Connect"), UIFont.Small, textWidth)
    local titleLineHeight = textManager:getFontHeight(titleFont)
    local bodyLineHeight = textManager:getFontHeight(bodyFont)
    local smallLineHeight = textManager:getFontHeight(UIFont.Small)
    local connectHeight = #connect * smallLineHeight + gap
    local contentHeight = #title * titleLineHeight + #body * bodyLineHeight + #info * smallLineHeight + gap * 2

    return {
        padding = padding, gap = gap, textWidth = textWidth,
        title = title, titleFont = titleFont, titleLineHeight = titleLineHeight,
        body = body, bodyFont = bodyFont, bodyLineHeight = bodyLineHeight,
        info = info, connect = connect, smallLineHeight = smallLineHeight,
        connectHeight = connectHeight, contentHeight = contentHeight,
        requiredHeight = contentHeight + padding * 2 + gap + connectHeight,
    }
end

local function drawLines(panel, lines, x, y, font, lineHeight, r, g, b, alpha, centered)
    local draw = centered and panel.drawTextCentre or panel.drawText
    for _, line in ipairs(lines) do
        draw(panel, line, x, y, r, g, b, alpha, font)
        y = y + lineHeight
    end
    return y
end

local function ease(progress)
    return progress * progress * (3 - 2 * progress)
end

local function setVisible(panel, visible)
    if panel and panel:isVisible() ~= visible then panel:setVisible(visible) end
end

local function createLoginPanel(screen)
    require "ISUI/ISButton"
    require "ISUI/ISPanelJoypad"
    local panel = ISPanelJoypad:new(0, 0, 0, 0)
    panel:initialise()
    local textManager = getTextManager()
    local bodyHeight = textManager:getFontHeight(UIFont.Small)
    local titleHeight = textManager:getFontHeight(UIFont.Medium)
    local buttonHeight = bodyHeight + 12
    local cancelLabel = getText("UI_btn_cancel")
    local backLabel = getText("UI_btn_back")
    local buttonWidth = math.max(120, textManager:MeasureStringX(UIFont.Small, cancelLabel) + 24,
        textManager:MeasureStringX(UIFont.Small, backLabel) + 24)
    local back = ISButton:new(0, 0, buttonWidth, buttonHeight, cancelLabel, screen, function(target)
        local attempt = target.apocBRLogin
        if attempt then cancelLogin(attempt) end
    end)
    back:initialise()
    panel:addChild(back)
    panel.back = back
    panel.onGainJoypadFocus = function(self, joypadData)
        ISPanelJoypad.onGainJoypadFocus(self, joypadData)
        self:setISButtonForB(back)
    end

    panel.updateLogin = function(self, attempt, width, height, opacity, now)
        local panelWidth = math.min(540, width - 32)
        if self.attempt ~= attempt then
            self.attempt = attempt
            self.previousMessage = nil
            self.message = nil
            self.title = loginServerName(attempt)
            self.proxyVerified = attempt.proxyVerified
        elseif self.proxyVerified ~= attempt.proxyVerified then
            self.proxyVerified = attempt.proxyVerified
            self.title = loginServerName(attempt)
            self.linesWidth = nil
        end
        if self.message ~= attempt.message then
            self.previousMessage = self.message
            self.message = attempt.message
            self.messageChangedAt = now
            self.linesWidth = nil
        end
        if self.username ~= attempt.connectedUsername then
            self.username = attempt.connectedUsername
            self.linesWidth = nil
        end
        if self.linesWidth ~= panelWidth then
            self.linesWidth = panelWidth
            self.titleLines = wrapText(self.title, UIFont.Medium, panelWidth - 48)
            self.usernameLines = self.username and wrapText(getText("UI_ConnectToServer_UserName") .. " "
                .. self.username, UIFont.Small, panelWidth - 48) or {}
            self.currentLines = wrapText(self.message, UIFont.Small, panelWidth - 48)
            self.previousLines = self.previousMessage and wrapText(self.previousMessage, UIFont.Small, panelWidth - 48) or {}
            self:setWidth(panelWidth)
            self:setHeight(95 + #self.titleLines * titleHeight
                + (#self.usernameLines + math.max(3, #self.currentLines, #self.previousLines)) * bodyHeight
                + buttonHeight)
            back:setX(math.floor((panelWidth - back:getWidth()) / 2))
            back:setY(self:getHeight() - buttonHeight - 20)
        end
        self.opacity = opacity
        self.now = now
        self:setX(math.floor((width - panelWidth) / 2))
        self:setY(math.floor((height - self:getHeight()) / 2 + (1 - opacity) * 20))
        self.showFailure = attempt.failed == true and #attempt.messages == 0
        local buttonLabel = self.showFailure and backLabel or cancelLabel
        if back.title ~= buttonLabel then back:setTitle(buttonLabel) end
        setVisible(back, not attempt.closing and opacity > 0.9)
    end

    panel.prerender = function(self)
        local opacity = self.opacity
        if not opacity then return end
        local attempt = self.attempt
        local color = attempt.server.themeColor or SERVER_THEMES.default
        self:drawRect(0, 0, self.width, self.height, opacity * 0.92, 0.04, 0.05, 0.06)
        self:drawRectBorder(0, 0, self.width, self.height, opacity * 0.85, color.r, color.g, color.b)
        local center = self.width / 2
        local y = drawLines(self, self.titleLines, center, 24, UIFont.Medium, titleHeight,
            color.r, color.g, color.b, opacity, true)
        y = drawLines(self, self.usernameLines, center, y, UIFont.Small, bodyHeight,
            0.72, 0.77, 0.83, opacity, true) + 14
        local progress = ease(math.min(1, math.max(0, (self.now - self.messageChangedAt) / 200)))
        if #self.previousLines > 0 and progress < 1 then
            drawLines(self, self.previousLines, center, y - progress * 9, UIFont.Small, bodyHeight,
                0.92, 0.94, 0.96, opacity * (1 - progress), true)
        end
        drawLines(self, self.currentLines, center, y + (1 - progress) * 9, UIFont.Small, bodyHeight,
            0.92, 0.94, 0.96, opacity * progress, true)
        if not self.showFailure then
            local trackWidth = self.width - 48
            local segment = trackWidth / 4
            local barY = back:getY() - 12
            local sweep = (1 - math.cos(self.now * math.pi / 900)) / 2
            self:drawRect(24, barY, trackWidth, 3, opacity * 0.22, color.r, color.g, color.b)
            self:drawRect(24 + (trackWidth - segment) * sweep, barY, segment, 3, opacity, color.r, color.g, color.b)
        end
    end

    screen:addChild(panel)
    panel:setVisible(false)
    return panel
end

local function createServerCard(screen, server)
    local card = ISPanel:new(0, 0, 0, 0)
    card:initialise()
    card.server = server
    card.scrollY = 0
    card.hoverAmount = 0
    card.hoverDurationMs = 140
    card.prerender = function(self)
        local layout = self.contentLayout
        if not layout then return end
        local opacity = self.menuOpacity or 1
        self:drawRect(0, 0, self.width, self.height, opacity * 0.78, 0.04, 0.05, 0.06)
        local target = not screen.apocBRLogin and self:isMouseOver() and 1 or 0
        local elapsed = math.max(0, UIManager.getMillisSinceLastRender())
        local step = elapsed / self.hoverDurationMs
        if target > self.hoverAmount then
            self.hoverAmount = math.min(target, self.hoverAmount + step)
        else
            self.hoverAmount = math.max(target, self.hoverAmount - step)
        end
        local themeColor = self.server.themeColor or SERVER_THEMES.default
        local padding = layout.padding
        local inset = padding / 2 - 2 + self.hoverAmount * 4
        self:drawRectBorder(inset, inset, self.width - inset * 2,
            self.height - inset * 2, opacity * (0.8 + self.hoverAmount * 0.2),
            themeColor.r, themeColor.g, themeColor.b)
        if self.measuredTicketState ~= self.ticketState or self.ticketLayout ~= layout then
            if self.measuredTicketState ~= self.ticketState then self.scrollY = 0 end
            self.measuredTicketState = self.ticketState
            self.ticketLayout = layout
            self.ticketLines = self.ticketState and wrapText(self.ticketState, UIFont.Small, layout.textWidth) or {}
        end

        local gap = layout.gap
        local lineHeight = layout.smallLineHeight
        local connectY = self.height - padding - layout.connectHeight
        local viewportHeight = connectY - gap - padding
        local ticketHeight = #self.ticketLines > 0 and #self.ticketLines * lineHeight + gap or 0
        self.maxScroll = math.max(0, layout.contentHeight + ticketHeight - viewportHeight)
        self.scrollY = math.min(self.scrollY, self.maxScroll)
        if viewportHeight > 0 then
            if self.maxScroll > 0 then
                self:setStencilRect(padding, padding, self.width - padding * 2, viewportHeight)
            end
            local y = padding - self.scrollY
            y = drawLines(self, self.ticketLines, padding, y, UIFont.Small, lineHeight, 0.85, 0.88, 0.92, opacity)
            if ticketHeight > 0 then y = y + gap end
            y = drawLines(self, layout.title, self.width / 2, y, layout.titleFont,
                layout.titleLineHeight, themeColor.r, themeColor.g, themeColor.b, opacity, true)
            y = drawLines(self, layout.body, padding, y + gap, layout.bodyFont,
                layout.bodyLineHeight, 0.9, 0.9, 0.9, opacity)
            local infoY = math.max(y + gap, padding + viewportHeight - #layout.info * lineHeight)
            drawLines(self, layout.info, padding, infoY, UIFont.Small, lineHeight, 0.9, 0.92, 0.96, opacity)

            if self.maxScroll > 0 then
                self:clearStencilRect()
                local thumbHeight = math.min(viewportHeight, math.max(12,
                    viewportHeight * viewportHeight / (viewportHeight + self.maxScroll)))
                local thumbY = padding + (viewportHeight - thumbHeight) * self.scrollY / self.maxScroll
                self:drawRect(self.width - padding - 3, padding, 3, viewportHeight, opacity * 0.2, 1, 1, 1)
                self:drawRect(self.width - padding - 3, thumbY, 3, thumbHeight,
                    opacity * 0.85, themeColor.r, themeColor.g, themeColor.b)
            end
        end
        if self.hoverAmount > 0.05 and connectY >= 0 then
            local alpha = opacity * math.min(1, self.hoverAmount * 1.5)
            self:drawRect(padding, connectY, self.width - padding * 2, layout.connectHeight,
                alpha * 0.9, themeColor.r * 0.22, themeColor.g * 0.22, themeColor.b * 0.22)
            drawLines(self, layout.connect, self.width / 2, connectY + gap / 2,
                UIFont.Small, lineHeight, 1, 1, 1, alpha, true)
        end
    end
    card.onMouseWheel = function(self, delta)
        if screen.apocBRLogin or not self.maxScroll or self.maxScroll <= 0 then return false end
        self.scrollY = math.max(0, math.min(self.maxScroll,
            self.scrollY + delta * self.contentLayout.bodyLineHeight * 3))
        return true
    end
    card.onMouseDown = function(self)
        ApocBRMainMenu.connectToServer(self.server, self)
        return true
    end
    screen:addChild(card)
    card:setVisible(screen.bottomPanel:isVisible())
    return card
end

local function createMenuControls(screen)
    require "ISUI/ISButton"
    require "ISUI/ISTickBox"

    local padding, gap = 12, 8
    local textManager = getTextManager()
    local buttonHeight = textManager:getFontHeight(UIFont.Small) + 12
    local dashboardTitle = getText("UI_ApocBR_Dashboard_Title")
    local proxyLabel = getText("UI_ApocBR_Dashboard_UseProxy")
    local backLabel = getText("UI_ApocBR_Dashboard_Back")

    local controls = ISPanel:new(0, 0, 0, 0)
    controls:initialise()
    controls.backgroundColor = { r = 0.04, g = 0.05, b = 0.06, a = 0.88 }

    local checkbox = ISTickBox:new(padding, padding + buttonHeight + gap, 0, 16, nil, nil,
        setProxyPreference)
    checkbox:initialise()
    checkbox.autoWidth = true
    checkbox:addOption(proxyLabel)
    checkbox:setSelected(1, ApocBRMainMenu.proxyEnabled == true)
    local controlWidth = math.max(checkbox:getWidth(), textManager:MeasureStringX(UIFont.Small, dashboardTitle) + 20)
    controls:setWidth(controlWidth + padding * 2)
    controls:setHeight(checkbox:getBottom() + padding)

    local titleHeight = textManager:getFontHeight(UIFont.Large)
    local dashboardWidth = math.max(320, textManager:MeasureStringX(UIFont.Large, dashboardTitle) + padding * 2,
        textManager:MeasureStringX(UIFont.Small, backLabel) + padding * 2 + 20)
    local dashboard = ISPanel:new(0, 0, dashboardWidth, padding * 2 + titleHeight + gap + buttonHeight)
    dashboard:initialise()
    dashboard.backgroundColor = controls.backgroundColor
    dashboard.prerender = function(self)
        ISPanel.prerender(self)
        self:drawTextCentre(dashboardTitle, self.width / 2, padding, 1, 1, 1, 1, UIFont.Large)
    end

    local open = ISButton:new(padding, padding, controlWidth, buttonHeight, dashboardTitle, screen, function(target)
        target.bottomPanel:setVisible(false)
        dashboard:setVisible(true)
    end)
    open:initialise()
    local back = ISButton:new(padding, padding + titleHeight + gap, dashboardWidth - padding * 2, buttonHeight,
        backLabel, screen, function(target) target.bottomPanel:setVisible(true) end)
    back:initialise()
    controls:addChild(open)
    controls:addChild(checkbox)
    dashboard:addChild(back)
    screen:addChild(controls)
    screen:addChild(dashboard)
    controls:setVisible(screen.bottomPanel:isVisible())
    dashboard:setVisible(false)
    screen.apocBRControls = controls
    screen.apocBRDashboard = dashboard
end

local function customizeTitleMenu(screen)
    if not hasApocBRClientApi() or not screen or screen.inGame then
        return
    end

    screen.apocBRCustomMenu = true
    local development = ApocBRClientApi.status and ApocBRClientApi.status().development == true
    if not screen.apocBRControls and supportsProxy() then
        createMenuControls(screen)
        screen.apocBRLayout = nil
    end

    local hiddenOptions = {
        screen.latestSaveOption,
        screen.loadOption,
        screen.tutorialOption,
        screen.survivalOption,
        screen.onlineOption,
        screen.onlineCoopOption,
        screen.modsOption,
        screen.workshopOption,
        screen.creditOption,
        screen.returnOption,
        screen.scoreOption,
        screen.inviteOption,
    }
    for _, option in pairs(hiddenOptions) do
        if option then
            option:setVisible(false)
        end
    end

    if screen.optionsOption then
        screen.optionsOption:setVisible(true)
    end
    if screen.exitOption then
        screen.exitOption:setVisible(true)
    end

    if not screen.apocBRCards or screen.apocBRRebuildCards then
        for _, card in ipairs(screen.apocBRCards or {}) do
            screen:removeChild(card)
        end
        screen.apocBRCards = {}
        local servers = ApocBRMainMenu.servers
        if development then
            screen.apocBRLocalServer = {
                name = getText("UI_ApocBR_LocalServer_Name"),
                description = getText("UI_ApocBR_LocalServer_Description"),
                ip = "127.0.0.1",
                port = "16261",
            }
            servers = { screen.apocBRLocalServer }
        end
        for index, server in ipairs(servers) do
            screen.apocBRCards[index] = createServerCard(screen, server)
        end
        screen.apocBRRebuildCards = false
        screen.apocBRLayout = nil
        if screen.apocBRLoginPanel then screen.apocBRLoginPanel:bringToTop() end
    end
    if not screen.apocBRLoginPanel then screen.apocBRLoginPanel = createLoginPanel(screen) end
end

local function measureMenu(screen, width, height)
    local textManager = getTextManager()
    local gap = math.max(8, math.min(24, math.floor(math.min(width / 72, height / 44))))
    local menuFont = height < 900 and UIFont.Medium or UIFont.Large
    local footerWidth, footerHeight = 0, 0
    for _, option in pairs({ screen.optionsOption, screen.exitOption }) do
        option.font = menuFont
        option:setHeightToFont(textManager:getFontHeight(menuFont) + 8)
        footerWidth = math.max(footerWidth, textManager:MeasureStringX(menuFont, option.translation or option.name))
    end
    if screen.optionsOption then
        screen.optionsOption:setY(0)
        footerHeight = screen.optionsOption:getHeight()
    end
    if screen.exitOption then
        screen.exitOption:setY(footerHeight > 0 and footerHeight + 4 or 0)
        footerHeight = screen.exitOption:getBottom()
    end
    local footerBottom = screen.versionBtn and screen.versionBtn:getY() - 6 or height - gap
    local footerY = footerBottom - footerHeight
    local contentBottom = footerY
    for _, control in pairs({ screen.termsOfService, screen.resetLua, screen.reportBug }) do
        contentBottom = math.min(contentBottom, control:getY())
    end

    local warningWidth = math.min(width - gap * 2, 1200)
    local warningTextWidth = warningWidth - 32
    local warningTitle, warningText = {}, {}
    if not screen.apocBRLocalServer then
        warningTitle = wrapText(getText("UI_ApocBR_Server_SwitchWarning_Title"), UIFont.Medium, warningTextWidth)
        warningText = wrapText(getText("UI_ApocBR_Server_SwitchWarning_Text"), UIFont.Small, warningTextWidth)
    end
    local warningTitleLineHeight = textManager:getFontHeight(UIFont.Medium)
    local warningTextLineHeight = textManager:getFontHeight(UIFont.Small)
    local warningHeight = #warningTitle > 0
        and 26 + #warningTitle * warningTitleLineHeight + #warningText * warningTextLineHeight or 0
    local cards = screen.apocBRCards
    local hasCards = #cards > 0
    local warningGap = hasCards and warningHeight > 0 and math.min(16, gap) or 0
    local cardBottom = contentBottom - gap - warningGap - warningHeight
    -- Keep a usable card viewport when large fonts take up more warning space.
    local minimumCardHeight = hasCards and math.max(132, warningTitleLineHeight + warningTextLineHeight + 44) or 0
    local controls = screen.apocBRControls
    local dashboard = screen.apocBRDashboard
    local controlsHeight, maxLogoWidth = 0, width
    if controls then
        controls:setX(gap)
        controls:setY(gap)
        dashboard:setX(math.floor((width - dashboard:getWidth()) / 2))
        dashboard:setY(math.floor((height - dashboard:getHeight()) / 2))
        controlsHeight = controls:getHeight()
        maxLogoWidth = math.max(0, width - (controls:getRight() + gap) * 2)
    end

    local maxLogoHeight = math.max(0, cardBottom - gap * 2 - minimumCardHeight)
    local logo = screen.logoTexture
    local scale = math.min(width / 3840, height / 2160, maxLogoWidth / logo:getWidth(),
        math.min(height * 0.15, maxLogoHeight) / logo:getHeight())
    local logoWidth = logo:getWidth() * scale
    local logoHeight = logo:getHeight() * scale
    local cardTop = gap * 2 + math.max(logoHeight, controlsHeight)
    local availableCardHeight = math.max(1, math.floor(cardBottom - cardTop))
    local cardHeight, cardY = 0, math.floor((cardTop + cardBottom) / 2)
    if hasCards then
        local cardWidth = math.floor((width - gap * (#cards + 1)) / #cards)
        if screen.apocBRLocalServer then cardWidth = math.min(cardWidth, 540) end
        local startX = math.floor((width - cardWidth * #cards - gap * (#cards - 1)) / 2)
        local requiredHeight = 0
        for _, card in ipairs(cards) do
            card.contentLayout = measureServerCard(card.server, cardWidth, false)
            requiredHeight = math.max(requiredHeight, card.contentLayout.requiredHeight)
        end
        if requiredHeight > math.min(475, availableCardHeight) then
            requiredHeight = 0
            for _, card in ipairs(cards) do
                card.contentLayout = measureServerCard(card.server, cardWidth, true)
                requiredHeight = math.max(requiredHeight, card.contentLayout.requiredHeight)
            end
        end
        cardHeight = math.min(availableCardHeight, math.max(475, requiredHeight))
        cardY = math.floor(cardTop + (availableCardHeight - cardHeight) / 2)
        for index, card in ipairs(cards) do
            card:setX(startX + (index - 1) * (cardWidth + gap))
            card:setY(cardY)
            card.menuY = cardY
            card:setWidth(cardWidth)
            card:setHeight(cardHeight)
        end
    end

    return {
        width = width, height = height, logoY = gap, logoWidth = logoWidth, logoHeight = logoHeight,
        footerY = footerY, footerWidth = footerWidth, footerHeight = footerHeight,
        warningY = cardY + cardHeight + warningGap, warningWidth = warningWidth, warningHeight = warningHeight,
        warningTitle = warningTitle, warningTitleLineHeight = warningTitleLineHeight,
        warningText = warningText, warningTextLineHeight = warningTextLineHeight,
    }
end

local function updateLoginPresentation(screen, layout)
    local attempt = screen.apocBRLogin
    local menuVisible = screen.bottomPanel:isVisible()
    if not menuVisible and not (attempt and attempt.nativeVisible and not attempt.nativePrompt) then return 0 end

    local blend = screen.apocBRLoginBlend or 0
    local step = math.min(50, math.max(0, UIManager.getMillisSinceLastRender())) / LOGIN_TRANSITION_MS
    if attempt and not attempt.closing then
        blend = math.min(1, blend + step)
    else
        blend = math.max(0, blend - step)
        if blend == 0 then screen.apocBRLogin = nil end
    end
    screen.apocBRLoginBlend = blend
    local progress = ease(blend)
    local cardOpacity = menuVisible and 1 - progress or 0
    for _, card in ipairs(screen.apocBRCards) do
        card.menuOpacity = cardOpacity
        local y = card.menuY + math.floor(progress * 28)
        if card:getY() ~= y then card:setY(y) end
        setVisible(card, cardOpacity > 0)
    end
    setVisible(screen.apocBRControls, menuVisible and screen.apocBRLogin == nil)

    local panel = screen.apocBRLoginPanel
    if attempt and blend > 0 then
        local now = getTimestampMs()
        if not attempt.closing then advanceLoginMessage(attempt, now) end
        panel:updateLogin(attempt, layout.width, layout.height, progress, now)
        if not panel:isVisible() then panel:setVisible(true, JoypadState.getMainMenuJoypad()) end
    else
        setVisible(panel, false)
        local joypadData = JoypadState.getMainMenuJoypad()
        if menuVisible and joypadData and joypadData.focus == panel then
            joypadData.focus = screen
            updateJoypadFocus(joypadData)
        end
    end
    return cardOpacity
end

local function layoutMenu(screen)
    if not screen.apocBRCustomMenu or not hasApocBRClientApi() then return end

    pollAuthorization(screen)
    if screen.apocBRRebuildCards then customizeTitleMenu(screen) end

    local width = getCore():getScreenWidth()
    local height = getCore():getScreenHeight()
    local layout = screen.apocBRLayout
    if not layout or layout.width ~= width or layout.height ~= height then
        layout = measureMenu(screen, width, height)
        screen.apocBRLayout = layout
    end

    -- Vanilla resets the menu position and label widths in its prerender.
    screen.bottomPanel:setX(52)
    screen.bottomPanel:setY(layout.footerY)
    screen.bottomPanel:setWidth(layout.footerWidth)
    screen.bottomPanel:setHeight(layout.footerHeight)
    if screen.optionsOption then screen.optionsOption:setWidth(layout.footerWidth) end
    if screen.exitOption then screen.exitOption:setWidth(layout.footerWidth) end

    if layout.logoHeight > 0 then
        screen:drawTextureScaled(screen.logoTexture, (width - layout.logoWidth) / 2, layout.logoY,
            layout.logoWidth, layout.logoHeight, 1, 1, 1, 1)
    end

    local cardOpacity = updateLoginPresentation(screen, layout)
    if cardOpacity == 0 or layout.warningHeight == 0 then return end
    local warningX = (width - layout.warningWidth) / 2
    screen:drawRect(warningX, layout.warningY, layout.warningWidth, layout.warningHeight, 0.88 * cardOpacity, 0.04, 0.045, 0.06)
    screen:drawRectBorder(warningX, layout.warningY, layout.warningWidth, layout.warningHeight, 0.9 * cardOpacity, 1, 0.66, 0.28)
    local y = drawLines(screen, layout.warningTitle, width / 2, layout.warningY + 10,
        UIFont.Medium, layout.warningTitleLineHeight, 1, 0.72, 0.36, cardOpacity, true)
    drawLines(screen, layout.warningText, width / 2, y + 6,
        UIFont.Small, layout.warningTextLineHeight, 0.92, 0.92, 0.92, cardOpacity, true)
end

Events.OnMainMenuEnter.Add(function()
    if not hasApocBRClientApi() then
        return
    end

    local screen = MainScreen and MainScreen.instance
    if not screen or screen.inGame then
        return
    end

    customizeTitleMenu(screen)

    if not screen.apocBRPrerenderHooked then
        local originalBottomPanelVisibility = screen.bottomPanel.setVisible
        screen.bottomPanel.setVisible = function(bottomPanel, visible, ...)
            originalBottomPanelVisibility(bottomPanel, visible, ...)
            for _, card in ipairs(screen.apocBRCards or {}) do
                card:setVisible(visible and (screen.apocBRLoginBlend or 0) < 1)
            end
            setVisible(screen.apocBRControls, visible and screen.apocBRLogin == nil)
            setVisible(screen.apocBRDashboard, false)
            if not visible then
                screen.apocBRLoginPanel:setVisible(false)
                local attempt = screen.apocBRLogin
                if attempt and not attempt.nativeLogin then
                    attempt.messageShownAt = nil
                    attempt.handoffAt = nil
                end
            end
        end

        local originalPrerender = screen.prerender
        screen.prerender = function(self, ...)
            local originalDrawTextureScaled = self.drawTextureScaled
            self.drawTextureScaled = function(panel, texture, ...)
                if texture == panel.logoTexture then
                    return
                end
                return originalDrawTextureScaled(panel, texture, ...)
            end
            originalPrerender(self, ...)
            self.drawTextureScaled = originalDrawTextureScaled
            layoutMenu(self)
        end
        screen.apocBRPrerenderHooked = true
    end
end)
