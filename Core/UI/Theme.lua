local _, G = ...

-- Logical sizes stay constant. Only top-level add-on windows receive a scale.
-- One binding and metalwork throughout the book. Faction color lives in
-- the illustration, crest and the subtle undertone of the paper.
local palettes = {
    horde = {
        band = 0, panel = {.092, .066, .062}, card = {.128, .093, .081}, header = {.172, .107, .087},
    },
    alliance = {
        band = 1, panel = {.065, .071, .087}, card = {.086, .096, .112}, header = {.12, .13, .157},
    },
    neutral = {
        band = 2, panel = {.083, .071, .087}, card = {.11, .093, .113}, header = {.141, .12, .144},
    },
}
local ink = {
    text = {.895, .873, .827}, muted = {.71, .70, .68},
    accent = {.87, .735, .51}, edge = {.57, .438, .274},
}
local current = palettes.neutral
local painters, windows = {}, {}

function G.GetActiveTheme()
    return current == palettes.horde and "horde" or current == palettes.alliance and "alliance" or "neutral"
end

local artRoot = "Interface\\AddOns\\GrimoireForever\\Core\\UI\\"
-- Use our fonts only for Grimoire. Keep Blizzard's fallback fonts for CJK and Cyrillic.
local locale = GetLocale()
local useBookFonts = locale ~= "koKR" and locale ~= "zhCN" and locale ~= "zhTW" and locale ~= "ruRU"
function G.Font(label, size, serif)
    if not label then return end
    if useBookFonts then
        label:SetFont(artRoot .. (serif and "AlegreyaSC-Bold.ttf" or "Lato-Bold.ttf"), size, "")
    end
    label:SetShadowColor(.02, .02, .025, .57)
    label:SetShadowOffset(1, -1)
    return label
end

function G.Label(parent, style, size, serif)
    local label = parent:CreateFontString(nil, "OVERLAY", style)
    return G.Font(label, size or (style:find("Large") and 17 or style:find("Small") and 12 or 13), serif)
end

-- Raise luminance on dark item colors, retaining the quality hue.
function G.ItemInk(label, r, g, b)
    local luminance = .21 * r + .72 * g + .07 * b
    local lift = luminance < .69 and (.69 - luminance) / (1 - luminance) or 0
    label:SetTextColor(.90*(r+(1-r)*lift), .90*(g+(1-g)*lift), .90*(b+(1-b)*lift))
end

function G.SetBannerArt(texture, key)
    local y = ((palettes[key] or palettes.neutral).band + .5) / 3
    texture:SetTexture(artRoot .. "Headers")
    texture:SetTexCoord(.36, .96, y - .154, y + .154)
end

function G.SetSigil(texture, index)
    local x, y = (index - 1) % 3 / 3, math.floor((index - 1) / 3) / 3
    texture:SetTexture(artRoot .. "Sigils")
    texture:SetTexCoord(x + .004, x + .329, y + .004, y + .329)
end

-- Retail FileDataIDs for Interface/Timer/{Alliance,Horde}-Logo.
-- These standalone textures don't rely on the character creation atlas.
local factionCrests = {
    alliance = { logo = 516949, pvp = 136998 },
    horde    = { logo = 516953, pvp = 137000 },
}

function G.SetCrest(texture, key, size)
    texture:SetSize(size, size)
    local crest = factionCrests[key]
    if crest then
        texture:SetBlendMode("BLEND")
        texture:SetVertexColor(.94, .90, .83)
        texture:SetTexture(crest.logo)
        -- Discard the neutral star's crop when the same region is reused.
        texture:SetTexCoord(0, 1, 0, 1)
        if not texture:GetTexture() then
            texture:SetTexture(crest.pvp)
            texture:SetTexCoord(.05, .65, 0, .60)
        end
        if texture:GetTexture() then return end
    end

    G.SetSigil(texture, 9)
    texture:SetBlendMode("ADD")
    texture:SetVertexColor(.72, .68, .62)
end

function G.GetThemeMode()
    local key = G.db and G.db.themeMode
    return palettes[key] and key or "auto"
end

local function RefreshTheme()
    local key = G.GetThemeMode()
    if key == "auto" then
        local faction = UnitFactionGroup("player")
        key = faction == "Alliance" and "alliance" or faction == "Horde" and "horde" or "neutral"
    end
    local nextPalette = palettes[key]
    if current == nextPalette then return end
    current = nextPalette
    for _, paint in ipairs(painters) do paint(current) end
end

function G.SetThemeMode(key)
    if not G.db or (key ~= "auto" and not palettes[key]) then return end
    G.db.themeMode = key
    RefreshTheme()
