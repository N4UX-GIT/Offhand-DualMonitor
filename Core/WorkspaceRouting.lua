-- Rules select destinations only for the existing guarded Canvas restore path.
-- Native ownership, panel registration, combat and size policy remain there.
local _, Offhand = ...
local Routing={}
Offhand.WorkspaceRouting=Routing
local groups={
    {id="map",label="WORKSPACE_ROUTE_MAP",frames={"WorldMapFrame"}},
    {id="character",label="WORKSPACE_ROUTE_CHARACTER",
        frames=Offhand.isLegacyWrath and {"CharacterFrame","AscensionCharacterFrame"} or {"CharacterFrame"}},
    {id="spells",label="WORKSPACE_ROUTE_SPELLS",frames={"PlayerSpellsFrame","SpellBookFrame"}},
    {id="collections",label="WORKSPACE_ROUTE_COLLECTIONS",frames={"CollectionsJournal","CollectionsJournalFrame"}},
    {id="achievements",label="WORKSPACE_ROUTE_ACHIEVEMENTS",frames={"AchievementFrame"}},
    {id="journal",label="WORKSPACE_ROUTE_JOURNAL",frames={"EncounterJournal"}},
}
local byName,byID={},{}
for _,group in ipairs(groups) do
    byID[group.id]=group
    for _,name in ipairs(group.frames) do byName[name]=group.id end
end
function Routing:GetGroups() return groups end
local function ValidTarget(target)
    return target==nil or target=="MAINHAND" or type(target)=="string"
        and #target>0 and #target<=32 and target:match("^[%w_-]+$")~=nil
end
local function Editable()
    return Offhand.db and not (InCombatLockdown and InCombatLockdown())
end
function Routing:HasRule(name,metrics)
    local group=byName[name]
    local routes=Offhand.db and Offhand.db.workspacePanelRoutes
    local target=group and type(routes)=="table" and routes[group]
    return metrics and metrics.workspaceRegions and metrics.isSpanned
        and target~=nil and ValidTarget(target) or false
end
function Routing:SetRule(group,target)
    if not Editable() then return false,"WORKSPACE_COMBAT" end
    if not byID[group] or not ValidTarget(target) then return false,"WORKSPACE_PROFILE_INVALID" end
    if Offhand.db.workspacePanelRoutes~=nil and type(Offhand.db.workspacePanelRoutes)~="table" then return false,"WORKSPACE_PROFILE_INVALID" end
    Offhand.db.workspacePanelRoutes=Offhand.db.workspacePanelRoutes or {}
    Offhand.db.workspacePanelRoutes[group]=target
    self:Refresh()
    return true
end
function Routing:ResetManual(group)
    if not Editable() then return false,"WORKSPACE_COMBAT" end
    if not byID[group] then return false,"WORKSPACE_PROFILE_INVALID" end
    if Offhand.db.savedWorkspacePositions~=nil and type(Offhand.db.savedWorkspacePositions)~="table"
        or Offhand.db.savedMainPositions~=nil and type(Offhand.db.savedMainPositions)~="table" then return false,"WORKSPACE_PROFILE_INVALID" end
    for _,name in ipairs(byID[group].frames) do
        if Offhand.isForever and Offhand.ForeverPersistence then Offhand.ForeverPersistence:ClearPosition(name) end
        if Offhand.db.savedWorkspacePositions then Offhand.db.savedWorkspacePositions[name]=nil end
        if Offhand.db.savedMainPositions then Offhand.db.savedMainPositions[name]=nil end
    end
    self:Refresh()
    if Offhand.isForever and Offhand.ForeverPersistence then Offhand.ForeverPersistence:SaveProfileSnapshot(true) end
    return true
end

