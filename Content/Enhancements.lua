local ADDON_NAME, G = ...

local TAB_KEY = "enhancements"

local frame = CreateFrame("Frame", "GrimoireEnhancementsTab", G.content)
frame:SetPoint("TOPLEFT")
frame:SetPoint("RIGHT")

-- KeystoneLoot liefert die Sockel direkt aus seiner BiS-Liste. Für
-- Verzauberungs-Items und Verbrauchsgüter bleibt Wowhead die Quelle, denn
-- diese beiden Kategorien sind nicht Teil der KeystoneLoot-API.
local selectedSource = "wowhead"
local selectedKeystoneContext = "Overall"

local function SaveEnhancementsView()
    if not G.db then return end
    G.db.enhancementsView = G.db.enhancementsView or {}
    G.db.enhancementsView.sourceKey = selectedSource
    G.db.enhancementsView.context = selectedKeystoneContext
end
local TOP_INSET = 38
local sourceDropdown = CreateFrame("DropdownButton", "GrimoireEnhancementSourceDD", frame, "WowStyle1DropdownTemplate")
G.Dropdown(sourceDropdown)
sourceDropdown:SetPoint("TOPLEFT", 0, 0)
sourceDropdown:SetSize(G.FIELD_WIDTH, 26)

function G.UI.SourceNote(parent, dropdown)
    local hint = CreateFrame("Frame", nil, parent)
    hint:SetPoint("LEFT", dropdown, "RIGHT", 8, 0)
    hint:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
    hint:SetHeight(26)
    hint:EnableMouse(true)
    local label = G.Label(hint, "GameFontHighlightSmall")
    label:SetAllPoints()
    label:SetJustifyH("LEFT")
    G.Tint(label, "muted")
    hint:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.summary)
        if self.detail then
            GameTooltip:AddLine(self.detail, .92, .92, .92, true)
            GameTooltip:AddLine(self.dates, .78, .78, .82, true)
        end
        GameTooltip:Show()
    end)
    hint:SetScript("OnLeave", GameTooltip_Hide)
    return function(source, class, spec, context, fallback)
        local keystone = source == "keystoneloot"
        local origin = keystone and "KeystoneLoot" or "Wowhead"
        G.SetDropdownText(dropdown, origin)
        if keystone then
            local data = GrimoireKeystoneLootData and GrimoireKeystoneLootData[class]
            local specData = data and data[spec]
            local stamp = specData and specData.updated
            local pick = context == "Overall" and G.L("Gesamt") or context or G.L("Unbekannt")
            hint.summary = pick .. " · " .. G.L("Edelsteine") .. "\n" .. (fallback and "Wowhead" or "KeystoneLoot")
            hint.detail = G.L("Verzauberungen und Verbrauchsgüter von Wowhead")
            hint.dates = "Import " .. (Grimoire_LastScrape or "–") .. " · API " .. (stamp and stamp:sub(1,10) or "–")
        else
            hint.summary = G.L("Alle Empfehlungen von Wowhead")
            hint.detail, hint.dates = nil, nil
        end
        label:SetText(hint.summary)
    end
end
local updateSource = G.UI.SourceNote(frame, sourceDropdown)

function G.UI.MakeNotice(parent)
    local toast = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    if parent.grimoireNoticeSpace then
        toast:SetSize(parent:GetWidth() - 24, 38)
        toast:SetPoint("TOP", parent, "BOTTOM", 0, -8)
    else
        toast:SetSize(328, 38)
        toast:SetPoint("BOTTOM", 0, 18)
    end
    toast:SetFrameStrata("TOOLTIP")
    toast:SetFrameLevel(parent:GetFrameLevel() + 50)
    G.Skin(toast, "dialog")
    toast:Hide()
    local icon = toast:CreateTexture(nil, "ARTWORK")
    icon:SetSize(16, 16)
    icon:SetPoint("LEFT", 9, 0)
    local text = G.Label(toast, "GameFontHighlightSmall")
    text:SetPoint("LEFT", icon, "RIGHT", 7, 0)
    text:SetPoint("RIGHT", -10, 0)
    text:SetJustifyH("LEFT")
    if parent.grimoireNoticeSpace then text:SetMaxLines(2) end
    local token = 0
    return function(message, kind)
        token = token + 1
        local generation = token
        text:SetText(G.L(message or ""))
        toast:SetHeight(math.max(38, text:GetStringHeight() + 20))
        icon:SetAtlas(kind == "warning" and "common-icon-redx" or "common-icon-checkmark", false)
        G.SoftShow(toast, .14)
        C_Timer.After(2.5, function()
            if token == generation then G.SoftHide(toast, .18) end
        end)
    end
end
local ShowToast = G.UI.MakeNotice(G.panel)

-- Einzelnen Itemnamen fürs Auktionshaus kopieren
-- ============================================================

local copyClickCatcher = CreateFrame("Button", nil, UIParent)
copyClickCatcher:SetAllPoints(UIParent)
copyClickCatcher:SetFrameStrata("DIALOG")
copyClickCatcher:SetFrameLevel(9998)
copyClickCatcher:EnableMouse(true)

-- Klick soll das Copy-Fenster schließen, aber den darunterliegenden
-- WoW-Button nach Möglichkeit trotzdem normal erreichen.
if copyClickCatcher.SetPropagateMouseClicks then
    copyClickCatcher:SetPropagateMouseClicks(true)
end

copyClickCatcher:Hide()

