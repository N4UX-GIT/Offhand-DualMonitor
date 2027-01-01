-- A character's HUD check is separate from account installation and profiles.
local _, Offhand = ...
local Setup = {}
Offhand.CharacterSetup = Setup

local function Context()
    local mainhand = Offhand.Mainhand
    local geometry = mainhand and mainhand.GetGeometrySignature and mainhand:GetGeometrySignature()
    if type(geometry) ~= "string" or geometry == "" then return nil end
    return geometry, Offhand.IsGamepadUIEnabled and Offhand:IsGamepadUIEnabled() == true or false
end

local function SaveCharacterSetupSnapshot()
    if Offhand.isForever and Offhand.ForeverPersistence
        and Offhand.ForeverPersistence.SaveProfileSnapshot then
        Offhand.ForeverPersistence:SaveProfileSnapshot(true)
    end
end

local function SaveChoice(choice, complete)
    if type(OffhandCharDB) ~= "table" then return false end
    local geometry, gamepad = Context()
    if not geometry then return false end
    OffhandCharDB.characterSetup = {
        version = 1, choice = choice, complete = complete == true,
        geometrySignature = geometry, gamepad = gamepad,
    }
    if choice == "later" then
        OffhandCharDB.hudSetupReminder = nil
        OffhandCharDB.hudSetupReminderDeclined = true
    else
        OffhandCharDB.hudSetupReminderDeclined = nil
        if complete then OffhandCharDB.hudSetupReminder = nil
        else OffhandCharDB.hudSetupReminder = true end
    end
    SaveCharacterSetupSnapshot()
    return true
end

-- The HUD transfer provider's own review prompt (a status key it names), or
-- nil without one.
local function TransferReviewKey()
    local transfer = Offhand.HUDTransfer
    return transfer and type(transfer.text) == "table" and transfer.text.characterReview or nil
end

local function ActiveProfileName()
    local profile = type(OffhandCharDB) == "table" and OffhandCharDB.activeProfile
    if type(profile) == "string" and profile ~= "" then return profile end
    return "Default"
end

local function EscapeFormat(text)
    return text:gsub("%%", "%%%%")
end

