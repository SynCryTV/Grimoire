local ADDON_NAME, G = ...

local folio = G.GuideSections.omniumFolio
local body = CreateFrame("Frame", nil, folio.content)
body:SetHeight(20)

local ROW_HEIGHT = 26
local ICON_SIZE = 20
local rows = {}

-- Icon-Textur ist API-übergreifend robust: neuere Clients liefern sie über
-- C_Spell.GetSpellTexture, ältere über das globale GetSpellTexture. Fällt
-- beides aus (z.B. ungültige spellId), zeigen wir ein Fragezeichen-Icon
-- statt eines leeren Frames.
local function GetIconTexture(spellId)
    if C_Spell and C_Spell.GetSpellTexture then
        local tex = C_Spell.GetSpellTexture(spellId)
        if tex then return tex end
    end
    if GetSpellTexture then
        local tex = GetSpellTexture(spellId)
        if tex then return tex end
    end
    return "Interface\\Icons\\INV_Misc_QuestionMark"
end

-- Die Scraper-Daten (entry.name) sind Rohtext von Wowhead, also englisch.
-- Der Tooltip zeigt trotzdem schon deutsche Namen an, weil GameTooltip:
-- SetSpellByID() Blizzards eigene, client-lokalisierte Datenbank nutzt --
-- dieselbe Quelle fragen wir hier für den Zeilentext ab, damit beides
-- konsistent deutsch ist. entry.name bleibt nur als Fallback, falls der
-- Client den Spell (noch) nicht kennt (z.B. sehr neue Season-Runen).
local function GetLocalizedSpellName(spellId, fallbackName)
    if C_Spell and C_Spell.GetSpellInfo then
        local info = C_Spell.GetSpellInfo(spellId)
        if info and info.name then return info.name end
    end
    if GetSpellInfo then
        local name = GetSpellInfo(spellId)
        if name then return name end
    end
    return fallbackName
end

local function CreateRow(i)
    local row = CreateFrame("Button", nil, body)
    row:SetHeight(ROW_HEIGHT)

    -- Die alternierenden Bänder folgen der Runennummer, nicht der Zahl
    -- der Alternativen. Der ganze Eintrag bleibt für den Tooltip aktiv.
    row.stripe = row:CreateTexture(nil, "BACKGROUND")
    row.stripe:SetAllPoints()
    row.stripe:SetColorTexture(1, 1, 1)
    G.Tint(row.stripe, "header", .42)
    local hover = row:CreateTexture(nil, "BACKGROUND", nil, 1)
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1)
    G.Tint(hover, "accent")

    -- Die dünne Verbindung links ordnet eine Ersatzrune ihrem Schritt zu.
    row.stem = row:CreateTexture(nil, "BORDER")
    row.stem:SetWidth(1)
    row.stem:SetPoint("TOPLEFT", 16, 0)
    row.stem:SetPoint("BOTTOMLEFT", row, "LEFT", 16, 0)
    row.stem:SetColorTexture(1, 1, 1)
    G.Tint(row.stem, "edge")
    row.branch = row:CreateTexture(nil, "BORDER")
    row.branch:SetSize(12, 1)
    row.branch:SetPoint("LEFT", 16, 0)
    row.branch:SetColorTexture(1, 1, 1)
    G.Tint(row.branch, "edge")

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(ICON_SIZE, ICON_SIZE)
    row.icon:SetTexCoord(.07, .93, .07, .93)
    local rim = row:CreateTexture(nil, "BORDER")
    rim:SetPoint("TOPLEFT", row.icon, "TOPLEFT", -1, 1)
    rim:SetPoint("BOTTOMRIGHT", row.icon, "BOTTOMRIGHT", 1, -1)
    rim:SetColorTexture(1, 1, 1)
    G.Tint(rim, "edge")

    row:SetScript("OnEnter", function(self)
        if not self.spellId then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetSpellByID(self.spellId)
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", GameTooltip_Hide)
    G.SoftHighlight(row, hover, 0, .11)

    local labelText = G.Label(row, "GameFontHighlightSmall")
    labelText:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
    labelText:SetJustifyH("LEFT")
    labelText:SetWordWrap(true)
    G.Tint(labelText, "accent")
    row.labelText = labelText

    -- Lange lokalisierte Namen dürfen umbrechen. ShowRune berücksichtigt
    -- beim Positionieren der nächsten Rune beide Texthöhen.
    local nameText = G.Label(row, "GameFontHighlight")
    nameText:SetPoint("LEFT", labelText, "RIGHT", 4, 0)
    nameText:SetPoint("RIGHT", -5, 0)
    nameText:SetJustifyH("LEFT")
    nameText:SetWordWrap(true)
    G.Tint(nameText, "text")
    row.nameText = nameText

    row:Hide()
    rows[i] = row
    return row
end

local function RuneLabel(label, index)
    if not label or label == "" then return "Rune " .. index end
    local week = label:match("^Week ([%d%-]+)$")
    if week then return string.format(G.L("Woche %s"), week) end
    local swap = label:match("^Week (%d+) %- Swap Core Rune$")
    if swap then return string.format(G.L("Woche %s - Kernrune wechseln"), swap) end
    return label
end

local function ShowRune(i, entry, label, alternative, offset, number)
    local row = rows[i] or CreateRow(i)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -offset)
    row:SetPoint("RIGHT", body, "RIGHT", 0, 0)
    row.stripe:SetShown(number % 2 == 1)
    row.stem:SetShown(alternative)
    row.branch:SetShown(alternative)
    row.spellId = entry.spellId
    row.icon:SetPoint("LEFT", row, "LEFT", alternative and 32 or 6, 0)
    row.icon:SetTexture(GetIconTexture(entry.spellId))
    row.labelText:SetText(label)
    row.labelText:SetWidth(alternative and 72 or (label:match("^Rune %d+$") and 48 or 90))
    row.nameText:SetText(GetLocalizedSpellName(entry.spellId, entry.name))
    row:Show()
    local height = math.max(ROW_HEIGHT, row.labelText:GetStringHeight() + 6, row.nameText:GetStringHeight() + 6)
    row:SetHeight(height)
    return height
end

local function Refresh()
    local classToken = G.GetSelectedClass()
    local specKey = G.GetSelectedSpec()
    local entries = GrimoireOmniumFolio and GrimoireOmniumFolio[classToken] and GrimoireOmniumFolio[classToken][specKey]

    -- Eine Alternative gehört zum vorherigen Schritt und belegt keine Runennummer.
    local count, height = 0, 0
    for i, entry in ipairs(entries or {}) do
        count = count + 1
        height = height + ShowRune(count, entry, RuneLabel(entry.label, i), false, height, i)
        if entry.alternatives then
            for _, alternative in ipairs(entry.alternatives) do
                count = count + 1
                height = height + ShowRune(count, alternative, G.L("Alternative"), true, height, i)
            end
        end
    end
    for i = count + 1, #rows do
        rows[i]:Hide()
    end

    folio.section:SetShown(count > 0)
    body:SetHeight(height)
    G.LayoutGuideTab()
end

G.SetGuideSectionBody("omniumFolio", body)

G.RegisterGuideRefresh(Refresh)
G.RegisterOnSelectionChanged(Refresh)
