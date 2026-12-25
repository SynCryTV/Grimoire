local ADDON_NAME, G = ...

local TAB_KEY = "bisGear"

local bisGearFrame = CreateFrame("Frame", "GrimoireBisGearTab", G.content)
bisGearFrame:SetPoint("TOPLEFT", G.content, "TOPLEFT", 0, 0)
bisGearFrame:SetPoint("RIGHT", G.content, "RIGHT", 0, 0)
-- KEIN BOTTOM-Anchor ans Panel -- Höhe kommt aus dem Inhalt, siehe Layout()
-- weiter unten (gleiches Prinzip wie bei Content/Guide.lua).

-- ============================================================
-- Kanonische Slots: Deutsches Label + Blizzard-Inventory-Slot-ID
-- (für den Abgleich mit dem eigenen ausgerüsteten Item).
-- ============================================================
local CANONICAL_SLOTS = {
    { key = "head",     label = "Kopf",           invSlot = INVSLOT_HEAD },
    { key = "neck",     label = "Hals",           invSlot = INVSLOT_NECK },
    { key = "shoulder", label = "Schultern",      invSlot = INVSLOT_SHOULDER },
    { key = "back",     label = "Rücken",         invSlot = INVSLOT_BACK },
    { key = "chest",    label = "Brust",          invSlot = INVSLOT_CHEST },
    { key = "wrist",    label = "Handgelenke",    invSlot = INVSLOT_WRIST },
    { key = "hands",    label = "Hände",          invSlot = INVSLOT_HAND },
    { key = "waist",    label = "Taille",         invSlot = INVSLOT_WAIST },
    { key = "legs",     label = "Beine",          invSlot = INVSLOT_LEGS },
    { key = "feet",     label = "Füße",           invSlot = INVSLOT_FEET },
    { key = "ring1",    label = "Ring 1",         invSlot = INVSLOT_FINGER1 or 11, pairedSlot = INVSLOT_FINGER2 or 12 },
    { key = "ring2",    label = "Ring 2",         invSlot = INVSLOT_FINGER2 or 12, pairedSlot = INVSLOT_FINGER1 or 11 },
    { key = "mainhand", label = "Waffe",          invSlot = INVSLOT_MAINHAND or 16, pairedSlot = INVSLOT_OFFHAND or 17 },
    { key = "offhand",  label = "Nebenhand",      invSlot = INVSLOT_OFFHAND or 17, pairedSlot = INVSLOT_MAINHAND or 16 },
    { key = "trinket1", label = "Schmuckstück 1", invSlot = INVSLOT_TRINKET1 or 13, pairedSlot = INVSLOT_TRINKET2 or 14 },
    { key = "trinket2", label = "Schmuckstück 2", invSlot = INVSLOT_TRINKET2 or 14, pairedSlot = INVSLOT_TRINKET1 or 13 },
}
local SLOT_INFO, SLOT_BY_ID = {}, {}
for _, s in ipairs(CANONICAL_SLOTS) do
    SLOT_INFO[s.key] = s
    if s.invSlot then SLOT_BY_ID[s.invSlot] = s end
end

-- Wowhead und Icy-Veins liefern das slot-Feld als englisches Klartextwort,
-- aber mit unterschiedlicher Wortwahl je Quelle ("Head" vs. "Helm", "Belt"
-- vs. "Waist" usw.). "Ring"/"Trinket" bewusst nicht hier -- die kommen pro
-- Liste zweimal vor und brauchen einen Zähler statt eines festen Mappings,
-- siehe ResolveSlotKey().
local RAW_SLOT_TO_KEY = {
    ["finger1"] = "ring1", ["finger2"] = "ring2",
    ["weapon"] = "mainhand", ["main hand"] = "mainhand", ["mainhand"] = "mainhand",
    ["weapon (2h)"] = "mainhand", ["2-hand"] = "mainhand", ["weapons (1h)"] = "mainhand",
    ["offhand"] = "offhand", ["off hand"] = "offhand", ["shield"] = "offhand",
    ["head"] = "head", ["helm"] = "head",
    ["neck"] = "neck",
    ["shoulders"] = "shoulder", ["shoulder"] = "shoulder",
    ["cloak"] = "back", ["back"] = "back",
    ["chest"] = "chest",
    ["wrist"] = "wrist", ["bracers"] = "wrist",
    ["gloves"] = "hands", ["hands"] = "hands",
    ["belt"] = "waist", ["waist"] = "waist",
    ["legs"] = "legs",
    ["boots"] = "feet", ["feet"] = "feet",
}

-- KeystoneLoot liefert Item-IDs ohne ausgeschriebenen Inventarslot. Der
-- WoW-Client kennt den Slot aber direkt über die Item-Metadaten.
local KEYSTONE_EQUIPLOC_TO_KEY = {
    INVTYPE_HEAD = "head", INVTYPE_NECK = "neck", INVTYPE_SHOULDER = "shoulder",
    INVTYPE_CLOAK = "back", INVTYPE_CHEST = "chest", INVTYPE_ROBE = "chest",
    INVTYPE_WRIST = "wrist", INVTYPE_HAND = "hands", INVTYPE_WAIST = "waist",
    INVTYPE_LEGS = "legs", INVTYPE_FEET = "feet",
    INVTYPE_2HWEAPON = "mainhand", INVTYPE_WEAPONMAINHAND = "mainhand",
    INVTYPE_HOLDABLE = "offhand", INVTYPE_SHIELD = "offhand", INVTYPE_WEAPONOFFHAND = "offhand",
    INVTYPE_RANGED = "mainhand", INVTYPE_RANGEDRIGHT = "mainhand", INVTYPE_THROWN = "mainhand",
}

-- Löst das rohe slot-Feld (Wowhead/Icy-Veins) in einen kanonischen Key auf.
-- counters zählt "Ring"/"Trinket" hoch (pro Liste 2x vorhanden, z.B. auch
-- "Trinket (Raw Damage)" bei Wowhead -- daher Teilstring-Match "^ring"/
-- "^trinket" statt exaktem Vergleich).
local function ResolveSlotKey(rawSlot, counters, index)
    local lower = (rawSlot or ""):lower():match("^%s*(.-)%s*$")
    if lower:find("^ring") or lower == "invtype_finger" or lower == "finger" then
        counters.ring = (counters.ring or 0) + 1
        return counters.ring == 1 and "ring1" or "ring2"
    end
    if lower:find("^trinket") or lower == "invtype_trinket" then
        counters.trinket = (counters.trinket or 0) + 1
        return counters.trinket == 1 and "trinket1" or "trinket2"
    end
    -- Neue Bezeichnungen als eigene Empfehlung anzeigen, statt sie zu verlieren.
    return RAW_SLOT_TO_KEY[lower] or ("additional-" .. index)
end

-- Wowhead nennt beim Frost-DK beide Hände nur "Weapon". Die Hand nur
-- auflösen, wenn beide IDs zusammen als explizites Waffenpaar vorliegen.
-- Ein- und Zweihand-Alternativen (Braumeister, Überleben) bleiben getrennt
-- von dieser Zuordnung.
local function ResolveWeaponPair(slots, classToken, specKey)
    local first, second
    for _, slot in ipairs(slots) do
        if slot.slot == "Weapon" then
            if second then return end
            if first then second = slot else first = slot end
        elseif slot.key == "mainhand" or slot.key == "offhand" then
            return
        end
    end
    if not second then return end

    local classData = GrimoireMurlokGearData and GrimoireMurlokGearData[classToken]
    local spec = classData and classData[specKey]
    local main, off
    for _, slot in ipairs(spec and spec.bisGear or {}) do
        if slot.slot == "Main Hand" then main = slot.item and slot.item.itemId end
        if slot.slot == "Off Hand" then off = slot.item and slot.item.itemId end
    end
    if first.item.itemId == main and second.item.itemId == off then
        second.key = "offhand"
    elseif first.item.itemId == off and second.item.itemId == main then
        first.key = "offhand"
    end
end

