local ADDON_NAME, G = ...

local TAB_KEY = "trinkets"


local trinketsFrame = CreateFrame("Frame", "GrimoireTrinketsTab", G.content)
trinketsFrame:SetPoint("TOPLEFT", G.content, "TOPLEFT", 0, 0)
trinketsFrame:SetPoint("RIGHT", G.content, "RIGHT", 0, 0)

local DD_HEIGHT = 24
local DD_GAP = 8
local ROW_HEIGHT = 38
local HEADER_HEIGHT = 24
-- Platz für das persönliche S+, die Checkbox und den Rang.
local RANK_INSET = 82
local CONTENT_HEIGHT = 500

local TIER_ORDER = { "S", "A", "B", "C", "D" }
local TIER_COLORS = {
    S = { 1.00, 0.50, 0.20 },
    A = { 1.00, 0.82, 0.20 },
    B = { 0.25, 0.75, 1.00 },
    C = { 0.25, 1.00, 0.45 },
    D = { 0.70, 0.70, 0.70 },
}
local PERSONAL_S_PLUS_COLOR = { 0.84, 0.62, 1.00 }

local CONTEXT_OPTIONS = {
    { key = "all",      label = "Alle" },
    { key = "raid",     label = "Schlachtzug" },
    { key = "dungeon",  label = "Mythisch+" },
    { key = "delves",   label = "Tiefen" },
    { key = "crafting", label = "Herstellung" },
}

local CONTEXT_LABELS = {
    raid = "Schlachtzug",
    dungeon = "M+",
    delves = "Tiefen",
    crafting = "Herstellung",
}

local CLASS_ORDER = {
    "DEATHKNIGHT", "DEMONHUNTER", "DRUID", "EVOKER", "HUNTER", "MAGE", "MONK",
    "PALADIN", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR",
}

local selectedContext = "all"
local Refresh
local itemNameCache = {}
local pendingItemNames = {}

-- ============================================================
-- Daten-Helfer
-- ============================================================

local function GetSpecTrinkets(classToken, specKey)
    local classData = GrimoireGearData and GrimoireGearData[classToken]
    local specData = classData and classData[specKey]
    return specData and specData.trinkets
end

local function HasContext(entry, wanted)
    if wanted == "all" then return true end
    if not entry.contexts then return false end

    for _, context in ipairs(entry.contexts) do
        if context == wanted then
            return true
        end
    end
    return false
end

