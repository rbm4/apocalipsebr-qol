require "ISUI/ISPanel"
require "ISUI/ISTickBox"

ApocBRProxyLease = {}
local api = ApocBRClientApi
local dashboard = {}
local session
local STATUS_REFRESH_MS = 15000
local WARNING_MS = 300000
local RENEW_MS = 25000
local RETRY_MS = 3000
local DISCOVERY_MS = 60000

local function remaining(lease, now)
    return lease and lease.deadline and math.max(0, lease.deadline - now)
end

local function countdown(millis)
    local seconds = math.ceil(millis / 1000)
    local hours = math.floor(seconds / 3600)
    local minutes = math.floor(seconds / 60) % 60
    if hours > 0 then return string.format("%d:%02d:%02d", hours, minutes, seconds % 60) end
    return string.format("%d:%02d", minutes, seconds % 60)
end

local function readStatus(result, now)
    if not result.ok then return nil end
    if result.remainingMillis then result.deadline = now + result.remainingMillis end
    return result
end

function ApocBRProxyLease.openDashboard()
    dashboard.nextRequest = 0
end

function ApocBRProxyLease.drawDashboard(panel, x, y)
    local now = getTimestampMs()
    if api and api.requestProxyLease then
        if dashboard.request then
            local result = api.pollProxy(dashboard.request)
            if result then
                dashboard.request = nil
                dashboard.checked = true
                dashboard.lease = readStatus(result, now)
            end
        elseif not dashboard.nextRequest or now >= dashboard.nextRequest then
            dashboard.request = api.requestProxyLease()
            dashboard.checked = dashboard.checked or not dashboard.request
            dashboard.nextRequest = now + STATUS_REFRESH_MS
        end
    else
        dashboard.checked = true
    end

    local lease = dashboard.lease
    local status
    if not lease then
        status = getText(dashboard.checked and "UI_ApocBR_Lease_Unavailable" or "UI_ApocBR_Lease_Loading")
    elseif lease.state == "ACTIVE" then
        local millis = remaining(lease, now)
        status = millis and getText("UI_ApocBR_Lease_Active", countdown(millis))
            or getText("UI_ApocBR_Lease_ActiveUnknown")
    else
        local keys = {
            STARTING = "UI_ApocBR_Lease_Starting",
            STOPPING = "UI_ApocBR_Lease_Stopping",
            STOPPED = "UI_ApocBR_Lease_Stopped",
        }
        status = getText(keys[lease.state] or "UI_ApocBR_Lease_Unavailable")
    end
    panel:drawText(status, x, y, 1, 1, 1, 1, UIFont.Small)
    if lease then
        panel:drawText(getText("UI_ApocBR_Lease_ActivationCost", lease.credits, lease.hours),
            x, y + getTextManager():getFontHeight(UIFont.Small) + 4, 1, 1, 1, 1, UIFont.Small)
    end
end

local function createNotice(state)
    local padding = 10
    local label = getText("UI_ApocBR_Lease_AutoRenew")
    local metrics = getTextManager()
    local line = metrics:getFontHeight(UIFont.Small)
    local width = math.max(300, metrics:MeasureStringX(UIFont.Small, label) + padding * 2 + 24)
    local panel = ISPanel:new(getCore():getScreenWidth() - width - 14, 85, width, padding * 2 + line * 3 + 14)
    panel:initialise()
    panel.backgroundColor = { r = 0.05, g = 0.06, b = 0.07, a = 0.95 }
    local checkbox = ISTickBox:new(padding, padding + (line + 4) * 2, width - padding * 2, line + 4,
        nil, state, function(target, _, selected)
            target.renewHours = selected and target.lease.hours or nil
            target.renewCredits = selected and target.lease.credits or nil
            target.renewFailure = nil
        end)
    checkbox:initialise()
    checkbox:addOption(label)
    panel:addChild(checkbox)
    panel.checkbox = checkbox
    panel.prerender = function(self)
        self:setX(math.max(0, getCore():getScreenWidth() - self.width - 14))
        ISPanel.prerender(self)
        local lease = state.lease
        self:drawText(getText("UI_ApocBR_Lease_Warning", countdown(remaining(lease, getTimestampMs()) or 0)),
            padding, padding, 1, 0.8, 0.4, 1, UIFont.Small)
        local text = state.renewFailure and getText(state.renewFailure)
            or getText("UI_ApocBR_Lease_RenewCost", lease.credits, lease.hours)
        self:drawText(text, padding, padding + line + 4, 1, 1, 1, 1, UIFont.Small)
    end
    panel:addToUIManager()
    return panel
