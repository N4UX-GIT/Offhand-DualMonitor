local combat, externalMap, replacementBags = false, false, false
InCombatLockdown = function() return combat end
GetCVarBool = function(key) return key == "combinedBags" end
UIParent = {GetEffectiveScale = function() return 1 end}

local metrics = {isSpanned = true, workspaceLeft = 1200, workspaceBottom = 80,
    workspaceRight = 2200, workspaceTop = 1280}
local manual = {x = 1300, y = 1100}
local snapshots, normalRestores = 0, 0
local addon = {
    isForever = true,
    db = {enabled = true, savedWorkspacePositions = {WorldMapFrame = manual}},
    Viewport = {GetMetrics = function() return metrics end},
    Canvas = {
        CanManagePanelsFromAddon = function() return true end,
        CanPreviewPanel = function(_, frame) return not frame.maximized end,
        RestoreWorkspacePosition = function() normalRestores = normalRestores + 1 end,
        RefreshForeverNativeBagPlacement = function() normalRestores = normalRestores + 1 end,
        PlacePanelOnMainhand = function() normalRestores = normalRestores + 1 end,
    },
    CanvasCompatibility = {
        HasWorldMapConfigurationOwner = function() return externalMap end,
        ShouldYieldNativeContainer = function() return false end,
        ShouldYieldFrameToExternalOwner = function() return false end,
    },
    CanvasMapPresentation = {IsNativeGamepadOwned = function() return false end},
    HasCustomBagAddon = function() return replacementBags end,
    ForeverPersistence = {SaveProfileSnapshot = function() snapshots = snapshots + 1 end},
}
for _, file in ipairs({"WorkspaceRegions", "WorkspaceZones", "WorkspaceProfiles", "CanvasFrameState", "CanvasPersistence"}) do
    assert(loadfile("Core/" .. file .. ".lua"))("Offhand", addon)
end

local function Native(name, width, height)
    local frame = {scale = 1, shown = true, width = width, height = height, writes = 0,
        point = {"TOPLEFT", UIParent, "BOTTOMLEFT", 20, 750}}
    function frame:GetName() return name end
    function frame:IsShown() return self.shown end
    function frame:GetScale() return self.scale end
    function frame:GetEffectiveScale() return self.scale end
    function frame:GetWidth() return self.width end
    function frame:GetHeight() return self.height end
    function frame:GetNumPoints() return self.point and 1 or 0 end
    function frame:GetPoint() return unpack(self.point or {}) end
    function frame:ClearAllPoints() assert(not combat); self.point = nil end
    function frame:SetPoint(...)
        assert(not combat and addon.CanvasFrameState.IsRestoring(self))
        self.writes = self.writes + 1
        if self.rejectNext then self.rejectNext = false; return end
        self.point = {...}
    end
    function frame:SetScale(value) assert(not combat); self.scale = value end
    return frame
end

WorldMapFrame = Native("WorldMapFrame", 700, 450)
ContainerFrameCombinedBags = Native("ContainerFrameCombinedBags", 300, 380)
CharacterFrame = Native("CharacterFrame", 360, 420)
local zones, db = addon.WorkspaceZones, addon.db
assert(addon.WorkspaceProfiles:Create("Zones"))
local _, zonedProfile = addon.WorkspaceProfiles:List()
manual = db.savedWorkspacePositions.WorldMapFrame
assert(zones:GetInset(zones:Default()) == 6)
local layout = zones:Copy({top = 50, left = 50, 1, 2, 3})
assert(zones:GetInset(layout) == 12)
layout.nodes.A.percent, layout.nodes.AR.percent = 45, 44
assert(zones:Apply(layout))
assert(snapshots == 1 and db.savedWorkspacePositions.WorldMapFrame == manual)
assert(ContainerFrameCombinedBags.point[4] == 1212 and CharacterFrame.point[4] == 1652)
assert(ContainerFrameCombinedBags.point[5] == 728)
local mapScale = WorldMapFrame.scale
assert(mapScale > 1 and WorldMapFrame.point[4] * mapScale == 1212)

