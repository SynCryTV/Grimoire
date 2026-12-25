local ADDON_NAME, G = ...
local L = G.L

local guideFrame = CreateFrame("Frame", "GrimoireGuideTab", G.content)
guideFrame:SetPoint("TOPLEFT", 0, 0)
guideFrame:SetPoint("RIGHT", 0, 0)
-- Die Scrollhöhe ergibt sich aus der Summe der geöffneten Abschnitte.

local SECTION_GAP = 8

local function MakePlaceholderBody(parent, text)
    local body = CreateFrame("Frame", nil, parent)
    body:SetHeight(40)
    local fs = G.Label(body, "GameFontHighlightSmall")
    fs:SetPoint("TOPLEFT", 4, -4)
    fs:SetPoint("RIGHT", -4, 0)
    fs:SetJustifyH("LEFT")
    G.Tint(fs, "muted")
    fs:SetText(text)
    return body
end

-- key -> { section, content, body }. Von aussen (Content/StatTargets.lua
-- etc.) ueber G.SetGuideSectionBody() befuellbar.
G.GuideSections = {}

local function LayoutGuideTab(folding)
    local totalHeight = 0
    for _, key in ipairs(G.GuideSectionOrder) do
        local entry = G.GuideSections[key]
        -- Fehlende Daten können einen ganzen Abschnitt ausblenden.
        -- Eingeklappte Abschnitte behalten dagegen ihre Kopfzeile.
        if entry.section:IsShown() then
            entry.section:ClearAllPoints()
            entry.section:SetPoint("TOPLEFT", guideFrame, "TOPLEFT", 0, -totalHeight)
            entry.section:SetPoint("RIGHT", guideFrame, "RIGHT", 0, 0)

            local sectionHeight = entry.section.LayoutHeight(entry.body and entry.body:GetHeight() or 0)
            entry.section:SetHeight(sectionHeight)
            totalHeight = totalHeight + sectionHeight + SECTION_GAP
        end
    end
    if totalHeight > 0 then
        totalHeight = totalHeight - SECTION_GAP -- kein Gap nach der letzten Section
    end

    guideFrame:SetHeight(totalHeight)
    -- Nur anfassen, wenn dieser Tab gerade aktiv ist -- sonst würde ein
    -- Hintergrund-Refresh (z.B. StatTargets.lua bei COMBAT_RATING_UPDATE,
    -- während z.B. BiS-Gear sichtbar ist) die Panel-Höhe verstellen, obwohl
    -- der Guide-Tab-Inhalt gar nicht zu sehen ist.
    if G.SetPanelContentHeight and (not G.GetActiveTab or G.GetActiveTab() == "guide") then
        G.SetPanelContentHeight(totalHeight, folding)
    end
end
G.LayoutGuideTab = LayoutGuideTab

-- Umbruchhöhen beim Wechsel zum Guide und bei sichtbaren Größenänderungen
-- nachmessen. Ein inaktiver Tab lässt die Höhe des aktiven Tabs unangetastet.
function G.RegisterGuideRefresh(refresh)
    G.RegisterOnDatabaseReady(refresh)
    G.RegisterOnActiveTabChanged(function(tabKey)
        if tabKey == "guide" then refresh() end
    end)
    G.RegisterOnViewportChanged(function()
        if G.panel:IsShown() and G.GetActiveTab() == "guide" then refresh() end
    end)
end

-- Ersetzt den aktuellen Inhalt eines Guide-Abschnitts (z.B. Platzhalter durch
-- echte, mit Daten befuellte Darstellung) und layoutet neu.
function G.SetGuideSectionBody(key, newBody)
    local entry = G.GuideSections[key]
    if not entry then return end
    if entry.body and entry.body ~= newBody then
        entry.body:Hide()
    end
    entry.body = newBody
    newBody:ClearAllPoints()
    newBody:SetPoint("TOPLEFT", 0, 0)
    newBody:SetPoint("RIGHT", 0, 0)
    newBody:Show()
    LayoutGuideTab()
end

local function AddSection(key, title, placeholderText)
    local section, header, content = G.UI.CreateCollapsibleSection({
        parent = guideFrame,
        title = title,
        layout = LayoutGuideTab,
        onToggle = function(closed)
            if G.db then G.db.sectionVisibility[key] = not closed end
        end,
    })
    local body = MakePlaceholderBody(content, placeholderText)
    body:SetPoint("TOPLEFT", 0, 0)
    body:SetPoint("RIGHT", 0, 0)

    G.GuideSections[key] = { section = section, content = content, body = body }
    G.RegisterOnDatabaseReady(function()
        section.SetCollapsed(G.db.sectionVisibility[key] == false)
        LayoutGuideTab()
    end)
end

-- Reihenfolge gemäß Spezifikation: Werteziele, Wertepriorität, Omnium Folio.
G.GuideSectionOrder = { "statTargets", "statPriority", "omniumFolio" }
AddSection("statTargets", L("Werteziele"), L("Werteziele werden geladen, sobald Daten für diese Spec verfügbar sind."))
AddSection("statPriority", L("Wertepriorität"), L("Wertepriorität wird geladen, sobald Daten für diese Spec verfügbar sind."))
AddSection("omniumFolio", L("Omnium Folio"), L("Omnium-Folio-Empfehlungen werden geladen, sobald Daten für diese Spec verfügbar sind."))

LayoutGuideTab()
G.RegisterTabContent("guide", guideFrame)
G.SetActiveTab("guide")
