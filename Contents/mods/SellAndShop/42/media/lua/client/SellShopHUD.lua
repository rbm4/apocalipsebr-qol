local SHOW_SHOP_BUTTON = false
if isServer() or not SHOW_SHOP_BUTTON then return end

require "ISUI/ISButton"

SellAndShop = SellAndShop or {}
SellAndShop.ShopButton = SellAndShop.ShopButton or nil

local function openSellShop()
    if SellAndShop.toggleShop then
        SellAndShop.toggleShop()
    end
end

local function createSellShopButton()
    if SellAndShop.ShopButton then return end

    local button = ISButton:new(20, 710, 32, 32, "", nil, openSellShop)
    button:initialise()
    button:instantiate()

    -- B42-sicher: erst Tabellen setzen, dann nichts direkt mit ".a" anfassen
    button.borderColor = button.borderColor or { r = 1, g = 1, b = 1, a = 0 }
    button.backgroundColor = button.backgroundColor or { r = 0, g = 0, b = 0, a = 0 }
    button.backgroundColorMouseOver = {
    r = 1.0,
    g = 0.2,
    b = 0.2,
    a = 0.45
}
    button.backgroundColorMouseDown = button.backgroundColorMouseDown or { r = 0, g = 0, b = 0, a = 0.25 }

    button.image = getTexture("media/textures/SellShop_Icon.png")
    button.tooltip = "Abrir Loja"

    button:addToUIManager()
    SellAndShop.ShopButton = button
end

Events.OnCreatePlayer.Add(function(playerIndex)
    if playerIndex == 0 then
        createSellShopButton()
    end
end)

Events.OnGameStart.Add(createSellShopButton)