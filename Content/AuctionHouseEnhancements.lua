local ADDON_NAME, G = ...

-- ============================================================================
-- Grimoire - separater Auktionshaus-Enhancements-Browser
--
-- WICHTIG:
-- * Beeinflusst NICHT G.GetSelectedClass/G.GetSelectedSpec.
-- * Beeinflusst NICHT den normalen Enhancements-Tab.
-- * Der normale Tab behält seine Copy-Popup-Funktion.
-- * Nur dieses AH-Fenster sucht beim Klick direkt im Blizzard-Auktionshaus.
-- ============================================================================

local AH = {}
G.AuctionHouseEnhancements = AH

local CLASS_ORDER = {
    "DEATHKNIGHT", "DEMONHUNTER", "DRUID", "EVOKER", "HUNTER", "MAGE", "MONK",
    "PALADIN", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR",
}

local SECTION_GAP = 6

local selectedClass
local selectedSpec
local selectedSource = "wowhead"
local selectedKeystoneContext = "Overall"
local sections = {}

local function SaveAuctionHouseView()
    if not G.db then return end
    G.db.auctionHouseView = G.db.auctionHouseView or {}
    G.db.auctionHouseView.classToken = selectedClass
    G.db.auctionHouseView.specKey = selectedSpec
    G.db.auctionHouseView.sourceKey = selectedSource
    G.db.auctionHouseView.context = selectedKeystoneContext
end

-- Gleiche Filter, Kategorien und festen Verbrauchsgüter wie im normalen Tab.
local SECTION_DEFS = G.EnhancementSections

-- ============================================================================
-- Blizzard-AH Suche
-- ============================================================================

local function GetAuctionSearchBar()
    if not AuctionHouseFrame then return nil end

    if AuctionHouseFrame.SearchBar then
        return AuctionHouseFrame.SearchBar
    end

    if AuctionHouseFrame.BrowseResultsFrame and AuctionHouseFrame.BrowseResultsFrame.SearchBar then
        return AuctionHouseFrame.BrowseResultsFrame.SearchBar
    end

    if AuctionHouseFrame.BrowseResultsFrame
        and AuctionHouseFrame.BrowseResultsFrame.ItemList
        and AuctionHouseFrame.BrowseResultsFrame.ItemList.SearchBar
    then
        return AuctionHouseFrame.BrowseResultsFrame.ItemList.SearchBar
    end

    return nil
end

local function SetAuctionSearchText(searchBar, text)
    if searchBar.SetSearchText then
        local ok = pcall(searchBar.SetSearchText, searchBar, text)
        if ok then return true end
    end

    local box = searchBar.SearchBox or searchBar.searchBox
    if box and box.SetText then
        box:SetText(G.L(text))
        return true
    end

    if searchBar.SetText then
        local ok = pcall(searchBar.SetText, searchBar, text)
        if ok then return true end
    end

    return false
end

local function StartAuctionSearch(searchBar)
    if searchBar.StartSearch then
        local ok = pcall(searchBar.StartSearch, searchBar)
        if ok then return true end
    end

    local button = searchBar.SearchButton or searchBar.searchButton
    if button and button.Click then
        local ok = pcall(button.Click, button)
        if ok then return true end
    end

    return false
end

local function SearchAuctionHouseByName(name)
    if not name or name == "" then return false, "Kein Itemname verfügbar." end
    if not AuctionHouseFrame or not AuctionHouseFrame:IsShown() then
        return false, "Auktionshaus ist nicht geöffnet."
    end

    local searchBar = GetAuctionSearchBar()
    if not searchBar then
        return false, "Kein Suchfeld im Auktionshaus gefunden."
    end

    if not SetAuctionSearchText(searchBar, name) then
        return false, "Auktionshaus-Suche fehlgeschlagen."
    end

    if StartAuctionSearch(searchBar) then
        return true
    end

    return false, "Name wurde eingesetzt – Suche bitte einmal manuell bestätigen."
