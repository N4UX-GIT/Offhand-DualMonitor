local _, Offhand = ...
local Expanded = {}
Offhand.ExpandedMap = Expanded

local session, listener

local function InputReserved()
    return Offhand._loggingOut or Offhand._displayGeometryTransitionActive or (InCombatLockdown and InCombatLockdown())
        or Offhand.CanvasMapPresentation.IsNativeGamepadOwned(Offhand.Canvas)
        or (Offhand.IsBlizzardInputReserved and Offhand:IsBlizzardInputReserved())
        or (EditModeManagerFrame and EditModeManagerFrame.IsEditModeActive and EditModeManagerFrame:IsEditModeActive())
end

local function Workspace()
    if not Offhand.db or not Offhand.db.enabled or InputReserved() then return end
    local metrics = Offhand.Viewport:GetMetrics()
    if metrics and metrics.isSpanned then return metrics end
end

-- Blizzard's map, or an external owner whose provider handles the expanded
-- map (HandlesExpandedMap) and recovers its compact window (CanRecover,
-- Recover, ReportRecoveryFailure).
local function SupportedOwner()
    local compat = Offhand.CanvasCompatibility
    local owner = compat.GetWorldMapExternalOwner()
    if not owner then return "Blizzard" end
    if Offhand.Bridges and Offhand.Bridges:CallMap(owner, "HandlesExpandedMap") == true then return owner end
end

local function PlaceCompact(map, owner, metrics)
    if owner ~= "Blizzard" then
        local bridges = Offhand.Bridges
        if bridges:CallMap(owner, "CanRecover") ~= true then return end
        if Offhand.Canvas.IsFrameOnWorkspace(map) then return true end
        local moved, reason = bridges:CallMap(owner, "Recover", true)
        if moved then return true end
        if reason == "workspace-fit" then
            local target = Offhand.WorkspaceRegions:ForRegion(metrics)
            local _, _, width, height = Offhand.WorkspaceRegions:FrameRect(map)
            local state = Offhand.MapScale:GetState()
            if state.available and width and width > 0 and height > 0 then
                local fit = state.value * math.min((target.workspaceWidth - 24) / width, (target.workspaceHeight - 24) / height)
                if fit >= state.min and fit < state.value and Offhand.MapScale:Set(fit) then
                    if bridges:CallMap(owner, "Recover", true) then return true end
                    Offhand.MapScale:Set(state.value)
                end
            end
        end
        bridges:CallMap(owner, "ReportRecoveryFailure", reason)
        return false
    end
    local db = Offhand.db
    local positions = db.savedWorkspacePositions
    if not positions then positions = {}; db.savedWorkspacePositions = positions end
    if not Offhand.CanvasPersistence.IsPosition(positions.WorldMapFrame) then
        metrics = Offhand.WorkspaceRegions:ForRegion(metrics)
        Offhand.CanvasMapPresentation.FitWindow(map, metrics, true)
        local left, top, width, height = Offhand.WorkspaceRegions:FrameRect(map)
        if not left then return end
        if not Offhand.Canvas.IsFrameOnWorkspace(map) then
            left = metrics.workspaceLeft + (metrics.workspaceWidth - width) / 2
            top = metrics.workspaceTop - 12
        end
        local position = Offhand.CanvasPersistence.CreateWorkspacePosition(metrics, left, top, width, height)
        if not position then return end
        positions.WorldMapFrame = position
        if db.savedMainPositions then db.savedMainPositions.WorldMapFrame = nil end
        if Offhand.ForeverPersistence then
            Offhand.ForeverPersistence:SaveWorkspacePosition("WorldMapFrame", position, map:GetWidth(), map:GetHeight())
        end
    end
    Offhand.Canvas.RestoreWorkspacePosition(map)
    return Offhand.Canvas.IsFrameOnWorkspace(map)
end

-- Explicit recovery on the stock compact map uses the same fitted position
-- and persistence paths as a hardware drop or a return from an expanded map.
function Expanded:CanMoveCompact()
    if not Offhand.isForever or SupportedOwner() ~= "Blizzard" or not Workspace()
        or (Offhand.Bridges and Offhand.Bridges:HasRole("map.scaleOwner")) then return false end
    local map = _G.WorldMapFrame
    return map ~= nil and not map:IsForbidden() and not map:IsMaximized()
        and (not Offhand.Canvas.CanManagePanelsFromAddon or Offhand.Canvas.CanManagePanelsFromAddon())
        and not (Offhand.CanvasFrameState and Offhand.CanvasFrameState.IsDragging(map))