local function ContextText(contexts)
    if not contexts or #contexts == 0 then return "" end

    local labels = {}
    for _, context in ipairs(contexts) do
        labels[#labels + 1] = G.L(CONTEXT_LABELS[context] or context)
    end
    return table.concat(labels, ", ")
end

local function GetTierColor(tier)
    return TIER_COLORS[tier] or { 1, 1, 1 }
end

local function IsTierEnabled(tier)
    if not G.db or not G.db.trinketTierFilters then return true end
    return G.db.trinketTierFilters[tier] ~= false
end

local function IsTooltipTierEnabled(tier)
    if not G.db or not G.db.trinketTooltipTierFilters then return true end
    return G.db.trinketTooltipTierFilters[tier] ~= false
end

local function IsPersonalSTier(itemID)
    return G.db and G.db.personalTrinketSTier and G.db.personalTrinketSTier[itemID] == true
end

local function SetPersonalMarkerColor(row, isMarked)
    if isMarked then
        row.personalLabel:SetTextColor(unpack(PERSONAL_S_PLUS_COLOR))
    else
        row.personalLabel:SetTextColor(0.72, 0.72, 0.72)
    end
end

-- WoWs Lua-5.1-lower arbeitet byteweise. Deutsche Großbuchstaben
-- explizit berücksichtigen und Eingaben mit ss auch für ß finden.
local function SearchText(text)
    return (text:gsub("[A-Z]", string.lower):gsub("Ä", "ä"):gsub("Ö", "ö"):gsub("Ü", "ü"):gsub("ß", "ss"))
end

local refreshQueued = false
local function RefreshLoadedNames()
    if refreshQueued then return end
    refreshQueued = true
    C_Timer.After(0, function()
        refreshQueued = false
        if Refresh and trinketsFrame:IsShown() then Refresh() end
    end)
end

local function GetCachedItemName(itemID)
    if itemNameCache[itemID] then
        return itemNameCache[itemID]
    end

    local name
    if C_Item and C_Item.GetItemNameByID then
        name = C_Item.GetItemNameByID(itemID)
    end

    if name then
        itemNameCache[itemID] = name
        return name
    end

    if not pendingItemNames[itemID] then
        pendingItemNames[itemID] = true
        local item = Item:CreateFromItemID(itemID)
        item:ContinueOnItemLoad(function()
            pendingItemNames[itemID] = nil
            itemNameCache[itemID] = item:GetItemName() or ("Item " .. tostring(itemID))
            RefreshLoadedNames()
        end)
    end

    return nil
end

-- ============================================================
-- Tab UI
-- ============================================================

local contextDropdown = CreateFrame(
    "DropdownButton",
    "GrimoireTrinketsContextDD",
    trinketsFrame,
    "WowStyle1DropdownTemplate"
)
G.Dropdown(contextDropdown)
contextDropdown:SetPoint("TOPLEFT", 0, -18)
contextDropdown:SetSize(G.FIELD_WIDTH, DD_HEIGHT)
local contextLabel = G.GearCaption(trinketsFrame, "Bereich", "accent")
contextLabel:SetPoint("TOPLEFT", 3, 0)
local searchLabel = G.GearCaption(trinketsFrame, "Name oder ID", "accent")
searchLabel:SetPoint("TOPLEFT", G.FIELD_RIGHT + 3, 0)

local searchBox = CreateFrame("EditBox", "GrimoireTrinketsSearchBox", trinketsFrame, "InputBoxTemplate")
searchBox:SetPoint("TOPLEFT", G.FIELD_RIGHT + 6, -18)
searchBox:SetPoint("TOPRIGHT", -4, -18)
searchBox:SetHeight(DD_HEIGHT)
searchBox:SetAutoFocus(false)
G.Font(searchBox, 13)
searchBox:SetMaxLetters(60)
searchBox:SetTextInsets(0, 23, 0, 0)
searchBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
searchBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)

local clearSearch = CreateFrame("Button", "GrimoireTrinketsClearSearch", searchBox)
clearSearch:SetPoint("RIGHT", 0, 0)
clearSearch:SetSize(22, 22)
local clearText = G.GearCaption(clearSearch, "×", "accent")
clearText:SetPoint("CENTER")
clearSearch:SetScript("OnClick", function()
    searchBox:SetText("")
    searchBox:ClearFocus()
end)
clearSearch:Hide()
searchBox:SetScript("OnTextChanged", function(self)
    clearSearch:SetShown((self:GetText() or "") ~= "")
    if Refresh then Refresh() end
end)

local filters = G.GearOptions(trinketsFrame, "GrimoireTrinketsFilters", "Rangfilter", 2, 94)
local infoText = G.GearCaption(filters.button, "Wowhead", "muted")
infoText:SetPoint("RIGHT", -9, 0)
local ownClassCheckbox = G.GearCheckbox(filters.body, "GrimoireTrinketsOwnClassOnly", "Nur eigene Klasse", 166)
ownClassCheckbox:SetPoint("TOPLEFT", 5, -63)
local personalTooltipCheckbox, personalTooltipLabel = G.GearCheckbox(filters.body,
    "GrimoireTrinketsPersonalTooltip", "S+ im Tooltip", 166)
personalTooltipCheckbox:SetPoint("TOPLEFT", 178, -63)
personalTooltipLabel:SetTextColor(unpack(PERSONAL_S_PLUS_COLOR))

local trinketHelp, trinketHelpText = filters.help, filters.helpText
trinketHelp:SetScript("OnEnter", function(self)
    trinketHelpText:SetAlpha(1)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(G.L("Schmuckstück-Rangliste"))
    GameTooltip:AddLine(G.L("Nach Name oder Gegenstands-ID suchen."), 0.85, 0.85, 0.85, true)
    GameTooltip:AddLine(G.L("Rangfilter"), 1.0, 0.82, 0.0)
    GameTooltip:AddLine(G.L("Liste und Tooltip haben getrennte Rangfilter."), 0.85, 0.85, 0.85, true)
    GameTooltip:AddLine(G.L("Nur Spezialisierungen der eigenen Klasse in Tooltips anzeigen."), 0.85, 0.85, 0.85, true)
    GameTooltip:AddLine(G.L("S+ im Tooltip"), unpack(PERSONAL_S_PLUS_COLOR))
    GameTooltip:AddLine(G.L("Die Markierung S+ ist persönlich und gilt unabhängig vom Rang."), 0.85, 0.85, 0.85, true)
    GameTooltip:Show()
end)

