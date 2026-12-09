-- TheMission - aviso na tela da emboscada: contagem regressiva e progresso do extermino.
-- Texto em Lua so em ASCII; os acentos ficam nos arquivos Translate (IG_UI.json).
TM42 = TM42 or {}

local Hud = {}
TM42.AmbushHud = Hud

local FALLBACK = {
    IGUI_TM42_Ambush_Countdown = "Prepare-se!",
    IGUI_TM42_Ambush_Fight = "Elimine os zumbis",
    IGUI_TM42_Ambush_Done = "Emboscada vencida!",
    IGUI_TM42_Ambush_Return = "Todos eliminados. Volte ao local para concluir.",
    IGUI_TM42_Ambush_Cancel_Left = "Voce saiu do local. Emboscada cancelada.",
    IGUI_TM42_Ambush_Cancel_Dead = "Emboscada cancelada.",
    IGUI_TM42_Ambush_Cancel_Far = "Voce se afastou demais. Missao abandonada.",
    IGUI_TM42_Ambush_Cancel_Timeout = "Tempo esgotado. Missao abandonada.",
    IGUI_TM42_Ambush_Cancel_SpawnFailed = "Nao foi possivel iniciar a emboscada. Saia do local e volte.",
    IGUI_TM42_Ambush_Cancel_Generic = "Emboscada cancelada.",
}

-- getText sem argumentos so com chaves sem %1 (evita aviso de formato no log).
local function text(key)
    local value = getText and getText(key) or nil
    if not value or value == "" or value == key then
        return FALLBACK[key] or key
    end
    return value
end

local function nowMs()
    return getTimestampMs and getTimestampMs() or 0
end

local state = nil -- { mode = "countdown"|"fight"|"message", endsAt, killed, total, message, until }
local panel = nil

local function halo(tone, message)
    local player = getPlayer and getPlayer() or nil
    if not player or not message or message == "" then
        return
    end
    if HaloTextHelper then
        if tone == "good" and HaloTextHelper.addGoodText then
            HaloTextHelper.addGoodText(player, message)
            return
        elseif tone == "bad" and HaloTextHelper.addBadText then
            HaloTextHelper.addBadText(player, message)
            return
        elseif HaloTextHelper.addText then
            HaloTextHelper.addText(player, message)
            return
        end
    end
    if player.HaloText then
        player:HaloText(message, 255, 255, 255)
    end
end

local function playTick()
    if getSoundManager then
        pcall(function() getSoundManager():playUISound("UIActivateButton") end)
    end
end

local PANEL_WIDTH = 520

-- Numeros grandes desenhados com retangulos (7 segmentos): o tamanho escala com a tela
-- e nao depende de nenhuma fonte do jogo.
local DIGITS = {
    ["0"] = "abcdef", ["1"] = "bc", ["2"] = "abdeg", ["3"] = "abcdg", ["4"] = "bcfg",
    ["5"] = "acdfg", ["6"] = "acdefg", ["7"] = "abc", ["8"] = "abcdefg", ["9"] = "abcdfg",
}

local function digitHeight()
    local screenH = getCore and getCore():getScreenHeight() or 900
    return math.max(90, math.floor(screenH * 0.14))
end

