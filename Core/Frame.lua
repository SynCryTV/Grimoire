local ADDON_NAME, G = ...

local panel = CreateFrame("Frame", "GrimoirePanel", CharacterFrame, "BackdropTemplate")
panel:SetSize(G.PANEL_WIDTH_DEFAULT, 500)
panel:SetClampedToScreen(true)
panel:SetClampRectInsets(-4, 4, 8, -8)
panel:EnableMouse(true)
panel:Hide()
G.panel = panel
G.Skin(panel, "panel")
G.ScaleWithUI(panel)
local chapter = G.CreateBanner(panel, "Ratgeber")
G.BookClose(panel, function() G.ClosePanel() end)

-- The selector and tabs stay fixed. Only the current page can scroll.
local scroll = CreateFrame("ScrollFrame", "GrimoirePageScroll", panel)
local content = CreateFrame("Frame", nil, scroll)
content:SetSize(G.PAGE_WIDTH, 1)
scroll:SetScrollChild(content)
G.content = content
G.ResetPageScroll = G.SmoothScroll(scroll, content)

local top, bottom = G.PAGE_TOP, G.PAGE_BOTTOM
local pageHeight, viewportCallbacks = 1, {}
function G.RegisterOnViewportChanged(callback)
    viewportCallbacks[#viewportCallbacks + 1] = callback
end

function G.MaxContentHeight()
    local scale = panel:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local available = (UIParent:GetHeight() - 24) / scale
    return math.max(100, math.floor(available - top - bottom))
end

local function PositionPanel()
    panel:ClearAllPoints()
    local uiScale = UIParent:GetEffectiveScale()
    local ratio = panel:GetEffectiveScale() / uiScale
    local relative = CharacterFrame:GetEffectiveScale() / uiScale
    local right = CharacterFrame:GetRight()
    local left = CharacterFrame:GetLeft()
    local required = (panel:GetWidth() + 6) * ratio + 12
    if not right or (right >= 0 and UIParent:GetWidth() - right * relative >= required) then
        panel:SetPoint("TOPLEFT", CharacterFrame, "TOPRIGHT", 6, 0)
    elseif left and left * relative >= required and left * relative <= UIParent:GetWidth() then
        panel:SetPoint("TOPRIGHT", CharacterFrame, "TOPLEFT", -6, 0)
    else
        -- Narrow windows may have no space alongside the character pane.
        -- Keep the navigation and the close button inside the viewport.
        panel:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -12 / ratio, -12 / ratio)
    end
end
G.PositionPanel = PositionPanel

function G.SetPageHeader(label, settings)
    chapter:SetText(G.L(label))
    G.Reveal(chapter, .38, .20)
    G.selectorBar:SetShown(not settings)
    top = settings and 132 or G.PAGE_TOP
    scroll:ClearAllPoints()
    scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", G.PAGE_LEFT, -top)
    scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -G.PAGE_RIGHT, bottom)
    G.ResetPageScroll()
end

local function Resize(animated)
    local limit = G.MaxContentHeight()
    local height = top + bottom + math.min(limit, math.max(174, pageHeight))
    if animated and panel:IsShown() then
        G.SoftHeight(panel, height, .19)
    else
        G.StopHeight(panel)
        panel:SetHeight(height)
    end
end

function G.SetPanelContentHeight(height, folding)
    pageHeight = math.max(1, math.ceil(height or 1))
    content:SetHeight(pageHeight)
    Resize(not folding)
end

function G.RefreshViewport()
    for _, callback in ipairs(viewportCallbacks) do callback() end
    Resize(false)
end

-- Panel öffnet sich NICHT automatisch mit dem Charakterfenster -- dafür gibt
-- es einen kleinen Umschalt-Knopf direkt am Charakterfenster (wirkt weniger
-- überladen als ein sofortiges Auto-Öffnen). Schließt sich aber weiterhin
-- automatisch mit, wenn das Charakterfenster zugeht.
CharacterFrame:HookScript("OnHide", function()
    G.StopFade(panel)
    panel:Hide()
    panel:SetAlpha(G.GetWindowAlpha(panel))
end)

local toggleButton = CreateFrame("Button", "GrimoireToggleButton", CharacterFrame)
toggleButton:SetSize(24, 24)
-- Außerhalb des Charakterfensters platzieren: Das Standard-UI verdeckt den
-- oberen rechten Innenbereich mit Portrait- und Schließen-Elementen.
toggleButton:SetPoint("TOPRIGHT", CharacterFrame, "TOPRIGHT", -32, -6)
toggleButton:SetFrameStrata("HIGH")
toggleButton:SetFrameLevel(CharacterFrame:GetFrameLevel() + 100)
toggleButton:SetToplevel(true)
toggleButton:SetNormalTexture("Interface\\AddOns\\Grimoire\\icon")
toggleButton:SetPushedTexture("Interface\\AddOns\\Grimoire\\icon")
toggleButton:SetHighlightTexture("Interface\\AddOns\\Grimoire\\icon", "ADD")
toggleButton:EnableMouse(false)

local toggleGlow = toggleButton:CreateTexture(nil, "OVERLAY", nil, 7)
toggleGlow:SetSize(44, 44)
toggleGlow:SetPoint("CENTER")
toggleGlow:SetAtlas("bags-glow-flash")
G.Tint(toggleGlow, "edge")
toggleGlow:SetBlendMode("ADD")

local toggleSparkle = toggleButton:CreateTexture(nil, "OVERLAY", nil, 6)
toggleSparkle:SetSize(34, 34)
toggleSparkle:SetPoint("CENTER")
toggleSparkle:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
G.Tint(toggleSparkle, "accent", .9)
toggleSparkle:SetBlendMode("ADD")

