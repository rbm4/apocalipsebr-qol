-- ============================================================
--  SellAndShop | client/ShopUI.lua
--  B42.18 Multiplayer Fixed (Global Search Feature) - Modern UI Edition v1.3
-- ============================================================

SellAndShop = SellAndShop or {}
ShopWindow = ISPanel:derive("ShopWindow")

-- UI-Proportionen
local W        = 720  
local H        = 550
local PAD      = 16  
local HDR_H    = 52
local FTR_H    = 70
local CAT_W    = 220  
local SEARCH_H = 26

-- Modernes Farb-Layout
local COLOR_BG      = {r=0.10, g=0.10, b=0.13, a=0.95} 
local COLOR_BORDER  = {r=0.22, g=0.22, b=0.26, a=1.00} 
local COLOR_PRIMARY = {r=0.26, g=0.58, b=0.36, a=1.00} 

function ShopWindow:new()
    local sw = getCore():getScreenWidth()
    local sh = getCore():getScreenHeight()

    local o = ISPanel:new(
        math.floor((sw - W) / 2),
        math.floor((sh - H) / 2),
        W,
        H
    )

    setmetatable(o, self)
    self.__index = self

    o.backgroundColor = COLOR_BG
    o.borderColor     = COLOR_BORDER
    o.moveWithMouse   = true
    o.selectedEntry   = nil
    o.selectedCategory = "Dinheiro"
    o.searchText      = ""

    o.watermarkTex = getTexture("media/textures/Wasserzeichen.png")

    return o
end

function ShopWindow:initialise()
    ISPanel.initialise(self)
end

function ShopWindow:render()
    ISPanel.render(self)

    if self.watermarkTex then
        local innerX = PAD
        local innerY = HDR_H
        local innerW = W - (PAD * 2)
        local innerH = H - HDR_H - FTR_H + 8

        self:drawTextureScaled(
            self.watermarkTex, 
            innerX, 
            innerY, 
            innerW, 
            innerH, 
            0.12,   -- Alpha (12%)
            0.6,    -- R
            0.6,    -- G
            0.6     -- B
        )
    end
end

function ShopWindow:createChildren()
    ISPanel.createChildren(self)

    -- Titel
    self.lblTitle = ISLabel:new(PAD, PAD + 4, 24, "Loja & Mercado", 1.0, 1.0, 1.0, 1.0, UIFont.Medium, true)
    self:addChild(self.lblTitle)

    -- Punktestand
    self.lblPoints = ISLabel:new(W - PAD, PAD + 4, 24, "Pontos Z: 0", 0.4, 0.85, 0.4, 1.0, UIFont.Medium, false)
    self:addChild(self.lblPoints)

    -- Trennlinie Header
    local lineHeader = ISPanel:new(PAD, HDR_H - 4, W - (PAD * 2), 1)
    lineHeader.backgroundColor = COLOR_BORDER
    self:addChild(lineHeader)

    -- Kategorien-Liste
    self.listCats = ISScrollingListBox:new(PAD, HDR_H + 8, CAT_W, H - HDR_H - FTR_H - 8)
    self.listCats:initialise()
    self.listCats:setOnMouseDownFunction(self, ShopWindow.onSelectCategory)
    self.listCats.backgroundColor = {r=0.07, g=0.07, b=0.09, a=0.6}
    self.listCats.borderColor = COLOR_BORDER
    self:addChild(self.listCats)

    local itemX = PAD + CAT_W + 12
    local itemW = W - itemX - PAD

    -- Suchfeld
    self.searchBox = ISTextEntryBox:new("", itemX, HDR_H + 8, itemW, SEARCH_H)
    self.searchBox:initialise()
    self.searchBox:instantiate()
    self.searchBox.onTextChange = function()
        self.searchText = self.searchBox:getText():lower()
        self:rebuildItems()
    end
    self:addChild(self.searchBox)

    -- Item-Liste
    local listItemsY = HDR_H + 8 + SEARCH_H + 8
    local listItemsH = H - listItemsY - FTR_H

    self.listItems = ISScrollingListBox:new(itemX, listItemsY, itemW, listItemsH)
    self.listItems:initialise()
    self.listItems:instantiate()
    -------------------------------- das ist der code der die Item Icons ins spiel bringt --------------
    self.listItems.doDrawItem = function(self, y, item, alt)

    local iconSize = 24
    if item.icon then
        self:drawTextureScaled(
            item.icon,
            8,
            y + 2,
            iconSize,
            iconSize,
            1,
            1,
            1,
            1
        )
    end

    self:drawText(
        item.text,
        40,
        y + 6,
        1,
        1,
        1,
        1,
        UIFont.Small
    )

    return y + 30
