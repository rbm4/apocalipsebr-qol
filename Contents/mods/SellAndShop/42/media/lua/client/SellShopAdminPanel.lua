-- ============================================================
--  SellAndShop | client/SellShopAdminPanel.lua
-- ============================================================

if isServer() then return end

pcall(require, "ISUI/ISPanel")
pcall(require, "ISUI/ISButton")
pcall(require, "ISUI/ISComboBox")
pcall(require, "ISUI/ISTextEntryBox")

SellShopAdminPanel = ISPanel:derive("SellShopAdminPanel")
SellShopAdminPanel.instance = nil

function SellShopAdminPanel:new(x, y, width, height)
    local o = ISPanel:new(x, y, width, height)
    setmetatable(o, self)
    self.__index = self
    o.backgroundColor = {r=0.1, g=0.1, b=0.1, a=0.95}
    o.borderColor = {r=0.4, g=0.4, b=0.4, a=1}
    o.moveWithMouse = true
    return o
end

local function getOnlineUsernames()
    local names = {}
    local players = getOnlinePlayers and getOnlinePlayers()
    if players then
        if type(players) == "table" then
            for _, p in ipairs(players) do
                if p and p.getUsername then table.insert(names, p:getUsername()) end
            end
        elseif players.size and players.get then
            for i = 0, players:size() - 1 do
                local p = players:get(i)
                if p and p.getUsername then table.insert(names, p:getUsername()) end
            end
        end
    end
    table.sort(names)
    return names
end

function SellShopAdminPanel:initialise()
    ISPanel.initialise(self)
end

function SellShopAdminPanel:createChildren()
    self.titleLabel = ISLabel:new(15, 10, 20, "Painel Admin SellAndShop", 1, 1, 1, 1, UIFont.Medium, true)
    self:addChild(self.titleLabel)

    self.playerLabel = ISLabel:new(15, 45, 20, "Jogador:", 0.8, 0.8, 0.8, 1, UIFont.Small, true)
    self:addChild(self.playerLabel)

    self.playerSelect = ISComboBox:new(85, 42, 140, 22, self, function(target, combo)
        local selected = combo:getSelectedText()
        if selected and selected ~= "" and selected ~= "Laden..." then
            target.balanceLabel:setName("Pontos Z na conta: Carregando...")
            sendClientCommand("SellAndShop", "AdminGetPoints", { username = selected })
        end
    end)
    self.playerSelect:initialise()
    self:addChild(self.playerSelect)

    self.balanceLabel = ISLabel:new(15, 75, 20, "Pontos Z na conta: Carregando...", 0.3, 0.9, 0.4, 1, UIFont.Medium, true)
    self:addChild(self.balanceLabel)

    self.amountLabel = ISLabel:new(15, 112, 20, "Quantidade:", 0.8, 0.8, 0.8, 1, UIFont.Small, true)
    self:addChild(self.amountLabel)

    self.amountEntry = ISTextEntryBox:new("100", 85, 110, 140, 24)
    self.amountEntry:initialise()
    self.amountEntry:instantiate()
    self.amountEntry:setOnlyNumbers(true)
    self:addChild(self.amountEntry)

    -- Button: Punkte hinzufugen
    self.giveBtn = ISButton:new(15, 150, 100, 28, "Dar (+)", self, function(target)
        local selectedPlayer = target.playerSelect:getSelectedText()
        if not selectedPlayer or selectedPlayer == "" or selectedPlayer == "Laden..." then return end
        
        local amt = tonumber(target.amountEntry:getText()) or 0
        if amt > 0 then
            sendClientCommand("SellAndShop", "AdminAddPoints", { username = selectedPlayer, amount = amt })
        end
    end)
    self.giveBtn:initialise()
    self.giveBtn.backgroundColor = {r=0.15, g=0.4, b=0.15, a=1.0}
    self:addChild(self.giveBtn)

    -- Button: Punkte abziehen
    self.takeBtn = ISButton:new(125, 150, 100, 28, "Remover (-)", self, function(target)
        local selectedPlayer = target.playerSelect:getSelectedText()
        if not selectedPlayer or selectedPlayer == "" or selectedPlayer == "Laden..." then return end
        
        local amt = tonumber(target.amountEntry:getText()) or 0
        if amt > 0 then
            sendClientCommand("SellAndShop", "AdminAddPoints", { username = selectedPlayer, amount = -amt })
        end
    end)
    self.takeBtn:initialise()
    self.takeBtn.backgroundColor = {r=0.5, g=0.15, b=0.15, a=1.0}
    self:addChild(self.takeBtn)

    -- Schliessen Button
    self.closeBtn = ISButton:new(15, 195, 210, 25, "Fechar Janela", self, function(target)
        target:setVisible(false)
    end)
    self.closeBtn:initialise()
    self:addChild(self.closeBtn)

    self:refreshPlayers()
end

function SellShopAdminPanel:refreshPlayers()
    self.playerSelect:clear()
    local names = getOnlineUsernames()
    for _, name in ipairs(names) do
        self.playerSelect:addOption(name)
    end
    
    if #names > 0 then
        sendClientCommand("SellAndShop", "AdminGetPoints", { username = names[1] })
    else
        self.balanceLabel:setName("Nenhum jogador online")
    end
end

local function openAdminPanel()
    if SellShopAdminPanel.instance then
        SellShopAdminPanel.instance:setVisible(false)
        SellShopAdminPanel.instance = nil
    end
    
    local ui = SellShopAdminPanel:new(250, 250, 240, 235)
    ui:initialise()
    ui:addToUIManager()
    ui:setVisible(true)
    SellShopAdminPanel.instance = ui
end

local installedHook = false
local function injectIntoAdminPanel()
    if installedHook then return true end
    if not ISAdminPanelUI then return false end

    if ISAdminPanelUI.createChildren then
        local old_createChildren = ISAdminPanelUI.createChildren
        function ISAdminPanelUI:createChildren(...)
            old_createChildren(self, ...)
            
            local btnY = 300
            if self.cancel then
                btnY = self.cancel:getBottom()
            end
            
            self.sasAdminBtn = ISButton:new(10, btnY + 10, self.width - 20, 25, "Gerenciar Pontos (SellAndShop)", self, openAdminPanel)
            self.sasAdminBtn:initialise()
            self:addChild(self.sasAdminBtn)
            
            if self.setHeight then
                self:setHeight(self.sasAdminBtn:getBottom() + 20)
            end
        end
        installedHook = true
    end
    return installedHook
end

local function checkAdminPanelTick()
    if not ISAdminPanelUI then
        pcall(require, "ISUI/AdminPanel/ISAdminPanelUI")
    end
    if injectIntoAdminPanel() then
        Events.OnTick.Remove(checkAdminPanelTick)
    end
end

Events.OnTick.Add(checkAdminPanelTick)