end


-- ============================================================================
-- Blizzard-AH Favoriten + Auctionator-Sektionsbuttons
-- ============================================================================

local function UpdateAllFavoriteButtonVisuals()
    for _, entry in ipairs(sections) do G.UI.UpdateFavorite(entry) end
end
AH.UpdateFavorites = UpdateAllFavoriteButtonVisuals

local function RefreshAuctionHouse()
    if not AuctionHouseFrame or not AuctionHouseFrame:IsShown() then
        return
    end

    -- Nach dem Setzen der Sterne NICHT die letzte normale Suche erneut
    -- starten. Das würde das AH wieder in die normale Ergebnisliste schicken.
    --
    -- Stattdessen explizit zurück in Blizzards Favoritenansicht:
    --   QueryAll(AllFavorites)
    -- setzt intern isDisplayingFavorites = true,
    -- wechselt auf den Buy/Browse-Modus und lädt die Favoriten neu.
    C_Timer.After(0.22, function()
        if not AuctionHouseFrame or not AuctionHouseFrame:IsShown() then
            return
        end

        -- Alten Suchtext entfernen, damit optisch ebenfalls klar ist,
        -- dass wieder die Favoritenansicht aktiv ist.
        if AuctionHouseFrame.SetSearchText then
            pcall(AuctionHouseFrame.SetSearchText, AuctionHouseFrame, "")
        else
            local searchBar = GetAuctionSearchBar()
            if searchBar and searchBar.SetSearchText then
                pcall(searchBar.SetSearchText, searchBar, "")
            end
        end

        if AuctionHouseFrame.QueryAll
            and AuctionHouseSearchContext
            and AuctionHouseSearchContext.AllFavorites
        then
            local ok = pcall(
                AuctionHouseFrame.QueryAll,
                AuctionHouseFrame,
                AuctionHouseSearchContext.AllFavorites
            )

            if ok then
                return
            end
        end

        -- Fallback nur für den Fall einer Blizzard-UI-Änderung.
        if AuctionHouseFrame.SetDisplayMode
            and AuctionHouseFrameDisplayMode
            and AuctionHouseFrameDisplayMode.Buy
        then
            pcall(
                AuctionHouseFrame.SetDisplayMode,
                AuctionHouseFrame,
                AuctionHouseFrameDisplayMode.Buy
            )
        end

        if C_AuctionHouse and C_AuctionHouse.SearchForFavorites then
            pcall(C_AuctionHouse.SearchForFavorites, {})
        end
    end)
end

local function BuildLocalizedAuctionatorItems(entries, callback)
    local itemIDs = {}
    local items = {}
    local seen = {}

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
            local localizedName = item:GetItemName()

            if localizedName and localizedName ~= "" and not seen[localizedName] then
                seen[localizedName] = true
                items[#items + 1] = localizedName
            end

            OneFinished()
        end)
    end
end

