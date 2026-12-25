local ADDON_NAME, G = ...
local L = G.L

local STAT_ORDER = { "mastery", "haste", "crit", "versatility" }
local STAT_LABELS = {
    mastery = L("Meisterschaft"), haste = L("Tempo"),
    crit = L("Kritischer Trefferwert"), versatility = L("Vielseitigkeit"),
}
local CONTEXT_LABELS = { ["Mythic+"] = L("Mythisch+"), Raid = L("Raid") }
local STAT_COMBAT_RATING = {
    mastery = CR_MASTERY,
    haste = CR_HASTE_MELEE, -- Melee/Ranged/Spell-Haste nutzen denselben Rating-Wert
    crit = CR_CRIT_MELEE,   -- ebenso für Crit

    -- In Retail/Midnight gibt es keinen zuverlässigen allgemeinen
    -- CR_VERSATILITY-Wert. Für den sichtbaren Versatility-Ratingwert
    -- verwenden wir den Damage-Done-Ratingtyp.
    versatility = CR_VERSATILITY_DAMAGE_DONE or CR_VERSATILITY,
}

local body = CreateFrame("Frame", nil, G.GuideSections.statTargets.content)
body:SetHeight(20)

local CONTEXT_DD_HEIGHT = 24
local LABEL_HEIGHT = 15
local BAR_HEIGHT = 9
local ROW_HEIGHT = LABEL_HEIGHT + 3 + BAR_HEIGHT
local ROW_GAP = 8
local MAX_ROWS = 4
local INSET, DELTA_WIDTH, HEADING_HEIGHT = 6, 94, 21

local contextDropdown = CreateFrame("DropdownButton", "GrimoireStatTargetContextDD", body, "WowStyle1DropdownTemplate")
G.Dropdown(contextDropdown)
contextDropdown:SetPoint("TOPLEFT", 0, 0)
contextDropdown:SetPoint("TOPRIGHT", 0, 0)
contextDropdown:SetHeight(CONTEXT_DD_HEIGHT)
contextDropdown:Hide()

-- Wird nur eingeblendet, wenn fuer die aktive Raid-Spec noch keine
-- ausreichend belastbaren Mythic-Daten vorliegen. Der HC-Endboss-Fallback
-- ist bewusst kein allgemeiner Fehlerzustand: Er wird ausschliesslich fuer
-- Specs markiert, bei denen der Mythic-Datensatz zu klein war.
local dataWarning = CreateFrame("Button", nil, body)
dataWarning:SetSize(20, 20)
dataWarning:SetPoint("TOPRIGHT", body, "TOPRIGHT", 0, -2)
dataWarning:EnableMouse(true)
local dataWarningText = G.Label(dataWarning, "GameFontNormalLarge")
dataWarningText:SetPoint("CENTER", 0, 0)
dataWarningText:SetText("!")
dataWarningText:SetTextColor(1.0, 0.78, 0.12)
dataWarning:Hide()

-- Ein Spaltenkopf hält die Ist-/Zielwerte unabhängig vom Vorzeichen der
-- Abweichung genau untereinander. Die Namen behalten mindestens 150 Punkte.
local headings = CreateFrame("Frame", nil, body)
headings:SetHeight(HEADING_HEIGHT)
local function Heading(text, side, offset)
    local label = G.Label(headings, "GameFontNormalSmall")
    label:SetPoint(side, offset, 2)
    label:SetText(text)
    G.Tint(label, "accent")
end
Heading(L("Attribut"), "LEFT", INSET)
Heading(L("Ist / Ziel"), "RIGHT", -INSET - DELTA_WIDTH)
Heading(L("Abweichung"), "RIGHT", -INSET)
local rule = headings:CreateTexture(nil, "BACKGROUND")
rule:SetPoint("BOTTOMLEFT", INSET, 3)
rule:SetPoint("BOTTOMRIGHT", -INSET, 3)
rule:SetHeight(1)
rule:SetColorTexture(1, 1, 1)
G.Tint(rule, "edge", .55)
headings:Hide()