assert(zones:Swap(2, 3))
assert(db.workspaceZones.nodes.A.percent == 45 and db.workspaceZones.nodes.AR.percent == 44)
assert(CharacterFrame.point[4] == 1212 and ContainerFrameCombinedBags.point[4] == 1652)
assert(CharacterFrame.point[5] == 728 and ContainerFrameCombinedBags.point[5] == 728)
assert(WorldMapFrame.writes == 1, "Swapping other zones must leave the map anchor alone")

CharacterFrame.shown = false
assert(zones:Swap(2, 3))
assert(CharacterFrame.writes == 2, "A swap must not move or show a closed panel")
CharacterFrame.shown = true
assert(zones:Restore(CharacterFrame, CharacterFrame:GetName()))
assert(CharacterFrame.point[4] == 1652)

local legacy = {top = 45, left = 44, 1, 2, 3}
assert(zones:Copy(legacy).nodes.AR.percent == 44)
local expanded = zones:Copy(db.workspaceZones)
assert(zones:Split(expanded,"ARL","y") and zones:Valid(expanded))
expanded.nodes.ARLR = "PlayerSpellsFrame"
assert(#zones:Leaves(expanded) == 4 and zones:Valid(expanded))
local six = zones:Copy(expanded)
assert(zones:Split(six,"ARR","x") and zones:Split(six,"ARRR","y"))
assert(#zones:Leaves(six)==6 and zones:Valid(six) and not zones:Split(six,"AL","x"))
expanded.nodes.ARLR = false
assert(zones:Remove(expanded,"ARLR") and zones:Assigned(expanded,"ContainerFrameCombinedBags") == "ARL")
expanded.nodes.unknown = false
assert(not zones:Valid(expanded), "Orphaned nodes cannot persist")
local previous = db.workspaceZones
WorldMapFrame.width = 900
local ok, reason = zones:Swap(1, 2)
assert(not ok and reason == "WORKSPACE_ZONES_TOO_SMALL" and db.workspaceZones == previous)
WorldMapFrame.width = 700
CharacterFrame.rejectNext = true
local bagX, charX = ContainerFrameCombinedBags.point[4], CharacterFrame.point[4]
assert(not zones:Swap(2, 3) and db.workspaceZones == previous)
assert(ContainerFrameCombinedBags.point[4] == bagX and CharacterFrame.point[4] == charX,
    "A rejected anchor must roll back both visible panels")

combat = true
assert(not zones:Apply(zones:Default()) and not zones:Swap(2, 3) and not zones:Disable())
assert(not zones:Restore(CharacterFrame, CharacterFrame:GetName()) and db.workspaceZones == previous)
combat, externalMap = false, true
assert(not zones:Apply(layout) and db.workspaceZones == previous)
externalMap, replacementBags = false, true
assert(not zones:Apply(layout) and db.workspaceZones == previous)
replacementBags = false
metrics.isSpanned = false
assert(not zones:Restore(CharacterFrame, CharacterFrame:GetName()) and db.workspaceZones == previous)
metrics.isSpanned = true
assert(not zones:Valid({top = 50, left = 50, 1, 1, 2}))
assert(not zones:Valid({top = 0/0, left = 50, 1, 2, 3}))

assert(addon.WorkspaceProfiles:Activate("default"))
assert(not zones:Layout())
assert(addon.WorkspaceProfiles:Activate(zonedProfile))
assert(zones:Layout().nodes.AR.percent == 44 and zones:Layout().nodes.ARL == "ContainerFrameCombinedBags")
normalRestores = 0
assert(zones:Disable() and not zones:Layout() and normalRestores == 3)
assert(db.savedWorkspacePositions.WorldMapFrame.x == 1300 and snapshots == 4)
print("workspace-zones: fit, resize, swaps, rollback, combat, ownership and profile checks passed")

-- Explicit OpenMap leasing. It may restore its own saved anchor on release.
local held = false
local holdRequests, releaseRequests = 0, 0
function WorldMapFrame:IsMaximized() return self.maximized or false end
addon.CanvasCompatibility.GetWorldMapExternalOwner = function() return "OpenMap" end
addon.CanvasCompatibility.HasWorldMapConfigurationOwner = function() return true end
local mapNamespace = {Recovery={}, Contract={
        GetOpenMapWindowModule=function() return not held and {} or nil end,
        GetOpenMapWorldMapModule=function() return {} end,
}}
addon.API = {BRIDGE_CONTRACT=1, GetBridgeNamespace=function() return mapNamespace end}
assert(loadfile("Bridges/OpenMap/Map.lua"))("Offhand", addon)
local blockCharacter = true
addon.Bridges = {
    IsExternallyMoving=function() return false end,
    HasRole=function(_, role) return role=="character.blocksZones" and blockCharacter end,
    CallMap=function(_, owner, method, ...)
        assert(owner=="OpenMap" and method=="GetWorkspaceDock")
        return mapNamespace.Provider[method](mapNamespace.Provider, ...)
    end,
}
OpenMapAPI = {major=1,version=6,IsWindowHeld=function() return held end}
function OpenMapAPI.HoldWindow(who, on)
    assert(who == "Offhand.WorkspaceZones" and not combat)
    held = on
    if on then holdRequests=holdRequests+1 else releaseRequests=releaseRequests+1 end
end
local original = WorldMapFrame.point
assert(not zones:CanPlace(CharacterFrame,"CharacterFrame"), "Yield to the replacement Character window")
blockCharacter = false
held = true
assert(not zones:Apply(layout) and holdRequests == 0, "Yield to a different OpenMap holder")
held = false
assert(zones:Apply(layout) and holdRequests == 1)
zones:ObserveExternalMap(WorldMapFrame,true,false)
assert(holdRequests == 1)
local inputReserved = true
addon.IsBlizzardInputReserved = function() return inputReserved end
local dockedMap = WorldMapFrame.point
zones:ObserveExternalMap(WorldMapFrame,true,false)
assert(held and releaseRequests == 0 and WorldMapFrame.point == dockedMap,
    "Taxi input reservation must not release or reposition a docked map")
inputReserved = false
zones:ObserveExternalMap(WorldMapFrame,true,false)
assert(held and holdRequests == 1 and WorldMapFrame.point == dockedMap)
addon.IsBlizzardInputReserved = nil
combat = true
zones:ObserveExternalMap(WorldMapFrame,false,false)
assert(held and releaseRequests == 0)
combat = false
zones:ObserveExternalMap(WorldMapFrame,false,false)
assert(not held and releaseRequests == 1 and WorldMapFrame.point[4] == original[4])
-- A restored map can begin on Mainhand in a native slot. Observe only
-- the committed zone and check ownership again after the native hide/show.
do
    local prepared, confirmed, result = 0, 0, false
    db.independentWorkspacePanels = true
    function addon.Canvas:PrepareExternalMapDock(frame)
        assert(frame == WorldMapFrame and not held)
        prepared = prepared + 1
        if result == "other" then held = true end
        if result == "closed" then frame.shown = false end
        return result
    end
    function addon.Canvas:ConfirmExternalMapDock(frame)
        assert(frame == WorldMapFrame and held and frame:IsShown())
        confirmed = confirmed + 1
    end
    local function observe() zones:ObserveExternalMap(WorldMapFrame,true,false) end
    observe()
    assert(not held and prepared==1 and confirmed==0, "deferred slot release must not acquire a hold")
    result="closed"
    observe()
    assert(not held and not WorldMapFrame.shown and confirmed==0, "do not reopen a closed map")
    WorldMapFrame.shown=true
    result="other"
    observe()
    assert(held and holdRequests==1 and confirmed==0, "another owner acquired the map during slot release")
    held=false
    result=true
    observe()
    observe()
    assert(held and prepared==4 and confirmed==1 and holdRequests==2, "detach once before the first hold")
    zones:ReleaseMap()
    db.persistentWorkspacePanels=false
    observe()
    assert(held and prepared==4 and confirmed==1, "respect disabled Escape protection")
    zones:ReleaseMap()
    db.persistentWorkspacePanels,db.independentWorkspacePanels=nil,nil
    addon.Canvas.PrepareExternalMapDock,addon.Canvas.ConfirmExternalMapDock=nil,nil
end
-- An assigned OpenMap uses zone scale settings while its vendor hold is active.
assert(loadfile("Core/MapScale.lua"))("Offhand", addon)
function addon.Bridges:GetRoleEntry() end
function addon.Bridges:CallMap(_, method, ...)
    local provider = mapNamespace.Provider
    assert(method == "GetWorkspaceDock" or method == "GetScaleRange",
        "Zoned scaling must never call the vendor settings writer")
    return provider[method](provider, ...)
end
assert(zones:Apply(layout) and held)
local scale = addon.MapScale:GetState()
assert(scale.available and scale.zone and scale.autoFit and scale.max > .8)
assert(addon.MapScale:Set(.8) and math.abs(WorldMapFrame.scale - .8) < .001)
assert(zones:Copy(db.workspaceZones).mapScale == .8 and not addon.MapScale:GetState().autoFit)
local draft = zones:Copy(db.workspaceZones)
local source = zones:Assigned(draft, "WorldMapFrame")
assert(zones:SwapDraft(draft, source, "ARR"))
assert(draft.nodes.ARR == "WorldMapFrame" and db.workspaceZones.nodes.ARR ~= "WorldMapFrame")
assert(addon.MapScale:Set("AUTO") and addon.MapScale:GetState().autoFit)
combat = true
assert(not addon.MapScale:GetState().available and not addon.MapScale:Set(.8))
combat = false
assert(zones:Disable() and not held)
print("workspace-zones: shared layout migration, OpenMap holds and docked scale passed")

-- Baganator can reopen with its vendor anchor or a mixed-corner workspace anchor.
addon.CanvasCompatibility.GetWorldMapExternalOwner = function() end
addon.CanvasCompatibility.HasWorldMapConfigurationOwner = function() return false end
local owners = {"Baganator"}
addon.CanvasCompatibility.GetActiveBagOwners = function() return owners end
addon.HasCustomBagAddon = function() return true end
BaganatorBackpack = Native("BaganatorBackpack",300,380)
BaganatorBackpack.point = {"TOPRIGHT",UIParent,"TOPRIGHT",-20,-80}
local vendorFrame = BaganatorBackpack
local updates = 0
local bagProvider = {id="Baganator"}
function addon.Bridges:GetBagProviders() return {bagProvider} end
function addon.Bridges:CallBagProvider(entry, method, frame, point)
    assert(entry==bagProvider)
    if method=="GetWorkspaceZoneBackpack" then return true, vendorFrame end
    assert(method=="PlaceWorkspaceZoneBackpack" and point[1]==frame.point[1] and point[3]==frame.point[3])
    frame.point=point
    updates=updates+1
    return true, true
end
addon.API = {
    GetOptionsWindowHelpers = function()
        return {
            CanLayoutAddonOptions=function() return true end,
            ReadWindowPoint=function(frame) return frame.point end,
            FrameBounds=function(frame)
                if frame.point[1]=="TOPLEFT" then
                    return frame.point[4],frame.point[4]+frame.width,frame.point[5]
                end
                return 2200+frame.point[4]-frame.width,2200+frame.point[4],1280+frame.point[5]
            end,
        }
    end,
}
owners[2]="AnotherBagAddon"
assert(not zones:Apply(layout) and updates==0, "Yield when two providers claim the bag")
owners[2]=nil
assert(zones:Apply(layout) and zones:IsExternalBackpackZoned(BaganatorBackpack))
assert(updates==1 and BaganatorBackpack.point[4]~= -20)
assert(zones:RestoreExternalBackpack(BaganatorBackpack) and updates==1, "An already docked backpack stays in place")
owners[2]="AnotherBagAddon"
zones:Refresh()
assert(BaganatorBackpack.point[4]==-20, "Release temporary placement when a competing bag owner becomes active")
owners[2]=nil
assert(zones:RestoreExternalBackpack(BaganatorBackpack) and BaganatorBackpack.point[4]~=-20)
assert(zones:Disable() and BaganatorBackpack.point[4]==-20, "Restore the vendor's original point on release")

local savedBagPoint = {"TOPLEFT",UIParent,"BOTTOMLEFT",1700,760}
BaganatorBackpack.point = savedBagPoint
assert(zones:Apply(layout), "A restored mixed-corner backpack can enter its zone")
local docked = BaganatorBackpack.point
assert(docked[1]=="TOPLEFT" and docked[3]=="BOTTOMLEFT" and docked[4]~=savedBagPoint[4])
BaganatorBackpack.shown = false
BaganatorBackpack.point = savedBagPoint
BaganatorBackpack.shown = true
assert(zones:RestoreExternalBackpack(BaganatorBackpack) and BaganatorBackpack.point[4]==docked[4],
    "Reopening a backpack with its ordinary anchor redocks it")
assert(zones:Disable() and BaganatorBackpack.point[4]==savedBagPoint[4]
    and BaganatorBackpack.point[5]==savedBagPoint[5], "Disabling zones returns the ordinary position")
BaganatorBackpack.height = 646
local applied, err, panel = zones:Apply(layout)
assert(not applied and err == "WORKSPACE_ZONES_TOO_SMALL" and panel == "ContainerFrameCombinedBags")
local tight = zones:Copy(layout)
tight.inset = 4
assert(zones:Apply(tight) and zones:Layout().inset == 4)
assert(BaganatorBackpack.point[4] == 1204 and BaganatorBackpack.point[5] == 736 and BaganatorBackpack.scale == 1)
assert(zones:Copy(zones:Layout()).inset == 4)
tight.inset = 0
assert(zones:Apply(tight) and zones:Layout().inset == 0)
assert(BaganatorBackpack.point[4] == 1200 and BaganatorBackpack.point[5] == 740)
tight.inset = zones.maxInset + 1
assert(not zones:Apply(tight) and zones:Layout().inset == 0)
assert(zones:Disable() and BaganatorBackpack.point[4] == savedBagPoint[4])
print("workspace-zones: Baganator ownership, reopen and both anchor types passed")

do
    local split = {isSpanned=true, workspaceLeft=0, workspaceBottom=0, workspaceRight=1571, workspaceTop=1768}
    local plan = {inset=1,mapScale="AUTO",nodes={A={axis="x",percent=77},AL="WorldMapFrame",
        AR={axis="y",percent=55}, ARL="ContainerFrameCombinedBags", ARR="PrimaryChatWindow"}}
    local oldWidth = BaganatorBackpack.width
    BaganatorBackpack.width=436
    local function check(expected)
        local map=assert(zones:GetTarget(WorldMapFrame,"WorldMapFrame",split,plan))
        local bag=assert(zones:GetTarget(BaganatorBackpack,"ContainerFrameCombinedBags",split,plan))
        assert(math.abs(bag.x-expected)<.01 and plan.nodes.A.percent==77)
        assert((map.x + WorldMapFrame.width)*map.scale <= bag.x-1.99)
    end
    check(1134)
    split.workspaceRight=1950
    check(1502.5)
    split.workspaceRight=1571
    plan.nodes={A={axis="x",percent=23},AL="ContainerFrameCombinedBags",AR="WorldMapFrame"}
    local mirrored=assert(zones:GetTarget(WorldMapFrame,"WorldMapFrame",split,plan))
    assert(math.abs(mirrored.x*mirrored.scale-439)<.01 and plan.nodes.A.percent==23)
    split.workspaceRight=470
    assert(not zones:GetTarget(BaganatorBackpack,"ContainerFrameCombinedBags",split,plan),
        "Do not take space below the map minimum")
    BaganatorBackpack.width=oldWidth
end
assert(loadfile("UI/Themes.lua"))("Offhand", addon)
BaganatorBackpack.height = 380
db.theme = "CLASSIC"
local bordered = zones:Copy(layout)
bordered.inset = 1
local leaves, dividers = zones:Bounds(bordered, metrics)
assert(leaves[1][1] == 1211 and leaves[1][4] == 1268 and leaves[3][3] == 2188 and leaves[3][2] == 91)
assert(zones:Apply(bordered))
local scale = WorldMapFrame.scale
local mapLeft, mapTop = WorldMapFrame.point[4] * scale, WorldMapFrame.point[5] * scale
assert(math.abs(mapLeft - leaves[1][1] - 1) < .01 and math.abs(mapTop - leaves[1][4] + 1) < .01)
assert(mapLeft + WorldMapFrame.width * scale <= leaves[1][3] - 1 + .01
    and mapTop - WorldMapFrame.height * scale >= leaves[1][2] + 1 - .01,
    "The auto-fit map must stay inside its zone even at minimum spacing")
assert(math.abs(BaganatorBackpack.point[4] - (leaves[2][1] + 1)) < .01
    and math.abs(BaganatorBackpack.point[5] - (dividers[1].at - 1)) < .01,
    "Window placement and editor bounds must leave the same space inside the themed border")

metrics.primaryWorkspaceRegion = "right"
metrics.workspaceRegions = {{id = "right", x = 1200, y = 80, width = 1000, height = 1200}}
assert(addon.Themes:SetRegionTheme("right", "OBSIDIAN"))
local thin = zones:Bounds(bordered, metrics)
assert(thin[1][1] == 1201 and thin[1][4] == 1279 and thin[3][3] == 2199 and thin[3][2] == 81)
assert(math.abs(BaganatorBackpack.point[4] - 1202) < .01
    and math.abs(BaganatorBackpack.point[5] - (thin[2][4] - 1)) < .01,
    "Changing the active workspace theme repositions the zoned backpack")

-- Spacing 1, 77/55 layout. Measurements and anchors are in UIParent units.
assert(zones:Disable())
metrics.workspaceRegions[1].width, metrics.workspaceRegions[1].height = 1950,1097
metrics.workspaceRegions[1].x, metrics.workspaceRegions[1].y = 0,0
metrics.workspaceLeft,metrics.workspaceBottom,metrics.workspaceRight,metrics.workspaceTop=0,0,1950,1097
metrics.workspaceWidth,metrics.workspaceHeight=1950,1097
metrics.physicalWidth,metrics.physicalHeight,metrics.screenWidth,metrics.screenHeight=5120,1440,3900,1097
WorldMapFrame.width,WorldMapFrame.height=1460,1050
BaganatorBackpack.width,BaganatorBackpack.height=432,561
addon.CanvasCompatibility.GetWorldMapExternalOwner=function() return "OpenMap" end
addon.CanvasCompatibility.HasWorldMapConfigurationOwner=function() return true end
local chat=Native("Chat",440,402)
local provider={}
function provider:GetWindow() return chat end
function provider:FitScale(frame,w,h,ratio)
    local s=math.min(1,w*frame.scale/ratio,h*frame.scale/ratio)
    if s>=.75 then return s end
end
function provider:Matches(frame,x,y,s) return frame.left==x and frame.top==y and frame.scale==s end
function provider:Place(frame,x,y,s) frame.left,frame.top,frame.scale=x,y,s; return true end
function provider:Release() return true end
function addon.Bridges:FirstRoleOwner(role) if role=="chat.workspaceZone" then return "chat" end end
addon.API.GetBridgeNamespace=function() return {WorkspaceZone=provider} end
local bag,map,primary="ContainerFrameCombinedBags","WorldMapFrame","PrimaryChatWindow"
local plan={inset=1,mapScale="AUTO",gridMode="all",showGrid=true,snapGrid=true,gridSize=16,
    nodes={A={axis="x",percent=77},AL=map,AR={axis="y",percent=55},ARL=bag,ARR=primary}}
assert(zones:Align(plan,bag,0,1) and zones:Align(plan,map,.5,1) and zones:Align(plan,primary,1,0))
assert(zones:Apply(plan) and held)
local function Near(a,b) assert(math.abs(a-b)<.002,a.." ~= "..b) end
local function Verify()
    local boxes=zones:Bounds(zones:Layout(),metrics)
    local target=assert(zones:GetTarget(WorldMapFrame,map,metrics))
    Near(WorldMapFrame.point[4]*WorldMapFrame.scale,target.left)
    Near(WorldMapFrame.point[5]*WorldMapFrame.scale,target.top)
    Near(target.top-target.height,boxes[1][2]+1)
    assert(target.left>=boxes[1][1]+.99 and target.left+target.width<=boxes[1][3]-.99)
    Near(BaganatorBackpack.point[4],boxes[2][1]+1)
    Near(BaganatorBackpack.point[5]-BaganatorBackpack.height,boxes[2][2]+1)
    Near(chat.left+chat.width*chat.scale,boxes[3][3]-1)
    Near(chat.top,boxes[3][4]-1)
end
Verify()
assert(zones:FitBackpack(plan,metrics))
assert(plan.nodes.AR.percent%1~=0 and zones:Layout().nodes.AR.percent==55)
assert(zones:Apply(plan))
local boxes=zones:Bounds(plan,metrics)
Near(boxes[2][4]-boxes[2][2],BaganatorBackpack.height+2)
Verify()
local split=plan.nodes.AR.percent
BaganatorBackpack.height=510
BaganatorBackpack.point=savedBagPoint
assert(zones:RestoreExternalBackpack(BaganatorBackpack))
assert(zones:Layout().nodes.AR.percent==split)
Verify()
BaganatorBackpack.height=820
assert(not zones:FitBackpack(plan,metrics) and plan.nodes.AR.percent==split,
    "Never steal the chat window's minimum space to fit a taller backpack")
BaganatorBackpack.height=510
local copy=zones:Copy(plan)
assert(zones:SwapDraft(copy,"ARL","ARR") and zones:FitBackpack(copy,metrics))
local swapped=zones:Bounds(copy,metrics)
Near(swapped[3][4]-swapped[3][2],512)
assert(copy.placements[bag].y==1)
copy.placements[bag].x=0/0
assert(not zones:Copy(copy) and plan.placements[bag].x==0)
copy=zones:Copy(plan)
copy.gridSize=0
assert(not zones:Valid(copy))
copy=zones:Copy(plan)
copy.gridMode="unsupported"
assert(not zones:Valid(copy))
copy=zones:Copy(plan)
local rect=zones:GetTarget(WorldMapFrame,map,metrics)
assert(rect.freeX<.001)
zones:Offset(copy,rect,5000,-1000)
assert(copy.placements[map].x==.5 and copy.placements[map].y==0)
assert(zones:Layout().placements[map].y==1)
assert(addon.WorkspaceProfiles:Save())
assert(addon.WorkspaceProfiles:Activate("default",true))
assert(addon.WorkspaceProfiles:Activate(zonedProfile,true))
local persisted=zones:Layout()
assert(persisted and persisted.nodes.AR.percent==split and persisted.placements[map].y==1)
assert(persisted.snapGrid and persisted.showGrid and persisted.gridSize==16 and persisted.gridMode=="all")
local crossed, drift = {}, 0
local helpers=addon.API.GetOptionsWindowHelpers()
local anchorBounds=helpers.FrameBounds
helpers.FrameBounds=function(frame)
    if frame==WorldMapFrame then
        local left=frame.point[4]*frame.scale+drift
        local top=frame.point[5]*frame.scale
        return left,left+frame.width*frame.scale,top,top-frame.height*frame.scale
    elseif frame==chat then
        return frame.left,frame.left+frame.width*frame.scale,frame.top,frame.top-frame.height*frame.scale
    end
    local left,right,top=anchorBounds(frame)
    return left,right,top,top-frame.height
end
addon.API.GetOptionsWindowHelpers=function() return helpers end
local function Report(name) crossed[#crossed+1]=name end
zones:CheckPlacement(persisted,Report)
assert(#crossed==0)
drift=6
zones:CheckPlacement(plan,Report)
combat=true
zones:CheckPlacement(persisted,Report)
assert(#crossed==0, "Ignore stale callbacks and combat")
combat=false
zones:CheckPlacement(persisted,Report)
assert(#crossed==1 and crossed[1]==map, "Read the actual edges even when the anchor still matches")
-- A display change can move the runtime divider between Apply and the delayed
-- edge check. Preserve the player's split and placement while the column adapts.
drift, crossed = 0, {}
local function RestoreWidth(width)
    metrics.workspaceRegions[1].width,metrics.workspaceRight,metrics.workspaceWidth=width,width,width
    assert(zones:Restore(WorldMapFrame,map,metrics))
    assert(zones:RestoreExternalBackpack(BaganatorBackpack))
    assert(zones:Restore(chat,primary,metrics))
    local bagRect=assert(zones:GetTarget(BaganatorBackpack,bag,metrics))
    local mapRect=assert(zones:GetTarget(WorldMapFrame,map,metrics))
    Near(bagRect.left-(mapRect.left+mapRect.width),2)
    Near(bagRect.top-bagRect.height-chat.top,2)
    assert(persisted.nodes.A.percent==77 and persisted.nodes.AR.percent==split)
    assert(persisted.placements[bag].y==1 and persisted.placements[map].y==1)
    zones:CheckPlacement(persisted,Report)
    assert(#crossed==0,"Check the displayed divider when QA9t widens the backpack column")
    return bagRect.left
end
local narrowX=RestoreWidth(1571)
local wideX=RestoreWidth(1950)
assert(narrowX < 1571*.77 and math.abs(wideX-1950*.77)<2)
Verify()
print("workspace-zones: precise dividers, fit, bounded alignment, three providers and profile restore passed")
