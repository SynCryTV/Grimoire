local ADDON_NAME, G = ...

-- Namespace-weite Konstanten
-- Alle Seiten teilen dieselbe logische Breite. Die Größe wird als Ganzes skaliert.
G.PANEL_WIDTH_DEFAULT = 450
G.PAGE_LEFT, G.PAGE_RIGHT = 22, 28
G.PAGE_WIDTH = G.PANEL_WIDTH_DEFAULT - G.PAGE_LEFT - G.PAGE_RIGHT
G.FIELD_WIDTH = (G.PAGE_WIDTH - 10) / 2
G.FIELD_RIGHT = G.FIELD_WIDTH + 10
G.PAGE_TOP = 166
G.PAGE_BOTTOM = 22

-- Rang-Farben (Wertepriorität-Rangliste UND Tooltip-Rang-Zahlen nutzen
-- dieselbe Tabelle, damit sie garantiert gleich aussehen).
G.RANK_COLORS = {
    { 1.00, 0.50, 0.00 }, -- 1: Orange
    { 0.64, 0.21, 0.93 }, -- 2: Lila
    { 1.00, 0.82, 0.00 }, -- 3: Gelb
    { 1.00, 1.00, 1.00 }, -- 4: Weiß
    { 0.60, 0.60, 0.60 }, -- 5: (fällt in der Praxis nie an, nur 4 Sekundärwerte)
}

local DB_DEFAULTS = {
    themeMode = "auto",
    uiScale = 1,
    uiTransparency = 0,
    showBagCounts = true,
    showLoginMessage = true,
    highlightToggleButtons = true,
    showMinimapButton = true,
    minimapButton = { angle = 225 },
    showDropAlerts = true,
}
G.UI = {}

local function ApplyDefaults(target, defaults)
    for key, value in pairs(defaults) do
        if target[key] == nil then
            if type(value) == "table" then
                target[key] = {}
                ApplyDefaults(target[key], value)
            else
                target[key] = value
            end
        elseif type(value) == "table" and type(target[key]) == "table" then
            ApplyDefaults(target[key], value)
        end
    end
end

local loader = CreateFrame("Frame")

G._onDatabaseReadyCallbacks = {}
function G.RegisterOnDatabaseReady(callback)
    table.insert(G._onDatabaseReadyCallbacks, callback)
end

loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, event, loadedAddon)
    if loadedAddon ~= ADDON_NAME then return end

    GrimoireForeverDB = GrimoireForeverDB or {}
    ApplyDefaults(GrimoireForeverDB, DB_DEFAULTS)
    G.db = GrimoireForeverDB

    GrimoireForeverCharDB = GrimoireForeverCharDB or {}
    G.charDB = GrimoireForeverCharDB

    for _, callback in ipairs(G._onDatabaseReadyCallbacks) do
        callback()
    end

    self:UnregisterEvent("ADDON_LOADED")
end)

function G.GetLanguage()
    -- Grimoire has a dedicated German locale. Every other WoW client locale
    -- deliberately falls back to English until it receives its own locale.
    return GetLocale() == "deDE" and "deDE" or "enUS"
end