-- ============================================================
-- Quellen: jede liefert data[classToken][specKey].bisGear (Rohform je nach
-- Quelle unterschiedlich, siehe oben) -- normalize() bringt alle auf
-- dieselbe Form: { {key, item={itemId,name}, source?}, ... }
-- Reihenfolge hier = Dropdown-Reihenfolge = Wowhead zuerst (Standard),
-- dann Murlok (Mythic+), dann Icy Veins.
-- ============================================================
local function FindReferenceItemSource(classToken, specKey, itemID)
    -- Die Murlok- und KeystoneLoot-Importe enthalten keine Fundorte. Bereits
    -- geladene Guide-Daten kennen sie jedoch für viele derselben Item-IDs.
    -- Das ist ein reiner Tabellenabgleich, ohne UI-/Abenteuerführer-Aufruf.
    local function FindInSpecData(specData)
        for _, context in ipairs(specData and specData.bisGear or {}) do
            for _, slot in ipairs(context.slots or {}) do
                local item = slot.item
                if item and item.itemId == itemID and slot.source and slot.source ~= "" then
                    return slot.source
                end
            end
        end
        return nil
    end

    for _, dataRoot in ipairs({ GrimoireGearData, GrimoireIcyVeinsData }) do
        local source = FindInSpecData(dataRoot and dataRoot[classToken] and dataRoot[classToken][specKey])
        if source then return source end
    end

    -- Einige Gegenst\u00e4nde stehen nur in der Empfehlung einer anderen Spec.
    -- Der Fundort selbst ist aber identisch, deshalb ist das ein sinnvoller
    -- zweiter, weiterhin rein statischer Abgleich.
    for _, dataRoot in ipairs({ GrimoireGearData, GrimoireIcyVeinsData }) do
        for _, classData in pairs(dataRoot or {}) do
            for _, specData in pairs(classData) do
                local source = FindInSpecData(specData)
                if source then return source end
            end
        end
    end
    return nil
end

local SOURCES = {
    {
        key = "wowhead", label = "Wowhead",
        getRaw = function(classToken, specKey)
            local d = GrimoireGearData and GrimoireGearData[classToken] and GrimoireGearData[classToken][specKey]
            return d and d.bisGear
        end,
        normalize = function(rawSlots, classToken, specKey)
            local counters, out = {}, {}
            for index, s in ipairs(rawSlots) do
                if s.item and s.item.itemId then
                    local key = ResolveSlotKey(s.slot, counters, index)
                    table.insert(out, { key = key, slot = s.slot, item = s.item, source = s.source })
                end
            end
            ResolveWeaponPair(out, classToken, specKey)
            return out
        end,
    },
    {
        key = "murlok", label = "Murlok (" .. G.L("Mythisch+") .. ")",
        getRaw = function(classToken, specKey)
            local d = GrimoireMurlokGearData and GrimoireMurlokGearData[classToken] and GrimoireMurlokGearData[classToken][specKey]
            -- Die BiS-Ansicht arbeitet bei jeder Quelle mit Kontextlisten.
            -- Murlok liefert genau einen Kontext, also hier in dieselbe
            -- gemeinsame Form einpacken statt eine nackte Slotliste
            -- zurückzugeben.
            return d and d.bisGear and {
                { label = "Mythic+", slots = d.bisGear },
            }
        end,
        normalize = function(rawSlots, classToken, specKey)
            local counters, out = {}, {}
            for index, s in ipairs(rawSlots) do
                if s.item and s.item.itemId then
                    local key = ResolveSlotKey(s.slot, counters, index)
                    table.insert(out, {
                        key = key,
                        item = s.item,
                        source = FindReferenceItemSource(classToken, specKey, s.item and s.item.itemId) or s.source,
                        provider = "Murlok",
                    })
                end
            end
            return out
        end,
    },
    {
        key = "keystoneloot", label = "KeystoneLoot",
        getRaw = function(classToken, specKey)
            local d = GrimoireKeystoneLootData and GrimoireKeystoneLootData[classToken] and GrimoireKeystoneLootData[classToken][specKey]
            return d and d.lists
        end,
        normalize = function(rawEntries, classToken, specKey)
            local counters, out = {}, {}
            for index, entry in ipairs(rawEntries or {}) do
                local itemID = entry.itemId
                local equipLoc = itemID and select(4, C_Item.GetItemInfoInstant(itemID))
                -- KeystoneLoot liefert keine Slot-Bezeichnung und seine
                -- Import-Reihenfolge ist je nach Spec nicht stabil. Deshalb
                -- wird jeder Eintrag über den tatsächlichen WoW-Itemtyp
                -- zugeordnet, statt über seine Position in der API-Liste.
                local key = equipLoc and KEYSTONE_EQUIPLOC_TO_KEY[equipLoc]
                if equipLoc == "INVTYPE_FINGER" then
                    counters.ring = (counters.ring or 0) + 1
                    key = counters.ring == 1 and "ring1" or "ring2"
                elseif equipLoc == "INVTYPE_TRINKET" then
                    counters.trinket = (counters.trinket or 0) + 1
                    key = counters.trinket == 1 and "trinket1" or "trinket2"
                elseif equipLoc == "INVTYPE_WEAPON"
                    or (equipLoc == "INVTYPE_2HWEAPON" and classToken == "WARRIOR" and specKey == "fury")
                then
                    -- Furor kann auch zwei Zweihandwaffen tragen.
                    counters.weapon = (counters.weapon or 0) + 1
                    key = counters.weapon == 1 and "mainhand" or "offhand"
                end
                -- Selbst wenn ein neuer/einmaliger EquipLoc-Typ noch nicht
                -- bekannt ist, darf der API-Eintrag nicht verschwinden.
                key = key or ("additional-" .. tostring(index))
                if itemID then
                    table.insert(out, {
                        key = key,
                        item = { itemId = itemID, name = "Item " .. tostring(itemID) },
                        source = FindReferenceItemSource(classToken, specKey, itemID) or "KeystoneLoot",
                        provider = "KeystoneLoot",
                        tier = entry.tier,
                        gems = entry.gems,
                        enchant = entry.enchant,
                        socketCount = entry.gems and #entry.gems or 0,
                    })
                end
            end
            return out
        end,
    },
    {
        key = "icyveins", label = "Icy Veins",
        getRaw = function(classToken, specKey)
            local d = GrimoireIcyVeinsData and GrimoireIcyVeinsData[classToken] and GrimoireIcyVeinsData[classToken][specKey]
            return d and d.bisGear
        end,
        normalize = function(rawSlots)
            local counters, out = {}, {}
            for index, s in ipairs(rawSlots) do
                if s.item and s.item.itemId then
                    local key = ResolveSlotKey(s.slot, counters, index)
                    table.insert(out, { key = key, item = s.item, source = s.source })
                end
            end
            return out
        end,
    },
}
local SOURCE_BY_KEY = {}
for _, src in ipairs(SOURCES) do SOURCE_BY_KEY[src.key] = src end

-- ============================================================
-- BiS-Quellen-Navigation
-- Linksklick auf ein BiS-Item versucht die Quelle im Abenteuerführer
-- zu finden und öffnet direkt die passende Instanz / den Boss.
-- Welt-Wegpunkte können über SOURCE_WAYPOINTS ergänzt werden.
-- ============================================================

local SOURCE_WAYPOINTS = {
    -- Beispiel für spätere Weltquellen:
    -- ["name der quelle"] = { mapID = 1234, x = 0.50, y = 0.50, label = "Quelle" },
}

local navToast
local navToastText
local navToastGeneration = 0

local function EnsureNavToast()
    if navToast then return end

    navToast = CreateFrame("Frame", nil, G.panel, "BackdropTemplate")
    navToast:SetSize(270, 34)
    navToast:SetPoint("BOTTOM", G.panel, "BOTTOM", 0, 18)
    navToast:SetFrameStrata("DIALOG")
    navToast:SetFrameLevel(G.panel:GetFrameLevel() + 30)
    G.Skin(navToast, "card")
    navToast:SetAlpha(0)
    navToast:Hide()

    navToastText = G.Label(navToast, "GameFontHighlightSmall")
    navToastText:SetPoint("LEFT", navToast, "LEFT", 10, 0)
    navToastText:SetPoint("RIGHT", navToast, "RIGHT", -10, 0)
    navToastText:SetJustifyH("CENTER")
    navToastText:SetWordWrap(true)
    G.Tint(navToastText, "text")
end

local function ShowNavToast(message)
    EnsureNavToast()
    navToastGeneration = navToastGeneration + 1
    local generation = navToastGeneration

    navToastText:SetText(message or "")
    navToast:SetHeight(math.max(34, navToastText:GetStringHeight() + 16))
    navToast:SetAlpha(0)
    navToast:Show()

    if G.SoftAlpha then
        G.SoftAlpha(navToast, 1, 0.15)
    else
        navToast:SetAlpha(1)
    end

    C_Timer.After(2.2, function()
        if generation ~= navToastGeneration then return end
        if G.SoftHide then
            G.SoftHide(navToast, 0.20)
        else
            navToast:Hide()
        end
    end)
end

