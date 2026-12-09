local Wallet = require "ApocWallet/ServerService"
local Rewards = {}
local pending = {}

local function keyPart(value)
    return (tostring(value):gsub("[^A-Za-z0-9_.-]", function(byte)
        return string.format("%%%02x", string.byte(byte))
    end))
end

function Rewards.key(kind, id, round, faction, startedAt)
    local key = "themission:" .. kind .. ":" .. keyPart(id) .. ":" .. tostring(round)
    if faction then key = key .. ":" .. keyPart(faction) .. ":" .. tostring(startedAt) end
    -- Reserve space for the exact source-server discriminator added on submission.
    if #key <= 143 then return key end

    -- Keep long UTF-8 faction names within the bridge's key limit. These
    -- products fit within Lua's exact integer range.
    local first, second = 0, 0
    for index = 1, #key do
        local byte = key:byte(index)
        first = (first * 131.0 + byte) % 2147483647
        second = (second * 137.0 + byte) % 2147483629
    end
    return string.format("themission:%s:long:%.0f:%.0f", kind, first, second)
end

function Rewards.isOnline(player)
    local onlineId = player:getOnlineID()
    return onlineId >= 0 and getPlayerByOnlineID(onlineId) == player
end

function Rewards.submit(player, claim, amount, key, onPaid, onError)
    local payment = claim.payment
    if not payment then
        payment = { amount = amount }
        claim.payment = payment
    end
    if payment.transactionId then
        return onPaid(payment.amount)
    end
    if pending[payment] then return false end

    if not payment.target then
        local reason
        payment.target, reason = Wallet.getCreditTarget(player)
        if not payment.target then
            onError(reason)
            return false
        end
    end

    -- Backend receipts are unique per account, including across source servers.
    if not payment.key then
        payment.key = string.format("%.0f:%s", payment.target.sourceServerId, key)
    end
    pending[payment] = true
    local request, errorCode = Wallet.credit(payment.target, payment.amount, "mission.reward", payment.key, function(result)
        pending[payment] = nil
        if result.ok then
            payment.transactionId = result.transactionId
            onPaid(payment.amount)
        else
            onError(result.error)
        end
    end)
    if not request then
        pending[payment] = nil
        onError(errorCode)
    end
    return false
end

return Rewards
