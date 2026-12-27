-- Blizzard chat dock ownership and detached-window presentation.
local _, Offhand = ...
local Chat = {}
Offhand.CanvasChat = Chat

local function IsStockWrath()
    return Offhand.isLegacyWrath and Offhand.clientBuild == "12340" and type(_G.C_Realm) ~= "table"
end

local function ReadNativeChatWindow(id)
    if not id or not FCF_GetChatWindowInfo then return end
    local ok, _, _, r, g, b, alpha, shown, _, docked = pcall(FCF_GetChatWindowInfo, id)
    if ok then return shown, docked, r, g, b, alpha end
end

-- Keep the native dock and its edit box together. Forever saves this anchor
-- against the whole window, which can include space below a shorter monitor.
local adjustment, watchedFrame, pending, writing
function Chat.IsForeverPrimary(frame)
    return Offhand.isForever and frame and frame == ChatFrame1
        and Offhand.HUDCompatibility.IsForeverEditModeFrame(frame, "ChatFrame1")
end

local function SetAnchor(frame, anchor)
    writing = true
    frame:ClearAllPoints()
    frame:SetPoint(unpack(anchor))
    writing = false
end

local function RefreshAfterNativeLayout()
    if writing or pending or Offhand._loggingOut then return end
    pending = true
    C_Timer.After(0, function()
        pending = false
        if not Offhand._loggingOut and Offhand.Viewport then
            Chat.UpdateMainhandBounds(Offhand.Viewport:GetMetrics())
        end
    end)
end

local function AxisShift(low, high, first, last, frameLow, frameHigh)
    if low >= first - 0.1 and high <= last + 0.1 then return 0 end
    if low < first - 0.1 then
        -- Preserve the native lower-left margin only when the entire chat frame
        -- is still on the unshifted side of the display. When the frame already
        -- sits on Mainhand and only a child overhangs an edge, nudge minimally.
        if frameLow and frameHigh and frameLow >= -0.1 and frameHigh <= first + 0.1 then
            return math.max(first - low, math.min(first, last - high))
        end
        return first - low
    end
    return math.max(first - low, last - high)
end

local function GetVisibleWorkspace(metrics, frameLeft, frameBottom, width, height)
    local regions = Offhand.WorkspaceRegions
    local ws = metrics
    if metrics.workspaceRegions then
        local id = regions:Destination(metrics, frameLeft, frameBottom + height, width, height)
        ws = regions:ForRegion(metrics, id)
    end
    if not ws or not ws.workspaceLeft or not ws.workspaceRight
        or not ws.workspaceBottom or not ws.workspaceTop then return end
    local cx, cy = frameLeft + width / 2, frameBottom + height / 2
    if cx < ws.workspaceLeft - 0.1 or cx > ws.workspaceRight + 0.1
        or cy < ws.workspaceBottom - 0.1 or cy > ws.workspaceTop + 0.1 then
        return
    end
    -- A short Offhand monitor can sit above a physical dead void. Still rescue
    -- an unshifted frame buried deep in that void, while respecting deliberate
    -- Edit Mode drops right down to Offhand's bottom edge.
    if ws.workspaceBottom > 1 and frameBottom < ws.workspaceBottom - 36 then
        return
    end
    return ws
end

local function WorkspaceTabShift(metrics, ws, tab, originalOffset)
    if not tab or not tab:IsVisible() then return 0 end
    local left, top, width, height = Offhand.WorkspaceRegions:FrameRect(tab)
    if not left or width <= 0 or height <= 0 then return 0 end
    -- Test the native placement. A previous correction can already have
    -- brought the tab down, or a display change can make that correction obsolete.
    local bottom = top + originalOffset - height
    if bottom < ws.workspaceTop or left >= ws.workspaceRight or left + width <= ws.workspaceLeft then
        return originalOffset
    end
    local function Overlaps(l, b, r, t)
        return left < r and left + width > l and bottom < t and bottom + height > b
    end
    if Overlaps(metrics.gameLeft, metrics.gameBottom, metrics.gameRight, metrics.gameTop) then
        return originalOffset
    end
    for _, region in ipairs(metrics.workspaceRegions or {}) do
        if Overlaps(region.x, region.y, region.x + region.width, region.y + region.height) then
            return originalOffset
        end
    end
    return ws.workspaceTop - top
end