local rows = {}
for i = 1, MAX_ROWS do
    local row = CreateFrame("Frame", nil, body)
    row:SetHeight(ROW_HEIGHT)

    local label = G.Label(row, "GameFontHighlight")
    label:SetPoint("TOPLEFT", 0, 0)
    G.Tint(label, "text")
    row.label = label

    local valueText = G.Label(row, "GameFontHighlight")
    valueText:SetPoint("TOPRIGHT", -DELTA_WIDTH, 0)
    G.Tint(valueText, "text")
    row.valueText = valueText
    local delta = G.Label(row, "GameFontNormalSmall")
    delta:SetPoint("TOPRIGHT", 0, -1)
    row.delta = delta

    local barBg = row:CreateTexture(nil, "BACKGROUND")
    barBg:SetPoint("TOPLEFT", 0, -(LABEL_HEIGHT + 3))
    barBg:SetPoint("RIGHT", 0, 0)
    barBg:SetHeight(BAR_HEIGHT)
    barBg:SetColorTexture(1, 1, 1, 1)
    G.Tint(barBg, "edge", .72)
    row.barBg = barBg

    local bar = CreateFrame("StatusBar", nil, row)
    bar:SetPoint("TOPLEFT", barBg, "TOPLEFT", 1, -1)
    bar:SetPoint("BOTTOMRIGHT", barBg, "BOTTOMRIGHT", -1, 1)
    bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    bar:SetMinMaxValues(0, 1)
    row.bar = bar
    local trough = bar:CreateTexture(nil, "BACKGROUND")
    trough:SetAllPoints()
    trough:SetColorTexture(.025, .02, .035)
    local glint = bar:CreateTexture(nil, "OVERLAY")
    glint:SetPoint("TOPLEFT")
    glint:SetPoint("TOPRIGHT")
    glint:SetHeight(1)
    glint:SetColorTexture(1, 1, 1, .17)

    -- Zielmarke: senkrechter Strich genau an der Stelle, wo das Wertziel
    -- innerhalb des Balken-Puffers (siehe BAR_HEADROOM) sitzt. Muss auf dem
    -- Balken selbst (nicht auf row) liegen, sonst zeichnet die Füllung des
    -- Balken-Kindrahmens darüber.
    -- Der helle Bereich umfasst dieselbe Toleranz wie die Textanzeige.
    local range = bar:CreateTexture(nil, "OVERLAY", nil, 1)
    range:SetColorTexture(1, 1, 1)
    G.Tint(range, "accent", .24)
    local tick = bar:CreateTexture(nil, "OVERLAY", nil, 3)
    tick:SetWidth(2)
    tick:SetColorTexture(1, 1, 1, 1)
    G.Tint(tick, "accent")
    row.tick = tick
    range:SetPoint("CENTER", tick)
    range:SetHeight(BAR_HEIGHT - 2)
    row.range = range
    local outline = bar:CreateTexture(nil, "OVERLAY", nil, 2)
    outline:SetPoint("TOPLEFT", tick, -1, 0)
    outline:SetPoint("BOTTOMRIGHT", tick, 1, 0)
    outline:SetColorTexture(.04, .025, .01, .8)
    for _, point in ipairs({ "TOP", "BOTTOM" }) do
        local cap = bar:CreateTexture(nil, "OVERLAY", nil, 4)
        cap:SetPoint(point, tick)
        cap:SetSize(6, 1)
        cap:SetColorTexture(1, 1, 1)
        G.Tint(cap, "accent")
    end

    row:Hide()
    rows[i] = row
end

local fallbackText = G.Label(body, "GameFontHighlightSmall")
fallbackText:SetJustifyH("LEFT")
G.Tint(fallbackText, "muted")
fallbackText:Hide()