local function NormalizeSourceName(value)
    if not value then return "" end
    value = value:lower()
    value = value:gsub("|c%x%x%x%x%x%x%x%x", "")
    value = value:gsub("|r", "")
    value = value:gsub("[%p%c]", " ")
    value = value:gsub("%s+", " ")
    value = value:match("^%s*(.-)%s*$") or value
    return value
end

local function NamesMatch(a, b)
    a = NormalizeSourceName(a)
    b = NormalizeSourceName(b)

    if a == "" or b == "" then return false end
    if a == b then return true end

    -- Quellen enthalten gelegentlich Zusätze. Nur längere Namen als
    -- Teiltreffer zulassen, damit kurze Bossnamen keine Fehlmatches erzeugen.
    if #a >= 6 and b:find(a, 1, true) then return true end
    if #b >= 6 and a:find(b, 1, true) then return true end
    return false
end

local SOURCE_NAME_ALIASES_DE = {
    -- Midnight / aktueller deutscher Client
    ["voidscar arena"] = "Arena der Leerennarbe",
}

local function GetLocalizedSourceAlias(sourceName)
    local normalized = NormalizeSourceName(sourceName)
    return GetLocale() == "deDE" and SOURCE_NAME_ALIASES_DE[normalized] or sourceName
end

-- Nur den Anzeigetext übersetzen. Die Originalbezeichnung bleibt als
-- Suchbegriff fürs Abenteuerhandbuch erhalten, auch bei zusammengesetzten Quellen.
local SOURCE_TERMS_DE = {
    { "Crafted by ", "" }, { "Crafting Blacksmithing", "Schmiedekunst" },
    { "Blacksmithing", "Schmiedekunst" }, { "Leatherworking", "Lederverarbeitung" },
    { "Tailoring", "Schneiderei" }, { "Inscription", "Inschriftenkunde" },
    { "Jewelcrafting", "Juwelierskunst" }, { "Crafting/Misc", "Herstellung / Sonstiges" },
    { "Crafting", "Herstellung" }, { "Crafted", "Hergestellt" },
    { "The Great Vault", "Große Schatzkammer" }, { "Vault", "Schatzkammer" },
    { "Mythic%+", "Mythisch+" }, { "Voidscar Arena", "Arena der Leerennarbe" },
    { "Ruby Life Pools", "Rubinlebensbecken" }, { "King's Rest", "Königsruh" },
    { "Temple of Sethraliss", "Tempel von Sethraliss" },
    { "Tier token from ", "Setmarke · " }, { "Tier Set", "Klassenset" },
    { "BoE Trash Drop", "Beim Anlegen gebundene Gegnerbeute" },
    { "Trash Drop", "Gegnerbeute" }, { " with Catalyst", " + Katalysator" },
    { "^Catalyst .- from ", "Katalysator · " }, { "^Catalyst from ", "Katalysator · " },
    { "^Catalyst the (.+) %a+$", "Katalysator · %1" }, { "Catalyst", "Katalysator" },
    { " and ", " und " }, { " or ", " oder " }, { " by ", " · " },
}

function G.GearSourceLabel(source)
    if not source or source == "" then return "" end
    local text = source:gsub("%s*|%s*", " · "):gsub("%s*%( see note %)", "")
    if G.GetLanguage() == "deDE" then
        for _, term in ipairs(SOURCE_TERMS_DE) do
            text = text:gsub(term[1], term[2])
        end
    end
    return text
end

local function ContextLabel(label)
    if label == "Raid" then return G.L("Schlachtzug") end
    if label == "Overall" then return G.L("Gesamt") end
    if label == "Mythic+" then return G.L("Mythisch+") end
    return G.L(label)
end

local function OpenEncounterJournalResult(result, searchedItemID)
    if not result or not result.instanceID then return false end

    if EncounterJournal_LoadUI and not EncounterJournal then
        EncounterJournal_LoadUI()
    end

    if not EncounterJournal or not EncounterJournal_OpenJournal then
        return false
    end

    -- Das ist Blizzards eigener Weg, den auch die Suchergebnisse im
    -- Abenteuerführer verwenden:
    -- Instanz -> Encounter/Boss -> bei itemID/lootID automatisch Beute-Tab.
    --
    -- Der sechste Parameter muss nur non-nil sein, damit OpenJournal()
    -- den Loot-Tab anklickt. Wenn wir einen echten searchLootID haben,
    -- geben wir diesen weiter; sonst die gesuchte Item-ID.
    local lootMarker = result.searchLootID or searchedItemID

    EncounterJournal_OpenJournal(
        result.difficultyID,
        result.instanceID,
        result.encounterID,
        nil, -- sectionID
        nil, -- creatureID
        lootMarker
    )

    return true
end

local function ExtractItemIDFromLink(link)
    if not link then return nil end
    local itemID = link:match("item:(%d+)")
    return itemID and tonumber(itemID) or nil
end

local journalSearchActive = false
local function FinishJournalSearch()
    journalSearchActive = false
    if EJ_EndSearch then
        EJ_EndSearch()
    elseif EJ_ClearSearch then
        EJ_ClearSearch()
    end
end

local function RunJournalSearch(searchText, callback)
    if not searchText or searchText == "" or not callback then
        callback({})
        return
    end

    if not EJ_SetSearch or not EJ_GetNumSearchResults or not EJ_GetSearchResult then
        callback({})
        return
    end

    if EncounterJournal_LoadUI and not EncounterJournal then
        EncounterJournal_LoadUI()
    end

    if EJ_ClearSearch then
        EJ_ClearSearch()
    end

    local generation = navToastGeneration
    EJ_SetSearch(searchText)
    journalSearchActive = true

    local attempts = 0
    local MAX_ATTEMPTS = 30

    local function CheckResults()
        -- Eine neuere Navigation kann bereits eine andere EJ-Suche nutzen.
        if generation ~= navToastGeneration then return end
        attempts = attempts + 1

        local results = {}
        local count = EJ_GetNumSearchResults() or 0

        for i = 1, count do
            local id, resultType, difficultyID, instanceID, encounterID, itemLink =
                EJ_GetSearchResult(i)

            results[#results + 1] = {
                id = id,
                resultType = resultType,
                difficultyID = difficultyID,
                instanceID = instanceID,
                encounterID = encounterID,
                itemLink = itemLink,
            }
        end

        local finished = not EJ_IsSearchFinished or EJ_IsSearchFinished()

        if finished or attempts >= MAX_ATTEMPTS then
            FinishJournalSearch()
            callback(results)
            return
        end

        C_Timer.After(0.08, CheckResults)
    end

    C_Timer.After(0.05, CheckResults)
end

local function FindEncounterJournalSourceByItemID(itemID, callback)
    if not itemID or not callback then
        if callback then callback(nil) end
        return
    end

    local item = Item:CreateFromItemID(itemID)
    local generation = navToastGeneration

    item:ContinueOnItemLoad(function()
        if generation ~= navToastGeneration then return end
        local localizedName = item:GetItemName()
        if not localizedName or localizedName == "" then
            callback(nil)
            return
        end

        RunJournalSearch(localizedName, function(results)
            for _, searchResult in ipairs(results) do
                -- 0 = Item/Loot in Blizzards Encounter-Journal-Suche.
                if searchResult.resultType == 0 and searchResult.instanceID then
                    -- In Blizzards eigenem UI ist "id" hier die Loot-ID.
                    -- Darüber erhalten wir zuverlässig die echte Item-ID,
                    -- selbst wenn der Item-Link noch nicht gecacht ist.
                    local lootInfo
                    if C_EncounterJournal and C_EncounterJournal.GetLootInfo then
                        lootInfo = C_EncounterJournal.GetLootInfo(searchResult.id)
                    end

                    local resultItemID = lootInfo and lootInfo.itemID

                    if not resultItemID then
                        resultItemID = ExtractItemIDFromLink(searchResult.itemLink)
                    end

                    if resultItemID == itemID then
                        -- Wichtig:
                        -- Bei einem Item-Suchergebnis benutzen wir für den Boss
                        -- bevorzugt die encounterID aus dem Loot-Datensatz selbst.
                        -- Genau dieser Datensatz gehört zu searchResult.id (Loot-ID).
                        -- Dadurch stammen Beute-Tab UND Boss aus derselben Quelle.
                        local lootEncounterID = lootInfo and lootInfo.encounterID
                        local resolvedEncounterID = lootEncounterID or searchResult.encounterID

                        callback({
                            instanceID = searchResult.instanceID,
                            encounterID = resolvedEncounterID,
                            difficultyID = searchResult.difficultyID,
                            searchLootID = searchResult.id,
                            instanceName = EJ_GetInstanceInfo
                                and select(1, EJ_GetInstanceInfo(searchResult.instanceID)),
                            encounterName = resolvedEncounterID
                                and EJ_GetEncounterInfo
                                and select(1, EJ_GetEncounterInfo(resolvedEncounterID)),
                        })
                        return
                    end
                end
            end

            callback(nil)
        end)
    end)