end

-- First-use placement is opt-in and narrower than recovery. In particular,
-- do not replace a saved route, an existing position or a preset on another
-- screen. Providers retain ownership of their own saved positions.
-- Read-only preview. The viewport may still be disabled until the player confirms.
function Expanded:MapStartCandidate(metrics)
    if not Offhand.isForever or not Offhand.db or not Offhand.SetupPlacement or not Offhand.WorkspaceRouting
        or InputReserved() then return end
    if not metrics or metrics.topologyStatus == "MISMATCH" or not Offhand.WorkspaceRegions
        or (metrics.workspaceRegions and not Offhand.WorkspaceRegions:Get(metrics, metrics.primaryWorkspaceRegion))
        or not Offhand.Canvas.CanManagePanelsFromAddon or not Offhand.Canvas.CanManagePanelsFromAddon() then return end
    local current = Offhand.WorkspaceRouting:GetPlacement("map", metrics)
    local db, compat = Offhand.db, Offhand.CanvasCompatibility
    local presets = db.workspaceProfiles
    if not current or current.main or current.work or current.rule or current.missing
        or (db.workspacePanelRoutes and db.workspacePanelRoutes.map)
        or (presets ~= nil and (type(presets) ~= "table" or presets.active ~= "default")) then
        return nil, "placements"
    end
    local map, owner = _G.WorldMapFrame, SupportedOwner()
    if not owner then return nil, "owner", compat.GetWorldMapExternalOwner() end
    if not map or map:IsForbidden() or map:IsMaximized() or type(ShowUIPanel) ~= "function"
        or (compat.ShouldYieldFrameToExternalOwner and compat.ShouldYieldFrameToExternalOwner(map))
        or (Offhand.CanvasFrameState and Offhand.CanvasFrameState.IsDragging(map)) then return nil, "map" end
    if owner == "Blizzard" and Offhand.Bridges and Offhand.Bridges:HasRole("map.scaleOwner") then return nil, "map" end
    return {owner=owner, frame=map, profile=db, character=OffhandCharDB, name=OffhandCharDB and OffhandCharDB.activeProfile}
end

function Expanded:FirstMapOffer()
    if not Offhand.isForever then return end
    local metrics = Workspace()
    local target, reason, other = self:MapStartCandidate(metrics)
    if not target then return nil, reason, other end
    local map, owner, db, compat = target.frame, target.owner, target.profile, Offhand.CanvasCompatibility
    if owner == "Blizzard" then
        if not self:CanMoveCompact() or compat.ShouldYieldWorldMap(map) then return nil, "map" end
    elseif Offhand.Bridges:CallMap(owner, "CanRecover") ~= true then return nil, "owner", owner end
    local signature = Offhand.SetupPlacement:Signature()
    if not signature then return end
    local bounds = Offhand.WorkspaceRegions:ForRegion(metrics)
    local profileName = OffhandCharDB and OffhandCharDB.activeProfile
    if type(profileName) ~= "string" or profileName == "" then profileName = "Default" end
    return {owner=owner, frame=map, profile=db, profileName=profileName, signature=signature,
        left=bounds.workspaceLeft, right=bounds.workspaceRight,
        top=bounds.workspaceTop, bottom=bounds.workspaceBottom}
end

local function SameOffer(a, b)
    return a and b and a.owner == b.owner and a.frame == b.frame and a.profile == b.profile
        and a.profileName == b.profileName and a.signature == b.signature and a.left == b.left and a.right == b.right
        and a.top == b.top and a.bottom == b.bottom
end

-- Recompute dimensions after activation. Ownership and the active profile
-- must still be the ones reviewed before the display was split.
function Expanded:OpenSetupMap(target)
    local offer = self:FirstMapOffer()
    if not offer or not target or target.owner ~= offer.owner or target.frame ~= offer.frame
        or target.profile ~= offer.profile or target.character ~= OffhandCharDB
        or target.name ~= (OffhandCharDB and OffhandCharDB.activeProfile) then return false end
    return self:OpenFirstMap(offer)
end

