local _, G = ...
local A = G.Alerts
local german = G.GetLanguage() == "deDE"
local spells = { lust = 2825, pi = 10060 }
local titles = { lust = german and "Kampfrausch" or "Bloodlust", pi = german and "Seele der Macht" or "Power Infusion" }
local candidates = { pi = { [10060] = true }, lust = {} }
for _, spell in ipairs({ 2825, 32182, 80353, 264667, 390386, 466904, 1243972,
    90355, 160452, 146555, 178207, 230935, 256740, 292686, 309658, 381301, 441076, 444257 }) do
    candidates.lust[spell] = true
end
local live, previews = {}, {}
local white = "Interface\\Buttons\\WHITE8x8"
local gem = "Interface\\AddOns\\Grimoire\\Core\\UI\\Binding"

-- The host remains ours. All descendants of Blizzard's aura buttons are
-- configured only in initializeFrame, never queried or edited afterwards.
local function Position(view)
    local host, db = view.host, A.Get(view.id)
    local scale = math.min(db.scale, UIParent:GetWidth() / host:GetWidth(), UIParent:GetHeight() / host:GetHeight())
    scale = math.max(.1, scale)
    host:SetScale(scale)
    host:ClearAllPoints()
    host:SetPoint("CENTER", UIParent, "CENTER", db.x / scale, db.y / scale)
    host:SetAlpha(1 - db.transparency)
end

local function Host(id, preview)
    local host = CreateFrame("Frame", nil, UIParent)
    host:Hide()
    host:SetSize(id == "pi" and 304 or 248, id == "pi" and 68 or 136)
    host:SetFrameStrata(preview and "DIALOG" or "HIGH")
    host:SetClampedToScreen(true)
    host:EnableMouse(preview)
    if preview then
        host:SetMovable(true)
        host:RegisterForDrag("LeftButton")
        host:SetScript("OnDragStart", function(self) self:StartMoving() end)
        host:SetScript("OnDragStop", function(self)
            self:StopMovingOrSizing()
            local x, y = self:GetCenter()
            if x and y then
                A.SetPosition(id, x * self:GetScale() - UIParent:GetWidth() / 2,
                    y * self:GetScale() - UIParent:GetHeight() / 2)
            end
        end)
    end
    return { id = id, host = host }
end

local function Ribbon(parent, width, height, y, r, g, b, alpha)
    local middle, edge = CreateColor(r, g, b, alpha), CreateColor(r, g, b, 0)
    for _, left in ipairs({ true, false }) do
        local tex = parent:CreateTexture(nil, "BACKGROUND")
        tex:SetPoint(left and "RIGHT" or "LEFT", parent, "CENTER", 0, y)
        tex:SetSize(width / 2, height)
        tex:SetTexture(white)
        tex:SetGradient("HORIZONTAL", left and edge or middle, left and middle or edge)
    end
end

local function Jewel(parent, x, y, size)
    local tex = parent:CreateTexture(nil, "ARTWORK")
    tex:SetTexture(gem)
    tex:SetTexCoord(.006, .079, .006, .079)
    tex:SetPoint("CENTER", parent, "CENTER", x, y)
    tex:SetSize(size, size)
    tex:SetVertexColor(.94, .88, .8)
end

local function Meter(parent, w, h, x, y)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetSize(w, h)
    bar:SetPoint("CENTER", parent, "CENTER", x, y)
    bar:SetStatusBarTexture(white)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(1)
    return bar
end

local function BindBar(button, bar)
    button:SetDurationBar(bar, {
        interpolation = Enum.StatusBarInterpolation.Immediate,
        direction = Enum.StatusBarTimerDirection.RemainingTime,
    })
end

local function Paint(tex, id, key, size)
    if key == "spell" then
        tex:SetSize(size, size)
        tex:SetTexture(C_Spell.GetSpellTexture(spells[id]) or 134400)
        tex:SetTexCoord(.065, .935, .065, .935)
    else
        G.SetCrest(tex, key, size)
    end