-- Called after Canvas has rejected forbidden/protected/external-owned frames.
-- Persist generated anchors with a marker so a later rule edit can update them.
-- A real drag writes a normal record, which always takes precedence thereafter.
function Routing:Resolve(frame,metrics)
    if not Editable() or not frame or not metrics or not metrics.isSpanned
        or not metrics.workspaceRegions or not Offhand.db.enabled then return end
    local name=frame.GetName and frame:GetName()
    local group=byName[name]; if not group then return end
    local db=Offhand.db
    if db.savedWorkspacePositions~=nil and type(db.savedWorkspacePositions)~="table"
        or db.savedMainPositions~=nil and type(db.savedMainPositions)~="table" then return end
    local work=db.savedWorkspacePositions or {}; local main=db.savedMainPositions or {}
    local w,m=work[name],main[name]
    if w and (type(w)~="table" or w.autoRoute~=group)
        or m and (type(m)~="table" or m.autoRoute~=group) then return end
    local target=type(db.workspacePanelRoutes)=="table" and db.workspacePanelRoutes[group]
    if not ValidTarget(target) then return end
    if not target then
        if w and w.autoRoute==group then work[name]=nil end
        if m and m.autoRoute==group then main[name]=nil end
        if w or m then return "MAINHAND" end
        return
    end
    db.savedWorkspacePositions,db.savedMainPositions=work,main
    if target=="MAINHAND" then
        work[name]=nil
        -- Canvas computes the native-size centered Mainhand anchor each time.
        main[name]={autoRoute=group,routeTarget=target}
        return "MAINHAND"
    end
    main[name]=nil
    if w and w.routeTarget==target then return end
    local destination=Offhand.WorkspaceRegions:ForRegion(metrics,target)
    work[name]={autoRoute=group,routeTarget=target,regionId=target,
        regionX=0.02,regionY=0.98,
        x=destination.workspaceLeft+12,y=destination.workspaceTop-12,
        canvasLeft=destination.workspaceLeft,canvasBottom=destination.workspaceBottom,
        canvasWidth=destination.workspaceWidth,canvasHeight=destination.workspaceHeight}
end
function Routing:Refresh()
    if not Editable() or not Offhand.Canvas or not Offhand.Canvas.RestoreWorkspacePosition then return end
    for name in pairs(byName) do
        local frame=_G[name]
        if frame and not (frame.IsForbidden and frame:IsForbidden())
            and frame.IsShown and frame:IsShown() then Offhand.Canvas:RestoreWorkspacePosition(frame) end
    end
end

local function Number(value)
    return not (issecretvalue and issecretvalue(value)) and type(value) == "number"
        and value == value and math.abs(value) < math.huge
end

local function PositionTablesValid(db)
    return db and (db.savedWorkspacePositions == nil or type(db.savedWorkspacePositions) == "table")
        and (db.savedMainPositions == nil or type(db.savedMainPositions) == "table")
        and (db.workspacePanelRoutes == nil or type(db.workspacePanelRoutes) == "table")
end

local function PanelName(group)
    local entry = byID[group]
    if not entry then return end
    for _, name in ipairs(entry.frames) do
        if _G[name] then return name end
    end
    for _, name in ipairs(entry.frames) do
        if Offhand.db.savedWorkspacePositions and Offhand.db.savedWorkspacePositions[name]
            or Offhand.db.savedMainPositions and Offhand.db.savedMainPositions[name] then return name end
    end
    return entry.frames[1]
end

