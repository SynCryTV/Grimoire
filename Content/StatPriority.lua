local ADDON_NAME, G = ...

local body = CreateFrame("Frame", nil, G.GuideSections.statPriority.content)
body:SetHeight(20)

local DD_HEIGHT = 24
local DD_GAP = 6

local heroDropdown = CreateFrame(
    "DropdownButton",
    "GrimoireStatPriorityHeroDD",
    body,
    "WowStyle1DropdownTemplate"
)
G.Dropdown(heroDropdown)
heroDropdown:SetPoint("TOPLEFT", 0, 0)
heroDropdown:SetPoint("TOPRIGHT", 0, 0)
heroDropdown:SetHeight(DD_HEIGHT)
heroDropdown:Hide()

local contextDropdown = CreateFrame(
    "DropdownButton",
    "GrimoireStatPriorityContextDD",
    body,
    "WowStyle1DropdownTemplate"
)
G.Dropdown(contextDropdown)
contextDropdown:SetHeight(DD_HEIGHT)
contextDropdown:Hide()

-- Die einfache Rangfolge erhält dieselben Rangnummern wie die Tooltips.
-- Bei Gleichstand, Gewichtung oder Grenzwerten bleibt die Formel sichtbar.
local ranks = CreateFrame("Frame", nil, body, "BackdropTemplate")
G.Skin(ranks, "card")
ranks:Hide()
local rankRows = {}
local priorityText = G.Label(body, "GameFontHighlight")
priorityText:SetJustifyH("LEFT")
priorityText:SetJustifyV("TOP")
priorityText:SetWordWrap(true)
priorityText:Hide()

local diffText = G.Label(body, "GameFontHighlightSmall")
diffText:SetJustifyH("LEFT")
diffText:SetJustifyV("TOP")
diffText:SetWordWrap(true)
G.Tint(diffText, "muted")
diffText:Hide()

local fallbackText = G.Label(body, "GameFontHighlightSmall")
fallbackText:SetJustifyH("LEFT")
G.Tint(fallbackText, "muted")
fallbackText:Hide()

local selectedHero      -- interner EN-Wowhead-Key aus guide.lua
local selectedContext
local heroManuallySelected = false

local RANK_COLORS = G.RANK_COLORS

-- Deutsche Fallback-Namen. Für die aktuell gespielte Spec haben Blizzards
-- lokalisierte Trait-Daten weiterhin Vorrang.
local HERO_TALENT_DE = {
    ["Deathbringer"] = "Todesbringer",
    ["Rider of the Apocalypse"] = "Reiter der Apokalypse",
    ["San'layn"] = "San'layn",

    ["Aldrachi Reaver"] = "Häscher der Aldrachi",
    ["Fel-Scarred"] = "Teufelsgezeichnet",
    ["Void-Scarred"] = "Leerenvernarbt",
    ["Annihilator"] = "Vernichter",

    ["Keeper of the Grove"] = "Hüter des Hains",
    ["Elune's Chosen"] = "Auserwählter Elunes",
    ["Wildstalker"] = "Wildpirscher",
    ["Druid of the Claw"] = "Druide der Klaue",

    ["Chronowarden"] = "Chronowächter",
    ["Flameshaper"] = "Flammenformer",
    ["Scalecommander"] = "Schuppenkommandant",

    ["Dark Ranger"] = "Dunkler Waldläufer",
    ["Pack Leader"] = "Rudelführer",
    ["Sentinel"] = "Wächter",

    ["Frostfire"] = "Frostfeuer",
    ["Spellslinger"] = "Zauberwerfer",
    ["Sunfury"] = "Sonnenzorn",

    ["Conduit of the Celestials"] = "Medium der Erhabenen",
    ["Master of Harmony"] = "Meister der Harmonie",
    ["Shado-Pan"] = "Shado-Pan",

    ["Herald of the Sun"] = "Herold der Sonne",
    ["Lightsmith"] = "Lichtschmied",
    ["Templar"] = "Templer",

    ["Archon"] = "Archon",
    ["Oracle"] = "Orakel",
    ["Voidweaver"] = "Leerenweber",

    ["Deathstalker"] = "Todespirscher",
    ["Fatebound"] = "Schicksalsgebundener",
    ["Trickster"] = "Trixer",

    ["Farseer"] = "Scharfseher",
    ["Stormbringer"] = "Sturmbringer",
    ["Totemic"] = "Totemiker",

    ["Diabolist"] = "Diaboliker",
    ["Hellcaller"] = "Höllenrufer",
    ["Soul Harvester"] = "Seelenernter",

    ["Colossus"] = "Koloss",
    ["Mountain Thane"] = "Bergthan",
    ["Slayer"] = "Schlächter",
}

