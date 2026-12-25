local _, G = ...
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
G.FSearch = SearchAuctionHouseByName