local currentContext -- "Mythic+" oder "Raid"

local function HasLimitedData(snapshot)
    if not snapshot then return false end

    -- limited wird vom Scraper fuer explizite Fallbacks gesetzt. Die
    -- Quellenprüfung hält bereits ausgelieferte Daten kompatibel, die noch
    -- vor diesem Feld erzeugt wurden.
    if snapshot.limited then return true end
    return snapshot.source == "Warcraft Logs Heroisch-Endboss"
end

local function UpdateDataWarning(snapshot)
    if not HasLimitedData(snapshot) then
        dataWarning:Hide()
        return false
    end

    dataWarning.samples = tonumber(snapshot.samples) or 0
    dataWarning:Show()
    return true
end

dataWarning:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(L("Begrenzte Raid-Daten"), 1.0, 0.78, 0.12)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(
        L("Für diese Spec fehlen verlässliche Mythic-Daten. Die Werteziele basieren auf heroischen Logs und können ungenauer sein."),
        0.9, 0.9, 0.9, true
    )
    if self.samples > 0 then
        GameTooltip:AddLine(string.format(L("Aktuell verwendete Samples: %d"), self.samples), 0.65, 0.65, 0.65)
    end
    GameTooltip:Show()
end)
dataWarning:SetScript("OnLeave", GameTooltip_Hide)

local function GetLivePlayerStatRating(statKey)
    local ratingIndex = STAT_COMBAT_RATING[statKey]
    if not ratingIndex then
        return nil
    end

    local value = GetCombatRating(ratingIndex)
    -- Midnight kann Kampfwerte in M+/Kampf-Kontexten als geschützte
    -- "secret number" liefern. Addons dürfen diese Werte nicht runden,
    -- vergleichen oder anderweitig arithmetisch verarbeiten.
    if type(issecretvalue) == "function" and issecretvalue(value) then
        return nil
    end
    if value == nil then
        return nil
    end

    return math.floor(value + 0.5)
end

local function HasRestrictedLivePlayerStats()
    if type(issecretvalue) ~= "function" then
        return false
    end

    for _, ratingIndex in pairs(STAT_COMBAT_RATING) do
        if issecretvalue(GetCombatRating(ratingIndex)) then
            return true
        end
    end
    return false
end

local TOLERANCE = .05
local function ClassifyDelta(current, target)
    -- A zero target is still a target: any positive current value is above it.
    if target <= 0 then return current > 0 and "above" or "at" end
    local ratio = current / target
    if ratio > 1 + TOLERANCE then return "above"
    elseif ratio >= 1 - TOLERANCE then return "at"
    else return "below" end
end

local DELTA_COLORS = {
    above = { 0.48, 0.77, 1.00 },
    at    = { 0.52, 0.90, 0.73 },
    below = { 1.00, 0.60, 0.45 },
}

-- Der Balken zeigt nicht nur bis zum Ziel, sondern noch etwas Puffer
-- darüber (30%), damit optisch sichtbar ist, WIE weit man über dem Ziel
-- liegt, statt einfach nur "voll" zu sein.
local BAR_HEADROOM = 1.3

-- Die Markierung folgt der echten Innenbreite, auch beim Skalieren des Fensters.
local function PlaceTargetTick(bar, width)
    local row = bar:GetParent()
    local tick = row.tick
    local x = width / BAR_HEADROOM
    row.range:SetWidth(math.max(1, 2 * x * TOLERANCE))
    tick:ClearAllPoints()
    tick:SetPoint("TOP", bar, "TOPLEFT", x, 3)
    tick:SetPoint("BOTTOM", bar, "BOTTOMLEFT", x, -3)
end
for _, row in ipairs(rows) do
    row.bar:SetScript("OnSizeChanged", PlaceTargetTick)
    PlaceTargetTick(row.bar, row.bar:GetWidth())
end