-- Retangulos { x, y, w, h } de um numero (texto de digitos), centralizado em x = 0.
function Hud.numberRects(text, height)
    local rects = {}
    local t = math.max(4, math.floor(height * 0.15))
    local w = math.floor(height * 0.55)
    local gap = math.floor(height * 0.18)
    local total = #text * w + (#text - 1) * gap
    local ox = -math.floor(total / 2)
    local midY = math.floor(height / 2 - t / 2)
    -- verticais vao de ponta a ponta (cantos fechados): metade de cima e metade de baixo
    local upperH = midY + t
    local lowerY = midY
    local lowerH = height - midY
    for i = 1, #text do
        local segs = DIGITS[text:sub(i, i)] or ""
        local x0 = ox + (i - 1) * (w + gap)
        for j = 1, #segs do
            local seg = segs:sub(j, j)
            local rect
            if seg == "a" then rect = { x0 + t, 0, w - 2 * t, t }
            elseif seg == "g" then rect = { x0 + t, midY, w - 2 * t, t }
            elseif seg == "d" then rect = { x0 + t, height - t, w - 2 * t, t }
            elseif seg == "f" then rect = { x0, 0, t, upperH }
            elseif seg == "b" then rect = { x0 + w - t, 0, t, upperH }
            elseif seg == "e" then rect = { x0, lowerY, t, lowerH }
            elseif seg == "c" then rect = { x0 + w - t, lowerY, t, lowerH } end
            rects[#rects + 1] = rect
        end
    end
    return rects
end

local function drawNumber(self, str, centerX, y, height, r, g, b)
    if not self.drawRect then
        return
    end
    local rects = Hud.numberRects(str, height)
    -- primeiro todas as sombras, depois as cores (segmentos sobrepostos nao ficam riscados)
    for _, rect in ipairs(rects) do
        self:drawRect(centerX + rect[1] + 3, y + rect[2] + 3, rect[3], rect[4], 0.55, 0, 0, 0)
    end
    for _, rect in ipairs(rects) do
        self:drawRect(centerX + rect[1], y + rect[2], rect[3], rect[4], 1, r, g, b)
    end
end

local function drawCentered(self, font, str, y, r, g, b, a)
    if self.drawTextCentre then
        self:drawTextCentre(str, PANEL_WIDTH / 2, y, r, g, b, a, font)
    end
end

local function renderPanel(self)
    if not state then
        return
    end
    local wanted = (state.mode == "countdown") and (digitHeight() + 70) or 44
    if self.height ~= wanted and self.setHeight then
        self:setHeight(wanted)
    end
    local midFont = UIFont.Large or UIFont.NewLarge or UIFont.Medium
    local now = nowMs()

    if state.mode == "countdown" then
        local remaining = math.max(0, math.ceil((state.endsAt - now) / 1000))
        if remaining ~= state.lastShown then
            state.lastShown = remaining
            if remaining > 0 then
                playTick()
            end
        end
        local r, g, b = 1, 0.85, 0.2
        if remaining <= 3 then
            r, g, b = 1, 0.25, 0.2
        end
        self.lastNumber = tostring(remaining)
        drawCentered(self, midFont, text("IGUI_TM42_Ambush_Countdown"), 4, 1, 1, 1, 1)
        drawNumber(self, tostring(remaining), PANEL_WIDTH / 2, 48, digitHeight(), r, g, b)
    elseif state.mode == "fight" then
        local line = text("IGUI_TM42_Ambush_Fight") .. "  " .. tostring(state.killed or 0) .. "/" .. tostring(state.total or 0)
        drawCentered(self, midFont, line, 10, 1, 0.35, 0.3, 1)
    elseif state.mode == "message" then
        if now >= (state.untilMs or 0) then
            Hud.hide()
            return
        end
        drawCentered(self, midFont, state.message or "", 10, 1, 1, 1, 1)
    end
end

local function ensurePanel()
    if panel then
        return panel
    end
    if not ISPanel or not getCore then
        return nil
    end
    local core = getCore()
    local x = (core:getScreenWidth() - PANEL_WIDTH) / 2
    local y = math.floor(core:getScreenHeight() * 0.12)
    panel = ISPanel:new(x, y, PANEL_WIDTH, digitHeight() + 70)
    panel:initialise()
    panel:instantiate()
    panel.backgroundColor = { r = 0, g = 0, b = 0, a = 0 }
    panel.borderColor = { r = 0, g = 0, b = 0, a = 0 }
    panel.moveWithMouse = false
    panel.render = renderPanel
    -- Painel so de aviso: nao pode bloquear cliques no jogo.
    pcall(function() panel:setConsumeMouseEvents(false) end)
    pcall(function() panel.javaObject:setConsumeMouseEvents(false) end)
    panel:addToUIManager()
    panel:setAlwaysOnTop(true)
    return panel
end

function Hud.hide()
    state = nil
    if panel then
        panel:removeFromUIManager()
        panel = nil
    end
end

local function showMessage(message, tone)
    state = { mode = "message", message = message, untilMs = nowMs() + 4000 }
    ensurePanel()
    halo(tone, message)
end

local CANCEL_KEYS = {
    left = "IGUI_TM42_Ambush_Cancel_Left",
    dead = "IGUI_TM42_Ambush_Cancel_Dead",
    far = "IGUI_TM42_Ambush_Cancel_Far",
    timeout = "IGUI_TM42_Ambush_Cancel_Timeout",
    spawn_failed = "IGUI_TM42_Ambush_Cancel_SpawnFailed",
}

-- Recebe os comandos "Ambush*" do servidor (ou do modo solo).
function Hud.handle(command, args)
    args = type(args) == "table" and args or {}
    if command == "AmbushCountdown" then
        local seconds = math.max(0, tonumber(args.seconds) or 0)
        if seconds > 0 then
            state = { mode = "countdown", endsAt = nowMs() + seconds * 1000 }
            ensurePanel()
        end
    elseif command == "AmbushStart" then
        state = { mode = "fight", killed = 0, total = tonumber(args.total) or 0 }
        ensurePanel()
    elseif command == "AmbushProgress" then
        state = { mode = "fight", killed = tonumber(args.killed) or 0, total = tonumber(args.total) or 0 }
        ensurePanel()
    elseif command == "AmbushReturn" then
        -- Fica na tela ate o servidor concluir (AmbushDone) ou cancelar (AmbushCancel).
        state = { mode = "message", message = text("IGUI_TM42_Ambush_Return"), untilMs = math.huge }
        ensurePanel()
    elseif command == "AmbushDone" then
        showMessage(text("IGUI_TM42_Ambush_Done"), "good")
    elseif command == "AmbushCancel" then
        showMessage(text(CANCEL_KEYS[args.reason] or "IGUI_TM42_Ambush_Cancel_Generic"), "bad")
    end
end
