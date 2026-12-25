local addon, G = ...
local A = {}
G.Alerts = A

local german = G.GetLanguage() == "deDE"
local function L(de, en) return german and de or en end
local ids = { "lust", "pi" }
local previewSeconds = { lust = 40, pi = 15 }
local tests, audioError, visualError = {}, {}, {}
local ready, inWorld, pending = false, false, false
local driver = CreateFrame("Frame")
local root = "Interface\\AddOns\\" .. addon .. "\\Media\\Alerts\\"

local function Defaults(id)
    return {
        enabled = id == "lust", icon = true, timer = true, bar = id == "pi", effects = true,
        symbol = "auto", sound = "auto", channel = "Master", path = "", scale = 1,
        x = 0, y = id == "lust" and 200 or 84, transparency = 0,
    }
end

local choices = {
    symbol = { auto = true, alliance = true, horde = true, neutral = true, spell = true },
    sound = { auto = true, alliance = true, horde = true, lich = true, off = true, custom = true },
    channel = { Master = true, SFX = true, Ambience = true, Dialog = true },
}

local function Validate(key, v)
    if choices[key] then return choices[key][v] and v end
    if key == "path" then
        if type(v) ~= "string" then return end
        v = v:match("^%s*(.-)%s*$"):gsub("/", "\\")
        if v == "" then return v end
        local lower = v:lower()
        if #v > 260 or v:find("[%c|:]") or v:find("..", 1, true) or not lower:match("^interface\\.+")
            or not (lower:match("%.ogg$") or lower:match("%.mp3$")) then return end
        return v
    end
    if key == "x" or key == "y" or key == "scale" or key == "transparency" then
        if type(v) ~= "number" or v ~= v or math.abs(v) > 50000 then return end
        if key == "transparency" then return math.max(0, math.min(.9, math.floor(v * 20 + .5) / 20)) end
        if key == "scale" then return math.max(.6, math.min(1.8, math.floor(v * 20 + .5) / 20)) end
        return v
    end
    if type(v) == "boolean" then return v end
end

function A.IsReady() return ready end
function A.Get(id) return G.db.alerts[id] end
function A.GetSymbol(id)
    local key = A.Get(id).symbol
    if key ~= "auto" then return key end
    return id == "pi" and "spell" or G.GetActiveTheme()
end

local function Sound(id, preview)
    local db = A.Get(id)
    local key = db.sound
    if key == "off" then return end
    if key == "custom" then
        if db.path ~= "" then return db.path end
        return
    end
    if key == "auto" then
        key = id == "pi" and "lich" or G.GetActiveTheme()
        if key == "neutral" then
            local faction = UnitFactionGroup("player")
            if faction ~= "Alliance" and faction ~= "Horde" then return end
            key = faction:lower()
        end
    end
    -- WoW stops native aura sounds after five seconds. PI uses just the final call.
    local name = key == "lich" and "LichKing" or key == "alliance" and "Alliance" or "Horde"
    return root .. name .. (id == "pi" and not preview and "PI.ogg" or ".ogg")
end

local function PulseActive(id)
    if not (C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("GrimoirePulse")) then return false end
    local old
    if id == "lust" then old = _G.GrimoirePulseLustDB else old = _G.GrimoirePulsePIDB end
    return not old or old.enabled ~= false
end

local function Live(id)
    return inWorld and A.Get(id).enabled and not PulseActive(id)
end

function A.GetNotice(id)
    local db = A.Get(id)
    if audioError[id] then return audioError[id] end
    if db.sound == "custom" and db.path == "" then
        return L("Bitte gib den Pfad zur Sounddatei ein.", "Enter a sound file path.")
    end
    if db.enabled and PulseActive(id) then
        return L("GrimoirePulse ist noch aktiv. Deaktiviere es in WoW und lade die Oberfläche neu. Bis dahin läuft hier nur der Test.",
            "GrimoirePulse is active. Disable it in WoW and reload the UI. Only previews are available here until then.")
    end
    if db.enabled and visualError[id] then
        return L("Die Live-Anzeige benötigt die aktuelle WoW-Aurenfunktion.", "Live alerts require the current WoW aura API.")
    end
    if pending then return L("Änderungen werden nach dem Kampf übernommen.", "Changes apply after combat.") end
    if id == "pi" and db.sound == "custom" then
        return L("WoW spielt bei PI höchstens fünf Sekunden ab.", "WoW plays up to five seconds for Power Infusion.")
    end
end

local function Refresh()
    if ready and A.RefreshUI and G.GetActiveTab() == "alerts" then A.RefreshUI() end
end

local function Stop(handle)
    if handle then StopSound(handle, 120) end
end

local function Play(id, preview)
    local path = Sound(id, preview)
    audioError[id] = nil
    if not path then return end
    local ok, played, handle = pcall(PlaySoundFile, path, A.Get(id).channel)
    if ok and played then return handle end
    audioError[id] = L("Ton nicht verfügbar. Prüfe Datei und Audiokanal.", "Sound unavailable. Check the file and audio channel.")
end

local function StopTest(id)
    local test = tests[id]
    if not test then return end
    tests[id] = nil
    Stop(test.sound)
    test.host:SetScript("OnUpdate", nil)
    test.host:StopMovingOrSizing()
    test.host:Hide()
end

function A.StopTests()
    for _, id in ipairs(ids) do StopTest(id) end
end

function A.IsTesting(id) return tests[id] ~= nil end