local function HeroFallbackName(key)
    if G.GetLanguage() == "enUS" then
        return key
    end
    return HERO_TALENT_DE[key] or key
end

-- ============================================================
-- Lokalisierung
-- ============================================================

local STAT_TRANSLATIONS = {
    ["intellect"] = G.L("Intelligenz"),
    ["agility"] = G.L("Beweglichkeit"),
    ["strength"] = G.L("Stärke"),
    ["haste"] = G.L("Tempo"),
    ["critical strike"] = G.L("Kritischer Trefferwert"),
    ["crit"] = G.L("Kritischer Trefferwert"),
    ["mastery"] = G.L("Meisterschaft"),
    ["versatility"] = G.L("Vielseitigkeit"),
}

local CONTEXT_TRANSLATIONS = {
    ["Overall"] = "Gesamt",
    ["Mythic+"] = "Mythisch+",
    ["Dungeons/Mythic+"] = "Dungeons/Mythisch+",
    ["General"] = "Allgemein",
    ["Dungeons"] = "Dungeons",
    ["Dungeon"] = "Dungeon",
    ["Raid"] = "Raid",
    ["Raids"] = "Raids",
    ["Defensive"] = "Defensiv",
    ["Offensive"] = "Offensiv",
}

local function LocalizeStat(raw)
    if not raw or raw == "" then return "" end

    -- Breakpoints wie "(bis 800)" / "(ab 800)" erhalten.
    local base, suffix = raw:match("^%s*(.-)%s*(%b())%s*$")
    if not base then
        base = raw
        suffix = ""
    end

    local amount, prefixedStat = base:match("^(%d+[.,]?%d*)%s+(.+)$")

    local translated
    if amount and prefixedStat then
        translated = amount
            .. " "
            .. (
                STAT_TRANSLATIONS[prefixedStat:lower()]
                or prefixedStat
            )
    else
        translated = STAT_TRANSLATIONS[base:lower()]
            or base
    end

    if suffix and suffix ~= "" then
        return translated .. " " .. suffix
    end

    return translated
end

local function LocalizeContext(context)
    if G.GetLanguage() == "enUS" then
        return G.L(context)
    end
    return CONTEXT_TRANSLATIONS[context] or context
end

-- Dieselbe Rundung auch für die direkt im Gegenstandstooltip notierten Ränge.
function G.StatRankColorHex(rank)
    local color = RANK_COLORS[rank] or RANK_COLORS[5] or { 1, 1, 1 }
    return string.format(
        "%02x%02x%02x",
        math.floor((color[1] or 1) * 255 + 0.5),
        math.floor((color[2] or 1) * 255 + 0.5),
        math.floor((color[3] or 1) * 255 + 0.5)
    )
end

