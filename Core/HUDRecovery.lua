-- Edit Mode layout ownership, missing-monitor recovery, and protected HUD repair.
local _, Offhand = ...
local Recovery = {}
Offhand.HUDRecovery = Recovery

-- Support-only snapshot for profile-dependent minimap disappearance. Read the
-- visible map as well as its ownership container; minimap addons can separate
-- them. No frame hooks, writes, profile contents or automatic repairs.
function Recovery.GetMinimapVisibilityDiagnostics()
    if InCombatLockdown and InCombatLockdown() then return { "minimap=deferred:combat" } end
    local function Read(frame, method)
        local ok, value = pcall(function()
            if not frame or (frame.IsForbidden and frame:IsForbidden()) then return end
            if type(frame[method]) == "function" then return frame[method](frame) end
        end)
        if ok and not (issecretvalue and issecretvalue(value)) then return value end
    end
    local function Value(value)
        if issecretvalue and issecretvalue(value) then return "unknown" end
        if type(value) == "boolean" then return value and "yes" or "no" end
        if type(value) == "number" and value == value and math.abs(value) < math.huge then
            return string.format("%.3f", value)
        end
        if type(value) == "string" then return value:sub(1, 80) end
        return "unknown"
    end
    local function Rect(frame)
        local ok, left, bottom, width, height = pcall(function()
            if frame.IsForbidden and frame:IsForbidden() then return end
            if frame.GetRect then return frame:GetRect() end
        end)
        if not ok then return "unknown" end
        local bounds = { Value(left), Value(bottom), Value(width), Value(height) }
        for _, value in ipairs(bounds) do
            if value == "unknown" then return "unknown" end
        end
        return table.concat(bounds, "/")
    end
    local db = Offhand.db or {}
    local compatibility = Offhand.HUDCompatibility
    local function Loaded(name)
        local ok, value = pcall(function()
            return compatibility and compatibility.IsAddonPresent(name) or false
        end)
        return ok and Value(value) or "unknown"
    end
    -- Minimap owners name their segments: label:yes/no for an addon folder
    -- (present), or label:<value> read by the segment's own function.
    local owners = {}
    for _, segment in ipairs(Offhand.Bridges and Offhand.Bridges:GetDiagnosticSegments("minimap") or {}) do
        local text
        if type(segment.present) == "string" then
            text = Loaded(segment.present)
        else
            local ok, value = pcall(segment.value)
            text = ok and Value(value) or "unknown"
        end
        owners[#owners + 1] = segment.label .. ":" .. text
    end
    local reports = { "MinimapOwner=" .. table.concat(owners, ",") }
    -- Addon minimap buttons (rule minimapDiagnosticFrame) report between the
    -- minimap and the queue buttons, present or not.
    local names = { "MinimapCluster", "Minimap" }
    for _, name in ipairs(Offhand.Bridges and Offhand.Bridges:GetRuleNames("minimapDiagnosticFrame") or {}) do
        names[#names + 1] = name
    end
    names[#names + 1] = "LFGMinimapFrame"
    names[#names + 1] = "QueueStatusButton"
    for _, name in ipairs(names) do
        local frame = _G[name]
        if not frame then
            reports[#reports + 1] = name .. ".state=absent"
        else
            local parent = Read(frame, "GetParent")
            local special = "unknown"
            if type(UISpecialFrames) == "table" and #UISpecialFrames <= 256 then
                special = "no"
                for _, entry in ipairs(UISpecialFrames) do
                    if not (issecretvalue and issecretvalue(entry)) and entry == name then special = "yes"; break end
                end
            end
            reports[#reports + 1] = string.format(
                "%s.state=shown:%s,visible:%s,alpha:%s,effectiveAlpha:%s,parent:%s,parentShown:%s,parentVisible:%s,userPlaced:%s,scale:%s,savedWorkspace:%s,savedMainhand:%s,escapeRegistered:%s,rectLocal:%s",
                name, Value(Read(frame, "IsShown")), Value(Read(frame, "IsVisible")),
                Value(Read(frame, "GetAlpha")), Value(Read(frame, "GetEffectiveAlpha")),
                Value(Read(parent, "GetName")), Value(Read(parent, "IsShown")), Value(Read(parent, "IsVisible")),
                Value(Read(frame, "IsUserPlaced")), Value(Read(frame, "GetEffectiveScale")),
                db.savedWorkspacePositions and db.savedWorkspacePositions[name] and "yes" or "no",
                db.savedMainPositions and db.savedMainPositions[name] and "yes" or "no", special, Rect(frame))
        end
    end
    return reports
end

function Recovery.Install(HUD)
    local Compatibility = assert(Offhand.HUDCompatibility, "Offhand HUD compatibility must load before recovery")
    local HasCustomPartyFrames = Compatibility.HasCustomPartyFrames
    local HasBlizzardEditMode = Compatibility.HasBlizzardEditMode
    local UsesControllerInterface = Compatibility.UsesControllerInterface
    local UsesNativeGamepadInterface = Compatibility.UsesNativeGamepadInterface
    local UsesForeverEditMode = Compatibility.UsesForeverEditMode

    local function GetEditModeLayouts()
        if not C_EditMode or not C_EditMode.GetLayouts then return nil end
        local ok, data = pcall(C_EditMode.GetLayouts)
        if not ok or type(data) ~= "table" or type(data.layouts) ~= "table" then return nil end
        return data
    end

    local function SelectEditModeLayout(layoutID)
        if not layoutID or not C_EditMode or not C_EditMode.SetActiveLayout then return false end
        if Offhand.Mainhand and Offhand.Mainhand.ActivateNativeLayout then
            return Offhand.Mainhand:ActivateNativeLayout(layoutID)
        end
        return pcall(C_EditMode.SetActiveLayout, layoutID)
    end

    -- Forever reserves global identifiers 1 and 2 for Modern and Classic and a
    -- third internal slot before custom layouts. GetLayouts().layouts contains only
    -- custom entries, while activeLayout/SetActiveLayout use the global identifier.
    -- For example, layouts[3] named Offhand is activeLayout 6.
    local FOREVER_CUSTOM_LAYOUT_OFFSET = 3
    local FOREVER_MODERN_LAYOUT_ID = 1
    local FOREVER_MISMATCH_GRACE_SECONDS = 8

    local function GetForeverRecoveryFallback()
        if not UsesNativeGamepadInterface() then return FOREVER_MODERN_LAYOUT_ID, "Modern" end
        local presets = Enum and Enum.EditModePresetLayouts
        local gamepad = presets and presets.Gamepad
        if type(gamepad) == "number" then return gamepad + 1, "Gamepad" end
    end

    local function MatchesForeverRecoveryStyle(layout, fallbackName)
        local styles = Enum and Enum.InputDeviceInterfaceType
        local gamepad = styles and styles.Gamepad
        if not layout then return false end
        local isGamepad = gamepad ~= nil and layout.interfaceStyle == gamepad
        return isGamepad == (fallbackName == "Gamepad")
    end

    local function GetForeverLayoutByID(data, layoutID)
        if type(data) ~= "table" or type(data.layouts) ~= "table" then return nil end
        layoutID = tonumber(layoutID)
        if not layoutID or layoutID <= FOREVER_CUSTOM_LAYOUT_OFFSET then return nil end
        return data.layouts[layoutID - FOREVER_CUSTOM_LAYOUT_OFFSET]
    end

    local function EditModeLayoutNamesMatch(left, right)
        return type(left) == "string" and type(right) == "string"
            and string.lower(left) == string.lower(right)
    end

    local function GetActiveEditModeLayoutName()
        local manager = _G.EditModeManagerFrame
        if not manager or type(manager.GetActiveLayoutInfo) ~= "function" then return nil end
        local ok, activeInfo = pcall(manager.GetActiveLayoutInfo, manager)
        local name = ok and type(activeInfo) == "table" and activeInfo.layoutName or nil
        if type(name) ~= "string" or not name:match("%S") then return nil end
        return name
    end

    local function GetEditModeCustomLayoutOffset(data, activeName)
        local manager = _G.EditModePresetLayoutManager
        if manager and type(manager.GetCopyOfPresetLayouts) == "function" then
            local ok, presets = pcall(manager.GetCopyOfPresetLayouts, manager)
            if ok and type(presets) == "table" and #presets > 0 then return #presets end
        end
        -- If the preset manager has not materialized yet, a currently active custom
        -- layout still reveals the namespace offset without hard-coding its slot.
        local activeID = type(data) == "table" and tonumber(data.activeLayout) or nil
        if activeID and type(activeName) == "string" and type(data.layouts) == "table" then
            for index, layout in ipairs(data.layouts) do
                if EditModeLayoutNamesMatch(layout and layout.layoutName, activeName) then
                    local offset = activeID - index
                    if offset >= 0 then return offset end
                end
            end
        end
        -- All supported Blizzard Edit Mode branches reserve three preset/global
        -- identifiers before custom layouts. The live preset count above remains
        -- authoritative if a future branch changes that topology.
        return FOREVER_CUSTOM_LAYOUT_OFFSET
    end

    -- Retail and Anniversary can briefly restore the wrong active layout during
    -- login. Remember the player's last explicit selection per character so a
    -- later mismatch can be repaired without imposing one account-wide layout
    -- name on every class. Forever intentionally keeps its separate, click-driven
    -- missing-monitor recovery path and never writes this preference.
    local function RememberCharacterEditModeLayout(layoutID)
        if UsesForeverEditMode() or type(OffhandCharDB) ~= "table" then return nil end

        local name
        local data = GetEditModeLayouts()
        local index = tonumber(layoutID)
        local layout = data and index and data.layouts[index]
        if layout and type(layout.layoutName) == "string" and layout.layoutName:match("%S") then
            name = layout.layoutName
        else
            name = GetActiveEditModeLayoutName()
        end

        if name and Offhand.Mainhand and Offhand.Mainhand.IsCharacterEditModeLayoutAllowed
            and not Offhand.Mainhand:IsCharacterEditModeLayoutAllowed(name) then return nil end
        if name then OffhandCharDB.editModeLayoutName = name end
        return name
    end

    local function HookCharacterEditModeSelection()
        if UsesForeverEditMode() or HUD.characterEditModeSelectionHooked
            or not _G.EditModeManagerFrame
            or type(_G.EditModeManagerFrame.HookScript) ~= "function" then return end

        HUD.characterEditModeSelectionHooked = true
        _G.EditModeManagerFrame:HookScript("OnShow", function()
            HUD.characterEditModeManagerWasShown = true
            HUD.characterEditModeStartLayoutName = GetActiveEditModeLayoutName()
        end)
        _G.EditModeManagerFrame:HookScript("OnHide", function()
            if not HUD.characterEditModeManagerWasShown then return end
            HUD.characterEditModeManagerWasShown = nil
            local startName = HUD.characterEditModeStartLayoutName
            HUD.characterEditModeStartLayoutName = nil
            -- Read after Blizzard finishes its close/save transaction. Observing
            -- the manager avoids treating login-time API activity as a deliberate
            -- player choice.
            local function SettledSelection()
                local name = RememberCharacterEditModeLayout()
                if name and name ~= startName and Offhand.Mainhand
                    and Offhand.Mainhand.RememberWindowModeLayoutSelection then
                    Offhand.Mainhand:RememberWindowModeLayoutSelection(name)
                end
                if Offhand.Mainhand and Offhand.Mainhand.UpdateWindowModeLayout and Offhand.ApplyFullLayout then
                    Offhand:ApplyFullLayout()
                end
            end
            if C_Timer and C_Timer.After then C_Timer.After(0, SettledSelection)
            else SettledSelection() end
        end)
    end

    local function FindForeverLayoutByName(data, layoutName)
        if type(data) ~= "table" or type(data.layouts) ~= "table" or type(layoutName) ~= "string" then return nil end
        for index, layout in ipairs(data.layouts) do
            if layout and EditModeLayoutNamesMatch(layout.layoutName, layoutName) then
                return layout, index + FOREVER_CUSTOM_LAYOUT_OFFSET
            end
        end
    end

    local function ResolveForeverLayoutID(data, savedID, savedName)
        local numericID = tonumber(savedID)
        local layout = GetForeverLayoutByID(data, numericID)
        if layout and (not savedName or EditModeLayoutNamesMatch(layout.layoutName, savedName)) then
            return numericID, layout
        end
        local namedLayout, namedID = FindForeverLayoutByName(data, savedName)
        if namedID then return namedID, namedLayout end
        -- A remembered name is stronger evidence than a stale numeric slot. If the
        -- named layout no longer exists, never select whichever unrelated layout
        -- happens to occupy its former ID.
        if type(savedName) == "string" then return nil end
        return numericID, layout
    end

    local function PersistForeverEditModeState()
        local persistence = Offhand.ForeverPersistence
        if persistence and persistence.SaveProfileSnapshot then
            persistence:SaveProfileSnapshot(true)
        end
    end

    local function PrepareForeverEditModeState(data, metrics)
        if not UsesForeverEditMode() or type(OffhandCharDB) ~= "table"
            or type(data) ~= "table" then return nil end

        local nameKey, idKey = Offhand:GetForeverLayoutKeys(UsesNativeGamepadInterface())
        local changed = false
        local activeID = tonumber(data.activeLayout)
        -- Earlier versions used the keyboard slots for both input styles.
        -- Migrate only a named custom layout whose style Blizzard identifies.
        local oldName = OffhandCharDB.foreverEditModeLayoutName
        if oldName then
            local oldID, oldLayout = ResolveForeverLayoutID(data, OffhandCharDB.foreverEditModeLayoutID, oldName)
            if MatchesForeverRecoveryStyle(oldLayout, "Gamepad") then
                if not OffhandCharDB.foreverEditModeLayoutNameGamepad then
                    OffhandCharDB.foreverEditModeLayoutNameGamepad = oldLayout.layoutName
                    OffhandCharDB.foreverEditModeLayoutIDGamepad = oldID
                end
                OffhandCharDB.foreverEditModeLayoutName, OffhandCharDB.foreverEditModeLayoutID = nil, nil
                changed = true
            end
        end
        local legacy = OffhandCharDB.foreverEditModeLegacyRecovery
        if type(legacy) == "table" then
            local restoreID, restoreLayout = ResolveForeverLayoutID(
                data, legacy.restoreLayoutID, legacy.restoreLayoutName)
            local fallbackID = tonumber(legacy.fallbackLayoutID) or FOREVER_MODERN_LAYOUT_ID
            if restoreID and restoreLayout
                and (activeID == restoreID or activeID == fallbackID) then
                local legacyNameKey, legacyIDKey = Offhand:GetForeverLayoutKeys(MatchesForeverRecoveryStyle(restoreLayout, "Gamepad"))
                OffhandCharDB[legacyNameKey], OffhandCharDB[legacyIDKey] = restoreLayout.layoutName, restoreID
                OffhandCharDB.foreverEditModeRecovery = {
                    restoreLayoutID = restoreID,
                    restoreLayoutName = restoreLayout.layoutName,
                    fallbackLayoutID = fallbackID,
                    fallbackLayoutName = type(legacy.fallbackLayoutName) == "string"
                        and legacy.fallbackLayoutName or "Modern",
                }
            end
            OffhandCharDB.foreverEditModeLegacyRecovery = nil
            changed = true
        end

        local preferredName = OffhandCharDB[nameKey]
        local preferredID, preferredLayout = ResolveForeverLayoutID(
            data, OffhandCharDB[idKey], preferredName)
        -- A persisted fallback belongs to the suite that created it. If the
        -- player changed HUDs while on Modern, offer only the new suite's row.
        -- Its numeric slot may have shifted after an account layout was added.
        local main = Offhand.Mainhand
        local ticket = OffhandCharDB.foreverEditModeRecovery
        if preferredLayout and metrics and metrics.isSpanned and metrics.companionTopology
            and activeID == FOREVER_MODERN_LAYOUT_ID and not UsesNativeGamepadInterface()
            and main and main.MatchRecoverySuite
            and (not ticket or (type(ticket) == "table" and ticket.restoreLayoutName == preferredName)) then
            local _, replacement, id = main:MatchRecoverySuite(preferredName, data)
            if replacement and id then
                preferredID, preferredLayout = id, GetForeverLayoutByID(data, id)
                main:RememberRecoverySuite(replacement, id)
                if ticket then ticket.restoreLayoutName, ticket.restoreLayoutID = replacement.generatedName, id end
                changed = true
            end
        end
        if preferredLayout then
            if preferredName ~= preferredLayout.layoutName or preferredID ~= OffhandCharDB[idKey] then
                OffhandCharDB[nameKey] = preferredLayout.layoutName
                OffhandCharDB[idKey] = preferredID
                changed = true
            end
        elseif not preferredName and metrics and metrics.companionTopology and metrics.isSpanned then
            -- Safe upgrade path: a healthy exact span with an active custom layout
            -- is unambiguous. Built-in Modern/Classic layouts are never adopted.
            local activeLayout = GetForeverLayoutByID(data, activeID)
            if MatchesForeverRecoveryStyle(activeLayout, UsesNativeGamepadInterface() and "Gamepad" or "Modern")
                and type(activeLayout.layoutName) == "string" then
                OffhandCharDB[nameKey] = activeLayout.layoutName
                OffhandCharDB[idKey] = activeID
                preferredID, preferredLayout = activeID, activeLayout
                changed = true
            end
        end

        if changed then PersistForeverEditModeState() end
        return preferredID, preferredLayout
    end

    function HUD:GetForeverEditModeLayoutStatus()
        local data = GetEditModeLayouts()
        local character = type(OffhandCharDB) == "table" and OffhandCharDB or nil
        local activeID = data and tonumber(data.activeLayout) or nil
        local activeLayout = data and GetForeverLayoutByID(data, activeID) or nil
        local nameKey, idKey = Offhand:GetForeverLayoutKeys(UsesNativeGamepadInterface())
        local preferredName = character and character[nameKey] or nil
        local preferredID, preferredLayout
        if data then
            preferredID, preferredLayout = ResolveForeverLayoutID(
                data, character and character[idKey], preferredName)
        end
        return {
            preferredName = preferredName,
            preferredID = preferredID,
            preferredAvailable = preferredLayout ~= nil,
            activeName = activeLayout and activeLayout.layoutName or nil,
            activeID = activeID,
            activeIsCustom = activeLayout ~= nil,
            activeMatches = preferredID ~= nil and activeID == preferredID,
            recoveryPending = character and type(character.foreverEditModeRecovery) == "table" or false,
        }
    end

    function HUD:UseCurrentForeverEditModeLayout()
        if not UsesForeverEditMode() then return false, "client" end
        if InCombatLockdown() then return false, "combat" end
        if type(OffhandCharDB) ~= "table" then return false, "state" end
        local data = GetEditModeLayouts()
        if not data then return false, "unavailable" end
        local activeID = tonumber(data.activeLayout)
        local layout = GetForeverLayoutByID(data, activeID)
        if not layout or type(layout.layoutName) ~= "string" then return false, "builtin" end

        local nameKey, idKey = Offhand:GetForeverLayoutKeys(UsesNativeGamepadInterface())
        OffhandCharDB[nameKey] = layout.layoutName
        OffhandCharDB[idKey] = activeID
        local generated = OffhandCharDB.mainhandLayout
        if type(generated) == "table"
            and EditModeLayoutNamesMatch(generated.generatedName, layout.layoutName) then
            generated.generatedID = activeID
            generated.activationPending = nil
        end
        OffhandCharDB.foreverEditModeLegacyRecovery = nil
        OffhandCharDB.foreverEditModeRecovery = nil
        self.foreverRecoveryPromptShown = nil
        if Offhand.HideForeverLayoutRecoveryPrompt then
            Offhand:HideForeverLayoutRecoveryPrompt("fallback")
            Offhand:HideForeverLayoutRecoveryPrompt("restore")
        end
        PersistForeverEditModeState()
        return true, layout.layoutName
    end

    local function IsForeverSingleScreenRecovery(metrics)
        if Offhand.Viewport and Offhand.Viewport.IsSingleScreenRecovery then
            return Offhand.Viewport:IsSingleScreenRecovery(metrics)
        end
        return metrics and not metrics.isSpanned
            and metrics.topologyStatus == "MISMATCH" or false
    end

    function HUD:IsForeverLayoutRecoveryHandlingSpan(metrics)
        if not UsesForeverEditMode() then return false end
        local library = Offhand.EditModeLibrary
        if library and library.HasDisplayOffer and library:HasDisplayOffer() then return true end
        if self.foreverRecoveryPromptShown then return true end
        if not IsForeverSingleScreenRecovery(metrics) then return false end
        -- The recovery prompt includes the span instructions. Keep the
        -- separate notice out while waiting and after the player has chosen.
        return self.foreverMismatchConfirmationPending or self.foreverMismatchDeclined
            or (type(OffhandCharDB) == "table" and type(OffhandCharDB.foreverEditModeRecovery) == "table")
    end

    local function ScheduleForeverRecoveryRetry(self, delay)
        if not C_Timer or not C_Timer.After or self.foreverRecoveryRetryPending then return end
        self.foreverRecoveryRetryPending = true
        C_Timer.After(delay or 1, function()
            self.foreverRecoveryRetryPending = nil
            local current = Offhand.Viewport and Offhand.Viewport.GetMetrics and Offhand.Viewport:GetMetrics()
            self:UpdateForeverRecoveryLayout(current)
        end)
    end

    local function RefreshReleaseGuide()
        if Offhand.WhatsNew then Offhand.WhatsNew:RefreshForeverRecovery() end
    end

    local function ScheduleForeverMismatchConfirmation(self)
        if not C_Timer or not C_Timer.After or self.foreverMismatchConfirmationPending then return end
        self.foreverMismatchConfirmationPending = true
        RefreshReleaseGuide()
        local function ConfirmMismatch()
            self.foreverMismatchConfirmationPending = nil
            local current = Offhand.Viewport and Offhand.Viewport.GetMetrics and Offhand.Viewport:GetMetrics()
            if IsForeverSingleScreenRecovery(current) then
                self.foreverMismatchConfirmed = true
                self:UpdateForeverRecoveryLayout(current)
                -- The player may have changed Edit Mode layouts during the
                -- grace period. Release display guidance if recovery no longer applies.
                if not self:IsForeverLayoutRecoveryHandlingSpan(current)
                    and not InCombatLockdown() and Offhand.RefreshCompanionNoticeState then
                    Offhand:RefreshCompanionNoticeState(current)
                end
            else
                self.foreverMismatchConfirmed = nil
                self.foreverMismatchDeclined = nil
                if Offhand.HideForeverLayoutRecoveryPrompt then
                    Offhand:HideForeverLayoutRecoveryPrompt("fallback")
                end
            end
            RefreshReleaseGuide()
        end
        C_Timer.After(FOREVER_MISMATCH_GRACE_SECONDS, function()
            if InCombatLockdown() and Offhand.RunOrQueueCombat then
                Offhand:RunOrQueueCombat(ConfirmMismatch)
            else
                ConfirmMismatch()
            end
        end)
    end

    local function OfferRestoredLayoutRefresh(name)
        if not Offhand.Mainhand or not Offhand.Mainhand.CanRefreshRestoredLayout
            or not Offhand.ShowPopup or not C_Timer or not C_Timer.After then return end
        -- Let the Restore popup finish closing. No protected write is made
        -- until the player explicitly chooses Refresh on a still-current row.
        C_Timer.After(0, function()
            if Offhand._mainhandLayoutAttentionDismissed
                or (Offhand._gamepadSafePopup and Offhand._gamepadSafePopup.popupKey)
                or not Offhand.Mainhand or not Offhand.Mainhand.CanRefreshRestoredLayout
                or not Offhand.Mainhand:CanRefreshRestoredLayout(name) then return end
            Offhand:ShowPopup("OFFHAND_MAINHAND_LAYOUT_ATTENTION", nil, nil, name)
        end)
    end

    -- A suite may own both the active account layout and its single-screen
    -- replacement. When disabled, the same bridge can identify an orphaned
    -- copy for the separate Modern offer.
    local function SuiteOwnsLayout(row, predicate)
        local bridges = Offhand.Bridges
        if not row or type(row.layoutName) ~= "string" or not MatchesForeverRecoveryStyle(row, "Modern")
            or not bridges or not bridges.GetRoleEntries or UsesNativeGamepadInterface()
            or (UsesControllerInterface and UsesControllerInterface()) then return false end
        for _, entry in ipairs(bridges:GetRoleEntries("hud.layoutSignature")) do
            if type(entry[predicate]) == "function" then
                local ok, managed = pcall(entry[predicate], row)
                if ok and managed == true then return true end
            end
        end
        return false
    end

    local inactiveOffer, keptInactive
    local function InactiveLayout(metrics, data)
        if not metrics or metrics.isSpanned ~= false or Offhand._loggingOut
            or Offhand._displayGeometryTransitionActive or not Offhand.db or not Offhand.db.enabled
            or type(OffhandCharDB) ~= "table" or OffhandCharDB.foreverEditModeRecovery then return end
        local id = data and tonumber(data.activeLayout)
        local row = GetForeverLayoutByID(data, id)
        if SuiteOwnsLayout(row, "ownsInactiveLayout") then return row.layoutName, id end
    end

    local function OfferModernForInactiveLayout(self, metrics, data)
        local name, id = InactiveLayout(metrics, data)
        if inactiveOffer and (name ~= inactiveOffer.restoreLayoutName or id ~= inactiveOffer.restoreLayoutID
            or self.foreverRecoveryPromptShown ~= "fallback") then
            inactiveOffer = nil
            if self.foreverRecoveryPromptShown == "fallback" then
                self.foreverRecoveryPromptShown = nil
                if Offhand.HideForeverLayoutRecoveryPrompt then Offhand:HideForeverLayoutRecoveryPrompt("fallback") end
            end
        end
        if not name then keptInactive = nil; return false end
        if self.foreverRecoveryPromptShown or keptInactive == name or not Offhand.ShowForeverLayoutRecoveryPrompt
            or (Offhand._gamepadSafePopup and Offhand._gamepadSafePopup.popupKey)
            or (EditModeManagerFrame and EditModeManagerFrame:IsShown()) then return true end
        inactiveOffer = {inactive=true, restoreLayoutID=id, restoreLayoutName=name,
            fallbackLayoutID=FOREVER_MODERN_LAYOUT_ID, fallbackLayoutName="Modern"}
        self.foreverRecoveryPromptShown = "fallback"
        if Offhand:ShowForeverLayoutRecoveryPrompt("fallback", name, "Modern", metrics, inactiveOffer) == false then
            self.foreverRecoveryPromptShown, inactiveOffer = nil, nil
        end
        return true
    end

    -- Modern can be selected while Offhand is disabled, leaving no fallback
    -- ticket. Only offer the remembered personal HUD on the exact Companion
    -- span. The offer lives in the popup, never in the character's settings.
    local keepModern
    local function CheckModernOffer(candidate, metrics)
        local db, mainhand, library = OffhandCharDB, Offhand.Mainhand, Offhand.EditModeLibrary
        if keepModern or Offhand._loggingOut or not metrics or not metrics.isSpanned
            or not metrics.companionTopology or metrics.topologyStatus ~= "READY"
            or type(db) ~= "table" or db.foreverEditModeRecovery
            or not mainhand or not mainhand.CanRefreshRestoredLayout then return false end
        local nameKey, idKey = Offhand:GetForeverLayoutKeys(false)
        if mainhand.MatchRecoverySuite and not mainhand:MatchRecoverySuite(candidate.restoreLayoutName) then return false end
        if db[nameKey] ~= candidate.restoreLayoutName or tonumber(db[idKey]) ~= candidate.restoreLayoutID
            or (library and library.DisplayRequest and library:DisplayRequest()) then return false end
        return mainhand:CanRefreshRestoredLayout(candidate.restoreLayoutName, true, candidate)
    end

    local temporaryOffer, declinedHUD
    local function OfferTemporaryHUD(self, metrics, data)
        local main = Offhand.Mainhand
        if not main or not main.TemporaryHUDChoice or not OffhandCharDB then return end
        local choice = main:TemporaryHUDChoice(metrics)
        if temporaryOffer and (not choice or choice.kind ~= temporaryOffer.kind
            or choice.from ~= temporaryOffer.from or choice.to ~= temporaryOffer.to
            or not self.foreverRecoveryPromptShown) then
            local kind = temporaryOffer.kind
            temporaryOffer, self.foreverRecoveryPromptShown = nil, nil
            Offhand:HideForeverLayoutRecoveryPrompt(kind)
        end
        if not choice then
            declinedHUD = nil
            return choice == false
        end
        if choice.kind == "fallback" and SuiteOwnsLayout(GetForeverLayoutByID(data, data.activeLayout), "ownsActiveLayout") then return end
        if declinedHUD == choice.from or temporaryOffer then return true end
        if self.foreverRecoveryPromptShown or not Offhand.ShowForeverLayoutRecoveryPrompt then return end
        temporaryOffer, self.foreverRecoveryPromptShown = choice, choice.kind
        if Offhand:ShowForeverLayoutRecoveryPrompt(choice.kind, choice.to, choice.to, metrics, choice) == false then
            temporaryOffer, self.foreverRecoveryPromptShown = nil, nil
        end
        return true
    end

    -- Forever's protected HUD is owned by Blizzard Edit Mode. A layout saved for a
    -- 4000x2560 span remains active if a display disappears, so Blizzard clamps its
    -- anchors into a readable but malformed single-screen arrangement. Forever only
    -- accepts the protected layout change from a hardware event, so remember enough
    -- state and present a player-click prompt for both fallback and restoration. If
    -- the player chooses another layout during recovery, that explicit choice wins.
    function HUD:UpdateForeverRecoveryLayout(metrics)
        -- ApplyFullLayout can run before the resize is committed. Building
        -- the prompt then loses the ownership preflight even without links.
        if not UsesForeverEditMode() or not Offhand.db or not Offhand.db.enabled
            or InCombatLockdown() or not metrics or Offhand._displayGeometryTransitionActive then return end
        if metrics.isSpanned == false then keepModern = nil end

        local library = Offhand.EditModeLibrary
        if library and library.ObserveDisplay then
            -- A Companion resize can leave the old recovery card occupying
            -- the popup host. Retire only the opposite mode's stale card.
            local prior = self.foreverRecoveryPromptShown
            if (metrics.isSpanned == true and prior == "fallback")
                or (metrics.isSpanned == false and prior == "restore") then
                Offhand:HideForeverLayoutRecoveryPrompt(prior)
                self.foreverRecoveryPromptShown = nil
            end
            if library:ObserveDisplay(metrics) then
                if self.foreverRecoveryPromptShown then Offhand:HideForeverLayoutRecoveryPrompt(prior) end
                if prior or OffhandCharDB and OffhandCharDB.foreverEditModeRecovery then
                    self:CancelForeverRecoveryChoice()
                end
                return
            end
        end
        local data = GetEditModeLayouts()
        if not data then
            ScheduleForeverRecoveryRetry(self, 2)
            return
        end

        if OfferTemporaryHUD(self, metrics, data) then return end
        if OfferModernForInactiveLayout(self, metrics, data) then return end
        local fallbackID, fallbackName = GetForeverRecoveryFallback()
        if not fallbackID then return end
        local activeID = tonumber(data.activeLayout)
        local active = GetForeverLayoutByID(data, activeID)
        local activeName = active and active.layoutName
        local preferredID, preferredLayout = PrepareForeverEditModeState(data, metrics)
        local nameKey = Offhand:GetForeverLayoutKeys(UsesNativeGamepadInterface())
        local preferredName = preferredLayout and preferredLayout.layoutName
            or (type(OffhandCharDB) == "table" and OffhandCharDB[nameKey] or nil)
        local recovery = type(OffhandCharDB) == "table" and OffhandCharDB.foreverEditModeRecovery or nil
        if not recovery and self.foreverRecoveryPromptShown == "restore"
            and (activeID ~= FOREVER_MODERN_LAYOUT_ID or fallbackID ~= activeID
                or not metrics.isSpanned or not metrics.companionTopology) then
            self.foreverRecoveryPromptShown = nil
            if Offhand.HideForeverLayoutRecoveryPrompt then Offhand:HideForeverLayoutRecoveryPrompt("restore") end
            return
        end
        if type(recovery) == "table" and tonumber(recovery.fallbackLayoutID) ~= fallbackID then
            OffhandCharDB.foreverEditModeRecovery = nil
            self.foreverMismatchConfirmed = nil
            self.foreverMismatchDeclined = nil
            self.foreverRecoveryPromptShown = nil
            if Offhand.HideForeverLayoutRecoveryPrompt then
                Offhand:HideForeverLayoutRecoveryPrompt("fallback")
                Offhand:HideForeverLayoutRecoveryPrompt("restore")
            end
            PersistForeverEditModeState()
            return
        end

        if IsForeverSingleScreenRecovery(metrics) then
            if SuiteOwnsLayout(active, "ownsActiveLayout") then
                -- A prior build may already have offered Modern for this
                -- exact row. Leave other saved layouts and tickets intact.
                self.foreverMismatchConfirmed = nil
                if recovery and EditModeLayoutNamesMatch(activeName, recovery.restoreLayoutName) then
                    if self.foreverRecoveryPromptShown == "fallback" and Offhand.HideForeverLayoutRecoveryPrompt then
                        Offhand:HideForeverLayoutRecoveryPrompt("fallback")
                    end
                    self:CancelForeverRecoveryChoice()
                end
                return
            end
            if not recovery then
                if not preferredID or activeID ~= preferredID
                    or not EditModeLayoutNamesMatch(activeName, preferredName)
                    or not MatchesForeverRecoveryStyle(active, fallbackName) then return end
                if self.foreverMismatchDeclined then return end
                if not self.foreverMismatchConfirmed then
                    ScheduleForeverMismatchConfirmation(self)
                    return
                end
                recovery = {
                    restoreLayoutID = activeID,
                    restoreLayoutName = activeName,
                    fallbackLayoutID = fallbackID,
                    fallbackLayoutName = fallbackName,
                }
            end
            if activeID == tonumber(recovery.restoreLayoutID)
                and self.foreverRecoveryPromptShown ~= "fallback" then
                -- The original spanned layout can return after a restart.
                -- Prefer the linked single-screen copy over the stock preset.
                if library and library.ObserveDisplay and library:ObserveDisplay(metrics, true) then
                    if OffhandCharDB.foreverEditModeRecovery then self:CancelForeverRecoveryChoice() end
                    return
                end
                if not OffhandCharDB.foreverEditModeRecovery then
                    OffhandCharDB.foreverEditModeRecovery = recovery
                    PersistForeverEditModeState()
                end
                self.foreverRecoveryPromptShown = "fallback"
                if Offhand.ShowForeverLayoutRecoveryPrompt
                    and Offhand:ShowForeverLayoutRecoveryPrompt("fallback", recovery.restoreLayoutName, fallbackName, metrics) == false then
                    self.foreverRecoveryPromptShown = nil
                end
                RefreshReleaseGuide()
            end
            return
        end


        self.foreverMismatchConfirmed = nil
        self.foreverMismatchDeclined = nil

        if not recovery and metrics.isSpanned and activeID == preferredID and activeName
            and activeName == preferredName and not self.foreverRecoveryPromptShown then
            OfferRestoredLayoutRefresh(activeName)
        elseif not recovery and activeID == FOREVER_MODERN_LAYOUT_ID and fallbackID == activeID
            and preferredID and MatchesForeverRecoveryStyle(preferredLayout, fallbackName)
            and not self.foreverRecoveryPromptShown and Offhand.ShowForeverLayoutRecoveryPrompt
            and not (Offhand._gamepadSafePopup and Offhand._gamepadSafePopup.popupKey) then
            local candidate = {restoreLayoutID=preferredID, restoreLayoutName=preferredName,
                fallbackLayoutID=fallbackID, fallbackLayoutName=fallbackName}
            local eligible, action = CheckModernOffer(candidate, metrics)
            if not eligible then return end
            candidate.restoreOnly = action == "restore"
            self.foreverRecoveryPromptShown = "restore"
            if Offhand:ShowForeverLayoutRecoveryPrompt("restore", preferredName, fallbackName, metrics, candidate) == false then
                self.foreverRecoveryPromptShown = nil
            end
            RefreshReleaseGuide()
        elseif recovery and metrics.isSpanned then
            local restoreID, restoreLayout = ResolveForeverLayoutID(
                data, recovery.restoreLayoutID, recovery.restoreLayoutName)
            if restoreID and restoreLayout then
                local changed = recovery.restoreLayoutID ~= restoreID
                    or recovery.restoreLayoutName ~= restoreLayout.layoutName
                recovery.restoreLayoutID = restoreID
                recovery.restoreLayoutName = restoreLayout.layoutName
                if changed then PersistForeverEditModeState() end
            end
            local fallbackMatches = activeID == tonumber(recovery.fallbackLayoutID)
            if activeID == restoreID then
                OffhandCharDB.foreverEditModeRecovery = nil
                PersistForeverEditModeState()
                self.foreverRecoveryPromptShown = nil
                if Offhand.HideForeverLayoutRecoveryPrompt then
                    Offhand:HideForeverLayoutRecoveryPrompt("fallback")
                    Offhand:HideForeverLayoutRecoveryPrompt("restore")
                end
                OfferRestoredLayoutRefresh(recovery.restoreLayoutName)
                return
            end
            if not fallbackMatches or not restoreID or not MatchesForeverRecoveryStyle(restoreLayout, fallbackName) then
                -- A different active layout means the player made an explicit
                -- choice during recovery. Do not replace it.
                OffhandCharDB.foreverEditModeRecovery = nil
                PersistForeverEditModeState()
                self.foreverRecoveryPromptShown = nil
                if Offhand.HideForeverLayoutRecoveryPrompt then
                    Offhand:HideForeverLayoutRecoveryPrompt("fallback")
                    Offhand:HideForeverLayoutRecoveryPrompt("restore")
                end
                return
            end
            local main = Offhand.Mainhand
            if fallbackID == FOREVER_MODERN_LAYOUT_ID and main and main.MatchRecoverySuite
                and not main:MatchRecoverySuite(recovery.restoreLayoutName) then
                if self.foreverRecoveryPromptShown == "restore" then
                    self.foreverRecoveryPromptShown = nil
                    Offhand:HideForeverLayoutRecoveryPrompt("restore")
                end
                return
            end
            if self.foreverRecoveryPromptShown ~= "restore" then
                if library and library.ObserveDisplay and library:ObserveDisplay(metrics, true) then
                    self:CancelForeverRecoveryChoice()
                    return
                end
                self.foreverRecoveryPromptShown = "restore"
                if Offhand.ShowForeverLayoutRecoveryPrompt
                    and Offhand:ShowForeverLayoutRecoveryPrompt("restore", recovery.restoreLayoutName, fallbackName) == false then
                    self.foreverRecoveryPromptShown = nil
                end
                RefreshReleaseGuide()
            end
        end
    end

    -- Forever marks layout switching AllowedWhenUntainted. Calls made from addon
    -- timers are ignored, while the same call succeeds from a player click. These
    -- methods are invoked only by the recovery popup buttons.
    function HUD:ApplyForeverRecoveryChoice(choice, approval)
        local session = type(approval) == "table" and approval.session
        if session and session.temporary then
            if session ~= temporaryOffer or session.kind ~= choice or InCombatLockdown() then return end
            temporaryOffer, self.foreverRecoveryPromptShown = nil, nil
            if Offhand.Mainhand:ApplyTemporaryHUD(session, Offhand.Viewport:GetMetrics()) then
                OffhandCharDB.foreverEditModeRecovery = nil
                Offhand.Mainhand:RefreshModernRoots()
                PersistForeverEditModeState()
            else
                Offhand:Print(Offhand.L["LAYOUT_RESTORE_FAILED"])
            end
            return
        end
        if session and session.inactive then
            if session ~= inactiveOffer or self.foreverRecoveryPromptShown ~= "fallback" then return end
            inactiveOffer = nil
        end
        if session then self.foreverRecoveryPromptShown = nil end
        if InCombatLockdown() or type(OffhandCharDB) ~= "table" then return end
        if session and not session.inactive then
            local eligible, action = CheckModernOffer(session, Offhand.Viewport:GetMetrics())
            if choice ~= "restore" or not eligible or session.restoreOnly ~= (action == "restore") then return end
            if session.restoreOnly or approval.restoreOnly then approval = false end
        end
        local recovery = session or OffhandCharDB.foreverEditModeRecovery
        if type(recovery) ~= "table" then return end
        local fallbackID, fallbackName = GetForeverRecoveryFallback()
        if not fallbackID or tonumber(recovery.fallbackLayoutID) ~= fallbackID then return end
        local data = GetEditModeLayouts()
        if not data then return end
        if session and session.inactive then
            if choice ~= "fallback" or not UsesForeverEditMode()
                or (EditModeManagerFrame and EditModeManagerFrame:IsShown()) then return end
            local name, id = InactiveLayout(Offhand.Viewport:GetMetrics(), data)
            if name ~= session.restoreLayoutName or id ~= session.restoreLayoutID then return end
        end
        local restoreID, layout = ResolveForeverLayoutID(data, recovery.restoreLayoutID, recovery.restoreLayoutName)
        if not restoreID or not MatchesForeverRecoveryStyle(layout, fallbackName) then return end
        local activeID = tonumber(data.activeLayout)
        local targetID
        if choice == "restore" and activeID == fallbackID then
            local main = Offhand.Mainhand
            if fallbackID == FOREVER_MODERN_LAYOUT_ID and main and main.MatchRecoverySuite
                and not main:MatchRecoverySuite(layout.layoutName) then return end
            if session and (restoreID ~= session.restoreLayoutID or layout.layoutName ~= session.restoreLayoutName) then
                return
            end
            if approval and (type(approval) ~= "table" or approval.id ~= restoreID
                or approval.name ~= layout.layoutName or not Offhand.Mainhand or not Offhand.Mainhand.CanRefreshRestoredLayout
                or (not session and not Offhand.Mainhand:CanRefreshRestoredLayout(approval.name, true))) then
                self.foreverRecoveryPromptShown = nil
                ScheduleForeverRecoveryRetry(self, .1)
                return
            end
            -- Applying the old row first leaves its protected units at the
            -- previous coordinates until reload. Save the refreshed copy
            -- while Modern is active, then activate that copy once.
            if approval and activeID == FOREVER_MODERN_LAYOUT_ID then
                local valid, action = Offhand.Mainhand:CanRefreshRestoredLayout(approval.name, true, session)
                if valid and action == "project" then
                    self.foreverRecoveryPromptShown = nil
                    Offhand:RefreshRestoredHUDLayout(approval.name, approval)
                    return
                end
            end
            targetID = restoreID
            recovery.restoreLayoutID = restoreID
            recovery.restoreLayoutName = layout.layoutName
        elseif choice == "fallback" and activeID == restoreID then
            if SuiteOwnsLayout(layout, "ownsActiveLayout") then return end
            targetID = fallbackID
        end
        if not targetID then return end
        SelectEditModeLayout(targetID)
        if Offhand.Mainhand and Offhand.Mainhand.RefreshModernRoots then
            Offhand.Mainhand:RefreshModernRoots()
        end
        self.foreverRecoveryPromptShown = nil
        local confirmed = GetEditModeLayouts()
        if choice == "restore" and confirmed and tonumber(confirmed.activeLayout) == targetID then
            if not session then
                OffhandCharDB.foreverEditModeRecovery = nil
                PersistForeverEditModeState()
            end
            if approval == false then
                if not session or not session.restoreOnly then Offhand._mainhandLayoutAttentionDismissed = true end
            elseif not (approval and Offhand:RefreshRestoredHUDLayout(approval.name)) then
                OfferRestoredLayoutRefresh(recovery.restoreLayoutName)
            end
            return
        end
        if C_Timer and C_Timer.After then
            C_Timer.After(0.1, function()
                local current = Offhand.Viewport and Offhand.Viewport.GetMetrics and Offhand.Viewport:GetMetrics()
                -- Forever checks the gryphons on resize while the old span
                -- is still active. Recheck after the player's Modern switch
                -- has moved the bags back, using Blizzard's own fit rule.
                if choice == "fallback" and targetID == FOREVER_MODERN_LAYOUT_ID
                    and current and current.isSpanned == false and not InCombatLockdown() then
                    local active = GetEditModeLayouts()
                    local caps = MainActionBar and MainActionBar.EndCaps
                    local right = caps and caps.RightEndCap
                    if active and tonumber(active.activeLayout) == targetID and right
                        and right.UpdateVisibility and right.DoesFitOnScreen then
                        right:UpdateVisibility()
                    end
                end
                self:UpdateForeverRecoveryLayout(current)
            end)
        end
    end

    function HUD:CancelForeverRecoveryChoice(kind, approval)
        if temporaryOffer and kind == temporaryOffer.kind then
            declinedHUD = temporaryOffer.from
            temporaryOffer, self.foreverRecoveryPromptShown = nil, nil
            return
        end
        local session = type(approval) == "table" and approval.session
        if session and session.inactive then
            if session == inactiveOffer then
                keptInactive = session.restoreLayoutName
                self.foreverRecoveryPromptShown, inactiveOffer = nil, nil
            end
            return
        end
        if kind == "restore" then keepModern = true end
        if type(OffhandCharDB) == "table" and OffhandCharDB.foreverEditModeRecovery then
            OffhandCharDB.foreverEditModeRecovery = nil
            PersistForeverEditModeState()
        end
        self.foreverRecoveryPromptShown = nil
        if kind == "fallback" then self.foreverMismatchDeclined = true end
    end

    local function FrameFitsPhysicalDisplay(frame, metrics, requireBounds, allowSeam, mainhandOnly)
        if not frame or not metrics or not frame.GetLeft or not frame.GetBottom
            or not frame.GetWidth or not frame.GetHeight then return not requireBounds end
        local ok, left, bottom, width, height = pcall(function()
            local parentScale = (UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
            local frameScale = (frame.GetEffectiveScale and frame:GetEffectiveScale()) or parentScale
            local factor = frameScale / parentScale
            return frame:GetLeft() * factor, frame:GetBottom() * factor,
                frame:GetWidth() * factor, frame:GetHeight() * factor
        end)
        if not ok or not left or not bottom or not width or not height then return not requireBounds end
        -- An empty boss container has no preview rectangle to diagnose.
        -- It also cannot clear a real preview observed before Edit Mode closed.
        if (width == 0 or height == 0) and frame == _G.BossTargetFrameContainer then return not requireBounds end
        if requireBounds and (width <= 0 or height <= 0) then return false end
        local right, top = left + width, bottom + height
        local function Fits(l, b, r, t)
            return l and b and r and t and left >= l - 1 and bottom >= b - 1
                and right <= r + 1 and top <= t + 1
        end
        -- Raid warnings span the canvas center. A seam is reachable where
        -- both adjoining monitors cover the entire height of the banner.
        if allowSeam and metrics.workspaceRight and metrics.workspaceLeft
            and metrics.workspaceBottom and metrics.workspaceTop
            and metrics.gameLeft and metrics.gameRight and metrics.gameBottom and metrics.gameTop
            and (math.abs(metrics.workspaceRight - metrics.gameLeft) <= 1
                or math.abs(metrics.gameRight - metrics.workspaceLeft) <= 1)
            and Fits(math.min(metrics.gameLeft, metrics.workspaceLeft),
                math.max(metrics.gameBottom, metrics.workspaceBottom),
                math.max(metrics.gameRight, metrics.workspaceRight),
                math.min(metrics.gameTop, metrics.workspaceTop)) then return true end
        if Fits(metrics.gameLeft, metrics.gameBottom, metrics.gameRight, metrics.gameTop) then return true end
        if mainhandOnly then return false end
        return Fits(metrics.workspaceLeft, metrics.workspaceBottom, metrics.workspaceRight, metrics.workspaceTop)
            or (Offhand.WorkspaceRegions and metrics.workspaceRegions and Offhand.WorkspaceRegions:ContainsFrame(metrics,frame,true))
    end

    -- Opt-in support snapshot only. Never show, move or alter protected action
    -- controls to diagnose a missing quest button, and avoid secret combat data.
    function HUD:GetInteractionVisibilityDiagnostics(metrics, onlyRoot)
        if InCombatLockdown() then return { "deferred:combat" } end
        local reports = {}
        for _, name in ipairs(onlyRoot and {onlyRoot} or { "MinimapCluster", "Minimap", "PVEFrame", "GroupFinderFrame", "LFDParentFrame",
            "LFGListApplicationDialog", "LFGListInviteDialog", "LFGDungeonReadyPopup", "RolePollPopup",
            "LFDRoleCheckPopup", "LFGReadyCheckPopup", "LFGInvitePopup", "PVPReadyPopup", "PetBattleQueueReadyFrame",
            "ChallengesKeystoneFrame", "ChallengeModeCompleteBanner", "EventToastManagerFrame", "EventToastManagerSideDisplay",
            "PlayerSpellsFrame", "SpellBookFrame", "ProfessionsFrame", "ProfessionsBookFrame", "TradeSkillFrame", "CraftFrame",
            "ChatConfigFrame", "MerchantFrame", "TaxiFrame", "FlightMapFrame",
            "ExtraAbilityContainer", "ExtraActionBarFrame", "ExtraActionButton1", "ZoneAbilityFrame",
            "MainActionBar", "PossessActionBar", "MainMenuBarVehicleLeaveButton", "VehicleExitButton",
            "OverrideActionBar", "OverrideActionBarButton1", "OverrideActionBarLeaveFrame", "ObjectiveTrackerFrame", "QuestWatchFrame", "WatchFrame",
            "UIParentRightManagedFrameContainer" }) do
            local frame = _G[name]
            local ok, status = pcall(function()
                if not frame then return "absent" end
                if frame.IsForbidden and frame:IsForbidden() then return "forbidden" end
                if not frame.IsShown or not frame:IsShown() then return "hidden" end
                if frame.IsVisible and not frame:IsVisible() then return "shown,parent-hidden" end
                local alpha = frame.GetEffectiveAlpha and frame:GetEffectiveAlpha() or nil
                local prefix = "shown,alpha=" .. (alpha and string.format("%.2f", alpha) or "unknown")
                if onlyRoot and frame.GetPoint then
                    local point, relative, relativePoint = frame:GetPoint(1)
                    local owner = "other"
                    if relative == UIParent then owner = "UIParent"
                    elseif not relative then owner = "none" end
                    prefix = string.format("%s,anchor=%s/%s/%s", prefix, point or "none", owner, relativePoint or "none")
                end
                if not frame.GetLeft or not frame.GetBottom or not frame.GetWidth or not frame.GetHeight then
                    return prefix .. ",bounds=unknown"
                end
                local left, bottom = frame:GetLeft(), frame:GetBottom()
                if not left or not bottom then return prefix .. ",bounds=unresolved" end
                local factor = (frame.GetEffectiveScale and frame:GetEffectiveScale() or 1)
                    / (UIParent:GetEffectiveScale() or 1)
                local width, height = frame:GetWidth() * factor, frame:GetHeight() * factor
                left, bottom = left * factor, bottom * factor
                local location, fit = "unknown", "unknown"
                if metrics and metrics.gameLeft and metrics.workspaceLeft then
                    local function Overlaps(l, b, r, t)
                        return l and b and r and t and width > 0 and height > 0
                            and left < r and left + width > l and bottom < t and bottom + height > b
                    end
                    local game = Overlaps(metrics.gameLeft, metrics.gameBottom, metrics.gameRight, metrics.gameTop)
                    local workspace = Overlaps(metrics.workspaceLeft, metrics.workspaceBottom,
                        metrics.workspaceRight, metrics.workspaceTop)
                    for _,r in ipairs(metrics.workspaceRegions or {}) do workspace=workspace or Overlaps(r.x,r.y,r.x+r.width,r.y+r.height) end
                    location = game and (workspace and "both" or "mainhand")
                        or (workspace and "workspace" or "outside")
                    if onlyRoot then
                        local function Fits(l, b, r, t)
                            return l and b and r and t and width > 0 and height > 0 and left >= l
                                and bottom >= b and left+width <= r and bottom+height <= t
                        end
                        local contained = Fits(metrics.gameLeft, metrics.gameBottom, metrics.gameRight, metrics.gameTop)
                            or Fits(metrics.workspaceLeft, metrics.workspaceBottom, metrics.workspaceRight, metrics.workspaceTop)
                        for _, r in ipairs(metrics.workspaceRegions or {}) do
                            contained = contained or Fits(r.x, r.y, r.x+r.width, r.y+r.height)
                        end
                        fit = contained and "full" or (location == "outside" and "outside" or "partial")
                    end
                end
                return string.format("%s,rect=%.0f/%.0f/%.0f/%.0f,overlap=%s",
                    prefix, left, bottom, width, height, location) .. (onlyRoot and ",fit=" .. fit or "")
            end)
            reports[#reports + 1] = name .. "=" .. (ok and status or "unavailable")
        end
        if onlyRoot then return reports end
        if Offhand.isRetail then
            -- A hidden container can retain a valid anchor while no quest action
            -- exists. Read native availability and ownership separately from the
            -- visible rectangles above; never force-show the protected button.
            local function Probe(label, read)
                local ok, value = pcall(read)
                reports[#reports + 1] = label .. "=" .. (ok and value or "unavailable")
            end
            Probe("RetailExtraAction", function()
                local available = C_ActionBar and C_ActionBar.HasExtraActionBar
                return type(available) == "function"
                    and (available() and "available" or "inactive") or "unsupported"
            end)
            for _, capability in ipairs({
                { "RetailVehicleAction", "HasVehicleActionBar" },
                { "RetailOverrideAction", "HasOverrideActionBar" },
                { "RetailTemporaryAction", "HasTempShapeshiftActionBar" },
            }) do
                Probe(capability[1], function()
                    local available = C_ActionBar and C_ActionBar[capability[2]]
                    return type(available) == "function"
                        and (available() and "available" or "inactive") or "unsupported"
                end)
            end
            if HUD.PositionRetailOverrideBar then
                Probe("RetailOverridePlacement", function() return HUD.retailOverrideStatus or "not-prepared" end)
            end
            local function FrameName(frame)
                if not frame then return "none" end
                if frame.IsForbidden and frame:IsForbidden() then return "forbidden" end
                return frame.GetName and frame:GetName() or "unnamed"
            end
            for _, name in ipairs({ "ExtraAbilityContainer", "ExtraActionBarFrame", "ExtraActionButton1",
                "ZoneAbilityFrame", "MainActionBar", "PossessActionBar", "MainMenuBarVehicleLeaveButton",
                "VehicleExitButton", "OverrideActionBar", "OverrideActionBarButton1", "OverrideActionBarLeaveFrame" }) do
                Probe(name .. ".ownership", function()
                    local frame = _G[name]
                    if not frame then return "absent" end
                    if frame.IsForbidden and frame:IsForbidden() then return "forbidden" end
                    local parent = frame.GetParent and frame:GetParent()
                    local value = "parent:" .. FrameName(parent)
                    if frame.GetNumPoints and frame.GetPoint then
                        local count = frame:GetNumPoints()
                        value = value .. ",points:" .. tostring(count)
                        if count > 0 then
                            local point, relative, relativePoint, x, y = frame:GetPoint(1)
                            value = value .. string.format(",anchor:%s/%s/%s/%.1f/%.1f",
                                tostring(point), FrameName(relative), tostring(relativePoint), x or 0, y or 0)
                        end
                    end
                    if name == "ExtraActionButton1" then
                        local icon = frame.icon or frame.Icon
                        if icon and not (icon.IsForbidden and icon:IsForbidden())
                            and icon.GetEffectiveAlpha then
                            value = value .. string.format(",iconAlpha:%.2f", icon:GetEffectiveAlpha())
                        end
                    end
                    value = value .. ",protected:" .. tostring(frame.IsProtected and frame:IsProtected() or false)
                        .. ",managed:" .. tostring(frame.isManagedFrame == true)
                    return value
                end)
            end
            Probe("RetailExtraAbilitiesLayout", function()
                local manager = _G.EditModeManagerFrame
                if not manager or type(manager.GetActiveLayoutInfo) ~= "function" then return "unavailable" end
                local layout = manager:GetActiveLayoutInfo()
                local systems = Enum and Enum.EditModeSystem
                local extra = systems and (systems.ExtraAbilities or systems.ExtraAbility)
                if not layout or extra == nil then return "unavailable" end
                for index, entry in ipairs(layout.systems or {}) do
                    if index > 100 then break end
                    if entry.system == extra then
                        local anchor = entry.anchorInfo
                        if type(anchor) ~= "table" then return "anchor-missing" end
                        return string.format("default:%s,anchor:%s/%s/%s/%s/%s",
                            tostring(entry.isInDefaultPosition), tostring(anchor.point),
                            tostring(anchor.relativeTo), tostring(anchor.relativePoint),
                            tostring(anchor.offsetX), tostring(anchor.offsetY))
                    end
                end
                return "system-missing"
            end)
        end
        for _, report in ipairs(Recovery.GetMinimapVisibilityDiagnostics()) do reports[#reports + 1] = report end
        return reports
    end

    local foreverEditModeControlNames = {
        "EditModeSystemSettingsDialog",
        "EditModeLayoutDialog",
        "EditModeImportLayoutDialog",
        "EditModeImportLayoutLinkDialog",
        "EditModeUnsavedChangesDialog",
        "EditModeDialog",
    }

    -- Transactional layout modals reuse stale anchors while Blizzard changes
    -- modes. Observing those anchors must never inject another modal into the
    -- save/rename/delete flow. Keep them in the explicit recovery action above,
    -- but only auto-offer recovery for persistent Edit Mode control surfaces.
    local foreverEditModeAutoRecoveryNames = {
        EditModeSystemSettingsDialog = true,
    }

    local foreverEditModeTransactionalNames = {
        "EditModeLayoutDialog",
        "EditModeImportLayoutDialog",
        "EditModeImportLayoutLinkDialog",
        "EditModeUnsavedChangesDialog",
        "EditModeDialog",
    }

    local function CanRecoverForeverEditModeControls(metrics)
        return metrics and (metrics.isSpanned or IsForeverSingleScreenRecovery(metrics)) or false
    end

    -- Transactional dialogs no longer use this popup path, so the persistent
    -- manager/settings controls need only survive one fast recovery scan.
    local FOREVER_EDIT_MODE_RECOVERY_SETTLE_SECONDS = 0.15

    local function ClearForeverEditModeControlsCandidate(self)
        self.foreverEditModeControlsCandidate = nil
        self.foreverEditModeControlsCandidateConfirmed = nil
        self.foreverEditModeControlsCandidateGeneration =
            (self.foreverEditModeControlsCandidateGeneration or 0) + 1
    end

    local function FrameIsActuallyVisible(frame)
        if not frame then return false end
        local method = type(frame.IsVisible) == "function" and frame.IsVisible or frame.IsShown
        if type(method) ~= "function" then return false end
        local ok, visible = pcall(method, frame)
        return ok and not (issecretvalue and issecretvalue(visible)) and visible == true
    end

    local function CenterUnprotectedEditModeControl(frame, metrics, mainhandOnly)
        if not frame or not frame.IsShown or not frame:IsShown()
            or (frame.IsForbidden and frame:IsForbidden())
            or (frame.IsProtected and frame:IsProtected())
            or FrameFitsPhysicalDisplay(frame, metrics, false, false, mainhandOnly) then return false end
        local parentScale = (UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
        local frameScale = (frame.GetEffectiveScale and frame:GetEffectiveScale()) or parentScale
        if parentScale <= 0 or frameScale <= 0 then return false end
        local factor = parentScale / frameScale
        local x = (metrics.gameLeft + metrics.gameRight - UIParent:GetWidth()) / 2 * factor
        local y = (metrics.gameBottom + metrics.gameTop - UIParent:GetHeight()) / 2 * factor
        if frame.GetNumPoints and frame.GetPoint and frame:GetNumPoints() == 1 then
            local point, relative, relativePoint, offsetX, offsetY = frame:GetPoint(1)
            if point == "CENTER" and relative == UIParent and relativePoint == "CENTER"
                and math.abs((offsetX or 0) - x) < 0.001
                and math.abs((offsetY or 0) - y) < 0.001 then return false end
        end
        frame:ClearAllPoints()
        frame:SetPoint("CENTER", UIParent, "CENTER", x, y)
        return true
    end

    -- Forever 71542 puts the manager at TOP, UIParent, TOP before Show.
    -- EditMode.Enter fires inside OnShow, before Layout finishes. Only the
    -- completed ShowUIPanel call can use the stock anchor immediately. Leave
    -- other anchors and dialogs to the normal settlement and recovery checks.
    local function RecoverOpeningEditModeManager(manager)
        if not UsesForeverEditMode() or not HasBlizzardEditMode()
            or Offhand._loggingOut or Offhand._displayGeometryTransitionActive
            or not Offhand.db or not Offhand.db.enabled or Offhand.db.autoRecoverEditModeControls == false
            or HUD.foreverEditModeControlsPromptShown or HUD.foreverEditModeControlsPromptDeclined
            or InCombatLockdown() or UsesNativeGamepadInterface() or UsesControllerInterface()
            or manager:IsForbidden() or manager:IsProtected() or not FrameIsActuallyVisible(manager)
            or manager:GetParent() ~= UIParent or manager:IsUserPlaced() or manager:GetNumPoints() ~= 1 then return end
        local point, relative, relativePoint, x = manager:GetPoint(1)
        if point ~= "TOP" or relative ~= UIParent or relativePoint ~= "TOP" or x ~= 0 then return end
        for _, name in ipairs(foreverEditModeControlNames) do
            if FrameIsActuallyVisible(_G[name]) then return end
        end
        local metrics = Offhand.Viewport:GetMetrics()
        if metrics and metrics.isSpanned and CenterUnprotectedEditModeControl(manager, metrics, true) then
            ClearForeverEditModeControlsCandidate(HUD)
        end
    end

    -- Save, rename, import, and delete dialogs are ordinary unprotected control
    -- surfaces on Forever. Keep their recovery non-modal: while Edit Mode is open,
    -- center only a visible dialog that is genuinely outside both displays. Never
    -- hook Blizzard frames or touch protected HUD systems.
    function HUD:RecoverForeverTransactionalEditModeDialogs(metrics)
        if not HasBlizzardEditMode() or InCombatLockdown()
            or not Offhand.db or not Offhand.db.enabled then return 0 end
        local manager = _G.EditModeManagerFrame
        if not manager or not manager.IsShown or not manager:IsShown() then return 0 end
        metrics = metrics or (Offhand.Viewport and Offhand.Viewport.GetMetrics
            and Offhand.Viewport:GetMetrics())
        if not CanRecoverForeverEditModeControls(metrics) then return 0 end
        local moved = 0
        for _, name in ipairs(foreverEditModeTransactionalNames) do
            local ok, changed = pcall(CenterUnprotectedEditModeControl, _G[name], metrics)
            if ok and changed then moved = moved + 1 end
        end
        return moved
    end

    -- Cooldown Manager uses the Edit Mode dialog templates from its own
    -- settings. Its stock center anchor can fall in a void on a spanned window.
    local cooldownViewerDialogNames = {
        "CooldownViewerImportLayoutDialog",
        "CooldownViewerLayoutDialog",
    }

    function HUD:CooldownDialogFitsMainhand(frame, metrics)
        return FrameFitsPhysicalDisplay(frame, metrics, false, false, true)
    end

    local function RecoverCooldownViewerDialogs(metrics)
        if InCombatLockdown() then return end
        local checkedNative
        for _, name in ipairs(cooldownViewerDialogNames) do
            local frame = _G[name]
            if FrameIsActuallyVisible(frame) then
                metrics = metrics or (Offhand.Viewport and Offhand.Viewport.GetMetrics
                    and Offhand.Viewport:GetMetrics())
                -- A load-on-demand dialog can reach this fast ticker first.
                -- Use the same reversible anchor as the regular transient pass
                -- so a side swap or a return to single never inherits an offset.
                if not checkedNative and Offhand.isForever and HUD.PositionForeverCenteredRoots then
                    HUD:PositionForeverCenteredRoots(metrics, cooldownViewerDialogNames)
                    checkedNative = true
                end
                -- Retain the ordinary rescue for displaced, non-native points.
                if not CanRecoverForeverEditModeControls(metrics) then return end
                pcall(CenterUnprotectedEditModeControl, frame, metrics)
            end
        end
    end

    -- Blizzard can anchor its Edit Mode manager outside the physical displays on a
    -- mixed-height span. This occurs on Retail as well as Forever. Detection stays
    -- read-only until a candidate survives native layout settlement. Only known
    -- unprotected controls can then be rescued; the preference retains the manual
    -- recovery prompt for players who disable automatic recovery.
    function HUD:UpdateForeverEditModeControlsRecovery(metrics)
        if not HasBlizzardEditMode() or not Offhand.db or not Offhand.db.enabled then return end
        RecoverCooldownViewerDialogs(metrics)
        local manager = _G.EditModeManagerFrame
        local shown = manager and manager.IsShown and manager:IsShown()
        if not shown then
            if self.foreverEditModeManagerWasShown and Offhand.HideForeverEditModeControlsPrompt then
                Offhand:HideForeverEditModeControlsPrompt()
            end
            self.foreverEditModeManagerWasShown = nil
            self.foreverEditModeControlsPromptShown = nil
            self.foreverEditModeControlsPromptDeclined = nil
            self.foreverEditModeOutsideControl = nil
            ClearForeverEditModeControlsCandidate(self)
            return
        end

        if not self.foreverEditModeManagerWasShown then
            self.foreverEditModeManagerWasShown = true
            self.foreverEditModeControlsPromptShown = nil
            self.foreverEditModeControlsPromptDeclined = nil
            ClearForeverEditModeControlsCandidate(self)
        end
        if InCombatLockdown() then return end
        metrics = metrics or (Offhand.Viewport and Offhand.Viewport.GetMetrics and Offhand.Viewport:GetMetrics())
        -- A stale spanned layout can strand the manager or its settings dialog
        -- after the Companion restores WoW to one display. That recovery state is
        -- as actionable as the mixed-height span. Controls still pass the same
        -- physical-display, settlement and protected-frame checks before rescue.
        if not CanRecoverForeverEditModeControls(metrics) then
            ClearForeverEditModeControlsCandidate(self)
            return
        end
        self:RecoverForeverTransactionalEditModeDialogs(metrics)

        -- The manager toolbar can be fully visible while the separate settings
        -- dialog opened for a selected HUD element is mostly in the mixed-height
        -- void. Transactional dialogs were handled separately above; protected
        -- HUD systems are never moved by control recovery.
        local outsideControl
        local visibleDialog
        for _, name in ipairs(foreverEditModeControlNames) do
            local frame = _G[name]
            if frame and frame.IsShown and frame:IsShown() then
                visibleDialog = frame
                if foreverEditModeAutoRecoveryNames[name]
                    and not FrameFitsPhysicalDisplay(frame, metrics) then
                    outsideControl = frame
                    break
                end
            end
        end
        -- A reachable Blizzard modal should have exclusive focus. Defer recovery
        -- of an off-screen manager until that save/rename/delete dialog closes;
        -- an off-screen modal itself still takes priority and remains recoverable.
        if not outsideControl and not visibleDialog
            and not FrameFitsPhysicalDisplay(manager, metrics) then
            outsideControl = manager
        end
        if not outsideControl then
            -- Blizzard can finish centering a modal after the scan that raised our
            -- recovery prompt. Dismiss that now-stale prompt so it never obscures
            -- a reachable save/rename/delete dialog. Clearing the decline marker
            -- also lets a later reuse of EditModeLayoutDialog be recovered.
            if self.foreverEditModeControlsPromptShown
                and Offhand.HideForeverEditModeControlsPrompt then
                Offhand:HideForeverEditModeControlsPrompt()
            end
            self.foreverEditModeControlsPromptShown = nil
            self.foreverEditModeControlsPromptDeclined = nil
            self.foreverEditModeOutsideControl = nil
            ClearForeverEditModeControlsCandidate(self)
            return
        end
        if self.foreverEditModeOutsideControl ~= outsideControl then
            if self.foreverEditModeControlsPromptShown
                and Offhand.HideForeverEditModeControlsPrompt then
                Offhand:HideForeverEditModeControlsPrompt()
            end
            self.foreverEditModeControlsPromptShown = nil
            self.foreverEditModeControlsPromptDeclined = nil
            self.foreverEditModeOutsideControl = outsideControl
            ClearForeverEditModeControlsCandidate(self)
        end
        if self.foreverEditModeControlsPromptShown or self.foreverEditModeControlsPromptDeclined then return end

        -- EditModeLayoutDialog briefly inherits its old/off-screen anchor while
        -- Blizzard changes between save, rename, and delete modes. Wait for that
        -- native positioning pass to settle before offering recovery. This avoids
        -- a one-second popup flash without hooking or writing protected UI.
        if self.foreverEditModeControlsCandidate ~= outsideControl then
            self.foreverEditModeControlsCandidate = outsideControl
            self.foreverEditModeControlsCandidateConfirmed = nil
            self.foreverEditModeControlsCandidateGeneration =
                (self.foreverEditModeControlsCandidateGeneration or 0) + 1
            local generation = self.foreverEditModeControlsCandidateGeneration
            if C_Timer and C_Timer.After then
                C_Timer.After(FOREVER_EDIT_MODE_RECOVERY_SETTLE_SECONDS, function()
                    if HUD.foreverEditModeControlsCandidateGeneration ~= generation
                        or HUD.foreverEditModeControlsCandidate ~= outsideControl then return end
                    HUD.foreverEditModeControlsCandidateConfirmed = outsideControl
                    HUD:UpdateForeverEditModeControlsRecovery()
                end)
                return
            end
            self.foreverEditModeControlsCandidateConfirmed = outsideControl
        end
        if self.foreverEditModeControlsCandidateConfirmed ~= outsideControl then return end
        if Offhand.db.autoRecoverEditModeControls ~= false then
            local ok, moved = pcall(CenterUnprotectedEditModeControl, outsideControl, metrics)
            if ok and moved then
                if Offhand.HideForeverEditModeControlsPrompt then
                    Offhand:HideForeverEditModeControlsPrompt()
                end
                self.foreverEditModeControlsPromptShown = nil
                self.foreverEditModeControlsPromptDeclined = nil
                self.foreverEditModeOutsideControl = nil
                ClearForeverEditModeControlsCandidate(self)
                return
            end
        end
        ClearForeverEditModeControlsCandidate(self)
        self.foreverEditModeControlsPromptShown = true
        if Offhand.ShowForeverEditModeControlsPrompt then
            Offhand:ShowForeverEditModeControlsPrompt()
        end
    end

    -- Supported Blizzard clients accept these unprotected control-surface anchor
    -- changes from the recovery control's hardware click. Do not move Edit Mode
    -- systems, attach handlers, or alter Blizzard's panel metadata from this path.
    function HUD:BringForeverEditModeControlsToMainhand()
        if not HasBlizzardEditMode() or InCombatLockdown() then return false end
        local manager = _G.EditModeManagerFrame
        if not manager or not manager.IsShown or not manager:IsShown()
            or (manager.IsForbidden and manager:IsForbidden())
            or (manager.IsProtected and manager:IsProtected()) then return false end
        local metrics = Offhand.Viewport and Offhand.Viewport.GetMetrics
            and Offhand.Viewport:GetMetrics()
        if not CanRecoverForeverEditModeControls(metrics) then return false end

        local moved = false
        local function Recover(frame)
            if CenterUnprotectedEditModeControl(frame, metrics) then moved = true end
        end

        Recover(manager)
        for _, name in ipairs(foreverEditModeControlNames) do Recover(_G[name]) end
        if not moved then return false end
        self.foreverEditModeControlsPromptShown = nil
        self.foreverEditModeControlsPromptDeclined = nil
        self.foreverEditModeOutsideControl = nil
        ClearForeverEditModeControlsCandidate(self)
        return true
    end

    function HUD:DismissForeverEditModeControlsPrompt()
        self.foreverEditModeControlsPromptShown = nil
        self.foreverEditModeControlsPromptDeclined = true
        ClearForeverEditModeControlsCandidate(self)
    end

    local foreverPartyRaidRecoveryNames = {
        PartyFrame = true, PartyMemberFrame1 = true, CompactPartyFrame = true,
        CompactRaidFrameContainer = true,
    }

    local function ProtectedHUDIsPresented(name, frame)
        -- Layout generation already yields these systems to their replacement
        -- addons. Their borrowed native previews must not offer a repair that
        -- cannot move them, or mask a genuinely lost native system later on.
        if frame and Compatibility.IsExternallyOwnedEditModeSystem then
            local ok, owned = pcall(Compatibility.IsExternallyOwnedEditModeSystem, {
                system = frame.system, systemIndex = frame.systemIndex,
            })
            if ok and owned then return false end
        end
        -- EncounterBar owns the widget container's Edit Mode anchor. Its empty
        -- child can retain stale bounds and must not request a second repair.
        if name == "UIWidgetPowerBarContainerFrame" and _G.EncounterBar then return false end
        if not FrameIsActuallyVisible(frame) then return false end
        if name == "EncounterBar" and type(frame.HasContentShowing) == "function"
            and not FrameIsActuallyVisible(frame.Selection) then
            -- Blizzard keeps the empty layout root shown after ClearHighlight.
            -- A shown ownership root alone does not establish a lost HUD bar.
            local ok, content = pcall(frame.HasContentShowing, frame)
            if ok and content == false then return false end
        end
        return true
    end

    local function VisibleChildFitsPhysicalDisplay(frame, metrics, depth)
        if not frame or type(frame.GetChildren) ~= "function" or (depth or 0) > 2 then
            return false
        end
        local ok, children = pcall(function() return { frame:GetChildren() } end)
        if not ok or type(children) ~= "table" then return false end
        for _, child in ipairs(children) do
            if FrameIsActuallyVisible(child) then
                local dimensionsOK, width, height = pcall(function()
                    return child.GetWidth and child:GetWidth() or 0,
                        child.GetHeight and child:GetHeight() or 0
                end)
                if not dimensionsOK then width, height = 0, 0 end
                if width and height and width > 2 and height > 2
                    and FrameFitsPhysicalDisplay(child, metrics) then
                    return true
                end
                if VisibleChildFitsPhysicalDisplay(child, metrics, (depth or 0) + 1) then
                    return true
                end
            end
        end
        return false
    end

    -- Retail exposes overlapping PartyFrame/CompactPartyFrame ownership roots.
    -- A legacy or preview container can retain stale full-canvas bounds even while
    -- the actual visible member frames from the selected layout are correctly on
    -- Mainhand. Treat a reachable visible group presentation as authoritative so
    -- the stale alias cannot create an endless Repair HUD loop.
    local function RetailGroupPresentationFits(metrics)
        if UsesForeverEditMode() then return false end
        for name in pairs(foreverPartyRaidRecoveryNames) do
            local frame = _G[name]
            if FrameIsActuallyVisible(frame) and (FrameFitsPhysicalDisplay(frame, metrics)
                or VisibleChildFitsPhysicalDisplay(frame, metrics, 0)) then
                return true
            end
        end
        return false
    end

    -- Retail's MinimapCluster is another Edit Mode ownership container whose root
    -- can retain preview coordinates in mixed-height dead space. The actual
    -- Minimap child is the user-visible presentation, so its reachable bounds are
    -- authoritative. Unlike the status-bar proxies below, a genuinely unreachable
    -- minimap remains eligible for recovery.
    local function ProtectedHUDPresentationFits(name, frame, metrics)
        if name == "RaidWarningFrame" then return FrameFitsPhysicalDisplay(frame, metrics, true, true) end
        if name ~= "MinimapCluster" then return false end
        local minimap = _G.Minimap
        if FrameIsActuallyVisible(minimap) and (FrameFitsPhysicalDisplay(minimap, metrics)
            or VisibleChildFitsPhysicalDisplay(minimap, metrics, 0)) then
            return true
        end
        return VisibleChildFitsPhysicalDisplay(frame, metrics, 0)
    end

    -- Explicit roots for protected Edit Mode systems whose previews can expose an
    -- unreachable anchor. Keep this bounded: transient tooltips, loot popups and
    -- nameplates use separate positioning/scaling lifecycles and do not belong in
    -- protected-layout recovery.
    local foreverProtectedHUDRecoveryNames = {
        "PlayerFrame", "TargetFrame", "FocusFrame", "PetFrame", "BossTargetFrameContainer",
        "PartyFrame", "PartyMemberFrame1", "CompactPartyFrame", "CompactRaidFrameContainer",
        "MainMenuBar", "MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight",
        "MultiBarLeft", "MultiBarRight", "StanceBar", "PetActionBar", "PossessActionBar",
        "MinimapCluster", "StatusTrackingBarManager", "MainMenuExpBar",
        "BuffFrame", "BuffCluster", "CastingBarFrame", "PlayerCastingBarFrame",
        "ExtraAbilityContainer", "ExtraActionBarFrame", "ZoneAbilityFrame",
        "EncounterBar", "UIWidgetPowerBarContainerFrame", "LossOfControlFrame",
        "MainMenuBarVehicleLeaveButton", "VehicleExitButton", "TotemFrame",
        "MultiCastActionBarFrame", "PersonalResourceDisplayFrame",
        "EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer",
        "DamageMeter", "DurabilityFrame", "RaidWarningFrame", "UIErrorsFrame",
    }

    -- These containers expose stale or synthetic preview bounds in Edit Mode even
    -- when their live XP/reputation bars are correctly placed. Rebuilding the same
    -- layout cannot change that ownership-root rectangle, so it must never trigger
    -- the automatic Repair HUD transaction.
    local unreliableProtectedHUDRecoveryNames = {
        StatusTrackingBarManager = true,
        MainMenuExpBar = true,
    }

    -- Mixed-height spans contain real UIParent space that is not backed by a
    -- physical monitor. Blizzard Edit Mode anchors can land there on Retail and
    -- Forever.
    -- Detect the condition without writing anchors and explain the player-click
    -- recovery once per occurrence.
    function HUD:UpdateForeverPartyFrameRecovery(metrics)
        if not HasBlizzardEditMode() or not Offhand.db or not Offhand.db.enabled then return end
        -- A successful layout transaction still needs Blizzard's reload to
        -- apply protected anchors. Old preview bounds are not a new failure.
        if self.protectedHUDReloadPending then return end
        -- Blizzard's Gamepad UI owns these protected HUD systems and its Edit Mode
        -- preset. Inspecting the native frame tree during that focus/layout
        -- transaction can taint secret unit-frame values, and Offhand cannot repair
        -- the controller preset. Clear stale keyboard-mode recovery state instead.
        if UsesControllerInterface() then
            if self.foreverPartyFrameOutsideDisplays and Offhand.HideForeverPartyFrameRecoveryPrompt then
                Offhand:HideForeverPartyFrameRecoveryPrompt()
            end
            self.foreverPartyFrameOutsideDisplays = nil
            self.foreverProtectedHUDDetectedInEditMode = nil
            self.foreverPartyFrameRecoveryPromptShown = nil
            self.foreverPartyFrameRecoveryPromptDeclined = nil
            return
        end
        metrics = metrics or (Offhand.Viewport and Offhand.Viewport.GetMetrics
            and Offhand.Viewport:GetMetrics())
        if not metrics or not metrics.isSpanned then
            if self.foreverPartyFrameOutsideDisplays and Offhand.HideForeverPartyFrameRecoveryPrompt then
                Offhand:HideForeverPartyFrameRecoveryPrompt()
            end
            self.foreverPartyFrameOutsideDisplays = nil
            self.foreverProtectedHUDDetectedInEditMode = nil
            self.foreverPartyFrameRecoveryPromptShown = nil
            self.foreverPartyFrameRecoveryPromptDeclined = nil
            return
        end
        if InCombatLockdown() then return end

        local manager = _G.EditModeManagerFrame
        local editModeOpen = manager and manager.IsShown and manager:IsShown() or false
        if not editModeOpen and manager and manager.editModeActive then return end
        local outsideName
        if editModeOpen then
            -- Blizzard retains several dormant ownership roots with stale bounds.
            -- They are not evidence of a lost HUD frame during ordinary play. Only
            -- inspect them while Edit Mode is actively presenting the corresponding
            -- systems, then remember that observed candidate until Edit Mode closes.
            for _, name in ipairs(foreverProtectedHUDRecoveryNames) do
                local frame = _G[name]
                local customPartyFrames = foreverPartyRaidRecoveryNames[name] and HasCustomPartyFrames()
                local groupPresentationFits = foreverPartyRaidRecoveryNames[name]
                    and RetailGroupPresentationFits(metrics)
                local protectedPresentationFits = ProtectedHUDPresentationFits(name, frame, metrics)
                if not unreliableProtectedHUDRecoveryNames[name]
                    and not customPartyFrames and not groupPresentationFits
                    and not protectedPresentationFits
                    and ProtectedHUDIsPresented(name, frame)
                    and not FrameFitsPhysicalDisplay(frame, metrics) then
                    outsideName = name
                    break
                end
            end
        else
            -- Party/Raid previews can become hidden as soon as Edit Mode closes.
            -- Retain a candidate observed while Edit Mode was open long enough to
            -- offer the repair after Blizzard's layout transaction has finished.
            if self.foreverProtectedHUDDetectedInEditMode
                and self.foreverPartyFrameOutsideDisplays then
                outsideName = self.foreverPartyFrameOutsideDisplays
                -- Exiting Edit Mode can revert an unsaved preview position.
                -- Keep hidden previews eligible, but clear a visibly reachable root.
                local frame = _G[outsideName]
                if FrameIsActuallyVisible(frame) and FrameFitsPhysicalDisplay(frame, metrics, true, outsideName == "RaidWarningFrame") then
                    outsideName = nil
                end
            end
        end

        if not outsideName then
            if self.foreverPartyFrameOutsideDisplays and Offhand.HideForeverPartyFrameRecoveryPrompt then
                Offhand:HideForeverPartyFrameRecoveryPrompt()
            end
            self.foreverPartyFrameOutsideDisplays = nil
            self.foreverProtectedHUDDetectedInEditMode = nil
            self.foreverPartyFrameRecoveryPromptShown = nil
            self.foreverPartyFrameRecoveryPromptDeclined = nil
            return
        end
        self.foreverPartyFrameOutsideDisplays = outsideName
        if editModeOpen then
            self.foreverProtectedHUDDetectedInEditMode = true
            return
        end
        if self.foreverPartyFrameRecoveryPromptShown
            or self.foreverPartyFrameRecoveryPromptDeclined then return end
        self.foreverPartyFrameRecoveryPromptShown = true
        if Offhand.ShowForeverPartyFrameRecoveryPrompt then
            Offhand:ShowForeverPartyFrameRecoveryPrompt(outsideName)
        end
    end

    function HUD:DismissForeverPartyFrameRecoveryPrompt()
        self.foreverPartyFrameRecoveryPromptShown = nil
        self.foreverPartyFrameRecoveryPromptDeclined = true
        self.foreverProtectedHUDDetectedInEditMode = nil
    end

    function HUD:CompleteProtectedHUDLayoutRecovery()
        self.protectedHUDReloadPending = true
        self.foreverPartyFrameOutsideDisplays = nil
        self.foreverProtectedHUDDetectedInEditMode = nil
        self.foreverPartyFrameRecoveryPromptShown = nil
        self.foreverPartyFrameRecoveryPromptDeclined = nil
        if Offhand.HideForeverPartyFrameRecoveryPrompt then
            Offhand:HideForeverPartyFrameRecoveryPrompt()
        end
    end

    -- Protected HUD frames cannot be reanchored safely. The recovery popup is a
    -- hardware click, so use the same Blizzard Edit Mode layout transaction as the
    -- setup wizard, then let Blizzard apply the protected anchors during reload.
    function HUD:RepairProtectedHUDLayout()
        if InCombatLockdown() then
            self.foreverPartyFrameRecoveryPromptShown = nil
            return false, "combat"
        end
        if UsesControllerInterface() then
            self:DismissForeverPartyFrameRecoveryPrompt()
            return false, "gamepad"
        end
        local manager = _G.EditModeManagerFrame
        if manager and ((manager.IsShown and manager:IsShown()) or manager.editModeActive) then
            self.foreverPartyFrameRecoveryPromptShown = nil
            return false, "open"
        end
        local mainhand = Offhand.Mainhand
        if not mainhand or type(mainhand.CreateOrUpdateEditModeLayout) ~= "function" then
            self:DismissForeverPartyFrameRecoveryPrompt()
            return false, "unavailable"
        end

        local candidate = self.foreverPartyFrameOutsideDisplays
        local ok, value, moved = mainhand:CreateOrUpdateEditModeLayout({
            repairFrameName = candidate,
        })
        if not ok then
            if value == "combat" or value == "open" then
                self.foreverPartyFrameRecoveryPromptShown = nil
            else
                self:DismissForeverPartyFrameRecoveryPrompt()
            end
            return false, value
        end

        self:DismissForeverPartyFrameRecoveryPrompt()
        if mainhand.PromptReload then mainhand:PromptReload() end
        return true, value, moved
    end

    -- Read-only evidence for reports where protected group frames appear in Edit
    -- Mode but not during play. Blizzard intentionally hides these frames while
    -- solo, so diagnostics must distinguish native visibility from an unreachable
    -- anchor before recommending recovery.
    function HUD:GetForeverGroupFrameDiagnostics()
        if not HasBlizzardEditMode() then return nil end
        local grouped = type(IsInGroup) == "function" and IsInGroup() or false
        local raiding = type(IsInRaid) == "function" and IsInRaid() or false
        local manager = _G.EditModeManagerFrame
        local editModeOpen = manager and manager.IsShown and manager:IsShown() or false
        local states = {}
        for _, name in ipairs({"PartyFrame", "PartyMemberFrame1", "CompactPartyFrame", "CompactRaidFrameContainer"}) do
            local frame = _G[name]
            if not frame then
                states[#states + 1] = name .. "=missing"
            else
                local shown = false
                if frame.IsShown then
                    local ok, value = pcall(frame.IsShown, frame)
                    shown = ok and value or false
                end
                local bounds = "unresolved"
                if frame.GetLeft and frame.GetBottom and frame.GetRight and frame.GetTop then
                    local ok, left, bottom, right, top = pcall(function()
                        return frame:GetLeft(), frame:GetBottom(), frame:GetRight(), frame:GetTop()
                    end)
                    if ok and left and bottom and right and top then
                        bounds = string.format("%.0f,%.0f-%.0f,%.0f", left, bottom, right, top)
                    end
                end
                states[#states + 1] = string.format("%s=%s@%s", name,
                    shown and "shown" or "hidden", bounds)
            end
        end
        return string.format("Group=%s | Raid=%s | EditMode=%s | %s",
            grouped and "yes" or "no", raiding and "yes" or "no",
            editModeOpen and "open" or "closed", table.concat(states, ","))
    end

    function HUD:GetForeverProtectedHUDDiagnostics(metrics)
        if not HasBlizzardEditMode() then return nil end
        metrics = metrics or (Offhand.Viewport and Offhand.Viewport.GetMetrics
            and Offhand.Viewport:GetMetrics())
        local manager = _G.EditModeManagerFrame
        local editModeOpen = manager and manager.IsShown and manager:IsShown() or false
        local visible, outside = 0, {}
        for _, name in ipairs(foreverProtectedHUDRecoveryNames) do
            local frame = _G[name]
            if FrameIsActuallyVisible(frame) then
                visible = visible + 1
                local groupPresentationFits = foreverPartyRaidRecoveryNames[name]
                    and RetailGroupPresentationFits(metrics)
                local protectedPresentationFits = ProtectedHUDPresentationFits(name, frame, metrics)
                if editModeOpen and metrics and not unreliableProtectedHUDRecoveryNames[name]
                    and not groupPresentationFits and not protectedPresentationFits
                    and ProtectedHUDIsPresented(name, frame)
                    and not FrameFitsPhysicalDisplay(frame, metrics) then
                    outside[#outside + 1] = name
                end
            end
        end
        return string.format("EditMode=%s | Visible=%d | Outside=%s | Candidate=%s",
            editModeOpen and "open" or "closed", visible,
            editModeOpen and (#outside > 0 and table.concat(outside, ",") or "none")
                or "not-scanned",
            tostring(self.foreverPartyFrameOutsideDisplays or "none"))
    end

    return {
        RecoverOpeningEditModeManager = RecoverOpeningEditModeManager,
        GetEditModeLayouts = GetEditModeLayouts,
        EditModeLayoutNamesMatch = EditModeLayoutNamesMatch,
        GetActiveEditModeLayoutName = GetActiveEditModeLayoutName,
        GetEditModeCustomLayoutOffset = GetEditModeCustomLayoutOffset,
        RememberCharacterEditModeLayout = RememberCharacterEditModeLayout,
        HookCharacterEditModeSelection = HookCharacterEditModeSelection,
        PrepareForeverEditModeState = PrepareForeverEditModeState,
    }
end

