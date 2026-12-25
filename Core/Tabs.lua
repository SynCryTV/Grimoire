local ADDON_NAME, G = ...

local TAB_DEFS = {
    { key = "guide", label = "Ratgeber", icon = 1 },
    { key = "gear", label = "Beste Ausrüstung", short = "BiS", icon = 2 },
    { key = "sets", label = "Sets", icon = 7 },
    { key = "trinkets", label = "Schmuckstücke", short = "Schmuck", icon = 3 },
    { key = "prep", label = "Vorbereitung", short = "Vorrat", icon = 4 },
    { key = "raids", label = "Raids & Dungeons", short = "Raids", icon = 9 },
    { key = "settings", label = "Einstellungen", short = "Optionen", icon = 5 },
}

-- One index below the illustration, always inside the book's gold binding.
local tabButtons = {}
local contentFrames = {}
local activeTabKey = TAB_DEFS[1].key
local indexBar = CreateFrame("Frame", nil, G.panel)
indexBar:SetPoint("TOPLEFT", 15, -74)
indexBar:SetPoint("TOPRIGHT", -15, -74)
indexBar:SetHeight(47)
local tabWidth = (G.PANEL_WIDTH_DEFAULT - 30) / #TAB_DEFS
local rule = indexBar:CreateTexture(nil, "BACKGROUND")
rule:SetPoint("BOTTOMLEFT")
rule:SetPoint("BOTTOMRIGHT")
rule:SetHeight(1)
rule:SetColorTexture(.67, .49, .24, .56)

local function CreateTabButton(index, def)
    local btn = CreateFrame("Button", "GrimoireTab" .. def.key, indexBar)
    btn:SetSize(tabWidth, 47)
    btn:SetPoint("TOPLEFT", (index - 1) * tabWidth, 0)
    btn.label = def.label

    local stripe = btn:CreateTexture(nil, "BORDER")
    stripe:SetPoint("BOTTOMLEFT", 6, 0)
    stripe:SetPoint("BOTTOMRIGHT", -6, 0)
    stripe:SetHeight(2)
    stripe:SetColorTexture(.76, .56, .31)
    btn.stripe = stripe
    local gem = btn:CreateTexture(nil, "OVERLAY")
    gem:SetTexture("Interface\\AddOns\\GrimoireForever\\Core\\UI\\Binding")
    gem:SetTexCoord(.006,.079,.006,.079)
    gem:SetSize(10,10)
    gem:SetPoint("CENTER", stripe, "CENTER")
    btn.gem = gem

    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOP", 0,-1)
    icon:SetSize(25,25)
    G.SetSigil(icon, def.icon)
    icon:SetBlendMode("ADD")
    icon:SetVertexColor(.76,.71,.64)
    btn.icon = icon
    local caption = G.Label(btn, "GameFontHighlightSmall", 11)
    caption:SetPoint("BOTTOM", 0,7)
    caption:SetText(G.L(def.short or def.label))
    btn.caption = caption

    btn:SetScript("OnClick", function()
        if activeTabKey == def.key then G.ResetPageScroll() else G.SetActiveTab(def.key) end
    end)
    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(G.L(def.label))
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", GameTooltip_Hide)
    local shine = btn:CreateTexture(nil,"BORDER")
    shine:SetAllPoints()
    shine:SetColorTexture(1,.79,.44)
    G.SoftHighlight(btn, shine, 0, .07)
    return btn
end

local function RefreshTabHighlight()
    for key, btn in pairs(tabButtons) do
        local selected = key == activeTabKey
        btn.gem:SetShown(selected)
        btn.stripe:SetShown(selected)
        btn.icon:SetDesaturated(not selected)
        if selected then
            btn.caption:SetTextColor(.92,.78,.54)
        else
            btn.caption:SetTextColor(.76,.75,.73)
        end
        if G.panel:IsVisible() then
            G.SoftAlpha(btn.icon, selected and 1 or .73, .16)
        else
            btn.icon:SetAlpha(selected and 1 or .73)
        end
    end
end

-- Wird von den einzelnen Bereichs-Dateien (Phase 3) aufgerufen, um ihren
-- Inhaltsrahmen für einen Tab zu registrieren.
function G.RegisterTabContent(tabKey, frame)
    contentFrames[tabKey] = frame
    frame:Hide()
end

-- Wird von den einzelnen Bereichs-Dateien aufgerufen, um bei jedem
-- Tab-Wechsel benachrichtigt zu werden (z.B. um die Panel-Höhe für den neu
-- aktivierten Tab neu anzufordern, siehe Content/Guide.lua und
-- Content/BisGear.lua -- deren G.SetPanelContentHeight()-Aufrufe sind
-- gegated auf "bin ich gerade der aktive Tab", laufen also während sie im
-- Hintergrund waren ins Leere und müssen beim Aktivwerden nachgeholt werden).
local activeTabChangedCallbacks = {}
function G.RegisterOnActiveTabChanged(callback)
    table.insert(activeTabChangedCallbacks, callback)
end

function G.SetActiveTab(tabKey)
    if not tabButtons[tabKey] then return end
    local switched = activeTabKey ~= tabKey
    activeTabKey = tabKey
    G.SetPageHeader(tabButtons[tabKey].label, tabKey == "settings")
    for key, frame in pairs(contentFrames) do
        frame:SetShown(key == tabKey)
    end
    RefreshTabHighlight()
    for _, callback in ipairs(activeTabChangedCallbacks) do
        callback(tabKey)
    end
    if switched then G.Reveal(G.content, .36, .19) end
end

function G.GetActiveTab()
    return activeTabKey
end

for index, def in ipairs(TAB_DEFS) do
    tabButtons[def.key] = CreateTabButton(index, def)
end

RefreshTabHighlight()
