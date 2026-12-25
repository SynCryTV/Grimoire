local ADDON_NAME, G = ...

-- ============================================================================
-- Grimoire Gruppensucher-Reminder
--
-- Zeigt nach dem tatsächlichen Beitritt zu einer Gruppe aus dem organisierten
-- Gruppensucher an, welche Aktivität angenommen wurde.
--
-- Wir cachen die Activity-Daten bereits während der Bewerbung/Einladung,
-- weil Blizzard Suchergebnisse nach dem Gruppenbeitritt aus der Ergebnisliste
-- entfernen kann.
-- ============================================================================

local controller = CreateFrame("Frame")
local resultCache = {}

local function IsEnabled()
    if not G.db then
        return true
    end

    if G.db.groupFinderReminderEnabled == nil then
        G.db.groupFinderReminderEnabled = true
    end

    return G.db.groupFinderReminderEnabled == true
end

local function GetDifficultyLabel(activityInfo)
    if not activityInfo then
        return "Unbekannt"
    end

    if activityInfo.isMythicPlusActivity then
        return "Mythisch+"
    elseif activityInfo.isMythicActivity then
        return "Mythisch"
    elseif activityInfo.isHeroicActivity then
        return "Heroisch"
    elseif activityInfo.isNormalActivity then
        return "Normal"
    end

    -- Fallback über Blizzards Difficulty-ID.
    local difficultyID =
        activityInfo.redirectedDifficultyID
        and activityInfo.redirectedDifficultyID > 0
        and activityInfo.redirectedDifficultyID
        or activityInfo.difficultyID

    if difficultyID and GetDifficultyInfo then
        local name = GetDifficultyInfo(difficultyID)
        if name and name ~= "" then
            return name
        end
    end

    return "Unbekannt"
end

local function GetActivityTypeLabel(activityInfo)
    if not activityInfo then return "Aktivität" end

    if activityInfo.isCurrentRaidActivity
        or (activityInfo.maxNumPlayers and activityInfo.maxNumPlayers > 5)
    then
        return "Raid"
    end

    if activityInfo.isMythicPlusActivity
        or activityInfo.isMythicActivity
        or activityInfo.isHeroicActivity
        or activityInfo.isNormalActivity
    then
        return "Dungeon"
    end

    return "Aktivität"
end

local function ReadResultData(searchResultID, groupName)
    if not searchResultID
        or not C_LFGList
        or not C_LFGList.GetSearchResultInfo
    then
        return nil
    end

    local ok, searchData = pcall(
        C_LFGList.GetSearchResultInfo,
        searchResultID
    )

    if not ok or not searchData then
        return nil
    end

    local activityID =
        searchData.activityIDs
        and searchData.activityIDs[1]

    if not activityID then
        return nil
    end

    local activityInfo
    if C_LFGList.GetActivityInfoTable then
        local activityOK, result = pcall(
            C_LFGList.GetActivityInfoTable,
            activityID
        )
        if activityOK then
            activityInfo = result
        end
    end

    if not activityInfo then
        return nil
    end

    return {
        searchResultID = searchResultID,
        groupName = groupName or searchData.name,
        activityID = activityID,
        activityName =
            activityInfo.fullName
            or activityInfo.shortName
            or G.L("Unbekannte Aktivität"),
        activityType = GetActivityTypeLabel(activityInfo),
        difficulty = GetDifficultyLabel(activityInfo),
    }
end

local function CacheResult(searchResultID, groupName)
    local data = ReadResultData(searchResultID, groupName)
    if data then
        resultCache[searchResultID] = data
    end
end

-- ============================================================================
-- Reminder-Fenster
-- ============================================================================

local popup = CreateFrame(
    "Frame",
    "GrimoireGroupFinderReminder",
    UIParent,
    "BackdropTemplate"
)
local WIDTH = 390
popup:SetWidth(WIDTH)
popup:SetPoint("CENTER", UIParent, "CENTER", 0, 170)
popup:SetFrameStrata("DIALOG")
popup:SetFrameLevel(700)
popup:SetClampedToScreen(true)
popup:SetMovable(true)
popup:EnableMouse(true)
popup:RegisterForDrag("LeftButton")
popup:SetScript("OnDragStart", popup.StartMoving)
popup:SetScript("OnDragStop", popup.StopMovingOrSizing)

popup:Hide()
G.Skin(popup, "dialog")
G.ScaleWithUI(popup)

G.BookClose(popup)
G.CreateBanner(popup, "Gruppensucher-Hinweis")

local activityText = G.Label(popup, "GameFontHighlight")
activityText:SetPoint("TOPLEFT", popup, "TOPLEFT", 16, -86)
activityText:SetWidth(WIDTH - 32)
activityText:SetJustifyH("LEFT")
activityText:SetWordWrap(true)
G.Tint(activityText, "text")