function Expanded:OpenFirstMap(offer)
    if not SameOffer(offer, self:FirstMapOffer()) then return false end
    local map = offer.frame
    if not map:IsShown() then ShowUIPanel(map) end
    -- Opening can transfer ownership or trigger a saved-position restore.
    if not SameOffer(offer, self:FirstMapOffer()) or not map:IsShown() then return false end
    if offer.owner == "Blizzard" then
        if not self:MoveCompact(true) then return false end
    else
        local moved, why = Offhand.Bridges:CallMap(offer.owner, "Recover", true)
        if not moved then
            Offhand.Bridges:CallMap(offer.owner, "ReportRecoveryFailure", why)
            return false
        end
    end
    if map:IsForbidden() or not map:IsVisible() or map:IsMaximized() then return false end
    local x, y, w, h = Offhand.WorkspaceRegions:FrameRect(map)
    return x and w > 0 and h > 0 and x >= offer.left - 1 and y <= offer.top + 1
        and x + w <= offer.right + 1 and y - h >= offer.bottom - 1 or false
end

function Expanded:MoveCompact(workspace)
    if not self:CanMoveCompact() then return false end
    local map, metrics, canvas = WorldMapFrame, Workspace(), Offhand.Canvas
    if not map:IsShown() then ShowUIPanel(map) end
    if not map:IsShown() or not self:CanMoveCompact() then return false end
    if workspace then return PlaceCompact(map, "Blizzard", metrics) == true end
    if not canvas:PlacePanelOnMainhand(map, metrics, nil, false, false, false, true) then return false end
    Offhand.CanvasMapPresentation.FitWindow(map, metrics, false)
    if not canvas:PlacePanelOnMainhand(map, metrics) then return false end
    canvas.OnPanelDragStop(map, true)
    return not canvas.IsFrameOnWorkspace(map)
end

local function EndSession()
    session = nil
    if listener then listener:Hide() end
end

local function ReturnCompact(current)
    EndSession()
    local map, metrics = current.map, Workspace()
    if not metrics or map ~= WorldMapFrame or map:IsForbidden() or current.owner ~= SupportedOwner() then return end
    if not map:IsShown() then ShowUIPanel(map) end
    if not map:IsShown() then return end
    if map:IsMaximized() then map:HandleUserActionMinimizeSelf() end
    if not map:IsMaximized() then PlaceCompact(map, current.owner, metrics) end
end

local function QueueReturn(dismissed)
    local current = session
    if not current then return end
    if dismissed == true then current.dismissed = true end
    if current.pending then return end
    current.pending = true
    -- The native minimize event is delivered before Blizzard finishes sizing the frame.
    C_Timer.After(0, function()
        if session ~= current then return end
        current.pending = nil
        if current.dismissed or not current.map:IsShown() or not current.map:IsMaximized() then ReturnCompact(current) end
    end)
end

local function Listen()
    if listener then return end
    listener = CreateFrame("Frame", "OffhandExpandedMapEscape", UIParent)
    listener:Hide()
    listener:RegisterEvent("PLAYER_LEAVING_WORLD")
    listener:RegisterEvent("PLAYER_REGEN_DISABLED")
    listener:SetScript("OnEvent", EndSession)
    -- Persistent compact panels opt out of Escape. Only this explicit expanded
    -- session participates in Blizzard's special-window dismissal.
    table.insert(UISpecialFrames, "OffhandExpandedMapEscape")
    listener:SetScript("OnHide", function(self)
        if not self:IsShown() then QueueReturn(true) end
    end)
    EventRegistry:RegisterCallback("WorldMapOnHide", QueueReturn, listener)
    EventRegistry:RegisterCallback("WorldMapMinimized", QueueReturn, listener)
end

function Expanded:Toggle()
    local metrics, owner = Workspace(), SupportedOwner()
    if not metrics or not owner or not UISpecialFrames or not EventRegistry or not EventRegistry.RegisterCallback
        or not C_Timer or not C_Timer.After or not ShowUIPanel then return end
    if C_GameRules and C_GameRules.IsGameRuleActive and Enum and Enum.GameRule and Enum.GameRule.MaximizeWorldMapDisabled
        and C_GameRules.IsGameRuleActive(Enum.GameRule.MaximizeWorldMapDisabled) then return end
    if not WorldMapFrame and C_AddOns and C_AddOns.LoadAddOn then C_AddOns.LoadAddOn("Blizzard_WorldMap") end
    local map = WorldMapFrame
    if not map or not map.HandleUserActionMaximizeSelf or not map.HandleUserActionMinimizeSelf
        or not map.IsMaximized or map:IsForbidden() then return end
    local current = {map=map, owner=owner}
    if session or (map:IsShown() and map:IsMaximized()) then
        ReturnCompact(current)
        return
    end
    if not map:IsShown() then ShowUIPanel(map) end
    if not map:IsShown() then return end
    Listen()
    session = current
    if not map:IsMaximized() then map:HandleUserActionMaximizeSelf() end
    if map:IsMaximized() then listener:Show() else EndSession() end
end