end

function G.RegisterOnThemeChanged(paint)
    painters[#painters + 1] = paint
    paint(current)
end

function G.Tint(region, role, alpha)
    local function paint(palette)
        local rgb = ink[role] or palette[role] or ink.text
        if region.SetTextColor then
            region:SetTextColor(rgb[1], rgb[2], rgb[3], alpha or 1)
        else
            region:SetVertexColor(rgb[1], rgb[2], rgb[3], alpha or 1)
        end
    end
    if ink[role] then paint(current) else G.RegisterOnThemeChanged(paint) end
end

local solid = "Interface\\Buttons\\WHITE8x8"
local backdrop = {
    bgFile = solid, edgeFile = solid, edgeSize = 1,
    insets = { left = 1, right = 1, top = 1, bottom = 1 },
}
local function Wash(parent, layer, depth, direction, c1, c2)
    local fill = parent:CreateTexture(nil, layer, nil, depth)
    fill:SetTexture(solid)
    fill:SetGradient(direction, CreateColor(unpack(c1)), CreateColor(unpack(c2)))
    return fill
end

-- Cut the binding into nine independent pieces. Only the plain leather and
-- straight mouldings stretch when the book grows or a section is collapsed.
local function Binding(frame)
    local uv = {0, .215, .785, 1}
    local edges = {{"LEFT", "RIGHT"}, {"TOP", "BOTTOM"}}
    for y = 1, 3 do
        for x = 1, 3 do
            local piece = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
            piece:SetTexture(artRoot .. "Binding")
            piece:SetVertexColor(.71, .70, .67)
            piece:SetTexCoord(uv[x], uv[x+1], uv[y], uv[y+1])
            local v, h = edges[2][y == 3 and 2 or 1], edges[1][x == 3 and 2 or 1]
            piece:SetPoint(v .. h, frame, v .. h, x == 2 and 54 or 0, y == 2 and -54 or 0)
            if x == 2 then piece:SetPoint(v .. "RIGHT", frame, v .. "RIGHT", -54, y == 2 and -54 or 0)
            else piece:SetWidth(54) end
            if y == 2 then piece:SetPoint("BOTTOM" .. h, frame, "BOTTOM" .. h, x == 2 and 54 or 0, 54)
            else piece:SetHeight(54) end
        end
    end
    local body = frame:CreateTexture(nil, "BACKGROUND", nil, 2)
    body:SetPoint("TOPLEFT", 6, -6)
    body:SetPoint("BOTTOMRIGHT", -6, 6)
    body:SetColorTexture(1,1,1)
    G.Tint(body, "panel", .88)
    local jewel = frame:CreateTexture(nil, "BORDER")
    jewel:SetPoint("BOTTOM", 0, 1)
    jewel:SetSize(14,14)
    jewel:SetTexture(artRoot .. "Binding")
    jewel:SetVertexColor(.76, .74, .70)
    jewel:SetTexCoord(.006,.079,.006,.079)
end

function G.Skin(frame, kind)
    frame:SetBackdrop(backdrop)
    G.RegisterOnThemeChanged(function(p)
        local fill = p[kind] or p.panel
        local edge = ink.edge
        frame:SetBackdropColor(fill[1], fill[2], fill[3], .98)
        frame:SetBackdropBorderColor(edge[1], edge[2], edge[3], kind == "panel" and 0 or kind == "card" and .40 or .66)
    end)
    if kind == "header" or kind == "card" then
        local bevel = Wash(frame, "BACKGROUND", 1, "VERTICAL",
            {.04,.035,.04,.16}, {.73,.58,.40,kind == "header" and .06 or .025})
        bevel:SetPoint("TOPLEFT",1,-1)
        bevel:SetPoint("BOTTOMRIGHT",-1,1)
    end
end

-- Keep the Blizzard menu, keyboard behavior and selection logic intact.
function G.Dropdown(button)
    if not (button.Text and button.Arrow and button.Background) then return button end
    button.Background:SetAlpha(0)
    button.Arrow:SetAlpha(0)
    local rim = button:CreateTexture(nil, "BACKGROUND", nil, 1)
    rim:SetAllPoints()
    rim:SetColorTexture(1,1,1)
    G.Tint(rim, "edge", .62)
    local fill = Wash(button, "BACKGROUND", 2, "VERTICAL", {.048,.043,.041,1}, {.107,.093,.076,1})
    fill:SetPoint("TOPLEFT",1,-1)
    fill:SetPoint("BOTTOMRIGHT",-1,1)
    local glow = button:CreateTexture(nil, "BORDER")
    glow:SetAllPoints()
    glow:SetColorTexture(.60,.46,.27)
    G.SoftHighlight(button, glow, 0, .12)
    local glyph = button:CreateTexture(nil,"ARTWORK")
    glyph:SetSize(13,13)
    glyph:SetPoint("RIGHT",-6,0)
    glyph:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
    glyph:SetVertexColor(.82,.74,.62)
    -- The template rebuilds its selection when SetupMenu/OnShow fires.
    -- Draw the same value independently of its NineSlice and text region.
    local text = G.Label(button, "GameFontHighlight", 13)
    text:SetPoint("LEFT", button, "LEFT", 9, 0)
    text:SetPoint("RIGHT", button, "RIGHT", -23, 0)
    text:SetHeight(22)
    text:SetJustifyH("LEFT")
    text:SetJustifyV("MIDDLE")
    text:SetWordWrap(false)
    G.Tint(text, "text")
    button.bookCaption = text
    button:HookScript("OnDisable", function() text:SetAlpha(.76) end)
    button:HookScript("OnEnable", function() text:SetAlpha(1) end)
    return button
end

function G.SetDropdownText(button, value)
    if button.OverrideText then button:OverrideText(value) else button:SetText(value) end
    if button.bookCaption then
        button.bookCaption:SetText(value)
        button.Text:Hide()
        button.Text:SetAlpha(0)
    end
end

function G.ListButton(header, favorite)
    local button = CreateFrame("Button", nil, header, "BackdropTemplate")
    button:SetSize(46, 21)
    button:SetPoint("RIGHT", favorite, "LEFT", -5, 0)
    button:SetFrameLevel(header:GetFrameLevel() + 5)
    G.Skin(button, "card")
    local label = G.Label(button, "GameFontHighlightSmall")
    label:SetText(G.L("Liste"))
    label:SetPoint("CENTER")
    G.Tint(label, "accent")
    button:SetScript("OnEnable", function(self) self:SetAlpha(1) end)
    button:SetScript("OnDisable", function(self) self:SetAlpha(.45) end)
    return button
end

function G.ButtonGlow(button)
    local shine = button:CreateTexture(nil, "BORDER")
    shine:SetAllPoints()
    shine:SetColorTexture(1,.79,.44)
    G.SoftHighlight(button, shine, 0, .13)
end

function G.BookClose(parent, onClose)
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(23,23)
    btn:SetPoint("TOPRIGHT", -14, -14)
    btn:SetHitRectInsets(-4,-4,-4,-4)
    G.Skin(btn, "header")
    local x = btn:CreateTexture(nil, "ARTWORK")
    x:SetPoint("TOPLEFT",1,-1)
    x:SetPoint("BOTTOMRIGHT",-1,1)
    G.SetSigil(x, 6)
    btn:SetScript("OnClick", onClose or function() G.SoftHide(parent, .14) end)
    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:SetText(G.L("Schließen"))
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", GameTooltip_Hide)
    G.SoftHighlight(btn, x, .84, 1)
    return btn
end

function G.CreateBanner(frame, label)
    Binding(frame)
    local art = frame:CreateTexture(nil, "BACKGROUND", nil, 4)
    art:SetPoint("TOPLEFT", 12, -9)
    art:SetPoint("TOPRIGHT", -12, -9)
    art:SetHeight(63)
    art:SetTexture(artRoot .. "Headers")
    art:SetVertexColor(.80, .79, .78)
    local shade = Wash(frame, "BACKGROUND", 5, "HORIZONTAL", {.014,.01,.025,.94}, {.014,.01,.025,.04})
    shade:SetAllPoints(art)
    local trim = Wash(frame, "BORDER", 1, "HORIZONTAL", {.95,.72,.36,.95}, {.99,.85,.58,.32})
    trim:SetHeight(1)
    trim:SetPoint("TOPLEFT", art, "BOTTOMLEFT")
    trim:SetPoint("TOPRIGHT", art, "BOTTOMRIGHT")
    local crest = frame:CreateTexture(nil, "ARTWORK")
    crest:SetPoint("CENTER", art, "LEFT", 31, 0)
    G.RegisterOnThemeChanged(function(p)
        local center = (p.band + .5) / 3
        art:SetTexCoord(0, 1, center - .094, center + .094)
        G.SetCrest(crest, G.GetActiveTheme(), 51)
        if frame:IsVisible() then
            crest:SetAlpha(.35)
            art:SetAlpha(.50)
            G.SoftAlpha(crest, 1, .32)
            G.SoftAlpha(art, 1, .27)
        end
    end)
    local title = G.Label(frame, "GameFontNormalLarge", 25, true)
    title:SetPoint("LEFT", art, "LEFT", 64, 10)
    title:SetText("Grimoire Forever")
    G.Tint(title, "accent")
    local chapter = G.Label(frame, "GameFontHighlight", 14)
    chapter:SetPoint("LEFT", art, "LEFT", 65, -14)
    chapter:SetText(G.L(label))
    G.Tint(chapter, "text")
    return chapter
end

function G.CreateEquippedMark(button)
    local mark = CreateFrame("Frame", nil, button)
    mark:SetSize(14,14)
    mark:SetPoint("BOTTOMRIGHT", 3, -2)
    local base = mark:CreateTexture(nil, "BACKGROUND")
    base:SetAllPoints()
    base:SetColorTexture(.015,.05,.025,.97)
    local check = mark:CreateTexture(nil, "OVERLAY")
    check:SetAllPoints()
    check:SetAtlas("common-icon-checkmark", false)
    mark:Hide()
    return mark
end

local function ScaleValue(value)
    if type(value) ~= "number" or value ~= value then return 1 end
    return math.max(.75, math.min(1.40, math.floor(value * 20 + .5) / 20))
end

function G.GetUIScale()
    return ScaleValue(G.db and G.db.uiScale)
end

local function TransparencyPercent(value)
    if type(value) ~= "number" or value ~= value then return 0 end
    return math.max(0, math.min(75, math.floor(value / 5 + .5) * 5))
end

function G.GetUITransparency()
    return TransparencyPercent(G.db and G.db.uiTransparency)
end

-- Only the two book windows inherit this setting. Their children already
-- inherit the parent's alpha, while alerts and floating dialogs stay independent.
function G.GetWindowAlpha(window)
    local auction = G.AuctionHouseEnhancements
    if window == G.panel or (auction and window == auction.panel) then
        return 1 - G.GetUITransparency() / 100
    end
    return 1
end

local function ApplyWindowAlpha(window)
    if not window or G.IsFadingOut(window) then return end
    G.StopFade(window)
    window:SetAlpha(G.GetWindowAlpha(window))
end

function G.SetUITransparency(value)
    if not G.db then return end
    G.db.uiTransparency = TransparencyPercent(value)
    ApplyWindowAlpha(G.panel)
    ApplyWindowAlpha(G.AuctionHouseEnhancements and G.AuctionHouseEnhancements.panel)
end

-- The character pane can itself be scaled by another add-on. Do all fitting
-- in UIParent units and leave the user's saved zoom alone.
local function ScaleWindow(window)
    local parent = window:GetParent() or UIParent
    local unit = parent:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local width, height = UIParent:GetWidth(), UIParent:GetHeight()
    if unit <= 0 or width <= 24 or height <= 24 then return end
    local scale = G.GetUIScale()
    local book = window == G.panel
    local requiredWidth = window:GetWidth() or 0
    -- Reserve room for the expanded filters and at least three loot rows.
    local requiredHeight = book and (G.PAGE_TOP + G.PAGE_BOTTOM + 304)
        or (window:GetHeight() or 0) + (window.grimoireNoticeSpace or 0)
    scale = math.min(scale, (width - 24) / (math.max(requiredWidth, 1) * unit),
        (height - 24) / (math.max(requiredHeight, 1) * unit))
    if math.abs(window:GetScale() - scale) > .0001 then window:SetScale(scale) end
end

function G.ScaleWithUI(window)
    windows[#windows + 1] = window
    window:HookScript("OnShow", ScaleWindow)
    if window ~= G.panel then
        window:HookScript("OnSizeChanged", ScaleWindow)
    end
    ScaleWindow(window)
end

local function RefreshSizes()
    for _, window in ipairs(windows) do ScaleWindow(window) end
    if G.RefreshViewport then G.RefreshViewport() end
    if G.panel:IsVisible() then G.PositionPanel() end
end

function G.SetUIScale(value)
    if not G.db then return end
    G.db.uiScale = ScaleValue(value)
    RefreshSizes()
end

G.RegisterOnDatabaseReady(function()
    RefreshTheme()
    G.SetUITransparency(G.GetUITransparency())
    RefreshSizes()
end)
local watcher = CreateFrame("Frame")
watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
watcher:RegisterEvent("DISPLAY_SIZE_CHANGED")
watcher:RegisterEvent("UI_SCALE_CHANGED")
UIParent:HookScript("OnSizeChanged", function()
    if G.db then RefreshSizes() end
end)
watcher:SetScript("OnEvent", function(_, event)
    if not G.db then return end
    if event == "PLAYER_ENTERING_WORLD" then RefreshTheme() end
    RefreshSizes()
end)
G.RefreshTheme = RefreshTheme