local difficultyText = G.Label(popup, "GameFontNormal")
difficultyText:SetPoint(
    "TOPLEFT",
    activityText,
    "BOTTOMLEFT",
    0,
    -6
)
difficultyText:SetWidth(WIDTH - 32)
difficultyText:SetJustifyH("LEFT")
difficultyText:SetWordWrap(true)
G.Tint(difficultyText, "accent")

local groupText = G.Label(popup, "GameFontHighlightSmall")
groupText:SetPoint(
    "TOPLEFT",
    difficultyText,
    "BOTTOMLEFT",
    0,
    -6
)
groupText:SetWidth(WIDTH - 32)
groupText:SetJustifyH("LEFT")
groupText:SetWordWrap(true)
G.Tint(groupText, "muted")

local teleportButton = CreateFrame(
    "Button",
    nil,
    popup,
    "InsecureActionButtonTemplate, UIPanelButtonTemplate"
)
teleportButton:SetSize(220, 24)
teleportButton:SetPoint("BOTTOMLEFT", popup, "BOTTOMLEFT", 16, 14)
teleportButton:SetText(G.L("Zum Dungeon teleportieren"))
teleportButton:RegisterForClicks("AnyUp")
teleportButton:Hide()

local function ShowTeleportTooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    if not self.spellKnown then
        GameTooltip:SetText(G.L(SPELL_FAILED_NOT_KNOWN or "Zauber nicht erlernt"), 1.0, 0.25, 0.25)
    elseif self.cooldown and self.cooldown > 0 then
        GameTooltip:SetText(G.L("Dungeon-Teleport"), 1.0, 0.82, 0.0)
        GameTooltip:AddLine(G.L("Abklingzeit") .. " · " .. SecondsToTime(self.cooldown), 1.0, 0.82, 0.0)
    else
        GameTooltip:SetText(G.L("Dungeon-Teleport"), 1.0, 0.82, 0.0)
        GameTooltip:AddLine(G.L("Klicken, um zum Dungeon-Eingang zu teleportieren."), 0.9, 0.9, 0.9, true)
    end
    GameTooltip:Show()
end
teleportButton:SetScript("OnEnter", ShowTeleportTooltip)
teleportButton:SetScript("OnLeave", function()
    GameTooltip:Hide()
end)
teleportButton:SetScript("PostClick", function(self)
    if self.spellID and not self.spellKnown and UIErrorsFrame and UIErrorsFrame.AddMessage then
        UIErrorsFrame:AddMessage(SPELL_FAILED_NOT_KNOWN or G.L("Zauber nicht erlernt"), 1.0, 0.20, 0.20, 1.0)
    end
end)

local okButton = CreateFrame(
    "Button",
    nil,
    popup,
    "UIPanelButtonTemplate"
)
okButton:SetSize(100, 24)
okButton:SetText(G.L("Alles klar"))
okButton:SetScript("OnClick", function()
    popup:Hide()
end)

G.HideGroupFinderReminder = function()
    popup:Hide()
end

local timer
local function StopCountdown()
    if timer then
        timer:Cancel()
        timer = nil
    end
end

local function UpdateTeleport()
    if not popup:IsVisible() or InCombatLockdown() then
        StopCountdown()
        return
    end
    local spellID = teleportButton.spellID
    local known = G.IsDungeonTeleportKnown(spellID)
    local remaining = known and G.GetDungeonTeleportCooldown(spellID) or nil
    local cooling = remaining and remaining > 0
    local boundSpell = known and not cooling and spellID or nil
    -- Die Schaltfläche bleibt für den Tooltip erreichbar. Während der
    -- Abklingzeit und bei unbekannten Zaubern wird keine Aktion ausgelöst.
    if boundSpell ~= teleportButton.boundSpell then
        teleportButton:SetAttribute("type", boundSpell and "spell" or nil)
        teleportButton:SetAttribute("spell", boundSpell)
        teleportButton.boundSpell = boundSpell
    end
    teleportButton.spellKnown = known
    teleportButton.cooldown = remaining
    teleportButton:SetAlpha(boundSpell and 1 or 0.65)
    if cooling then
        local clock = string.format("%d:%02d:%02d", math.floor(remaining / 3600),
            math.floor(remaining / 60) % 60, remaining % 60)
        teleportButton:SetText(G.L("Abklingzeit") .. " · " .. clock)
        if not timer then timer = C_Timer.NewTicker(1, UpdateTeleport) end
    else
        StopCountdown()
        teleportButton:SetText(known and G.L("Zum Dungeon teleportieren") or G.L("Zauber nicht erlernt"))
    end
    if not teleportButton:IsShown() then
        teleportButton:Show()
        okButton:ClearAllPoints()
        okButton:SetPoint("BOTTOMRIGHT", popup, "BOTTOMRIGHT", -16, 14)
    end
    if GameTooltip:IsOwned(teleportButton) then ShowTeleportTooltip(teleportButton) end