local function CreateRank(index)
    local cell = CreateFrame("Frame", nil, ranks)
    if index == 1 then
        local lead = cell:CreateTexture(nil, "BACKGROUND")
        lead:SetAllPoints()
        lead:SetColorTexture(1, 1, 1)
        G.Tint(lead, "accent", .09)
    end
    local number = G.Label(cell, "GameFontNormal")
    number:SetPoint("LEFT", 6, 0)
    number:SetText("|cff" .. G.StatRankColorHex(index) .. "#" .. index .. "|r")
    local stat = G.Label(cell, "GameFontHighlight")
    stat:SetPoint("LEFT", 30, 0)
    stat:SetPoint("RIGHT", -3, 0)
    stat:SetJustifyH("LEFT")
    stat:SetWordWrap(true)
    G.Tint(stat, index == 1 and "accent" or "text")
    cell.stat = stat
    rankRows[index] = cell
    return cell
end

local function RenderRanks(entry, offset)
    local groups = entry.stats or {}
    if #groups < 2 or #groups > 5 then return end
    for i, group in ipairs(groups) do
        local operator = entry.operators and entry.operators[i - 1]
        if #group ~= 1 or (operator and operator ~= ">") then return end
    end
    -- Unpaarige Listen beginnen mit einer eigenen Zeile für den Hauptwert.
    -- Jede Zeile wächst bei langen Namen auf die Höhe der längeren Spalte.
    ranks:ClearAllPoints()
    ranks:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -offset)
    ranks:SetPoint("TOPRIGHT", body, "TOPRIGHT", 0, -offset)
    ranks:Show()
    local i, height = 1, 4
    while i <= #groups do
        local columns = i == 1 and #groups % 2 == 1 and 1 or 2
        local rowHeight = 19
        for column = 1, columns do
            local cell = rankRows[i] or CreateRank(i)
            cell:ClearAllPoints()
            cell:SetPoint("TOPLEFT", ranks, column == 1 and "TOPLEFT" or "TOP", 2, -height)
            cell:SetPoint("TOPRIGHT", ranks, column == columns and "TOPRIGHT" or "TOP", -2, -height)
            cell.stat:SetText(LocalizeStat(groups[i][1]))
            cell:Show()
            rowHeight = math.max(rowHeight, cell.stat:GetStringHeight() + 4)
            i = i + 1
        end
        for j = i - columns, i - 1 do rankRows[j]:SetHeight(rowHeight) end
        height = height + rowHeight
    end
    for j = i, #rankRows do rankRows[j]:Hide() end
    ranks:SetHeight(height + 4)
    return height + 4
end

local OPERATOR_DISPLAY = {
    [">"]  = ">",
    [">="] = "≥",
    [">>"] = "»",
}