local function RenderRows(snapshot, yOffset)
    local visibleCount = 0
    local height = HEADING_HEIGHT
    headings:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -yOffset)
    headings:SetPoint("TOPRIGHT", body, "TOPRIGHT", 0, -yOffset)
    for _, statKey in ipairs(STAT_ORDER) do
        local target = snapshot.targets and snapshot.targets[statKey]
        target = tonumber(target)
        -- Ein Ziel von 0 ist absichtlich: Es bedeutet nicht, dass der Stat
        -- fehlt. Die Zeile bleibt sichtbar, damit klar ist, dass fuer diesen
        -- Wert aktuell kein Rating angestrebt wird.
        if target ~= nil and target >= 0 then
            visibleCount = visibleCount + 1
            local row = rows[visibleCount]
            local current = GetLivePlayerStatRating(statKey)

            -- Falls Blizzard für einen Ratingtyp temporär noch keinen Wert
            -- liefert, nicht fälschlich "0" anzeigen.
            local state = current and ClassifyDelta(current, target)
            local color = DELTA_COLORS[state] or { 0.65, 0.65, 0.65 }
            row.label:SetText(STAT_LABELS[statKey])
            -- Bei Ziel 0 gibt es keine sinnvolle Prozentskala. Nur die beiden
            -- Werte zeigen, statt bei jedem positiven Ist-Wert denselben Balken.
            local lineHeight = target == 0 and LABEL_HEIGHT or ROW_HEIGHT
            row.barBg:SetShown(target > 0)
            row.bar:SetShown(target > 0)
            if target == 0 then
                row.valueText:SetText(tostring(current or "–"))
                row.delta:SetText(L("Ziel 0"))
            else
                -- Die Abweichung bleibt auch ohne Farberkennung eindeutig.
                row.valueText:SetText(string.format("%s / %d", current or "–", target))
                row.delta:SetText(not current and "–" or state == "at" and L("Im Ziel (±5 %)")
                    or string.format("%+d", current - target))
                local barMax = math.max(target * BAR_HEADROOM, 1)
                row.bar:SetMinMaxValues(0, barMax)
                row.bar:SetValue(math.min(current or 0, barMax))
                row.bar:SetStatusBarColor(color[1], color[2], color[3])
            end
            row.delta:SetTextColor(color[1], color[2], color[3])
            if visibleCount > 1 then height = height + ROW_GAP end
            row:SetHeight(lineHeight)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", body, "TOPLEFT", INSET, -(yOffset + height))
            row:SetPoint("RIGHT", body, "RIGHT", -INSET, 0)
            row:Show()
            height = height + lineHeight
        end
    end
    for i = visibleCount + 1, MAX_ROWS do
        rows[i]:Hide()
    end
    headings:SetShown(visibleCount > 0)
    return visibleCount > 0 and height + 4 or 0
end

-- Blendet alle Wertezeilen aus und zeigt stattdessen einen Hinweistext --
-- IMMER an derselben Stelle (direkt unter der Kontext-Dropdown, falls die
-- gerade sichtbar ist), egal welcher Zustand vorher aktiv war.
local function ShowFallback(text, yOffset)
    yOffset = yOffset or 0
    headings:Hide()
    for i = 1, MAX_ROWS do rows[i]:Hide() end
    fallbackText:ClearAllPoints()
    fallbackText:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -yOffset)
    fallbackText:SetPoint("RIGHT", body, "RIGHT", 0, 0)
    fallbackText:SetText(text)
    fallbackText:Show()
    body:SetHeight(yOffset + (fallbackText:GetStringHeight() or 14) + 6)
end