-- Modern's unshifted dock looks like a deliberate workspace drop on a
-- left-hand workspace. Only borrow the exact Blizzard preset anchor until
-- a layout claims it. The rendered left may already include button clamping.
local function IsModernDock(manager, original)
    local presets = _G.EditModePresetLayoutManager
    if not manager or not manager.IsActiveLayoutPreset or not presets
        or not presets.GetModernSystemMap or not manager:IsActiveLayoutPreset() then return false end
    local layout = manager:GetActiveLayoutInfo()
    if not layout or layout.layoutIndex ~= Enum.EditModePresetLayouts.Modern then return false end
    local row = presets:GetModernSystemMap()[Enum.EditModeSystem.ChatFrame]
    local a = row and row.anchorInfo
    return a and a.point == "BOTTOMLEFT" and a.relativeTo == "UIParent"
        and a.relativePoint == "BOTTOMLEFT" and original[1] == a.point and original[3] == a.relativePoint
        and math.abs(original[4] - a.offsetX) < .01 and math.abs(original[5] - a.offsetY) < .01
end

function Offhand.UpdateProviderChatPosition(disabling)
    if not Offhand.Bridges or not Offhand.Bridges.SavePrimaryChatPosition or not Offhand.isForever or not OffhandCharDB or InCombatLockdown() then return end
    if disabling or (OffhandCharDB.chattySpanPosition and Offhand.db and Offhand.db.enabled) then
        Offhand.Bridges:SavePrimaryChatPosition(disabling)
    end
end

function Chat.UpdateMainhandBounds(metrics)
    if metrics and metrics.isSpanned and not (OffhandCharDB and OffhandCharDB.temporaryHUD) and Offhand.UpdateProviderChatPosition then Offhand.UpdateProviderChatPosition(false) end
    local frame, db = ChatFrame1, Offhand.db
    if not db or not Chat.IsForeverPrimary(frame) or InCombatLockdown()
        or frame:IsForbidden() or MOVING_CHATFRAME == frame then return end
    if frame:IsProtected() and not frame:CanChangeProtectedState() then return end
    local manager = EditModeManagerFrame
    if watchedFrame ~= frame then
        watchedFrame = frame
        hooksecurefunc(frame, "SetPoint", RefreshAfterNativeLayout)
    end
    if frame:GetNumPoints() ~= 1 then adjustment = nil; return end
    local point, relative, relPoint, x, y = frame:GetPoint(1)
    if adjustment then
        local a = adjustment.applied
        if point ~= a[1] or relative ~= a[2] or relPoint ~= a[3]
            or math.abs(x - a[4]) > 0.1 or math.abs(y - a[5]) > 0.1 then
            adjustment = nil
        end
    end
    if relative ~= UIParent then return end
    if Offhand.HUDCompatibility.HasCustomChatAddon() then adjustment = nil; return end
    if adjustment and adjustment.modern and not IsModernDock(manager, adjustment.original) then
        adjustment = nil
    end
    if not (metrics and metrics.isSpanned and db.enabled and db.dockChat ~= false
        and db.chatPosition == "GAME" and not (db.savedWorkspacePositions or {}).ChatFrame1) then
        if adjustment then SetAnchor(frame, adjustment.original); adjustment = nil end
        return
    end
    if (manager and manager:IsShown()) or frame.isInEditMode then return end
    local regions = Offhand.WorkspaceRegions
    local left, top, width, height = regions:FrameRect(frame)
    if not left or width <= 0 or height <= 0 then return end
    local right, bottom = left + width, top - height
    local frameLeft, frameRight, frameBottom, frameTop = left, right, bottom, top
    local factor = UIParent:GetEffectiveScale() / frame:GetEffectiveScale()
    if metrics.companionTopology and metrics.topologyStatus == "READY" and not frame:IsProtected()
        and (not adjustment or adjustment.modern) then
        local original = adjustment and adjustment.original or {point, relative, relPoint, x, y}
        if IsModernDock(manager, original) then
            local nx = original[4] + metrics.gameLeft * factor
            local ny = original[5] + metrics.gameBottom * factor
            if math.abs(nx - x) > .1 or math.abs(ny - y) > .1 then
                local applied = {point, relative, relPoint, nx, ny}
                adjustment = {original = original, applied = applied, modern = true}
                SetAnchor(frame, applied)
            end
            return
        end
    end
    local workspace, originalOffset
    if not adjustment or adjustment.workspace then
        originalOffset = adjustment and (adjustment.original[5] - y) / factor or 0
        workspace = GetVisibleWorkspace(metrics, left, bottom + originalOffset, width, height)
    end
    local dx, dy = 0, 0
    if workspace then
        dy = WorkspaceTabShift(metrics, workspace, ChatFrame1Tab, originalOffset)
    else
        for _, child in pairs({ChatFrame1EditBox, ChatFrame1Tab, frame.buttonFrame}) do
            local cx, cy, cw, ch = regions:FrameRect(child)
            if cx then
                left, right = math.min(left, cx), math.max(right, cx + cw)
                bottom, top = math.min(bottom, cy - ch), math.max(top, cy)
            end
        end
        dx = AxisShift(left, right, metrics.gameLeft, metrics.gameRight, frameLeft, frameRight)
        dy = AxisShift(bottom, top, metrics.gameBottom, metrics.gameTop, frameBottom, frameTop)
    end
    if math.abs(dx) < 0.1 and math.abs(dy) < 0.1 then return end
    local nextAnchor = {point, relative, relPoint, x + dx * factor, y + dy * factor}
    adjustment = {original = adjustment and adjustment.original or {point, relative, relPoint, x, y},
        applied = nextAnchor, workspace = workspace ~= nil}
    if workspace and dy == originalOffset then adjustment = nil end
    SetAnchor(frame, nextAnchor)
