local ADDON_NAME, G = ...

-- ============================================================
-- Grimoire Soft Motion
-- Kleine zentrale Tween-Engine ohne externe Libraries.
-- ============================================================

local driver = CreateFrame("Frame")
driver:Hide()

local active, pending = {}, {}

local function EaseOutCubic(t)
    local p = 1 - t
    return 1 - p * p * p
end

local function EaseInOutCubic(t)
    if t < 0.5 then
        return 4 * t * t * t
    end
    local p = -2 * t + 2
    return 1 - (p * p * p) / 2
end

local function StartTween(key, fromValue, toValue, duration, setter, easing, onDone)
    active[key] = {
        fromValue = fromValue,
        toValue = toValue,
        duration = math.max(duration or 0.18, 0.01),
        elapsed = 0,
        setter = setter,
        easing = easing or EaseOutCubic,
        onDone = onDone,
    }

    driver:Show()
end

driver:SetScript("OnUpdate", function(_, elapsed)
    -- A layout callback can start a second tween. Iterate a snapshot so
    -- reversing a fold or replacing a height animation never skips a frame.
    for key, anim in pairs(active) do pending[key] = anim end
    for key, anim in pairs(pending) do
        pending[key] = nil
        if active[key] == anim then
            anim.elapsed = anim.elapsed + elapsed
            local t = math.min(anim.elapsed / anim.duration, 1)
            anim.setter(anim.fromValue + (anim.toValue - anim.fromValue) * anim.easing(t))
            if t >= 1 and active[key] == anim then
                active[key] = nil
                if anim.onDone then anim.onDone() end
            end
        end
    end

    if not next(active) then
        driver:Hide()
    end
end)

function G.Fold(frame, from, to, render)
    local key = tostring(frame) .. ":fold"
    if from == to or not frame:IsVisible() then
        active[key] = nil
        render(to)
    else
        StartTween(key, from, to, .2, render, EaseInOutCubic)
    end
end

function G.SoftAlpha(frame, targetAlpha, duration, onDone)
    if not frame then return end

    local key = tostring(frame) .. ":alpha"
    local fromAlpha = frame:GetAlpha() or 1

    StartTween(
        key,
        fromAlpha,
        targetAlpha,
        duration or 0.18,
        function(value)
            if frame then frame:SetAlpha(value) end
        end,
        EaseOutCubic,
        onDone
    )
end

function G.StopFade(frame)
    active[tostring(frame) .. ":alpha"] = nil
end

-- A real region stays visible during fade-out, unlike the HIGHLIGHT draw layer.
function G.SoftHighlight(button, texture, restingAlpha, hoverAlpha)
    local resting, hovered = restingAlpha or 0, hoverAlpha or 1
    -- A theme repaint can reset a texture's vertex alpha. Keep inactive
    -- overlays out of the draw list, including on the very first frame.
    local function rest()
        texture:SetAlpha(resting)
        texture:SetShown(resting > 0)
    end
    rest()
    button:HookScript("OnEnter", function()
        if not texture:IsShown() then
            texture:SetAlpha(resting)
            texture:Show()
        end
        G.SoftAlpha(texture, hovered, .115)
    end)
    button:HookScript("OnLeave", function()
        G.SoftAlpha(texture, resting, .16, rest)
    end)
    button:HookScript("OnHide", function()
        G.StopFade(texture)
        rest()
    end)
end

function G.IsFadingOut(frame)
    local anim = active[tostring(frame) .. ":alpha"]
    return anim and anim.toValue == 0
end

function G.StopHeight(frame)
    active[tostring(frame) .. ":height"] = nil
end

function G.SoftHeight(frame, targetHeight, duration)
    if not frame then return end

    local key = tostring(frame) .. ":height"
    local fromHeight = frame:GetHeight() or targetHeight
    if active[key] and active[key].toValue == targetHeight then return end
    if math.abs(fromHeight - targetHeight) < 0.1 then
        active[key] = nil
        frame:SetHeight(targetHeight)
        return
    end

    StartTween(
        key,
        fromHeight,
        targetHeight,
        duration or 0.22,
        function(value)
            if frame then frame:SetHeight(value) end
        end,
        EaseInOutCubic
    )
end

function G.SoftWidth(frame, targetWidth, duration)
    if not frame then return end

    local key = tostring(frame) .. ":width"
    local fromWidth = frame:GetWidth() or targetWidth

    StartTween(
        key,
        fromWidth,
        targetWidth,
        duration or 0.24,
        function(value)
            if frame then frame:SetWidth(value) end
        end,
        EaseInOutCubic
    )
end