local function Refresh()
    fallbackText:Hide()
    contextDropdown:Hide()
    dataWarning:Hide()

    if not G.IsOwnClassSelected() then
        ShowFallback(L("Werteziele zeigen nur deine eigenen Live-Werte — nicht verfügbar für eine andere Klasse."))
        G.LayoutGuideTab()
        return
    end

    local classToken = G.GetSelectedClass()
    local specKey = G.GetSelectedSpec()
    local specData = GrimoireStatTargets and GrimoireStatTargets[classToken] and GrimoireStatTargets[classToken][specKey]
    if not specData then
        ShowFallback(L("Keine Werteziele für diese Spec verfügbar."))
        G.LayoutGuideTab()
        return
    end

    local availableContexts = {}
    for _, ctx in ipairs({ "Mythic+", "Raid" }) do
        if specData[ctx] then table.insert(availableContexts, ctx) end
    end
    if #availableContexts == 0 then
        ShowFallback(L("Keine Werteziele für diese Spec verfügbar."))
        G.LayoutGuideTab()
        return
    end

    local found = false
    for _, ctx in ipairs(availableContexts) do
        if ctx == currentContext then found = true break end
    end
    if not found then currentContext = availableContexts[1] end

    local snapshot = specData[currentContext]
    local hasLimitedData = UpdateDataWarning(snapshot)
    local yOffset = 0
    if #availableContexts > 1 then
        contextDropdown:SetPoint("TOPRIGHT", body, "TOPRIGHT", hasLimitedData and -24 or 0, 0)
        G.SetDropdownText(contextDropdown, CONTEXT_LABELS[currentContext])
        contextDropdown:SetupMenu(function(_, rootDescription)
            for _, ctx in ipairs(availableContexts) do
                rootDescription:CreateRadio(CONTEXT_LABELS[ctx],
                    function() return currentContext == ctx end,
                    function() currentContext = ctx; Refresh() end)
            end
        end)
        contextDropdown:Show()
        yOffset = CONTEXT_DD_HEIGHT + 6
    elseif hasLimitedData then
        -- Ohne Kontext-Auswahl bekommt das Symbol eine eigene Zeile, damit
        -- es nie den rechten Live-Wert der ersten Balkenzeile überdeckt.
        yOffset = CONTEXT_DD_HEIGHT
    end

    if InCombatLockdown() then
        ShowFallback(L("Werteziele können im Kampf nicht aktualisiert werden."), yOffset)
        G.LayoutGuideTab()
        return
    end

    -- Nicht jeder geschützte Wert fällt unter InCombatLockdown(), etwa in
    -- eingeschränkten M+-Situationen. Vor dem Rendern vollständig abfangen,
    -- damit weder Rundung noch Balkenberechnung mit secret numbers arbeiten.
    if HasRestrictedLivePlayerStats() then
        ShowFallback(L("Werteziele können in diesem Kampfkontext nicht sicher gelesen werden."), yOffset)
        G.LayoutGuideTab()
        return
    end

    local rowsHeight = RenderRows(snapshot, yOffset)
    body:SetHeight(yOffset + rowsHeight)
    G.LayoutGuideTab()
end

G.SetGuideSectionBody("statTargets", body)

G.RegisterGuideRefresh(Refresh)
G.RegisterOnSelectionChanged(Refresh)

local combatWatcher = CreateFrame("Frame")
combatWatcher:RegisterEvent("PLAYER_REGEN_ENABLED")
combatWatcher:RegisterEvent("COMBAT_RATING_UPDATE")
combatWatcher:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
combatWatcher:RegisterEvent("UNIT_STATS")
combatWatcher:RegisterEvent("PLAYER_ENTERING_WORLD")

local refreshPending = false

local function QueueLiveRefresh()
    if refreshPending then return end
    refreshPending = true

    C_Timer.After(0.05, function()
        refreshPending = false

        if G.panel:IsShown() and G.GetActiveTab() == "guide" then
            Refresh()
        end
    end)
end

combatWatcher:SetScript("OnEvent", function(_, event, unit)
    if event == "UNIT_STATS" and unit and unit ~= "player" then
        return
    end

    QueueLiveRefresh()
end)