-- Read the same precedence used by Resolve. A temporarily absent workspace
-- remains the saved destination even while Canvas uses the primary workspace.
function Routing:GetPlacement(group, metrics)
    local db = Offhand.db
    if not PositionTablesValid(db) or not metrics or not metrics.isSpanned then return end
    local name = PanelName(group)
    if not name then return end
    local work = db.savedWorkspacePositions and db.savedWorkspacePositions[name]
    local main = db.savedMainPositions and db.savedMainPositions[name]
    if (work ~= nil and type(work) ~= "table") or (main ~= nil and type(main) ~= "table") then return end
    local rule = metrics.workspaceRegions and db.workspacePanelRoutes and db.workspacePanelRoutes[group]
    local primary = metrics.primaryWorkspaceRegion or "WORKSPACE"
    local target, source, position = "MAINHAND", "WORKSPACE_PLAN_AUTO"
    if work and not work.autoRoute then
        position, source = work, "WORKSPACE_PLAN_MANUAL"
        local region = Offhand.WorkspaceRegions:ForPosition(metrics, work)
        target = metrics.workspaceRegions and (work.regionId or region.workspaceRegionID or primary) or "WORKSPACE"
    elseif main and not main.autoRoute then
        target, source, position = "MAINHAND", "WORKSPACE_PLAN_MANUAL", main
    elseif rule and ValidTarget(rule) then
        target, source = rule, "WORKSPACE_PLAN_RULE"
        if work and work.routeTarget == rule then position = work end
    end
    local missing = metrics.workspaceRegions and target ~= "MAINHAND" and not Offhand.WorkspaceRegions:Get(metrics, target)
    return {name = name, target = missing and primary or target, missing = missing and target or nil,
        source = source, position = position, work = work, main = main, rule = rule}
end

local function DestinationRect(metrics, target)
    if target == "MAINHAND" then
        return metrics.gameLeft, metrics.gameBottom, metrics.gameRight, metrics.gameTop
    end
    if metrics.workspaceRegions then
        if not Offhand.WorkspaceRegions:Get(metrics, target) then return end
        metrics = Offhand.WorkspaceRegions:ForRegion(metrics, target)
    elseif target ~= "WORKSPACE" then return end
    return metrics.workspaceLeft, metrics.workspaceBottom, metrics.workspaceRight, metrics.workspaceTop
end

function Routing:GetPreviewMapOwner(group)
    local compatibility = Offhand.CanvasCompatibility
    if group == "map" and compatibility and compatibility.GetWorldMapExternalOwner then
        return compatibility.GetWorldMapExternalOwner()
    end
end

-- All coordinates here are UIParent units. Measurements are advisory because
-- supported panels can change dimensions or scale on their next native open.
function Routing:BeginPlan(group, metrics, target)
    if not Editable() then return nil, "WORKSPACE_COMBAT" end
    local current = self:GetPlacement(group, metrics)
    if not current or not Offhand.db.enabled then return nil, "WORKSPACE_PLAN_UNAVAILABLE" end
    local owner = self:GetPreviewMapOwner(group)
    if owner then return nil, "WORKSPACE_PLAN_MAP_OWNER", owner end
    local frame = _G[current.name]
    if not frame then return nil, "WORKSPACE_PLAN_UNLOADED" end
    if frame.IsForbidden and frame:IsForbidden() then return nil, "WORKSPACE_PLAN_UNAVAILABLE" end
    if frame:IsShown() then return nil, "WORKSPACE_PLAN_CLOSE" end
    if not Offhand.Canvas or not Offhand.Canvas.CanPreviewPanel or not Offhand.Canvas:CanPreviewPanel(frame, current.name) then
        return nil, "WORKSPACE_PLAN_UNAVAILABLE"
    end
    local width, height = frame:GetWidth(), frame:GetHeight()
    local scale, parentScale = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if not Number(width) or not Number(height) or not Number(scale) or not Number(parentScale)
        or scale <= 0 or parentScale <= 0 then return nil, "WORKSPACE_PLAN_UNAVAILABLE" end
    local persistence = Offhand.CanvasPersistence
    width, height = persistence.CharacterOpenSize(frame, width, height)
    local sideTabs = persistence.SideTabWidth(frame)
    if not Number(width) or not Number(height) or not Number(sideTabs) then return nil, "WORKSPACE_PLAN_UNAVAILABLE" end
    width = (width + sideTabs) * scale / parentScale
    height = height * scale / parentScale
    if width <= 0 or height <= 0 then return nil, "WORKSPACE_PLAN_UNAVAILABLE" end
    target = target or current.target
    local left, bottom, right, top = DestinationRect(metrics, target)
    if not Number(left) or not Number(right) or not Number(bottom) or not Number(top)
        or right - left <= 24 or top - bottom <= 24 then return nil, "WORKSPACE_PLAN_UNAVAILABLE" end
    local plan = {db = Offhand.db, group = group, current = current, target = target,
        profile = type(Offhand.db.workspaceProfiles) == "table" and Offhand.db.workspaceProfiles.active,
        left = left, bottom = bottom, right = right, top = top, width = width, height = height}
    plan.overflow = width > right-left-24+0.01 or height > top-bottom-24+0.01
    local position = target == current.target and current.position
    local x, y = left + 12, top - 12
    if target == "MAINHAND" then
        x = position and tonumber(position.x) or (left + right - width) / 2
        y = position and tonumber(position.y) or (bottom + top + height) / 2
    elseif position and persistence.IsPosition(position) then
        x, y = persistence.ResolveWorkspacePosition(metrics, position, width, height, false)
    end
    if target ~= "MAINHAND" and metrics.workspaceRegions then
        local destination = Offhand.WorkspaceRegions:ForRegion(metrics, target)
        plan.fallback = not persistence.FitsWorkspace(destination, width, height)
    end
    if not self:MovePlan(plan, x, y) then return nil, "WORKSPACE_PLAN_UNAVAILABLE" end
    return plan
