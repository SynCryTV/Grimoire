local ADDON_NAME, G = ...

local TAB_KEY = "settings"
local frame = CreateFrame("Frame", "GrimoireSettingsTab", G.content)
frame:SetPoint("TOPLEFT", G.content, "TOPLEFT", 0, 0)
frame:SetPoint("RIGHT", G.content, "RIGHT", 0, 0)

local function Text(parent, font, tint, text)
    local label = G.Label(parent, font)
    label:SetJustifyH("LEFT")
    if text then label:SetText(G.L(text)) end
    G.Tint(label, tint)
    return label
end

local function Highlight(button)
    local shine = button:CreateTexture(nil, "BORDER", nil, 1)
    shine:SetPoint("TOPLEFT", 2, -2)
    shine:SetPoint("BOTTOMRIGHT", -2, 2)
    shine:SetColorTexture(1, 1, 1)
    G.Tint(shine, "accent")
    G.SoftHighlight(button, shine, 0, .13)
end

local function BookButton(parent, caption, width, height)
    local button = CreateFrame("Button", nil, parent, "BackdropTemplate")
    button:SetSize(width, height)
    G.Skin(button, "header")
    Highlight(button)
    local label = Text(button, "GameFontHighlight", "accent", caption)
    label:SetPoint("CENTER")
    return button
end

local appearance = CreateFrame("Frame", nil, frame, "BackdropTemplate")
appearance:SetPoint("TOPLEFT")
appearance:SetPoint("RIGHT")
appearance:SetHeight(195)
G.Skin(appearance, "card")

local design = Text(appearance, "GameFontNormal", "accent", "Design")
design:SetPoint("TOPLEFT", 12, -11)
local auto = CreateFrame("CheckButton", "GrimoireAutomaticTheme", appearance, "UICheckButtonTemplate")
auto:SetSize(22, 22)
auto:SetPoint("TOPLEFT", 104, -6)
local autoLabel = Text(appearance, "GameFontHighlightSmall", "text")
autoLabel:SetPoint("LEFT", auto, "RIGHT", 3, 0)
autoLabel:SetPoint("RIGHT", appearance, "RIGHT", -8, 0)
auto:SetHitRectInsets(0, -216, 0, 0)

local modes = {
    { key = "horde", label = "Horde" },
    { key = "alliance", label = "Allianz" },
    { key = "neutral", label = "Neutral" },
}

local function RefreshDesign()
    local automatic = G.GetThemeMode() == "auto"
    local active = G.GetActiveTheme()
    local caption = G.L("Automatisch (Fraktion)")
    auto:SetChecked(automatic)
    for _, mode in ipairs(modes) do
        local selected = mode.key == active
        mode.mark:SetShown(selected)
        if selected then
            mode.rim:SetColorTexture(.78, .60, .34)
            mode.title:SetTextColor(.94, .84, .65)
            if automatic then caption = caption .. " · " .. G.L(mode.label) end
        else
            mode.rim:SetColorTexture(.38, .32, .25)
            mode.title:SetTextColor(.94, .94, .94)
        end
    end
    autoLabel:SetText(caption)
end

auto:SetScript("OnClick", function(self)
    -- Ausschalten übernimmt die aktuell sichtbare Variante.
    G.SetThemeMode(self:GetChecked() and "auto" or G.GetActiveTheme())
    RefreshDesign()
end)

for index, mode in ipairs(modes) do
    local tile = CreateFrame("Button", nil, appearance)
    tile:SetSize(120, 56)
    tile:SetPoint("TOP", appearance, "TOP", (index - 2) * 128, -34)
    local rim = tile:CreateTexture(nil, "BACKGROUND")
    rim:SetAllPoints()
    local art = tile:CreateTexture(nil, "BACKGROUND", nil, 1)
    art:SetPoint("TOPLEFT", 2, -2)
    art:SetPoint("BOTTOMRIGHT", -2, 2)
    G.SetBannerArt(art, mode.key)
    art:SetVertexColor(.84, .82, .80)
    local shade = tile:CreateTexture(nil, "BORDER")
    shade:SetTexture("Interface\\Buttons\\WHITE8x8")
    shade:SetPoint("BOTTOMLEFT", art, "BOTTOMLEFT")
    shade:SetPoint("BOTTOMRIGHT", art, "BOTTOMRIGHT")
    shade:SetHeight(30)
    shade:SetGradient("VERTICAL", CreateColor(.02,.01,.03,1), CreateColor(.02,.01,.03,0))
    Highlight(tile)
    local crest = tile:CreateTexture(nil, "ARTWORK")
    crest:SetPoint("CENTER", tile, "TOP", 0, -18)
    G.SetCrest(crest, mode.key, 29)
    local title = Text(tile, "GameFontHighlight", "text", mode.label)
    title:SetPoint("BOTTOM", 0, 6)
    title:SetShadowColor(0, 0, 0, 1)
    title:SetShadowOffset(1, -1)
    local mark = G.CreateEquippedMark(tile)
    mark:ClearAllPoints()
    mark:SetPoint("TOPRIGHT", tile, "TOPRIGHT", -4, -4)
    mode.rim, mode.title, mode.mark = rim, title, mark
    tile:SetScript("OnClick", function()
        G.SetThemeMode(mode.key)
        -- Auch ein Wechsel von Auto zur gleichen Fraktion ändert das Häkchen.
        RefreshDesign()
    end)
