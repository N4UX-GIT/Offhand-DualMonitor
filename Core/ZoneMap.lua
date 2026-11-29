-- Blizzard's local map follows the player independently of WorldMapFrame.
-- Its default tab is the only anchor Offhand moves. Blizzard owns the map,
-- its saved position, visibility, input and instance restrictions.
local _, Offhand = ...
local version = math.floor((Offhand.tocVersion or 0) / 100)
local classic = version == 115 or version == 205 or version == 505
if not (Offhand.isForever or Offhand.isRetail or classic) then return end

local ZoneMap = {}
Offhand.ZoneMap = ZoneMap
local nativePoint, nativeX, nativeY = "BOTTOMLEFT", -390, 315
if Offhand.isForever then
    nativePoint, nativeX, nativeY = "BOTTOMRIGHT", -440, 320
elseif Offhand.isRetail then
    nativePoint, nativeX, nativeY = "BOTTOMRIGHT", -520, 200
end

local ownedTab, original, placedX, placedY
local observedMap, queued
local function Safe(frame)
    return frame and not (frame.IsForbidden and frame:IsForbidden())
        and not (frame.IsProtected and frame:IsProtected())
end

local function Matches(frame, point, relative, relativePoint, x, y)
    if frame:GetNumPoints() ~= 1 then return false end
    local p, r, rp, px, py = frame:GetPoint(1)
    return p == point and r == relative and rp == relativePoint and px and py
        and math.abs(px - x) < 0.05 and math.abs(py - y) < 0.05
end

local function Release()
    if original then
        ownedTab:ClearAllPoints()
        ownedTab:SetPoint(unpack(original))
        ownedTab, original = nil, nil
    end
end

local function Schedule()
    if queued or not (original or (Offhand.db and Offhand.db.zoneMapDestination)) then return end
    queued = true
    C_Timer.After(0, function()
        queued = false
        ZoneMap:Refresh()
    end)
end

function ZoneMap:Refresh()
    local db = Offhand.db
    local target = db and db.enabled and db.zoneMapDestination
    if not (target or original) or (InCombatLockdown and InCombatLockdown())
        or Offhand._loggingOut or Offhand._displayGeometryTransitionActive
        or (Offhand.Canvas and Offhand.Canvas.CanManagePanelsFromAddon and not Offhand.Canvas.CanManagePanelsFromAddon())
        or (Offhand.IsBlizzardInputReserved and Offhand:IsBlizzardInputReserved())
        or (EditModeManagerFrame and EditModeManagerFrame.IsEditModeActive and EditModeManagerFrame:IsEditModeActive())
        then return end
    local tab, map = BattlefieldMapTab, BattlefieldMapFrame
    -- The load-on-demand module applies the character's saved position during
    -- ADDON_LOADED. Wait for its options and never load or toggle it ourselves.
    if not Safe(tab) or not Safe(map) or not tab.IsUserPlaced or not map.IsUserPlaced then return end
    if original and (ownedTab ~= tab or tab:GetParent() ~= UIParent or tab:IsUserPlaced()
        or not Matches(tab, "TOPLEFT", UIParent, "BOTTOMLEFT", placedX, placedY)) then
        ownedTab, original = nil, nil
    end
    if not target then Release(); return end
    if not BattlefieldMapMixin or type(BattlefieldMapMixin.OnShow) ~= "function" or map.OnShow ~= BattlefieldMapMixin.OnShow
        or not BattlefieldMapTabMixin or type(BattlefieldMapTabMixin.OnDragStop) ~= "function"
        or tab.OnDragStop ~= BattlefieldMapTabMixin.OnDragStop or type(BattlefieldMapOptions) ~= "table"
        or tab:GetParent() ~= UIParent or map:GetParent() ~= UIParent or tab:IsUserPlaced()
        or map:IsUserPlaced() or not Matches(map, "TOPLEFT", tab, "BOTTOMLEFT", 0, -5)
        or not original and not Matches(tab, nativePoint, UIParent, "BOTTOMRIGHT", nativeX, nativeY)
        then Release(); return end
    if observedMap ~= map then
        observedMap = map
        map:HookScript("OnShow", Schedule)
        map:HookScript("OnHide", Schedule)
        map:HookScript("OnSizeChanged", Schedule)
    end
    local metrics = Offhand.Viewport:GetMetrics()
    if not map:IsShown() or not metrics or not metrics.isSpanned
        or target ~= true and (type(target) ~= "string" or not Offhand.WorkspaceRegions:Get(metrics, target))
        then Release(); return end
    local region = Offhand.WorkspaceRegions:ForRegion(metrics, target ~= true and target or nil)
    local rootScale = UIParent:GetEffectiveScale()
    local mapScale = map:GetEffectiveScale() / rootScale
    local tabScale = tab:GetEffectiveScale() / rootScale
    if tabScale <= 0 or mapScale <= 0 or map:GetWidth() <= 0 or map:GetHeight() <= 0 then Release(); return end
    local width = math.max(map:GetWidth() * mapScale, tab:GetWidth() * tabScale)
    local mapTopOffset = tab:GetHeight() * tabScale + 5 * mapScale
    local height = map:GetHeight() * mapScale + mapTopOffset
    -- Blizzard's border extends beyond the map body in map units. Convert
    -- those edges before comparing them with the workspace in UIParent units.
    local leftInset, rightInset = math.max(16, 11 * mapScale), math.max(16, 7 * mapScale)
    local topInset, bottomInset = math.max(16, 13 * mapScale - mapTopOffset), math.max(16, 7 * mapScale)
    if width + leftInset + rightInset > region.workspaceWidth
        or height + topInset + bottomInset > region.workspaceHeight then Release(); return end
    local x = (region.workspaceRight - rightInset - width) / tabScale
    local y = (region.workspaceTop - topInset) / tabScale
    if original and Matches(tab, "TOPLEFT", UIParent, "BOTTOMLEFT", x, y) then return end
    if not original then ownedTab, original = tab, {tab:GetPoint(1)} end
    placedX, placedY = x, y
    tab:ClearAllPoints()
    tab:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("PLAYER_CONTROL_GAINED")
events:RegisterEvent("CVAR_UPDATE")
events:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" and name ~= "Blizzard_BattlefieldMap" and name ~= "Offhand" then return end
    if event == "CVAR_UPDATE" and (not name or name:lower() ~= "inputdeviceinterfacestyle") then return end
    Schedule()
end)
if EventRegistry and EventRegistry.RegisterCallback then
    EventRegistry:RegisterCallback("EditMode.Exit", Schedule, events)
end
