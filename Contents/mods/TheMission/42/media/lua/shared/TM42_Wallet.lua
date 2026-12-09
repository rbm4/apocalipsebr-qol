-- TheMission - carteira virtual (moedas) e loja.
-- O saldo vive no servidor (historico do jogador); o cliente so espelha o valor.
-- Em jogo solo, o saldo fica no modData do personagem.
TM42 = TM42 or {}

require "TM42_RewardPlan"

TM42.MAX_SHOP_ITEMS = 100
TM42.MAX_SHOP_PRICE = 100000000
-- Loja padrao (usada ate o admin salvar a propria lista no painel).
-- Preco em moedas; as missoes pagam ~43.755 moedas no total.
TM42.DefaultShopItems = {
    { id = "shop_1", type = "Base.WaterBottle", count = 1, price = 10 },
    { id = "shop_2", type = "Base.Bandage", count = 2, price = 20 },
    { id = "shop_3", type = "Base.Disinfectant", count = 1, price = 30 },
    { id = "shop_4", type = "Base.CannedSardines", count = 3, price = 30 },
    { id = "shop_5", type = "Base.Chocolate", count = 3, price = 25 },
    { id = "shop_6", type = "Base.FirstAidKit", count = 1, price = 120 },
    { id = "shop_7", type = "Base.NailsBox", count = 1, price = 40 },
    { id = "shop_8", type = "Base.Woodglue", count = 1, price = 30 },
    { id = "shop_9", type = "Base.Torch", count = 1, price = 1600 },
    { id = "shop_10", type = "Base.KitchenKnife", count = 1, price = 40 },
    { id = "shop_11", type = "Base.HandAxe", count = 1, price = 700 },
    { id = "shop_12", type = "Base.BaseballBat", count = 1, price = 700 },
    { id = "shop_13", type = "Base.Saw", count = 1, price = 2000 },
    { id = "shop_14", type = "Base.Wrench", count = 1, price = 3000 },
    { id = "shop_15", type = "Base.Crowbar", count = 1, price = 150 },
    { id = "shop_16", type = "Base.PipeWrench", count = 1, price = 1800 },
    { id = "shop_17", type = "Base.Axe", count = 1, price = 2000 },
    { id = "shop_18", type = "Base.Machete", count = 1, price = 2600 },
    { id = "shop_19", type = "Base.Bullets9mmBox", count = 1, price = 1500 },
    { id = "shop_20", type = "Base.ShotgunShellsBox", count = 1, price = 2000 },
    { id = "shop_21", type = "Base.RespiratorFilters", count = 2, price = 1500 },
    { id = "shop_22", type = "Base.Bag_Satchel", count = 1, price = 90 },
    { id = "shop_23", type = "Base.Bag_NormalHikingBag", count = 1, price = 300 },
    { id = "shop_24", type = "Base.Bag_DuffelBag", count = 1, price = 350 },
    { id = "shop_25", type = "Base.Bag_ToolBag", count = 1, price = 250 },
    { id = "shop_26", type = "Base.Shoes_HikingBoots", count = 1, price = 200 },
    { id = "shop_27", type = "Base.Shoes_ArmyBoots", count = 1, price = 350 },
    { id = "shop_28", type = "Base.Vest_Trucker", count = 1, price = 280 },
    { id = "shop_29", type = "Base.Pistol", count = 1, price = 9000 },
    { id = "shop_30", type = "Base.BookCarpentry2", count = 1, price = 600 },
    { id = "shop_31", type = "Base.BookMechanic2", count = 1, price = 1200 },
}