end
G.RegisterOnThemeChanged(RefreshDesign)

local divider = appearance:CreateTexture(nil, "BORDER")
divider:SetPoint("TOPLEFT", 12, -98)
divider:SetPoint("TOPRIGHT", -12, -98)
divider:SetHeight(1)
divider:SetColorTexture(1, 1, 1)
G.Tint(divider, "edge", .55)

local function PercentSlider(name, caption, y, low, high, default, apply, live)
    local label = Text(appearance, "GameFontNormal", "accent", caption)
    label:SetPoint("TOPLEFT", 12, -y)
    local value = Text(appearance, "GameFontHighlight", "text")
    value:SetPoint("TOPRIGHT", -132, -y)
    local reset = BookButton(appearance, "Zurücksetzen", 108, 24)
    reset:SetPoint("TOPRIGHT", -12, -y - 6)

    local slider = CreateFrame("Slider", name, appearance)
    slider:SetPoint("TOPLEFT", 12, -y - 16)
    slider:SetSize(256, 20)
    slider:SetOrientation("HORIZONTAL")
    slider:SetMinMaxValues(low, high)
    slider:SetValueStep(5)
    slider:SetObeyStepOnDrag(true)
    slider:EnableMouse(true)
    local track = slider:CreateTexture(nil, "BACKGROUND")
    track:SetColorTexture(.025, .02, .015)
    track:SetHeight(3)
    track:SetPoint("LEFT", 10, 0)
    track:SetPoint("RIGHT", -10, 0)
    local progress = slider:CreateTexture(nil, "BACKGROUND", nil, 1)
    progress:SetPoint("LEFT", track, "LEFT")
    progress:SetHeight(3)
    progress:SetColorTexture(1, 1, 1)
    G.Tint(progress, "accent")
    local unit = 236 / (high - low)
    for percent = low, high, 5 do
        local tick = slider:CreateTexture(nil, "BORDER")
        tick:SetPoint("CENTER", track, "LEFT", unit * (percent - low), 0)
        tick:SetSize(percent == default and 2 or 1, percent == default and 10 or 5)
        tick:SetColorTexture(1, 1, 1)
        G.Tint(tick, "accent", percent == default and 1 or .6)
    end
    slider:SetThumbTexture("Interface\\AddOns\\Grimoire\\Core\\UI\\Binding")
    local thumb = slider:GetThumbTexture()
    thumb:SetTexCoord(.006, .079, .006, .079)
    thumb:SetSize(20, 20)
    G.SoftHighlight(slider, thumb, .86, 1)

    local function Preview(percent)
        value:SetText(("%d %%"):format(percent))
        progress:SetShown(percent > low)
        progress:SetWidth(math.max(1, unit * (percent - low)))
        reset:SetEnabled(percent ~= default)
        reset:SetAlpha(percent == default and .55 or 1)
    end

    local syncing = false
    local function Sync(percent)
        syncing = true
        slider:SetValue(percent)
        Preview(percent)
        syncing = false
    end

    -- Die Deckkraft darf beim Ziehen mitlaufen. Die Größe erst beim Loslassen
    -- ändern, damit der Regler beim Ziehen unter dem Mauszeiger bleibt.
    slider:SetScript("OnValueChanged", function(_, percent)
        if syncing then return end
        percent = math.floor(percent / 5 + .5) * 5
        Preview(percent)
        if live then apply(percent) end
    end)
    if not live then
        slider:SetScript("OnMouseUp", function(self, button)
            if button == "LeftButton" then apply(self:GetValue()) end
        end)
    end
    reset:SetScript("OnClick", function()
        Sync(default)
        apply(default)
    end)
    return Sync
end

local SyncScale = PercentSlider("GrimoireScaleSlider", "Größe", 107, 75, 140, 100,
    function(percent) G.SetUIScale(percent / 100) end)
local SyncTransparency = PercentSlider("GrimoireTransparencySlider",
    G.GetLanguage() == "deDE" and "Transparenz" or "Transparency", 151, 0, 75, 0, G.SetUITransparency, true)

