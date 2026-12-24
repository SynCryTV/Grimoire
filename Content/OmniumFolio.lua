local ADDON_NAME, G = ...

local folio = G.GuideSections.omniumFolio
local body = CreateFrame("Frame", nil, folio.content)
body:SetHeight(20)

local ROW_HEIGHT = 20
local ICON_SIZE = 16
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

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(ICON_SIZE, ICON_SIZE)
    row.icon:SetPoint("LEFT", 0, 0)

    row:SetScript("OnEnter", function(self)
        if not self.spellId then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetSpellByID(self.spellId)
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", GameTooltip_Hide)

    local labelText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    labelText:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
    labelText:SetJustifyH("LEFT")
    labelText:SetWordWrap(false)
    row.labelText = labelText

    -- KEIN Wortumbruch: die Zeile ist fest auf ROW_HEIGHT (eine Zeile) hoch.
    -- Bricht der Text um, überlappt er die nächste Zeile (genau das war
    -- der gemeldete Bug bei längeren -- v.a. englischen -- Runennamen). Bei
    -- zu langen Namen wird lieber rechts abgeschnitten als umgebrochen.
    local nameText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    nameText:SetPoint("LEFT", labelText, "RIGHT", 4, 0)
    nameText:SetPoint("RIGHT", 0, 0)
    nameText:SetJustifyH("LEFT")
    nameText:SetWordWrap(false)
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

local function ShowRune(i, entry, label, alternative)
    local row = rows[i] or CreateRow(i)
    row.spellId = entry.spellId
    row.icon:SetTexture(GetIconTexture(entry.spellId))
    row.labelText:SetText(label)
    row.labelText:SetWidth(alternative and 72 or (label:match("^Rune %d+$") and 48 or 90))
    row.nameText:SetText(GetLocalizedSpellName(entry.spellId, entry.name))
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", body, "TOPLEFT", alternative and 12 or 0, -((i - 1) * ROW_HEIGHT))
    row:SetPoint("RIGHT", body, "RIGHT", 0, 0)
    row:Show()
end

local function Refresh()
    local classToken = G.GetSelectedClass()
    local specKey = G.GetSelectedSpec()
    local entries = GrimoireOmniumFolio and GrimoireOmniumFolio[classToken] and GrimoireOmniumFolio[classToken][specKey]

    -- Eine Alternative gehört zum vorherigen Schritt und belegt keine Runennummer.
    local count = 0
    for i, entry in ipairs(entries or {}) do
        count = count + 1
        ShowRune(count, entry, RuneLabel(entry.label, i), false)
        if entry.alternatives then
            for _, alternative in ipairs(entry.alternatives) do
                count = count + 1
                ShowRune(count, alternative, G.L("Alternative"), true)
            end
        end
    end
    for i = count + 1, #rows do
        rows[i]:Hide()
    end

    folio.section:SetShown(count > 0)
    body:SetHeight(count * ROW_HEIGHT)
    G.LayoutGuideTab()
end

G.SetGuideSectionBody("omniumFolio", body)

G.RegisterOnDatabaseReady(Refresh)
G.RegisterOnSelectionChanged(Refresh)