end

local function stopTracking()
    if session and session.notice then session.notice:removeFromUIManager() end
    session = nil
end

local function updateNotice(state, millis)
    if millis and millis > 0 and millis <= WARNING_MS then
        if not state.notice then state.notice = createNotice(state) end
        state.notice.checkbox:setSelected(1, state.renewHours ~= nil)
    elseif state.notice then
        state.notice:removeFromUIManager()
        state.notice = nil
    end
end

local function handleResult(state, result, now)
    local lease = readStatus(result, now)
    if lease and lease.state == "ACTIVE" and lease.ip == state.address and lease.deadline then
        if state.renewHours and (lease.hours ~= state.renewHours or lease.credits ~= state.renewCredits) then
            state.renewHours = nil
            state.renewCredits = nil
        end
        if not state.lease or lease.expiryVersion ~= state.lease.expiryVersion
                or lease.hours ~= state.lease.hours or lease.credits ~= state.lease.credits then
            state.renewFailure = nil
        end
        state.lease = lease
        state.nextRequest = now + STATUS_REFRESH_MS
    elseif result.ok and (lease.state ~= "ACTIVE" or (lease.ip and lease.ip ~= state.address)) then
        stopTracking()
    elseif state.renewRequest and (result.status == 402 or result.status == 400 or result.status == 403) then
        state.renewHours = nil
        state.renewCredits = nil
        state.renewFailure = result.status == 402 and "UI_ApocBR_Lease_RenewFunds" or "UI_ApocBR_Lease_RenewFailed"
    elseif state.renewRequest then
        -- A competing renewal or a lost reply can leave this client with an old expiry.
        state.refreshLease = true
        state.nextRequest = now
    end
end

local function updateSession()
    local state = session
    if not state then return end
    if not isClient() or api.proxyGameAddress() ~= state.address then
        stopTracking()
        return
    end

    local now = getTimestampMs()
    if not state.lease and now >= state.discoveryDeadline then
        stopTracking()
        return
    end
    if state.request then
        local result = api.pollProxy(state.request)
        if result then
            handleResult(state, result, now)
            state.request = nil
            state.renewRequest = false
        end
        if session ~= state then return end
    end

    local lease = state.lease
    local millis = remaining(lease, now)
    updateNotice(state, millis)
    if state.request then return end

    if state.refreshLease then
        if now >= state.nextRequest then
            state.request = api.requestProxyLease()
            state.refreshLease = state.request == nil
            state.nextRequest = now + RETRY_MS
        end
    elseif millis and millis > 0 and millis <= RENEW_MS and state.renewHours and now >= state.nextRenew then
        state.request = api.requestProxyRenewal(lease.activationId, lease.expiryVersion,
            state.renewHours, state.renewCredits)
        state.renewRequest = state.request ~= nil
        state.nextRenew = now + RETRY_MS
        state.nextRequest = now + RETRY_MS
    elseif now >= state.nextRequest and (not millis or millis > RENEW_MS or millis == 0 or not state.renewHours) then
        state.request = api.requestProxyLease()
        state.nextRequest = now + STATUS_REFRESH_MS
    end
end

if api and api.requestProxyLease and api.requestProxyRenewal and api.proxyGameAddress then
    Events.OnGameStart.Add(function()
        stopTracking()
        local address = isClient() and api.proxyGameAddress()
        if address and address:match("^%d+%.%d+%.%d+%.%d+$") then
            session = { address = address, nextRequest = 0, nextRenew = 0,
                discoveryDeadline = getTimestampMs() + DISCOVERY_MS }
        end
    end)
    Events.OnTickEvenPaused.Add(updateSession)
    Events.OnDisconnect.Add(stopTracking)
    Events.OnMainMenuEnter.Add(stopTracking)
end
