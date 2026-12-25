local ADDON_NAME, G = ...

local selectedClassToken   -- z.B. "DEMONHUNTER"
local selectedSpecKey      -- z.B. "devourer"
local ownClassToken, ownSpecKey

-- Setzt die Auswahl zurück auf die aktuell gespielte Klasse/Spec.
local function ResetToOwnSpec()
    local _, classToken = UnitClass("player")
    ownClassToken = classToken
    ownSpecKey = G.GetOwnSpecKey()
    selectedClassToken = ownClassToken
    selectedSpecKey = ownSpecKey
end

function G.GetSelectedClass()
    return selectedClassToken
end

function G.GetSelectedSpec()
    return selectedSpecKey
end

function G.IsOwnSpecSelected()
    return selectedClassToken == ownClassToken and selectedSpecKey == ownSpecKey
end

function G.IsOwnClassSelected()
    return selectedClassToken == ownClassToken
end

local selectionChangedCallbacks = {}
function G.RegisterOnSelectionChanged(callback)
    table.insert(selectionChangedCallbacks, callback)
end
local function FireSelectionChanged(classToken, specKey)
    for _, callback in ipairs(selectionChangedCallbacks) do
        callback(classToken, specKey)
    end
end

function G.SetSelection(classToken, specKey)
    selectedClassToken = classToken
    selectedSpecKey = specKey
    G.ResetPageScroll()
    FireSelectionChanged(classToken, specKey)
    G.Reveal(G.content, .5, .15)
    if G.RefreshSelectorDropdowns then
        G.RefreshSelectorDropdowns()
    end
end

function G.ResetSelectionToOwnSpec()
    ResetToOwnSpec()
    FireSelectionChanged(selectedClassToken, selectedSpecKey)
    if G.RefreshSelectorDropdowns then
        G.RefreshSelectorDropdowns()
    end
end

-- Sichtbare Auswahl-Leiste oben im Guide-Tab.
local selectorBar = CreateFrame("Frame", "GrimoireSelectorBar", G.panel)
selectorBar:SetHeight(28)
selectorBar:SetPoint("TOPLEFT", G.panel, "TOPLEFT", G.PAGE_LEFT, 36 - G.PAGE_TOP)
selectorBar:SetPoint("RIGHT", G.panel, "RIGHT", -G.PAGE_RIGHT, 0)
G.selectorBar = selectorBar

local classDropdown = CreateFrame("DropdownButton", "GrimoireClassDropdown", selectorBar, "WowStyle1DropdownTemplate")
G.Dropdown(classDropdown)
classDropdown:SetPoint("LEFT", 0, 0)
classDropdown:SetSize(G.FIELD_WIDTH, 26)
G.classDropdown = classDropdown

local specDropdown = CreateFrame("DropdownButton", "GrimoireSpecDropdown", selectorBar, "WowStyle1DropdownTemplate")
G.Dropdown(specDropdown)
specDropdown:SetPoint("LEFT", classDropdown, "RIGHT", 10, 0)
specDropdown:SetPoint("RIGHT", selectorBar, "RIGHT", 0, 0)
specDropdown:SetHeight(26)
G.specDropdown = specDropdown

-- Sortierte Klassenliste (feste Reihenfolge statt zufälliger pairs()-Reihenfolge).
local CLASS_ORDER = G.FClassOrder

local function RefreshSelectorDropdowns()
    G.SetDropdownText(classDropdown, G.L(G.GetClassIconMarkup(selectedClassToken, 16) .. G.GetClassDisplayName(selectedClassToken)))
    local specName, specIcon = G.GetSpecInfo(selectedClassToken, selectedSpecKey)
    G.SetDropdownText(specDropdown, G.L(G.GetSpecIconMarkup(specIcon, 16) .. (specName or selectedSpecKey or "Spec")))

    classDropdown:SetupMenu(function(_, rootDescription)
        for _, classToken in ipairs(CLASS_ORDER) do
            rootDescription:CreateRadio(
                G.GetClassIconMarkup(classToken, 16) .. G.GetClassDisplayName(classToken),
                function() return selectedClassToken == classToken end,
                function()
                    local firstSpec = classToken == ownClassToken and G.GetOwnSpecKey() or G.SPEC_KEYS[classToken][1]
                    G.SetSelection(classToken, firstSpec)
                end
            )
        end
    end)

    specDropdown:SetupMenu(function(_, rootDescription)
        local specs = G.SPEC_KEYS[selectedClassToken] or {}
        for _, specKey in ipairs(specs) do
            local name, icon = G.GetSpecInfo(selectedClassToken, specKey)
            rootDescription:CreateRadio(
                G.GetSpecIconMarkup(icon, 16) .. (name or specKey),
                function() return selectedSpecKey == specKey end,
                function()
                    G.FSaveRole(selectedClassToken, specKey)
                    ownSpecKey = G.GetOwnSpecKey()
                    G.SetSelection(selectedClassToken, specKey)
                end
            )
        end
    end)
end
G.RefreshSelectorDropdowns = RefreshSelectorDropdowns

G.RegisterOnDatabaseReady(function()
    ResetToOwnSpec()
    RefreshSelectorDropdowns()
end)

local watcher = CreateFrame("Frame")
watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
for _,name in ipairs({"PLAYER_TALENT_UPDATE","ACTIVE_TALENT_GROUP_CHANGED"}) do
    if not C_EventUtils or not C_EventUtils.IsEventValid or C_EventUtils.IsEventValid(name) then
        pcall(watcher.RegisterEvent,watcher,name)
    end
end
watcher:SetScript("OnEvent", function(_, event)
    if not G.db then return end
    G.AttachToggle(CharacterFrame)
    if event == "PLAYER_ENTERING_WORLD" or ownSpecKey ~= G.GetOwnSpecKey() then
        G.ResetSelectionToOwnSpec()
    end
end)