local function FormatStatGroups(groups, operators, colored)
    local parts = {}

    for groupIndex, group in ipairs(groups or {}) do
        local equalParts = {}
        local hex = G.StatRankColorHex(groupIndex)

        for _, rawStat in ipairs(group) do
            local stat = LocalizeStat(rawStat)

            if colored then
                stat = "|cff" .. hex .. stat .. "|r"
            end

            equalParts[#equalParts + 1] = stat
        end

        parts[#parts + 1] = table.concat(
            equalParts,
            " |cffb8b8b8=|r "
        )
    end

    if #parts == 0 then
        return ""
    end

    local result = parts[1]

    for i = 2, #parts do
        local rawOperator = operators
            and operators[i - 1]
            or ">"
        local displayOperator = OPERATOR_DISPLAY[rawOperator]
            or rawOperator
            or ">"

        result = result
            .. " |cffffd100"
            .. displayOperator
            .. "|r "
            .. parts[i]
    end

    return result
end

-- ============================================================
-- Hero-Talente
-- ============================================================

local function HeroMatches(entryHero, hero)
    return entryHero == nil or entryHero == hero
end

local function GetHeroOptions(priorities)
    local seen, options = {}, {}
    for _, entry in ipairs(priorities) do
        if entry.heroTalent and not seen[entry.heroTalent] then
            seen[entry.heroTalent] = true
            options[#options + 1] = entry.heroTalent
        end
    end
    return options
end

local function GetScrapedHeroIcon(priorities, heroKey)
    for _, entry in ipairs(priorities or {}) do
        if entry.heroTalent == heroKey and entry.heroTalentIcon then
            return entry.heroTalentIcon
        end
    end
    return nil
end

local function GetOwnSelectedSpecMatches(classToken, specKey)
    local _, ownClassToken = UnitClass("player")
    if ownClassToken ~= classToken then return false end

    local ownSpecKey = G.GetOwnSpecKey and G.GetOwnSpecKey()
    return ownSpecKey == specKey
end

local function GetHeroSubTreeData(classToken, specKey, heroOptions, priorities)
    local result = {}

    if not C_ClassTalents
        or not C_ClassTalents.GetHeroTalentSpecsForClassSpec
        or not C_Traits
        or not C_Traits.GetSubTreeInfo
    then
        for i, key in ipairs(heroOptions) do
            result[i] = { key = key, displayName = HeroFallbackName(key) }
        end
        return result
    end

    local specID = G.SPEC_IDS
        and G.SPEC_IDS[classToken]
        and G.SPEC_IDS[classToken][specKey]

    if not specID then
        for i, key in ipairs(heroOptions) do
            result[i] = { key = key, displayName = HeroFallbackName(key) }
        end
        return result
    end

    local subTreeIDs = C_ClassTalents.GetHeroTalentSpecsForClassSpec(nil, specID)
    local configID = C_ClassTalents.GetActiveConfigID
        and C_ClassTalents.GetActiveConfigID()

    -- Die Reihenfolge von Blizzard und der Datenquelle kann abweichen.
    -- Zuerst über Name oder Atlas abgleichen, erst danach freie IDs zuordnen.
    local infos, used = {}, {}
    if configID then
        for _, id in ipairs(subTreeIDs or {}) do
            infos[id] = C_Traits.GetSubTreeInfo(configID, id)
        end
    end
    for i, key in ipairs(heroOptions) do
        local data = { key = key, displayName = HeroFallbackName(key) }
        local atlas = GetScrapedHeroIcon(priorities, key)
        for _, id in ipairs(subTreeIDs or {}) do
            local info = infos[id]
            if not used[id] and info and (info.name == key or info.name == data.displayName
                or (atlas and info.iconElementID == atlas)) then
                data.subTreeID, used[id] = id, true
                break
            end
        end
        result[i] = data
    end
    for _, data in ipairs(result) do
        if not data.subTreeID and subTreeIDs and #heroOptions == #subTreeIDs then
            for _, id in ipairs(subTreeIDs) do
                if not used[id] then
                    data.subTreeID, used[id] = id, true
                    break
                end
            end
        end
        local info = infos[data.subTreeID]
        if info then
            data.displayName = info.name or data.displayName
            data.iconAtlas = info.iconElementID
        end
    end

    return result
end

local function HeroDisplayText(data, recommended)
    if not data then return "" end

    local text
    if data.iconAtlas and data.iconAtlas ~= "" then
        text = string.format(
            "|A:%s:18:18|a %s",
            data.iconAtlas,
            (G.GetLanguage() == "enUS" and data.key or data.displayName) or data.key or ""
        )
    else
        text = (G.GetLanguage() == "enUS" and data.key or data.displayName) or data.key or ""
    end

    if recommended then
        text = text .. " |cffffd100(" .. G.L("Empfohlen") .. ")|r"
    end
    return text
end

local function FindHeroDataByKey(heroData, key)
    for _, data in ipairs(heroData or {}) do
        if data.key == key then return data end
    end
    return nil
end

local function SelectActiveHeroIfPossible(classToken, specKey, heroData)
    if heroManuallySelected then return false end
    if not GetOwnSelectedSpecMatches(classToken, specKey) then return false end
    if not C_ClassTalents or not C_ClassTalents.GetActiveHeroTalentSpec then
        return false
    end

    local activeSubTreeID = C_ClassTalents.GetActiveHeroTalentSpec()
    if not activeSubTreeID then return false end

    for _, data in ipairs(heroData or {}) do
        if data.subTreeID == activeSubTreeID then
            selectedHero = data.key
            return true
        end
    end

    return false
end

-- ============================================================
-- Datenwahl
-- ============================================================

local function GetContextOptions(priorities, hero)
    local seen, options = {}, {}
    for _, entry in ipairs(priorities) do
        if HeroMatches(entry.heroTalent, hero) and not seen[entry.context] then
            seen[entry.context] = true
            options[#options + 1] = entry.context
        end
    end
    return options
end

local function FindEntry(priorities, hero, context)
    local fallback
    for _, entry in ipairs(priorities) do
        if entry.context == context then
            if entry.heroTalent == hero then
                return entry
            elseif entry.heroTalent == nil then
                fallback = fallback or entry
            end
        end
    end
    return fallback
end

-- Vergleiche die Quelldaten, nicht den übersetzten und eingefärbten Text.
local function SameList(a, b)
    if a == b then return true end
    if type(a) ~= "table" or type(b) ~= "table" or #a ~= #b then return false end
    for i, value in ipairs(a) do
        if not SameList(value, b[i]) then return false end
    end
    return true
end

local function SamePriority(a, b)
    return a and b and SameList(a.stats, b.stats) and SameList(a.operators, b.operators)
end

local function SameContexts(priorities, heroes, contexts)
    if #contexts < 2 then return false end
    -- Die Auswahl nur entfernen, wenn auch beim Wechsel des Heldentalents
    -- keine Empfehlung oder Änderungshistorie vom Bereich abhängt.
    for i = 1, math.max(1, #heroes) do
        local first = FindEntry(priorities, heroes[i], contexts[1])
        for j = 2, #contexts do
            local other = FindEntry(priorities, heroes[i], contexts[j])
            if not SamePriority(first, other)
                or first.recommendedHero ~= other.recommendedHero
                or first.changedDate ~= other.changedDate
                or not SameList(first.previousStats, other.previousStats)
                or not SameList(first.previousOperators, other.previousOperators) then
                return false
            end
        end
    end
    return true
end

-- Item-Tooltips beziehen sich immer auf die gespielte Spec, auch wenn
-- gerade die Empfehlungen einer anderen Klasse durchgesehen werden.
function G.GetSelectedStatPriority(classToken, specKey, priorities)
    if classToken == G.GetSelectedClass() and specKey == G.GetSelectedSpec() then
        return FindEntry(priorities, selectedHero, selectedContext)
    end
end

local function DaysSince(isoDate)
    local y, m, d = isoDate:match("(%d+)-(%d+)-(%d+)")
    if not y then return nil end

    local changedTime = time({
        year = tonumber(y),
        month = tonumber(m),
        day = tonumber(d),
        hour = 0,
    })
    return math.floor((time() - changedTime) / 86400)
end

local function ShowFallback(text)
    priorityText:Hide()
    diffText:Hide()

    fallbackText:ClearAllPoints()
    fallbackText:SetPoint("TOPLEFT", body, "TOPLEFT", 0, 0)
    fallbackText:SetPoint("RIGHT", body, "RIGHT", 0, 0)
    fallbackText:SetText(text)
    fallbackText:Show()

    body:SetHeight((fallbackText:GetStringHeight() or 14) + 6)
end

local function Refresh()
    fallbackText:Hide()
    priorityText:Hide()
    ranks:Hide()
    diffText:Hide()
    heroDropdown:Hide()
    contextDropdown:Hide()

    local classToken = G.GetSelectedClass()
    local specKey = G.GetSelectedSpec()
    local specData = GrimoireData
        and GrimoireData[classToken]
        and GrimoireData[classToken][specKey]
    local keystoneSpecData = GrimoireKeystoneLootData
        and GrimoireKeystoneLootData[classToken]
        and GrimoireKeystoneLootData[classToken][specKey]
    local priorities = keystoneSpecData and keystoneSpecData.priorities
        or (specData and specData.priorities)

    if not priorities or #priorities == 0 then
        ShowFallback(G.L("Keine Wertepriorität für diese Spec verfügbar."))
        G.LayoutGuideTab()
        return
    end

    local heroOptions = GetHeroOptions(priorities)
    local heroData = GetHeroSubTreeData(classToken, specKey, heroOptions, priorities)

    -- Eigene/aktive Spec: iconElementID aus Blizzards Trait-Daten.
    -- Fremde Specs: optional nur einen vom Scraper gelieferten Atlas benutzen,
    -- wenn dieser im Client tatsächlich existiert.
    for _, data in ipairs(heroData or {}) do
        if not data.iconAtlas then
            local scraped = GetScrapedHeroIcon(priorities, data.key)
            if scraped and C_Texture and C_Texture.GetAtlasInfo then
                local ok, atlasInfo = pcall(C_Texture.GetAtlasInfo, scraped)
                if ok and atlasInfo then
                    data.iconAtlas = scraped
                end
            end
        end
        if not data.displayName or data.displayName == data.key then
            data.displayName = HeroFallbackName(data.key)
        end
    end

    local yOffset = 0

    if #heroOptions > 0 then
        -- Beim ersten Öffnen der eigenen Spec automatisch den aktuell
        -- tatsächlich gespielten Hero-Baum wählen.
        if not selectedHero then
            SelectActiveHeroIfPossible(classToken, specKey, heroData)
        end

        local found = false
        for _, h in ipairs(heroOptions) do
            if h == selectedHero then
                found = true
                break
            end
        end

        if not found then
            selectedHero = heroOptions[1]
        end
    else
        selectedHero = nil
    end

    local contextOptions = GetContextOptions(priorities, selectedHero)
    if #contextOptions == 0 then
        ShowFallback(G.L("Keine Wertepriorität für diese Spec verfügbar."))
        G.LayoutGuideTab()
        return
    end

    local foundCtx = false
    for _, c in ipairs(contextOptions) do
        if c == selectedContext then
            foundCtx = true
            break
        end
    end
    if not foundCtx then
        selectedContext = contextOptions[1]
    end

    local entry = FindEntry(priorities, selectedHero, selectedContext)
    if not entry then
        ShowFallback(G.L("Keine Wertepriorität für diese Auswahl verfügbar."))
        G.LayoutGuideTab()
        return
    end

    if #heroOptions > 0 then
        local selectedData = FindHeroDataByKey(heroData, selectedHero)
        G.SetDropdownText(heroDropdown, HeroDisplayText(selectedData, entry.recommendedHero))
        heroDropdown:SetupMenu(function(_, rootDescription)
            for _, data in ipairs(heroData) do
                local candidate = FindEntry(priorities, data.key, selectedContext)
                rootDescription:CreateRadio(
                    HeroDisplayText(data, candidate and candidate.recommendedHero),
                    function() return selectedHero == data.key end,
                    function()
                        selectedHero = data.key
                        heroManuallySelected = true
                        Refresh()
                    end
                )
            end
        end)
        heroDropdown:Show()
        yOffset = DD_HEIGHT + DD_GAP
    end

    local sameContexts = SameContexts(priorities, heroOptions, contextOptions)
    if #contextOptions > 1 and not sameContexts then
        -- Lange Heldentalente samt Empfehlung behalten die volle Breite.
        contextDropdown:ClearAllPoints()
        contextDropdown:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -yOffset)
        contextDropdown:SetPoint("TOPRIGHT", body, "TOPRIGHT", 0, -yOffset)
        G.SetDropdownText(contextDropdown, LocalizeContext(selectedContext))
        contextDropdown:SetupMenu(function(_, rootDescription)
            for _, c in ipairs(contextOptions) do
                rootDescription:CreateRadio(
                    LocalizeContext(c),
                    function()
                        return selectedContext == c
                    end,
                    function()
                        selectedContext = c
                        Refresh()
                    end
                )
            end
        end)
        contextDropdown:Show()
        yOffset = yOffset + DD_HEIGHT + DD_GAP
    end

    local priorityHeight = RenderRanks(entry, yOffset)
    if not priorityHeight then
        priorityText:ClearAllPoints()
        priorityText:SetPoint("TOPLEFT", body, "TOPLEFT", 6, -yOffset)
        priorityText:SetPoint("RIGHT", body, "RIGHT", -6, 0)
        priorityText:SetText(FormatStatGroups(entry.stats, entry.operators, true))
        priorityText:Show()
        priorityHeight = math.max(20, priorityText:GetStringHeight() or 20)
    end
    local totalHeight = yOffset + priorityHeight

    local notes = {}
    local otherHero = selectedHero == heroOptions[1] and heroOptions[2] or heroOptions[1]
    local sameHeroes = #heroOptions == 2 and SamePriority(entry, FindEntry(priorities, otherHero, selectedContext))
    if sameHeroes and sameContexts then
        notes[1] = G.L("Gleiche Wertepriorität für beide Heldentalente in allen Bereichen.")
    elseif sameHeroes then
        notes[1] = G.L("Gleiche Wertepriorität für beide Heldentalente.")
    elseif sameContexts then
        notes[1] = G.L("Gleiche Wertepriorität in allen Bereichen.")
    end
    if entry.previousStats and entry.changedDate then
        local days = DaysSince(entry.changedDate)
        if days and days >= 0 then
            local dayText = days == 0 and G.L("heute") or days == 1 and G.L("gestern")
                or string.format(G.L("vor %d Tagen"), days)
            notes[#notes + 1] = string.format(G.L("Wertepriorität geändert (%s)\nBisher %s"),
                dayText, FormatStatGroups(entry.previousStats, entry.previousOperators, false))
        end
    end
    if #notes > 0 then
        diffText:ClearAllPoints()
        diffText:SetPoint("TOPLEFT", body, "TOPLEFT", 6, -(totalHeight + 5))
        diffText:SetPoint("RIGHT", body, "RIGHT", -6, 0)
        diffText:SetText(table.concat(notes, "\n"))
        diffText:Show()
        totalHeight = totalHeight + (diffText:GetStringHeight() or 14) + 8
    end

    body:SetHeight(totalHeight)
    G.LayoutGuideTab()
end

G.SetGuideSectionBody("statPriority", body)

G.RegisterGuideRefresh(Refresh)

G.RegisterOnSelectionChanged(function()
    selectedHero = nil
    selectedContext = nil
    heroManuallySelected = false
    Refresh()
end)

-- Wenn der Spieler sein Loadout/Hero-Talent wechselt, soll beim nächsten
-- Refresh wieder automatisch der tatsächlich aktive Hero-Baum vorausgewählt
-- werden.
local talentWatcher = CreateFrame("Frame")
talentWatcher:RegisterEvent("ACTIVE_COMBAT_CONFIG_CHANGED")
talentWatcher:RegisterEvent("SELECTED_LOADOUT_CHANGED")
talentWatcher:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")
talentWatcher:SetScript("OnEvent", function(_, event, unit)
    if event == "PLAYER_SPECIALIZATION_CHANGED"
        and unit
        and unit ~= "player"
    then
        return
    end

    if G.GetSelectedClass and G.GetSelectedSpec then
        local classToken = G.GetSelectedClass()
        local specKey = G.GetSelectedSpec()

        if GetOwnSelectedSpecMatches(classToken, specKey) then
            selectedHero = nil
            heroManuallySelected = false

            if G.panel and G.panel:IsShown()
                and (not G.GetActiveTab or G.GetActiveTab() == "guide")
            then
                C_Timer.After(0.05, Refresh)
            end
        end
    end
end)