local options = {
    {
        name = "GrimoireBagCountsSetting", key = "showBagCounts",
        icon = "Interface\\Icons\\INV_Misc_Bag_10",
        title = "Taschenbestand anzeigen",
        help = "Zeigt die Menge je Gegenstandsrang im Buch und im Auktionshaus.",
        apply = G.UI.RefreshBagCounts,
    },
    {
        name = "GrimoireDungeonTeleportSetting", key = "dungeonTeleportsEnabled",
        icon = "Interface\\Icons\\Spell_Arcane_PortalDalaran",
        title = "Dungeon-Teleports",
        help = "Nutze erlernte Teleports in der Mythisch+-Übersicht und im Gruppensucher-Hinweis.",
        apply = function()
            G.RefreshDungeonTeleportButtons()
            G.RefreshGroupFinderTeleport()
        end,
    },
    {
        name = "GrimoireGroupFinderReminderSetting", key = "groupFinderReminderEnabled",
        icon = "Interface\\Icons\\INV_Misc_GroupLooking",
        title = "Gruppensucher-Hinweis",
        help = "Zeigt beim Gruppenbeitritt die Aktivität und den Schwierigkeitsgrad an.",
        apply = function(enabled)
            if not enabled then G.HideGroupFinderReminder() end
        end,
    },
    {
        name = "GrimoireHighlightButtonsSetting", key = "highlightToggleButtons",
        icon = "Interface\\AddOns\\Grimoire\\icon",
        title = "Grimoire-Icons hervorheben",
        help = "Lässt die Symbole im Charakterfenster und im Auktionshaus aufleuchten.",
        apply = G.RefreshToggleButtonHighlights,
    },
    {
        name = "GrimoireMinimapButtonSetting", key = "showMinimapButton",
        icon = "Interface\\Icons\\INV_Misc_Map_01",
        title = "Minimap-Button anzeigen",
        help = "Ziehe das Symbol mit der linken Maustaste an die gewünschte Position.",
        apply = G.RefreshMinimapButton,
    },
}

local GAP = 6
local previous = appearance
for _, option in ipairs(options) do
    local card = CreateFrame("Button", nil, frame, "BackdropTemplate")
    card:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, -GAP)
    card:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
    G.Skin(card, "card")
    Highlight(card)
    local rim = card:CreateTexture(nil, "ARTWORK")
    rim:SetPoint("LEFT", 10, 0)
    rim:SetSize(26, 26)
    rim:SetColorTexture(1, 1, 1)
    G.Tint(rim, "accent", .7)
    local icon = card:CreateTexture(nil, "ARTWORK", nil, 1)
    icon:SetPoint("CENTER", rim, "CENTER")
    icon:SetSize(24, 24)
    icon:SetTexture(option.icon)
    icon:SetTexCoord(.07, .93, .07, .93)

    local check = CreateFrame("CheckButton", option.name, card, "UICheckButtonTemplate")
    check:SetSize(24, 24)
    check:SetPoint("RIGHT", -8, 0)
    local title = Text(card, "GameFontHighlight", "accent", option.title)
    title:SetPoint("TOPLEFT", 46, -8)
    title:SetWordWrap(true)
    local help = Text(card, "GameFontHighlightSmall", "muted", option.help)
    help:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    help:SetWordWrap(true)

    local function Apply()
        if not G.db then return end
        local enabled = check:GetChecked() == true
        icon:SetDesaturated(not enabled)
        G.db[option.key] = enabled
        option.apply(enabled)
    end
    check:SetScript("OnClick", Apply)
    card:SetScript("OnClick", function()
        check:SetChecked(not check:GetChecked())
        Apply()
    end)
    option.iconTexture = icon
    option.card, option.check, option.label, option.description = card, check, title, help
    previous = card
end

local sourceInfoButton = BookButton(frame, "Info & Quellen", 180, 26)
sourceInfoButton:SetPoint("TOP", previous, "BOTTOM", 0, -10)

local sourcePopup = CreateFrame("Frame", "GrimoireSourceInfoPopup", UIParent, "BackdropTemplate")
sourcePopup:SetWidth(470)
sourcePopup:SetPoint("CENTER")
sourcePopup:SetFrameStrata("DIALOG")
sourcePopup:SetFrameLevel(100)
sourcePopup:SetClampedToScreen(true)
sourcePopup:EnableMouse(true)
sourcePopup:Hide()
G.Skin(sourcePopup, "dialog")
G.ScaleWithUI(sourcePopup)
table.insert(UISpecialFrames, "GrimoireSourceInfoPopup")

G.CreateBanner(sourcePopup, "Info & Quellen")
local popupHint = Text(sourcePopup, "GameFontHighlightSmall", "muted",
    "Quelle anklicken → Strg+C → im Browser mit Strg+V einfügen")