end

function Routing:GetPlanPeers(plan, metrics)
    local peers = {}
    for _, group in ipairs(groups) do
        if group.id ~= plan.group then
            local current = self:GetPlacement(group.id, metrics)
            if current and current.target == plan.target and not current.missing
                and current.source ~= "WORKSPACE_PLAN_AUTO" then
                local peer = self:BeginPlan(group.id, metrics)
                if peer and not peer.fallback and peer.width <= peer.right-peer.left-24
                    and peer.height <= peer.top-peer.bottom-24 then
                    peer.label = group.label
                    peers[#peers+1] = peer
                end
            end
        end
    end
    return peers
end

function Routing:MovePlan(plan, x, y)
    if not plan or not Number(x) or not Number(y) then return false end
    plan.x = math.max(plan.left + 12, math.min(x, plan.right - plan.width - 12))
    plan.y = math.min(plan.top - 12, math.max(y, plan.bottom + plan.height + 12))
    return true
end

local function SavePlacement(name, target, metrics, x, y)
    local db = Offhand.db
    local position = {x=x, y=y}
    local persistence = Offhand.isForever and Offhand.ForeverPersistence
    Offhand.CanvasPersistence.EnsurePositionTables(db)
    if target == "MAINHAND" then
        db.savedWorkspacePositions[name], db.savedMainPositions[name] = nil, position
        if persistence then persistence:ClearPosition(name) end
    else
        local destination = Offhand.WorkspaceRegions:ForRegion(metrics, target)
        position.canvasLeft, position.canvasBottom = destination.workspaceLeft, destination.workspaceBottom
        position.canvasWidth, position.canvasHeight = destination.workspaceWidth, destination.workspaceHeight
        Offhand.WorkspaceRegions:SavePosition(position, destination)
        db.savedWorkspacePositions[name], db.savedMainPositions[name] = position, nil
        if persistence then persistence:SaveWorkspacePosition(name, position) end
    end
end

function Routing:ApplyPlan(plan, metrics)
    if type(plan) ~= "table" then return false, "WORKSPACE_PLAN_UNAVAILABLE" end
    local fresh, err, owner = self:BeginPlan(plan.group, metrics, plan.target)
    if not fresh then return false, err, owner end
    for _, field in ipairs({"db", "profile", "left", "bottom", "right", "top", "width", "height"}) do
        if fresh[field] ~= plan[field] then return false, "WORKSPACE_PLAN_CHANGED" end
    end
    for _, field in ipairs({"name", "work", "main", "rule"}) do
        if fresh.current[field] ~= plan.current[field] then return false, "WORKSPACE_PLAN_CHANGED" end
    end
    if not self:MovePlan(fresh, plan.x, plan.y) then return false, "WORKSPACE_PLAN_CHANGED" end
    SavePlacement(fresh.current.name, fresh.target, metrics, fresh.x, fresh.y)
    if Offhand.isForever and Offhand.ForeverPersistence then Offhand.ForeverPersistence:SaveProfileSnapshot(true) end
    return true
end

-- A standard span uses its existing position records; custom regions can
-- defer geometry to a routing rule. Both paths preserve existing choices.
function Routing:StarterRules(metrics)
    local rules = {}
    if not metrics or not metrics.isSpanned or not Editable()
        or not PositionTablesValid(Offhand.db) or not Offhand.db.enabled
        or (Offhand.Canvas and Offhand.Canvas.CanManagePanelsFromAddon and not Offhand.Canvas.CanManagePanelsFromAddon())
        or (metrics.workspaceRegions and not Offhand.WorkspaceRegions:Get(metrics, metrics.primaryWorkspaceRegion)) then return rules end
    for _, group in ipairs({"map", "character"}) do
        local current = self:GetPlacement(group, metrics)
        local compatibility = Offhand.CanvasCompatibility
        local name = current and current.name
        local target = group == "map" and (metrics.primaryWorkspaceRegion or "WORKSPACE") or "MAINHAND"
        local left, bottom, right, top = DestinationRect(metrics, target)
        if Number(left) and Number(bottom) and Number(right) and Number(top) and right-left>24 and top-bottom>24
            and name and not (Offhand.db.workspacePanelRoutes and Offhand.db.workspacePanelRoutes[group])
            and not current.work and not current.main
            and (not _G[name] or Offhand.Canvas and Offhand.Canvas.CanPreviewPanel
                and Offhand.Canvas:CanPreviewPanel(_G[name], name))
            and not (compatibility and (compatibility.ShouldYieldWorldMap(name)
                or compatibility.ShouldYieldFrameToExternalOwner(name))) then
            rules[group] = target
        end
    end
    return rules
end

function Routing:StarterName(rules)
    if rules.map and rules.character then return Offhand.L.WORKSPACE_PLAN_STARTER end
    if rules.map then return Offhand.L.WORKSPACE_PLAN_STARTER_MAP end
    if rules.character then return Offhand.L.WORKSPACE_PLAN_STARTER_CHARACTER end
end

function Routing:ApplyStarter(metrics, confirmed)
    if not Editable() then return false, "WORKSPACE_COMBAT" end
    local rules = self:StarterRules(metrics)
    if confirmed and (confirmed.map ~= rules.map or confirmed.character ~= rules.character) then
        return false, "WORKSPACE_PLAN_CHANGED"
    end
    local name = self:StarterName(rules)
    if not name then return false, "WORKSPACE_PLAN_UNAVAILABLE" end
    local db = Offhand.db
    local profiles = Offhand.WorkspaceProfiles
    local taken = {}
    for _, item in ipairs(profiles:List()) do taken[item.name] = true end
    local suffix, presetName = 1, name
    while taken[presetName] do
        suffix = suffix+1
        presetName = name.." ("..suffix..")"
    end
    local created, err = profiles:Create(presetName, true)
    if not created then return false, err end
    if metrics.workspaceRegions then
        db.workspacePanelRoutes = db.workspacePanelRoutes or {}
        for group, target in pairs(rules) do db.workspacePanelRoutes[group] = target end
    else
        for group, target in pairs(rules) do
            local left, _, _, top = DestinationRect(metrics, target)
            SavePlacement(byID[group].frames[1], target, metrics, left+12, top-12)
        end
    end
    profiles:Save()
    if Offhand.isForever and Offhand.ForeverPersistence then Offhand.ForeverPersistence:SaveProfileSnapshot(true) end
    return true, presetName
end
