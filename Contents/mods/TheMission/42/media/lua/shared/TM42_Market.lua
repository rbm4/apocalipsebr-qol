-- TheMission - mercado entre jogadores (P2P).
-- O jogador anuncia itens por um preco em moedas: o item SAI do inventario na hora e fica guardado
-- no anuncio. Quem compra paga o preco; o vendedor recebe o preco menos a taxa (padrao 10%, queimada).
-- Vendedor offline recebe na carteira e e avisado no proximo login. Cancelar devolve o item.
-- Este modulo so tem constantes e regras puras (cliente e servidor usam as mesmas).
TM42 = TM42 or {}

require "TM42_Config"
require "TM42_Wallet"

TM42.MarketKey = "TM42_Market"
TM42.MARKET_DEFAULT_FEE = 10
TM42.MARKET_MAX_FEE = 50
TM42.MARKET_MAX_COUNT = 200
TM42.MARKET_DEFAULT_PER_PLAYER = 10
TM42.MARKET_MAX_LISTINGS = 500
TM42.MARKET_MAX_ORDERS = 300
TM42.MARKET_COOLDOWN_MS = 700
TM42.MARKET_MAX_PENDING_SALES = 30

local function marketSandbox(optionName)
    if SandboxVars and type(SandboxVars.TM42) == "table" then
        return SandboxVars.TM42[optionName]
    end
    return nil
end

-- Mercado ligado? (Sandbox TM42.MarketEnabled, padrao ligado)
function TM42.isMarketEnabled()
    if not TM42.ShopEnabled then
        return false
    end
    local value = marketSandbox("MarketEnabled")
    if value == nil then
        return true
    end
    return value ~= false and value ~= 0 and value ~= "false"
end

-- Taxa do mercado em % (Sandbox TM42.MarketFeePercent, 0 a 50, padrao 10).
function TM42.getMarketFeePercent()
    local value = tonumber(marketSandbox("MarketFeePercent"))
    if value == nil or value ~= value then
        value = TM42.MARKET_DEFAULT_FEE
    end
    return math.max(0, math.min(TM42.MARKET_MAX_FEE, math.floor(value)))
end

-- Maximo de anuncios ativos por jogador (Sandbox TM42.MarketMaxListings, padrao 10).
function TM42.getMarketMaxPerPlayer()
    local value = tonumber(marketSandbox("MarketMaxListings"))
    if value == nil or value ~= value then
        value = TM42.MARKET_DEFAULT_PER_PLAYER
    end
    return math.max(1, math.min(50, math.floor(value)))
end

-- Taxa e valor liquido de uma venda: a taxa e arredondada ao mais proximo e o vendedor sempre
-- recebe pelo menos 1 moeda. Devolve (taxa, liquido).
function TM42.calcMarketFee(price)
    price = math.max(0, math.floor(tonumber(price) or 0))
    local percent = TM42.getMarketFeePercent()
    local fee = math.floor(price * percent / 100 + 0.5)
    fee = math.max(0, math.min(fee, price - 1))
    if price <= 0 then
        fee = 0
    end
    return fee, math.max(0, price - fee)
end

-- Confere um anuncio (ou pedido de compra) novo. O preco e POR UNIDADE.
-- Devolve (true, tipo, quantidade, preco_unitario) ou (false, motivo).
function TM42.validateMarketListing(itemType, count, price)
    if type(itemType) ~= "string" or itemType == "" or #itemType > 120 or string.find(itemType, "[^%w%._%-]") then
        return false, "invalid_item"
    end
    if TM42.isValidItemType and not TM42.isValidItemType(itemType) then
        return false, "invalid_item"
    end
    local cleanCount = TM42.toWholeNumber(count, 0)
    if cleanCount < 1 or cleanCount > TM42.MARKET_MAX_COUNT then
        return false, "invalid_count"
    end
    local cleanPrice = TM42.toWholeNumber(price, 0)
    if cleanPrice < 1 or cleanPrice > (TM42.MAX_SHOP_PRICE or 100000000) then
        return false, "invalid_price"
    end
    return true, itemType, cleanCount, cleanPrice
end