end

local function FindInstanceByLocalizedSource(sourceName, callback)
    if not sourceName or sourceName == "" then
        callback(nil)
        return
    end

    local localizedSource = GetLocalizedSourceAlias(sourceName)

    RunJournalSearch(localizedSource, function(results)
        -- 4 = Instance in Blizzards Encounter-Journal-Suche.
        for _, searchResult in ipairs(results) do
            if searchResult.resultType == 4 then
                local instanceID = searchResult.id or searchResult.instanceID

                if instanceID then
                    callback({
                        instanceID = instanceID,
                        difficultyID = searchResult.difficultyID,
                        instanceName = EJ_GetInstanceInfo
                            and select(1, EJ_GetInstanceInfo(instanceID)),
                    })
                    return
                end
            end
        end

        -- Falls die Suche statt eines Instance-Resultats direkt einen
        -- Encounter liefert, können wir auch daraus die Instanz nehmen.
        for _, searchResult in ipairs(results) do
            if searchResult.instanceID then
                callback({
                    instanceID = searchResult.instanceID,
                    encounterID = searchResult.encounterID,
                    difficultyID = searchResult.difficultyID,
                    instanceName = EJ_GetInstanceInfo
                        and select(1, EJ_GetInstanceInfo(searchResult.instanceID)),
                    encounterName = searchResult.encounterID
                        and EJ_GetEncounterInfo
                        and select(1, EJ_GetEncounterInfo(searchResult.encounterID)),
                })
                return
            end
        end

        callback(nil)
    end)
end

local function TrySetSourceWaypoint(sourceName)
    local waypoint = SOURCE_WAYPOINTS[NormalizeSourceName(sourceName)]
    if not waypoint then return false end
    if not C_Map or not C_Map.SetUserWaypoint or not UiMapPoint then return false end

    local point = UiMapPoint.CreateFromCoordinates(waypoint.mapID, waypoint.x, waypoint.y)
    if not point then return false end

    C_Map.SetUserWaypoint(point)

    if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
        C_SuperTrack.SetSuperTrackedUserWaypoint(true)
    end

    if OpenWorldMap then
        OpenWorldMap(waypoint.mapID)
    elseif ToggleWorldMap then
        ToggleWorldMap()
    end

    return true
end

local function NavigateToBisSource(itemID, sourceName)
    if journalSearchActive then FinishJournalSearch() end
    if not itemID then
        ShowNavToast(G.L("Für dieses Item fehlt die Item-ID."))
        return
    end

    local normalized = NormalizeSourceName(sourceName)
    if normalized:find("craft", 1, true)
        or normalized:find("herstellung", 1, true)
        or normalized:find("crafted", 1, true)
    then
        ShowNavToast(G.L("Quelle: Herstellung"))
        return
    end

    if sourceName and TrySetSourceWaypoint(sourceName) then
        ShowNavToast(G.L("Kartenmarker gesetzt: ") .. G.GearSourceLabel(sourceName))
        return
    end

    ShowNavToast(G.L("Quelle wird gesucht …"))

    -- Weg 1: Item-ID -> lokaler deutscher Itemname -> EJ-Lootsuche.
    FindEncounterJournalSourceByItemID(itemID, function(result)
        if result and OpenEncounterJournalResult(result, itemID) then
            if result.encounterID then
                ShowNavToast(G.L(
                    "Beute geöffnet: "
                    .. (result.encounterName or result.instanceName or "Boss")
                ))
            else
                ShowNavToast(G.L(
                    "Beute geöffnet: "
                    .. (result.instanceName or "Dungeon/Raid")
                ))
            end
            return
        end

        -- Weg 2: einzelne neue/noch nicht sauber indexierte Items.
        -- Dann über die Quelle zur Instanz navigieren.
        FindInstanceByLocalizedSource(sourceName, function(sourceResult)
            if sourceResult and OpenEncounterJournalResult(sourceResult, itemID) then
                ShowNavToast(G.L(
                    "Instanz/Beute geöffnet: "
                    .. (sourceResult.instanceName or (sourceName and G.GearSourceLabel(sourceName)) or "Dungeon/Raid")
                ))
                return
            end

            if sourceName and sourceName ~= "" then
                ShowNavToast(G.L("Keine automatische Navigation: ") .. G.GearSourceLabel(sourceName))
            else
                ShowNavToast(G.L("Keine Dungeon-/Raidquelle gefunden."))
            end
        end)
    end)
end

-- ============================================================
-- UI-Grundgerüst (Muster wie StatPriority.lua/StatTargets.lua)
-- ============================================================
local DD_HEIGHT = 24
local DD_GAP = 6
local ROW_HEIGHT = 38
local ICON_SIZE = 26

local BIS_ALERT_SOUNDS = {
    {
        key = "epic",
        label = "Epische Beute",
        getKit = function()
            return SOUNDKIT and (SOUNDKIT.UI_EPICLOOT_TOAST or SOUNDKIT.READY_CHECK)
        end,
    },
    {
        key = "ready",
        label = "Bereitschaftscheck",
        getKit = function()
            return SOUNDKIT and SOUNDKIT.READY_CHECK
        end,
    },
    {
        key = "raid",
        label = "Raid-Warnung",
        getKit = function()
            return SOUNDKIT and SOUNDKIT.RAID_WARNING
        end,
    },
    {
        key = "boss",
        label = "Boss-Warnung",
        getKit = function()
            return SOUNDKIT and SOUNDKIT.RAID_BOSS_EMOTE_WARNING
        end,
    },
    {
        key = "alarm1",
        label = "Alarm 1",
        getKit = function()
            return SOUNDKIT and SOUNDKIT.ALARM_CLOCK_WARNING_1
        end,
    },
    {
        key = "alarm2",
        label = "Alarm 2",
        getKit = function()
            return SOUNDKIT and SOUNDKIT.ALARM_CLOCK_WARNING_2
        end,
    },
    {
        key = "alarm3",
        label = "Alarm 3",
        getKit = function()
            return SOUNDKIT and SOUNDKIT.ALARM_CLOCK_WARNING_3
        end,
    },
    {
        key = "quest",
        label = "Quest abgeschlossen",
        getKit = function()
            return SOUNDKIT and (SOUNDKIT.UI_AUTO_QUEST_COMPLETE or SOUNDKIT.IG_QUEST_LIST_COMPLETE)
        end,
    },
    {
        key = "lfgreward",
        label = "Dungeon-Belohnung",
        getKit = function()
            return SOUNDKIT and SOUNDKIT.LFG_REWARDS
        end,
    },
    {
        key = "rolecheck",
        label = "Rollenauswahl",
        getKit = function()
            return SOUNDKIT and SOUNDKIT.LFG_ROLE_CHECK
        end,
    },
    {
        key = "pvpqueue",
        label = "PvP-Warteschlange",
        getKit = function()
            return SOUNDKIT and (SOUNDKIT.PVP_THROUGH_QUEUE or SOUNDKIT.PVP_ENTER_QUEUE)
        end,
    },
    {
        key = "bnet",
        label = "Battle.net Hinweis",
        getKit = function()
            return SOUNDKIT and SOUNDKIT.UI_BNET_TOAST
        end,
    },
    {
        key = "whisper",
        label = "Flüstern",
        getKit = function()
            return SOUNDKIT and SOUNDKIT.TELL_MESSAGE
        end,
    },
    {
        key = "mapping",
        label = "Karten-Ping",
        getKit = function()
            return SOUNDKIT and SOUNDKIT.MAP_PING
        end,
    },
    {
        key = "achievement",
        label = "Erfolg-Fenster",
        getKit = function()
            return SOUNDKIT and SOUNDKIT.ACHIEVEMENT_MENU_OPEN
        end,
    },
    {
        key = "auction",
        label = "Auktionshaus",
        getKit = function()
            return SOUNDKIT and SOUNDKIT.AUCTION_WINDOW_OPEN
        end,
    },
    {
        key = "power",
        label = "Power-Aura",
        getKit = function()
            return SOUNDKIT and SOUNDKIT.UI_POWER_AURA_GENERIC
        end,
    },
    {
        key = "lootcoin",
        label = "Loot / Münzen",
        getKit = function()
            return SOUNDKIT and SOUNDKIT.LOOT_WINDOW_COIN_SOUND
        end,
    },
    {
        key = "click",
        label = "Dezenter UI-Klick",
        getKit = function()
            return SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON
        end,
    },
}

