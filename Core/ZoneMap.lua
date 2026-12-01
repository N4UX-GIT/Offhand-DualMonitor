-- Blizzard's local map follows the player independently of WorldMapFrame.
-- Its native tab is the only anchor Offhand moves. Blizzard owns the map,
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

local ownedTab, original, placedX, placedY, requestedX, requestedY
local observedMap, queued, manual, pendingSelection
local function Safe(frame)
    return frame and not (frame.IsForbidden and frame:IsForbidden())
        and not (frame.IsProtected and frame:IsProtected())
end

local function PublicNumber(value)
    return not (issecretvalue and issecretvalue(value)) and type(value) == "number"
        and value == value and math.abs(value) < math.huge
end

local function Matches(frame, point, relative, relativePoint, x, y)
    if frame:GetNumPoints() ~= 1 then return false end
    local p, r, rp, px, py = frame:GetPoint(1)
    return PublicNumber(px) and PublicNumber(py) and PublicNumber(x) and PublicNumber(y)
        and not (issecretvalue and (issecretvalue(p) or issecretvalue(r) or issecretvalue(rp)))
        and p == point and r == relative and rp == relativePoint
        and math.abs(px - x) < 0.05 and math.abs(py - y) < 0.05
end

local function Release()
    if original then
        ownedTab:ClearAllPoints()
        ownedTab:SetPoint(unpack(original))
        ownedTab, original = nil, nil
    end
end

-- Blizzard saves this tab's centre at logout. After an explicit location
-- choice, retain the previous native centre per character so "Let WoW place
-- it" also works after a reload. A subsequent player drag overrides the route.
local function ManualRecord()
    return type(OffhandCharDB) == "table" and OffhandCharDB.zoneMapNativePosition
end

local function ForgetManual()
    manual = nil
    if type(OffhandCharDB) == "table" then OffhandCharDB.zoneMapNativePosition = nil end
end

local function AtCenter(tab, x, y)
    return Matches(tab, "CENTER", UIParent, "BOTTOMLEFT", x, y)
end

local function Schedule()
    if queued or not (original or ManualRecord() or (Offhand.db and Offhand.db.zoneMapDestination)) then return end
    queued = true
    C_Timer.After(0, function()
        queued = false
        ZoneMap:Refresh()
    end)
end

