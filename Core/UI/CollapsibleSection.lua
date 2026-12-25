local ADDON_NAME, G = ...

G.UI = G.UI or {}

local HEADER_HEIGHT = 28
local ARROW_SIZE = 12

-- Erzeugt einen aufklappbaren Abschnitt: Kopfzeile (Klick = ein-/ausklappen)
-- + Inhaltsrahmen darunter. Gibt section, header, content zurück.
-- opts = { parent, title, defaultCollapsed, layout(folding), onToggle(collapsed) }
function G.UI.CreateCollapsibleSection(opts)
    local section = CreateFrame("Frame", nil, opts.parent)
    section:SetHeight(HEADER_HEIGHT)

    local header = CreateFrame("Button", nil, section, "BackdropTemplate")
    header:SetHeight(HEADER_HEIGHT)
    header:SetPoint("TOPLEFT", 0, 0)
    header:SetPoint("TOPRIGHT", 0, 0)
    G.Skin(header, "header")
    local hover = header:CreateTexture(nil, "BORDER")
    hover:SetAllPoints()
    hover:SetColorTexture(1, .83, .52)

    local arrow = header:CreateTexture(nil, "OVERLAY")
    arrow:SetSize(ARROW_SIZE, ARROW_SIZE)
    arrow:SetPoint("LEFT", 8, 0)
    arrow:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
    header.arrow = arrow

    local title = G.Label(header, "GameFontNormal", 16, true)
    title:SetPoint("LEFT", arrow, "RIGHT", 7, 0)
    title:SetText(G.L(opts.title))
    G.Tint(title, "accent")
    header.title = title

    local content = CreateFrame("Frame", nil, section)
    content:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, 0)
    content:SetPoint("RIGHT", 0, 0)

    local collapsed = opts.defaultCollapsed or false
    local progress = collapsed and 0 or 1
    section:SetClipsChildren(true)
    local function Paint(value)
        progress = value
        arrow:SetRotation((1 - value) * math.pi * .5)
        content:SetShown(value > 0)
        content:SetAlpha(value)
    end
    Paint(progress)

    -- Use the same progress for the clip, the next header and the panel.
    section.LayoutHeight = function(height)
        content:SetHeight(math.max(1, height))
        return HEADER_HEIGHT + math.floor(height * progress + .5)
    end

    header:SetScript("OnClick", function()
        collapsed = not collapsed
        if opts.onToggle then opts.onToggle(collapsed) end
        G.Fold(section, progress, collapsed and 0 or 1, function(value)
            Paint(value)
            opts.layout(true)
        end)
    end)

    G.SoftHighlight(header, hover, 0, .12)
    section.header = header
    section.content = content
    section.IsCollapsed = function() return collapsed end
    section.SetCollapsed = function(value)
        collapsed = not not value
        local target = collapsed and 0 or 1
        G.Fold(section, target, target, Paint)
    end

    return section, header, content
end