trinketHelp:SetScript("OnLeave", function()
    trinketHelpText:SetAlpha(0.8)
    GameTooltip:Hide()
end)

local function ExplainFilter(button, text)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(G.L(text), 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", GameTooltip_Hide)
end
ExplainFilter(ownClassCheckbox, "Nur Spezialisierungen der eigenen Klasse in Tooltips anzeigen.")
ExplainFilter(personalTooltipCheckbox, "S+ im Gegenstandstooltip anzeigen.")

ownClassCheckbox:SetScript("OnClick", function(self)
    if not G.db then return end
    G.db.trinketTiersAllClasses = not self:GetChecked()
end)

personalTooltipCheckbox:SetScript("OnClick", function(self)
    if not G.db then return end
    G.db.showPersonalTrinketSTierInTooltips = self:GetChecked() == true
end)

local function TierControls(caption, name, dbKey, y, refreshList)
    local label = G.GearCaption(filters.body, caption, "accent")
    label:SetPoint("TOPLEFT", 10, -(y + 6))
    local checks = {}
    for i, tier in ipairs(TIER_ORDER) do
        local cb, text = G.GearCheckbox(filters.body, name .. tier, tier, 48)
        cb:SetPoint("TOPLEFT", 82 + (i - 1) * 54, -y)
        text:SetTextColor(unpack(GetTierColor(tier)))
        cb.tier = tier
        cb:SetScript("OnClick", function(self)
            if not G.db then return end
            G.db[dbKey] = G.db[dbKey] or {}
            G.db[dbKey][self.tier] = self:GetChecked() == true
            if refreshList and Refresh then Refresh() end
        end)
        checks[tier] = cb
    end
    return checks
end
local tierCheckboxes = TierControls("Liste", "GrimoireTrinketsTierFilter", "trinketTierFilters", 5, true)
local tooltipTierCheckboxes = TierControls("Tooltip", "GrimoireTrinketsTooltipTierFilter", "trinketTooltipTierFilters", 33, false)

local scrollFrame = CreateFrame(
    "ScrollFrame",
    "GrimoireTrinketsScrollFrame",
    trinketsFrame
)
scrollFrame:SetPoint("TOPLEFT", filters, "BOTTOMLEFT", 0, -DD_GAP)
scrollFrame:SetPoint("RIGHT", trinketsFrame, "RIGHT", -20, 0)
scrollFrame:SetHeight(CONTENT_HEIGHT - filters:ControlsHeight() - DD_GAP)

local scrollChild = CreateFrame("Frame", nil, scrollFrame)
scrollChild:SetPoint("TOPLEFT")
scrollChild:SetWidth(math.max(1, scrollFrame:GetWidth()))
scrollChild:SetHeight(1)
scrollFrame:SetScrollChild(scrollChild)

scrollFrame:HookScript("OnSizeChanged", function(self)
    scrollChild:SetWidth(math.max(1, self:GetWidth()))
end)

local ResetList = G.SmoothScroll(scrollFrame, scrollChild, 76)
G.RegisterOnActiveTabChanged(function(key)
    if key == TAB_KEY then ResetList() end
end)

local rows = {}
local trinketSlots = { invSlot = INVSLOT_TRINKET1 or 13, pairedSlot = INVSLOT_TRINKET2 or 14 }
local headers = {}

local fallbackText = G.Label(scrollChild, "GameFontHighlightSmall")
fallbackText:SetPoint("TOPLEFT", 4, -4)
fallbackText:SetPoint("RIGHT", scrollChild, "RIGHT", -4, 0)
fallbackText:SetJustifyH("LEFT")
G.Tint(fallbackText, "muted")
fallbackText:Hide()

local function CreateHeader(index)
    local header = CreateFrame("Frame", nil, scrollChild)
    header:SetHeight(HEADER_HEIGHT)
    local title = G.Label(header, "GameFontNormal")
    title:SetPoint("LEFT", 5, 0)
    local line = header:CreateTexture(nil, "BORDER")
    line:SetPoint("LEFT", title, "RIGHT", 9, 0)
    line:SetPoint("RIGHT", header, "RIGHT", -4, 0)
    line:SetHeight(1)
    line:SetColorTexture(1, 1, 1)
    G.Tint(line, "edge", .62)
    header.title = title
    headers[index] = header
    return header
end

local function CreateRow(index)
    local row = CreateFrame("Button", nil, scrollChild)
    row.slotDef = trinketSlots
    row:SetHeight(ROW_HEIGHT)
    row:SetScript("OnEnter", function(self)
        if not self.itemId then return end
        G.ShowGearTooltip(self)
        local detail = row.detailText:GetText()
        if detail and detail ~= "" then GameTooltip:AddLine(detail, 0.7, 0.82, 1, true) end
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", GameTooltip_Hide)

    G.StyleGearRow(row, index, RANK_INSET)
    local detailText = G.Label(row, "GameFontDisableSmall")
    detailText:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 9, -1)
    detailText:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -RANK_INSET, 4)
    detailText:SetJustifyH("LEFT")
    detailText:SetWordWrap(false)
    G.Tint(detailText, "muted")
    row.detailText = detailText

    local tierText = G.Label(row, "GameFontNormalLarge")
    tierText:SetPoint("RIGHT", row, "RIGHT", -4, 0)
    tierText:SetWidth(28)
    tierText:SetJustifyH("CENTER")
    row.tierText = tierText

    local personalCheck = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
    personalCheck:SetSize(22, 22)
    personalCheck:SetPoint("RIGHT", tierText, "LEFT", -2, 0)
    personalCheck:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self:GetChecked() and G.L("Persönliche Markierung entfernen")
            or G.L("Als persönlichen Favoriten markieren"))
        GameTooltip:Show()
    end)
    personalCheck:SetScript("OnLeave", GameTooltip_Hide)
    personalCheck:SetScript("OnClick", function(self)
        if not self.itemId or not G.db then return end
        G.db.personalTrinketSTier = G.db.personalTrinketSTier or {}
        G.db.personalTrinketSTier[self.itemId] = self:GetChecked() and true or nil
        GameTooltip:Hide()
        SetPersonalMarkerColor(row, self:GetChecked())
        if Refresh then Refresh() end
    end)
    local label = G.Label(personalCheck, "GameFontNormalSmall")
    label:SetPoint("RIGHT", personalCheck, "LEFT", -1, 0)
    label:SetText("S+")
    label:SetWidth(19)
    label:SetJustifyH("CENTER")
    label:SetTextColor(0.72, 0.72, 0.72)
    row.personalCheck = personalCheck
    row.personalLabel = label

    row:Hide()
    rows[index] = row
    return row