TM42.ShopItems = TM42.ShopItems or {}
if #TM42.ShopItems == 0 then
    for _, entry in ipairs(TM42.DefaultShopItems) do
        TM42.ShopItems[#TM42.ShopItems + 1] = { id = entry.id, type = entry.type, count = entry.count, price = entry.price }
    end
end

-- Saldo espelhado no modData do jogador.
function TM42.getWallet(modData)
    if type(modData) ~= "table" then
        return 0
    end
    return math.max(0, math.floor(tonumber(modData[TM42.Keys.wallet]) or 0))
end

function TM42.setWallet(modData, value)
    if type(modData) ~= "table" then
        return 0
    end
    local amount = math.max(0, math.floor(tonumber(value) or 0))
    modData[TM42.Keys.wallet] = amount
    return amount
end

local function cleanText(value, maxLength)
    value = tostring(value or "")
    value = string.gsub(string.gsub(value, "^%s+", ""), "%s+$", "")
    if #value > maxLength then
        value = string.sub(value, 1, maxLength)
    end
    return value
end

-- Valida a lista vinda do admin. Devolve lista limpa ou nil, motivo.
function TM42.sanitizeShopItems(source)
    if type(source) ~= "table" then
        return nil, "invalid_shop"
    end

    local items = {}
    local usedIds = {}
    local nextNumber = 1
    for _, entry in ipairs(source) do
        if type(entry) == "table" then
            if #items >= TM42.MAX_SHOP_ITEMS then
                return nil, "too_many_shop_items"
            end

            local itemType = cleanText(entry.type, 200)
            if itemType == "" or not TM42.isValidItemType(itemType) then
                return nil, "invalid_shop_item"
            end

            local count = TM42.toWholeNumber(entry.count, 1)
            if count < 1 or count > 1000 then
                return nil, "invalid_shop_count"
            end

            local price = TM42.toWholeNumber(entry.price, -1)
            if price < 0 or price > TM42.MAX_SHOP_PRICE then
                return nil, "invalid_shop_price"
            end

            local id = cleanText(entry.id, 60)
            if id == "" or usedIds[id] then
                while usedIds["shop_" .. nextNumber] do
                    nextNumber = nextNumber + 1
                end
                id = "shop_" .. nextNumber
            end
            usedIds[id] = true

            items[#items + 1] = { id = id, type = itemType, count = count, price = price }
        end
    end

    return items, nil
end

-- Aplica a lista da loja recebida do catalogo (servidor ou cliente).
function TM42.applyShopSnapshot(source)
    local items = {}
    for _, entry in ipairs(type(source) == "table" and source or {}) do
        if type(entry) == "table" and entry.type and entry.id then
            items[#items + 1] = {
                id = tostring(entry.id),
                type = tostring(entry.type),
                count = math.max(1, math.floor(tonumber(entry.count) or 1)),
                price = math.max(0, math.floor(tonumber(entry.price) or 0))
            }
        end
    end
    TM42.ShopItems = items
    return items
end

function TM42.getShopItems()
    return TM42.ShopItems or {}
end

function TM42.getShopItem(id)
    id = tostring(id or "")
    for _, entry in ipairs(TM42.ShopItems or {}) do
        if entry.id == id then
            return entry
        end
    end
    return nil
end

-- ---------------------------------------------------------------------------
-- Categorias da loja (automaticas: nao ficam gravadas na loja, entao tambem valem
-- para lojas que o admin ja salvou). Usa a categoria do proprio item do jogo e,
-- se ela nao existir ou nao for conhecida, o nome do item.
-- ---------------------------------------------------------------------------
TM42.SHOP_CATEGORIES = { "food", "medical", "weapons", "ammo", "tools", "clothing", "bags", "books", "other" }

local SHOP_BY_DISPLAY = {
    Food = "food", Water = "food", Cooking = "food",
    FirstAid = "medical", Bandage = "medical",
    Weapon = "weapons", ToolWeapon = "weapons", WeaponPart = "weapons",
    Ammo = "ammo",
    Clothing = "clothing", Appearance = "clothing", Accessory = "clothing",
    Bag = "bags",
    Literature = "books", SkillBook = "books",
    Tool = "tools", Material = "tools", WeaponCrafting = "tools", Electronics = "tools",
    Communications = "tools", Lightsource = "tools", Camping = "tools", Fishing = "tools",
    Trapping = "tools", Gardening = "tools", Paint = "tools", Household = "tools",
    Instrument = "tools", Cartography = "tools", Container = "tools"
}

local SHOP_BY_TYPE = { Food = "food", Weapon = "weapons", Clothing = "clothing", Container = "bags", Literature = "books" }

-- Palavras do nome do item (sem o "Base."), usadas so quando o jogo nao informa a categoria.
local SHOP_NAME_RULES = {
    { "ammo", { "bullets", "shells", "ammo" }, {} },
    { "bags", { "satchel", "briefcase", "backpack" }, { "^bag_" } },
    { "books", { "book", "magazine" }, { "mag%d" } },
    { "clothing", { "boots", "hoodie", "boilersuit", "helmet", "wristwatch", "underwear", "apron", "scarf" },
        { "^shoes_", "^vest_", "^hat_", "^jacket_", "^trousers_", "^shirt_", "^tshirt_", "^gloves_", "^socks_", "^jumper_", "^dress_", "^skirt_", "^shorts_", "^glasses_", "^mask_", "^coat_", "^suit_", "^belt" } },
    { "medical", { "bandage", "disinfectant", "firstaid", "pills", "antibio", "painkill", "suture", "tweezers", "scalpel", "splint", "alcohol", "gauze", "vitamins" }, {} },
    { "weapons", { "pistol", "revolver", "rifle", "shotgun", "knife", "machete", "baseballbat", "spear", "sword", "katana" }, { "axe$", "^axe" } },
    { "food", { "water", "canned", "chocolate", "soda", "juice", "bread", "candy", "beans", "soup", "tuna", "sardines", "apple", "banana", "cheese", "egg", "milk" }, {} },
    { "tools", { "nail", "glue", "torch", "hammer", "saw", "wrench", "crowbar", "screwdriver", "plank", "tape", "rope", "flashlight", "battery", "respirator" }, {} }
}

local function shopCategoryByName(fullType)
    local name = string.lower(string.match(tostring(fullType or ""), "([^%.]+)$") or "")
    for _, rule in ipairs(SHOP_NAME_RULES) do
        for _, word in ipairs(rule[2]) do
            if string.find(name, word, 1, true) then
                return rule[1]
            end
        end
        for _, pattern in ipairs(rule[3]) do
            if string.find(name, pattern) then
                return rule[1]
            end
        end
    end
    return nil
end

local shopCategoryCache = {}

-- Categoria do item da loja: uma das TM42.SHOP_CATEGORIES ("other" quando nao ha como saber).
function TM42.getShopCategory(fullType)
    fullType = tostring(fullType or "")
    local cached = shopCategoryCache[fullType]
    if cached then
        return cached
    end

    local category = nil
    local scriptItem = TM42.findScriptItem and TM42.findScriptItem(fullType) or nil
    if scriptItem then
        local okCategory, displayCategory = pcall(function() return scriptItem:getDisplayCategory() end)
        if okCategory and type(displayCategory) == "string" then
            category = SHOP_BY_DISPLAY[displayCategory]
        end
        if not category then
            local okType, typeString = pcall(function() return scriptItem:getTypeString() end)
            if okType and type(typeString) == "string" then
                category = SHOP_BY_TYPE[typeString]
            end
        end
    end
    local byName = shopCategoryByName(fullType)
    -- Serra, chave inglesa, pe de cabra etc. sao "arma" para o jogo mas ferramenta para o jogador:
    -- se o nome diz claramente ferramenta, vale o nome.
    if category == "weapons" and byName == "tools" then
        category = "tools"
    end
    category = category or byName or "other"
    shopCategoryCache[fullType] = category
    return category
end

-- Texto de saldo ("1.250 moedas").
function TM42.formatCoins(value)
    local number = math.max(0, math.floor(tonumber(value) or 0))
    local text = tostring(number)
    local formatted = string.reverse((string.gsub(string.reverse(text), "(%d%d%d)", "%1.")))
    if string.sub(formatted, 1, 1) == "." then
        formatted = string.sub(formatted, 2)
    end
    return formatted
end

-- ---------------------------------------------------------------------------
-- Transferencia de moedas entre jogadores (valores usados por cliente e servidor)
-- ---------------------------------------------------------------------------
TM42.TRANSFER_FEE_PERCENT = 5
TM42.TRANSFER_COOLDOWN_SECONDS = 60
TM42.TRANSFER_MIN_AMOUNT = 2
TM42.MAX_WALLET = 1000000000

-- Taxa (queimada) de um envio: 5% arredondado para baixo, no minimo 1 moeda.
function TM42.calcTransferFee(amount)
    amount = math.max(0, math.floor(tonumber(amount) or 0))
    if amount < TM42.TRANSFER_MIN_AMOUNT then
        return 0
    end
    return math.max(1, math.floor(amount * TM42.TRANSFER_FEE_PERCENT / 100))
end

-- Devolve taxa e valor liquido que o destinatario recebe.
function TM42.calcTransfer(amount)
    amount = math.max(0, math.floor(tonumber(amount) or 0))
    local fee = TM42.calcTransferFee(amount)
    return fee, math.max(0, amount - fee)
end