local function BuildContextLines(statusKey, layoutName)
    local L = Offhand.L
    local lines = {}
    if type(L.POPUP_ACTIVE_PROFILE) == "string" and L.POPUP_ACTIVE_PROFILE:find("%s", 1, true) then
        lines[#lines + 1] = string.format(L.POPUP_ACTIVE_PROFILE, ActiveProfileName())
    end
    if type(layoutName) == "string" and layoutName ~= "" then
        local key = statusKey == "CHARACTER_SETUP_READY"
            and "CHARACTER_SETUP_AVAILABLE_HUD" or "CHARACTER_SETUP_CURRENT_HUD"
        if type(L[key]) == "string" and L[key]:find("%s", 1, true) then
            lines[#lines + 1] = string.format(L[key], layoutName)
        end
    end
    if #lines == 0 then return nil end
    return EscapeFormat(table.concat(lines, "\n"))
end

function Setup:InitializePopups(statusKey, layoutName)
    local L = Offhand.L
    local contextLines = BuildContextLines(statusKey, layoutName)
    if statusKey == "CHARACTER_SETUP_WAITING_FOR_SPAN" then
        StaticPopupDialogs.OFFHAND_CHARACTER_SETUP = {
            text = contextLines and ("%s\n\n" .. contextLines) or "%s",
            button1 = L.POPUP_BTN_GOT_IT,
            button2 = L.CHARACTER_SETUP_HIDE_SPAN_NOTICE,
            OnAccept = function() Setup.spanNoticeDismissed = true end,
            OnCancel = function(_, _, reason)
                if reason == "clicked" and type(OffhandCharDB) == "table" then
                    OffhandCharDB.hudSpanNoticeDismissed = true
                    SaveCharacterSetupSnapshot()
                end
            end,
            OnHide = function() Setup.shown = nil end,
            timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
        }
        return
    end
    local review = statusKey ~= nil and statusKey == TransferReviewKey()
    local refresh = statusKey == "CHARACTER_SETUP_REFRESH"
    local offerReuse = not review and not refresh and statusKey ~= "CHARACTER_SETUP_NO_LAYOUT"
    local function Customize()
        if InCombatLockdown and InCombatLockdown() then
            Setup:Show("CHARACTER_SETUP_RETRY")
            return
        end
        if Offhand.Wizard and Offhand.Wizard.OpenHUDSetup then
            SaveChoice("customize", false)
            Offhand.Wizard:OpenHUDSetup(review)
        else
            Setup:Show("CHARACTER_SETUP_RETRY")
        end
    end
    local baseText = review and L[statusKey] or L.CHARACTER_SETUP_TEXT
    local reviewButton
    if review then
        local transfer = Offhand.HUDTransfer
        -- The chooser has no single provider until the player picks one.
        local name = transfer.name or (not transfer.providers and transfer.id)
        reviewButton = name and string.format(L.CHARACTER_SETUP_REVIEW, name) or L.HUD_PROFILE_TITLE
    end
    StaticPopupDialogs.OFFHAND_CHARACTER_SETUP = {
        text = contextLines and (baseText .. "\n\n" .. contextLines) or baseText,
        button1 = reviewButton or refresh and L.CHARACTER_SETUP_REFRESH_BUTTON
            or offerReuse and L.CHARACTER_SETUP_USE or L.CHARACTER_SETUP_CUSTOMIZE,
        button2 = L.CHARACTER_SETUP_LATER,
        button3 = offerReuse and L.CHARACTER_SETUP_CUSTOMIZE or nil,
        OnAccept = offerReuse and function() Setup:UseExisting() end or Customize,
        OnCancel = function(_, _, reason)
            if reason == "clicked" then SaveChoice("later", true) end
        end,
        OnAlt = offerReuse and Customize or nil,
        OnHide = function() Setup.shown = nil end,
        timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
    }
end

function Setup:Show(statusKey, layoutName)
    if Offhand.IsBlizzardInputReserved and Offhand:IsBlizzardInputReserved() then
        Offhand:DeferAutomaticUIForCinematic()
        return false
    end
    if InCombatLockdown and InCombatLockdown() then
        self.pendingCombat, self.offeredContext = true, nil
        return false
    end
    self:InitializePopups(statusKey, layoutName)
    self.shown = Offhand:ShowPopup("OFFHAND_CHARACTER_SETUP", Offhand.L[statusKey]) and statusKey or nil
    return self.shown ~= nil
end

function Setup:Hide()
    Offhand:HidePopup("OFFHAND_CHARACTER_SETUP")
    self.shown = nil
    self.offeredContext = nil
end

function Setup:ReviewExisting(anchor)
    local status = Offhand.Mainhand:GetCharacterSetupLayoutStatus(true)
    if status.reason == "combat" or status.reason == "open" or status.reason == "input" then
        Offhand:Print(Offhand.L.CHARACTER_SETUP_RETRY)
        return
    end
    local choices = status.choices
    local reviewKey = TransferReviewKey()
    if status.transferReview and reviewKey and (not choices or #choices == 0) then
        return self:Show(reviewKey)
    end
    if not status.available then
        local hudStatus = Offhand.HUD and Offhand.HUD.GetForeverEditModeLayoutStatus and Offhand.HUD:GetForeverEditModeLayoutStatus()
        local activeHUD = hudStatus and (hudStatus.activeName or hudStatus.preferredName)
        return self:Show(status.reason == "span" and "CHARACTER_SETUP_WAITING_FOR_SPAN"
            or status.reason == "ownership" and "CHARACTER_SETUP_REFRESH" or "CHARACTER_SETUP_NO_LAYOUT",
            activeHUD)
    end
    local function Confirm(name)
        Offhand.Options:Confirm(string.format(Offhand.L.PROFILE_REUSE_HUD_CONFIRM, name), function()
            if self:UseExisting(name) then Offhand.Options:UpdateProfileList() end
        end)
    end
    if not choices or #choices <= 1 then return Confirm(choices and choices[1] and choices[1].name or status.name) end

    local function Label(choice)
        return string.format(Offhand.L[choice.shared and "PROFILE_HUD_SHARED" or "PROFILE_HUD_PERSONAL"], choice.name)
    end
    if MenuUtil and MenuUtil.CreateContextMenu then
        MenuUtil.CreateContextMenu(anchor, function(_, menu)
            for _, choice in ipairs(choices) do
                menu:CreateRadio(Label(choice), function(item) return item.active end,
                    function(item) Confirm(item.name) end, choice)
            end
        end)
    elseif UIDropDownMenu_Initialize and UIDropDownMenu_AddButton and ToggleDropDownMenu then
        self.layoutMenu = self.layoutMenu or CreateFrame("Frame", "OffhandProfileHUDMenu", anchor, "UIDropDownMenuTemplate")
        UIDropDownMenu_Initialize(self.layoutMenu, function()
            for _, choice in ipairs(choices) do
                local name = choice.name
                UIDropDownMenu_AddButton({text = Label(choice), checked = choice.active, func = function() Confirm(name) end}, 1)
            end
        end, "MENU")
        ToggleDropDownMenu(1, nil, self.layoutMenu, anchor, 0, 0)
    end
end

function Setup:UseExisting(expectedName)
    if not Offhand.db or not Offhand.db.enabled
        or (Offhand.IsBlizzardInputReserved and Offhand:IsBlizzardInputReserved()) then
        return false
    end
    local mainhand = Offhand.Mainhand
    local ok, layoutName, moved, changed
    if mainhand and mainhand.UseExistingEditModeLayout then
        ok, layoutName, moved, changed = mainhand:UseExistingEditModeLayout(expectedName, true)
    end
    if not ok then
        local blocked = layoutName == "combat" or layoutName == "open" or layoutName == "input"
        self:Show(blocked and "CHARACTER_SETUP_RETRY"
            or layoutName == "review" and TransferReviewKey()
            or layoutName == "ownership" and "CHARACTER_SETUP_REFRESH"
            or "CHARACTER_SETUP_NO_LAYOUT")
        return false
    end
    SaveChoice("existing", true)
    Offhand:Print(Offhand.L.CHARACTER_SETUP_REUSED)
    if changed and mainhand.PromptReload then mainhand:PromptReload() end
    return true
end

function Setup:Refresh()
    self.pendingCombat = nil
    if not Offhand.db or not Offhand.db.enabled or type(OffhandCharDB) ~= "table"
        or not Offhand.IsSetupComplete or not Offhand:IsSetupComplete()
        or not Offhand.HasBlizzardEditMode or not Offhand:HasBlizzardEditMode() then return false end
    local mainhand = Offhand.Mainhand
    if not mainhand or not mainhand.GetCharacterSetupLayoutStatus then return false end
    local wizard = Offhand.Wizard
    local library = Offhand.EditModeLibrary
    local recovery = (Offhand.WhatsNew and Offhand.WhatsNew:IsShown())
        or (library and library.HasDisplayOffer and library:HasDisplayOffer())
        or (Offhand.HUD and Offhand.HUD.foreverRecoveryPromptShown)
        or (StaticPopup_Visible and (StaticPopup_Visible("OFFHAND_FOREVER_SINGLE_SCREEN_LAYOUT")
            or StaticPopup_Visible("OFFHAND_FOREVER_RESTORE_LAYOUT")))
    local guide = Offhand.Onboarding
    if recovery then
        if self.shown then self:Hide() end
        return true
    end
    if (guide and guide.IsOpen and guide:IsOpen())
        or (wizard and wizard.IsOpen and wizard:IsOpen()) then return true end
    local geometry, gamepad = Context()
    if not geometry then return false end
    local record = OffhandCharDB.characterSetup
    if type(record) ~= "table" or record.version ~= 1 then record = nil end
    local geometryMatch = record and (Offhand.MainhandGeometry and Offhand.MainhandGeometry.SignaturesMatch
        and Offhand.MainhandGeometry.SignaturesMatch(record.geometrySignature, geometry)
        or record.geometrySignature == geometry)
    local sameContext = geometryMatch and record.gamepad == gamepad
    if sameContext and record.choice == "later" then return true end
    if not record and OffhandCharDB.hudSetupReminderDeclined then return true end
    local pending = record ~= nil or OffhandCharDB.hudSetupReminder or OffhandCharDB.mainhandLayoutDeferred
    local transfer = Offhand.HUDTransfer
    local canReview = transfer and transfer.ShowPreview and transfer.IsAvailable and transfer:IsAvailable()
    if not pending and not canReview then return false end
    local metrics = Offhand.Viewport and Offhand.Viewport:GetMetrics()
    if not metrics or Offhand._displayGeometryTransitionActive then return true end
    if InCombatLockdown and InCombatLockdown() then self.pendingCombat = true; return true end
    if Offhand.IsBlizzardInputReserved and Offhand:IsBlizzardInputReserved() then
        Offhand:DeferAutomaticUIForCinematic()
        return true
    end
    local hudStatus = Offhand.HUD and Offhand.HUD.GetForeverEditModeLayoutStatus and Offhand.HUD:GetForeverEditModeLayoutStatus()
    local fallbackHUD = hudStatus and (hudStatus.activeName or hudStatus.preferredName)
    if not metrics.isSpanned then
        if not record and OffhandCharDB.hudSetupReminder and not OffhandCharDB.hudSpanNoticeDismissed
            and not self.spanNoticeDismissed
            and self.shown ~= "CHARACTER_SETUP_WAITING_FOR_SPAN" then
            self:Show("CHARACTER_SETUP_WAITING_FOR_SPAN", fallbackHUD)
        end
        return pending and true or false
    end
    if self.shown == "CHARACTER_SETUP_WAITING_FOR_SPAN" then self:Hide() end
    local status = mainhand:GetCharacterSetupLayoutStatus()
    local review = canReview and status.transferReview
    if not pending and not review then return false end
    if status.reason == "open" or status.reason == "gamepad" then return true end
    if status.ready then
        if record and (not record.complete or not sameContext) then SaveChoice(record.choice, true) end
        if self.shown then self:Hide() end
        return true
    end
    local identity = tostring(OffhandCharDB.characterGUID or "") .. "|" .. geometry .. "|" .. tostring(gamepad)
    if self.offeredContext == identity then return true end
    self.offeredContext = identity
    return self:Show(review and TransferReviewKey()
        or (status.reason == "ownership" or status.transferReview) and "CHARACTER_SETUP_REFRESH"
        or status.available and "CHARACTER_SETUP_READY" or "CHARACTER_SETUP_NO_LAYOUT",
        status.name or fallbackHUD)
end
