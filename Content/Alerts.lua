local _, G = ...
local A = G.Alerts
local german = G.GetLanguage() == "deDE"
local function L(de, en)
    return german and de or en
end

local frame = CreateFrame("Frame", "GrimoireAlertsTab", G.content)
frame:SetPoint("TOPLEFT")
frame:SetPoint("RIGHT")
G.RegisterTabContent("alerts", frame)

local cards, syncing = {}, false
local inset, gap = 12, 9
local inner = G.PAGE_WIDTH - 2 * inset
local column = (inner - 16) / 3

local function Text(parent, caption, ink, size, serif)
    local label = G.Label(parent, "GameFontHighlight", size or 12, serif)
    label:SetJustifyH("LEFT")
    if caption then label:SetText(caption) end
    G.Tint(label, ink or "text")
    return label
end

local function Button(parent, caption, width, onClick)
    local button = CreateFrame("Button", nil, parent, "BackdropTemplate")
    button:SetSize(width, 24)
    G.Skin(button, "header")
    G.ButtonGlow(button)
    button.caption = Text(button, caption, "accent")
    button.caption:SetPoint("CENTER")
    button:SetScript("OnClick", onClick)
    button:SetScript("OnDisable", function(self) self:SetAlpha(.5) end)
    button:SetScript("OnEnable", function(self) self:SetAlpha(1) end)
    return button
end

local function Toggle(card, key, label, parent, x, y, width)
    local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    check:SetSize(22, 22)
    check:SetPoint("TOPLEFT", x, -y)
    check:SetHitRectInsets(0, 22 - width, 0, 0)
    local caption = Text(parent, label)
    caption:SetPoint("LEFT", check, "RIGHT", 1, 0)
    check:SetScript("OnClick", function(self)
        A.Set(card.id, key, self:GetChecked() == true)
        A.RefreshUI()
    end)
    card.checks[key] = check
end