popupHint:SetPoint("TOPLEFT", 16, -86)
popupHint:SetWidth(438)
popupHint:SetWordWrap(true)
G.BookClose(sourcePopup)

local urlBox = CreateFrame("EditBox", nil, sourcePopup, "InputBoxTemplate")
urlBox:SetPoint("BOTTOMLEFT", 20, 14)
urlBox:SetPoint("BOTTOMRIGHT", -16, 14)
urlBox:SetHeight(25)
urlBox:SetAutoFocus(false)
urlBox:SetFontObject("GameFontHighlight")
G.Font(urlBox, 12)
urlBox:SetJustifyH("LEFT")
urlBox:SetScript("OnEscapePressed", function() sourcePopup:Hide() end)
sourcePopup:SetScript("OnHide", function() urlBox:ClearFocus() end)
frame:SetScript("OnHide", function() sourcePopup:Hide() end)

local SOURCES = {
    { name = "Wowhead", url = "https://www.wowhead.com/", note = "BiS, Folio, Schmuckstücke, VZ, Sockel und Verbrauchsgüter" },
    { name = "Icy Veins", url = "https://www.icy-veins.com/wow/", note = "PvE-Guides und BiS-Listen" },
    { name = "Murlok", url = "https://murlok.io/", note = "Mythic+-BiS und M+-Werteziele" },
    { name = "KeystoneLoot", url = "https://keystoneloot.io/", note = "BiS, Sockel, Wertepriorität und Heldentalente" },
    { name = "parses.gg", url = "https://parses.gg/", note = "Mythische Raid-Werteziele" },
    { name = "Warcraft Logs", url = "https://www.warcraftlogs.com/", note = "Heroische Raid-Werteziele bei fehlenden Mythic-Daten" },
    { name = "Blizzard", url = "https://develop.battle.net/", note = "Item-Tooltips und Spielinformationen" },
}

for _, source in ipairs(SOURCES) do
    local button = BookButton(sourcePopup, source.name, 112, 22)
    button:SetScript("OnClick", function()
        urlBox:SetText(source.url)
        urlBox:SetFocus()
        urlBox:HighlightText()
    end)
    local description = Text(sourcePopup, "GameFontHighlightSmall", "muted", source.note)
    description:SetPoint("LEFT", button, "RIGHT", 10, 0)
    description:SetWidth(316)
    description:SetWordWrap(true)
    source.button, source.description = button, description
end

sourceInfoButton:SetScript("OnClick", function()
    local y = 86 + popupHint:GetStringHeight() + 12
    for _, source in ipairs(SOURCES) do
        local height = math.max(22, math.ceil(source.description:GetStringHeight()))
        source.button:SetPoint("LEFT", sourcePopup, "TOPLEFT", 16, -y - height / 2)
        y = y + height + 6
    end
    sourcePopup:SetHeight(y + 8 + 25 + 14)
    urlBox:SetText(SOURCES[1].url)
    G.SoftShow(sourcePopup, .18)
end)

local lastWidth
local function Layout()
    local width = frame:GetWidth()
    if width <= 0 then return end
    lastWidth = width
    local height = appearance:GetHeight()
    for _, option in ipairs(options) do
        local label, description = option.label, option.description
        local textWidth = math.max(1, width - 84)
        label:SetWidth(textWidth)
        description:SetWidth(textWidth)
        local rowHeight = 8 + math.ceil(label:GetStringHeight()) + 4
            + math.ceil(description:GetStringHeight()) + 8
        option.card:SetHeight(rowHeight)
        height = height + GAP + rowHeight
    end
    height = height + 10 + sourceInfoButton:GetHeight() + 2
    frame:SetHeight(height)
    if G.GetActiveTab() == TAB_KEY then G.SetPanelContentHeight(height) end
end

local function Refresh()
    RefreshDesign()
    SyncScale(math.floor(G.GetUIScale() * 100 + .5))
    SyncTransparency(G.GetUITransparency())
    for _, option in ipairs(options) do
        option.check:SetChecked(G.db[option.key] ~= false)
        option.iconTexture:SetDesaturated(not option.check:GetChecked())
    end
    Layout()
end

G.RegisterTabContent(TAB_KEY, frame)
frame:SetScript("OnSizeChanged", function(self, width)
    if width ~= lastWidth and self:IsShown() then Layout() end
end)
frame:SetScript("OnShow", function()
    if G.db then Refresh() end
end)
G.RegisterOnDatabaseReady(function()
    for _, option in ipairs(options) do
        if G.db[option.key] == nil then G.db[option.key] = true end
    end
    Refresh()
end)