function A.Test(id)
    if not ready or not previewSeconds[id] then return end
    if tests[id] then StopTest(id) Refresh() return end
    if InCombatLockdown() then return end
    -- Test frames are deliberately separate from Blizzard's live aura slots.
    A.StopTests()
    local test = A.Preview(id)
    tests[id] = test
    local duration, start = previewSeconds[id], GetTime()
    local function Tick()
        local remaining = duration - (GetTime() - start)
        if remaining <= 0 then StopTest(id) Refresh() return end
        A.TickPreview(test, remaining, duration)
    end
    Tick()
    test.host:Show()
    test.host:SetScript("OnUpdate", Tick)
    test.sound = Play(id, true)
    Refresh()
end

local piHandle, piPath, piChannel
local function UpdatePI()
    local path = Live("pi") and Sound("pi") or nil
    local channel = A.Get("pi").channel
    if piHandle and piPath == path and piChannel == channel then return end
    if piHandle then
        if not pcall(C_UnitAuras.RemoveAuraSound, piHandle) then return end
        piHandle, piPath, piChannel = nil, nil, nil
    end
    if not path then return end
    if C_UnitAuras and C_UnitAuras.AddAuraSound and Enum.UnitAuraSoundTrigger then
        local ok, handle = pcall(C_UnitAuras.AddAuraSound, Enum.UnitAuraSoundTrigger.Added, {
            unitToken = "player", spellID = 10060, outputChannel = channel, soundFileName = path,
        })
        if ok and type(handle) == "number" then
            piHandle, piPath, piChannel = handle, path, channel
            audioError.pi = nil
            return
        end
    end
    audioError.pi = L("WoW konnte den PI-Ton nicht registrieren.", "WoW could not register the Power Infusion sound.")
end

-- Only the public exhaustion debuffs drive the full-length audio, once on
-- application. The actual buff's remaining time belongs to the native slot.
local exhaustion = { 57724, 57723, 80354, 264689, 390435, 95809, 160455 }
local sated, watched, lustHandle
local function ReadExhaustion()
    local getAura = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID
    if not getAura then return end
    for _, spell in ipairs(exhaustion) do
        local ok, aura = pcall(getAura, spell)
        if not ok or (issecretvalue and issecretvalue(aura)) then return end
        if aura then return true end
    end
    return false
end

local function WatchLust()
    local enable = Live("lust") and Sound("lust") ~= nil
    if enable == watched then return end
    watched = enable
    if enable then
        sated = ReadExhaustion()
        driver:RegisterUnitEvent("UNIT_AURA", "player")
    else
        driver:UnregisterEvent("UNIT_AURA")
        Stop(lustHandle)
        lustHandle, sated = nil, nil
    end
end

local function OnAura(info)
    local present = ReadExhaustion()
    if present == nil then return end
    local fresh = sated == false and present
    sated = present
    if not fresh or not Live("lust") then return end
    if not (issecretvalue and issecretvalue(info)) and info then
        local full = info.isFullUpdate
        if not (issecretvalue and issecretvalue(full)) and full then return end
    end
    Stop(lustHandle)
    lustHandle = Play("lust")
end

local function Apply()
    if not ready then return end
    pending = InCombatLockdown() and true or false
    if not pending then
        WatchLust()
        UpdatePI()
        for _, id in ipairs(ids) do
            local ok, available = pcall(A.SyncLive, id, Live(id))
            visualError[id] = not (ok and available)
        end
    end
    Refresh()
end

function A.SetPosition(id, x, y)
    local db = A.Get(id)
    if not db or not Validate("x", x) or not Validate("y", y) then return end
    db.x, db.y = x, y
    if tests[id] then A.Preview(id) end
    Apply()
end

function A.Set(id, key, value)
    local db = A.Get(id)
    if not db or db[key] == nil then return false end
    value = Validate(key, value)
    if value == nil then return false end
    if db[key] == value then return true end
    db[key] = value
    local audio = key == "sound" or key == "channel" or key == "path"
    if audio then audioError[id] = nil end
    if tests[id] then
        A.Preview(id)
        if audio then
            Stop(tests[id].sound)
            tests[id].sound = Play(id, true)
        end
    end
    Apply()
    return true
end

function A.Reset(id)
    if not previewSeconds[id] then return end
    StopTest(id)
    G.db.alerts[id], audioError[id] = Defaults(id), nil
    Apply()
end

G.RegisterOnDatabaseReady(function()
    if type(G.db.alerts) ~= "table" then G.db.alerts = {} end
    for _, id in ipairs(ids) do
        local saved, db = G.db.alerts[id], Defaults(id)
        if type(saved) == "table" then
            for key in pairs(db) do
                local value = Validate(key, saved[key])
                if value ~= nil then db[key] = value end
            end
        end
        G.db.alerts[id] = db
    end
    ready = true
    G.RegisterOnThemeChanged(function()
        for _, id in ipairs(ids) do
            if tests[id] then A.Preview(id) end
        end
        Apply()
    end)
end)

for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD", "PLAYER_REGEN_DISABLED",
    "PLAYER_REGEN_ENABLED", "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED", "ADDON_LOADED" }) do
    driver:RegisterEvent(event)
end

driver:SetScript("OnEvent", function(_, event, unit, info)
    if not ready then return end
    if event == "UNIT_AURA" then
        if watched and inWorld and unit == "player" then OnAura(info) end
        return
    elseif event == "ADDON_LOADED" then
        if unit ~= "GrimoirePulse" or not inWorld then return end
    elseif event == "PLAYER_REGEN_DISABLED" then
        A.StopTests()
        Refresh()
        return
    elseif event == "PLAYER_REGEN_ENABLED" then
        if not pending then Refresh() return end
    elseif event == "PLAYER_ENTERING_WORLD" then
        inWorld = true
        if watched then sated = ReadExhaustion() end
    elseif event == "PLAYER_LEAVING_WORLD" then
        inWorld, sated = false, nil
        A.StopTests()
    else
        for _, id in ipairs(ids) do
            if tests[id] then A.Preview(id) end
        end
    end
    Apply()
end)
