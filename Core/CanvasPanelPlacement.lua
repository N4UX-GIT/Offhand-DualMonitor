-- Panel placement measurement and Social/Communities anchor ownership.
local _, Offhand = ...
local Placement = {}
Offhand.CanvasPanelPlacement = Placement

local mainhandInset = 12
local function MainhandBounds(metrics, width, height)
    local inset = mainhandInset
    local minX = metrics.gameLeft + inset
    local maxX = math.max(minX, metrics.gameRight - width - inset)
    -- An oversized panel keeps its title on-screen. Use the same limit when
    -- comparing a saved position so the repair pass can settle.
    local maxY = metrics.gameTop - inset
    local minY = math.min(maxY, metrics.gameBottom + height + inset)
    return minX, maxX, minY, maxY
end

local diagnosticPanelNames = {
    "CharacterFrame", "SkillFrame", "PlayerSpellsFrame", "SpellBookFrame",
    "ClassTrainerFrame",
    "ProfessionsFrame", "ProfessionsBookFrame", "TradeSkillFrame", "CraftFrame",
    "WorldMapFrame", "GameMenuFrame", "GamepadReticle",
}

local function IsPublic(value)
    return type(issecretvalue) ~= "function" or not issecretvalue(value)
end

local function IsPublicNumber(value)
    return IsPublic(value) and type(value) == "number" and value > -math.huge and value < math.huge
end