local BIS_ALERT_SOUND_BY_KEY = {}
for _, def in ipairs(BIS_ALERT_SOUNDS) do
    BIS_ALERT_SOUND_BY_KEY[def.key] = def
end

local trackedBisItemIDs = {}

local function PlayBisAlertSound()
    if not G.db or not G.db.bisDropAlert then return end

    local soundKey = G.db.bisDropAlert.sound or "pvpqueue"
    local def = BIS_ALERT_SOUND_BY_KEY[soundKey] or BIS_ALERT_SOUND_BY_KEY.pvpqueue
    local kit = def and def.getKit and def.getKit()

    if kit then
        PlaySound(kit, "Master")
    end
end

local function PreviewBisAlertSound(soundKey)
    local def = BIS_ALERT_SOUND_BY_KEY[soundKey]
    local kit = def and def.getKit and def.getKit()

    if kit then
        PlaySound(kit, "Master")
    end
end

-- Gemeinsame Bedienelemente der beiden Beutelisten.
function G.GearCaption(parent, key, role)
    local text = G.Label(parent, "GameFontHighlight")
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)
    text:SetText(G.L(key))
    G.Tint(text, role or "text")
    return text
end

function G.GearCheckbox(parent, name, key, width)
    local check = CreateFrame("CheckButton", name, parent, "UICheckButtonTemplate")
    check:SetSize(26, 26)
    -- Die Beschriftung reagiert genauso wie das Häkchen.
    check:SetHitRectInsets(0, 26 - width, 0, 0)
    local label = G.GearCaption(check, key)
    label:SetPoint("LEFT", check, "RIGHT", 1, 0)
    label:SetWidth(width - 27)
    check.label = label
    return check, label
end

function G.GearOptions(parent, name, key, leftInset, extraHeight)
    local card = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    card:SetPoint("TOPLEFT", 0, -50)
    card:SetPoint("TOPRIGHT", 0, -50)
    card:SetHeight(32)
    G.Skin(card, "card")

    local button = CreateFrame("Button", name, card)
    button:SetPoint("TOPLEFT", leftInset, -2)
    button:SetPoint("TOPRIGHT", -32, -2)
    button:SetHeight(28)
    local hover = button:CreateTexture(nil, "BACKGROUND")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1)
    G.Tint(hover, "accent")
    G.SoftHighlight(button, hover, 0, .10)
    local symbol = G.GearCaption(button, "+", "accent")
    symbol:SetPoint("LEFT", 7, 0)
    local title = G.GearCaption(button, key, "accent")
    title:SetPoint("LEFT", 24, 0)

    local help = CreateFrame("Frame", nil, card)
    help:SetSize(28, 28)
    help:SetPoint("TOPRIGHT", -2, -2)
    help:EnableMouse(true)
    local helpText = G.GearCaption(help, "?", "accent")
    helpText:SetPoint("CENTER")
    helpText:SetAlpha(.8)

    local body = CreateFrame("Frame", nil, card)
    body:SetPoint("TOPLEFT", 0, -32)
    body:SetPoint("TOPRIGHT", 0, -32)
    body:SetHeight(extraHeight)
    body:Hide()
    local rule = body:CreateTexture(nil, "BORDER")
    rule:SetPoint("TOPLEFT", 8, 0)
    rule:SetPoint("TOPRIGHT", -8, 0)
    rule:SetHeight(1)
    rule:SetColorTexture(1, 1, 1)
    G.Tint(rule, "edge", .55)

    card:SetClipsChildren(true)
    local expanded, amount = false, 0
    button:SetScript("OnClick", function()
        expanded = not expanded
        symbol:SetText(expanded and "−" or "+")
        G.Fold(card, amount, expanded and 1 or 0, function(fraction)
            amount = fraction
            body:SetShown(fraction > 0)
            body:SetAlpha(fraction)
            card:SetHeight(32 + math.floor(extraHeight * fraction + .5))
            if card.onToggle then card.onToggle() end
        end)
    end)
    function card:ControlsHeight()
        return 50 + self:GetHeight()
    end
    card.body, card.button, card.title = body, button, title
    card.help, card.helpText = help, helpText
    return card
end

local sourceLabel = G.GearCaption(bisGearFrame, "Datenquelle", "accent")
sourceLabel:SetPoint("TOPLEFT", 3, 0)
local contextLabel = G.GearCaption(bisGearFrame, "Bereich", "accent")
contextLabel:SetPoint("TOPLEFT", G.FIELD_RIGHT + 3, 0)

local sourceDropdown = CreateFrame("DropdownButton", "GrimoireBisGearSourceDD", bisGearFrame, "WowStyle1DropdownTemplate")
G.Dropdown(sourceDropdown)
sourceDropdown:SetPoint("TOPLEFT", 0, -18)
sourceDropdown:SetSize(G.FIELD_WIDTH, DD_HEIGHT)

local contextDropdown = CreateFrame("DropdownButton", "GrimoireBisGearContextDD", bisGearFrame, "WowStyle1DropdownTemplate")
G.Dropdown(contextDropdown)
contextDropdown:SetPoint("TOPLEFT", G.FIELD_RIGHT, -18)
contextDropdown:SetPoint("TOPRIGHT", 0, -18)
contextDropdown:SetHeight(DD_HEIGHT)
contextDropdown:Hide()

local alerts = G.GearOptions(bisGearFrame, "GrimoireBisAlertOptions", "Alarmoptionen", G.FIELD_RIGHT, 66)
local alertCheckbox, alertLabel = G.GearCheckbox(alerts, "GrimoireBisDropAlertEnabled", "Liste überwachen", G.FIELD_WIDTH)
alertCheckbox:SetPoint("TOPLEFT", 5, -3)
local alertHelp, alertHelpText = alerts.help, alerts.helpText
alertHelp:SetScript("OnEnter", function(self)
    alertHelpText:SetAlpha(1)

    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(G.L("BiS-Drop-Warnung"))
    GameTooltip:AddLine(G.L(" "))
    GameTooltip:AddLine(G.L(
        "Überwacht die gewählte BiS-Liste und Unterkategorie für deine aktive Spezialisierung."),
        1, 1, 1,
        true
    )
    GameTooltip:AddLine(G.L(" "))
    GameTooltip:AddLine(G.L(
        "Es kann immer nur eine BiS-Liste gleichzeitig überwacht werden."),
        0.82, 0.82, 0.82,
        true
    )
    GameTooltip:AddLine(G.L(
        "Aktivierst du den Haken bei einer anderen Liste, wird die vorherige automatisch deaktiviert."),
        0.82, 0.82, 0.82,
        true
    )
    GameTooltip:AddLine(G.L(" "))
    GameTooltip:AddLine(G.L(
        "Eigene Drops: Sound, wenn du selbst eines deiner BiS-Items erhältst."),
        0.45, 0.85, 1.0,
        true
    )
    GameTooltip:AddLine(G.L(
        "Drops anderer: Sound, wenn ein Gruppen- oder Raidmitglied eines deiner BiS-Items erhält."),
        0.45, 0.85, 1.0,
        true
    )
    GameTooltip:AddLine(G.L(" "))
    GameTooltip:AddLine(G.L(
        "Den Warnton kannst du im Dropdown auswählen und direkt vorhören."),
        1.0, 0.82, 0.0,
        true
    )
    GameTooltip:Show()
end)

alertHelp:SetScript("OnLeave", function()
    alertHelpText:SetAlpha(.8)
    GameTooltip:Hide()
end)

local soundLabel = G.GearCaption(alerts.body, "Warnton", "muted")
soundLabel:SetPoint("TOPLEFT", 10, -12)
local soundDropdown = CreateFrame("DropdownButton", "GrimoireBisDropSoundDD", alerts.body, "WowStyle1DropdownTemplate")
G.Dropdown(soundDropdown)
soundDropdown:SetPoint("TOPLEFT", 94, -7)
soundDropdown:SetPoint("TOPRIGHT", -8, -7)
soundDropdown:SetHeight(DD_HEIGHT)

local ownDropCheckbox, ownDropLabel = G.GearCheckbox(alerts.body, "GrimoireBisDropAlertOwn", "Eigene Drops", 166)
ownDropCheckbox:SetPoint("TOPLEFT", 5, -35)
local othersDropCheckbox, othersDropLabel = G.GearCheckbox(alerts.body, "GrimoireBisDropAlertOthers", "Drops anderer", 166)
othersDropCheckbox:SetPoint("TOPLEFT", 178, -35)

local rows = {}