local function SendEntriesToAuctionator(sectionTitle, entries, notify)
    if not Auctionator
        or not Auctionator.Shopping
        or not Auctionator.Shopping.ListManager
    then
        if notify then notify("Auctionator ist nicht geladen.", "warning") end
        return
    end

    if not entries or #entries == 0 then
        if notify then notify("Keine Items in diesem Abschnitt.", "warning") end
        return
    end

    local listName = G.BuildAuctionatorListName(selectedClass, selectedSpec, sectionTitle)
    BuildLocalizedAuctionatorItems(entries, function(items)
        if #items == 0 then
            if notify then notify("Itemnamen konnten nicht geladen werden.", "warning") end
            return
        end

        local manager = Auctionator.Shopping.ListManager

        if manager:GetIndexForName(listName) == nil then
            manager:Create(listName)
        end

        local list = manager:GetByName(listName)
        if not list then
            if notify then notify("Auctionator-Liste konnte nicht erstellt werden.", "warning") end
            return
        end

        list:ClearItems()
        list:AppendItems(items)

        if notify then
            notify(string.format(G.L("%d Items → Auctionator-Liste"), #items))
        end
    end)
end

-- ============================================================================
-- Eigenes AH-Fenster
-- ============================================================================

local panel = CreateFrame("Frame", "GrimoireAuctionHouseEnhancementsFrame", UIParent, "BackdropTemplate")
panel:SetSize(440, 560)
panel:SetFrameStrata("DIALOG")
panel:SetFrameLevel(500)
panel:SetClampedToScreen(true)
-- Leave room for the gap and a two-line search or favourites notice.
panel.grimoireNoticeSpace = 64
panel:SetClampRectInsets(0, 0, 0, -panel.grimoireNoticeSpace)
panel:SetMovable(true)
panel:EnableMouse(true)
panel:RegisterForDrag("LeftButton")
panel:SetScript("OnDragStart", panel.StartMoving)
panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
G.Skin(panel, "panel")
G.ScaleWithUI(panel)
G.CreateBanner(panel, "Auktionshaus")
panel:Hide()
AH.panel = panel

G.BookClose(panel)

local classDropdown = CreateFrame("DropdownButton", "GrimoireAHClassDropdown", panel, "WowStyle1DropdownTemplate")
G.Dropdown(classDropdown)
classDropdown:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -82)
classDropdown:SetSize(168, 24)

local specDropdown = CreateFrame("DropdownButton", "GrimoireAHSpecDropdown", panel, "WowStyle1DropdownTemplate")
G.Dropdown(specDropdown)
specDropdown:SetPoint("LEFT", classDropdown, "RIGHT", 8, 0)
specDropdown:SetPoint("RIGHT", panel, "RIGHT", -32, 0)
specDropdown:SetHeight(24)

-- KeystoneLoot liefert die empfohlenen Edelsteine. Kaufbare VZ-Items und
-- Verbrauchsgüter werden weiterhin korrekt aus Wowhead bezogen.
local sourceDropdown = CreateFrame("DropdownButton", "GrimoireAHSourceDropdown", panel, "WowStyle1DropdownTemplate")
G.Dropdown(sourceDropdown)
sourceDropdown:SetPoint("TOPLEFT", classDropdown, "BOTTOMLEFT", 0, -5)
sourceDropdown:SetSize(168, 24)

local filterArea = CreateFrame("Frame", nil, panel)
filterArea:SetPoint("TOPLEFT", 16, -110)
filterArea:SetPoint("BOTTOMRIGHT", panel, "TOPRIGHT", -32, -138)
local updateSource = G.UI.SourceNote(filterArea, sourceDropdown)

local scrollFrame = CreateFrame("ScrollFrame", "GrimoireAHEnhancementsScrollFrame", panel)
scrollFrame:SetPoint("TOPLEFT", sourceDropdown, "BOTTOMLEFT", 0, -12)
scrollFrame:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -32, 16)

local content = CreateFrame("Frame", nil, scrollFrame)
content:SetSize(392, 1)
scrollFrame:SetScrollChild(content)

local ResetScroll = G.SmoothScroll(scrollFrame, content)

local ShowToast = G.UI.MakeNotice(panel)
AH.Notify = ShowToast

local function SearchItem(itemID, fallbackName)
    if not itemID then return end

    local item = Item:CreateFromItemID(itemID)
    item:ContinueOnItemLoad(function()
        local name = item:GetItemName() or fallbackName
        local ok, message = SearchAuctionHouseByName(name)
        if ok then
            ShowToast(string.format(G.L("Suche nach %s"), name or "Item"))
        else
            ShowToast(G.L(message or "Auktionshaus-Suche fehlgeschlagen."), "warning")
        end
    end)
end