end

function Chat.Install(Canvas)
    local function HasCustomChatAddon()
        if Offhand.HUDCompatibility and Offhand.HUDCompatibility.HasCustomChatAddon then
            return Offhand.HUDCompatibility.HasCustomChatAddon()
        end
        return Offhand.Bridges and Offhand.Bridges:HasRole("hud.chat") or false
    end

    local function IsSecondaryBlizzardChatFrame(frame, suppliedName)
        local name = suppliedName or (frame and frame.GetName and frame:GetName())
        local index = name and tonumber(name:match("^ChatFrame(%d+)$"))
        return index and index > 1 or false
    end

    local function IsForeverCombatLog(frame, suppliedName)
        local name = suppliedName or (frame and frame.GetName and frame:GetName())
        return Offhand.isForever and name == "ChatFrame2"
    end

    local function IsChatTabAttachedToDock(frame)
        local dock = GENERAL_CHAT_DOCK or GeneralDockManager
        local name = frame and frame.GetName and frame:GetName()
        local tab = name and _G[name .. "Tab"]
        if not dock or not tab or type(tab.GetParent) ~= "function" then return false end
        local ok, parent = pcall(tab.GetParent, tab)
        if not ok or not parent then return false end
        if parent == dock then return true end
        if type(parent.GetParent) ~= "function" then return false end
        local parentOK, grandparent = pcall(parent.GetParent, parent)
        return parentOK and grandparent == dock or false
    end

    local function GetBlizzardChatDockMembership(frame)
        local dock = GENERAL_CHAT_DOCK or GeneralDockManager
        if not dock or type(dock.DOCKED_CHAT_FRAMES) ~= "table" then return nil end
        for _, dockedFrame in pairs(dock.DOCKED_CHAT_FRAMES) do
            if dockedFrame == frame then return true end
        end
        -- During Forever's multi-frame dock rebuild the membership array can lag
        -- behind the visible native tab hierarchy. A tab already parented to the
        -- dock (or its scroll child) is positive ownership evidence and must win.
        if IsChatTabAttachedToDock(frame) then return true end
        return false
    end

    local function IsBlizzardChatFrameDocked(frame, suppliedName)
        if not IsSecondaryBlizzardChatFrame(frame, suppliedName) then return false end
        -- Forever can leave isDocked/isStaticDocked set after a chat tab has been
        -- pulled out of the primary dock.  The dock manager's membership table is
        -- the current topology and must win over those stale compatibility fields.
        local membership = GetBlizzardChatDockMembership(frame)
        if membership ~= nil then return membership end
        if FCF_IsDocked then
            local ok, docked = pcall(FCF_IsDocked, frame)
            if ok and docked then return true end
        end
        if frame.isDocked == true or frame.isDocked == 1
            or frame.isStaticDocked == true then return true end
        return false
    end

    -- Native docking owns secondary-window visibility, size and anchors on all
    -- clients. A stale detached record must never show an inactive docked tab.
    -- Forever also defers apparently detached windows until its dock settles;
    -- only the tracked-chat path may apply those positions after settlement.
    function Canvas:ShouldDeferSecondaryChatRestore(frame, suppliedName)
        if not frame then return false end
        local name = suppliedName or (frame.GetName and frame:GetName())
        if name and name:match("^ChatFrame%d+$") and HasCustomChatAddon() then return true end
        if IsStockWrath() and IsSecondaryBlizzardChatFrame(frame, name) then
            -- FloatingChatFrame_Update shows the window before restoring its saved
            -- dock slot. An empty dock list during OnShow does not imply detachment.
            local shown, savedSlot = ReadNativeChatWindow(tonumber(name:match("(%d+)$")))
            return not (frame:IsShown() and (shown == true or shown == 1) and not savedSlot
                and not frame.isDocked and GetBlizzardChatDockMembership(frame) == false)
        end
        if frame._OffhandApplyingTrackedChatPosition then return false end
        return IsSecondaryBlizzardChatFrame(frame, suppliedName)
            and (Offhand.isForever or IsBlizzardChatFrameDocked(frame, suppliedName))
            or false
    end

    function Canvas:IsInactiveNativeChatWindow(frame)
        -- On 3.3.5a even the primary message frame can be hidden while its dock
        -- rebuilds. Keep the native visibility decision through position restore.
        if IsStockWrath() and frame and not frame:IsShown() then return true end
        local dock = GENERAL_CHAT_DOCK or GeneralDockManager
        if not frame or not dock or not FCFDock_GetSelectedWindow then return false end
        -- The primary frame anchors the dock even while another tab is active.
        -- Its saved position may restore, but its hidden message area must not
        -- be shown over the selected tab during reload or a zone transition.
        if frame ~= _G.ChatFrame1 and frame ~= dock.primary
            and not IsBlizzardChatFrameDocked(frame) then return false end
        local ok, selected = pcall(FCFDock_GetSelectedWindow, dock)
        return ok and selected and selected ~= frame or false
    end

    local ClearTrackedChatState

    -- Forever rebuilds the chat dock over several frames during login, reload and
    -- Edit Mode transitions. A single absent DOCKED_CHAT_FRAMES entry is therefore
    -- not proof that a secondary chat window is detached. Require two separated
    -- observations before Offhand restores a floating window; a positive dock
    -- observation wins immediately and ambiguous transitions are left to Blizzard.
    local function QueueForeverChatDockSettlement(frame, purpose, callback)
        if not Offhand.isForever or not frame or type(callback) ~= "function"
            or not C_Timer or not C_Timer.After then return false end

        Canvas._foreverChatDockSettlements = Canvas._foreverChatDockSettlements
            or setmetatable({}, {__mode = "k"})
        local frameState = Canvas._foreverChatDockSettlements[frame]
        if not frameState then
            frameState = {}
            Canvas._foreverChatDockSettlements[frame] = frameState
        end
        if frameState[purpose] then return true end

        local state = { first = nil }
        frameState[purpose] = state
        C_Timer.After(0.25, function()
            if frameState[purpose] ~= state then return end
            state.first = GetBlizzardChatDockMembership(frame)
        end)
        C_Timer.After(1.00, function()
            if frameState[purpose] ~= state then return end
            frameState[purpose] = nil
            local second = GetBlizzardChatDockMembership(frame)
            if second == true then
                callback(true)
            elseif state.first == false and second == false then
                callback(false)
            else
                callback(nil)
            end
        end)
        return true
    end

    local openBeforeMenu = setmetatable({}, {__mode = "k"})
    local pendingAppearance = setmetatable({}, {__mode = "k"})

    local function RefreshDetachedChatPresentation(frame, suppliedName, restoringPosition, menuTransition)
        local name = suppliedName or (frame and frame.GetName and frame:GetName())
        if IsStockWrath() or not IsSecondaryBlizzardChatFrame(frame, name) or HasCustomChatAddon()
            or (frame.IsForbidden and frame:IsForbidden())
            or IsForeverCombatLog(frame, name)
            or GetBlizzardChatDockMembership(frame) ~= false
            or frame.isTemporary or frame.minimized or frame._OffhandDragging or MOVING_CHATFRAME == frame
            or (InCombatLockdown and InCombatLockdown())
            or frame._OffhandRefreshingChatPresentation then return false end

        local id = frame.GetID and frame:GetID() or tonumber(name:match("(%d+)$"))
        local tab = _G[name .. "Tab"]
        local shown, docked, r, g, b, alpha = ReadNativeChatWindow(id)
        local hiddenByMenu = menuTransition == "open" and openBeforeMenu[frame]
            and shown == false and tab and tab.IsShown and tab:IsShown()
        -- A stale Offhand position cannot establish that a native chat window
        -- is open. In particular, settings and menu callbacks can arrive after
        -- a tab has closed or been docked.
        if Offhand.isForever then
            if not id or id > (NUM_CHAT_WINDOWS or 10) or docked or (shown ~= true and not hiddenByMenu) then
                return false
            end
            if not restoringPosition and not (tab and tab.IsShown and tab:IsShown()) then return false end
        end

        -- Forever can leave the runtime dock flag behind after restoring a
        -- detached tab. A position restore can normalize that flag without
        -- changing Blizzard's saved visibility or docking state.
        frame._OffhandRefreshingChatPresentation = true
        if restoringPosition then
            if not Offhand.isForever then
                if id and SetChatWindowShown then pcall(SetChatWindowShown, id, true) end
                if id and SetChatWindowDocked then pcall(SetChatWindowDocked, id, false) end
                local wasLocked = frame.isLocked
                if wasLocked ~= nil and FCF_SetLocked then
                    pcall(FCF_SetLocked, frame, wasLocked)
                end
            end
            frame.isDocked = nil
        end

        -- A docked frame may have every CHAT_FRAME_TEXTURES entry faded to
        -- zero. Reapply the player's own saved background color and opacity through
        -- Blizzard's setters so its floating border/background becomes visible
        -- without Offhand inventing or persisting presentation values.
        if type(r) == "number" and type(g) == "number" and type(b) == "number" and FCF_SetWindowColor then
            pcall(FCF_SetWindowColor, frame, r, g, b, true)
        end
        if type(alpha) == "number" and FCF_SetWindowAlpha then
            pcall(FCF_SetWindowAlpha, frame, alpha, true)
        end
        -- Reapply the presentation of a window Blizzard still considers open.
        if FCF_CheckShowChatFrame then
            pcall(FCF_CheckShowChatFrame, frame)
        else
            if frame.Show then pcall(frame.Show, frame) end
        end
        if hiddenByMenu and frame:IsShown() and SetChatWindowShown then
            -- Forever's native OnHide writes false even when the open tab
            -- survived the menu transition. Preserve the observed open intent.
            pcall(SetChatWindowShown, id, true)
        end
        -- FCF_CheckShowChatFrame expects the scrolling message frame, not its tab.
        -- Forever can leave the tab hidden even after the saved shown bit is fixed.
        if restoringPosition and tab and tab.Show then pcall(tab.Show, tab) end
        if FCF_FadeInChatFrame then pcall(FCF_FadeInChatFrame, frame) end
        frame._OffhandRefreshingChatPresentation = nil
        return true
    end

    -- Earlier Beta 21 recovery could mistake an inactive Combat Log for a lost
    -- detached window, show ChatFrame2 over General and persist docked=false. Never
    -- synthesize visibility for the built-in Combat Log. When Blizzard's settled
    -- dock positively owns it, return saved docking and visibility entirely to
    -- Blizzard and remove only Offhand's stale position record.
    function Canvas:ReconcileForeverCombatLogOwnership()
        if not Offhand.isForever or HasCustomChatAddon() or not Offhand.db
            or not Offhand.db.enabled then return false end
        local frame = _G.ChatFrame2
        if not frame then return false end

        local function reconcile(isDocked)
            if not Offhand.isForever or not Offhand.db or not Offhand.db.enabled
                or isDocked ~= true then return end

            local nativeDocked
            if FCF_GetChatWindowInfo then
                local values = {pcall(FCF_GetChatWindowInfo, 2)}
                if values[1] then nativeDocked = values[10] end
            end
            local compatibility = type(OffhandDB) == "table" and OffhandDB.compatibility
            local unsafeRecoveryRan = type(compatibility) == "table"
                and (tonumber(compatibility.detachedCombatLogRecoveryVersion) or 0) >= 1
            -- A native false value can also describe a genuinely detached Combat
            -- Log passing through Forever's startup dock. Repair it only when the
            -- removed unsafe migration records that it previously took ownership,
            -- and the tab hierarchy independently confirms the current native dock.
            if nativeDocked == false then
                if not unsafeRecoveryRan or not IsChatTabAttachedToDock(frame) then return end
                if SetChatWindowDocked then pcall(SetChatWindowDocked, 2, true) end
                compatibility.detachedCombatLogRecoveryVersion = nil
                compatibility.combatLogOwnershipRepairVersion = 1
            elseif nativeDocked ~= true then
                return
            end

            ClearTrackedChatState("ChatFrame2")

            local dock = GENERAL_CHAT_DOCK or GeneralDockManager
            local selected
            if dock and FCFDock_GetSelectedWindow then
                local ok, value = pcall(FCFDock_GetSelectedWindow, dock)
                if ok then selected = value end
            end
            if selected and selected ~= frame and frame.IsShown and frame:IsShown()
                and frame.Hide then
                pcall(frame.Hide, frame)
            end
        end

        -- Positive dock evidence is authoritative and can be handed back before
        -- the first rendered frame. Only an apparent absence needs settlement.
        if GetBlizzardChatDockMembership(frame) == true then
            reconcile(true)
            return true
        end
        return QueueForeverChatDockSettlement(frame, "combat-log-ownership", reconcile)
    end

    local function QueueDetachedChatPresentationRefresh(frame, menuTransition)
        if not frame or frame._OffhandRefreshingChatPresentation or HasCustomChatAddon()
            or not Offhand.db or not Offhand.db.enabled then return end
        local name = frame.GetName and frame:GetName()
        if not IsSecondaryBlizzardChatFrame(frame, name)
            or IsForeverCombatLog(frame, name)
            or GetBlizzardChatDockMembership(frame) ~= false then return end
        if menuTransition and Offhand.db.savedWorkspacePositions
            and Offhand.db.savedWorkspacePositions[name] then return end
        local pending = pendingAppearance[frame]
        if pending then
            if menuTransition then pending.menuTransition = menuTransition end
            return
        end
        pending = {menuTransition = menuTransition}
        local function OwnsPresentation()
            local db = Offhand.db
            if not db or not db.enabled then return false end
            local workspace = db.savedWorkspacePositions and db.savedWorkspacePositions[name]
            if pending.menuTransition then return not workspace end
            return workspace or (db.savedMainPositions and db.savedMainPositions[name])
        end
        if not OwnsPresentation() then return end

        local function refresh(finalPass)
            if OwnsPresentation() and not frame._OffhandRefreshingChatPresentation then
                RefreshDetachedChatPresentation(frame, name, false, pending.menuTransition)
            end
            if finalPass then pendingAppearance[frame] = nil end
        end
        pendingAppearance[frame] = pending
        if C_Timer and C_Timer.After then
            -- Forever's chat Settings flow performs another dock-oriented fade
            -- after the color/opacity setters return. The next-frame replay keeps
            -- ordinary picker changes responsive; the bounded settlement pass
            -- restores the final saved values after that later native fade.
            C_Timer.After(0, function() refresh(false) end)
            C_Timer.After(0.20, function() refresh(true) end)
        else
            refresh(true)
        end
    end

    -- Settings and the Game Menu may change floating chat presentation without
    -- using the color and opacity setters. Observe their own visibility and
    -- restore only native open windows without hooking the protected menu.
    function Canvas:MonitorDetachedChatSettingsPresentation()
        if HasCustomChatAddon() or not Offhand.db or not Offhand.db.enabled
            or (Offhand.IsBlizzardInputReserved and Offhand:IsBlizzardInputReserved())
            or (InCombatLockdown and InCombatLockdown()) then return end
        local settingsShown = ChatConfigFrame and ChatConfigFrame.IsShown
            and ChatConfigFrame:IsShown() or false
        local transitioned = settingsShown ~= self._detachedChatSettingsWasShown
        self._detachedChatSettingsWasShown = settingsShown
        local menuShown = GameMenuFrame and GameMenuFrame.IsShown and GameMenuFrame:IsShown() or false
        local menuTransition = (self._detachedChatMenuWasShown or false) ~= menuShown
            and (menuShown and "open" or "close")
        self._detachedChatMenuWasShown = menuShown

        for i = 3, (NUM_CHAT_WINDOWS or 10) do
            local frame = _G["ChatFrame" .. i]
            if menuTransition then QueueDetachedChatPresentationRefresh(frame, menuTransition) end
            if transitioned or settingsShown then QueueDetachedChatPresentationRefresh(frame) end
            if frame and not menuShown and not menuTransition then
                local tab = _G["ChatFrame" .. i .. "Tab"]
                local shown, docked
                if not (frame.IsForbidden and frame:IsForbidden()) and frame:IsShown()
                    and not frame.isTemporary and not frame.minimized
                    and tab and tab:IsShown() and GetBlizzardChatDockMembership(frame) == false then
                    shown, docked = ReadNativeChatWindow(i)
                end
                openBeforeMenu[frame] = shown == true and not docked or nil
            end
        end
    end

    ClearTrackedChatState = function(name)
        if not name or not Offhand.db then return false end
        local cleared = false
        for _, key in ipairs({"savedWorkspacePositions", "savedMainPositions", "openWorkspacePanels"}) do
            local records = Offhand.db[key]
            if records and records[name] ~= nil then
                records[name] = nil
                cleared = true
            end
        end
        if Offhand.ForeverPersistence and Offhand.ForeverPersistence.ClearPosition then
            Offhand.ForeverPersistence:ClearPosition(name)
        end
        return cleared
    end

    local function RelinquishDockedChatPosition(frame, suppliedName)
        local name = suppliedName or (frame and frame.GetName and frame:GetName())
        if not name or not IsBlizzardChatFrameDocked(frame, name) then return false end
        ClearTrackedChatState(name)

        -- A custom chat addon can reparent the native Combat Log (ChatFrame2),
        -- anchor it on two sides inside its own holder, and hide Blizzard's
        -- chrome. Never resize or reanchor that borrowed native frame.
        if HasCustomChatAddon() then return true end

        local dock = GENERAL_CHAT_DOCK or GeneralDockManager
        local primary = dock and dock.primary or _G.ChatFrame1
        if primary and primary ~= frame and primary.GetWidth and primary.GetHeight
            and frame.SetSize then
            local width, height = primary:GetWidth(), primary:GetHeight()
            local currentWidth = frame.GetWidth and frame:GetWidth()
            local currentHeight = frame.GetHeight and frame:GetHeight()
            if width and width > 0 and height and height > 0
                and (not currentWidth or not currentHeight
                    or math.abs(currentWidth - width) > 0.001
                    or math.abs(currentHeight - height) > 0.001) then
                pcall(frame.SetSize, frame, width, height)
            end
        end
        if primary and primary ~= frame and primary.GetFont and FCF_SetChatWindowFontSize then
            local _, fontSize = primary:GetFont()
            if type(fontSize) == "number" and fontSize > 0 then
                pcall(FCF_SetChatWindowFontSize, nil, frame, fontSize)
            end
        end
        return true
    end

    -- A custom chat addon can reuse Blizzard's primary edit box while anchoring
    -- it to an unnamed window of its own.  Reattaching that edit box to the hidden
    -- ChatFrame1 makes Enter focus a valid but invisible input field.
    local function ShouldManageBlizzardChatEditBox(frame)
        return frame == ChatFrame1 and not HasCustomChatAddon()
    end

    return {
        HasCustomChatAddon = HasCustomChatAddon,
        IsSecondaryBlizzardChatFrame = IsSecondaryBlizzardChatFrame,
        IsForeverCombatLog = IsForeverCombatLog,
        GetBlizzardChatDockMembership = GetBlizzardChatDockMembership,
        IsBlizzardChatFrameDocked = IsBlizzardChatFrameDocked,
        QueueForeverChatDockSettlement = QueueForeverChatDockSettlement,
        RefreshDetachedChatPresentation = RefreshDetachedChatPresentation,
        QueueDetachedChatPresentationRefresh = QueueDetachedChatPresentationRefresh,
        ClearTrackedChatState = ClearTrackedChatState,
        RelinquishDockedChatPosition = RelinquishDockedChatPosition,
        ShouldManageBlizzardChatEditBox = ShouldManageBlizzardChatEditBox,
    }