local copyPopup = CreateFrame("Frame", nil, G.panel, "BackdropTemplate")
copyPopup:SetSize(330, 72)
copyPopup:SetPoint("CENTER", G.panel, "CENTER", 0, 0)
copyPopup:SetFrameStrata("DIALOG")
copyPopup:SetFrameLevel(9999)
G.Skin(copyPopup, "dialog")
copyPopup:Hide()

local copyTitle = G.Label(copyPopup, "GameFontNormalSmall")
copyTitle:SetPoint("TOPLEFT", copyPopup, "TOPLEFT", 10, -8)
copyTitle:SetText(G.L("Itemname kopieren"))
G.Tint(copyTitle, "accent")

local copyHint = G.Label(copyPopup, "GameFontDisableSmall")
copyHint:SetPoint("TOPRIGHT", copyPopup, "TOPRIGHT", -32, -8)
copyHint:SetText(G.L("Strg+C"))
G.Tint(copyHint, "muted")

-- Schließen-Button, falls das Fenster versehentlich geöffnet wurde.
local copyCloseButton = CreateFrame("Button", nil, copyPopup, "UIPanelCloseButton")
copyCloseButton:SetSize(22, 22)
copyCloseButton:SetPoint("TOPRIGHT", copyPopup, "TOPRIGHT", 1, 1)

local copyEdit = CreateFrame("EditBox", nil, copyPopup, "InputBoxTemplate")
copyEdit:SetPoint("TOPLEFT", copyPopup, "TOPLEFT", 10, -27)
copyEdit:SetPoint("RIGHT", copyPopup, "RIGHT", -10, 0)
copyEdit:SetHeight(26)
copyEdit:SetAutoFocus(false)
copyEdit:SetFontObject("GameFontHighlight")
G.Font(copyEdit, 13)
copyEdit:SetJustifyH("LEFT")
copyEdit:SetMaxLetters(300)

local copyGeneration = 0
local CloseCopyPopup

CloseCopyPopup = function(copied)
    copyGeneration = copyGeneration + 1
    copyEdit:ClearFocus()
    copyPopup:Hide()
    copyClickCatcher:Hide()

    if copied then
        ShowToast(G.L("Name kopiert"))
    end
end

copyCloseButton:SetScript("OnClick", function()
    CloseCopyPopup(false)
end)

copyClickCatcher:SetScript("OnClick", function()
    CloseCopyPopup(false)
end)

frame:HookScript("OnHide", function() CloseCopyPopup(false) end)

local function ShowCopyPopup(itemID, fallbackName)
    if not itemID then return end

    copyGeneration = copyGeneration + 1
    local generation = copyGeneration

    local resolved = false
    local function ShowName(name)
        if generation ~= copyGeneration then return end

        name = name or fallbackName or ("Item " .. tostring(itemID))

        copyEdit:SetText(G.L(name))
        copyClickCatcher:Show()
        copyPopup:Show()
        copyEdit:SetFocus()
        copyEdit:HighlightText()

        if G.SoftShow then
            copyPopup:SetAlpha(0)
            G.SoftShow(copyPopup, 0.12)
        else
            copyPopup:SetAlpha(1)
        end
    end

    local item = Item:CreateFromItemID(itemID)
    item:ContinueOnItemLoad(function()
        resolved = true
        ShowName(item:GetItemName())
    end)

    -- Falls das Item bereits geladen ist bzw. der Callback verzögert kommt,
    -- steht sofort ein brauchbarer Fallback bereit.
    if not resolved and fallbackName and fallbackName ~= "" then
        ShowName(fallbackName)
    end
end

copyEdit:SetScript("OnEscapePressed", function()
    CloseCopyPopup(false)
end)

copyEdit:SetScript("OnEditFocusGained", function(self)
    self:HighlightText()
end)

copyEdit:SetScript("OnMouseUp", function(self)
    -- Ein Klick ins Feld soll nicht versehentlich nur einen Teil markieren.
    C_Timer.After(0, function()
        if self:HasFocus() then
            self:HighlightText()
        end
    end)
end)

copyEdit:SetScript("OnKeyDown", function(self, key)
    if key == "C" and IsControlKeyDown() then
        -- Das Standard-EditBox-Verhalten führt Strg+C aus.
        -- Erst einen Moment später schließen, damit der Clipboard-Vorgang
        -- garantiert abgeschlossen ist.
        local generation = copyGeneration
        C_Timer.After(0.08, function()
            if generation == copyGeneration and copyPopup:IsShown() then
                CloseCopyPopup(true)
            end
        end)
    end
end)

local SECTION_GAP = 6
local ROW_HEIGHT = 38

local CONSUMABLE_SLOT_NAMES = {
    ["flask"] = true,
    ["combat potion"] = true,
    ["health potion"] = true,
    ["invisibility potion"] = true,
    ["invisiblity potion"] = true, -- aktuelle Wowhead-Schreibweise
    ["weapon buff"] = true,
    ["weapon oil"] = true,
    ["augment rune"] = true,
    ["food"] = true,
}

local SLOT_LABELS = {
    helm = "Helm",
    head = "Helm",
    shoulders = "Schultern",
    shoulder = "Schultern",
    chest = "Brust",
    wrist = "Handgelenke",
    bracer = "Handgelenke",
    bracers = "Handgelenke",
    belt = "Taille",
    legs = "Beine",
    feet = "Füße",
    boots = "Füße",
    ring = "Ring",
    weapon = "Waffe",
    ["weapon (2h)"] = "Waffe",
    ["weapons (1h)"] = "Waffe",
    ["weapons (2h & dual-wield)"] = "Waffe",
    ["main hand"] = "Waffe",
    ["off hand"] = "Nebenhand",

    flask = "Fläschchen",
    ["combat potion"] = "Kampftrank",
    ["health potion"] = "Heiltrank",
    ["invisibility potion"] = "Unsichtbarkeitstrank",
    ["invisiblity potion"] = "Unsichtbarkeitstrank",
    ["weapon buff"] = "Waffenverstärkung",
    ["weapon oil"] = "Waffenverstärkung",
    ["augment rune"] = "Verstärkungsrune",
    food = "Essen",
}