local function CreateSection(def)
    local entry = {
        key = def.key,
        title = def.title,
        collector = def.collector,
        rows = {},
        currentEntries = {},
    }

    local header = CreateFrame("Frame", nil, content, "BackdropTemplate")
    header:SetHeight(28)
    G.Skin(header, "header")

    local headerText = G.Label(header, "GameFontNormal")
    headerText:SetPoint("LEFT", 8, 0)
    headerText:SetText(G.L(def.title))
    G.Tint(headerText, "accent")
    G.Font(headerText, 16, true)

    -- Blizzard-AH Favoriten: ganze Sektion markieren.
    local favoriteButton = CreateFrame("Button", nil, header)
    favoriteButton:SetSize(23, 23)
    favoriteButton:SetPoint("RIGHT", header, "RIGHT", -5, 0)
    favoriteButton:SetFrameLevel(header:GetFrameLevel() + 5)

    local favoriteNormal = favoriteButton:CreateTexture(nil, "ARTWORK")
    favoriteNormal:SetPoint("CENTER")
    favoriteNormal:SetSize(16, 16)
    favoriteNormal:SetAtlas("auctionhouse-icon-favorite-off", false)

    local favoriteHighlight = favoriteButton:CreateTexture(nil, "HIGHLIGHT")
    favoriteHighlight:SetPoint("CENTER")
    favoriteHighlight:SetSize(16, 16)
    favoriteHighlight:SetAtlas("auctionhouse-icon-favorite", false)
    favoriteHighlight:SetAlpha(0.45)

    favoriteButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(G.L(self.isFullyFavorited and "Alle als Favoriten markiert" or "Als Favoriten markieren"))
        GameTooltip:AddLine(G.L(
            "Markiert alle Items dieses Abschnitts als Blizzard-AH-Favoriten."),
            0.8, 0.8, 0.8,
            true
        )
        GameTooltip:AddLine(G.L(
            "Danach springt das Auktionshaus zurück zu den Favoriten."),
            1.0, 0.82, 0.0,
            true
        )
        GameTooltip:Show()
    end)
    favoriteButton:SetScript("OnLeave", GameTooltip_Hide)

    favoriteButton:SetScript("OnClick", function()
        G.UI.FavoriteEntries(entry.currentEntries, ShowToast, false)
        RefreshAuctionHouse()
    end)

    -- Auctionator: gleiche Funktion wie im normalen Enhancements-Tab.
    local auctionButton = G.ListButton(header, favoriteButton)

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
    auctionButton:SetScript("OnLeave", GameTooltip_Hide)
    auctionButton:SetScript("OnClick", function()
        SendEntriesToAuctionator(entry.title, entry.currentEntries, ShowToast)
    end)
    G.ButtonGlow(auctionButton)

    entry.favoriteButton = favoriteButton
    favoriteButton.favoriteNormal = favoriteNormal
    favoriteButton.favoriteHighlight = favoriteHighlight
    entry.auctionButton = auctionButton

    local body = CreateFrame("Frame", nil, content)
    body:SetHeight(1)

    entry.header = header
    entry.body = body
    G.UI.WatchEnhancementBags(entry)
    sections[#sections + 1] = entry
end

for _, def in ipairs(SECTION_DEFS) do
    CreateSection(def)
end

local function RefreshContent()
    ResetScroll()
    local specData = G.GetEnhancementData(selectedClass, selectedSpec, selectedSource, selectedKeystoneContext)
    local y = 0

    for _, entry in ipairs(sections) do
        entry.header:ClearAllPoints()
        entry.header:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
        entry.header:SetPoint("RIGHT", content, "RIGHT", 0, 0)
        y = y + entry.header:GetHeight()
        entry.body:ClearAllPoints()
        entry.body:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
        entry.body:SetPoint("RIGHT", content, "RIGHT", 0, 0)
        y = y + G.UI.FillEnhancementRows(entry, specData, SearchItem, "Klicken → Namen einsetzen und Suche starten.") + SECTION_GAP
    end

    content:SetHeight(math.max(1, y))
end

local function EnsureSelection()
    if not selectedClass then
        local _, ownClass = UnitClass("player")
        selectedClass = ownClass
    end

    local specs = G.SPEC_KEYS and G.SPEC_KEYS[selectedClass] or {}
    local valid = false
    for _, specKey in ipairs(specs) do
        if specKey == selectedSpec then
            valid = true
            break
        end
    end

    if not valid then
        local ownSpec = G.GetOwnSpecKey and G.GetOwnSpecKey()
        for _, specKey in ipairs(specs) do
            if specKey == ownSpec then
                selectedSpec = ownSpec
                valid = true
                break
            end
        end
    end

    if not valid then
        selectedSpec = specs[1]
    end
end

-- Beim Öffnen die tatsächlich gespielte Spec verwenden. Eine manuelle
-- Auswahl im Guide bleibt dabei unberührt.
local function ResetAuctionHouseSelectionToOwnSpec()
    local _, classToken = UnitClass("player")
    selectedClass = classToken
    selectedSpec = G.GetOwnSpecKey()
end

local function RefreshDropdowns()
    EnsureSelection()

    local className = G.GetClassDisplayName and G.GetClassDisplayName(selectedClass) or selectedClass or "Klasse"
    local classMarkup = G.GetClassIconMarkup and G.GetClassIconMarkup(selectedClass, 16) or ""
    G.SetDropdownText(classDropdown, G.L(classMarkup .. className))

    local specName, specIcon
    if G.GetSpecInfo and selectedClass and selectedSpec then
        specName, specIcon = G.GetSpecInfo(selectedClass, selectedSpec)
    end
    local specMarkup = G.GetSpecIconMarkup and G.GetSpecIconMarkup(specIcon, 16) or ""
    G.SetDropdownText(specDropdown, G.L(specMarkup .. (specName or selectedSpec or "Spec")))

    local _, context, fallback = G.GetEnhancementData(selectedClass, selectedSpec, selectedSource, selectedKeystoneContext)
    sourceDropdown:SetupMenu(function(_, rootDescription)
        rootDescription:CreateRadio("Wowhead", function() return selectedSource == "wowhead" end, function()
            selectedSource = "wowhead"
            SaveAuctionHouseView()
            RefreshDropdowns()
            RefreshContent()
        end)
        rootDescription:CreateRadio("KeystoneLoot", function() return selectedSource == "keystoneloot" end, function()
            selectedSource = "keystoneloot"
            SaveAuctionHouseView()
            RefreshDropdowns()
            RefreshContent()
        end)
        if selectedSource == "keystoneloot" then
            local data = GrimoireKeystoneLootData and GrimoireKeystoneLootData[selectedClass] and GrimoireKeystoneLootData[selectedClass][selectedSpec]
            if data and data.lists then
                rootDescription:CreateDivider()
                rootDescription:CreateTitle(G.L("KeystoneLoot-Kontext"))
                for _, list in ipairs(data.lists) do
                    rootDescription:CreateRadio(list.label == "Overall" and G.L("Gesamt") or list.label, function() return context == list.label end, function()
                        selectedKeystoneContext = list.label
                        SaveAuctionHouseView()
                        RefreshDropdowns()
                        RefreshContent()
                    end)
                end
            end
        end
    end)
    updateSource(selectedSource, selectedClass, selectedSpec, context, fallback)

    classDropdown:SetupMenu(function(_, rootDescription)
        for _, classToken in ipairs(CLASS_ORDER) do
            rootDescription:CreateRadio(
                (G.GetClassIconMarkup and G.GetClassIconMarkup(classToken, 16) or "")
                    .. (G.GetClassDisplayName and G.GetClassDisplayName(classToken) or classToken),
                function() return selectedClass == classToken end,
                function()
                    selectedClass = classToken
                    local specs = G.SPEC_KEYS and G.SPEC_KEYS[classToken] or {}
                    selectedSpec = specs[1]
                    SaveAuctionHouseView()
                    RefreshDropdowns()
                    RefreshContent()
                end
            )
        end
    end)

    specDropdown:SetupMenu(function(_, rootDescription)
        local specs = G.SPEC_KEYS and G.SPEC_KEYS[selectedClass] or {}
        for _, specKey in ipairs(specs) do
            local name, icon = G.GetSpecInfo(selectedClass, specKey)
            rootDescription:CreateRadio(
                (G.GetSpecIconMarkup and G.GetSpecIconMarkup(icon, 16) or "") .. (name or specKey),
                function() return selectedSpec == specKey end,
                function()
                    selectedSpec = specKey
                    SaveAuctionHouseView()
                    RefreshDropdowns()
                    RefreshContent()
                end
            )
        end
    end)
end

G.RegisterOnDatabaseReady(function()
    local view = G.db and G.db.auctionHouseView or {}
    selectedClass = view.classToken
    selectedSpec = view.specKey
    selectedSource = view.sourceKey == "keystoneloot" and "keystoneloot" or "wowhead"
    selectedKeystoneContext = view.context or "Overall"
end)

local function PositionPanel()
    panel:ClearAllPoints()
    if AuctionHouseFrame and AuctionHouseFrame:IsShown() then
        panel:SetPoint("TOPLEFT", AuctionHouseFrame, "TOPRIGHT", 6, 0)
    else
        panel:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
end

function AH.Open()
    ResetAuctionHouseSelectionToOwnSpec()
    EnsureSelection()
    RefreshDropdowns()
    RefreshContent()
    PositionPanel()
    G.SoftShow(panel, .20)

    -- Beim Öffnen den echten Blizzard-Favoritenstatus erneut prüfen.
    C_Timer.After(0.20, UpdateAllFavoriteButtonVisuals)
end

function AH.Close()
    G.SoftHide(panel, .14)
end

function AH.Toggle()
    if panel:IsShown() and not G.IsFadingOut(panel) then
        AH.Close()
    else
        AH.Open()
    end
end

-- ============================================================================
-- Grimoire-Button direkt am Blizzard-Auktionshaus
-- ============================================================================

local ahToggleButton
local ahToggleGlow
local ahToggleSparkle

local function IsAuctionHouseToggleHighlightEnabled()
    return not G.db or G.db.highlightToggleButtons ~= false
end

function G.RefreshAuctionHouseToggleHighlight()
    if ahToggleGlow then
        ahToggleGlow:SetShown(IsAuctionHouseToggleHighlightEnabled())
    end
    if ahToggleSparkle then
        ahToggleSparkle:SetShown(IsAuctionHouseToggleHighlightEnabled())
    end
end

local function CreateAuctionHouseButton()
    if ahToggleButton or not AuctionHouseFrame then return end

    ahToggleButton = CreateFrame(
        "Button",
        "GrimoireAuctionHouseToggleButton",
        AuctionHouseFrame
    )
    ahToggleButton:SetSize(24, 24)
    ahToggleButton:SetPoint("TOPRIGHT", AuctionHouseFrame, "TOPRIGHT", -34, -6)
    ahToggleButton:SetFrameStrata("HIGH")
    ahToggleButton:SetFrameLevel(AuctionHouseFrame:GetFrameLevel() + 100)
    ahToggleButton:SetToplevel(true)
    ahToggleButton:SetNormalTexture("Interface\\AddOns\\Grimoire\\icon")
    ahToggleButton:SetPushedTexture("Interface\\AddOns\\Grimoire\\icon")
    ahToggleButton:SetHighlightTexture("Interface\\AddOns\\Grimoire\\icon", "ADD")

    ahToggleGlow = ahToggleButton:CreateTexture(nil, "OVERLAY", nil, 7)
    ahToggleGlow:SetSize(44, 44)
    ahToggleGlow:SetPoint("CENTER")
    ahToggleGlow:SetAtlas("bags-glow-flash")
    G.Tint(ahToggleGlow, "edge")
    ahToggleGlow:SetBlendMode("ADD")

    ahToggleSparkle = ahToggleButton:CreateTexture(nil, "OVERLAY", nil, 6)
    ahToggleSparkle:SetSize(34, 34)
    ahToggleSparkle:SetPoint("CENTER")
    ahToggleSparkle:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    G.Tint(ahToggleSparkle, "accent", .9)
    ahToggleSparkle:SetBlendMode("ADD")

    local ahGlowPulse = ahToggleGlow:CreateAnimationGroup()
    ahGlowPulse:SetLooping("REPEAT")
    local ahGlowFadeIn = ahGlowPulse:CreateAnimation("Alpha")
    ahGlowFadeIn:SetOrder(1)
    ahGlowFadeIn:SetFromAlpha(0.18)
    ahGlowFadeIn:SetToAlpha(0.85)
    ahGlowFadeIn:SetDuration(1.1)
    ahGlowFadeIn:SetSmoothing("IN_OUT")
    local ahGlowFadeOut = ahGlowPulse:CreateAnimation("Alpha")
    ahGlowFadeOut:SetOrder(2)
    ahGlowFadeOut:SetFromAlpha(0.85)
    ahGlowFadeOut:SetToAlpha(0.18)
    ahGlowFadeOut:SetDuration(1.3)
    ahGlowFadeOut:SetSmoothing("IN_OUT")
    ahGlowPulse:Play()

    local ahSparklePulse = ahToggleSparkle:CreateAnimationGroup()
    ahSparklePulse:SetLooping("REPEAT")
    local ahSparkleFadeIn = ahSparklePulse:CreateAnimation("Alpha")
    ahSparkleFadeIn:SetOrder(1)
    ahSparkleFadeIn:SetFromAlpha(0.12)
    ahSparkleFadeIn:SetToAlpha(0.9)
    ahSparkleFadeIn:SetDuration(0.42)
    ahSparkleFadeIn:SetSmoothing("OUT")
    local ahSparkleFadeOut = ahSparklePulse:CreateAnimation("Alpha")
    ahSparkleFadeOut:SetOrder(2)
    ahSparkleFadeOut:SetFromAlpha(0.9)
    ahSparkleFadeOut:SetToAlpha(0.12)
    ahSparkleFadeOut:SetDuration(1.65)
    ahSparkleFadeOut:SetSmoothing("IN")
    ahSparklePulse:Play()

    G.RefreshAuctionHouseToggleHighlight()

    ahToggleButton:SetScript("OnClick", AH.Toggle)
    ahToggleButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(G.L("Grimoire – Verstärkungen"))
        GameTooltip:AddLine(G.L("Alle Klassen/Specs fürs Auktionshaus anzeigen."), 0.8, 0.8, 0.8, true)
        GameTooltip:AddLine(G.L("Item anklicken → direkt im AH suchen."), 1.0, 0.82, 0.0, true)
        GameTooltip:Show()
    end)
    ahToggleButton:SetScript("OnLeave", GameTooltip_Hide)

    AuctionHouseFrame:HookScript("OnHide", function()
        panel:Hide()
    end)
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("AUCTION_HOUSE_SHOW")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == "Blizzard_AuctionHouseUI" then
            C_Timer.After(0, CreateAuctionHouseButton)
        end
        return
    end

    if event == "AUCTION_HOUSE_SHOW" then
        C_Timer.After(0.05, function()
            CreateAuctionHouseButton()
            if panel:IsShown() then
                PositionPanel()
                RefreshContent()
            end
        end)

        C_Timer.After(0.30, function()
            if panel:IsShown() then
                UpdateAllFavoriteButtonVisuals()
            end
        end)
    end
end)

if AuctionHouseFrame then
    CreateAuctionHouseButton()
end
