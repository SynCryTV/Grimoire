local ADDON_NAME, G = ...

local panel = CreateFrame("Frame", "GrimoireForeverPanel", UIParent, "BackdropTemplate")
panel:SetFrameStrata("DIALOG")
panel:SetMovable(true)
panel:RegisterForDrag("LeftButton")
panel:SetScript("OnDragStart", panel.StartMoving)
panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
table.insert(UISpecialFrames, "GrimoireForeverPanel")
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
local dockSpace = 0
local pageHeight, viewportCallbacks = 1, {}
function G.RegisterOnViewportChanged(callback)
    viewportCallbacks[#viewportCallbacks + 1] = callback
end

function G.MaxContentHeight()
    local scale = panel:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local available = (UIParent:GetHeight() - 24) / scale
    return math.max(100, math.floor(available - top - bottom - dockSpace))
end

local function PositionPanel()
    panel:ClearAllPoints()
    local uiScale = UIParent:GetEffectiveScale()
    local ratio = panel:GetEffectiveScale() / uiScale
    local anchor = AuctionHouseFrame and AuctionHouseFrame:IsShown() and AuctionHouseFrame or CharacterFrame
    if not anchor or not anchor:IsShown() then
        panel:SetPoint("TOP", UIParent, "TOP", 0, -22 / ratio)
        return
    end
    local relative = anchor:GetEffectiveScale() / uiScale
    local right, left = anchor:GetRight(), anchor:GetLeft()
    local required = (panel:GetWidth() + 6) * ratio + 12
    if right and UIParent:GetWidth() - right * relative >= required then
        panel:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 6, 0)
    elseif left and left * relative >= required then
        panel:SetPoint("TOPRIGHT", anchor, "TOPLEFT", -6, 0)
    else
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

-- A source link always ends its page. Keep that row visible when the bar
-- needs some of the viewport, including at the screen edge and while dragging.
function G.ReserveSourceDock(height)
    if height == dockSpace then return end
    dockSpace = height
    if height > 0 then Resize(false) end
    panel:SetClampRectInsets(-4, 4, 8, -8 - dockSpace)
    if height > 0 then
        G.ResetPageScroll()
        scroll:SetVerticalScroll(math.max(0, pageHeight - G.MaxContentHeight()))
    else
        Resize(false)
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

local toggles = {}
function G.RefreshToggleButtonHighlights()
    for _, button in pairs(toggles) do
        button.edge:SetShown(not G.db or G.db.highlightToggleButtons)
    end
end
function G.AttachToggle(parent, auction)
    if not parent or toggles[parent] then return end
    local button = CreateFrame("Button", nil, parent)
    toggles[parent] = button
    button:SetSize(27,27)
    button:SetPoint("TOPRIGHT", parent, "TOPRIGHT", auction and -55 or -38, -7)
    -- Forever's draggable TitleContainer (level 510) overlaps the top 14 px.
    -- Keep input on the icon itself so the glow never steals a drag or the X.
    local function PositionAboveTitle()
        local title = parent.TitleContainer or parent
        button:SetFrameLevel(math.max(parent:GetFrameLevel() + 80, title:GetFrameLevel() + 1))
    end
    PositionAboveTitle()
    parent:HookScript("OnShow", PositionAboveTitle)
    button:SetHitRectInsets(0, 0, 0, 0)
    button:EnableMouse(true)
    button:RegisterForClicks("LeftButtonUp")
    button:SetNormalTexture("Interface\\AddOns\\GrimoireForever\\icon")
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    local edge = button:CreateTexture(nil, "OVERLAY")
    edge:SetSize(44,44)
    edge:SetPoint("CENTER")
    edge:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    edge:SetBlendMode("ADD")
    G.Tint(edge, "accent")
    button.edge = edge
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("Grimoire Forever")
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", GameTooltip_Hide)
    button:SetScript("OnClick", function()
        if auction and not panel:IsShown() then G.SetActiveTab("prep") end
        G.TogglePanel()
    end)
    parent:HookScript("OnHide", function()
        if panel:IsShown() and select(2,panel:GetPoint()) == parent then G.ClosePanel() end
    end)
    G.RefreshToggleButtonHighlights()
end
G.AttachToggle(CharacterFrame)
if not CharacterFrame then
    local wait=CreateFrame("Frame")
    wait:RegisterEvent("ADDON_LOADED")
    wait:SetScript("OnEvent",function(self)
        if CharacterFrame then
            G.AttachToggle(CharacterFrame)
            self:UnregisterEvent("ADDON_LOADED")
        end
    end)
end
function G.OpenPanel()
    if not G.db then return end
    G.ResetSelectionToOwnSpec()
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