end

local function HideUnused(usedRows, usedHeaders)
    for i = usedRows + 1, #rows do
        rows[i]:Hide()
    end
    for i = usedHeaders + 1, #headers do
        headers[i]:Hide()
    end
end

G.ObserveGearChanges(trinketsFrame, rows)

local listHeight = 0
local function ReportContentHeight(folding)
    if G.GetActiveTab() ~= TAB_KEY then return end
    local height = math.max(filters:ControlsHeight() + DD_GAP + 65, math.min(CONTENT_HEIGHT, G.MaxContentHeight()))
    trinketsFrame:SetHeight(height)
    scrollFrame:SetHeight(math.max(1, height - filters:ControlsHeight() - DD_GAP))
    scrollChild:SetHeight(math.max(listHeight, scrollFrame:GetHeight()))
    G.SetPanelContentHeight(height, folding)
end
filters.onToggle = function() ReportContentHeight(true) end
G.RegisterOnViewportChanged(ReportContentHeight)

local lastSearch, lastClass, lastSpec, lastContext
Refresh = function()
    ownClassCheckbox:SetChecked(not (G.db and G.db.trinketTiersAllClasses))
    personalTooltipCheckbox:SetChecked(not G.db or G.db.showPersonalTrinketSTierInTooltips ~= false)
    local enabled = 0
    for _, tier in ipairs(TIER_ORDER) do
        local show = IsTierEnabled(tier)
        if show then enabled = enabled + 1 end
        tierCheckboxes[tier]:SetChecked(show)
        tooltipTierCheckboxes[tier]:SetChecked(IsTooltipTierEnabled(tier))
    end
    filters.title:SetText(string.format("%s   %d/%d", G.L("Rangfilter"), enabled, #TIER_ORDER))

    local searchQuery = SearchText(searchBox:GetText() or ""):match("^%s*(.-)%s*$") or ""

    G.SetDropdownText(contextDropdown, G.L(
        (function()
            for _, option in ipairs(CONTEXT_OPTIONS) do
                if option.key == selectedContext then return option.label end
            end
            return G.L("Alle")
        end)()
    ))

    contextDropdown:SetupMenu(function(_, rootDescription)
        for _, option in ipairs(CONTEXT_OPTIONS) do
            rootDescription:CreateRadio(
                G.L(option.label),
                function() return selectedContext == option.key end,
                function()
                    selectedContext = option.key
                    Refresh()
                end
            )
        end
    end)

    local classToken = G.GetSelectedClass and G.GetSelectedClass()
    local specKey = G.GetSelectedSpec and G.GetSelectedSpec()
    local trinkets = classToken and specKey and GetSpecTrinkets(classToken, specKey)

    if lastSearch ~= searchQuery or lastClass ~= classToken or lastSpec ~= specKey or lastContext ~= selectedContext then
        lastSearch, lastClass, lastSpec, lastContext = searchQuery, classToken, specKey, selectedContext
        ResetList()
    end
    fallbackText:Hide()

    if not trinkets or #trinkets == 0 then
        HideUnused(0, 0)
        fallbackText:SetText(G.L("Keine Schmuckstücke für diese Spezialisierung verfügbar."))
        fallbackText:Show()
        listHeight = 60
        ReportContentHeight()
        return
    end

    local loadingNames = false
    local byTier = {}
    local personalEntries = {}
    for _, tier in ipairs(TIER_ORDER) do
        byTier[tier] = {}
    end

    for _, entry in ipairs(trinkets) do
        if entry.itemId
            and entry.tier
            and byTier[entry.tier]
            and HasContext(entry, selectedContext)
            and (IsPersonalSTier(entry.itemId) or IsTierEnabled(entry.tier))
        then
            local include = true
            if searchQuery ~= "" and tostring(entry.itemId) ~= searchQuery then
                local itemName = GetCachedItemName(entry.itemId)
                if not itemName then loadingNames = true end
                include = itemName and SearchText(itemName):find(searchQuery, 1, true) ~= nil
            end

            if include then
                if IsPersonalSTier(entry.itemId) then
                    personalEntries[#personalEntries + 1] = entry
                else
                    byTier[entry.tier][#byTier[entry.tier] + 1] = entry
                end
            end
        end
    end

    local y = 0
    local rowIndex = 0
    local headerIndex = 0
    local any = false

    local displayGroups = {}
    if #personalEntries > 0 then
        displayGroups[#displayGroups + 1] = {
            label = G.L("S+ · Persönliche Favoriten"),
            color = PERSONAL_S_PLUS_COLOR,
            entries = personalEntries,
        }
    end
    for _, tier in ipairs(TIER_ORDER) do
        displayGroups[#displayGroups + 1] = {
            label = string.format(G.L("Rang %s"), tier),
            color = GetTierColor(tier),
            entries = byTier[tier],
        }
    end

    for _, group in ipairs(displayGroups) do
        local tierEntries = group.entries
        if #tierEntries > 0 then
            any = true
            headerIndex = headerIndex + 1
            local header = headers[headerIndex] or CreateHeader(headerIndex)
            local tc = group.color

            header:ClearAllPoints()
            header:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 0, -y)
            header:SetPoint("TOPRIGHT", scrollChild, "TOPRIGHT", 0, -y)
            header.title:SetText(group.label)
            header.title:SetTextColor(tc[1], tc[2], tc[3])
            header:Show()
            y = y + HEADER_HEIGHT

            for _, entry in ipairs(tierEntries) do
                rowIndex = rowIndex + 1
                local row = rows[rowIndex] or CreateRow(rowIndex)

                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 0, -y)
                row:SetPoint("RIGHT", scrollChild, "RIGHT", 0, 0)

                row.itemId = entry.itemId
                row.icon:SetTexture(134400)

                row.nameText:SetText(itemNameCache[entry.itemId] or ("Item " .. tostring(entry.itemId)))
                row.baseItem = nil
                G.UpdateGearEquipped(row)

                local context = ContextText(entry.contexts)
                local source = G.GearSourceLabel(entry.source)
                row.detailText:SetText(context ~= "" and source ~= "" and (context .. "  ·  " .. source)
                    or (context .. source))

                local tc = GetTierColor(entry.tier)
                row.tierText:SetText(G.L(entry.tier))
                row.tierText:SetTextColor(tc[1], tc[2], tc[3])

                row.personalCheck.itemId = entry.itemId
                row.personalCheck:SetChecked(IsPersonalSTier(entry.itemId))
                SetPersonalMarkerColor(row, IsPersonalSTier(entry.itemId))

                local item = Item:CreateFromItemID(entry.itemId)
                item:ContinueOnItemLoad(function()
                    -- Row kann inzwischen recycelt worden sein.
                    if row.itemId ~= entry.itemId then return end

                    row.icon:SetTexture(item:GetItemIcon() or 134400)
                    local name = item:GetItemName()
                    if name then itemNameCache[entry.itemId] = name end
                    row.nameText:SetText(name or ("Item " .. tostring(entry.itemId)))
                    row.baseItem = item
                    G.UpdateGearEquipped(row)
                end)

                row:Show()
                y = y + ROW_HEIGHT
            end

            y = y + 4
        end
    end

    HideUnused(rowIndex, headerIndex)

    if not any then
        fallbackText:SetText(loadingNames and G.L("Namen werden geladen …")
            or G.L("Keine passenden Schmuckstücke gefunden."))
        fallbackText:Show()
        y = 60
    end

    listHeight = y
    ReportContentHeight()
end

G.RegisterTabContent(TAB_KEY, trinketsFrame)

if G.RegisterOnActiveTabChanged then
    G.RegisterOnActiveTabChanged(function(tabKey)
        if tabKey == TAB_KEY then
            Refresh()
        end
    end)
end

G.RegisterOnDatabaseReady(Refresh)
G.RegisterOnSelectionChanged(Refresh)

-- ============================================================
-- Tooltip: "Beste Ausrüstung"
-- Zeigt ALLE Klassen/Specs, für die das Item in den Wowhead-
-- Trinket-Tierdaten vorkommt.
-- ============================================================

local function IsSecret(value)
    return issecretvalue and issecretvalue(value)
end

local function GetTooltipItemID(tooltip, tooltipData)
    if IsSecret(tooltipData) or (tooltipData and IsSecret(tooltipData.id)) then return nil end
    if tooltipData and type(tooltipData.id) == "number" then
        return tooltipData.id
    end

    if TooltipUtil and TooltipUtil.GetDisplayedItem then
        local first, second = TooltipUtil.GetDisplayedItem(tooltip)
        if IsSecret(first) or IsSecret(second) then return nil end
        if type(first) == "number" then
            return first
        end
        if type(second) == "string" then
            local itemID = C_Item.GetItemInfoInstant(second)
            if itemID then return itemID end
        end
    end

    if tooltip and tooltip.GetItem then
        local _, itemLink = tooltip:GetItem()
        if IsSecret(itemLink) then return nil end
        if itemLink then
            local itemID = C_Item.GetItemInfoInstant(itemLink)
            if itemID then return itemID end
        end
    end

    if tooltip and tooltip.GetTooltipData then
        local data = tooltip:GetTooltipData()
        if IsSecret(data) or (data and (IsSecret(data.id) or IsSecret(data.hyperlink))) then return nil end
        if data then
            if type(data.id) == "number" then
                return data.id
            end
            if type(data.hyperlink) == "string" then
                local itemID = C_Item.GetItemInfoInstant(data.hyperlink)
                if itemID then return itemID end
            end
        end
    end

    return nil
end

local function TooltipAlreadyHasBestGear(tooltip)
    local tooltipName = tooltip and tooltip.GetName and tooltip:GetName()
    if not tooltipName or not tooltip.NumLines then return false end

    for i = 1, tooltip:NumLines() do
        local left = _G[tooltipName .. "TextLeft" .. i]
        local text = left and left:GetText()
        if not IsSecret(text) and (text == G.L("Beste Ausrüstung") or text == G.L("Persönliches S+-Tier")) then
            return true
        end
    end

    return false
end

local function FindTrinketMatches(itemID)
    local matches = {}
    local tierRank = { S = 1, A = 2, B = 3, C = 4, D = 5 }

    local _, playerClassToken = UnitClass("player")
    local showAllClasses = G.db and G.db.trinketTiersAllClasses == true

    for _, classToken in ipairs(CLASS_ORDER) do
        if showAllClasses or classToken == playerClassToken then
            local classData = GrimoireGearData and GrimoireGearData[classToken]
            local specKeys = G.SPEC_KEYS and G.SPEC_KEYS[classToken]

            if classData and specKeys then
                for _, specKey in ipairs(specKeys) do
                    local specData = classData[specKey]
                    -- Die Trinketliste enthält bewusst mehr Items als die
                    -- beiden Overall-BiS-Slots. Tooltip und Liste müssen
                    -- daher dieselbe vollständige Tierdatenquelle verwenden.
                    local trinkets = specData and specData.trinkets
                    if trinkets then
                        for _, entry in ipairs(trinkets) do
                            if entry.itemId == itemID
                                and IsTooltipTierEnabled(entry.tier)
                            then
                                matches[#matches + 1] = {
                                    classToken = classToken,
                                    specKey = specKey,
                                    tier = entry.tier,
                                }
                                break
                            end
                        end
                    end
                end
            end
        end
    end

    -- Persönliche S+-Markierungen stehen separat darüber. Für die normalen
    -- Zeilen folgt zuerst die eingeloggte Klasse, jeweils S bis D; danach
    -- kommen andere Klassen ebenfalls in Tier-Reihenfolge.
    table.sort(matches, function(a, b)
        local aOwn = a.classToken == playerClassToken
        local bOwn = b.classToken == playerClassToken
        if aOwn ~= bOwn then return aOwn end

        local aRank = tierRank[a.tier] or 99
        local bRank = tierRank[b.tier] or 99
        if aRank ~= bRank then return aRank < bRank end

        if a.classToken ~= b.classToken then
            return a.classToken < b.classToken
        end
        return a.specKey < b.specKey
    end)

    return matches
end

local function OnTooltipTrinket(tooltip, tooltipData)
    local itemID = GetTooltipItemID(tooltip, tooltipData)
    if IsSecret(itemID) or not itemID then return end

    local personal = IsPersonalSTier(itemID)
        and (not G.db or G.db.showPersonalTrinketSTierInTooltips ~= false)
    local matches = FindTrinketMatches(itemID)
    -- S+ bleibt sichtbar, selbst wenn das zugrundeliegende normale Tier
    -- für Tooltips ausgeblendet wurde.
    if not personal and #matches == 0 then return end
    if TooltipAlreadyHasBestGear(tooltip) then return end

    tooltip:AddLine(G.L(" "))
    if personal then
        tooltip:AddLine(G.L("Persönliches S+-Tier"), unpack(PERSONAL_S_PLUS_COLOR))
    end
    if #matches == 0 then tooltip:Show(); return end
    tooltip:AddLine(G.L("Beste Ausrüstung"), 1.00, 0.82, 0.20)

    for _, match in ipairs(matches) do
        local specName, specIcon = G.GetSpecInfo(match.classToken, match.specKey)
        local className = G.GetClassDisplayName(match.classToken) or match.classToken
        local leftText = ""

        if specIcon then
            leftText = G.GetSpecIconMarkup(specIcon, 14)
        end

        leftText = leftText .. (specName or match.specKey) .. " " .. className

        if match.tier then
            local tc = GetTierColor(match.tier)
            tooltip:AddDoubleLine(
                leftText,
                match.tier,
                1, 1, 1,
                tc[1], tc[2], tc[3]
            )
        else
            tooltip:AddLine(G.L(leftText), 1, 1, 1)
        end
    end

    tooltip:Show()
end

TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnTooltipTrinket)
