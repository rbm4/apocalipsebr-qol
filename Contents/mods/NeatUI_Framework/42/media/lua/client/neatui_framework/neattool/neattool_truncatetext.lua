NeatTool = NeatTool or {}

-- Cache repeated UI text truncation, which is expensive because it measures
-- text several times on a cache miss.
--
-- The cache remains intentionally bounded. It is shared by all NeatUI
-- dependants using this framework, so long recipe/building lists cannot grow
-- it without limit.
local NT_TRUNCATE_CACHE_MAX = 512
local NT_TRUNCATE_CACHE = {}
local NT_TRUNCATE_CACHE_KEYS = {}
local NT_TRUNCATE_CACHE_COUNT = 0
local NT_TRUNCATE_CACHE_NEXT = 1

local function NT_truncateCacheSet(key, value)
    -- Updating an existing key does not change FIFO order.
    if NT_TRUNCATE_CACHE[key] ~= nil then
        NT_TRUNCATE_CACHE[key] = value
        return value
    end

    if NT_TRUNCATE_CACHE_COUNT < NT_TRUNCATE_CACHE_MAX then
        NT_TRUNCATE_CACHE_COUNT = NT_TRUNCATE_CACHE_COUNT + 1
        NT_TRUNCATE_CACHE_KEYS[NT_TRUNCATE_CACHE_COUNT] = key
    else
        -- Circular FIFO eviction is O(1): replacing one slot does not shift
        -- the other cached keys when the cache is full.
        local oldKey = NT_TRUNCATE_CACHE_KEYS[NT_TRUNCATE_CACHE_NEXT]
        if oldKey ~= nil then
            NT_TRUNCATE_CACHE[oldKey] = nil
        end

        NT_TRUNCATE_CACHE_KEYS[NT_TRUNCATE_CACHE_NEXT] = key
        NT_TRUNCATE_CACHE_NEXT = NT_TRUNCATE_CACHE_NEXT + 1

        if NT_TRUNCATE_CACHE_NEXT > NT_TRUNCATE_CACHE_MAX then
            NT_TRUNCATE_CACHE_NEXT = 1
        end
    end

    NT_TRUNCATE_CACHE[key] = value
    return value
end

-- Kahlua strings are backed by Java Strings, so indices operate on UTF-16
-- code units. Most translated text needs no special handling, but a character
-- outside the BMP is represented by a high/low surrogate pair.
--
-- Never end a substring between those two code units.
local function NT_safeSubstringLength(text, length)
    length = math.floor(tonumber(length) or 0)

    if length <= 0 then
        return 0
    end

    local textLength = string.len(text)
    if length >= textLength then
        return textLength
    end

    local lastUnit = string.byte(text, length)
    local nextUnit = string.byte(text, length + 1)

    -- UTF-16 high surrogate: 0xD800-0xDBFF (55296-56319)
    -- UTF-16 low surrogate:  0xDC00-0xDFFF (56320-57343)
    if lastUnit and nextUnit
        and lastUnit >= 55296 and lastUnit <= 56319
        and nextUnit >= 56320 and nextUnit <= 57343 then
        return length - 1
    end

    return length
end

local function NT_makeTruncateCacheKey(text, maxWidth, font, suffix)
    -- Prefix string lengths so separators inside translated/modded text cannot
    -- produce ambiguous cache keys.
    return tostring(font)
        .. "|" .. tostring(maxWidth)
        .. "|" .. tostring(string.len(suffix)) .. ":" .. suffix
        .. "|" .. tostring(string.len(text)) .. ":" .. text
end

function NeatTool.truncateText(text, maxWidth, font, suffix)
    if not text or text == "" then
        return ""
    end

    font = font or UIFont.Small
    suffix = suffix or "..."
    maxWidth = math.floor(tonumber(maxWidth) or 0)

    if maxWidth <= 0 then
        return ""
    end

    local cacheKey = NT_makeTruncateCacheKey(text, maxWidth, font, suffix)
    local cached = NT_TRUNCATE_CACHE[cacheKey]
    if cached ~= nil then
        return cached
    end

    local textManager = getTextManager()
    local originalWidth = textManager:MeasureStringX(font, text)

    if originalWidth <= maxWidth then
        return NT_truncateCacheSet(cacheKey, text)
    end

    local suffixWidth = textManager:MeasureStringX(font, suffix)

    if suffixWidth >= maxWidth then
        return NT_truncateCacheSet(cacheKey, "")
    end

    local textMaxWidth = maxWidth - suffixWidth
    local left = 1
    local right = string.len(text)
    local bestLength = 0

    -- Binary search keeps font measurements logarithmic. Midpoints are adjusted
    -- only when they would split a UTF-16 surrogate pair.
    while left <= right do
        local mid = math.floor((left + right) / 2)
        local safeMid = NT_safeSubstringLength(text, mid)

        local truncatedText = ""
        if safeMid > 0 then
            truncatedText = string.sub(text, 1, safeMid)
        end

        local truncatedWidth = textManager:MeasureStringX(font, truncatedText)

        if truncatedWidth <= textMaxWidth then
            if safeMid > bestLength then
                bestLength = safeMid
            end
            left = mid + 1
        else
            right = mid - 1
        end
    end

    if bestLength == 0 then
        return NT_truncateCacheSet(cacheKey, suffix)
    end

    bestLength = NT_safeSubstringLength(text, bestLength)
    local finalText = string.sub(text, 1, bestLength)
    return NT_truncateCacheSet(cacheKey, finalText .. suffix)
end

-- Fit an ISLabel to a fixed width without adding any per-frame animation.
--
-- The complete text is retained as a tooltip only when truncation was needed.
-- Existing callers of truncateText() are unaffected; this is an optional helper
-- for fixed-width labels such as translated panel titles.
function NeatTool.fitLabelText(label, text, maxWidth, font, suffix, showTooltip)
    text = text or ""
    font = font or (label and label.font) or UIFont.Small

    local displayText = NeatTool.truncateText(text, maxWidth, font, suffix)
    local wasTruncated = displayText ~= text

    if label then
        label:setName(displayText)

        if showTooltip ~= false then
            local tooltip = wasTruncated and text or nil
            if label.setTooltip then
                label:setTooltip(tooltip)
            else
                label.tooltip = tooltip
            end
        end
    end

    return displayText, wasTruncated
end