local fallbackText = G.Label(bisGearFrame, "GameFontHighlightSmall")
fallbackText:SetJustifyH("LEFT")
G.Tint(fallbackText, "muted")
fallbackText:Hide()

local selectedSourceKey = SOURCES[1].key -- Wowhead ist Standard
local selectedContext = "Overall"

local function SaveBisGearView()
    if not G.db then return end
    G.db.bisGearView = G.db.bisGearView or {}
    G.db.bisGearView.sourceKey = selectedSourceKey
    G.db.bisGearView.context = selectedContext
end

local function FindContextEntryByLabel(raw, label)
    if not raw then return nil end
    for _, entry in ipairs(raw) do
        if entry.label == label then
            return entry
        end
    end
    return nil
end

local function ViewingActiveList()
    local _, classToken = UnitClass("player")
    local specKey = G.GetOwnSpecKey()
    if not specKey or classToken ~= G.GetSelectedClass() or specKey ~= G.GetSelectedSpec() then return false end
    local raw = SOURCE_BY_KEY[selectedSourceKey].getRaw(classToken, specKey)
    return FindContextEntryByLabel(raw, selectedContext) ~= nil
end

local function RebuildTrackedBisItems()
    wipe(trackedBisItemIDs)

    if not G.db or not G.db.bisDropAlert or not G.db.bisDropAlert.enabled then
        return
    end

    local _, classToken = UnitClass("player")
    local specKey = G.GetOwnSpecKey()
    if not classToken or not specKey then return end

    -- Wichtig: Überwacht wird NICHT automatisch die gerade sichtbare Liste,
    -- sondern ausschließlich die explizit angehakte Quelle + Unterkategorie.
    local cfg = G.db.bisDropAlert
    local source = SOURCE_BY_KEY[cfg.sourceKey or "wowhead"]
    if not source then return end

    local raw = source.getRaw(classToken, specKey)
    if not raw or #raw == 0 then return end

    local contextEntry = FindContextEntryByLabel(raw, cfg.context or "Overall")
    if not contextEntry then
        return
    end

    -- Die Warnung braucht nur die IDs, keine Anzeige-Slots oder Item-Metadaten.
    for _, entry in ipairs(contextEntry.slots or {}) do
        local itemID = entry.itemId or (entry.item and entry.item.itemId)
        if itemID then
            trackedBisItemIDs[itemID] = true
        end
    end
end