end

local function Flare(parent, button, size)
    local light = parent:CreateTexture(nil, "BACKGROUND")
    light:SetPoint("CENTER")
    light:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    light:SetBlendMode("ADD")
    light:SetVertexColor(1, .72, .36)
    light:SetSize(size * 1.65, size * 1.65)
    light:SetAlpha(.22)
    local group = light:CreateAnimationGroup()
    for i = 1, 2 do
        local fade = group:CreateAnimation("Alpha")
        fade:SetOrder(i)
        fade:SetFromAlpha(i == 1 and 0 or .86)
        fade:SetToAlpha(i == 1 and .86 or .22)
        fade:SetDuration(i == 1 and .16 or .78)
        fade:SetSmoothing("IN_OUT")
    end
    if button then pcall(button.AddAuraShownAnimation, button, group) end
    return group
end

local function Crest(parent, button, id, db, symbol)
    local pi = id == "pi"
    local size = pi and 50 or 84
    if symbol == "spell" then size = size - 8 end
    local meter = Meter(parent, size, size, pi and -105 or 0, pi and 0 or 25)
    meter:SetOrientation("VERTICAL")
    meter:SetStatusBarColor(1, 1, 1, 0)
    local flare
    if db.effects then flare = Flare(meter, button, size) end
    if symbol == "spell" then
        local bezel = meter:CreateTexture(nil, "BORDER")
        bezel:SetPoint("CENTER")
        bezel:SetSize(size + 4, size + 4)
        bezel:SetColorTexture(.74, .54, .25, .94)
        local shadow = meter:CreateTexture(nil, "BORDER", nil, 1)
        shadow:SetPoint("CENTER")
        shadow:SetSize(size + 2, size + 2)
        shadow:SetColorTexture(.034, .024, .044, 1)
    end
    local ghost = meter:CreateTexture(nil, "ARTWORK")
    ghost:SetPoint("CENTER")
    Paint(ghost, id, symbol, size)
    ghost:SetDesaturated(true)
    ghost:SetAlpha(.39)

    -- The clipping edge follows the engine's bar texture. The art retains
    -- its full dimensions as the colour drains from top to bottom.
    local clip = CreateFrame("Frame", nil, meter)
    clip:SetClipsChildren(true)
    clip:SetPoint("BOTTOMLEFT", meter, "BOTTOMLEFT")
    clip:SetPoint("TOPRIGHT", meter:GetStatusBarTexture(), "TOPRIGHT")
    local front = clip:CreateTexture(nil, "ARTWORK")
    front:SetPoint("CENTER", meter, "CENTER")
    Paint(front, id, symbol, size)
    if db.effects then
        local glint = clip:CreateTexture(nil, "OVERLAY")
        glint:SetPoint("TOP")
        glint:SetSize(size * .72, 1)
        glint:SetColorTexture(1, .83, .51, .65)
    end
    if button then BindBar(button, meter) end
    return { meter = meter, flare = flare, front = front }
end

local function DurationOptions()
    local fmt = C_StringUtil.CreateNumericRuleFormatter()
    fmt:SetBreakpoints({ { threshold = 0, format = "%.1f", step = .1, rounding = Enum.NumericRuleFormatRounding.Down } })
    local binding = C_DurationUtil.CreateDurationTextBinding()
    binding:SetFormatter(fmt)
    binding:SetUpdateInterval(.05)
    return { binding = binding }
end