end

-- Explicit support capture only. Never read chat contents or alter native
-- snapping, anchors, docking, visibility or the account-wide snap preference.
function Chat:GetPlacementDiagnostics(compact)
    local function Secret(value)
        return issecretvalue and issecretvalue(value)
    end
    local function Field(object, key)
        if Secret(object) or object == nil then return nil end
        local ok, value = pcall(function() return object[key] end)
        if ok and not Secret(value) then return value end
    end
    local function Read(object, method, ...)
        local fn = Field(object, method)
        if type(fn) ~= "function" then return nil end
        local ok, value = pcall(fn, object, ...)
        if ok and not Secret(value) then return value end
    end
    local function Atom(value)
        if Secret(value) then return "secret" end
        if type(value) == "boolean" then return value and "yes" or "no" end
        if type(value) == "number" then
            if value ~= value or value == math.huge or value == -math.huge then return "unknown" end
            return string.format("%.3f", value)
        end
        if type(value) == "string" then return value:gsub("[|%c]", "?"):sub(1, 64) end
        return "unknown"
    end
    local function Name(frame)
        if Secret(frame) then return "secret" end
        local kind = type(frame)
        if kind ~= "table" and kind ~= "userdata" then return "unknown" end
        if Read(frame, "IsForbidden") == true then return "forbidden" end
        return Atom(Read(frame, "GetName"))
    end
    if InCombatLockdown and InCombatLockdown() then return {"state=combat-deferred"} end
    local compatibility = Offhand.HUDCompatibility
    local owner = "Blizzard"
    if compatibility and compatibility.IsAddonPresent then
        -- Chat providers name their segments in order; a present one is listed.
        local providers = {}
        for _, segment in ipairs(Offhand.Bridges and Offhand.Bridges:GetDiagnosticSegments("chat") or {}) do
            if compatibility.IsAddonPresent(segment.present) then providers[#providers + 1] = segment.label end
        end
        if #providers > 0 then owner = table.concat(providers, ",") end
    end
    local manager = _G.EditModeManagerFrame
    local dock = _G.GENERAL_CHAT_DOCK or _G.GeneralDockManager
    local selected
    if dock and FCFDock_GetSelectedWindow then
        local ok, frame = pcall(FCFDock_GetSelectedWindow, dock)
        if ok then selected = frame end
    end
    local lines = {"ChatProviders=" .. owner .. " | EditMode=" .. Atom(Read(manager, "IsShown"))
        .. " | GameMenu=" .. Atom(Read(_G.GameMenuFrame, "IsShown"))
        .. " | SnapToElements=" .. Atom(Read(manager, "IsSnapEnabled")) .. " | DockSelected=" .. Name(selected)}
    local db = Offhand.db or {}
    local omitted = 0
    for index = 1, 10 do
        local name = "ChatFrame" .. index
        local frame = _G[name]
        if frame then
            if Read(frame, "IsForbidden") == true then
                lines[#lines + 1] = name .. "=forbidden"
            elseif compact and index > 1 and Read(frame, "IsShown") == false
                and (Field(frame, "isDocked") == nil or Field(frame, "isDocked") == false
                    or Field(frame, "isDocked") == 0)
                and not (db.savedWorkspacePositions and db.savedWorkspacePositions[name])
                and not (db.savedMainPositions and db.savedMainPositions[name]) then
                omitted = omitted + 1
            else
                local points, getPoint = {}, Field(frame, "GetPoint")
                local count = Read(frame, "GetNumPoints")
                if type(count) == "number" and count == count and count >= 0 and count <= 8
                    and type(getPoint) == "function" then
                    for pointIndex = 1, math.min(math.floor(count), 2) do
                        local ok, point, relative, relativePoint, x, y = pcall(getPoint, frame, pointIndex)
                        if ok then
                            points[#points + 1] = Atom(point) .. ":" .. Name(relative)
                                .. ":" .. Atom(relativePoint) .. ":" .. Atom(x) .. "/" .. Atom(y)
                        end
                    end
                end
                local saved = db.savedWorkspacePositions and db.savedWorkspacePositions[name] and "workspace"
                    or db.savedMainPositions and db.savedMainPositions[name] and "mainhand" or "none"
                local nativeShown, nativeDocked
                if FCF_GetChatWindowInfo and index <= (NUM_CHAT_WINDOWS or 10) then
                    nativeShown, nativeDocked = ReadNativeChatWindow(index)
                end
                local membership = ""
                if IsStockWrath() then
                    local member
                    if dock and FCFDock_HasDockedChatFrame then
                        local ok, value = pcall(FCFDock_HasDockedChatFrame, dock, frame)
                        if ok then member = value and true or false end
                    end
                    membership = " | inDock=" .. Atom(member)
                end
                lines[#lines + 1] = name .. " shown=" .. Atom(Read(frame, "IsShown"))
                    .. " | visible=" .. Atom(Read(frame, "IsVisible"))
                    .. " | effectiveAlpha=" .. Atom(Read(frame, "GetEffectiveAlpha"))
                    .. " | tabShown=" .. Atom(Read(_G[name .. "Tab"], "IsShown"))
                    .. " | nativeShown=" .. Atom(nativeShown) .. " | nativeDocked=" .. Atom(nativeDocked)
                    .. " | docked=" .. Atom(Field(frame, "isDocked")) .. membership
                    .. " | EditMode=" .. Atom(Field(frame, "isInEditMode"))
                    .. " | snapTarget=" .. Name(Field(frame, "snappedToFrame"))
                    .. " | parent=" .. Name(Read(frame, "GetParent"))
                    .. " | rect(L/B/W/H)=" .. Atom(Read(frame, "GetLeft")) .. "/"
                        .. Atom(Read(frame, "GetBottom")) .. "/" .. Atom(Read(frame, "GetWidth"))
                        .. "/" .. Atom(Read(frame, "GetHeight"))
                    .. " | scale=" .. Atom(Read(frame, "GetEffectiveScale"))
                    .. " | saved=" .. saved .. " | anchors=" .. (#points > 0 and table.concat(points, ";") or "unresolved")
            end
        end
    end
    if omitted > 0 then
        lines[#lines + 1] = "Other hidden/untracked windows=" .. omitted
            .. " | Inspect all anchors with /offhand diag chat"
    end
    return lines
end