local toggleGlowPulse = toggleGlow:CreateAnimationGroup()
toggleGlowPulse:SetLooping("REPEAT")
local toggleGlowFadeIn = toggleGlowPulse:CreateAnimation("Alpha")
toggleGlowFadeIn:SetOrder(1)
toggleGlowFadeIn:SetFromAlpha(0.18)
toggleGlowFadeIn:SetToAlpha(0.85)
toggleGlowFadeIn:SetDuration(1.1)
toggleGlowFadeIn:SetSmoothing("IN_OUT")
local toggleGlowFadeOut = toggleGlowPulse:CreateAnimation("Alpha")
toggleGlowFadeOut:SetOrder(2)
toggleGlowFadeOut:SetFromAlpha(0.85)
toggleGlowFadeOut:SetToAlpha(0.18)
toggleGlowFadeOut:SetDuration(1.3)
toggleGlowFadeOut:SetSmoothing("IN_OUT")
toggleGlowPulse:Play()

local toggleSparklePulse = toggleSparkle:CreateAnimationGroup()
toggleSparklePulse:SetLooping("REPEAT")
local toggleSparkleFadeIn = toggleSparklePulse:CreateAnimation("Alpha")
toggleSparkleFadeIn:SetOrder(1)
toggleSparkleFadeIn:SetFromAlpha(0.12)
toggleSparkleFadeIn:SetToAlpha(0.9)
toggleSparkleFadeIn:SetDuration(0.42)
toggleSparkleFadeIn:SetSmoothing("OUT")
local toggleSparkleFadeOut = toggleSparklePulse:CreateAnimation("Alpha")
toggleSparkleFadeOut:SetOrder(2)
toggleSparkleFadeOut:SetFromAlpha(0.9)
toggleSparkleFadeOut:SetToAlpha(0.12)
toggleSparkleFadeOut:SetDuration(1.65)
toggleSparkleFadeOut:SetSmoothing("IN")
toggleSparklePulse:Play()

local function IsToggleHighlightEnabled()
    return not G.db or G.db.highlightToggleButtons ~= false
end

function G.RefreshToggleButtonHighlights()
    if toggleGlow then
        toggleGlow:SetShown(IsToggleHighlightEnabled())
    end
    if toggleSparkle then
        toggleSparkle:SetShown(IsToggleHighlightEnabled())
    end
    if G.RefreshAuctionHouseToggleHighlight then
        G.RefreshAuctionHouseToggleHighlight()
    end
end

local function ShowToggleTooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText(G.L("Grimoire"))
    GameTooltip:AddLine(G.L("Klicken zum Öffnen/Schließen"), 0.8, 0.8, 0.8)
    GameTooltip:Show()
end

-- Der Blizzard-Header kann die Mausinteraktion eines kleinen Kind-Buttons
-- teilweise abfangen. Eine transparente Klickfläche über dem Icon liefert
-- eine durchgehend zuverlässige 44x44-Fläche, ohne das Symbol zu strecken.
local toggleHitArea = CreateFrame("Button", "GrimoireToggleHitArea", UIParent)
toggleHitArea:SetSize(44, 44)
toggleHitArea:SetPoint("CENTER", toggleButton, "CENTER")
toggleHitArea:SetFrameStrata("TOOLTIP")
toggleHitArea:SetFrameLevel(100)
toggleHitArea:SetToplevel(true)
toggleHitArea:RegisterForClicks("LeftButtonUp")
toggleHitArea:SetScript("OnClick", function() G.TogglePanel() end)
toggleHitArea:SetScript("OnEnter", ShowToggleTooltip)
toggleHitArea:SetScript("OnLeave", GameTooltip_Hide)
toggleHitArea:Hide()

CharacterFrame:HookScript("OnShow", function()
    toggleHitArea:Show()
end)
CharacterFrame:HookScript("OnHide", function()
    toggleHitArea:Hide()
end)
if CharacterFrame:IsShown() then
    toggleHitArea:Show()
end
G.toggleButton = toggleButton

function G.OpenPanel()
    if not CharacterFrame:IsShown() then
        ToggleCharacter("PaperDollFrame")
    end

    -- Mehrere gleichzeitig laufende WoW-Clients teilen sich beim Beenden
    -- dieselben accountweiten SavedVariables. Die Auswahl darf deshalb beim
    -- Öffnen nie von einer zuvor betrachteten Klasse stammen: immer die
    -- tatsächliche Klasse/Spec dieses Clients verwenden. Der ausgelöste
    -- Selection-Refresh setzt auch die aktive Hero-Spezialisierung neu.
    if G.ResetSelectionToOwnSpec then
        G.ResetSelectionToOwnSpec()
    end

    G.RefreshTheme()
    G.ResetPageScroll()

    if G.SoftShow then
        G.SoftShow(panel, 0.20)
    else
        panel:Show()
    end
end

panel:HookScript("OnShow", function()
    PositionPanel()
    G.RefreshViewport()
end)

function G.ClosePanel()
    if G.SoftHide then
        G.SoftHide(panel, 0.16)
    else
        panel:Hide()
    end
end

function G.TogglePanel()
    if panel:IsShown() and not G.IsFadingOut(panel) then
        G.ClosePanel()
    else
        G.OpenPanel()
    end
end

-- Meldet sich bei Init.lua an, sobald die SavedVariables geladen sind.
G.RegisterOnDatabaseReady(function()
    G.RefreshToggleButtonHighlights()
end)