-- The same landscape, gilt corners and inset jewels as the book. Keep
-- the brightest part of the landscape away from the seconds and title.
local function Inlay(parent, width, height, y, theme)
    local half = width / 2
    local plate = parent:CreateTexture(nil, "BACKGROUND", nil, -1)
    plate:SetSize(width - 2, height - 2)
    plate:SetPoint("CENTER", 0, y)
    plate:SetColorTexture(.048, .04, .055, .8)
    local art = parent:CreateTexture(nil, "BACKGROUND", nil, 1)
    art:SetSize(half, height - 2)
    art:SetPoint("RIGHT", plate, "RIGHT")
    G.SetBannerArt(art, theme)
    art:SetGradient("HORIZONTAL", CreateColor(1, 1, 1, 0), CreateColor(1, 1, 1, .32))
    for _, side in ipairs({ -1, 1 }) do
        local rule = parent:CreateTexture(nil, "BORDER")
        rule:SetPoint("CENTER", 0, y + side * height / 2)
        rule:SetSize(width - 32, 1)
        rule:SetColorTexture(.82, .64, .37, .82)
        for _, vertical in ipairs({ -1, 1 }) do
            local corner = parent:CreateTexture(nil, "BORDER")
            corner:SetTexture(gem)
            corner:SetTexCoord(side == -1 and 0 or .76, side == -1 and .24 or 1,
                vertical == 1 and 0 or .76, vertical == 1 and .24 or 1)
            corner:SetVertexColor(.83, .78, .72)
            corner:SetPoint("CENTER", side * (half - 12), y + vertical * (height / 2 - 12))
            corner:SetSize(25, 25)
        end
    end
end

local function Readout(parent, button, id, db, theme)
    local pi = id == "pi"
    local y = pi and 0 or (db.icon and -38 or 0)
    local left = pi and (db.icon and -72 or -108) or 0
    local titleY = pi and (db.bar and 4 or 0) or (db.timer and y + 11 or y)
    local height = pi and 56 or 54
    Inlay(parent, pi and 292 or 228, height, y, theme)
    Ribbon(parent, pi and 298 or 234, height - 1, y, .028, .02, .044, .89)
    for _, side in ipairs({ -1, 1 }) do
        Jewel(parent, (pi and 145 or 113) * side, y, 10)
    end
    local title = G.Label(parent, "GameFontNormal", pi and 16 or 19, true)
    title:SetPoint(pi and "LEFT" or "CENTER", parent, "CENTER", left, titleY)
    title:SetTextColor(1, .84, .54)
    title:SetText(titles[id])
    if pi and db.timer then title:SetWidth(134) title:SetWordWrap(false) title:SetJustifyH("LEFT") end
    local timer, bar
    if db.timer then
        timer = G.Label(parent, "GameFontHighlightLarge", pi and 25 or 29)
        timer:SetTextColor(1, .97, .87)
        timer:SetPoint(pi and "RIGHT" or "CENTER", parent, "CENTER", pi and 120 or 0, pi and titleY or y - 10)
        if button then
            local ok, options = pcall(DurationOptions)
            button:SetDurationText(timer, ok and options or {})
        end
    end
    if db.bar then
        local w = pi and (120 - left) or 164
        bar = Meter(parent, w, 4, pi and (left + w / 2) or 0, pi and -15 or y - 25)
        local track = bar:CreateTexture(nil, "BACKGROUND")
        track:SetPoint("CENTER")
        track:SetSize(w + 2, 6)
        track:SetColorTexture(.14, .105, .094, 1)
        local fill = bar:GetStatusBarTexture()
        fill:SetGradient("HORIZONTAL", pi and CreateColor(.62, .43, .95, 1) or CreateColor(.86, .4, .14, 1),
            CreateColor(1, .86, .49, 1))
        local spark = bar:CreateTexture(nil, "OVERLAY")
        spark:SetPoint("CENTER", fill, "RIGHT")
        spark:SetSize(2, 7)
        spark:SetColorTexture(1, .95, .77, 1)
        if button then BindBar(button, bar) end
    end
    return { timer = timer, bar = bar }
end