function ZoneMap:Refresh(explicit)
    local db = Offhand.db
    local target = db and db.enabled and db.zoneMapDestination
    if explicit or pendingSelection ~= target then pendingSelection = explicit and target or nil end
    local saved = ManualRecord()
    if not (target or original or saved) then return end
    if (InCombatLockdown and InCombatLockdown())
        or Offhand._loggingOut or Offhand._displayGeometryTransitionActive
        or (Offhand.Canvas and Offhand.Canvas.CanManagePanelsFromAddon and not Offhand.Canvas.CanManagePanelsFromAddon())
        or (Offhand.IsBlizzardInputReserved and Offhand:IsBlizzardInputReserved())
        or (EditModeManagerFrame and EditModeManagerFrame.IsEditModeActive and EditModeManagerFrame:IsEditModeActive())
        then return "ZONEMAP_WAIT_UI" end
    local tab, map = BattlefieldMapTab, BattlefieldMapFrame
    -- The load-on-demand module applies the character's saved position during
    -- ADDON_LOADED. Wait for its options and never load or toggle it ourselves.
    if not tab or not map or type(BattlefieldMapOptions) ~= "table" then return "ZONEMAP_SHOW" end
    if not Safe(tab) or not Safe(map) or not tab.IsUserPlaced or not map.IsUserPlaced then return "ZONEMAP_WAIT_UI" end
    if original and (ownedTab ~= tab or tab:GetParent() ~= UIParent or (tab:IsUserPlaced() and not manual)
        or not Matches(tab, "TOPLEFT", UIParent, "BOTTOMLEFT", placedX, placedY)) then
        ownedTab, original = nil, nil
        ForgetManual()
        saved = nil
    end
    if not BattlefieldMapMixin or type(BattlefieldMapMixin.OnShow) ~= "function" or map.OnShow ~= BattlefieldMapMixin.OnShow
        or not BattlefieldMapTabMixin or type(BattlefieldMapTabMixin.OnDragStop) ~= "function"
        or tab.OnDragStop ~= BattlefieldMapTabMixin.OnDragStop
        or tab:GetParent() ~= UIParent or map:GetParent() ~= UIParent
        or map:IsUserPlaced() or not Matches(map, "TOPLEFT", tab, "BOTTOMLEFT", 0, -5)
        then Release(); ForgetManual(); pendingSelection = nil; return "ZONEMAP_CUSTOM" end
    if observedMap ~= map then
        observedMap = map
        map:HookScript("OnShow", Schedule)
        map:HookScript("OnHide", Schedule)
        map:HookScript("OnSizeChanged", Schedule)
    end
    if target and not map:IsShown() then Release(); return "ZONEMAP_SHOW" end
    if not original and tab:IsUserPlaced() then
        if type(saved) == "table" and PublicNumber(saved.x) and PublicNumber(saved.y)
            and (AtCenter(tab, saved.x, saved.y) or AtCenter(tab, saved.lastX, saved.lastY)) then
            manual = saved
        else
            ForgetManual()
            -- The saved variables still hold yesterday's position if the
            -- player just dragged the native tab. Capture what is on screen.
            if pendingSelection and type(OffhandCharDB) == "table" and tab:GetNumPoints() == 1 then
                local _, relative = tab:GetPoint(1)
                if not (issecretvalue and issecretvalue(relative)) and (relative == UIParent or relative == nil) then
                    local x, y = tab:GetCenter()
                    if PublicNumber(x) and PublicNumber(y) then
                        manual = {x=x, y=y}
                        OffhandCharDB.zoneMapNativePosition = manual
                    end
                end
            end
            if not manual then pendingSelection = nil; return "ZONEMAP_CUSTOM" end
        end
        if not target then
            if not AtCenter(tab, manual.x, manual.y) then
                tab:ClearAllPoints()
                tab:SetPoint("CENTER", UIParent, "BOTTOMLEFT", manual.x, manual.y)
            end
            ForgetManual()
            return
        end
    elseif not original then
        ForgetManual()
        if target and not Matches(tab, nativePoint, UIParent, "BOTTOMRIGHT", nativeX, nativeY) then
            pendingSelection = nil
            return "ZONEMAP_CUSTOM"
        end
    end
    pendingSelection = nil
    if not target then Release(); ForgetManual(); return end
    local metrics = Offhand.Viewport:GetMetrics()
    if not metrics or not metrics.isSpanned then Release(); return "ZONEMAP_SPAN" end
    local right, top, regionWidth, regionHeight
    if target == "@mainhand" then
        right, top = metrics.gameRight, metrics.gameTop
        regionWidth, regionHeight = right - metrics.gameLeft, top - metrics.gameBottom
    else
        if target ~= true and (type(target) ~= "string" or not Offhand.WorkspaceRegions:Get(metrics, target)) then
            Release()
            return "ZONEMAP_MISSING"
        end
        local region = Offhand.WorkspaceRegions:ForRegion(metrics, target ~= true and target or nil)
        right, top = region.workspaceRight, region.workspaceTop
        regionWidth, regionHeight = region.workspaceWidth, region.workspaceHeight
    end
    local rootScale = UIParent:GetEffectiveScale()
    local mapScale = map:GetEffectiveScale() / rootScale
    local tabScale = tab:GetEffectiveScale() / rootScale
    if tabScale <= 0 or mapScale <= 0 or map:GetWidth() <= 0 or map:GetHeight() <= 0 then Release(); return "ZONEMAP_SHOW" end
    local width = math.max(map:GetWidth() * mapScale, tab:GetWidth() * tabScale)
    local mapTopOffset = tab:GetHeight() * tabScale + 5 * mapScale
    local height = map:GetHeight() * mapScale + mapTopOffset
    -- Blizzard's border extends beyond the map body in map units. Convert
    -- those edges before comparing them with the workspace in UIParent units.
    local leftInset, rightInset = math.max(16, 11 * mapScale), math.max(16, 7 * mapScale)
    local topInset, bottomInset = math.max(16, 13 * mapScale - mapTopOffset), math.max(16, 7 * mapScale)
    if width + leftInset + rightInset > regionWidth
        or height + topInset + bottomInset > regionHeight then Release(); return "ZONEMAP_FIT" end
    local x = (right - rightInset - width) / tabScale
    local y = (top - topInset) / tabScale
    if original and requestedX == x and requestedY == y then return end
    if not original then
        ownedTab = tab
        original = manual and {"CENTER", UIParent, "BOTTOMLEFT", manual.x, manual.y} or {tab:GetPoint(1)}
    end
    tab:ClearAllPoints()
    tab:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
    -- The client can round the requested offsets to its physical pixel grid.
    -- Compare future ownership with the returned point, and layout with the request.
    placedX, placedY = select(4, tab:GetPoint(1))
    requestedX, requestedY = x, y
    if manual then
        local cx, cy = tab:GetCenter()
        if PublicNumber(cx) and PublicNumber(cy) then manual.lastX, manual.lastY = cx, cy end
    end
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