-- Only explicit missing-window recovery shares a placement pass. Measure in
-- UIParent units, including windows saved by an earlier confirmation.
local function ReservePanel(occupied, frame, mainhand)
    if not frame or (frame.IsForbidden and frame:IsForbidden()) or not frame:IsVisible() then return end
    local x, y = frame:GetLeft(), frame:GetTop()
    local w, h = frame:GetWidth(), frame:GetHeight()
    local scale, parent = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if not IsPublicNumber(x) or not IsPublicNumber(y) or not IsPublicNumber(w) or not IsPublicNumber(h)
        or not IsPublicNumber(scale) or not IsPublicNumber(parent)
        or w <= 0 or h <= 0 or scale <= 0 or parent <= 0 then return end
    local k = scale / parent
    if mainhand and (x*k >= mainhand.gameRight or (x+w)*k <= mainhand.gameLeft
        or (y-h)*k >= mainhand.gameTop or y*k <= mainhand.gameBottom) then return end
    occupied[#occupied+1] = {left=x*k, right=(x+w)*k, top=y*k, bottom=(y-h)*k}
end

local function RecoveryAnchor(occupied, cx, cy, width, height, minX, maxX, minY, maxY)
    local bestX, bestY, leastOverlap, nearest
    local function Try(x, y)
        x, y = math.max(minX, math.min(x, maxX)), math.max(minY, math.min(y, maxY))
        local overlap = 0
        for _, r in ipairs(occupied) do
            local dx = math.min(x+width, r.right) - math.max(x, r.left)
            local dy = math.min(y, r.top) - math.max(y-height, r.bottom)
            if dx > 0 and dy > 0 then overlap = overlap + dx*dy end
        end
        local distance = (x-cx)^2 + (y-cy)^2
        if not leastOverlap or overlap < leastOverlap or overlap == leastOverlap and distance < nearest then
            bestX, bestY, leastOverlap, nearest = x, y, overlap, distance
        end
    end
    Try(cx, cy)
    if leastOverlap == 0 then return cx, cy end
    -- Prefer adjacent space. On crowded or undersized screens keep the
    -- existing title-bar bounds and choose the least obstructed location.
    for _, r in ipairs(occupied) do
        Try(r.right+mainhandInset, cy)
        Try(r.left-width-mainhandInset, cy)
        Try(cx, r.bottom-mainhandInset)
        Try(cx, r.top+height+mainhandInset)
    end
    if leastOverlap > 0 then
        Try(minX, maxY)
        Try(maxX, maxY)
        Try(minX, minY)
        Try(maxX, minY)
    end
    return bestX, bestY
end

local function ReadMapNumber(getter, arg)
    if type(getter) ~= "function" then return end
    local ok, value = pcall(getter, arg)
    if ok and IsPublicNumber(value) then return value end
end

local function ShownWorldMap()
    local frame = _G.WorldMapFrame
    if not IsPublic(frame) or not frame or (frame.IsForbidden and frame:IsForbidden()) then return end
    local shown = frame:IsShown()
    if IsPublic(shown) and shown then return frame end
end

local function ShownWorldMapValue(method)
    local frame = ShownWorldMap()
    if frame and type(frame[method]) == "function" then return frame[method](frame) end
end

local function DescribeWorldMapView()
    local id = ReadMapNumber(ShownWorldMapValue, "GetMapID")
    local zoom = ReadMapNumber(ShownWorldMapValue, "GetCanvasZoomPercent")
    local player = C_Map and ReadMapNumber(C_Map.GetBestMapForUnit, "player")
    return string.format("World Map view | mapID=%s | nativeZoom=%s | playerMapID=%s",
        id or "unavailable", zoom and string.format("%.1f%%", zoom * 100) or "unavailable", player or "unavailable")
end

-- Sample the live Escape paths only when the player requests panel diagnostics.
local function DescribeWorldMapEscape(isOnWorkspace)
    local map = _G.WorldMapFrame
    if InCombatLockdown() then return "deferred in combat" end
    if not IsPublic(map) then return "unavailable" end
    if not map then return "not loaded" end
    if map.IsForbidden and map:IsForbidden() then return "forbidden" end

    local slot = "unavailable"
    if GetUIPanel then
        slot = "none"
        for _, area in ipairs({"left", "center", "right", "doublewide", "fullscreen"}) do
            local frame = GetUIPanel(area)
            if not IsPublic(frame) then slot = "unavailable"
            elseif frame == map then slot = area; break end
        end
    end
    local special = "unavailable"
    if UISpecialFrames then
        special = "no"
        for _, name in pairs(UISpecialFrames) do
            if not IsPublic(name) then special = "unavailable"
            elseif name == "WorldMapFrame" then special = "yes"; break end
        end
    end
    local function YesNo(value)
        if IsPublic(value) and type(value) == "boolean" then return value and "yes" or "no" end
        return "unavailable"
    end
    local shown = map:IsShown()
    local workspace = IsPublic(shown) and shown and isOnWorkspace and YesNo(isOnWorkspace(map)) or "unavailable"
    local binding = GetBindingAction and GetBindingAction("ESCAPE", true)
    if not IsPublic(binding) or type(binding) ~= "string" then binding = "unavailable"
    elseif binding == "" then binding = "unbound" end
    return string.format("shown=%s | onOffhand=%s | maximized=%s | persistence=%s | slot=%s | specialFrame=%s | binding=%s",
        YesNo(shown), workspace, YesNo(map.IsMaximized and map:IsMaximized()),
        YesNo(Offhand.db and Offhand.db.persistentWorkspacePanels ~= false), slot, special, binding)
end

local function DiagnosticFrameName(frame)
    if not IsPublic(frame) then return "unavailable" end
    if not frame then return "none" end
    if frame == UIParent then return "UIParent" end
    if frame.IsForbidden and frame:IsForbidden() then return "forbidden" end
    local name = frame.GetName and frame:GetName()
    return IsPublic(name) and type(name) == "string" and name or "unnamed"
end

local function DescribeInspectInteraction()
    local inspect = _G.InspectFrame
    if not IsPublic(inspect) or not inspect or (inspect.IsForbidden and inspect:IsForbidden()) then return end
    local shown = inspect:IsShown()
    if not IsPublic(shown) or not shown then return end
    local function Flag(frame, key)
        if not IsPublic(frame) or not frame or (frame.IsForbidden and frame:IsForbidden())
            or type(frame[key]) ~= "function" then return "unavailable" end
        local ok, value = pcall(frame[key], frame)
        return ok and IsPublic(value) and type(value) == "boolean" and tostring(value) or "unavailable"
    end
    local close = inspect.CloseButton or _G.InspectFrameCloseButton
    local focus
    if GetMouseFoci then
        local foci = GetMouseFoci()
        if IsPublic(foci) and type(foci) == "table" then focus = foci[1] end
    elseif GetMouseFocus then
        focus = GetMouseFocus()
    end
    return string.format("Inspect interaction | characterShown=%s | left=%s | center=%s | closeVisible=%s | closeEnabled=%s | closeMouse=%s | mouseFocus=%s",
        Flag(_G.CharacterFrame, "IsShown"), GetUIPanel and DiagnosticFrameName(GetUIPanel("left")) or "unavailable",
        GetUIPanel and DiagnosticFrameName(GetUIPanel("center")) or "unavailable", Flag(close, "IsVisible"),
        Flag(close, "IsEnabled"), Flag(close, "IsMouseClickEnabled"), DiagnosticFrameName(focus))
end

local function DescribePanelPlacement(frame, parentScale, includeVisibility)
    if frame.IsForbidden and frame:IsForbidden() then return "forbidden" end
    local visibility = ""
    if includeVisibility then
        local shown = frame:IsShown()
        local visible = frame.IsVisible and frame:IsVisible()
        local alpha = frame.GetEffectiveAlpha and frame:GetEffectiveAlpha()
        visibility = string.format(" | shown=%s | visible=%s | effAlpha=%s",
            IsPublic(shown) and type(shown) == "boolean" and tostring(shown) or "unavailable",
            IsPublic(visible) and type(visible) == "boolean" and tostring(visible) or "unavailable",
            IsPublicNumber(alpha) and string.format("%.2f", alpha) or "unavailable")
    elseif not frame:IsShown() or (frame.IsVisible and not frame:IsVisible()) then return end
    local parent = DiagnosticFrameName(frame:GetParent())
    local rect, anchor = "unavailable", "unavailable"
    local scale = frame:GetEffectiveScale()
    local readRect, x, y, width, height = pcall(frame.GetRect, frame)
    if readRect and IsPublicNumber(scale) and scale > 0 and IsPublicNumber(parentScale) and parentScale > 0
        and IsPublicNumber(x) and IsPublicNumber(y) and IsPublicNumber(width) and IsPublicNumber(height) then
        local factor = scale / parentScale
        rect = string.format("%.1f/%.1f/%.1f/%.1f", x * factor, y * factor, width * factor, height * factor)
    end
    if frame.GetPoint then
        local ok, point, relative, relativePoint, offsetX, offsetY = pcall(frame.GetPoint, frame, 1)
        if ok and IsPublic(point) and type(point) == "string" and IsPublic(relativePoint)
            and type(relativePoint) == "string" and IsPublicNumber(offsetX) and IsPublicNumber(offsetY) then
            anchor = string.format("%s/%s/%s/%.1f/%.1f", point, DiagnosticFrameName(relative), relativePoint, offsetX, offsetY)
        end
    end
    return string.format("parent=%s | rectUI=%s | anchor=%s | effScale=%s", parent, rect, anchor,
        IsPublicNumber(scale) and string.format("%.3f", scale) or "unavailable") .. visibility
end

-- Owner-saved anchors the bridges report beside a diagnostic root (slot
-- panelPlacement, segments naming that root's frame): " | label=value".
local function DescribeOwnerAnchors(name)
    local text = ""
    for _, segment in ipairs(Offhand.Bridges and Offhand.Bridges:GetDiagnosticSegments("panelPlacement") or {}) do
        if segment.frame == name and type(segment.value) == "function" then
            local ok, value = pcall(segment.value)
            text = text .. " | " .. segment.label .. "=" .. (ok and type(value) == "string" and value or "unavailable")
        end
    end
    return text
end

-- Keep the native panel manager's secure placement path in combat. These
-- are Blizzard's layout offsets, not attributes on the protected panels.
local stockPanelOffsets = { LEFT_OFFSET = 16, TOP_OFFSET = -116, RIGHT_OFFSET_BUFFER = 80 }
local nativeOffsetOwner, appliedPanelOffsets

-- The center slot keeps UIParent as its horizontal anchor, even when our
-- TOP_OFFSET has already placed its top edge on Mainhand. Only undo that
-- translation for a point actually produced by the native panel manager.
function Placement.GetCenterPanelMainhandInset(frame, nativeY)
    if not appliedPanelOffsets or not GetUIPanel or GetUIPanel("center") ~= frame
        or not ClampUIPanelY or not frame.GetAttribute or not frame.GetScale
        or nativeOffsetOwner ~= GetUIPanelLayoutFrame() then return end
    local top = GetUIPanelLayoutAttribute("TOP_OFFSET")
    local scale = frame:GetScale()
    if not IsPublicNumber(top) or top ~= appliedPanelOffsets.TOP_OFFSET
        or not IsPublicNumber(scale) or scale <= 0 then return end
    -- The native center-slot transaction has populated the frame attributes.
    -- Its GetUIPanelAttribute helper is private on Forever build 71139.
    local yOffset = frame:GetAttribute("UIPanelLayout-yoffset")
    local minimum = frame:GetAttribute("UIPanelLayout-minYOffset")
    local bottomClamp = frame:GetAttribute("UIPanelLayout-bottomClampOverride")
    if not (IsPublic(yOffset) and IsPublic(minimum) and IsPublic(bottomClamp)) then return end
    if (yOffset ~= nil and not IsPublicNumber(yOffset)) or (minimum ~= nil and not IsPublicNumber(minimum))
        or (bottomClamp ~= nil and not IsPublicNumber(bottomClamp)) then return end
    local expected = ClampUIPanelY(frame, top + (yOffset or 0), minimum, bottomClamp)
    if not IsPublicNumber(expected) or math.abs(nativeY - expected / scale) > 0.01 then return end
    return nativeY + (stockPanelOffsets.TOP_OFFSET - top) / scale
end

function Placement.RefreshNativeMainhandOrigin(metrics, enabled)
    if not Offhand.isForever or InCombatLockdown() or not GetUIPanelLayoutFrame
        or not GetUIPanelLayoutAttribute or not SetUIPanelLayoutAttribute then return end

    local layout = GetUIPanelLayoutFrame()
    if not layout or not layout.CanChangeProtectedState or layout:CanChangeProtectedState() ~= true then return end
    if nativeOffsetOwner ~= layout then
        nativeOffsetOwner, appliedPanelOffsets = layout, nil
    end

    local desired = stockPanelOffsets
    if enabled and metrics and metrics.isSpanned then
        local top, right = UIParent:GetTop(), UIParent:GetRight()
        if IsPublicNumber(top) and IsPublicNumber(right)
            and IsPublicNumber(metrics.gameLeft) and IsPublicNumber(metrics.gameTop)
            and IsPublicNumber(metrics.gameRight) then
            desired = {
                LEFT_OFFSET = stockPanelOffsets.LEFT_OFFSET + metrics.gameLeft,
                TOP_OFFSET = stockPanelOffsets.TOP_OFFSET - math.max(0, top - metrics.gameTop),
                RIGHT_OFFSET_BUFFER = stockPanelOffsets.RIGHT_OFFSET_BUFFER + math.max(0, right - metrics.gameRight),
            }
        end
    end

    local expected = appliedPanelOffsets or stockPanelOffsets
    local current = {}
    for key in pairs(expected) do
        current[key] = GetUIPanelLayoutAttribute(key)
        if not IsPublicNumber(current[key]) then return end
    end
    for key, value in pairs(expected) do
        if current[key] ~= value then
            -- If another mover took an offset, keep its value and release only
            -- the offsets we still own.
            if appliedPanelOffsets then
                for ownedKey, ownedValue in pairs(appliedPanelOffsets) do
                    if current[ownedKey] == ownedValue and ownedValue ~= stockPanelOffsets[ownedKey] then
                        SetUIPanelLayoutAttribute(ownedKey, stockPanelOffsets[ownedKey])
                    end
                end
            end
            appliedPanelOffsets = nil
            return
        end
    end
    local changed = false
    for key, value in pairs(desired) do
        if expected[key] ~= value then
            SetUIPanelLayoutAttribute(key, value)
            changed = true
        end
    end
    appliedPanelOffsets = desired ~= stockPanelOffsets and desired or nil
    -- A resize or scale restore can lay out an open World Map using the old
    -- spanned origin. Setting the defaults only affects future transactions.
    -- Reflow the native slots once, after releasing all offsets we owned.
    if changed and enabled and metrics and metrics.isSpanned == false
        and type(UpdateUIPanelPositions) == "function" then
        local map = ShownWorldMap()
        if map and Offhand.Bridges and Offhand.Bridges:ShouldPreserveSingleScreenPosition(map, metrics) then return end
        pcall(UpdateUIPanelPositions)
    end
end

function Placement.InstallSingleScreen(Canvas, services)
    local temporaryBags = setmetatable({}, {__mode = "k"})
    local bagX, bagY = -32, 140
    local IsForeverProfessionsPanel = services.IsForeverProfessionsPanel
    local IsForeverEditModeFrame = services.IsForeverEditModeFrame
    local IsUnsafeForPanelMutation = services.IsUnsafeForPanelMutation
    local IsContextBoundPanel = services.IsContextBoundPanel
    -- A missing saved display leaves no workspace rectangle. Close only panels
    -- that were visible on that workspace so they do not get clamped into a pile
    -- on Mainhand. Their saved geometry and open-state snapshot are intentionally
    -- retained; reconnecting and reloading restores them. Panels opened manually
    -- after recovery remain usable with Blizzard's native single-screen anchors.
    local function IsSingleScreenRecovery(metrics)
        if Offhand.Viewport and Offhand.Viewport.IsSingleScreenRecovery then
            return Offhand.Viewport:IsSingleScreenRecovery(metrics)
        end
        return metrics and not metrics.isSpanned
            and metrics.topologyStatus == "MISMATCH" or false
    end

    function Canvas:PrepareSingleScreenRecovery(metrics)
        if Offhand.isForever and metrics and metrics.isSpanned then
            self.hadSpannedWorkspace = true
        end
        if not IsSingleScreenRecovery(metrics) or not Offhand.db
            or not Offhand.db.savedWorkspacePositions then return end
        if Offhand.isForever and Offhand.db.enabled then
            -- Read the equipped bag IDs before recovery hides their pooled frames.
            -- On login in a single window the last spanned snapshot is already saved.
            if self.hadSpannedWorkspace and not self.workspaceRestorePending
                and Offhand.db.restoreWorkspaceOnReload ~= false and Offhand.db.persistentWorkspacePanels ~= false then
                Offhand.CanvasBackpackState.CaptureSeparateBagsForReload(self)
            end
            self.hadSpannedWorkspace = nil
            self.workspaceRestorePending = true
        end
        for name in pairs(Offhand.db.savedWorkspacePositions) do
            -- NPC and other interaction panels can end the session on Hide.
            -- Their native panel manager owns visibility and placement here.
            if not IsContextBoundPanel(name) and not tostring(name):match("^ChatFrame%d+$")
                and not (Offhand.isForever and Offhand.CanvasCompatibility.IsForeverSelfManagedBag(name))
                and not Offhand.CanvasCompatibility.ShouldYieldNativeContainer(_G[name], name)
                and not IsForeverEditModeFrame(_G[name], name)
                and not IsForeverProfessionsPanel(_G[name], name) then
                local frame = _G[name]
                local addonEscape = Offhand.CanvasAddonEscape
                local vendorGameplay = addonEscape and addonEscape:IsVendorGameplayFrame(frame, name)
                if frame and not vendorGameplay and frame.IsShown and frame:IsShown() and frame.Hide
                    and not (Offhand.IsBridgeParkedPanel and Offhand.IsBridgeParkedPanel(frame)) then
                    local bags = Offhand.isForever and Offhand.BagPersistence
                    if bags and bags.IsSelfAnchoredRoot and bags.IsSelfAnchoredRoot(frame, name) then
                        -- Keep the backpack usable in the restored window. An
                        -- earlier workspace restore may have released its clamp.
                        if not frame:IsClampedToScreen() then self:PlaceForSingleScreenRecovery(frame, metrics) end
                    else
                        pcall(frame.Hide, frame)
                    end
                end
            end
        end
        if Offhand.Bridges and Offhand.Bridges.PrepareSingleScreenRecovery then
            Offhand.Bridges:PrepareSingleScreenRecovery(metrics)
        end
    end

    function Canvas:PlaceForSingleScreenRecovery(frame, metrics)
        if not frame or not Offhand.db or not Offhand.db.savedWorkspacePositions then return false end
        metrics = metrics or (Offhand.Viewport and Offhand.Viewport.GetMetrics and Offhand.Viewport:GetMetrics())
        if not metrics or metrics.isSpanned ~= false then return false end
        local name = frame.GetName and frame:GetName()
        local recovery = IsSingleScreenRecovery(metrics) and Offhand.db.savedWorkspacePositions[name]
        local library = Offhand.EditModeLibrary
        local positions = name and library and library:SinglePanelPositions(false, name)
        local saved = positions and positions[name]
        if not name or (not recovery and not saved) or IsContextBoundPanel(name)
            or IsForeverEditModeFrame(frame, name) or IsUnsafeForPanelMutation(frame, name) then return false end
        if Offhand.Bridges and Offhand.Bridges:ShouldPreserveSingleScreenPosition(frame, metrics) then return false end

        -- Blizzard Edit Mode's Modern fallback already places chat correctly and
        -- may also restore its preferred size. Do not override it with panel logic.
        if tostring(name):match("^ChatFrame%d+$") then return false end

        if Offhand.WorkspaceScale and not Offhand.WorkspaceScale:Apply(frame,false,metrics) then return false end
        if type(saved) == "table" and IsPublicNumber(saved.x) and IsPublicNumber(saved.y)
            and not InCombatLockdown() and frame.GetEffectiveScale and frame.GetWidth then
            local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
            if scale > 0 and Offhand:IsWindowReachable(saved.x, saved.y, frame:GetWidth() * scale, metrics) then
                return pcall(function()
                    if frame.SetClampedToScreen then frame:SetClampedToScreen(true) end
                    frame:ClearAllPoints()
                    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", saved.x / scale, saved.y / scale)
                end)
            end
        end
        if not recovery then return false end
        -- An old workspace anchor is not a single-screen placement. Leave
        -- the Retail sheet free to slide alongside the Warband transfer panel.
        if Offhand.isRetail and not Offhand.isForever and name == "CharacterFrame" then return false end
        -- Retail lays out the combined backpack and reagent bag together.
        -- A shared fallback point would stack every saved bag on the same slots.
        local nativeBag = name == "ContainerFrameCombinedBags" or tostring(name):match("^ContainerFrame%d+$")
        if Offhand.isRetail and nativeBag then return false end
        if frame.SetClampedToScreen then pcall(frame.SetClampedToScreen, frame, true) end
        if frame.ClearAllPoints and frame.SetPoint then
            pcall(function()
                frame:ClearAllPoints()
                if name == "CharacterFrame" then
                    frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 24, -80)
                elseif nativeBag
                    or (Offhand.Bridges and Offhand.Bridges:MatchName("bagNamespace.recoveryAnchor", tostring(name))) then
                    frame:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", bagX, bagY)
                    local bags = Offhand.isForever and Offhand.BagPersistence
                    if bags and bags.IsSelfAnchoredRoot and bags.IsSelfAnchoredRoot(frame, name) then
                        temporaryBags[frame] = {position = Offhand.db.savedWorkspacePositions[name]}
                    end
                else
                    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
                end
            end)
        end
        return true
    end

    -- A bag can still have our single-window point on the first spanned
    -- capture, including when it was closed during the layout pass. Never
    -- interpret that temporary position as a title drag onto Mainhand.
    function Canvas:RecoverTemporaryBag(frame, position, canRestore)
        local state = temporaryBags[frame]
        if not state then return false end
        if not position or position ~= state.position then
            temporaryBags[frame] = nil
            return false
        end
        if not canRestore or InCombatLockdown() or Offhand._loggingOut
            or (Offhand.IsBlizzardInputReserved and Offhand:IsBlizzardInputReserved()) then return true end
        local p, r, q, x, y = frame:GetPoint(1)
        if frame:GetNumPoints() ~= 1 or p ~= "BOTTOMRIGHT" or r ~= UIParent or q ~= p
            or not IsPublicNumber(x) or not IsPublicNumber(y)
            or math.abs(x - bagX) > 0.01 or math.abs(y - bagY) > 0.01 then
            temporaryBags[frame] = nil
            return false
        end
        -- One attempt per display transition. The normal layout pass can
        -- still complete a deferred restore without repeated ticker writes.
        local generation = Offhand._displayGeometryGeneration or 0
        if state.attempt ~= generation then
            state.attempt = generation
            self:RestoreWorkspacePosition(frame)
        end
        return true
    end
end

function Placement.InstallMainhand(Canvas, services)
    local ShouldYieldFrameToExternalOwner = services.ShouldYieldFrameToExternalOwner
    local ShouldYieldWorldMap = services.ShouldYieldWorldMap
    local IsForeverProfessionsPanel = services.IsForeverProfessionsPanel
    local IsForeverEditModeFrame = services.IsForeverEditModeFrame
    local IsWorldMapMaximized = services.IsWorldMapMaximized
    local WithWorkspace = services.WithWorkspace
    local IsForeverSocialPositionRoot = services.IsForeverSocialPositionRoot
    local IsUnsafeForPanelMutation = services.IsUnsafeForPanelMutation
    local RegisterSpecialFrame = services.RegisterSpecialFrame
    local SaveOpenWorkspacePanels = services.SaveOpenWorkspacePanels
    local SaveForeverPanelOwnership = services.SaveForeverPanelOwnership
    local IsBackpackRoot = services.IsBackpackRoot
    local ClearOtherBackpackRootState = services.ClearOtherBackpackRootState
    local IsFrameOnWorkspace = services.IsFrameOnWorkspace
    local nativeSlots = { "left", "center", "right" }
    local defaultPanelNames = {
        CharacterFrame = true,
        CollectionsJournal = true,
        CollectionsJournalFrame = true,
        PlayerSpellsFrame = true,
    }
    local settledCharacterAnchors = setmetatable({}, { __mode = "k" })
    local function HasUserPlacedPanelAnchor(frame, name)
        if not frame.IsUserPlaced or not frame:IsUserPlaced() then return false end
        if name == "CharacterFrame" and frame.GetPoint then
            -- Forever's slot manager can replace Character's anchor while its
            -- user-placed flag is still set. Recognize native slot points and
            -- our exact result if the newly opened peer is still settling.
            local point, relative, relativePoint, x, y = frame:GetPoint(1)
            if relative == UIParent then
                if point == relativePoint and (point == "TOPLEFT" or point == "TOP") then return false end
                local settled = settledCharacterAnchors[frame]
                if settled and point == "TOPLEFT" and relativePoint == "BOTTOMLEFT"
                    and x == settled.x and y == settled.y then return false end
            end
        end
        return true
    end
    -- An addon root that is anonymous but reachable through a named widget,
    -- and that widget's name.
    local function GetPreservedAnonymousRoot()
        local compatibility = Offhand.HUDCompatibility
        if compatibility and compatibility.GetPreservedAnonymousRoot then
            return compatibility.GetPreservedAnonymousRoot()
        end
    end

    -- Support snapshots read only these known roots, then the addon frames
    -- bridges name for diagnostics. Protected anchors may become secret in
    -- combat, even when the frame is still shown.
    function Canvas:GetPanelPlacementDiagnostics(includeMapEscape)
        local reports = {}
        local readScale, parentScale = pcall(UIParent.GetEffectiveScale, UIParent)
        if not readScale then parentScale = nil end
        local db = Offhand.db or {}
        local function Report(name, includeVisibility, reportMissing)
            local frame = _G[name]
            if not IsPublic(frame) then
                reports[#reports + 1] = name .. " | unavailable"
            elseif frame then
                local ok, detail = pcall(DescribePanelPlacement, frame, parentScale, includeVisibility)
                if not ok then detail = "unavailable" end
                if detail then
                    local saved = db.savedWorkspacePositions and db.savedWorkspacePositions[name] and "workspace"
                        or db.savedMainPositions and db.savedMainPositions[name] and "mainhand" or "none"
                    reports[#reports + 1] = name .. " | " .. detail .. " | saved=" .. saved
                        .. DescribeOwnerAnchors(name)
                end
            elseif reportMissing then
                reports[#reports + 1] = name .. " | not loaded"
            end
        end
        for _, name in ipairs(diagnosticPanelNames) do Report(name) end
        if IsPublic(_G.InspectFrame) and _G.InspectFrame then
            Report("InspectFrame")
            local ok, detail = pcall(DescribeInspectInteraction)
            if ok and detail then reports[#reports + 1] = detail end
        end
        reports[#reports + 1] = DescribeWorldMapView()
        if includeMapEscape and Offhand.isForever then
            if self.DescribeForeverMapFollow then
                reports[#reports + 1] = "World Map follow | " .. self:DescribeForeverMapFollow()
            end
            local ok, detail = pcall(DescribeWorldMapEscape, IsFrameOnWorkspace)
            reports[#reports + 1] = "World Map Escape | " .. (ok and detail or "unavailable")
        end
        -- Shift+M uses a separate native panel dragged by its tab. Sampling
        -- both distinguishes a moved handle from a relaid-out map.
        Report("BattlefieldMapFrame", true, true)
        Report("BattlefieldMapTab", true, true)
        for _, name in ipairs(Offhand.Bridges and Offhand.Bridges:GetRuleNames("diagnosticFrame") or {}) do Report(name) end
        -- Keep hidden controls in the report to distinguish a hidden root,
        -- hidden children and a visible bar faded by a HUD provider.
        for _, name in ipairs({"BagsBar", "MainMenuBarBackpackButton", "BagSlotCluster", "GamepadBagBar"}) do
            Report(name, true)
        end
        return reports
    end

    -- Blizzard UIPanels anchor against the full UIParent. In an Offhand topology
    -- that native origin may be the workspace, so an unsaved Spellbook,
    -- Professions or Collections panel can open on the wrong monitor. Mainhand
    -- placements use physical UIParent coordinates and are clamped on every
    -- restore so display changes cannot strand a panel off screen.
    function Canvas:PlacePanelOnMainhand(frame, metrics, position, preserveContained, recoveryAction, anchorOnly, previewOnly, occupied)
        local nonMovableSystemPanels = services.GetNonMovablePanels()
        if not frame or (InCombatLockdown and InCombatLockdown()) or not Offhand.db
            or not Offhand.db.enabled then return false end
        local registry = Offhand.CanvasPanelRegistry
        if registry and registry.GetPositionRoot(frame) ~= frame then return false end
        -- Recovery can override the usual protected-panel guard. A parked
        -- native frame must keep its anchor even during explicit recovery.
        if Offhand.IsBridgeParkedPanel and Offhand.IsBridgeParkedPanel(frame) then return false end
        if IsWorldMapMaximized(frame) then return false end
        local foreverMap = Offhand.isForever and frame == _G.WorldMapFrame
        if foreverMap and ((self.CanManagePanelsFromAddon and not self.CanManagePanelsFromAddon())
            or (Offhand.CanvasFrameState and Offhand.CanvasFrameState.IsDragging(frame))) then return false end
        local name = frame.GetName and frame:GetName()
        local recoverAnonymousRoot = recoveryAction and not name and frame == GetPreservedAnonymousRoot()
        local addonEscape = Offhand.CanvasAddonEscape
        local vendorGameplay = addonEscape and addonEscape:IsVendorGameplayFrame(frame, name)
        if vendorGameplay then
            if not recoveryAction or (frame.IsForbidden and frame:IsForbidden())
                or (frame.IsProtected and frame:IsProtected())
                or (self.CanManagePanelsFromAddon and not self.CanManagePanelsFromAddon()) then
                return false
            end
            anchorOnly = true
        end
        if Offhand.isForever and Offhand.CanvasCompatibility.IsForeverSelfManagedBag(name) then return false end
        if ShouldYieldFrameToExternalOwner(frame, name) then return false end
        if ShouldYieldWorldMap(name or frame) then return false end
        if recoveryAction and not previewOnly and name and not vendorGameplay and services.RemodalizePanel
            and not (frame.IsForbidden and frame:IsForbidden())
            and not IsForeverEditModeFrame(frame, name) then
            -- A workspace menu may have been detached from UIPanelWindows.
            -- Restore the registration we saved before testing protected-panel
            -- eligibility or the native toggle's next anchor transaction.
            services.RemodalizePanel(frame)
        end
        local recoverySafePanel = recoveryAction and name and (
            vendorGameplay or IsBackpackRoot(name) or (UIPanelWindows and UIPanelWindows[name])
                or (previewOnly and self.HasDetachedPanelRegistration and self:HasDetachedPanelRegistration(name))
                or IsForeverSocialPositionRoot(frame, name)
        )
        local isFullScreen = services.IsFullScreenUIPanel and services.IsFullScreenUIPanel(frame, name)
        if not (name or recoverAnonymousRoot) or isFullScreen
            or (nonMovableSystemPanels and nonMovableSystemPanels[name])
            or IsForeverEditModeFrame(frame, name)
            or (IsUnsafeForPanelMutation(frame, name) and not recoverySafePanel) then return false end

        metrics = metrics or (Offhand.Viewport and Offhand.Viewport.GetMetrics
            and WithWorkspace(Offhand.Viewport:GetMetrics()))
        if not metrics or not metrics.isSpanned then return false end
        if previewOnly then return true end
        if not anchorOnly and Offhand.WorkspaceScale
            and not Offhand.WorkspaceScale:Apply(frame, false, metrics) then return false end

        local parentScale = (UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
        local frameScale = (frame.GetEffectiveScale and frame:GetEffectiveScale()) or parentScale
        if parentScale <= 0 or frameScale <= 0 then return false end
        local scaleFactor = frameScale / parentScale
        local width = ((frame.GetWidth and frame:GetWidth()) or 0) * scaleFactor
        local height = ((frame.GetHeight and frame:GetHeight()) or 0) * scaleFactor
        if width <= 0 then width = 192 * scaleFactor end
        if height <= 0 then height = 192 * scaleFactor end

        local inset = mainhandInset
        local minX, maxX, minY, maxY = MainhandBounds(metrics, width, height)

        if preserveContained and not position then
            local left = frame.GetLeft and frame:GetLeft()
            local top = frame.GetTop and frame:GetTop()
            if left and top then
                left, top = left * scaleFactor, top * scaleFactor
                if left >= minX and left + width <= metrics.gameRight - inset
                    and top <= maxY and top - height >= metrics.gameBottom + inset then
                    return false
                end
            end
        end

        local targetX = position and tonumber(position.x)
        local targetY = position and tonumber(position.y)
        if not targetX then
            targetX = metrics.gameLeft + (metrics.gameRight - metrics.gameLeft - width) / 2
        end
        if not targetY then
            targetY = metrics.gameBottom + (metrics.gameTop - metrics.gameBottom + height) / 2
        end
        local clampedX = math.max(minX, math.min(targetX, maxX))
        local clampedY = math.max(minY, math.min(targetY, maxY))
        if occupied and #occupied > 0 then
            clampedX, clampedY = RecoveryAnchor(occupied, clampedX, clampedY, width, height, minX, maxX, minY, maxY)
        end
        local pointFactor = parentScale / frameScale

        local frameState = Offhand.CanvasFrameState
        if frameState and frameState.SetRestoring then frameState.SetRestoring(frame, true) end
        local ok = pcall(function()
            if not anchorOnly and name and frame.SetClampedToScreen then frame:SetClampedToScreen(false) end
            frame:ClearAllPoints()
            frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT",
                clampedX * pointFactor, clampedY * pointFactor)
        end)
        if frameState and frameState.SetRestoring then frameState.SetRestoring(frame, false) end
        if ok and anchorOnly and name == "CharacterFrame" and frame.GetPoint then
            local _, _, _, x, y = frame:GetPoint(1)
            settledCharacterAnchors[frame] = { x = x, y = y }
        end
        -- A detached Forever chat keeps Blizzard's tab and visibility lifecycle.
        -- Registering it here lets Escape hide the message frame and consume the menu key.
        local foreverChat = Offhand.isForever and name and name:match("^ChatFrame%d+$")
        if ok and not anchorOnly and name and not foreverChat and not IsForeverProfessionsPanel(frame, name) then
            RegisterSpecialFrame(name)
        end
        return ok
    end

    -- A native slot update can overwrite every participating anchor. Repair
    -- default placement for the affected roots from the completed transaction.
    function Canvas:RepairDefaultForeverSlots()
        local db, compatibility = Offhand.db, Offhand.CanvasCompatibility
        if not Offhand.isForever or not db or not db.enabled or not GetUIPanel
            or not self.CanManagePanelsFromAddon or not self.CanManagePanelsFromAddon()
            or InCombatLockdown() or compatibility.HasPanelSlotRepairOwner()
            or (Offhand.IsBlizzardInputReserved and Offhand:IsBlizzardInputReserved()) then return end
        local metrics = Offhand.Viewport and WithWorkspace(Offhand.Viewport:GetMetrics())
        if not metrics or not metrics.isSpanned then return end
        local parentScale = UIParent:GetEffectiveScale()
        if parentScale <= 0 then return end

        local panels, totalWidth, previousRight, fitInPlace = {}, 0, nil, true
        for _, slot in ipairs(nativeSlots) do
            local frame = GetUIPanel(slot)
            local name = frame and frame.GetName and not (frame.IsForbidden and frame:IsForbidden())
                and frame:GetName()
            if name and frame == _G[name]
                and (defaultPanelNames[name] or compatibility.IsPersistentForeverProfessionsPanelName(name))
                and not IsUnsafeForPanelMutation(frame, name)
                and not Offhand.CanvasFrameState.IsDragging(frame) and frame:IsShown()
                and not HasUserPlacedPanelAnchor(frame, name)
                and not (db.savedMainPositions and db.savedMainPositions[name])
                and not (db.savedWorkspacePositions and db.savedWorkspacePositions[name])
                and not (Offhand.WorkspaceRouting and Offhand.WorkspaceRouting:HasRule(name, metrics)) then
                local factor = frame:GetEffectiveScale() / parentScale
                local left, top = frame:GetLeft(), frame:GetTop()
                local width, height = frame:GetWidth() * factor, frame:GetHeight() * factor
                if left and top and width > 0 and height > 0 then
                    left, top = left * factor, top * factor
                    local right = left + width
                    local contained = left >= metrics.gameLeft + mainhandInset
                        and right <= metrics.gameRight - mainhandInset
                        and top <= metrics.gameTop - mainhandInset
                        and top - height >= metrics.gameBottom + mainhandInset
                    panels[#panels + 1] = { frame = frame, width = width, contained = contained }
                    totalWidth = totalWidth + width
                    fitInPlace = fitInPlace and contained and (not previousRight or previousRight <= left)
                    previousRight = right
                end
            end
        end

        if fitInPlace then return end
        local gameWidth = metrics.gameRight - metrics.gameLeft
        local rowWidth = totalWidth + (#panels - 1) * mainhandInset
        if #panels > 1 and rowWidth + 2 * mainhandInset <= gameWidth then
            local left = metrics.gameLeft + (gameWidth - rowWidth) / 2
            for _, panel in ipairs(panels) do
                self:PlacePanelOnMainhand(panel.frame, metrics, { x = left }, false, false, true)
                left = left + panel.width + mainhandInset
            end
        else
            for _, panel in ipairs(panels) do
                if not panel.contained then
                    self:PlacePanelOnMainhand(panel.frame, metrics, nil, true, false, true)
                end
            end
        end
    end

    -- Recovery is an explicit out-of-combat hardware action. Unlike a generic
    -- re-anchor, it must also retire Offhand's workspace ownership or the next
    -- OnShow/restore pass will put the panel back on the secondary display.
    function Canvas:GatherSafeUIToMainhand(missingOnly, onlyFrame, previewNames, selectedNames, recovered)
        local playerInCombat = InCombatLockdown and InCombatLockdown() or false
        if not playerInCombat and UnitAffectingCombat then
            local ok, active = pcall(UnitAffectingCombat, "player")
            playerInCombat = ok and active == true or false
        end
        if playerInCombat then return false, "combat", 0, 0 end
        if not Offhand.db or not Offhand.db.enabled then return false, "disabled", 0, 0 end
        local metrics = Offhand.Viewport and Offhand.Viewport.GetMetrics
            and WithWorkspace(Offhand.Viewport:GetMetrics())
        if not metrics or not metrics.isSpanned then return false, "span", 0, 0 end
        if not previewNames then
            Offhand.db.savedWorkspacePositions = Offhand.db.savedWorkspacePositions or {}
            Offhand.db.openWorkspacePanels = Offhand.db.openWorkspacePanels or {}
            Offhand.db.savedMainPositions = Offhand.db.savedMainPositions or {}
        end

        local occupied
        if missingOnly and not previewNames then
            occupied = {}
            for name in pairs(Offhand.db.savedMainPositions) do
                pcall(ReservePanel, occupied, _G[name])
            end
        end
        local candidates = {}
        local function Add(frame)
            if frame then
                local registry = Offhand.CanvasPanelRegistry
                frame = registry and registry.GetPositionRoot and registry.GetPositionRoot(frame) or frame
                candidates[frame] = true
            end
        end
        local anonymousRoot, anonymousRootName
        if missingOnly then anonymousRoot, anonymousRootName = GetPreservedAnonymousRoot() end
        if onlyFrame then
            Add(onlyFrame)
        else
            for name in pairs(Offhand.db.savedWorkspacePositions or {}) do Add(_G[name]) end
            for name in pairs(UIPanelWindows or {}) do Add(_G[name]) end
            if UIParent.GetChildren then
                for _, child in ipairs({UIParent:GetChildren()}) do
                    pcall(function()
                        if child.IsForbidden and child:IsForbidden() then return end
                        if not child.IsMovable or not child:IsMovable() then return end
                        Add(child)
                        -- Include visible movable windows even when the player has
                        -- never saved a Mainhand position for them. Reserve space
                        -- before placing any selected window, without claiming it.
                        if not occupied or not Offhand.Recovery then return end
                        local name = child:GetName()
                        if IsPublic(name) and name and not Offhand.db.savedMainPositions[name]
                            and Offhand.Recovery.Inspect(child, metrics) == "visible" then
                            ReservePanel(occupied, child, metrics)
                        end
                    end)
                end
            end
            if Offhand.BagPersistence and type(Offhand.BagPersistence.frames) == "table" then
                for _, frame in pairs(Offhand.BagPersistence.frames) do Add(frame) end
            end
            Add(_G.WorldMapFrame)
            Add(_G.CharacterFrame)
            Add(_G.ContainerFrameCombinedBags)
            Add(_G.ContainerFrame1)
            Add(anonymousRoot)
        end

        local moved, skipped = 0, 0
        local report = {}
        if not previewNames then self.lastGatherReport = report end
        for frame in pairs(candidates) do
            -- A registered Blizzard panel can become forbidden after it enters a
            -- restricted state. Never call even basic frame methods until the
            -- complete inspection is behind a guarded boundary.
            local inspected, name, shown, tracked, onWorkspace = pcall(function()
                if frame.IsForbidden and frame:IsForbidden() then return nil, false, false, false end
                local frameName = frame.GetName and frame:GetName()
                local frameShown = frame.IsShown and frame:IsShown() or false
                local frameTracked = frameName and (Offhand.db.savedWorkspacePositions or {})[frameName]
                local frameOnWorkspace = frameShown and IsFrameOnWorkspace(frame) or false
                return frameName, frameShown, frameTracked, frameOnWorkspace
            end)
            local isAnonymousRoot = frame == anonymousRoot
            local recover = shown and (tracked or onWorkspace)
            local reopen = false
            if missingOnly and inspected and (name or isAnonymousRoot) and Offhand.Recovery then
                local state = Offhand.Recovery.Inspect(frame, metrics)
                local registry = Offhand.CanvasPanelRegistry
                reopen = not onlyFrame and state == "hidden" and tracked and (Offhand.db.openWorkspacePanels or {})[name] == true
                    and registry and registry.IsBasePersistentCandidate(name)
                    and not IsBackpackRoot(name) and UIPanelWindows and UIPanelWindows[name]
                    and type(ShowUIPanel) == "function"
                if reopen and GetUIPanel then
                    -- Opening a native slot beside another panel can reflow or
                    -- close that visible panel. Yield rather than disturb it.
                    for _, slot in ipairs({"left", "center", "right", "doublewide"}) do
                        local read, occupant = pcall(GetUIPanel, slot)
                        if not read or (occupant and occupant ~= frame) then reopen = false; break end
                    end
                end
                recover = state == "missing" or reopen
            end
            local reportName = name or (isAnonymousRoot and anonymousRootName)
            if selectedNames and not selectedNames[reportName] then recover = false end
            if inspected and recover and reportName
                and frame ~= UIParent and frame ~= WorldFrame and frame ~= Offhand.canvas
                and not IsForeverEditModeFrame(frame, name)
                and not ShouldYieldFrameToExternalOwner(frame, name)
                and not ShouldYieldWorldMap(name or frame) then
                local foreverMap = Offhand.isForever and frame == _G.WorldMapFrame
                if not previewNames and frame == _G.WorldMapFrame and frame.SetScale and not foreverMap then
                    pcall(frame.SetScale, frame, 1)
                end
                local called, placed = pcall(self.PlacePanelOnMainhand,
                    self, frame, metrics, nil, false, true, false, previewNames ~= nil, occupied)
                placed = called and placed
                if previewNames and placed then previewNames[#previewNames+1] = reportName end
                if placed and not previewNames and missingOnly and foreverMap and Offhand.Recovery then
                    placed = Offhand.Recovery.Inspect(frame, metrics) == "visible"
                end
                if placed then
                    if recovered and not previewNames then recovered[#recovered+1] = frame end
                    report[#report + 1] = reportName .. "=moved"
                    moved = moved + 1
                end
                -- Vendor gameplay windows (guides, arrows) save their own anchors
                -- on logout/reload and keep their own drag handlers.
                local addonEscape = Offhand.CanvasAddonEscape
                if placed and name and not previewNames and not (addonEscape and addonEscape:IsVendorGameplayFrame(frame, name)) then
                    Offhand.db.savedWorkspacePositions[name] = nil
                    Offhand.db.openWorkspacePanels[name] = nil
                    local bagRecordKey = Offhand.Bridges and Offhand.Bridges:GetSettingKey("customBagWorkspacePanels")
                    if bagRecordKey and Offhand.db[bagRecordKey] then
                        Offhand.db[bagRecordKey][name] = nil
                    end

                    if IsBackpackRoot(name) then
                        ClearOtherBackpackRootState(nil)
                        Offhand.db.nativeBackpackWorkspacePosition = nil
                        Offhand.db.nativeBackpackWorkspaceOpen = nil
                    elseif Offhand.ForeverPersistence and Offhand.ForeverPersistence.ClearPosition then
                        Offhand.ForeverPersistence:ClearPosition(name)
                    end

                    local frameScale = (frame.GetEffectiveScale and frame:GetEffectiveScale()) or 1
                    local parentScale = (UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
                    local left = frame.GetLeft and frame:GetLeft()
                    local top = frame.GetTop and frame:GetTop()
                    if left and top and parentScale > 0 then
                        local factor = frameScale / parentScale
                        Offhand.db.savedMainPositions[name] = { x = left * factor, y = top * factor }
                    end
                    if reopen and ShowUIPanel then
                        local opened = pcall(ShowUIPanel, frame)
                        if not opened or not (frame.IsShown and frame:IsShown()) then skipped = skipped + 1 end
                    end
                elseif not placed then
                    skipped = skipped + 1
                    local reason = "placement-unavailable"
                    pcall(function()
                        if frame.IsProtected and frame:IsProtected() and not (UIPanelWindows and UIPanelWindows[name]) then
                            reason = "protected-unregistered"
                        elseif IsWorldMapMaximized(frame) then reason = "native-maximized-map" end
                    end)
                    report[#report + 1] = reportName .. "=" .. reason
                end
                if placed and occupied then pcall(ReservePanel, occupied, frame) end
            elseif not inspected then
                skipped = skipped + 1
                report[#report + 1] = "uninspectable=skipped"
            elseif recover then
                skipped = skipped + 1
                local reason = IsForeverEditModeFrame(frame, name) and "native-HUD-or-EditMode" or "external-or-geometry-owner"
                report[#report + 1] = tostring(reportName or name) .. "=" .. reason
            end
        end

        if previewNames then return true, nil, moved, skipped end
        if not onlyFrame or moved > 0 then SaveOpenWorkspacePanels() end
        if Offhand.BagPersistence and not missingOnly then
            if Offhand.BagPersistence.ForgetOpenSnapshot then
                Offhand.BagPersistence:ForgetOpenSnapshot()
            end
            if Offhand.BagPersistence.Capture then Offhand.BagPersistence:Capture() end
        end
        if moved > 0 then SaveForeverPanelOwnership() end
        return true, nil, moved, skipped
    end
end

function Placement.InstallVoid(Canvas, services)
    local IsForeverEditModeFrame = services.IsForeverEditModeFrame
    local WithWorkspace = services.WithWorkspace
    local IsUnsafeForPanelMutation = services.IsUnsafeForPanelMutation
    local nonMovableSystemPanels = services.NonMovablePanels
    local IsFullScreenUIPanel = services.IsFullScreenUIPanel
    -- A normal Blizzard panel can be reachable by its left edge while its close
    -- button and most of its title bar sit in the mixed-height monitor void. Keep
    -- the complete window inside whichever visible monitor currently contains the
    -- greatest portion of it. Saved user placements are restored separately and
    -- therefore always take precedence over this default-position rescue.
    function Canvas:RescuePanelFromVoid(frame, metrics)
        if not frame or (InCombatLockdown and InCombatLockdown()) or not Offhand.db
            or not Offhand.db.enabled then return false end
        local registry = Offhand.CanvasPanelRegistry
        if registry and registry.GetPositionRoot(frame) ~= frame then return false end
        local name = frame.GetName and frame:GetName()
        if not name or nonMovableSystemPanels[name] or IsForeverEditModeFrame(frame, name)
            or (IsFullScreenUIPanel and IsFullScreenUIPanel(frame, name))
            or IsUnsafeForPanelMutation(frame, name) then return false end
        if not UIPanelWindows or not UIPanelWindows[name] then return false end
        if frame.IsShown and not frame:IsShown() then return false end

        metrics = metrics or (Offhand.Viewport and Offhand.Viewport.GetMetrics
            and WithWorkspace(Offhand.Viewport:GetMetrics()))
        if not metrics or not metrics.isSpanned or metrics.workspaceLeft == nil then return false end

        local parentScale = (UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
        local frameScale = (frame.GetEffectiveScale and frame:GetEffectiveScale()) or parentScale
        if parentScale <= 0 or frameScale <= 0 then return false end
        local scaleFactor = frameScale / parentScale
        local left = frame.GetLeft and frame:GetLeft()
        local top = frame.GetTop and frame:GetTop()
        local width = frame.GetWidth and frame:GetWidth()
        local height = frame.GetHeight and frame:GetHeight()
        if not left or not top or not width or not height or width <= 0 or height <= 0 then return false end

        left, top = left * scaleFactor, top * scaleFactor
        width, height = width * scaleFactor, height * scaleFactor
        local right, bottom = left + width, top - height
        local inset = 12
        local areas = {
            {
                left = metrics.workspaceLeft, right = metrics.workspaceRight,
                bottom = metrics.workspaceBottom, top = metrics.workspaceTop,
            },
            {
                left = metrics.gameLeft, right = metrics.gameRight,
                bottom = metrics.gameBottom, top = metrics.gameTop,
            },
        }
        if metrics.workspaceRegions then
            areas={areas[2]}
            for _,r in ipairs(metrics.workspaceRegions) do
                areas[#areas+1]={left=r.x,right=r.x+r.width,bottom=r.y,top=r.y+r.height}
            end
        end

        local function IsContained(area)
            return left >= area.left + inset and right <= area.right - inset
                and bottom >= area.bottom + inset and top <= area.top - inset
        end
        for _,area in ipairs(areas) do if IsContained(area) then return false end end
        if Offhand.HUDCompatibility.HasDependentPopupAnchors(frame) then return false end

        local function Overlap(area)
            local overlapWidth = math.max(0, math.min(right, area.right) - math.max(left, area.left))
            local overlapHeight = math.max(0, math.min(top, area.top) - math.max(bottom, area.bottom))
            return overlapWidth * overlapHeight
        end
        local target=areas[1]
        for i=2,#areas do if Overlap(areas[i])>Overlap(target) then target=areas[i] end end
        local availableWidth = math.max(0, target.right - target.left - inset * 2)
        local availableHeight = math.max(0, target.top - target.bottom - inset * 2)
        local targetLeft = width <= availableWidth
            and math.max(target.left + inset, math.min(left, target.right - width - inset))
            or target.left + inset
        local targetTop = height <= availableHeight
            and math.max(target.bottom + height + inset, math.min(top, target.top - inset))
            or target.top - inset
        local pointFactor = parentScale / frameScale
        local ok = pcall(function()
            if frame.SetClampedToScreen then frame:SetClampedToScreen(false) end
            frame:ClearAllPoints()
            frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT",
                targetLeft * pointFactor, targetTop * pointFactor)
        end)
        return ok
    end
end



function Placement.Install(Canvas, services)
    local WithWorkspace = services.WithWorkspace
    local IsForeverSocialPositionRoot = services.IsForeverSocialPositionRoot
    local IsUnsafeForPanelMutation = services.IsUnsafeForPanelMutation
    local NotePanelControllerActivity = services.NotePanelControllerActivity
    local RestoreWorkspacePosition = services.RestoreWorkspacePosition
    local IsPanelDragging = Offhand.CanvasFrameState.IsDragging
    local GetPanelPhysicalPlacement, PlacementMatchesPosition
    local socialMainhandSessionPositions = setmetatable({}, { __mode = "k" })
    local socialAnchorRepairState = setmetatable({}, { __mode = "k" })

    GetPanelPhysicalPlacement = function(frame)
        if not frame then return nil end
        local ok, placement = pcall(function()
            local metrics = Offhand.Viewport and WithWorkspace(Offhand.Viewport:GetMetrics())
            if Offhand.WorkspaceRegions then metrics=Offhand.WorkspaceRegions:ForFrame(metrics,frame) end
            if not metrics or not metrics.isSpanned then return nil end
            local frameScale = (frame.GetEffectiveScale and frame:GetEffectiveScale()) or 1
            local parentScale = (UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
            if frameScale <= 0 or parentScale <= 0 then return nil end
            local factor = frameScale / parentScale
            local width = ((frame.GetWidth and frame:GetWidth()) or 0) * factor
            local height = ((frame.GetHeight and frame:GetHeight()) or 0) * factor
            local left = frame.GetLeft and frame:GetLeft()
            local top = frame.GetTop and frame:GetTop()
            local centerX, centerY
            if frame.GetCenter then centerX, centerY = frame:GetCenter() end
            if left then left = left * factor end
            if top then top = top * factor end
            if centerX then centerX = centerX * factor end
            if centerY then centerY = centerY * factor end
            if not centerX and left and width > 0 then centerX = left + width / 2 end
            if not centerY and top and height > 0 then centerY = top - height / 2 end
            if not left and centerX and width > 0 then left = centerX - width / 2 end
            if not top and centerY and height > 0 then top = centerY + height / 2 end
            if not centerX or not centerY then return nil end
            return {
                x = left,
                y = top,
                width = width,
                height = height,
                factor = factor,
                metrics = metrics,
                regionId = metrics.workspaceRegionID,
                onWorkspace = centerX >= metrics.workspaceLeft
                    and centerX <= metrics.workspaceRight
                    and centerY >= metrics.workspaceBottom
                    and centerY <= metrics.workspaceTop,
                onMainhand = metrics.gameLeft and centerX >= metrics.gameLeft
                    and centerX <= metrics.gameRight
                    and centerY >= metrics.gameBottom
                    and centerY <= metrics.gameTop,
            }
        end)
        return ok and placement or nil
    end

    PlacementMatchesPosition = function(placement, position)
        return placement and position and position.x and position.y
            and math.abs(placement.x - position.x) < 0.5
            and math.abs(placement.y - position.y) < 0.5
    end

    local combatSlots = { "left", "center", "right", "doublewide" }
    local socialWaitingForSpace = setmetatable({}, { __mode = "k" })
    local combatAnchorRepairing = setmetatable({}, { __mode = "k" })

    local function ReadShownSlot(slot)
        local frame = GetUIPanel(slot)
        if not IsPublic(frame) then return nil, true end
        if not frame then return nil end
        local ok, shown = pcall(function() return frame:IsShown() end)
        if not ok or not IsPublic(shown) then return nil, true end
        return shown and frame or nil
    end

    local function SavedAnchorOverlapsPeer(frame, x, y, width, height)
        if not GetUIPanel then return false end
        for _, slot in ipairs(combatSlots) do
            local peer, unreadable = ReadShownSlot(slot)
            if unreadable then return true end
            if peer and peer ~= frame then
                local other = GetPanelPhysicalPlacement(peer)
                if not other or not IsPublicNumber(other.x) or not IsPublicNumber(other.y)
                    or not IsPublicNumber(other.width) or not IsPublicNumber(other.height) then return true end
                if x < other.x + other.width and x + width > other.x
                    and y > other.y - other.height and y - height < other.y then return true end
            end
        end
        return false
    end

    local function ResolveCombatWorkspaceAnchor(metrics, frame, position, width, height)
        if type(position) ~= "table" or position.autoRoute
            or not IsPublicNumber(position.x) or not IsPublicNumber(position.y) then return end
        if Offhand.WorkspaceRegions then metrics = Offhand.WorkspaceRegions:ForFrame(metrics, frame, position) end
        local persistence = Offhand.CanvasPersistence
        if not persistence.FitsWorkspace(metrics, width, height) then return end
        return persistence.ResolveWorkspacePosition(metrics, position, width, height, false, UIParent:GetHeight())
    end

    local combatPanelClamps = {}

    local function InsetsMatch(current, expected)
        for i = 1, 4 do
            if not IsPublicNumber(current[i]) or math.abs(current[i] - expected[i]) > 0.01 then return false end
        end
        return true
    end

    local function PrepareCombatPanelClamp(frame, metrics, position)
        if not frame or combatPanelClamps[frame] then return end
        local ok, record = pcall(function()
            if frame:IsForbidden() ~= false or frame:IsProtected() ~= true
                or frame:CanChangeProtectedState() ~= true or frame:GetParent() ~= UIParent
                or IsPanelDragging(frame) then return end
            local uiScale, frameScale = UIParent:GetEffectiveScale(), frame:GetEffectiveScale()
            local frameWidth, frameHeight = frame:GetWidth(), frame:GetHeight()
            if not IsPublicNumber(uiScale) or uiScale <= 0 or not IsPublicNumber(frameScale) or frameScale <= 0
                or not IsPublicNumber(frameWidth) or frameWidth <= 0
                or not IsPublicNumber(frameHeight) or frameHeight <= 0 then return end
            frameWidth, frameHeight = Offhand.CanvasPersistence.CharacterOpenSize(frame, frameWidth, frameHeight)
            local factor = frameScale / uiScale
            local width, height = frameWidth * factor, frameHeight * factor
            local left, right, bottom, top = metrics.gameLeft, metrics.gameRight, metrics.gameBottom, metrics.gameTop
            if position then
                left, top = ResolveCombatWorkspaceAnchor(metrics, frame, position, width, height)
                if not IsPublicNumber(left) or not IsPublicNumber(top) then return end
                right, bottom = left + width, top - height
            elseif width > right - left or height > top - bottom then
                return
            end

            local original = {frame:GetClampRectInsets()}
            local wasClamped = frame:IsClampedToScreen()
            if not IsPublic(wasClamped) or type(wasClamped) ~= "boolean" or not InsetsMatch(original, original) then return end
            local desired = {-left / factor, (UIParent:GetWidth() - right) / factor,
                (UIParent:GetHeight() - top) / factor, -bottom / factor}
            return {original=original, wasClamped=wasClamped, desired=desired, workspace=position ~= nil}
        end)
        if not ok or not record then return end
        -- The client still assigns every native slot. Bounds constrain the
        -- resulting rectangle even when it cannot accept addon anchor writes.
        local applied = pcall(function()
            frame:SetClampRectInsets(unpack(record.desired))
            frame:SetClampedToScreen(true)
        end)
        if applied then
            combatPanelClamps[frame] = record
        else
            pcall(frame.SetClampRectInsets, frame, unpack(record.original))
        end
    end

    function Canvas:PrepareCombatPanelClamps()
        local db = Offhand.db
        if not Offhand.isForever or not db or not db.enabled or InCombatLockdown() or not UIPanelWindows
            or not self.CanManagePanelsFromAddon() or Offhand.CanvasCompatibility.HasPanelManagementOwner()
            or (Offhand.IsBlizzardInputReserved and Offhand:IsBlizzardInputReserved()) then return end
        local metrics = WithWorkspace(Offhand.Viewport:GetMetrics())
        if not metrics or not metrics.isSpanned then return end

        local workspacePositions = db.savedWorkspacePositions or {}
        for name, position in pairs(workspacePositions) do
            local registration = UIPanelWindows[name]
            local frame = registration and _G[name]
            if frame and (registration.area == "left" or registration.area == "doublewide"
                or name == "PlayerSpellsFrame")
                and self:GetPanelController(name) == "generic"
                and not Offhand.CanvasPanelRegistry.IsContextBoundPanel(name)
                and not IsUnsafeForPanelMutation(frame, name) then
                PrepareCombatPanelClamp(frame, metrics, position)
            end
        end
        -- An expanded Spellbook or Talents takes the true center slot. Native
        -- horizontal placement for that slot uses the entire spanned window.
        if not workspacePositions.PlayerSpellsFrame then
            PrepareCombatPanelClamp(_G.PlayerSpellsFrame, metrics)
        end
    end

    function Canvas:ReleaseCombatPanelClamps()
        if InCombatLockdown() then return end
        local repairDefaults
        for frame, record in pairs(combatPanelClamps) do
            combatPanelClamps[frame] = nil
            local released, shown, name = pcall(function()
                if frame:IsForbidden() ~= false or frame:CanChangeProtectedState() ~= true
                    or not InsetsMatch({frame:GetClampRectInsets()}, record.desired) then return false end
                frame:SetClampRectInsets(unpack(record.original))
                if frame:IsClampedToScreen() then frame:SetClampedToScreen(record.wasClamped) end
                return frame:IsShown(), frame:GetName()
            end)
            if released and shown then
                local mainPositions = Offhand.db and Offhand.db.savedMainPositions
                if record.workspace or (IsPublic(name) and mainPositions and mainPositions[name]) then
                    RestoreWorkspacePosition(frame)
                else
                    repairDefaults = true
                end
            end
        end
        if repairDefaults then self:RepairDefaultForeverSlots() end
        local db = Offhand.db
        if not Offhand.isForever or not db or not db.savedWorkspacePositions then return end
        local function RefitVisiblePair()
            if db ~= Offhand.db or not db.enabled or Offhand._loggingOut or InCombatLockdown()
                or not self.CanManagePanelsFromAddon() or Offhand.CanvasCompatibility.HasPanelManagementOwner()
                or (Offhand.IsBlizzardInputReserved and Offhand:IsBlizzardInputReserved()) then return end
            local metrics = WithWorkspace(Offhand.Viewport:GetMetrics())
            if not metrics or not metrics.isSpanned then return end
            for _, name in ipairs({"CharacterFrame", "SocialUIFrame"}) do
                local frame, pos = _G[name], db.savedWorkspacePositions and db.savedWorkspacePositions[name]
                if type(pos) == "table" and not pos.autoRoute and frame and frame:GetName() == name and not frame:IsForbidden()
                    and frame:IsShown() and not IsPanelDragging(frame) then
                    local m = Offhand.WorkspaceRegions and Offhand.WorkspaceRegions:ForFrame(metrics,frame,pos) or metrics
                    local p = GetPanelPhysicalPlacement(frame)
                    if p and (p.x < m.workspaceLeft or p.x + p.width > m.workspaceRight
                        or p.y > m.workspaceTop - 1 or p.y - p.height < m.workspaceBottom) then
                        RestoreWorkspacePosition(frame)
                    end
                end
            end
        end
        -- Finish after Blizzard's regeneration handlers have settled the slots.
        if C_Timer and C_Timer.After then C_Timer.After(0, RefitVisiblePair) else RefitVisiblePair() end
    end

    function Canvas:ShouldDeferCombatSocialAnchor(frame)
        local pending = socialWaitingForSpace[frame]
        if not pending then return false end
        local position = Offhand.db and Offhand.db.savedMainPositions and Offhand.db.savedMainPositions.SocialUIFrame
        local current = GetPanelPhysicalPlacement(frame)
        if frame == _G.SocialUIFrame and position == pending.position and current
            and IsPublicNumber(current.width) and IsPublicNumber(current.height)
            and SavedAnchorOverlapsPeer(frame, pending.x, pending.y, current.width, current.height) then return true end
        socialWaitingForSpace[frame] = nil
        return false
    end

    local function RestoreCombatSavedAnchor(frame, workspace, position)
        if (Offhand.WorkspaceZones and Offhand.WorkspaceZones:HasPanel(frame:GetName()))
            or combatAnchorRepairing[frame] or type(position) ~= "table" or position.autoRoute
            or not IsPublicNumber(position.x) or not IsPublicNumber(position.y)
            or not Canvas.CanManagePanelsFromAddon()
            or Offhand.CanvasCompatibility.HasPanelManagementOwner()
            or (Offhand.IsBlizzardInputReserved and Offhand:IsBlizzardInputReserved()) then return false end
        local ok, restored = pcall(function()
            if not frame.IsForbidden or not IsPublic(frame:IsForbidden()) or frame:IsForbidden()
                or not frame.IsProtected or not IsPublic(frame:IsProtected()) or frame:IsProtected()
                or not frame.CanChangeProtectedState or frame:CanChangeProtectedState() ~= true
                or not frame.IsAnchoringRestricted or frame:IsAnchoringRestricted() ~= false
                or not frame.IsAnchoringSecret or frame:IsAnchoringSecret() ~= false
                or frame:GetParent() ~= UIParent then return false end

            local metrics = WithWorkspace(Offhand.Viewport:GetMetrics())
            if not metrics or not metrics.isSpanned then return false end

            local placement = GetPanelPhysicalPlacement(frame)
            if not placement or not IsPublicNumber(placement.factor) or placement.factor <= 0
                or not IsPublicNumber(placement.x) or not IsPublicNumber(placement.y)
                or not IsPublicNumber(placement.width) or not IsPublicNumber(placement.height)
                or placement.width <= 0 or placement.height <= 0 then return false end
            local x, y = position.x, position.y
            local oversizedSocial = false
            if workspace and frame == _G.SocialUIFrame then
                if Offhand.WorkspaceRegions then metrics = Offhand.WorkspaceRegions:ForFrame(metrics, frame, position) end
                oversizedSocial = placement.width > metrics.workspaceRight - metrics.workspaceLeft - 24 + 0.01
                    or placement.height > metrics.workspaceTop - metrics.workspaceBottom - 24 + 0.01
            end
            if workspace and not oversizedSocial then
                x, y = ResolveCombatWorkspaceAnchor(metrics, frame, position, placement.width, placement.height)
                if x and y and frame == _G.SocialUIFrame then
                    local persistence = Offhand.CanvasPersistence
                    local width = placement.width + persistence.SideTabWidth(frame) * placement.factor
                    x, y = persistence.AvoidWorkspacePeer(frame, metrics, x, y, width, placement.height)
                end
            else
                local left, right = metrics.gameLeft + 12, metrics.gameRight - 12
                local bottom, top = metrics.gameBottom + 12, metrics.gameTop - 12
                if placement.width > right - left or placement.height > top - bottom then return false end
                if oversizedSocial then
                    -- Preserve a reachable native slot until the workspace fit can run.
                    x, y = placement.x, placement.y
                end
                x = math.max(left, math.min(x, right - placement.width))
                y = math.max(bottom + placement.height, math.min(y, top))
            end
            if not IsPublicNumber(x) or not IsPublicNumber(y) then return false end
            if frame == _G.SocialUIFrame then
                if not workspace and SavedAnchorOverlapsPeer(frame, x, y, placement.width, placement.height) then
                    socialWaitingForSpace[frame] = {position=position, x=x, y=y}
                    return true
                end
                socialWaitingForSpace[frame] = nil
            end
            if PlacementMatchesPosition(placement, {x=x, y=y}) then return true end
            combatAnchorRepairing[frame] = true
            frame:ClearAllPoints()
            frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / placement.factor, y / placement.factor)
            return true
        end)
        combatAnchorRepairing[frame] = nil
        return ok and restored or false
    end

    function Canvas:RepairCombatWorldMapAnchor(map)
        local db = Offhand.db
        if not Offhand.isForever or not db or not db.enabled or not db.keepMapToggleOpen
            or map ~= _G.WorldMapFrame or not InCombatLockdown() or IsPanelDragging(map)
            or not map:IsShown() or map:IsMaximized()
            or Offhand.CanvasCompatibility.ShouldYieldWorldMap(map)
            or (Offhand.Bridges and Offhand.Bridges:HasRole("map.blocksCombatAnchorRepair")) then return false end
        local saved = db.savedWorkspacePositions and db.savedWorkspacePositions.WorldMapFrame
        return RestoreCombatSavedAnchor(map, true, saved)
    end

    function Canvas:RepairCombatWorkspaceSlots()
        local db = Offhand.db
        if not Offhand.isForever or not db or not db.enabled or not db.savedWorkspacePositions
            or not GetUIPanel or not InCombatLockdown() then return end
        for _, slot in ipairs(combatSlots) do
            local frame = ReadShownSlot(slot)
            if frame and frame ~= _G.SocialUIFrame and frame.GetName and not IsPanelDragging(frame) then
                local name = frame:GetName()
                local position = IsPublic(name) and type(name) == "string" and db.savedWorkspacePositions[name]
                if position and _G[name] == frame and Canvas:GetPanelController(name) == "generic"
                    and not Offhand.CanvasPanelRegistry.IsContextBoundPanel(name)
                    and not IsUnsafeForPanelMutation(frame, name) then
                    RestoreCombatSavedAnchor(frame, true, position)
                end
            end
        end
    end

    local function ApplySocialPanelPosition(frame, suppliedName, name)
        local workspacePosition = Offhand.db.savedWorkspacePositions
            and (Offhand.db.savedWorkspacePositions[name]
                or (suppliedName and Offhand.db.savedWorkspacePositions[suppliedName]))
        local mainPosition = Offhand.db.savedMainPositions
            and (Offhand.db.savedMainPositions[name]
                or (suppliedName and Offhand.db.savedMainPositions[suppliedName]))
        local placement = GetPanelPhysicalPlacement(frame)
        if workspacePosition or mainPosition then
            local savedPosition = workspacePosition or mainPosition
            local target = savedPosition
            if placement and placement.metrics then
                local metrics, persistence = placement.metrics, Offhand.CanvasPersistence
                if workspacePosition and persistence.IsPosition(savedPosition) then
                    if Offhand.WorkspaceRegions then metrics = Offhand.WorkspaceRegions:ForFrame(metrics, frame, savedPosition) end
                    local width = placement.width + persistence.SideTabWidth(frame) * placement.factor
                    if persistence.FitsWorkspace(metrics, width, placement.height) then
                        local x, y = persistence.ResolvePanelWorkspaceTarget(frame, name, metrics, savedPosition, width, placement.height)
                        target = {x = x, y = y}
                    end
                elseif mainPosition and tonumber(mainPosition.x) and tonumber(mainPosition.y) then
                    local minX, maxX, minY, maxY = MainhandBounds(metrics, placement.width, placement.height)
                    target = {x = math.max(minX, math.min(mainPosition.x, maxX)),
                        y = math.max(minY, math.min(mainPosition.y, maxY))}
                end
            end
            if not PlacementMatchesPosition(placement, target) then
                NotePanelControllerActivity(name, "forever-social-community", "saved-repair")
                RestoreWorkspacePosition(frame)
            end
        else
            local sessionPosition = socialMainhandSessionPositions[frame]
            if sessionPosition then
                if not PlacementMatchesPosition(placement, sessionPosition) then
                    NotePanelControllerActivity(name, "forever-social-community", "session-repair")
                    Canvas:PlacePanelOnMainhand(frame, nil,
                        sessionPosition, false, true)
                end
            elseif placement and not placement.onWorkspace and placement.x and placement.y then
                -- Capture the panel's native Mainhand anchor before another member
                -- of Blizzard's shared UIPanel stack recalculates it.
                socialMainhandSessionPositions[frame] = {
                    x = placement.x,
                    y = placement.y,
                }
            elseif placement and placement.onWorkspace then
                -- An unsaved Friends frame has no intentional Offhand ownership.
                -- Restore the last native Mainhand anchor, or center it safely when
                -- this session first discovered the frame after displacement.
                NotePanelControllerActivity(name, "forever-social-community", "mainhand-rescue")
                Canvas:PlacePanelOnMainhand(frame, nil,
                    socialMainhandSessionPositions[frame], false, true)
                local restored = GetPanelPhysicalPlacement(frame)
                if restored and not restored.onWorkspace and restored.x and restored.y then
                    socialMainhandSessionPositions[frame] = {
                        x = restored.x,
                        y = restored.y,
                    }
                end
            end
        end
    end

    local function RepairShownSocialPanel(frame, suppliedName)
        if not frame or not frame.IsShown or not frame:IsShown()
            or IsPanelDragging(frame) or not Offhand.db or not Offhand.db.enabled then return false end
        if InCombatLockdown() then
            if frame ~= _G.SocialUIFrame then return false end
            local db = Offhand.db
            local workspace = db.savedWorkspacePositions and db.savedWorkspacePositions.SocialUIFrame
            return RestoreCombatSavedAnchor(frame, workspace,
                workspace or db.savedMainPositions and db.savedMainPositions.SocialUIFrame)
        end
        if Canvas:ShouldDeferCombatSocialAnchor(frame) then return true end
        if Offhand.CanvasPanelRegistry.GetPositionRoot(frame) ~= frame then return false end
        local name = (frame.GetName and frame:GetName()) or suppliedName
        if not name then return false end
        local positionOnlyRoot = IsForeverSocialPositionRoot(frame, name)
            or IsForeverSocialPositionRoot(frame, suppliedName)
        if not positionOnlyRoot and IsUnsafeForPanelMutation(frame, name) then return false end

        local state = socialAnchorRepairState[frame]
        if not state then
            state = {}
            socialAnchorRepairState[frame] = state
        end
        if state.repairing then return false end

        state.repairing = true
        local ok, err = pcall(ApplySocialPanelPosition, frame, suppliedName, name)
        state.repairing = nil
        if not ok then error(err, 0) end
        return true
    end

    local function HookSocialPanelAnchorResets(frame, suppliedName)
        if not frame or not hooksecurefunc then return false end
        if Offhand.CanvasPanelRegistry.GetPositionRoot(frame) ~= frame then return false end
        local state = socialAnchorRepairState[frame]
        if not state then
            state = {}
            socialAnchorRepairState[frame] = state
        end
        if state.hooked then return true end
        state.hooked = true
        hooksecurefunc(frame, "SetPoint", function()
            if state.repairing or IsPanelDragging(frame) or not Offhand.db
                or not Offhand.db.enabled or not frame.IsShown or not frame:IsShown() then return end
            state.generation = (state.generation or 0) + 1
            local generation = state.generation
            -- Root SetPoint hooks run after Blizzard's write but before the next
            -- render. Repair immediately so the native intermediate anchor is not
            -- visible, then retain one bounded next-frame pass for layout work that
            -- continues asynchronously.
            RepairShownSocialPanel(frame, suppliedName)
            local function RepairAfterNativeLayout()
                if generation ~= state.generation or state.repairing
                    or not frame.IsShown or not frame:IsShown() then return end
                RepairShownSocialPanel(frame, suppliedName)
            end
            if C_Timer and C_Timer.After then
                C_Timer.After(0, RepairAfterNativeLayout)
            else
                RepairAfterNativeLayout()
            end
        end)
        return true
    end

    function Canvas:RepairShownSocialCommunityPanels()
        if not Offhand.db or not Offhand.db.enabled then return end
        local inCombat = InCombatLockdown()
        local repaired = setmetatable({}, { __mode = "k" })
        local names = {
            "FriendsFrame", "FriendsListFrame", "SocialFrame", "SocialUIFrame",
            "CommunitiesFrame",
        }
        for _, name in ipairs(names) do
            local frame = _G[name]
            if frame and not repaired[frame] and frame.IsShown and frame:IsShown() then
                repaired[frame] = true
                if not inCombat then HookSocialPanelAnchorResets(frame, name) end
                RepairShownSocialPanel(frame, name)
            end
        end
    end
    return GetPanelPhysicalPlacement, PlacementMatchesPosition, HookSocialPanelAnchorResets
end