local function SoundHelp(card, label)
    local help = CreateFrame("Button", nil, card, "BackdropTemplate")
    help:SetSize(16, 16)
    help:SetPoint("LEFT", label, "RIGHT", 5, 0)
    G.Skin(help, "header")
    G.ButtonGlow(help)
    Text(help, "?", "accent", 12):SetPoint("CENTER")
    help:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L("Klang wechseln", "Change the sound"))
        GameTooltip:AddLine(L("Wähle unter „Klang“ einen Ruf oder „Aus“. Motiv und Fraktion bleiben unabhängig davon.",
            "Choose a call or Off under Sound. Your artwork and faction are independent."), .96, .91, .81, true)
        GameTooltip:AddLine(L("Eigene Datei", "Custom file"), 1, .81, .48)
        GameTooltip:AddLine(L("Lege eine OGG oder MP3 im Interface-Ordner ab. Wähle „Eigene Datei“, gib den Pfad ein und drücke Enter. Mit „Test“ hörst du den Klang.",
            "Place an OGG or MP3 in the Interface folder. Select Custom file, enter its path and press Enter. Click Test to listen."), .96, .91, .81, true)
        local file = card.id == "pi" and "PI.ogg" or "Lust.ogg"
        GameTooltip:AddLine("Interface\\AddOns\\MySounds\\" .. file, .89, .78, .62)
        if card.id == "pi" then
            GameTooltip:AddLine(L("Für PI sollte deine Datei höchstens 5 Sekunden lang sein.",
                "Keep custom Power Infusion files at or below 5 seconds."), 1, .82, .58, true)
        end
        GameTooltip:Show()
    end)
    help:SetScript("OnLeave", GameTooltip_Hide)
    help:SetScript("OnHide", function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
end

local function Choice(card, key, title, index, entries)
    local x = inset + (index - 1) * (column + 8)
    local label = Text(card, title, "accent")
    label:SetPoint("TOPLEFT", x, -77)
    if key == "sound" then SoundHelp(card, label) end
    local button = CreateFrame("DropdownButton", nil, card, "WowStyle1DropdownTemplate")
    G.Dropdown(button)
    button:SetSize(column, 24)
    button:SetPoint("TOPLEFT", x, -93)
    local names = {}
    for _, option in ipairs(entries) do names[option[1]] = option[2] end
    button:SetupMenu(function(_, menu)
        for _, option in ipairs(entries) do
            local value, name = option[1], option[2]
            menu:CreateRadio(name,
                function() return A.IsReady() and A.Get(card.id)[key] == value end,
                function()
                    A.Set(card.id, key, value)
                    A.RefreshUI()
                end)
        end
    end)
    card.choices[key] = function(value) G.SetDropdownText(button, names[value]) end
end

local function Slider(card, key, title, offset, low, high, default)
    local label = Text(card, title, "accent")
    label:SetPoint("LEFT", card, "TOPLEFT", inset, -offset)
    local value = Text(card, nil, "text", 13)
    value:SetPoint("RIGHT", card, "TOPRIGHT", -inset, -offset)
    local slider = CreateFrame("Slider", nil, card)
    slider:SetSize(260, 23)
    slider:SetPoint("CENTER", card, "TOP", 13, -offset)
    slider:SetOrientation("HORIZONTAL")
    slider:SetMinMaxValues(low, high)
    slider:SetValueStep(5)
    slider:SetObeyStepOnDrag(true)
    slider:EnableMouse(true)
    local track = slider:CreateTexture(nil, "BACKGROUND")
    track:SetPoint("LEFT", 10, 0)
    track:SetPoint("RIGHT", -10, 0)
    track:SetHeight(3)
    track:SetColorTexture(.025, .02, .015)
    local progress = slider:CreateTexture(nil, "BACKGROUND", nil, 1)
    progress:SetHeight(3)
    progress:SetPoint("LEFT", track, "LEFT")
    progress:SetColorTexture(1, 1, 1)
    G.Tint(progress, "accent")
    local units = 240 / (high - low)
    for i = low, high, 10 do
        local tick = slider:CreateTexture(nil, "BORDER")
        tick:SetPoint("CENTER", track, "LEFT", (i - low) * units, 0)
        tick:SetSize(i == default and 2 or 1, i == default and 11 or 6)
        tick:SetColorTexture(1, 1, 1)
        G.Tint(tick, "accent", i == default and 1 or .6)
    end
    slider:SetThumbTexture("Interface\\AddOns\\Grimoire\\Core\\UI\\Binding")
    local thumb = slider:GetThumbTexture()
    thumb:SetTexCoord(.006, .079, .006, .079)
    thumb:SetSize(20, 20)
    slider:SetScript("OnValueChanged", function(_, percent)
        if syncing then return end
        A.Set(card.id, key, math.floor(percent / 5 + .5) / 20)
    end)
    return function(scale)
        local percent = math.floor(scale * 100 + .5)
        slider:SetValue(percent)
        value:SetText(("%d %%"):format(percent))
        progress:SetShown(percent > low)
        progress:SetWidth(math.max(1, (percent - low) * units))
    end
end

local function SoundPath(card)
    local line = CreateFrame("Frame", nil, card)
    line:SetPoint("TOPLEFT", inset, -180)
    line:SetSize(inner, 24)
    local edit = CreateFrame("EditBox", nil, line, "BackdropTemplate")
    G.Skin(edit, "panel")
    edit:SetPoint("LEFT")
    edit:SetSize(inner - 97, 24)
    edit:SetAutoFocus(false)
    edit:SetFontObject("GameFontHighlight")
    G.Font(edit, 12)
    G.Tint(edit, "text")
    edit:SetTextInsets(7, 7, 0, 0)
    edit:SetJustifyH("LEFT")
    card.line, card.edit = line, edit

    local function Save()
        if not A.Set(card.id, "path", edit:GetText()) then
            card.invalid = true
            A.RefreshUI()
            edit:SetFocus()
            return false
        end
        card.invalid, card.dirty = false, false
        edit:ClearFocus()
        A.RefreshUI()
        return true
    end
    local save = Button(line, L("Übernehmen", "Apply"), 90, Save)
    save:SetPoint("RIGHT")
    edit:SetScript("OnEnterPressed", Save)
    edit:SetScript("OnEscapePressed", function(self)
        card.dirty, card.invalid = false, false
        self:ClearFocus()
        A.RefreshUI()
    end)
    edit:SetScript("OnTextChanged", function(self, user)
        if user then card.dirty = self:GetText() ~= A.Get(card.id).path end
    end)
    edit:SetScript("OnHide", function(self) self:ClearFocus() end)
    card.savePath = Save
end

local function Card(id, title, spellID)
    local card = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    card:SetWidth(G.PAGE_WIDTH)
    G.Skin(card, "card")
    card.id, card.spellID = id, spellID
    card.checks, card.choices = {}, {}

    local header = CreateFrame("Frame", nil, card, "BackdropTemplate")
    header:SetPoint("TOPLEFT")
    header:SetPoint("TOPRIGHT")
    header:SetHeight(43)
    G.Skin(header, "header")
    card.crest = header:CreateTexture(nil, "ARTWORK")
    card.crest:SetPoint("CENTER", header, "LEFT", 24, 0)
    local name = Text(header, title, "accent", 16, true)
    name:SetPoint("LEFT", 46, 0)
    Toggle(card, "enabled", L("Aktiv", "On"), header, 177, 11, 58)

    card.test = Button(header, "Test", 55, function()
        if not A.IsTesting(id) then
            if InCombatLockdown() then return end
            if card.dirty and A.Get(id).sound == "custom" and not card.savePath() then return end
        end
        A.Test(id)
        A.RefreshUI()
    end)
    card.test:SetPoint("RIGHT", -106, 0)
    local reset = Button(header, L("Zurücksetzen", "Reset"), 90, function()
        card.dirty, card.invalid = false, false
        card.edit:ClearFocus()
        A.Reset(id)
        A.RefreshUI()
    end)
    reset:SetPoint("RIGHT", -9, 0)

    Toggle(card, "icon", L("Symbol", "Icon"), card, 9, 48, 77)
    Toggle(card, "timer", L("Restzeit", "Timer"), card, 88, 48, 84)
    Toggle(card, "bar", L("Fortschrittsbalken", "Progress bar"), card, 174, 48, 134)
    Toggle(card, "effects", L("Effekte", "Effects"), card, 310, 48, 80)

    local alliance = L("Allianz", "Alliance")
    Choice(card, "symbol", L("Motiv", "Artwork"), 1, {
        {"auto", id == "lust" and L("Auto · Design", "Auto · Theme") or L("Auto · Zauber", "Auto · Spell")},
        {"horde", "Horde"}, {"alliance", alliance}, {"neutral", "Neutral"}, {"spell", L("Zaubersymbol", "Spell icon")},
    })
    Choice(card, "sound", L("Klang", "Sound"), 2, {
        {"auto", id == "lust" and L("Auto · Design", "Auto · Theme") or "Auto · PI"},
        {"horde", "Horde"}, {"alliance", alliance}, {"lich", L("Lichkönig", "Lich King")},
        {"off", L("Aus", "Off")}, {"custom", L("Eigene Datei", "Custom file")},
    })
    Choice(card, "channel", L("Audiokanal", "Audio channel"), 3, {
        {"Master", L("Gesamt", "Master")}, {"SFX", L("Effekte", "Effects")},
        {"Dialog", "Dialog"}, {"Ambience", L("Umgebung", "Ambience")},
    })
    card.setScale = Slider(card, "scale", L("Größe", "Size"), 137, 60, 180, 100)
    card.setTransparency = Slider(card, "transparency", L("Transparenz", "Transparency"), 162, 0, 90, 0)
    SoundPath(card)
    card.hint = Text(card, nil, "muted")
    card.notice = Text(card, nil, "accent")
    cards[#cards + 1] = card
end

local instruction = Text(frame, nil, "text")
Card("lust", L("Kampfrausch", "Bloodlust"), 2825)
Card("pi", L("Seele der Macht", "Power Infusion"), 10060)

-- Reserve only the height that the current hint or conflict notice needs.
local function Paragraph(label, text, y)
    if not text or text == "" then label:Hide() return y end
    label:SetWidth(inner)
    label:SetWordWrap(true)
    label:SetPoint("TOPLEFT", inset, -y)
    label:SetText(text)
    label:Show()
    return y + math.ceil(label:GetStringHeight()) + 6
end

local function UpdateCard(card, combat)
    local id = card.id
    local db, testing = A.Get(id), A.IsTesting(id)
    card.test.caption:SetText(testing and L("Stopp", "Stop") or "Test")
    card.test:SetEnabled(testing or not combat)
    for key, check in pairs(card.checks) do check:SetChecked(db[key]) end
    for key, show in pairs(card.choices) do show(db[key]) end
    card.setScale(db.scale)
    card.setTransparency(db.transparency)
    local symbol = A.GetSymbol(id)
    local icon = card.crest
    if symbol == "spell" then
        icon:SetSize(30, 30)
        icon:SetBlendMode("BLEND")
        icon:SetVertexColor(1, 1, 1)
        icon:SetTexture(C_Spell.GetSpellTexture(card.spellID) or 134400)
        icon:SetTexCoord(.07, .93, .07, .93)
    else
        G.SetCrest(icon, symbol, 36)
    end

    local y, hint = 179
    card.line:SetShown(db.sound == "custom")
    if db.sound == "custom" then
        -- A running preview may refresh this page while a path is being typed.
        if not card.dirty and card.edit:GetText() ~= db.path then
            card.edit:SetText(db.path)
            card.edit:SetCursorPosition(0)
        end
        y = y + 31
        if card.invalid then
            hint = L("Der Pfad muss mit Interface\\ beginnen und auf .ogg oder .mp3 enden.",
                "Start the path with Interface\\ and end it with .ogg or .mp3.")
        else
            local file = id == "lust" and "Lust.ogg" or "PI.ogg"
            hint = L("Beispiel", "Example") .. "   Interface\\AddOns\\MySounds\\" .. file
        end
    elseif id == "pi" and db.sound == "auto" then
        hint = L("PI · Lichkönig. Test mit 10 Sek., im Kampf der ganze Ruf in 5 Sek.",
            "PI · Lich King. 10 sec preview, full voice line in 5 sec in combat.")
    elseif id == "pi" and db.sound ~= "off" then
        hint = L("Im Test hörst du den ganzen Ausschnitt, im Kampf die Kurzfassung (bis 5 Sek.).",
            "The test plays the full clip. In combat you hear the short version (up to 5 sec).")
    elseif id == "lust" and db.sound == "auto" then
        hint = L("Beim neutralen Design bestimmt deine Fraktion den Klang.",
            "With the neutral theme, your faction determines the sound.")
    end
    y = Paragraph(card.hint, hint, y)
    y = Paragraph(card.notice, A.GetNotice(id), y)
    card:SetHeight(y + 4)
    return y + 4
end

function A.RefreshUI()
    if not A.IsReady() or syncing then return end
    syncing = true
    local combat = InCombatLockdown()
    local help = combat and L("Du kannst die Vorschau nach dem Kampf starten.", "Preview is available after combat.")
        or L("Klicke auf „Test“ und ziehe die Vorschau an die gewünschte Stelle.",
            "Click Test and drag the preview to the position you want.")
    local y = Paragraph(instruction, help, 2) + 4
    for _, card in ipairs(cards) do
        card:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -y)
        y = y + UpdateCard(card, combat) + gap
    end
    local height = y - gap
    frame:SetHeight(height)
    if G.GetActiveTab() == "alerts" then G.SetPanelContentHeight(height) end
    syncing = false
end

frame:SetScript("OnEvent", A.RefreshUI)
frame:SetScript("OnShow", function(self)
    self:RegisterEvent("PLAYER_REGEN_DISABLED")
    self:RegisterEvent("PLAYER_REGEN_ENABLED")
    A.RefreshUI()
end)
frame:SetScript("OnHide", function(self)
    A.StopTests()
    self:UnregisterEvent("PLAYER_REGEN_DISABLED")
    self:UnregisterEvent("PLAYER_REGEN_ENABLED")
end)
G.RegisterOnDatabaseReady(A.RefreshUI)
G.RegisterOnActiveTabChanged(function(key) if key == "alerts" then A.RefreshUI() end end)
G.RegisterOnThemeChanged(A.RefreshUI)