local function NormalizeSlotLabel(slot)
    if not slot then return "" end
    return SLOT_LABELS[slot:lower()] or slot
end

local function SetItemQuality(fontString, item)
    local colorOrR, g, b = item:GetItemQualityColor()

    if type(colorOrR) == "table" then
        local r, cg, cb = colorOrR.r, colorOrR.g, colorOrR.b
        if type(r) == "number" and type(cg) == "number" and type(cb) == "number" then
            G.ItemInk(fontString, r, cg, cb)
            return
        end
    elseif type(colorOrR) == "number" and type(g) == "number" and type(b) == "number" then
        G.ItemInk(fontString, colorOrR, g, b)
        return
    end

    fontString:SetTextColor(1, 1, 1)
end

function G.GetEnhancementData(classToken, specKey, source, requestedContext)
    local classData = GrimoireGearData and GrimoireGearData[classToken]
    local wowhead = classData and classData[specKey]
    if source ~= "keystoneloot" then return wowhead end

    local keystoneClass = GrimoireKeystoneLootData and GrimoireKeystoneLootData[classToken]
    local keystone = keystoneClass and keystoneClass[specKey]
    local lists = keystone and keystone.lists or {}
    local list = lists[1]
    for _, candidate in ipairs(lists) do
        if candidate.label == requestedContext then
            list = candidate
            break
        end
    end

    -- Beide Fenster nutzen dieselben kaufbaren Items und zeigen die tatsächliche
    -- Quelle an. Die meisten KeystoneLoot-Listen enthalten keine Sockelsteine.
    local gems, seen = {}, {}
    for _, entry in ipairs(list and list.slots or {}) do
        for _, itemID in ipairs(entry.gems or {}) do
            if itemID > 0 and not seen[itemID] then
                seen[itemID] = true
                gems[#gems + 1] = { itemId = itemID }
            end
        end
    end
    local context = list and list.label
    if #gems == 0 then return wowhead, context, true end
    return {
        gems = { secondary = gems },
        enchants = wowhead and wowhead.enchants or {},
        consumables = wowhead and wowhead.consumables or {},
    }, context, false
end

local function NormalizeSlotKey(slot)
    if not slot then return "" end

    local key = slot:lower()
    key = key:gsub("^%s+", ""):gsub("%s+$", "")

    -- Unterschiedliche Schreibweisen aus den Scraper-Dateien vereinheitlichen.
    local aliases = {
        ["shoulder"] = "shoulders",
        ["shoulders"] = "shoulders",
        ["boot"] = "feet",
        ["boots"] = "feet",
        ["feet"] = "feet",
        ["helm"] = "head",
        ["head"] = "head",
        ["bracer"] = "wrist",
        ["bracers"] = "wrist",
        ["wrist"] = "wrist",
        ["weapon (2h & dual-wield)"] = "weapon",
        ["weapon (2h)"] = "weapon",
        ["weapons (1h)"] = "weapon",
        ["main hand"] = "weapon",
    }

    return aliases[key] or key
end

local function CollectEnchantEntries(specData)
    local out = {}
    local seen = {}
    if not specData then return out end

    for _, entry in ipairs(specData.enchants or {}) do
        local rawSlot = entry.slot or ""
        local slotLower = rawSlot:lower()

        if not CONSUMABLE_SLOT_NAMES[slotLower] and entry.best and entry.best.itemId then
            local slotKey = NormalizeSlotKey(rawSlot)
            local uniqueKey = slotKey .. ":" .. tostring(entry.best.itemId)

            -- Der Scraper kann identische Verzauberungen doppelt liefern.
            -- Nur echte Duplikate entfernen; verschiedene Ring-/Waffenoptionen
            -- bleiben erhalten.
            if not seen[uniqueKey] then
                seen[uniqueKey] = true
                out[#out + 1] = {
                    label = NormalizeSlotLabel(slotKey),
                    item = entry.best,
                }
            end
        end
    end

    return out
end

local function CollectGemEntries(specData)
    local out = {}
    local gems = specData and specData.gems
    if not gems then return out end

    if gems.primary and gems.primary.itemId then
        out[#out + 1] = {
            label = "Primär",
            item = gems.primary,
        }
    end
    for _, gem in ipairs(gems.alternatives or {}) do
        if gem.itemId then out[#out + 1] = { label = "Alternative", item = gem } end
    end

    for _, gem in ipairs(gems.secondary or {}) do
        if gem.itemId then
            out[#out + 1] = {
                label = "Sekundär",
                item = gem,
            }
        end
    end

    return out
end

local function AddConsumable(out, label, item)
    if not item or not item.itemId then return end

    for _, existing in ipairs(out) do
        if existing.item.itemId == item.itemId then
            return
        end
    end

    out[#out + 1] = {
        label = label,
        item = item,
    }
end

-- Fester Midnight-S2-Heiltrank.
-- Wird absichtlich nicht vom Scraper abhängig gemacht, damit er immer
-- unter Verbrauchsgüter erscheint.
local FIXED_CONSUMABLES = {
    {
        label = "Vantusrune",
        item = {
            -- Midnight Season 2 / Patch 12.1
            -- Deutscher Name, Icon und Tooltip kommen direkt aus dem WoW-Client.
            itemId = 272195,
            name = "Vantus Rune: Tides",
        },
    },
    {
        label = "Heiltrank",
        item = {
            -- Hochwertige Variante; der deutsche Name/Icon/Tooltip kommen
            -- direkt aus dem laufenden WoW-Client.
            itemId = 271884,
            name = "Concentrated Silvermoon Health Potion",
        },
    },
    {
        label = "Unsichtbarkeitstrank",
        item = {
            -- Midnight Utility-Trank. Der WoW-Client lokalisiert Name/Icon/Tooltip.
            itemId = 241303,
            name = "Void-Shrouded Tincture",
        },
    },
}

local function NormalizeDynamicConsumableLabel(label, key)
    local raw = label or key or ""
    raw = tostring(raw)

    -- Interne Scraper-Schlüssel niemals direkt anzeigen.
    raw = raw:gsub("^extra_", "")
    raw = raw:gsub("_", " ")

    -- Der Scraper hängt bei Alternativen teilweise die itemId an:
    -- z.B. "food_242747" -> "food"
    raw = raw:gsub("%s+%d+$", "")
    raw = raw:gsub("^%s+", ""):gsub("%s+$", "")

    local lower = raw:lower()

    local aliases = {
        ["flask"] = "Fläschchen",
        ["phial"] = "Fläschchen",
        ["combat potion"] = "Kampftrank",
        ["combatpotion"] = "Kampftrank",
        ["statspotion"] = "Attributstrank",
        ["stats potion"] = "Attributstrank",
        ["mana potion"] = "Manatrank",
        ["healthpotion"] = "Heiltrank",
        ["invisibilitypotion"] = "Unsichtbarkeitstrank",
        ["weaponbuff"] = "Waffenverstärkung",
        ["augmentrune"] = "Verstärkungsrune",
        ["personal food"] = "Essen",
        ["food feast"] = "Festmahl",
        ["food personal"] = "Essen",
        ["tea"] = "Tee",
        ["health potion"] = "Heiltrank",
        ["healing potion"] = "Heiltrank",
        ["invisibility potion"] = "Unsichtbarkeitstrank",
        ["invisiblity potion"] = "Unsichtbarkeitstrank",
        ["weapon buff"] = "Waffenverstärkung",
        ["weapon oil"] = "Waffenverstärkung",
        ["augment rune"] = "Verstärkungsrune",
        ["food"] = "Essen",
        ["group feast"] = "Essen",
    }

    if aliases[lower] then
        return aliases[lower]
    end

    -- Falls der Scraper schon ein ordentliches sichtbares Label mitliefert,
    -- dieses beibehalten.
    if label and label ~= "" and not tostring(label):match("^extra_") then
        local clean = tostring(label):gsub("%s+%d+$", "")
        return NormalizeSlotLabel(clean)
    end

    -- Letzter Fallback: lesbar machen, aber nie technische IDs anzeigen.
    if raw == "" then
        return "Verbrauchsgut"
    end

    return raw:gsub("^%l", string.upper)
end

local function CollectConsumableEntries(specData)
    local out = {}
    if not specData then return out end

    local c = specData.consumables or {}
    local handledKeys = {}

    local function AddFromKey(key, label)
        local item = c[key]
        if item and item.itemId then
            AddConsumable(out, label, item)
            handledKeys[key] = true
        end
    end

    -- Bekannte Kategorien zuerst in stabiler Reihenfolge.
    AddFromKey("flask", "Fläschchen")
    AddFromKey("combatPotion", "Kampftrank")
    AddFromKey("healthPotion", "Heiltrank")
    AddFromKey("invisibilityPotion", "Unsichtbarkeitstrank")
    AddFromKey("weaponBuff", "Waffenverstärkung")
    AddFromKey("augmentRune", "Verstärkungsrune")
    AddFromKey("food", "Essen")

    -- Neue/zusätzliche Wowhead-Verbrauchsgüter dynamisch übernehmen.
    -- Dadurch müssen zukünftige Utility-Items nicht im Addon hardcodiert werden.
    local extraKeys = {}
    for key, item in pairs(c) do
        if not handledKeys[key] and type(item) == "table" and item.itemId then
            extraKeys[#extraKeys + 1] = key
        end
    end
    table.sort(extraKeys)

    for _, key in ipairs(extraKeys) do
        local item = c[key]
        local label = NormalizeDynamicConsumableLabel(item.label, key)
        AddConsumable(out, label, item)
    end

    -- Fallback für ältere Scraper-Ausgaben, die Consumables unter "enchants" ablegen.
    for _, entry in ipairs(specData.enchants or {}) do
        local slotLower = entry.slot and entry.slot:lower()
        if CONSUMABLE_SLOT_NAMES[slotLower] and entry.best and entry.best.itemId then
            AddConsumable(out, NormalizeSlotLabel(entry.slot), entry.best)
        end
    end

    -- Permanente Grimoire-Regeln ZULETZT.
    -- AddConsumable dedupliziert anhand der itemId. Wenn Wowhead/Scraper
    -- Heil- oder Unsichtbarkeitstrank bereits geliefert haben, werden sie
    -- deshalb hier NICHT ein zweites Mal angezeigt.
    for _, fixed in ipairs(FIXED_CONSUMABLES) do
        AddConsumable(out, fixed.label, fixed.item)
    end

    return out
end


function G.BuildAuctionatorListName(classToken, specKey, sectionTitle)
    local className = G.GetClassDisplayName(classToken)
    local specName = G.GetSpecInfo(classToken, specKey)
    return table.concat({ "Grimoire", className or classToken, specName or specKey, G.L(sectionTitle) }, " - ")
end

local function BuildLocalizedAuctionatorItems(entries, callback)
    local items = {}
    local seen = {}

    -- Zuerst ALLE gültigen Item-IDs sammeln.
    -- Wichtig: ContinueOnItemLoad kann bei gecachten Items sofort/synchron
    -- feuern. Deshalb darf pending nicht erst während der Callback-
    -- Registrierung hochgezählt werden.
    local itemIDs = {}

    for _, entry in ipairs(entries or {}) do
        local itemID = entry.item and entry.item.itemId
        if itemID then
            itemIDs[#itemIDs + 1] = itemID
        end
    end

    if #itemIDs == 0 then
        callback(items)
        return
    end

    local pending = #itemIDs

    local function OneFinished()
        pending = pending - 1
        if pending <= 0 then
            callback(items)
        end
    end

    for _, itemID in ipairs(itemIDs) do
        local item = Item:CreateFromItemID(itemID)

        item:ContinueOnItemLoad(function()
            -- GetItemName() nutzt die Sprache des laufenden WoW-Clients.
            local localizedName = item:GetItemName()

            if localizedName and localizedName ~= "" and not seen[localizedName] then
                seen[localizedName] = true
                items[#items + 1] = localizedName
            end

            OneFinished()
        end)
    end
end

local function SendSectionToAuctionator(sectionTitle, entries)
    if not Auctionator
        or not Auctionator.Shopping
        or not Auctionator.Shopping.ListManager
    then
        ShowToast(G.L("Auctionator ist nicht geladen."), "warning")
        return
    end

    if not entries or #entries == 0 then
        ShowToast(G.L("Keine Items in diesem Abschnitt."), "warning")
        return
    end

    ShowToast(G.L("Items werden vorbereitet …"))

    -- Die Auswahl kann sich während des asynchronen Ladens ändern.
    local listName = G.BuildAuctionatorListName(G.GetSelectedClass(), G.GetSelectedSpec(), sectionTitle)
    BuildLocalizedAuctionatorItems(entries, function(items)
        if #items == 0 then
            ShowToast(G.L("Itemnamen konnten nicht geladen werden."), "warning")
            return
        end

        local manager = Auctionator.Shopping.ListManager

        if manager:GetIndexForName(listName) == nil then
            manager:Create(listName)
        end

        local list = manager:GetByName(listName)
        if not list then
            ShowToast(G.L("Auctionator-Liste konnte nicht erstellt werden."), "warning")
            return
        end

        list:ClearItems()
        list:AppendItems(items)

        ShowToast(string.format(G.L("%d Items → Auctionator-Liste"), #items))
    end)
end


-- ============================================================
-- Blizzard-Auktionshaus-Favoriten
-- Funktioniert auch ohne Auctionator.
-- Wenn Favoriten gerade nicht verfügbar sind, werden Item-IDs
-- gespeichert und beim nächsten Öffnen des Auktionshauses gesetzt.
-- ============================================================

local function GetPendingFavorites()
    if not G.db then return nil end
    G.db.pendingAuctionFavorites = G.db.pendingAuctionFavorites or {}
    return G.db.pendingAuctionFavorites
end

local function CanUseAuctionFavorites()
    return C_AuctionHouse
        and C_AuctionHouse.SetFavoriteItem
        and C_AuctionHouse.MakeItemKey
        and C_AuctionHouse.FavoritesAreAvailable
        and C_AuctionHouse.FavoritesAreAvailable()
end

local function SetFavoriteByItemID(itemID)
    if not itemID or not CanUseAuctionFavorites() then
        return false, "unavailable"
    end

    local itemKey = C_AuctionHouse.MakeItemKey(itemID)
    if not itemKey then
        return false, "nokey"
    end

    if C_AuctionHouse.IsFavoriteItem and C_AuctionHouse.IsFavoriteItem(itemKey) then
        return true, "already"
    end

    if C_AuctionHouse.HasMaxFavorites and C_AuctionHouse.HasMaxFavorites() then
        return false, "max"
    end

    local ok = pcall(C_AuctionHouse.SetFavoriteItem, itemKey, true)
    if ok then
        return true, "added"
    end

    return false, "failed"
end

local function QueueFavorite(itemID)
    local pending = GetPendingFavorites()
    if not pending or not itemID then return end

    pending[tostring(itemID)] = true
end

-- Both views use the same favorite status and show only one result per action.
local sections = {}
function G.UI.UpdateFavorite(entry)
    local btn = entry.favoriteButton
    local items = entry.currentEntries
    local all = items and #items > 0 and CanUseAuctionFavorites() and C_AuctionHouse.IsFavoriteItem ~= nil
    if all then
        for _, pick in ipairs(items) do
            local key = C_AuctionHouse.MakeItemKey(pick.item.itemId)
            if not key or not C_AuctionHouse.IsFavoriteItem(key) then
                all = false
                break
            end
        end
    end
    btn.favoriteNormal:SetAtlas(all and "auctionhouse-icon-favorite" or "auctionhouse-icon-favorite-off", false)
    btn.favoriteHighlight:SetAlpha(all and .2 or .45)
    btn.isFullyFavorited = all
end

local function SyncFavorites()
    for _, entry in ipairs(sections) do G.UI.UpdateFavorite(entry) end
    local ah = G.AuctionHouseEnhancements
    if ah and ah.UpdateFavorites and ah.panel:IsShown() then ah.UpdateFavorites() end
end

local function ApplyPendingFavorites()
    local pending = GetPendingFavorites()
    if not pending or not next(pending) or not CanUseAuctionFavorites() then return end
    local completed, limit = 0, false
    for key in pairs(pending) do
        local ok, reason = SetFavoriteByItemID(tonumber(key))
        if ok then
            pending[key] = nil
            completed = completed + 1
        elseif reason == "max" then
            limit = true
            break
        end
    end
    local ah = G.AuctionHouseEnhancements
    local message = string.format(G.L(limit and "%d gesetzt · Favoritenlimit erreicht" or "%d Favoriten gesetzt"), completed)
    if not limit and next(pending) then message = G.L("Favoriten konnten nicht vollständig gesetzt werden.") end
    if ah and ah.panel:IsShown() then
        ah.Notify(message, next(pending) and "warning")
    elseif G.panel:IsShown() then
        ShowToast(message, next(pending) and "warning")
    else
        print("|cffe5bf80Grimoire|r · " .. message)
    end
end

function G.UI.FavoriteEntries(entries, notify, allowQueue)
    if not entries or #entries == 0 then return end
    local added, queued, already, failed = 0, 0, 0, 0
    local limit = false
    for _, entry in ipairs(entries) do
        local id = entry.item.itemId
        local ok, reason = SetFavoriteByItemID(id)
        if ok then
            if reason == "already" then already = already + 1 else added = added + 1 end
        elseif reason == "max" then
            limit = true
            break
        elseif allowQueue then
            QueueFavorite(id)
            queued = queued + 1
        else
            failed = failed + 1
        end
    end
    if limit then
        notify(string.format(G.L("%d gesetzt · Favoritenlimit erreicht"), added), "warning")
    elseif failed > 0 then
        notify(string.format(G.L("%d gesetzt · %d fehlgeschlagen"), added, failed), "warning")
    elseif queued > 0 and added > 0 then
        notify(string.format(G.L("%d gesetzt · %d vorgemerkt"), added, queued))
    elseif queued > 0 then
        notify(string.format(G.L("%d Favoriten vorgemerkt"), queued))
    elseif added > 0 then
        notify(string.format(G.L("%d Favoriten gesetzt"), added))
    else
        notify(string.format(G.L("%d bereits favorisiert"), already))
    end
    C_Timer.After(.30, SyncFavorites)
end

local favoriteEventFrame = CreateFrame("Frame")
favoriteEventFrame:RegisterEvent("AUCTION_HOUSE_SHOW")
favoriteEventFrame:RegisterEvent("AUCTION_HOUSE_FAVORITES_UPDATED")
local syncPending
favoriteEventFrame:SetScript("OnEvent", function(_, event)
    if event == "AUCTION_HOUSE_SHOW" then C_Timer.After(.25, ApplyPendingFavorites) end
    if syncPending then return end
    syncPending = true
    C_Timer.After(.1, function()
        syncPending = nil
        SyncFavorites()
    end)
end)

local SECTION_DEFS = {
    { key = "enchants", title = "Verzauberungen", collector = CollectEnchantEntries },
    { key = "gems", title = "Edelsteine", collector = CollectGemEntries },
    { key = "consumables", title = "Verbrauchsgüter", collector = CollectConsumableEntries },
}

G.EnhancementSections = SECTION_DEFS

-- Gleiche Namen können verschiedene Qualitätsstufen bezeichnen. Nur die
-- empfohlene Item-ID zählen, ohne Bank, Aufladungen, Material- oder Kriegsmeutenbank.
local bagWatcher = CreateFrame("Frame")
local visibleSections = {}
local function UpdateBagCounts(entry, counts)
    for _, row in ipairs(entry.rows) do
        local id = row.itemId
        local amount
        if id and G.db and G.db.showBagCounts ~= false then
            amount = counts[id]
            if amount == nil then
                amount = C_Item.GetItemCount(id, false, false, false, false)
                if issecretvalue and issecretvalue(amount) then amount = nil end
                counts[id] = amount
            end
        end
        if row.bagAmount ~= amount then
            row.bagAmount = amount
            if amount ~= nil then
                row.bagText:SetText(string.format(G.L("In Tasche: %d"), amount))
                row.bagText:SetAlpha(amount > 0 and 1 or .76)
            end
            row.bagText:SetShown(amount ~= nil)
        end
    end
end

-- Beide Fenster teilen einen Ereignisempfänger. Kein neuer Listenaufbau,
-- kein Zurücksetzen der Scrollposition, pro Taschenänderung nur ein Abruf je ID.
local function RefreshVisibleStacks()
    local counts = {}
    for entry in pairs(visibleSections) do UpdateBagCounts(entry, counts) end
end
bagWatcher:SetScript("OnEvent", RefreshVisibleStacks)

function G.UI.RefreshBagCounts(enabled)
    if enabled and next(visibleSections) then bagWatcher:RegisterEvent("BAG_UPDATE_DELAYED")
    else bagWatcher:UnregisterEvent("BAG_UPDATE_DELAYED") end
    RefreshVisibleStacks()
end

function G.UI.WatchEnhancementBags(entry)
    local function ShowCounts()
        if not next(visibleSections) and G.db and G.db.showBagCounts ~= false then
            bagWatcher:RegisterEvent("BAG_UPDATE_DELAYED")
        end
        visibleSections[entry] = true
        UpdateBagCounts(entry, {})
    end
    entry.body:HookScript("OnShow", ShowCounts)
    entry.body:HookScript("OnHide", function()
        visibleSections[entry] = nil
        if not next(visibleSections) then bagWatcher:UnregisterEvent("BAG_UPDATE_DELAYED") end
    end)
    if entry.body:IsVisible() then ShowCounts() end
end

local function CreateRow(parent, onItemClick, hint, index)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(ROW_HEIGHT)
    row.slotText = G.Label(row, "GameFontHighlightSmall")
    row.slotText:SetJustifyH("LEFT")
    row.slotText:SetWordWrap(false)
    G.Tint(row.slotText, "muted")
    row:SetScript("OnEnter", function(self)
        if not self.itemId then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetItemByID(self.itemId)
        if self.bagAmount ~= nil then
            GameTooltip:AddLine(G.L("Nur diese Gegenstands-ID, ohne Bank."), .8, .8, .84, true)
        end
        GameTooltip:AddLine(G.L(hint), 1, .84, .5, true)
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", GameTooltip_Hide)
    row:SetScript("OnClick", function(self)
        if self.itemId then onItemClick(self.itemId, self.itemName) end
    end)
    G.StyleGearRow(row, index, 6, true)
    row.bagText = G.Label(row, "GameFontHighlightSmall", 12)
    row.bagText:SetPoint("BOTTOMRIGHT", -7, 5)
    row.bagText:SetWordWrap(false)
    G.Tint(row.bagText, "accent")
    row.bagText:Hide()
    row.slotText:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 9, -1)
    row.slotText:SetPoint("BOTTOMRIGHT", row.bagText, "BOTTOMLEFT", -9, 0)
    return row
end

function G.UI.FillEnhancementRows(entry, data, onClick, hint, animate)
    local items = entry.collector(data)
    local count = math.max(1, #items)
    entry.currentEntries = items
    entry.favoriteButton:SetEnabled(#items > 0)
    entry.auctionButton:SetEnabled(#items > 0)
    G.UI.UpdateFavorite(entry)
    for i = 1, count do
        local row = entry.rows[i] or CreateRow(entry.body, onClick, hint, i)
        entry.rows[i] = row
        row:SetPoint("TOPLEFT", 0, -(i-1)*ROW_HEIGHT)
        row:SetPoint("RIGHT", 0, 0)
        local pick = items[i]
        row.itemId = pick and pick.item.itemId
        row.itemName = pick and pick.item.name
        row.slotText:SetText(pick and G.L(pick.label) or "")
        row.nameText:SetText(G.L(pick and "Wird geladen …" or "Keine Daten verfügbar."))
        G.Tint(row.nameText, "muted")
        row.icon:SetTexture(134400)
        row.iconFrame:SetShown(pick ~= nil)
        if pick then
            local id = row.itemId
            local item = Item:CreateFromItemID(id)
            item:ContinueOnItemLoad(function()
                if row.itemId ~= id then return end
                row.itemName = item:GetItemName() or pick.item.name or G.L("Unbekannt")
                row.icon:SetTexture(item:GetItemIcon() or 134400)
                row.nameText:SetText(row.itemName)
                SetItemQuality(row.nameText, item)
            end)
        end
        G.StopFade(row)
        row:SetAlpha(1)
        row:Show()
        if animate and row:IsVisible() then
            row:SetAlpha(.4)
            G.SoftAlpha(row, 1, .16)
        end
    end
    for i = count + 1, #entry.rows do
        entry.rows[i].itemId = nil
        entry.rows[i]:Hide()
    end
    if visibleSections[entry] then UpdateBagCounts(entry, {}) end
    entry.body:SetHeight(count * ROW_HEIGHT)
    return count * ROW_HEIGHT
end

local function Layout(folding)
    local totalHeight = 0

    for _, entry in ipairs(sections) do
        entry.section:ClearAllPoints()
        entry.section:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -(TOP_INSET + totalHeight))
        entry.section:SetPoint("RIGHT", frame, "RIGHT", 0, 0)

        local sectionHeight = entry.section.LayoutHeight(entry.body and entry.body:GetHeight() or 0)

        entry.section:SetHeight(sectionHeight)
        totalHeight = totalHeight + sectionHeight + SECTION_GAP
    end

    if totalHeight > 0 then
        totalHeight = totalHeight - SECTION_GAP
    end

    frame:SetHeight(TOP_INSET + totalHeight)

    if G.SetPanelContentHeight and G.GetActiveTab and G.GetActiveTab() == TAB_KEY then
        G.SetPanelContentHeight(TOP_INSET + totalHeight, folding)
    end
end

local function SaveVisibility(key, section)
    if not G.db then return end
    G.db.sectionVisibility = G.db.sectionVisibility or {}
    G.db.sectionVisibility[key] = not section.IsCollapsed()
end

for _, def in ipairs(SECTION_DEFS) do
    local sectionEntry = {}

    local section, header, content = G.UI.CreateCollapsibleSection({
        parent = frame,
        title = def.title,
        layout = Layout,
        onToggle = function()
            SaveVisibility(def.key, sectionEntry.section)
        end,
    })

    sectionEntry.key = def.key
    sectionEntry.title = def.title
    sectionEntry.collector = def.collector
    sectionEntry.section = section
    sectionEntry.header = header
    sectionEntry.content = content
    sectionEntry.rows = {}
    sectionEntry.currentEntries = {}

    local favoriteButton = CreateFrame("Button", nil, header)
    favoriteButton:SetSize(23, 23)
    favoriteButton:SetPoint("RIGHT", header, "RIGHT", -4, 0)
    favoriteButton:SetFrameLevel(header:GetFrameLevel() + 5)

    local favoriteNormal = favoriteButton:CreateTexture(nil, "ARTWORK")
    favoriteNormal:SetPoint("CENTER")
    favoriteNormal:SetSize(16, 16)
    favoriteNormal:SetAtlas("auctionhouse-icon-favorite-off", false)
    favoriteButton.favoriteNormal = favoriteNormal

    local favoriteHighlight = favoriteButton:CreateTexture(nil, "HIGHLIGHT")
    favoriteHighlight:SetPoint("CENTER")
    favoriteHighlight:SetSize(16, 16)
    favoriteHighlight:SetAtlas("auctionhouse-icon-favorite", false)
    favoriteHighlight:SetAlpha(0.45)
    favoriteButton.favoriteHighlight = favoriteHighlight

    local auctionButton = G.ListButton(header, favoriteButton)

    favoriteButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(G.L(self.isFullyFavorited and "Alle als Favoriten markiert" or "Auktionshaus-Favoriten"))
        GameTooltip:AddLine(G.L(
            "Markiert alle Items dieses Abschnitts als Favoriten im normalen WoW-Auktionshaus."),
            0.8, 0.8, 0.8,
            true
        )
        if not CanUseAuctionFavorites() then
            GameTooltip:AddLine(G.L(
                "Ist das Auktionshaus nicht geöffnet, werden die Items vorgemerkt."),
                1.0, 0.82, 0.0,
                true
            )
        end
        GameTooltip:Show()
    end)

    favoriteButton:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    favoriteButton:SetScript("OnClick", function()
        G.UI.FavoriteEntries(sectionEntry.currentEntries, ShowToast, true)
    end)

    auctionButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(G.L("Zu Auctionator"))
        GameTooltip:AddLine(G.L(
            "Erstellt oder aktualisiert die Einkaufsliste für diesen Abschnitt."),
            0.8, 0.8, 0.8,
            true
        )
        GameTooltip:Show()
    end)

    auctionButton:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    auctionButton:SetScript("OnClick", function()
        SendSectionToAuctionator(sectionEntry.title, sectionEntry.currentEntries)
    end)
    G.ButtonGlow(auctionButton)

    sectionEntry.auctionButton = auctionButton
    sectionEntry.favoriteButton = favoriteButton

    local body = CreateFrame("Frame", nil, content)
    body:SetPoint("TOPLEFT", 0, 0)
    body:SetPoint("RIGHT", 0, 0)
    body:SetHeight(1)
    sectionEntry.body = body
    G.UI.WatchEnhancementBags(sectionEntry)

    sections[#sections + 1] = sectionEntry
end

local function ApplySavedVisibility()
    if not G.db or not G.db.sectionVisibility then return end

    for _, entry in ipairs(sections) do
        local wantedOpen = G.db.sectionVisibility[entry.key] ~= false

        entry.section.SetCollapsed(not wantedOpen)
    end
end

local function Refresh(animate)
    local specData, context, fallback = G.GetEnhancementData(
        G.GetSelectedClass(), G.GetSelectedSpec(), selectedSource, selectedKeystoneContext
    )

    sourceDropdown:SetupMenu(function(_, root)
        root:CreateRadio("Wowhead", function() return selectedSource == "wowhead" end, function()
            selectedSource = "wowhead"
            SaveEnhancementsView()
            Refresh(true)
        end)
        root:CreateRadio("KeystoneLoot", function() return selectedSource == "keystoneloot" end, function()
            selectedSource = "keystoneloot"
            SaveEnhancementsView()
            Refresh(true)
        end)
        if selectedSource == "keystoneloot" then
            local classToken, specKey = G.GetSelectedClass(), G.GetSelectedSpec()
            local data = GrimoireKeystoneLootData and GrimoireKeystoneLootData[classToken] and GrimoireKeystoneLootData[classToken][specKey]
            if data and data.lists then
                root:CreateDivider()
                root:CreateTitle(G.L("KeystoneLoot-Kontext"))
                for _, list in ipairs(data.lists) do
                    root:CreateRadio(list.label == "Overall" and G.L("Gesamt") or list.label, function() return context == list.label end, function()
                        selectedKeystoneContext = list.label
                        SaveEnhancementsView()
                        Refresh(true)
                    end)
                end
            end
        end
    end)
    updateSource(selectedSource, G.GetSelectedClass(), G.GetSelectedSpec(), context, fallback)

    for _, entry in ipairs(sections) do
        G.UI.FillEnhancementRows(entry, specData, ShowCopyPopup, "Klicken → Name öffnen, danach Strg+C drücken.", animate)
    end

    Layout()
end

G.RegisterTabContent(TAB_KEY, frame)

if G.RegisterOnActiveTabChanged then
    G.RegisterOnActiveTabChanged(function(tabKey)
        if tabKey == TAB_KEY then
            Refresh(false)
        end
    end)
end

G.RegisterOnDatabaseReady(function()
    local view = G.db and G.db.enhancementsView or {}
    selectedSource = view.sourceKey == "keystoneloot" and "keystoneloot" or "wowhead"
    selectedKeystoneContext = view.context or "Overall"
    ApplySavedVisibility()
    Refresh(false)
end)

G.RegisterOnSelectionChanged(function()
    Refresh(true)
end)

Refresh(false)