-- One clock for all lists. Mouse wheel inputs accumulate while moving in one
-- direction. A reversal starts at the displayed offset, cancelling momentum.
function G.SmoothScroll(scroll, child, step)
    local key = tostring(scroll) .. ":scroll"
    local target, maximum, applying = 0, 0, false
    local rail = CreateFrame("Slider", nil, scroll:GetParent())
    rail:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 3, 0)
    rail:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 3, 0)
    rail:SetWidth(17)
    rail:SetOrientation("VERTICAL")
    rail:SetMinMaxValues(0, 1)
    rail:SetValue(0)
    rail:EnableMouse(true)
    rail:Hide()
    local track = rail:CreateTexture(nil, "BACKGROUND")
    track:SetPoint("TOP",0,-6)
    track:SetPoint("BOTTOM",0,6)
    track:SetWidth(3)
    track:SetColorTexture(1,1,1)
    G.Tint(track, "edge", .39)
    rail:SetThumbTexture("Interface\\AddOns\\GrimoireForever\\Core\\UI\\Binding")
    local thumb = rail:GetThumbTexture()
    thumb:SetTexCoord(.006,.079,.006,.079)
    thumb:SetSize(15,15)
    G.SoftHighlight(rail, thumb, .86, 1)
    local function Clamp(v)
        return math.max(0, math.min(maximum, v))
    end
    local function SetPosition(v)
        applying = true
        local pos = Clamp(v)
        scroll:SetVerticalScroll(pos)
        rail:SetValue(pos)
        applying = false
    end
    local function Stop()
        active[key] = nil
        target = Clamp(scroll:GetVerticalScroll() or 0)
    end
    local function Resize()
        local height = scroll:GetHeight() or 0
        local limit = math.max(0, (child:GetHeight() or 0) - height)
        if limit < 1 then limit = 0 end
        rail:SetShown(limit > 0 and height > 20 and scroll:IsShown())
        if limit == maximum then return end
        maximum = limit
        applying = true
        rail:SetMinMaxValues(0, math.max(1, maximum))
        applying = false
        if target > maximum or (scroll:GetVerticalScroll() or 0) > maximum then
            Stop()
            SetPosition(target)
        end
    end
    local function ScrollBy(_, delta)
        Resize()
        if delta == 0 or maximum == 0 then return end
        local from = Clamp(scroll:GetVerticalScroll() or 0)
        if not active[key] or (target - from) * delta > 0 then target = from end
        target = Clamp(target - delta * (step or 72))
        if math.abs(target - from) < .1 then
            active[key] = nil
            SetPosition(target)
            return
        end
        StartTween(key, from, target, .215, SetPosition, EaseOutCubic)
    end
    rail:SetScript("OnMouseDown", Stop)
    rail:SetScript("OnValueChanged", function(_, value)
        if applying then return end
        active[key] = nil
        target = Clamp(value)
        scroll:SetVerticalScroll(target)
    end)
    scroll:HookScript("OnVerticalScroll", function(_, y)
        if applying then return end
        if not active[key] then target = Clamp(y) end
        applying = true
        rail:SetValue(Clamp(y))
        applying = false
    end)
    scroll:HookScript("OnHide", Stop)
    scroll:HookScript("OnShow", Resize)
    scroll:HookScript("OnSizeChanged", Resize)
    child:HookScript("OnSizeChanged", Resize)
    for _, region in ipairs({rail, scroll}) do
        region:EnableMouseWheel(true)
        region:SetScript("OnMouseWheel", ScrollBy)
    end
    Resize()
    return function()
        active[key] = nil
        target = 0
        SetPosition(0)
    end
end

function G.Reveal(region, from, duration)
    if not region:IsVisible() then return end
    region:SetAlpha(from or .4)
    G.SoftAlpha(region, 1, duration or .2)
end

function G.SoftIconHover(texture, hovered, duration)
    if not texture then return end

    local target = hovered and 1.0 or 0.72
    local key = tostring(texture) .. ":hoverAlpha"
    local from = texture:GetAlpha() or 1

    StartTween(
        key,
        from,
        target,
        duration or 0.13,
        function(value)
            if texture then texture:SetAlpha(value) end
        end,
        EaseOutCubic
    )
end

function G.SoftShow(frame, duration)
    if not frame then return end
    if not frame:IsShown() then frame:SetAlpha(0) end
    frame:Show()
    G.SoftAlpha(frame, G.GetWindowAlpha(frame), duration or 0.20)
end

function G.SoftHide(frame, duration, onDone)
    if not frame or not frame:IsShown() then
        if onDone then onDone() end
        return
    end

    G.SoftAlpha(frame, 0, duration or 0.16, function()
        if frame then
            frame:Hide()
            frame:SetAlpha(G.GetWindowAlpha(frame))
        end
        if onDone then onDone() end
    end)
end
