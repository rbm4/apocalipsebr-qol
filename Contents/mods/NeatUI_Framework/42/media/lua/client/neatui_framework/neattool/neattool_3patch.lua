NeatTool = NeatTool or {}
NeatTool.ThreePatch = {}

--[[ ----------------------------------------------------------------------------------------------------- --
Note:Although the 9-patch method in B42.9 includes the 1x3 and 3x1 approaches
the left and right textures are drawn according to their original dimensions
which limits their range of application
-- ----------------------------------------------------------------------------------------------------- ]]--

-- ----------------------------------------------------------------------------------------------------- --
-- Internal texture/geometry caches
-- ----------------------------------------------------------------------------------------------------- --
-- ThreePatch can be called thousands of times per second by HUD-heavy mods.
-- Texture dimensions are immutable for the lifetime of a loaded texture, so cache
-- Java-bridge getWidth()/getHeight() results instead of resolving them every draw.
local _NUI_textureMetricsCache = {}
local _NUI_horizontalGeometryCache = {}
local _NUI_verticalGeometryCache = {}

local function _NUI_getTextureMetrics(texture)
    if not texture or not texture.getWidth or not texture.getHeight then
        return nil
    end

    local cached = _NUI_textureMetricsCache[texture]
    if cached then
        return cached
    end

    local width = texture:getWidth()
    local height = texture:getHeight()
    if not width or not height or width <= 0 or height <= 0 then
        return nil
    end

    cached = {
        width = width,
        height = height,
    }
    _NUI_textureMetricsCache[texture] = cached
    return cached
end

local function _NUI_getHorizontalGeometry(leftTexture, rightTexture, height)
    local byLeft = _NUI_horizontalGeometryCache[leftTexture]
    if not byLeft then
        byLeft = {}
        _NUI_horizontalGeometryCache[leftTexture] = byLeft
    end

    local byRight = byLeft[rightTexture]
    if not byRight then
        byRight = {}
        byLeft[rightTexture] = byRight
    end

    local cached = byRight[height]
    if cached then
        return cached
    end

    local left = _NUI_getTextureMetrics(leftTexture)
    local right = _NUI_getTextureMetrics(rightTexture)
    if not left or not right then
        return nil
    end

    cached = {
        leftActualWidth = math.floor(left.width * (height / left.height)),
        rightActualWidth = math.floor(right.width * (height / right.height)),
    }
    cached.minSidesWidth = cached.leftActualWidth + cached.rightActualWidth
    byRight[height] = cached
    return cached
end

local function _NUI_getVerticalGeometry(topTexture, bottomTexture, width)
    local byTop = _NUI_verticalGeometryCache[topTexture]
    if not byTop then
        byTop = {}
        _NUI_verticalGeometryCache[topTexture] = byTop
    end

    local byBottom = byTop[bottomTexture]
    if not byBottom then
        byBottom = {}
        byTop[bottomTexture] = byBottom
    end

    local cached = byBottom[width]
    if cached then
        return cached
    end

    local top = _NUI_getTextureMetrics(topTexture)
    local bottom = _NUI_getTextureMetrics(bottomTexture)
    if not top or not bottom then
        return nil
    end

    cached = {
        topActualHeight = math.floor(top.height * (width / top.width)),
        bottomActualHeight = math.floor(bottom.height * (width / bottom.width)),
    }
    cached.minSidesHeight = cached.topActualHeight + cached.bottomActualHeight
    byBottom[width] = cached
    return cached
end

-- ----------------------------------------------------------------------------------------------------- --
-- Horizontal ThreePatch (Left and Right will keep Original ratio)
-- ----------------------------------------------------------------------------------------------------- --
function NeatTool.ThreePatch.drawHorizontal(panel, x, y, width, height, leftTexture, middleTexture, rightTexture, alpha, r, g, b)

    x = math.floor(x)
    y = math.floor(y)
    width = math.floor(width)
    height = math.floor(height)

    alpha = alpha or 1.0
    r = r or 1.0
    g = g or 1.0
    b = b or 1.0

    -- Guard against missing textures. Some mods may construct UI elements
    -- before the texture lookup is ready, so failing soft is safer than crashing.
    if not panel or not _NUI_getTextureMetrics(middleTexture) then
        return false
    end

    local geometry = _NUI_getHorizontalGeometry(leftTexture, rightTexture, height)
    if not geometry then
        return false
    end

    local leftActualWidth = geometry.leftActualWidth
    local rightActualWidth = geometry.rightActualWidth
    local minSidesWidth = geometry.minSidesWidth

    -- If ActualWidth < minSidesWidth ,things will be fucked up
    if width <= minSidesWidth then
        local leftRatio = leftActualWidth / minSidesWidth
        leftActualWidth = math.floor(width * leftRatio)
        rightActualWidth = width - leftActualWidth

        panel:drawTextureScaled(leftTexture, x, y, leftActualWidth, height, alpha, r, g, b)
        panel:drawTextureScaled(rightTexture, x + leftActualWidth, y, rightActualWidth, height, alpha, r, g, b)
    else
        local middleWidth = width - leftActualWidth - rightActualWidth
        panel:drawTextureScaled(leftTexture, x, y, leftActualWidth, height, alpha, r, g, b)
        panel:drawTextureScaled(middleTexture, x + leftActualWidth, y, middleWidth, height, alpha, r, g, b)
        panel:drawTextureScaled(rightTexture, x + leftActualWidth + middleWidth, y, rightActualWidth, height, alpha, r, g, b)
    end

    return true
end

-- ----------------------------------------------------------------------------------------------------- --
-- Vertical ThreePatch (Top and Bottom will keep Original ratio)
-- ----------------------------------------------------------------------------------------------------- --
function NeatTool.ThreePatch.drawVertical(panel, x, y, width, height, topTexture, middleTexture, bottomTexture, alpha, r, g, b)

    x = math.floor(x)
    y = math.floor(y)
    width = math.floor(width)
    height = math.floor(height)

    alpha = alpha or 1.0
    r = r or 1.0
    g = g or 1.0
    b = b or 1.0

    -- Guard against missing textures for the same reason as drawHorizontal.
    if not panel or not _NUI_getTextureMetrics(middleTexture) then
        return false
    end

    local geometry = _NUI_getVerticalGeometry(topTexture, bottomTexture, width)
    if not geometry then
        return false
    end

    local topActualHeight = geometry.topActualHeight
    local bottomActualHeight = geometry.bottomActualHeight
    local minSidesHeight = geometry.minSidesHeight

    -- If ActualHeight < minSidesHeight ,things will be fucked up
    if height <= minSidesHeight then
        local topRatio = topActualHeight / minSidesHeight
        topActualHeight = math.floor(height * topRatio)
        bottomActualHeight = height - topActualHeight

        panel:drawTextureScaled(topTexture, x, y, width, topActualHeight, alpha, r, g, b)
        panel:drawTextureScaled(bottomTexture, x, y + topActualHeight, width, bottomActualHeight, alpha, r, g, b)
    else
        local middleHeight = height - topActualHeight - bottomActualHeight

        panel:drawTextureScaled(topTexture, x, y, width, topActualHeight, alpha, r, g, b)
        panel:drawTextureScaled(middleTexture, x, y + topActualHeight, width, middleHeight, alpha, r, g, b)
        panel:drawTextureScaled(bottomTexture, x, y + topActualHeight + middleHeight, width, bottomActualHeight, alpha, r, g, b)
    end

    return true
end

return NeatTool.ThreePatch