end
    self.listItems:setOnMouseDownFunction(self, ShopWindow.onSelectItem)
    self.listItems.backgroundColor = {r=0.07, g=0.07, b=0.09, a=0.6}
    self.listItems.borderColor = COLOR_BORDER
    self:addChild(self.listItems)

    -- Trennlinie Footer
    local ftrY = H - FTR_H + 8
    local lineFooter = ISPanel:new(PAD, ftrY - 8, W - (PAD * 2), 1)
    lineFooter.backgroundColor = COLOR_BORDER
    self:addChild(lineFooter)

    -- Item-Beschreibung
    self.lblDesc = ISLabel:new(PAD, ftrY + 8, 20, "Selecione um item do catalogo.", 0.75, 0.75, 0.75, 1.0, UIFont.Small, true)
    self:addChild(self.lblDesc)

    local btnW = 110
    local btnH = 26

    -- KAUFEN BUTTON
    self.btnBuy = ISButton:new(W - PAD - btnW, ftrY + 4, btnW, btnH, "Comprar", self, self.buy)
    self.btnBuy:initialise()
    self.btnBuy.backgroundColor = COLOR_PRIMARY
    self.btnBuy.borderColor = {r=0.35, g=0.70, b=0.45, a=1.0}
    self:addChild(self.btnBuy)

    -- SCHLIESSEN BUTTON
    local btnCloseW = 90
    self.btnClose = ISButton:new(W - PAD - btnW - 8 - btnCloseW, ftrY + 4, btnCloseW, btnH, "Fechar", self, function(s) s:setVisible(false) end)
    self.btnClose:initialise()
    self.btnClose.backgroundColor = {r=0.18, g=0.18, b=0.22, a=1.0}
    self.btnClose.borderColor = COLOR_BORDER
    self:addChild(self.btnClose)

    self:rebuildCategories()
    self:rebuildItems()
    self:refreshPoints()
end

-- Erzwungenes Echtzeit-Update beim Offnen des Shops
function ShopWindow:setVisible(visible)
    ISPanel.setVisible(self, visible)
    if visible then
        self:refreshPoints()
    end
end

function ShopWindow:refreshPoints()
    if self.lblPoints then
        self.lblPoints:setName("Pontos Z: " .. tostring(SellAndShop.Points or 0))
    end
end

function ShopWindow:rebuildCategories()
    self.listCats:clear()
    local added = {}

    for _, entry in ipairs(SellAndShop.ShopCatalog or {}) do
        if entry.category and not added[entry.category] then
            added[entry.category] = true
            self.listCats:addItem(entry.category, entry.category)
        end
    end
end

function ShopWindow:rebuildItems()
    self.listItems:clear()
    local isSearching = (self.searchText ~= "")

    for idx, entry in ipairs(SellAndShop.ShopCatalog or {}) do
        if isSearching or entry.category == self.selectedCategory then
            local itemName = entry.name or entry.id or ""
            
            if not isSearching or string.find(itemName:lower(), self.searchText, 1, true) then
                local countText = ""
                if entry.count and entry.count > 1 then
                    countText = " (x" .. tostring(entry.count) .. ")"
                end

                local catInfo = ""
                if isSearching and entry.category then
                    catInfo = " [" .. tostring(entry.category) .. "]"
                end

                local displayName = string.format("%s%s%s  -  %s Pts.", itemName, countText, catInfo, tostring(entry.cost))
                local scriptItem = ScriptManager.instance:getSpecificItem(entry.id)
                local tex = nil

            if scriptItem then
                tex = scriptItem:getNormalTexture()
            end

local item = self.listItems:addItem(displayName, idx)
item.icon = tex
            end
        end
    end

    self.listItems:ensureVisible(0)
    self.selectedEntry = nil

    if self.lblDesc then
        self.lblDesc:setName("Selecione um item do catalogo.")
    end
end

function ShopWindow:onSelectCategory(category)
    self.selectedCategory = category
    self.searchText = ""
    if self.searchBox then self.searchBox:setText("") end
    self:rebuildItems()
end

function ShopWindow:onSelectItem(catalogIdx)
    if catalogIdx then
        self.selectedEntry = catalogIdx
        local entry = SellAndShop.ShopCatalog[catalogIdx]

        if entry then
            if entry.category and entry.category ~= self.selectedCategory then
                self.selectedCategory = entry.category
                if self.listCats and self.listCats.items then
                    for i, item in ipairs(self.listCats.items) do
                        if item.item == entry.category then
                            self.listCats.selected = i
                            break
                        end
                    end
                end
            end

            local count = ""
            if entry.count and entry.count > 1 then
                count = " x" .. tostring(entry.count)
            end

            local descText = entry.description or "Sem descricao disponivel."
            self.lblDesc:setName(string.format("%s  (%s Pontos Z%s)", descText, tostring(entry.cost), count))
        end
    end
end

function ShopWindow:buy()
    if not self.selectedEntry then
        if SellAndShop.notify then SellAndShop.notify("Nenhum item selecionado!", false) end
        return
    end

    local entry = SellAndShop.ShopCatalog[self.selectedEntry]
    if not entry then return end

    local currentPoints = SellAndShop.Points or 0
    if currentPoints < entry.cost then
        if SellAndShop.notify then 
            SellAndShop.notify("Pontos Z insuficientes! (Voce tem: " .. tostring(currentPoints) .. " | Necessario: " .. tostring(entry.cost) .. ")", false)
        end
        return
    end

    sendClientCommand("SellAndShop", "BuyItem", {
        catalogId = self.selectedEntry
    })
end

local function createShopWindow()
    local win = ShopWindow:new()
    win:initialise()
    win:addToUIManager()
    win:setVisible(false)
    SellAndShop.ShopWindow = win
    print("[SellAndShop] Modernes Shop-Fenster bereit mit angepasster Spaltenbreite und Wasserzeichen.")
end

Events.OnGameStart.Add(createShopWindow)