local function EscapePattern(textValue)
    return (textValue:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1"))
end

local function FormatToLootPattern(formatString)
    if not formatString or formatString == "" then return nil end

    -- Format-Platzhalter vor dem Escapen sichern.
    local value = formatString
    value = value:gsub("%%(%d+)%$s", "__GRIM_S__")
    value = value:gsub("%%(%d+)%$d", "__GRIM_D__")
    value = value:gsub("%%s", "__GRIM_S__")
    value = value:gsub("%%d", "__GRIM_D__")

    value = EscapePattern(value)
    value = value:gsub("__GRIM_S__", ".-")
    value = value:gsub("__GRIM_D__", "%%d+")

    return "^" .. value .. "$"
end

local SELF_LOOT_PATTERNS = {}
for _, globalName in ipairs({
    "LOOT_ITEM_SELF",
    "LOOT_ITEM_SELF_MULTIPLE",
    "LOOT_ITEM_PUSHED_SELF",
    "LOOT_ITEM_PUSHED_SELF_MULTIPLE",
}) do
    local fmt = _G[globalName]
    local pattern = FormatToLootPattern(fmt)
    if pattern then
        SELF_LOOT_PATTERNS[#SELF_LOOT_PATTERNS + 1] = pattern
    end
end

local function IsSelfLootMessage(message)
    for _, pattern in ipairs(SELF_LOOT_PATTERNS) do
        if message:match(pattern) then
            return true
        end
    end
    return false
end

local function GetLootedItemID(message)
    if not message then return nil end

    -- Sprachunabhängig: Item-ID direkt aus dem Hyperlink lesen.
    local itemID = message:match("|Hitem:(%d+)")
    return itemID and tonumber(itemID) or nil
end

local function HandleLootMessage(message)
    if not G.db or not G.db.bisDropAlert then return end
    if issecretvalue and issecretvalue(message) then return end

    local cfg = G.db.bisDropAlert
    if not cfg.enabled then return end

    local itemID = GetLootedItemID(message)
    if not itemID or not trackedBisItemIDs[itemID] then return end

    local isSelf = IsSelfLootMessage(message)

    if isSelf then
        if cfg.ownDrops then
            PlayBisAlertSound()
        end
    else
        -- Fremde Drops nur berücksichtigen, wenn man tatsächlich in einer
        -- Gruppe/Raid ist, damit keine zufälligen Lootmeldungen stören.
        if cfg.otherDrops and IsInGroup() then
            PlayBisAlertSound()
        end
    end
end

local function SyncAlertControls()
    if not G.db or not G.db.bisDropAlert then return end

    local cfg = G.db.bisDropAlert

    -- Der Haken gilt nur für GENAU die aktuell sichtbare Quelle +
    -- Unterkategorie. Andere Listen bleiben sichtbar, aber unangehakt.
    local isOwnSpec = ViewingActiveList()
    local currentListIsTracked =
        isOwnSpec and cfg.enabled == true
        and cfg.sourceKey == selectedSourceKey
        and cfg.context == selectedContext

    alertLabel:SetAlpha(isOwnSpec and 1 or 0.55)
    ownDropLabel:SetAlpha(currentListIsTracked and 1 or 0.55)
    othersDropLabel:SetAlpha(currentListIsTracked and 1 or 0.55)
    alertCheckbox:SetEnabled(isOwnSpec)
    alertCheckbox:SetChecked(currentListIsTracked)
    ownDropCheckbox:SetChecked(cfg.ownDrops ~= false)
    othersDropCheckbox:SetChecked(cfg.otherDrops == true)

    local soundDef = BIS_ALERT_SOUND_BY_KEY[cfg.sound or "pvpqueue"] or BIS_ALERT_SOUND_BY_KEY.pvpqueue
    G.SetDropdownText(soundDropdown, G.L(soundDef and soundDef.label or "Epische Beute"))

    soundDropdown:SetupMenu(function(_, rootDescription)
        for _, def in ipairs(BIS_ALERT_SOUNDS) do
            local kit = def.getKit and def.getKit()
            if kit then
                rootDescription:CreateRadio(
                    G.L(def.label),
                    function()
                        return (G.db.bisDropAlert.sound or "pvpqueue") == def.key
                    end,
                    function()
                        G.db.bisDropAlert.sound = def.key
                        G.SetDropdownText(soundDropdown, G.L(def.label))

                        -- Vorhören direkt bei Auswahl.
                        PreviewBisAlertSound(def.key)
                    end
                )
            end
        end
    end)

    soundDropdown:SetEnabled(currentListIsTracked)
    ownDropCheckbox:SetEnabled(currentListIsTracked)
    othersDropCheckbox:SetEnabled(currentListIsTracked)
end

-- Auch beim Browsen anderer Specs kann sich die aktive Spezialisierung ändern.
local lootEventFrame = CreateFrame("Frame")
lootEventFrame:RegisterEvent("CHAT_MSG_LOOT")
lootEventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
lootEventFrame:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")
lootEventFrame:SetScript("OnEvent", function(_, event, arg)
    if event == "CHAT_MSG_LOOT" then
        HandleLootMessage(arg)
    elseif event == "PLAYER_ENTERING_WORLD" or arg == "player" then
        RebuildTrackedBisItems()
        SyncAlertControls()
    end
end)

alertCheckbox:SetScript("OnClick", function(self)
    if not G.db or not G.db.bisDropAlert or not ViewingActiveList() then return end

    local cfg = G.db.bisDropAlert

    if self:GetChecked() then
        -- Exklusiv: Diese Liste wird die EINZIGE überwachte Liste.
        -- Ein vorheriger Haken bei Wowhead/Murlok/Icy verschwindet damit
        -- automatisch, weil sourceKey/context überschrieben werden.
        cfg.enabled = true
        cfg.sourceKey = selectedSourceKey
        cfg.context = selectedContext
    else
        -- Nur deaktivieren, wenn gerade die tatsächlich überwachte Liste
        -- abgewählt wurde.
        if cfg.sourceKey == selectedSourceKey and cfg.context == selectedContext then
            cfg.enabled = false
        end
    end

    RebuildTrackedBisItems()
    SyncAlertControls()
end)

ownDropCheckbox:SetScript("OnClick", function(self)
    if not G.db or not G.db.bisDropAlert then return end
    G.db.bisDropAlert.ownDrops = self:GetChecked() and true or false
end)

othersDropCheckbox:SetScript("OnClick", function(self)
    if not G.db or not G.db.bisDropAlert then return end
    G.db.bisDropAlert.otherDrops = self:GetChecked() and true or false
end)

-- Ein Basiseintrag kann eine andere Qualität und Gegenstandsstufe haben
-- als die angelegte M+-Version. Beide Listen verwenden denselben echten Slot.
local function MatchSlot(slot, itemID)
    if not slot or not itemID then return nil end
    local current = GetInventoryItemID("player", slot)
    if issecretvalue and issecretvalue(current) then return nil end
    if current == itemID then return slot end
end

local function EquippedSlot(row)
    local def = row.slotDef
    if def.invSlot then
        local slot = MatchSlot(def.invSlot, row.itemId)
        if slot or row.requireExactSlot then return slot end
        return MatchSlot(def.pairedSlot, row.itemId)
    end

    -- KeystoneLoot kann vor dem Laden des Itemtyps ohne Slot ankommen.
    -- Nur echte Ausrüstungsplätze prüfen. Zwei Exemplare derselben Waffe
    -- müssen auch ohne Typdaten zwei getrennte Inventarplätze belegen.
    local remaining = row.unknownIndex or 1
    for _, candidate in ipairs(CANONICAL_SLOTS) do
        if MatchSlot(candidate.invSlot, row.itemId) then
            remaining = remaining - 1
            if remaining == 0 then return candidate.invSlot end
        end
    end
end

function G.UpdateGearEquipped(row)
    local slot = EquippedSlot(row)
    if row.unknownIndex then
        row.slotText:SetText(G.L(slot and SLOT_BY_ID[slot].label or "Weitere Empfehlung"))
    end
    row.ownedHighlight:SetShown(slot ~= nil)
    row.equippedMark:SetShown(slot ~= nil)
    local quality = slot and GetInventoryItemQuality and GetInventoryItemQuality("player", slot)
    if issecretvalue and issecretvalue(quality) then quality = nil end
    local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    if color and color.r and color.g and color.b then
        G.ItemInk(row.nameText, color.r, color.g, color.b)
    elseif row.baseItem then
        local r, g, b = row.baseItem:GetItemQualityColor()
        if type(r) == "table" then r, g, b = r.r, r.g, r.b end
        if type(r) == "number" and type(g) == "number" and type(b) == "number" then
            G.ItemInk(row.nameText, r, g, b)
        else
            row.nameText:SetTextColor(1, 1, 1)
        end
    else
        row.nameText:SetTextColor(1, 1, 1)
    end
    return slot
end

function G.ShowGearTooltip(row)
    local slot = G.UpdateGearEquipped(row)
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    if slot and GameTooltip:SetInventoryItem("player", slot) ~= false then
        GameTooltip:AddLine(G.L("Ausgerüstet"), 0.6, 1, 0.65)
    else
        GameTooltip:SetItemByID(row.itemId)
    end
end

function G.ObserveGearChanges(frame, gearRows)
    frame:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
    frame:SetScript("OnEvent", function(_, _, changedSlot)
        for _, row in ipairs(gearRows) do
            local def = row.slotDef
            if row:IsShown() and (def.invSlot == changedSlot or def.pairedSlot == changedSlot
                or (not def.invSlot and SLOT_BY_ID[changedSlot])) then
                if GameTooltip:IsOwned(row) then
                    row:GetScript("OnEnter")(row)
                else
                    G.UpdateGearEquipped(row)
                end
            end
        end
    end)
end
G.ObserveGearChanges(bisGearFrame, rows)

-- Beide Beutelisten verwenden dieselbe Fassung und Schriftlinie. Nur bei
-- der ersten Anlage einer Zeile zeichnen, danach wechseln allein die Daten.
function G.StyleGearRow(row, index, rightInset, decorative)
    local stripe = row:CreateTexture(nil, "BACKGROUND", nil, -2)
    stripe:SetAllPoints()
    stripe:SetColorTexture(1, 1, 1)
    G.Tint(stripe, "header", index % 2 == 0 and .44 or .08)

    local hover = row:CreateTexture(nil, "BACKGROUND", nil, -1)
    hover:SetAllPoints()
    hover:SetColorTexture(1, .82, .51)
    G.SoftHighlight(row, hover, 0, .09)

    local line = row:CreateTexture(nil, "BORDER")
    line:SetPoint("BOTTOMLEFT")
    line:SetPoint("BOTTOMRIGHT")
    line:SetHeight(1)
    line:SetColorTexture(1, 1, 1)
    G.Tint(line, "edge", .16)

    row.ownedHighlight = row:CreateTexture(nil, "BORDER")
    row.ownedHighlight:SetPoint("TOPLEFT", 0, -3)
    row.ownedHighlight:SetPoint("BOTTOMLEFT", 0, 3)
    row.ownedHighlight:SetWidth(2)
    row.ownedHighlight:SetColorTexture(.93, .73, .37, .88)
    row.ownedHighlight:Hide()

    local icon = CreateFrame("Frame", nil, row)
    icon:SetSize(ICON_SIZE, ICON_SIZE)
    icon:SetPoint("LEFT", 7, 0)
    local rim = icon:CreateTexture(nil, "BACKGROUND")
    rim:SetPoint("TOPLEFT", -2, 2)
    rim:SetPoint("BOTTOMRIGHT", 2, -2)
    rim:SetTexture("Interface\\Buttons\\WHITE8x8")
    rim:SetGradient("VERTICAL", CreateColor(.32, .23, .14), CreateColor(.62, .49, .31))
    local inset = icon:CreateTexture(nil, "BORDER")
    inset:SetPoint("TOPLEFT", -1, 1)
    inset:SetPoint("BOTTOMRIGHT", 1, -1)
    inset:SetColorTexture(.045, .032, .025)
    row.icon = icon:CreateTexture(nil, "ARTWORK")
    row.icon:SetAllPoints()
    row.icon:SetTexCoord(.065, .935, .065, .935)
    if not decorative then row.equippedMark = G.CreateEquippedMark(icon) end
    row.iconFrame = icon

    local nameText = G.Label(row, "GameFontNormal", 14)
    nameText:SetPoint("TOPLEFT", icon, "TOPRIGHT", 9, 2)
    nameText:SetPoint("TOPRIGHT", row, "TOPRIGHT", -rightInset, -4)
    nameText:SetJustifyH("LEFT")
    nameText:SetWordWrap(false)
    row.nameText = nameText
end

local function CreateRow(i)
    local row = CreateFrame("Button", nil, bisGearFrame)
    row:SetHeight(ROW_HEIGHT)
    row:SetScript("OnEnter", function(self)
        if not self.itemId then return end
        G.ShowGearTooltip(self)
        if self.sourceLabel ~= "" then
            GameTooltip:AddLine(self.sourceLabel, 0.7, 0.82, 1, true)
        end
        GameTooltip:AddLine(G.L("Linksklick: Quelle anzeigen"), 1.0, 0.82, 0.0)
        GameTooltip:AddLine(G.L("Rechtsklick: Anprobe"), 0.8, 0.8, 0.8)
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", GameTooltip_Hide)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:SetScript("OnClick", function(self, button)
        if button == "LeftButton" then
            NavigateToBisSource(self.itemId, self.sourceName)
        elseif button == "RightButton" and self.itemId then
            DressUpItemLink("item:" .. tostring(self.itemId))
        end
    end)

    G.StyleGearRow(row, i, 6)
    local slotText = G.Label(row, "GameFontHighlightSmall")
    slotText:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 9, -1)
    slotText:SetJustifyH("LEFT")
    slotText:SetWordWrap(false)
    G.Tint(slotText, "accent")
    row.slotText = slotText

    local sourceText = G.Label(row, "GameFontDisableSmall")
    sourceText:SetPoint("BOTTOMLEFT", slotText, "BOTTOMRIGHT", 12, 0)
    sourceText:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -6, 4)
    sourceText:SetJustifyH("LEFT")
    sourceText:SetWordWrap(false)
    G.Tint(sourceText, "muted")
    row.sourceText = sourceText

    row:Hide()
    rows[i] = row
    return row
end

-- Nur bei Refresh(), wenn dieser Tab gerade aktiv ist, die Panel-Höhe
-- anfassen -- sonst würde ein Guide-Tab-Refresh im Hintergrund (z.B. durch
-- Live-Stat-Events) das Panel verstellen, während BiS-Gear sichtbar ist,
-- und umgekehrt. G.GetActiveTab() existiert bereits (siehe StatTargets.lua).
local function ReportContentHeight(height, folding)
    if G.SetPanelContentHeight and G.GetActiveTab and G.GetActiveTab() == TAB_KEY then
        G.SetPanelContentHeight(height, folding)
    end
