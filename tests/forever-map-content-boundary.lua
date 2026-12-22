-- Native pin acquisition reaches protected mouse-input APIs. These tests verify
-- which operations Offhand initiates, not native taint propagation or safety.
local base=arg[1] or '.'
local combat=false
local pending={}
InCombatLockdown=function() return combat end
C_Timer={After=function(_,fn) pending[#pending+1]=fn end}
UIParent={GetEffectiveScale=function() return 1 end}
local owner, registry
local addon={isForever=true,db={enabled=true,persistentWorkspacePanels=true,
    savedWorkspacePositions={WorldMapFrame={x=20,y=600}}},
    CanvasFrameState={IsEvicting=function() return false end},
    CanvasCompatibility={HasWorldMapConfigurationOwner=function() return false end,
        GetWorldMapExternalOwner=function() return owner end,
        IsExternallyPositionedWorldMap=function() return false end,
        GetWorldMapOwnerFacts=function(name) return registry:GetRoleEntry('map.owner',name) end,
        ShouldYieldWorldMap=function() return owner~=nil end}}
local metrics={isSpanned=true,workspaceLeft=0,workspaceRight=1000,
    workspaceBottom=0,workspaceTop=1000,workspaceWidth=1000,workspaceHeight=1000,
    gameLeft=1000,gameRight=2000,gameBottom=0,gameTop=1000}
addon.Viewport={GetMetrics=function() return metrics end}
registry=dofile(base..'/tests/support/core-bridges.lua').Load(addon,{base..'/Bridges/MoveAny/Bridge.lua'})
local contentCalls=0
local map={}
WorldMapFrame=map
function map:IsShown() return true end
function map:IsForbidden() return false end
function map:GetLeft() return nil end
function map:GetTop() return nil end
function map:GetWidth() return 600 end
function map:GetHeight() return 400 end
function map:GetEffectiveScale() return 1 end
function map:GetMapID() return 1 end
function map:ClearAllPoints() end
function map:SetPoint() end
for _,key in ipairs({'SetMapID','ResetZoom','OnCanvasSizeChanged','RefreshAllDataProviders'}) do
    map[key]=function() contentCalls=contentCalls+1 end
end
MapUtil={GetDisplayableMapForPlayer=function() return 2 end}
local canvas={}
assert(loadfile(base..'/Core/CanvasMapPresentation.lua'))('Offhand',addon)
local presentation=addon.CanvasMapPresentation
local workspace=true
presentation.InstallBehavior(canvas,{IsFrameOnWorkspace=function() return workspace end})
presentation.InstallBootstrap(canvas,{IsWorldMapMaximized=function() return false end,
    WithWorkspace=function(m) return m end})
local function flush()
    local work=pending;pending={}
    for _,fn in ipairs(work) do fn() end
end
if arg[2]~='bootstrap' then
    assert(canvas:RefocusPersistentWorldMap()==false and contentCalls==0,
        'Forever must not initiate protected map content rebuilds through SetMapID/ResetZoom')
    canvas:RequestPersistentWorldMapRefocus()
    assert(#pending==0,'Forever must not schedule addon-driven content refocusing')
    local player, displayed, opened = 1455, 1455, 0
    local visible = true
    function map:IsVisible() return visible end
    function map:IsMaximized() return false end
    function map:GetMapID() return displayed end
    IsInInstance=function() return false end
    C_Map={
        GetBestMapForUnit=function() return player end,
        OpenWorldMap=function(id) opened=opened+1; displayed=id end,
    }
    canvas:ResetForeverMapZone(true)
    canvas:RequestPersistentWorldMapRefocus(true)
    flush() -- player map id becomes available after the first zone event
    player=1426
    flush()
    assert(opened==1 and displayed==1426 and contentCalls==0)
    canvas:RequestPersistentWorldMapRefocus(true)
    flush(); flush()
    assert(opened==1,'same-map notifications must leave the map alone')
    displayed=999; player=1455
    canvas:RequestPersistentWorldMapRefocus(true)
    flush()
    assert(opened==1 and displayed==999,'respect a different map selected by the player')
    displayed=1455; player=1426; visible=false
    canvas:RequestPersistentWorldMapRefocus(true)
    flush()
    assert(opened==1,'never open a hidden map')
    visible=true; displayed=1426; player=1455; owner='OpenMap'
    canvas:RequestPersistentWorldMapRefocus(true)
    flush()
    assert(opened==1,'yield to another map owner')
    owner=nil; displayed=1455; player=1426
    canvas:RequestPersistentWorldMapRefocus(true)
    canvas:ResetForeverMapZone(false)
    flush()
    assert(opened==1,'discard requests pending at combat entry or a loading screen')
    -- Keep the same map visible for the whole trip. Only OpenWorldMap
    -- changes the displayed ID during a normal crossing.
    local kind, maximized = "none", false
    IsInInstance=function() return kind~="none",kind end
    function map:IsMaximized() return maximized end
    local function enter(where,id)
        kind,player=where,id
        canvas:ResetForeverMapZone(true,"PLAYER_ENTERING_WORLD")
    end
    local function leave()
        canvas:ResetForeverMapZone(false,"PLAYER_LEAVING_WORLD")
    end
    local function start(where,id)
        enter(where,id)
        displayed=id
        flush();flush()
    end
    local function port(where,id)
        leave()
        enter(where,id)
    end
    local function checkMove(before,id,why)
        flush();flush()
        assert(opened==before+1 and displayed==id and contentCalls==0,why)
    end
    start("none",1453)
    for trip=1,2 do
        local before=opened
        port("pvp",1460)
        if trip==2 then canvas:RequestPersistentWorldMapRefocus(true) end
        checkMove(before,1460,"Stormwind must switch to Warsong Gulch on entry")
        port("none",1453)
        checkMove(before+1,1453,"return the same open map to Stormwind")
    end

    -- GetBestMapForUnit and IsInInstance may settle on different updates.
    local before=opened
    port("pvp",1453)
    flush()
    player=1460
    checkMove(before,1460,"retry the stale city ID on battleground entry")
    port("pvp",1453)
    flush()
    kind="none"
    checkMove(before+1,1453,"retry a stale instance type on exit")
    port("none",1460)
    flush()
    kind="pvp"
    checkMove(before+2,1460,"retry a late instance type on entry")
    port("none",1460)
    flush()
    player=1453
    checkMove(before+3,1453,"retry a stale battleground ID after a loading screen")

    -- Combat may begin either side of the loading screen. Never navigate
    -- during combat or apply a cancelled timer a second time.
    before=opened
    port("pvp",1460)
    combat=true
    canvas:ResetForeverMapZone(false)
    flush()
    assert(opened==before,"combat must cancel a pending entry refresh")
    combat=false
    canvas:ResetForeverMapZone(true)
    checkMove(before,1460,"resume entry after combat")
    combat=true
    canvas:ResetForeverMapZone(false)
    port("none",nil)
    flush()
    assert(opened==before+1,"do not navigate during combat")
    combat=false
    canvas:ResetForeverMapZone(true)
    canvas:RequestPersistentWorldMapRefocus(true)
    flush()
    player=1453
    checkMove(before+1,1453,"resume exit after combat and late player map data")

    before=opened
    port("none",1426)
    flush();flush()
    assert(opened==before and displayed==1453,"ordinary loading screens must not follow")
    start("pvp",1460)
    port("none",1453)
    combat=true
    canvas:ResetForeverMapZone(false)
    flush()
    assert(opened==before,"combat must cancel a pending exit refresh")
    combat=false
    canvas:ResetForeverMapZone(true)
    checkMove(before,1453,"resume pending battleground exit once after combat")

    -- A combat reset before leaving must retain the city as the source.
    before=opened
    combat=true
    canvas:ResetForeverMapZone(false)
    port("pvp",1460)
    flush()
    assert(opened==before and displayed==1453)
    combat=false
    canvas:ResetForeverMapZone(true)
    checkMove(before,1460,"enter after combat started before the port")
    port("none",1453)
    checkMove(before+1,1453,"exit after a combat-delayed entry")

    local function checkYield(case, entering)
        if entering then start("none",1453) else start("pvp",1460) end
        local count=opened
        local destination=entering and 1460 or 1453
        port(case=="instance" and "party" or (entering and "pvp" or "none"),destination)
        if case=="alreadyUpdated" then displayed=destination end
        if case=="browse" then displayed=1426 end
        if case=="hidden" then visible=false end
        if case=="maximized" then maximized=true end
        if case=="owner" then owner="OpenMap" end
        if case=="unspanned" then metrics.isSpanned=false end
        if case=="disabled" then addon.db.enabled=false end
        if case=="nonpersistent" then addon.db.persistentWorkspacePanels=false end
        if case=="secondLoad" then leave(); enter("none",1426) end
        if case=="logout" then canvas:ResetForeverMapZone(false,"PLAYER_LOGOUT") end
        if case=="gamepad" then canvas.CanManagePanelsFromAddon=function() return false end end
        if case=="forbidden" then map.IsForbidden=function() return true end end
        if case=="mainhand" then workspace=false end
        local hasRole=registry.HasRole
        if case=="camera" then registry.HasRole=function(_,role) return role=="map.cameraOwner" end end
        if case=="fade" then addon.CanvasCompatibility.GetWorldMapFadeAddon=function() return "MapUtils" end end
        flush();flush()
        assert(opened==count and contentCalls==0, (entering and "entry" or "exit").." must yield to "..case)
        visible,maximized,owner,workspace=true,false,nil,true
        metrics.isSpanned,addon.db.enabled,addon.db.persistentWorkspacePanels=true,true,true
        canvas.CanManagePanelsFromAddon=nil
        map.IsForbidden=function() return false end
        registry.HasRole=hasRole
        addon.CanvasCompatibility.GetWorldMapFadeAddon=nil
    end
    for _,case in ipairs({"alreadyUpdated","browse","hidden","maximized","owner","unspanned","disabled",
            "nonpersistent","instance","secondLoad","logout","gamepad","forbidden","mainhand","camera","fade"}) do
        checkYield(case,true)
        checkYield(case,false)
    end

    -- Leave the city map open as in the 71542 report. Emulate the delayed
    -- layout, parent visibility and independently settling instance reads.
    local function settle()
        for i=1,10 do if #pending==0 then return end; flush() end
        assert(#pending==0,"follow must stop polling")
    end
    local function city()
        canvas:ResetForeverMapZone(false,"PLAYER_LOGOUT")
        start("none",1453)
        settle()
        return opened
    end
    canvas:ResetForeverMapZone(false,"PLAYER_LOGOUT")
    local instanceInfo=IsInInstance
    IsInInstance=function() return nil,nil end
    enter("none",1453)
    displayed=1453
    IsInInstance=instanceInfo
    settle()
    before=opened
    port("pvp",1460)
    checkMove(before,1460,"learn a late initial instance type without losing the player ID")
    before=city()
    port("pvp",1460)
    workspace=false
    flush()
    assert(opened==before)
    workspace=true
    canvas:RequestPersistentWorldMapRefocus() -- after RestorePersistentFrames
    checkMove(before,1460,"do not consume entry before layout restores the workspace")
    port("none",1453)
    visible=false
    flush()
    assert(opened==before+1)
    visible=true
    checkMove(before+1,1453,"a shown map can have a hidden parent during loading")

    before=city()
    port("none",1453)
    flush();flush()
    kind,player="pvp",1460
    canvas:RequestPersistentWorldMapRefocus(true)
    checkMove(before,1460,"zone events can arrive after both early reads were stale")
    enter("none",1453)
    enter("none",1453)
    checkMove(before+1,1453,"entry without a matching leave must preserve the last player zone")
    kind,player="pvp",1460
    canvas:RequestPersistentWorldMapRefocus(true)
    checkMove(before+2,1460,"a confirmed battleground crossing can arrive via a zone event alone")
    settle()

    before=city()
    port("none",1460)
    flush();flush()
    kind="pvp"
    checkMove(before,1460,"wait for the instance type beyond the second sample")
    port("none",1460)
    flush();flush()
    player=1453
    checkMove(before+1,1453,"wait for a new player map ID beyond the second sample")

    -- Do not pair a stale city ID with the new instance type on timeout.
    before=city()
    port("pvp",1453)
    settle()
    assert(opened==before)
    player=1460
    canvas:RequestPersistentWorldMapRefocus(true)
    checkMove(before,1460,"a late zone event must still recognize a real crossing")
    before=city()
    port("pvp",1460)
    local getMetrics=addon.Viewport.GetMetrics
    addon.Viewport.GetMetrics=function() return nil end
    flush()
    addon.Viewport.GetMetrics=getMetrics
    checkMove(before,1460,"wait for the first usable viewport")
    before=city()
    port("pvp",1453)
    displayed=1426
    flush()
    displayed,player=1453,1460
    settle()
    assert(opened==before,"browsing while the player ID is stale cancels the transfer")

    for _,reason in ipairs({"browse","closed","owner","secondLoad","logout","disabled","gamepad"}) do
        before=city()
        port("pvp",1460)
        visible=false
        flush()
        visible=true
        if reason=="browse" then displayed=1426 end
        if reason=="closed" then map.IsShown=function() return false end end
        if reason=="owner" then owner="OpenMap" end
        if reason=="secondLoad" then port("none",1426) end
        if reason=="logout" then canvas:ResetForeverMapZone(false,"PLAYER_LOGOUT") end
        if reason=="disabled" then addon.db.enabled=false end
        if reason=="gamepad" then canvas.CanManagePanelsFromAddon=function() return false end end
        flush()
        displayed,owner,addon.db.enabled,canvas.CanManagePanelsFromAddon=1453,nil,true,nil
        map.IsShown=function() return true end
        settle()
        assert(opened==before,"cancel a delayed crossing on "..reason)
    end

    -- A native request is not proof that the map changed. A delayed response
    -- needs no second request, a silent no-op gets one bounded retry.
    local native=C_Map.OpenWorldMap
    C_Map.OpenWorldMap=function() opened=opened+1 end
    before=city()
    port("pvp",1460)
    flush()
    assert(opened==before+1)
    displayed=1460
    settle()
    assert(opened==before+1,"allow an asynchronous native response")
    before=city()
    port("pvp",1460)
    settle()
    assert(opened==before+2 and displayed==1453,"limit unanswered native requests")
    local trace=canvas:DescribeForeverMapFollow()
    assert(trace:find("world/1453",1,true) and trace:find("pvp/1460",1,true)
        and trace:find("unchanged",1,true) and trace:find("requests=2",1,true),trace)
    canvas:RequestPersistentWorldMapRefocus(true)
    settle()
    assert(opened==before+2 and canvas:DescribeForeverMapFollow()==trace,"retain the result across subzone events")
    before=city()
    port("pvp",1460)
    flush()
    displayed=1426
    settle()
    assert(opened==before+1 and displayed==1426,"do not retry over browsing")
    C_Map.OpenWorldMap=native
    before=city()
    port("pvp",1460)
    C_Map.OpenWorldMap=function() opened=opened+1; error("restricted") end
    settle()
    assert(opened==before+1 and canvas:DescribeForeverMapFollow():find("request-error",1,true),
        "never repeat an explicitly rejected request")
    C_Map.OpenWorldMap=native
    before=city()
    port("pvp",1460)
    settle()
    assert(opened==before+1 and canvas:DescribeForeverMapFollow():find("confirmed",1,true))
    function map:GetMapID() return 1 end
end
owner='MoveAny'
assert(canvas:RepairYieldedWorldMapAnchor(map),'geometry-only bootstrap must remain available')
flush()
assert(contentCalls==0,'Forever bootstrap must not run native provider/zoom/canvas refreshes')
-- Other clients retain their existing public refresh path.
addon.isForever=false;owner=nil
assert(canvas:RefocusPersistentWorldMap()==true and contentCalls==2)
owner='MoveAny';contentCalls=0
assert(canvas:RepairYieldedWorldMapAnchor(map));flush()
assert(contentCalls==3,'non-Forever bootstrap content refresh must remain available')
contentCalls=0
assert(canvas:RepairYieldedWorldMapAnchor(map));combat=true;flush()
assert(contentCalls==0,'deferred bootstrap must recheck combat before entering native content')
print('PASS: Forever geometry/content isolation and delayed bootstrap combat boundary')