end

function G.RefreshGroupFinderTeleport()
    if not popup:IsVisible() then return end
    popup:UnregisterAllEvents()
    if teleportButton.spellID and G.IsDungeonTeleportsEnabled() then
        if not InCombatLockdown() then
            popup:RegisterEvent("SPELL_UPDATE_COOLDOWN")
            popup:RegisterEvent("SPELLS_CHANGED")
            popup:RegisterEvent("PLAYER_REGEN_DISABLED")
            UpdateTeleport()
            return
        end
        popup:RegisterEvent("PLAYER_REGEN_ENABLED")
    end
    -- Im Kampf nur die Anzeige ausblenden. Keine Abfrage von Zauberdaten,
    -- keine Attributänderung und keine laufenden Timer.
    StopCountdown()
    teleportButton:Hide()
    okButton:ClearAllPoints()
    okButton:SetPoint("BOTTOM", popup, "BOTTOM", 0, 14)
end

popup:HookScript("OnShow", G.RefreshGroupFinderTeleport)
popup:SetScript("OnEvent", function(_, event)
    if event == "SPELL_UPDATE_COOLDOWN" or event == "SPELLS_CHANGED" then
        UpdateTeleport()
    else
        G.RefreshGroupFinderTeleport()
    end
end)
popup:SetScript("OnHide", function(self)
    self:UnregisterAllEvents()
    StopCountdown()
end)
teleportButton:HookScript("OnHide", function(self)
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end)

local function ShowReminder(data)
    if not IsEnabled() or not data then
        return
    end

    local activityName = data.activityName or G.L("Unbekannt")
    local difficulty = G.L(data.difficulty or "Unbekannt")
    activityText:SetText(string.format(
        "%s: %s",
        G.L(data.activityType or "Aktivität"),
        activityName
    ))

    difficultyText:SetText(G.L("Schwierigkeitsgrad: ") .. difficulty)

    if data.groupName and data.groupName ~= "" then
        groupText:SetText(G.L("Gruppe: ") .. data.groupName)
        groupText:Show()
    else
        groupText:Hide()
    end

    local textHeight = math.ceil(activityText:GetStringHeight()) + 6
        + math.ceil(difficultyText:GetStringHeight())
    if groupText:IsShown() then textHeight = textHeight + 6 + math.ceil(groupText:GetStringHeight()) end
    popup:SetHeight(86 + textHeight + 14 + okButton:GetHeight() + 14)
    teleportButton.spellID = G.GetDungeonTeleportSpell(data.activityName)

    -- Das Popup lässt sich schnell wegklicken. Die Annahme bleibt deshalb
    -- zusätzlich dauerhaft im Chatfenster nachvollziehbar.
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage(
            "|cffc792ea[Grimoire]|r " .. G.L("Gruppensucher") .. ": |cffffffff"
            .. activityName
            .. "|r |cffaaaaaa("
            .. difficulty
            .. ")|r"
        )
    end

    if popup:IsShown() then
        if G.IsFadingOut(popup) then G.SoftShow(popup, .18) end
        G.RefreshGroupFinderTeleport()
    else
        G.SoftShow(popup, .18)
    end
end

-- ============================================================================
-- Gruppensucher-Events
-- ============================================================================

controller:RegisterEvent("LFG_LIST_APPLICATION_STATUS_UPDATED")
controller:RegisterEvent("LFG_LIST_JOINED_GROUP")

controller:SetScript("OnEvent", function(_, event, ...)
    if event == "LFG_LIST_APPLICATION_STATUS_UPDATED" then
        local searchResultID, newStatus, oldStatus, groupName = ...

        -- Bei jeder relevanten Statusänderung den Datensatz frisch cachen.
        -- Besonders wichtig sind applied/invited, bevor Blizzard das
        -- Suchergebnis beim Beitritt aus der Liste entfernt.
        if searchResultID then
            CacheResult(searchResultID, groupName)
        end

        return
    end

    if event == "LFG_LIST_JOINED_GROUP" then
        local searchResultID, groupName = ...

        if not IsEnabled() then
            return
        end

        local data =
            (searchResultID and resultCache[searchResultID])
            or ReadResultData(searchResultID, groupName)

        if data then
            if groupName and groupName ~= "" then
                data.groupName = groupName
            end

            ShowReminder(data)
        end
    end
end)

G.RegisterOnDatabaseReady(function()
    if G.db.groupFinderReminderEnabled == nil then
        G.db.groupFinderReminderEnabled = true
    end
end)
