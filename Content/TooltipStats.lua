local ADDON_NAME, G = ...

-- Ordnet einen Wowhead-Statnamen (englisch, wie vom Scraper geliefert)
-- unserem internen Statschlüssel zu. Teilstring-Suche statt exaktem
-- Abgleich, weil Wowhead je nach Quelle "Crit", "Critical Strike" oder
-- "Crit Rating" schreibt -- exakter Abgleich hätte das verpasst.
local function ClassifyStatName(name)
    local lower = name:lower()
    if lower:find("mastery") then return "mastery"
    elseif lower:find("haste") then return "haste"
    elseif lower:find("crit") then return "crit"
    elseif lower:find("versatility") then return "versatility"
    end
    return nil
end

-- Vollständige Statnamen, damit auch kombinierte Zeilen in beiden
-- Clientsprachen direkt hinter dem jeweiligen Wert markiert werden.
local STAT_PATTERNS = {
    mastery = { "%f[%a]meisterschaft%f[%A]", "%f[%a]mastery%f[%A]" },
    haste = { "%f[%a]tempo%f[%A]", "%f[%a]haste%f[%A]" },
    crit = { "%f[%a]kritisch%a*%s+treffer%a*%f[%A]", "%f[%a]critical strike%f[%A]", "%f[%a]crit%f[%A]" },
    versatility = { "%f[%a]vielseitigkeit%f[%A]", "%f[%a]versatility%f[%A]" },
}

local ITEM_STAT_KEYS = {
    mastery = "ITEM_MOD_MASTERY_RATING_SHORT",
    haste = "ITEM_MOD_HASTE_RATING_SHORT",
    crit = "ITEM_MOD_CRIT_RATING_SHORT",
    versatility = "ITEM_MOD_VERSATILITY",
}

local function IsSecret(value)
    return issecretvalue and issecretvalue(value)
end

local function GetPriorityRanks(classToken, specKey)
    local keystoneSpecData = GrimoireKeystoneLootData
        and GrimoireKeystoneLootData[classToken]
        and GrimoireKeystoneLootData[classToken][specKey]
    local specData = GrimoireData and GrimoireData[classToken] and GrimoireData[classToken][specKey]
    local priorities = keystoneSpecData and keystoneSpecData.priorities
        or (specData and specData.priorities)
    if not priorities then return nil end

    local entry = G.GetSelectedStatPriority(classToken, specKey, priorities)
    if not entry then
        -- Beim Durchstöbern einer anderen Spec den allgemeinen Eintrag bevorzugen.
        for _, candidate in ipairs(priorities) do
            if candidate.heroTalent == nil then
                entry = candidate
                break
            end
        end
        entry = entry or priorities[1]
    end
    if not entry or not entry.stats then return nil end

    local ranks = {}
    for i, group in ipairs(entry.stats) do
        for _, statName in ipairs(group) do
            local key = ClassifyStatName(statName)
            if key then ranks[key] = i end
        end
    end
    return ranks
end

local function AppendRankToLine(fontString, statKey, rank)
    local text = fontString:GetText()
    if IsSecret(text) or not text then return end

    local lowerText = text:lower()
    local wordEnd
    for _, pattern in ipairs(STAT_PATTERNS[statKey]) do
        local _, last = lowerText:find(pattern)
        if last then
            wordEnd = last
            break
        end
    end
    if not wordEnd then return end

    local after = text:sub(wordEnd + 1)
    if after:find("^ |cff%x%x%x%x%x%x#%d+|r") then return end

    local color = G.RANK_COLORS[rank] or G.RANK_COLORS[5]
    local hexColor = string.format("%02x%02x%02x", color[1] * 255, color[2] * 255, color[3] * 255)
    fontString:SetText(text:sub(1, wordEnd) .. " |cff" .. hexColor .. "#" .. rank .. "|r" .. after)
end

local function GetDisplayedItemLink(tooltip)
    -- Moderne Tooltip-API: funktioniert auch mit ShoppingTooltip/Comparison-Tooltips.
    if TooltipUtil and TooltipUtil.GetDisplayedItem then
        local _, itemLink = TooltipUtil.GetDisplayedItem(tooltip)
        if IsSecret(itemLink) then return nil end
        if itemLink then return itemLink end
    end

    -- Fallback fuer Tooltip-Typen/Clients, die GetItem noch anbieten.
    if tooltip.GetItem then
        local _, itemLink = tooltip:GetItem()
        if IsSecret(itemLink) then return nil end
        if itemLink then return itemLink end
    end

    -- Weiterer Fallback ueber die TooltipData-Struktur.
    if tooltip.GetTooltipData then
        local data = tooltip:GetTooltipData()
        if not IsSecret(data) and data and not IsSecret(data.hyperlink) then
            return data.hyperlink
        end
    end

    return nil
end

local function OnTooltipSetItem(tooltip)
    if not G.db or not G.db.showStatPriorityInTooltips then return end

    local itemLink = GetDisplayedItemLink(tooltip)
    if not itemLink then return end

    local itemStats = C_Item.GetItemStats(itemLink)
    if IsSecret(itemStats) or not itemStats then return end

    local _, classToken = UnitClass("player")
    local specKey = G.GetOwnSpecKey and G.GetOwnSpecKey()
    if not classToken or not specKey then return end

    local ranks = GetPriorityRanks(classToken, specKey)
    if not ranks then return end

    -- Nur fuer Statkategorien einfuegen, die das Item tatsaechlich hat.
    local relevantRanks = {}
    for statKey, itemKey in pairs(ITEM_STAT_KEYS) do
        local value = itemStats[itemKey]
        if not IsSecret(value) and value then
            relevantRanks[statKey] = ranks[statKey]
        end
    end
    if not next(relevantRanks) then return end

    local tooltipName = tooltip.GetName and tooltip:GetName()
    if not tooltipName then return end

    for i = 2, tooltip:NumLines() do
        local fs = _G[tooltipName .. "TextLeft" .. i]
        if fs then
            for statKey, rank in pairs(relevantRanks) do
                AppendRankToLine(fs, statKey, rank)
            end
        end
    end
end

TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnTooltipSetItem)