end

local listHeight = 0
local function Layout(height, folding)
    listHeight = height
    local total = alerts:ControlsHeight() + DD_GAP + listHeight
    bisGearFrame:SetHeight(total)
    ReportContentHeight(total, folding)
end

local function ShowFallback(text)
    SyncAlertControls()
    for _, row in ipairs(rows) do row:Hide() end
    fallbackText:ClearAllPoints()
    fallbackText:SetPoint("TOPLEFT", alerts, "BOTTOMLEFT", 0, -DD_GAP)
    fallbackText:SetPoint("RIGHT", bisGearFrame, "RIGHT", 0, 0)
    fallbackText:SetText(G.L(text))
    fallbackText:Show()
    Layout((fallbackText:GetStringHeight() or 14) + 6)
end

local function GetContextOptions(source, classToken, specKey)
    local raw = source.getRaw(classToken, specKey)
    if not raw then return nil end
    local options = {}
    for _, entry in ipairs(raw) do
        table.insert(options, entry.label)
    end
    return options, raw
end

local function SourceLabel(entry)
    local text = G.GearSourceLabel(entry.source)
    if entry.socketCount and entry.socketCount > 0 then
        local sockets = entry.socketCount == 1 and G.L("Sockel") or string.format(G.L("%d Sockel"), entry.socketCount)
        text = text .. " · " .. sockets
    end
    if entry.enchant and entry.enchant > 0 then
        text = text .. " · " .. G.L("Verzaubert")
    end
    return text
end

local viewGeneration = 0
local function RenderSlots(normalizedSlots)
    local generation = viewGeneration
    fallbackText:Hide()

    -- Feste Slot-Reihenfolge, aber keine Einträge verwerfen: KeystoneLoot
    -- kann mehrere sinnvolle Alternativen für denselben Slot liefern.
    local byKey = {}
    for _, entry in ipairs(normalizedSlots) do
        byKey[entry.key] = byKey[entry.key] or {}
        table.insert(byKey[entry.key], entry)
    end

    local i, unknownCounts = 0, {}
    local function RenderItem(entry, slotDef, label, alternative)
        local itemID = entry.item and entry.item.itemId
        if not itemID then return end
        i = i + 1
        local row = rows[i] or CreateRow(i)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", alerts, "BOTTOMLEFT", alternative and 16 or 0, -(DD_GAP + (i - 1) * ROW_HEIGHT))
        row:SetPoint("RIGHT", bisGearFrame, "RIGHT", 0, 0)
        row.itemId = itemID
        row.slotDef = slotDef
        row.requireExactSlot, row.unknownIndex = false, nil
        local other = SLOT_BY_ID[slotDef.pairedSlot]
        if other then
            -- Dieselbe Empfehlung in beiden Händen braucht zwei echte Waffen.
            for _, paired in ipairs(byKey[other.key] or {}) do
                if paired.item and paired.item.itemId == itemID then
                    row.requireExactSlot = true
                    break
                end
            end
        elseif not slotDef.invSlot then
            unknownCounts[itemID] = (unknownCounts[itemID] or 0) + 1
            row.unknownIndex = unknownCounts[itemID]
        end
        row.sourceName = entry.source
        row.sourceLabel = SourceLabel(entry)
        row.sourceText:SetText(row.sourceLabel)
        row.slotText:SetText(G.L(label))
        row.slotText:SetAlpha(alternative and 0.78 or 1)
        row.icon:SetTexture(134400)
        local fallback = entry.item.name or ("Item " .. tostring(itemID))
        row.nameText:SetText(fallback)
        row.baseItem = nil
        G.UpdateGearEquipped(row)
        local item = Item:CreateFromItemID(itemID)
        item:ContinueOnItemLoad(function()
            if generation ~= viewGeneration or row.itemId ~= itemID then return end
            row.icon:SetTexture(item:GetItemIcon() or 134400)
            row.nameText:SetText(item:GetItemName() or fallback)
            row.baseItem = item
            G.UpdateGearEquipped(row)
        end)
        row:Show()
    end

    -- Alternativen erhalten jeweils eine eigene, eingerückte Zeile mit
    -- vollem Fundort, Anprobe und eigenem Ausrüstungsstatus.
    for _, slotDef in ipairs(CANONICAL_SLOTS) do
        for index, entry in ipairs(byKey[slotDef.key] or {}) do
            RenderItem(entry, slotDef, index == 1 and slotDef.label or "Alternative", index > 1)
        end
    end
    for _, entry in ipairs(normalizedSlots) do
        if not SLOT_INFO[entry.key] then
            RenderItem(entry, {}, "Weitere Empfehlung")
        end
    end
    for j = i + 1, #rows do
        rows[j]:Hide()
    end

    Layout(i * ROW_HEIGHT)
end

local function Refresh()
    viewGeneration = viewGeneration + 1
    fallbackText:Hide()
    contextDropdown:Hide()
    contextLabel:Hide()

    local classToken = G.GetSelectedClass()
    local specKey = G.GetSelectedSpec()

    G.SetDropdownText(sourceDropdown, G.L(SOURCE_BY_KEY[selectedSourceKey].label))
    sourceDropdown:SetupMenu(function(_, rootDescription)
        for _, src in ipairs(SOURCES) do
            rootDescription:CreateRadio(G.L(src.label),
                function() return selectedSourceKey == src.key end,
                function()
                    selectedSourceKey = src.key
                    selectedContext = nil -- Kontext-Optionen unterscheiden sich je Quelle
                    SaveBisGearView()

                    -- Nur Ansicht wechseln. Die überwachte Sound-Liste
                    -- bleibt unverändert, bis der Nutzer den Haken setzt.
                    Refresh()
                end)
        end
    end)

    local source = SOURCE_BY_KEY[selectedSourceKey]
    local contextOptions, raw = GetContextOptions(source, classToken, specKey)

    if not contextOptions or #contextOptions == 0 then
        ShowFallback(G.L("Keine BiS-Daten für diese Spezialisierung verfügbar."))
        return
    end

    local found = false
    for _, c in ipairs(contextOptions) do
        if c == selectedContext then found = true break end
    end
    if not found then selectedContext = contextOptions[1] end
    SaveBisGearView()

    contextLabel:Show()
    contextDropdown:SetEnabled(#contextOptions > 1)
    G.SetDropdownText(contextDropdown, ContextLabel(selectedContext))
    if #contextOptions > 1 then
        contextDropdown:SetupMenu(function(_, rootDescription)
            for _, c in ipairs(contextOptions) do
                rootDescription:CreateRadio(ContextLabel(c),
                    function() return selectedContext == c end,
                    function()
                        -- Nur sichtbare Unterkategorie wechseln.
                        -- Die aktive Sound-Überwachung wird erst durch den
                        -- Haken "Diese Liste überwachen" geändert.
                        selectedContext = c
                        SaveBisGearView()
                        Refresh()
                    end)
            end
        end)
    end
    contextDropdown:Show()

    local contextEntry = FindContextEntryByLabel(raw, selectedContext)
    if not contextEntry then
        ShowFallback(G.L("Keine BiS-Daten für diese Auswahl verfügbar."))
        return
    end

    local normalizedSlots = source.normalize(contextEntry.slots, classToken, specKey)

    SyncAlertControls()
    RenderSlots(normalizedSlots)
end

alerts.onToggle = function() Layout(listHeight, true) end
G.RegisterTabContent(TAB_KEY, bisGearFrame)
-- KEIN G.SetActiveTab() hier -- der Standard-Tab beim Öffnen wird von
-- Content/Guide.lua gesetzt.

-- Tab war evtl. im Hintergrund und der Guard in ReportContentHeight() hat
-- G.SetPanelContentHeight() deshalb übersprungen -- beim Aktivwerden einmal
-- nachholen, damit die Panel-Höhe wieder zum tatsächlich sichtbaren Inhalt passt.
if G.RegisterOnActiveTabChanged then
    G.RegisterOnActiveTabChanged(function(tabKey)
        if tabKey == TAB_KEY then
            Refresh()
        end
    end)
end

G.RegisterOnDatabaseReady(function()
    local view = G.db and G.db.bisGearView or {}
    selectedSourceKey = SOURCE_BY_KEY[view.sourceKey] and view.sourceKey or "wowhead"
    selectedContext = view.context or "Overall"

    Refresh()
    RebuildTrackedBisItems()
end)

G.RegisterOnSelectionChanged(Refresh)