-- Blizzard stores one duration bar per slot. The two independent slots
-- follow the same player aura. Cache only the styles actually selected.
local function SelectLayer(view, part, key, build)
    local container, group = view.container, view[part]
    if not group then group = {} view[part] = group end
    if group.selected == key then return end
    if group.selected then
        if container then container:SetAuraSlotEnabled(group.selected, false)
        else group[group.selected].parent:Hide() end
    end
    group.selected = nil
    if not key then return end
    if container then
        if not group[key] then
            local host = view.host
            container:AddAuraSlot(key, "HELPFUL", {
                candidateFilters = { includeSpellIDs = candidates[view.id] },
                initializeFrame = function(button)
                    button:SetAllPoints(host)
                    button:SetMouseClickEnabled(false)
                    button:SetMouseMotionEnabled(false)
                    build(button, button)
                end,
            })
            group[key] = true
        else
            container:SetAuraSlotEnabled(key, true)
        end
    else
        local layer = group[key]
        if not layer then
            local parent = CreateFrame("Frame", nil, view.host)
            parent:SetAllPoints(view.host)
            layer = build(parent)
            layer.parent = parent
            group[key] = layer
        end
        layer.parent:Show()
    end
    group.selected = key
end

local function Style(view)
    local id = view.id
    local db, symbol = A.Get(id), A.GetSymbol(id)
    Position(view)
    local theme = symbol == "spell" and G.GetActiveTheme() or symbol
    local textKey = (db.timer or db.bar) and ("text" .. theme .. (db.timer and "T" or "") ..
        (db.bar and "B" or "") .. (db.icon and "I" or "")) or nil
    local artKey = db.icon and ("art" .. symbol .. (db.effects and "Glow" or "")) or nil
    SelectLayer(view, "readout", textKey, function(parent, button)
        return Readout(parent, button, id, db, theme)
    end)
    SelectLayer(view, "crest", artKey, function(parent, button)
        return Crest(parent, button, id, db, symbol)
    end)
end

function A.SyncLive(id, enabled)
    local view = live[id]
    local db = A.Get(id)
    if not enabled or not (db.icon or db.timer or db.bar) then
        if view and view.enabled then
            view.host:Hide()
            view.container:SetEnabled(false)
            view.enabled = false
        end
        return true
    end
    if not view then
        if C_AddOns and C_AddOns.LoadAddOn and not C_AddOns.IsAddOnLoaded("Blizzard_AuraContainer") then
            pcall(C_AddOns.LoadAddOn, "Blizzard_AuraContainer")
        end
        view = Host(id, false)
        local container = CreateFrame("AuraContainer", nil, view.host, "CustomAuraContainerTemplate")
        if not container or not container.AddAuraSlot then return false end
        container:SetSize(1, 1)
        container:SetPoint("CENTER")
        container:EnableMouse(false)
        container:SetEnabled(false)
        view.container = container
        live[id] = view
    end
    Style(view)
    if not view.enabled then
        view.host:Show()
        view.container:SetUnit("player")
        view.container:SetEnabled(true)
        view.container:UpdateAllAuras()
        view.enabled = true
    end
    return true
end

function A.Preview(id)
    local view = previews[id] or Host(id, true)
    previews[id] = view
    Style(view)
    local crest = view.crest[view.crest.selected]
    if crest and crest.flare and not view.host:IsShown() then crest.flare:Play() end
    view.host:EnableMouse(crest ~= nil or view.readout.selected ~= nil)
    return view
end

function A.TickPreview(view, remaining, total)
    local alpha = 1 - A.Get(view.id).transparency
    view.host:SetAlpha(alpha * math.min(1, (total - remaining) / .16, remaining / .3))
    local crest = view.crest[view.crest.selected]
    if crest then crest.meter:SetValue(remaining / total) end
    local readout = view.readout[view.readout.selected]
    if readout then
        if readout.timer then readout.timer:SetText(("%.1f"):format(remaining)) end
        if readout.bar then readout.bar:SetValue(remaining / total) end
    end
end
