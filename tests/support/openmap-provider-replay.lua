-- Run from Offhand's root with a reviewed OpenMap addon folder and its version.
-- The provider installs its own placement, sizing and quest-log handlers on
-- these frame doubles. Each replay runs in a fresh Lua 5.1 process.
assert(_VERSION=="Lua 5.1", "the OpenMap replay requires Lua 5.1")
local root, version = arg[1], arg[2]
local widen = arg[3] == "widenForLog"
local expected = {
    ["v0.8.15"] = {api=5, initial=1152, fitted=1152, collapsed=1152},
    ["v0.8.16"] = {api=6, initial=1485, fitted=1181, collapsed=848},
    ["v0.8.17"] = {api=6, initial=1485, fitted=1181, collapsed=848},
    ["v0.8.18"] = {api=7, initial=1485, fitted=1181, collapsed=848},
    ["v0.8.19"] = widen and {api=7, initial=1485, fitted=1181, collapsed=848}
        or {api=7, initial=1152, fitted=1152, collapsed=1152},
}
expected["v0.8.19.1"] = expected["v0.8.19"] -- identical Window.lua
expected["v0.8.19.2"] = expected["v0.8.19"] -- identical Window.lua
local sizes = assert(expected[version], "pass a reviewed OpenMap version")
assert(root, "pass the OpenMap addon folder")

local function noop() end
local function no() return false end
local Frame = {}
Frame.__index = Frame
local function newFrame()
    return setmetatable({shown=false, width=0, height=0, scale=1, scripts={}}, Frame)
end
function Frame:HookScript(event, fn)
    local scripts = self.scripts[event] or {}
    scripts[#scripts+1] = fn
    self.scripts[event] = scripts
end
function Frame:SetScript(event, fn) self.scripts[event] = {fn} end
function Frame:SetShown(shown)
    if self.shown == shown then return end
    self.shown = shown
    for _, fn in ipairs(self.scripts[shown and "OnShow" or "OnHide"] or {}) do fn(self) end
end
function Frame:IsShown() return self.shown end
Frame.IsVisible = Frame.IsShown
Frame.IsForbidden, Frame.IsMaximized = no, no
Frame.EnableMouse, Frame.RegisterForDrag, Frame.SetFrameLevel = noop, noop, noop
function Frame:GetFrameLevel() return 1 end
function Frame:GetFrameStrata() return "MEDIUM" end
Frame.SetFrameStrata = noop
function Frame:GetHeight() return self.height end
function Frame:GetSize() return self.width, self.height end
Frame.SetHitRectInsets, Frame.SetNormalTexture, Frame.SetHighlightTexture, Frame.SetPushedTexture = noop,noop,noop,noop
Frame.SetClampedToScreen, Frame.SetClampRectInsets, Frame.SetTexCoord = noop,noop,noop
function Frame:GetNormalTexture() return self end
Frame.GetHighlightTexture, Frame.GetPushedTexture = Frame.GetNormalTexture, Frame.GetNormalTexture
function Frame:GetWidth() return self.width end
function Frame:SetHeight(height) self.height = height end
function Frame:SetSize(width, height) self.width, self.height = width, height end
function Frame:GetScale() return self.scale end
function Frame:SetScale(scale) self.scale = scale end
function Frame:GetEffectiveScale() return self.scale * UIParent:GetEffectiveScale() end
function Frame:SetPoint(...) self.point = {...} end
function Frame:GetPoint() if self.point then return unpack(self.point) end end
function Frame:AdjustPointsOffset(dx,dy)
    self.point[4],self.point[5]=self.point[4]+dx,self.point[5]+dy
end
function Frame:ClearAllPoints() self.point = nil end
function Frame:GetNumPoints() return self.point and 1 or 0 end
function Frame:GetLeft()
    local point, _, relativePoint, x = self:GetPoint()
    if point=="CENTER" and relativePoint=="CENTER" then
        return UIParent:GetWidth()/self.scale/2+x-self.width/2
    end
    assert(relativePoint == "BOTTOMLEFT", "unmodeled relative anchor")
    if point == "TOP" then return x - self.width/2 end
    assert(point == "TOPLEFT", "unmodeled map anchor")
    return x
end
function Frame:GetRight() return self:GetLeft() + self.width end
function Frame:GetTop()
    if self.point[1]=="CENTER" and self.point[3]=="CENTER" then
        return UIParent:GetHeight()/self.scale/2+self.point[5]+self.height/2
    end
    return self.point[5]
end
function Frame:GetBottom() return self:GetTop() - self.height end

local timers = {}
local function settle()
    local queued = timers
    timers = {}
    for _, fn in ipairs(queued) do fn() end
    assert(#timers == 0, "unexpected repeating timer during placement")
end
InCombatLockdown = no
UIParent = newFrame()
UIParent:SetSize(3282, 2101)
function UIParent:GetEffectiveScale() return .8 end
function UIParent:GetLeft() return 0 end
function UIParent:GetBottom() return 0 end
local map = newFrame()
WorldMapFrame = map
map.QuestLog, map.ScrollContainer = newFrame(), newFrame()
map.UpdateSpacerFrameAnchoring = noop
-- Forever 71139 reports a 330-unit child frame. The window reserves 333
-- units when OpenMap uses Blizzard's questLogWidth.
map.QuestLog:SetSize(330, 1547)
map.questLogWidth = 333
local variableWidth = version == "v0.8.19" or version == "v0.8.19.1" or version == "v0.8.19.2"
local coldProbe = variableWidth or version == "v0.8.18"
map.QuestLog:SetShown(not coldProbe)
map:SetSize(1000, 900)
map:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 15.179, 2078)

local db = {enabled=true, windowScale=1, windowSize={1152,1547}, window={"TOPLEFT","BOTTOMLEFT",15.179,2078}}
if variableWidth then db.widenForLog = widen end
local grips, cursorX, cursorY, down = {}, 0, 0, false
local testGrips = version == "v0.8.19.2"
local module = {db=db, defaults={}, BeginResize=noop, FollowResize=noop, EndResize=noop,
    Skipped=function(feature) return feature == "WindowGrips" and not testGrips end}
local ns = {version=version, L={}, RegisterEvent=noop, Safe={}}
function ns:GetModule(name) assert(name=="worldmap"); return module end
function ns.Safe.Finite(...)
    for _, n in ipairs({...}) do
        if type(n) ~= "number" or n ~= n or math.abs(n) == math.huge then return false end
    end
    return true
end

local vendor
vendor = {
    type=type, next=next, pairs=pairs, ipairs=ipairs, pcall=pcall, setmetatable=setmetatable, math=math,
    UIParent=UIParent, InCombatLockdown=InCombatLockdown,
    GetCursorPosition=function() return cursorX, cursorY end, IsMouseButtonDown=function() return down end,
    CreateFrame=function(kind, _, parent)
        local f = newFrame()
        if kind=="Button" and parent==map then grips[#grips+1]=f end
        return f
    end,
    UpdateUIPanelPositions=noop,
    HideUIPanel=function(f) f:SetShown(false) end, ShowUIPanel=function(f) f:SetShown(true) end,
    C_Timer={After=function(delay, fn) assert(delay==0); timers[#timers+1]=fn end},
    hooksecurefunc=function(obj, name, fn)
        if type(obj)=="string" then obj, name, fn = vendor, obj, name end
        local original = assert(obj[name])
        obj[name] = function(self, ...)
            original(self, ...)
            fn(self, ...)
        end
    end,
}
vendor._G = vendor
local window = assert(loadfile(root .. "/Map/Window.lua"))
setfenv(window, vendor)("OpenMap", ns)
module:SetupWindow(map)
OpenMap, OpenMapAPI, OpenMapDB = ns, {major=1,version=sizes.api}, {worldmap=db}

local metrics = {isSpanned=true, gameLeft=1181.5, gameRight=3282, gameBottom=0, gameTop=1181.5,
    workspaceLeft=0, workspaceRight=1181.5, workspaceBottom=0, workspaceTop=2101}
local addon = {isForever=true, db={enabled=true}, Viewport={GetMetrics=function() return metrics end},
    CanvasCompatibility={GetWorldMapExternalOwner=function() return "OpenMap" end}}
dofile("tests/support/core-bridges.lua").Load(addon, {"Bridges/OpenMap/Contract.lua",
    "Bridges/OpenMap/Recovery.lua", "Bridges/OpenMap/Map.lua", "Bridges/OpenMap/Init.lua"})
local provider = addon.API.GetBridgeNamespace("OpenMap").Provider

map:SetShown(true)
settle()
if coldProbe then
    -- A collapsed pane gives identical dimensions in both modes. Require
    -- recovery on the first request, before any sizing observations.
    local coldSize, coldPoint = db.windowSize, db.window
    assert(map:GetWidth()==1152 and db.windowSize==coldSize and db.window==coldPoint)
    local scaleAvailable = provider:ReadScaleOption() ~= nil
    local recovered = provider:Recover(true)
    print("Cold collapsed " .. version .. " widenForLog=" .. tostring(db.widenForLog)
        .. " scale=" .. tostring(scaleAvailable) .. " recovery=" .. tostring(recovered))
    assert(scaleAvailable and recovered, "cold collapsed window unavailable")
    assert(db.windowSize[1]==1152 and db.windowSize[2]==1547)
    map.QuestLog:SetShown(true)
    settle()
end
assert(map:GetWidth()==sizes.initial and map:GetHeight()==1547, "provider changed how it reads the original saved size")
-- A live preference change in either direction must take effect immediately.
if variableWidth then
    local opts = {}
    module:WindowOptions(opts, noop, function(info,value) db[info[1]]=value end, function() return false end)
    for _, mode in ipairs({not widen,widen}) do
        opts.widenForLog.set({"widenForLog"},mode)
        settle()
        assert(map:GetWidth()==(mode and 1485 or 1152))
        assert(provider:ReadScaleOption() ~= nil, "scale option missing after switching modes")
        local contract = addon.API.GetBridgeNamespace("OpenMap").Contract
        assert(contract.GetConfirmedWidthRule(map,db)==(mode and "body" or "outer"))
        assert(provider:GetOwnerDiagnostics():find(mode and "width=setting-body" or "width=setting-outer",1,true))
        assert(not contract.CanRestoreSnapshotSize(db,{version=version,widthRule=mode and "outer" or "body"}))
    end
end
assert(provider:Recover(true), "explicit move to portrait Offhand failed")
local function checkFitted()
    assert(map:GetWidth()==sizes.fitted and map:GetHeight()==1547 and map:GetScale()==1, "fitted geometry changed")
    assert(map:GetLeft()>=0 and map:GetRight()<=1181.5 and map:GetBottom()>=0 and map:GetTop()<=2101,
        "the full map and quest log must fit inside the physical workspace")
end
checkFitted()
local savedPoint, savedSize = db.window, db.windowSize
local point, relativePoint, x, y = unpack(savedPoint)
local left, top = map:GetLeft(), map:GetTop()
for i=1,2 do
    map.QuestLog:SetShown(false)
    settle()
    assert(map:GetWidth()==sizes.collapsed, "closing the quest log changed the saved map body's width")
    map.QuestLog:SetShown(true)
    settle()
    map:SetShown(false)
    map:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 1500, 1000)
    map:SetSize(730, 400)
    map:SetShown(true)
    settle()
    checkFitted()
    assert(map:GetLeft()==left and map:GetTop()==top and db.window==savedPoint and db.windowSize==savedSize,
        "reopening or toggling the log changed placement or rewrote the owner's settings")
    assert(db.window[1]==point and db.window[2]==relativePoint and db.window[3]==x and db.window[4]==y
        and db.windowSize[1]==sizes.collapsed and db.windowSize[2]==1547 and db.windowScale==1,
        "reopening or toggling the log changed the saved anchor, dimensions or scale in place")
end

-- A restored-window login can lose the vendor's saved anchor. At late span,
-- resolve the reachable title against the outer dimensions at the saved scale.
map:SetShown(false)
db.window, db.windowScale = false, .75
map:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 1950, 1050)
provider:PrepareWorkspaceReopen(map, {}, function(_, _, width, height)
    assert(map:IsShown(), "a hidden frame cannot confirm a custom width")
    assert(math.abs(width-sizes.fitted*.75)<.01 and math.abs(height-1547*.75)<.01,
        "late span resolved the wrong visible footprint")
    return metrics.workspaceRight-width, metrics.workspaceTop
end)
assert(db.window==false, "the bridge seeded a saved anchor before the provider applied its actual size")
map:SetShown(true)
settle()
for i=1,3 do
    addon.Bridges:Refresh("tick")
    assert(not next(addon.Bridges.errors), next(addon.Bridges.errors))
end
assert(math.abs(map:GetRight()*map:GetScale()-metrics.workspaceRight)<.01 and map:GetScale()==.75,
    "the restored map and its open quest log must end at the workspace edge")
assert(db.windowSize==savedSize and db.windowSize[1]==sizes.collapsed and db.windowSize[2]==1547,
    "late span rewrote the saved size")

if sizes.api >= 6 then
    -- OpenMapAPI's public query delegates to this method in API v1.6.
    OpenMapAPI.IsWindowHeld = assert(module.WindowHeld)
    hooksecurefunc = vendor.hooksecurefunc
    map.StartMoving, map.StopMovingOrSizing = noop, noop
    provider:ObserveUserDrag(map)
    map:StartMoving() -- a dock can take ownership during an existing native drag
    module.HoldWindow("dock-a", true)
    module.HoldWindow("dock-b", true)
    local before = db.window
    -- Leave the dock visually inside the canvas but deliberately outside
    -- the saved workspace bounds; Offhand's auto-fit would move it.
    map:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 900, 1900)
    map:StopMovingOrSizing()
    assert(db.window==before, "finishing a drag overwrote a newly docked map's saved point")
    addon.db.externalMapAutoFitOwner = "OpenMap"
    for _, holder in ipairs({"dock-a", "dock-b"}) do
        assert(provider:Recover(true)==false, "explicit recovery moved a held OpenMap")
        assert(provider:FitCurrentWindow()==false and not provider:ReadScaleOption(),
            "auto-fit or scaling remained available on a held map")
        addon.API.GetBridgeNamespace("OpenMap").Recovery:RestoreDragObservation("tick")
        assert(db.window==before and db.windowSize==savedSize and db.windowScale==.75 and map:GetLeft()==900,
            "a held map or its owner settings changed")
        map:SetShown(false)
        db.window=false
        provider:PrepareWorkspaceReopen(map, {}, function() error("held map seeded an Offhand position") end)
        assert(db.window==false)
        db.window=before
        map:SetShown(true)
        assert(map:GetLeft()==900, "one of the docking owners still holds the map")
        module.HoldWindow(holder, false)
    end
    assert(math.abs(map:GetRight()*map:GetScale()-metrics.workspaceRight)<.01,
        "the last release must let OpenMap restore its own saved window")
    assert(provider:Recover(true) and provider:ReadScaleOption(), "Offhand placement must resume after the last release")

    -- Reopen the 0.8.16 sample's 1152-unit outer width in each storage mode.
    map:SetShown(false)
    db.window, db.windowScale = {"TOPLEFT","BOTTOMLEFT",15.179,2078.872}, 1
    local liveSize = {sizes.collapsed == sizes.fitted and 1152 or 819,1547}
    local savedWidth = liveSize[1]
    db.windowSize = liveSize
    addon.db.externalMapAutoFitOwner = false
    map:SetShown(true)
    settle()
    assert(map:GetWidth()==1152 and map.QuestLog:GetWidth()==330 and map.questLogWidth==333)
    assert(provider:Recover(true) and db.windowSize==liveSize and db.windowSize[1]==savedWidth and map:GetWidth()==1152,
        "recovery must distinguish a fixed outer width from the provider's 333-unit quest allowance")
    if variableWidth and not widen then
        -- Forever 71346: vendor option setter changes the visible window with no Show.
        local opts = {}
        module:WindowOptions(opts, noop, function(info,value) db[info[1]]=value end, function() return false end)
        local function tick()
            addon.Bridges:Refresh("tick")
            settle()
            assert(not next(addon.Bridges.errors), next(addon.Bridges.errors))
        end
        addon.db.externalMapAutoFitOwner = "OpenMap"
        tick()
        local point = db.window
        opts.widenForLog.set({"widenForLog"},true)
        settle()
        assert(map:GetWidth()==1485 and map:GetScale()==1)
        local outOfCombat=InCombatLockdown
        InCombatLockdown=function() return true end
        tick()
        assert(db.window==point and map:GetScale()==1, "combat must defer a live refit")
        InCombatLockdown=outOfCombat
        IsMouseButtonDown=function() return true end
        tick()
        assert(db.window==point and map:GetScale()==1, "a held mouse button must defer a live refit")
        IsMouseButtonDown=nil
        tick()
        assert(map:GetScale()<.8 and map:GetLeft()>=0 and map:GetRight()*map:GetScale()<=1181.5
            and db.windowSize==liveSize and db.window~=point, "live widening did not refit the open window")
        point = db.window
        for i=1,4 do tick() end
        opts.widenForLog.set({"widenForLog"},false)
        settle()
        tick()
        assert(map:GetWidth()==1152 and db.window==point, "contained geometry should not be rewritten")
        addon.db.externalMapAutoFitOwner=false
        db.windowScale,db.window=1,{"TOPLEFT","BOTTOMLEFT",15.179,2078}
        point=db.window
        map:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",15.179,2078)
        opts.widenForLog.set({"widenForLog"},true)
        settle()
        tick()
        assert(map:GetWidth()==1485 and map:GetScale()==1 and db.window==point,
            "numeric scale must keep control after live widening")
    end
end
local mode = variableWidth and (" widenForLog=" .. tostring(widen)) or ""
if variableWidth then
    addon.db.externalMapAutoFitOwner = false
    -- Native window after ResetWindow. No saved/live pair to infer from.
    map:SetShown(false)
    module:ResetWindow()
    map:SetSize(1337, 689)
    map:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 15, 2078)
    map:SetShown(true)
    settle()
    for i=1,3 do addon.Bridges:Refresh("tick") end
    assert(not db.windowSize and provider:ReadScaleOption(), "native-size map stranded after reset")
    assert(provider:Recover(false), "title recovery failed after reset")
    assert(provider:Recover(true), "workspace recovery failed after reset")
    assert(map:GetRight()*map:GetScale()<=metrics.workspaceRight+.01 and not db.windowSize,
        "fit a native window using scale without inventing a saved width")
end
if testGrips then
    -- Forever 71427 report: physical 4480x1440, right 1920x1080 at (2560,2).
    -- Only the display geometry is reported. The initial map rectangle is a fixture.
    local unit = 768 / 1440 / .62
    UIParent:SetSize(4480*unit,1440*unit)
    function UIParent:GetEffectiveScale() return .62 end
    metrics = {isSpanned=true, gameLeft=0,gameRight=2560*unit,gameBottom=0,gameTop=1440*unit,
        workspaceLeft=2560*unit,workspaceRight=4480*unit,workspaceBottom=2*unit,workspaceTop=1082*unit}
    addon.Canvas = {IsFrameOnWorkspace=function() return map:GetLeft()*map:GetScale()>=metrics.workspaceLeft end}
    assert(loadfile("Core/MapScale.lua"))("Offhand",addon)
    local function tick()
        for i=1,3 do addon.Bridges:Refresh("tick"); settle() end
        assert(not next(addon.Bridges.errors), addon.Bridges.errors.OpenMap)
    end
    local function openRight()
        map:SetShown(false)
        addon.db.externalMapAutoFitOwner="AUTO"
        db.widenForLog=widen
        db.window,db.windowScale,db.windowSize={"TOPLEFT","BOTTOMLEFT",2300,900},1,{widen and 767 or 1100,600}
        map:SetShown(true)
        tick()
        assert(map:GetWidth()==1100 and map:GetLeft()==2300 and map:GetTop()==900,
            ("unexpected initial map %.3f at %.3f,%.3f, scale %.3f"):format(map:GetWidth(),map:GetLeft(),map:GetTop(),map:GetScale()))
    end
    local function panel()
        map:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",1600,880)
        vendor.UpdateUIPanelPositions()
    end
    local function reopen()
        map:SetShown(false)
        db.window={unpack(db.window)}
        map:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",1600,880)
        map:SetShown(true)
        tick()
    end
    local function checkRight(x,y)
        local s = map:GetScale()
        local left,top = map:GetLeft()*s,map:GetTop()*s
        assert(math.abs(left-x)<.01 and math.abs(top-y)<.01,
            ("expected %.2f,%.2f on right workspace, got %.2f,%.2f"):format(x,y,left,top))
        assert(left>=metrics.workspaceLeft-.01 and top<=metrics.workspaceTop+.01
            and map:GetRight()*s<=metrics.workspaceRight+.01 and map:GetBottom()*s>=metrics.workspaceBottom-.01)
    end
    openRight()
    panel()
    checkRight(2300,900)
    assert(#grips==2 and not provider:IsResizing())
    -- Model a second mover that synchronously reapplies a saved position.
    -- This tests hook ordering, independent of any particular addon version.
    local pin, applying
    local function ApplyPin()
        if not pin or applying then return end
        applying=true
        map:ClearAllPoints()
        if pin=="center" then map:SetPoint("CENTER",UIParent,"CENTER",0,0)
        else map:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",1700,880) end
        applying=false
    end
    vendor.hooksecurefunc(map,"SetPoint",ApplyPin)
    map:HookScript("OnShow",ApplyPin)
    local function resize(grip,delta,interrupted)
        down=true
        grip.scripts.OnMouseDown[1]()
        assert(provider:IsResizing())
        assert(not addon.MapScale:Set(.85) and db.windowScale==1
            and addon.db.externalMapAutoFitOwner=="AUTO", "mid-grip setting took over the gesture")
        cursorX,cursorY=cursorX+delta*.62,cursorY-50*.62
        grip.scripts.OnUpdate[1]()
        if pin then assert(map:GetLeft()==1700, "second mover never interrupted the grip") end
        if interrupted then panel() end
        down=false
        grip.scripts.OnMouseUp[1]()
        assert(not provider:IsResizing())
        if pin then checkRight(2300,900) end
        tick()
        assert(db.windowSize[1]==(widen and 767 or 1100)+math.abs(delta) and db.windowSize[2]==650)
        panel()
        reopen()
    end
    resize(grips[1],80,false)
    checkRight(2300,900)
    openRight()
    resize(grips[2],-40,false)
    checkRight(2260,900)
    openRight()
    resize(grips[1],80,true)
    checkRight(2300,900)
    openRight()
    resize(grips[2],-40,true)
    checkRight(2300,900)
    openRight()
    pin=true
    resize(grips[1],80,false)
    checkRight(2300,900)
    assert(addon.MapScale:Set(.85))
    checkRight(2300,900)
    pin=false

    -- Forever 71542, Shifter with a center pin. During resize OpenMap
    -- suspends its usual anchor enforcement and saves the rendered edge.
    -- The saved TOPLEFT and the live CENTER are different anchors.
    do
        local originalMetrics,originalCursor=metrics,GetCursorPosition
        local eui=addon.API.GetBridgeNamespace("EllesmereUI")
        local pinData={WorldMapFrame={point="CENTER",relPoint="CENTER",x=0,y=0}}
        eui.ShifterSettings=function() return pinData,{} end
        GetCursorPosition=vendor.GetCursorPosition
        local k=768/1440/.64
        function UIParent:GetEffectiveScale() return .64 end
        UIParent:SetSize(5120*k,1440*k)
        metrics={isSpanned=true,gameLeft=2560*k,gameRight=5120*k,gameBottom=0,gameTop=1440*k,
            workspaceLeft=0,workspaceRight=2560*k,workspaceBottom=0,workspaceTop=1440*k}
        local function centeredGrip(index,delta,releasePin)
            map:SetShown(false)
            db.windowScale,db.windowSize=1.6,{widen and 673 or 1006,709}
            db.window={"TOPLEFT","BOTTOMLEFT",28*k/1.6,1386*k/1.6}
            map:SetShown(true)
            tick()
            local left,top,right=map:GetLeft(),map:GetTop(),map:GetRight()
            local s=map:GetEffectiveScale()
            cursorX,cursorY=(index==2 and left+6 or right-6)*s,(map:GetBottom()+6)*s
            local g=grips[index].scripts
            down,pin=true,"center"
            g.OnMouseDown[1]()
            if releasePin then pinData.WorldMapFrame=nil end
            for i=1,2 do
                cursorX,cursorY=cursorX+delta*.5*768/1440,cursorY+177.5*768/1440
                g.OnUpdate[1]()
                if releasePin then
                    assert(map:GetPoint()=="CENTER" and map.point[4]==0 and map.point[5]==0,
                        "adjusted a pin that is no longer declared")
                    down=false
                    g.OnMouseUp[1]()
                    pin=false
                    return
                end
                local fixed=index==2 and map:GetRight()-right or map:GetLeft()-left
                assert(math.abs(fixed)<.01 and math.abs(map:GetTop()-top)<.01,
                    "Shifter pulled the resizing map away from the fixed corner")
            end
            down=false
            g.OnMouseUp[1]()
            local x=index==2 and right-map:GetWidth() or left
            assert(math.abs(db.window[3]-x)<.01 and math.abs(db.window[4]-top)<.01)
            assert(addon.API.GetBridgeNamespace("OpenMap").Recovery:WindowPlacement())
            panel()
            tick()
            reopen()
            assert(math.abs(map:GetLeft()-x)<.51 and math.abs(map:GetTop()-top)<.51)
            assert(pinData.WorldMapFrame.x==0 and pinData.WorldMapFrame.y==0)
            pin=false
        end
        centeredGrip(2,493)
        centeredGrip(1,-493)
        centeredGrip(2,493,true)
        eui.ShifterSettings=nil
        GetCursorPosition,metrics=originalCursor,originalMetrics
        function UIParent:GetEffectiveScale() return .62 end
        UIParent:SetSize(4480*unit,1440*unit)
    end

    -- A second mover restores its own zoom while the provider's grip has
    -- suspended normal placement. Disabling it leaves that scale on screen.
    openRight()
    local zoom
    vendor.hooksecurefunc(map,"SetScale",function()
        if zoom and map:GetScale()~=zoom then map:SetScale(zoom) end
    end)
    local saved = db.window
    down=true
    grips[1].scripts.OnMouseDown[1]()
    zoom=.9
    map:SetScale(1)
    down=false
    grips[1].scripts.OnMouseUp[1]()
    zoom=nil
    local ok, reason=provider:Recover(true)
    assert(not ok and reason=="scale-mismatch" and db.window==saved and db.windowScale==1
        and map:GetScale()==.9, "recovery must leave a competing zoom alone")
    reopen()
    assert(provider:Recover(true))
    local recoveredX,recoveredY=map:GetLeft()*map:GetScale(),map:GetTop()*map:GetScale()
    panel()
    reopen()
    checkRight(recoveredX,recoveredY)

    openRight()
    local size = db.windowSize
    for i,s in ipairs({.85,1,1.5,.85}) do
        assert(addon.MapScale:Set(s))
        assert(#timers==0, "OpenMap queued a window reset during scale change")
        settle()
        panel()
        reopen()
        assert(db.windowSize==size and db.windowScale==s and addon.db.externalMapAutoFitOwner==false)
        checkRight(i<=2 and 2300 or metrics.workspaceRight-1650, i<=2 and 900 or 900+metrics.workspaceBottom)
    end
    -- A legacy profile at 70% can open on a 62% native root after upgrading.
    -- The saved map still fits the whole desktop, but no longer fits its monitor.
    local function geometry(scale)
        local k=768/1440/scale
        function UIParent:GetEffectiveScale() return scale end
        UIParent:SetSize(4480*k,1440*k)
        metrics.gameRight,metrics.gameTop=2560*k,1440*k
        metrics.workspaceLeft,metrics.workspaceRight=2560*k,4480*k
        metrics.workspaceBottom,metrics.workspaceTop=2*k,1082*k
        metrics.workspaceWidth,metrics.workspaceHeight=1920*k,1080*k
    end
    assert(loadfile("Core/CanvasPersistence.lua"))("Offhand",addon)
    local function changeRootScale(before,after,x,y,moved,reopenAtLogin)
        map:SetShown(false)
        geometry(before)
        db.window,db.windowScale={"TOPLEFT","BOTTOMLEFT",x,y},1
        addon.db.externalMapAutoFitOwner=false
        map:SetShown(true)
        tick()
        checkRight(x,y)
        local snapshot=addon.API.GetBridgeNamespace("OpenMap").GetWorkspaceSnapshot()
        assert(snapshot and snapshot.x==x)
        map:SetShown(false)
        geometry(after)
        if moved then db.window={"TOPLEFT","BOTTOMLEFT",300,750} end
        if reopenAtLogin then
            provider:PrepareWorkspaceReopen(map,nil,addon.CanvasPersistence.ResolveWorkspacePosition)
        else
            tick()
            assert(not map:IsShown() and db.window[3]==x and db.window[4]==y, "closed map moved during setup")
        end
        map:SetShown(true)
        tick()
        panel()
        reopen()
        assert(db.windowSize==size and db.windowScale==1)
        if moved then assert(map:GetLeft()==300 and map:GetTop()==750, "new owner anchor must win")
        else checkRight(x*before/after,y*before/after) end
    end
    -- Wizard Balanced to Compact with a previously placed map closed.
    -- The next opening is manual, without the login restore callback.
    changeRootScale(.65,.56,2200,850,false,false)
    changeRootScale(.70,.62,2010,800,true,true)
    changeRootScale(.70,.62,2010,800,false,true)

    -- A player already stuck at the seam on Beta 54 needs a one-time
    -- recovery. Confirm the title remains centered through later scaling.
    map:SetShown(false)
    db.window,db.windowScale={"TOPLEFT","BOTTOMLEFT",2300,900},.85
    map:SetShown(true)
    panel()
    assert(map:GetLeft()*.85 < metrics.workspaceLeft and map:GetRight()*.85 > metrics.workspaceLeft)
    strtrim=function(value) return value:match("^%s*(.-)%s*$") end
    assert(addon.Bridges:RunSlashCommand("recovermap","offhand"))
    local cx,cy=(metrics.workspaceLeft+metrics.workspaceRight)/2,metrics.workspaceTop-24
    for _,s in ipairs({.85,1,.8}) do
        assert(addon.MapScale:Set(s))
        panel()
        reopen()
        checkRight(cx-550*s,cy)
    end
    assert(provider:Recover(false))
    assert(addon.MapScale:Set(1.1))
    panel()
    reopen()
    assert(math.abs((map:GetLeft()+550)*1.1-metrics.gameRight/2)<.01
        and not addon.API.GetBridgeNamespace("OpenMap").GetWorkspaceSnapshot(),
        "a deliberate move to Mainhand must survive the next scale change")

    -- Forever 71542. The map is load-on-demand. The top of its old
    -- portrait workspace is above the new landscape client. OpenMap's
    -- first Show can queue ResetWindow before the observer ever sees it.
    map:SetShown(false)
    local s = 1.036852991012268
    UIParent:SetSize(4000/1.3125,2560/1.3125)
    metrics = {isSpanned=true,gameLeft=0,gameBottom=0,gameRight=2560/1.3125,gameTop=1440/1.3125,
        workspaceLeft=2560/1.3125,workspaceRight=4000/1.3125,workspaceTop=2560/1.3125,
        workspaceBottom=0,workspaceWidth=1440/1.3125,workspaceHeight=2560/1.3125}
    db.window,db.windowScale,db.windowSize={"TOPLEFT","BOTTOMLEFT",1882,1840},s,false
    map:SetSize(1035,534)
    map:SetShown(true)
    tick()
    local snap = assert(addon.API.GetBridgeNamespace("OpenMap").GetWorkspaceSnapshot())
    assert(math.abs(snap.y-1840*s)<.5)
    map:SetShown(false)
    WorldMapFrame=nil
    local function prepare()
        addon.Bridges:CallMap("OpenMap","PrepareClosedWorkspace",addon.CanvasPersistence.ResolveWorkspacePosition)
        assert(not next(addon.Bridges.errors), addon.Bridges.errors.OpenMap)
        assert(not map:IsShown() and not WorldMapFrame)
    end
    prepare()
    assert(db.window[4]==1840, "reachable closed map moved")
    UIParent:SetSize(5120/1.3125,1440/1.3125)
    metrics = {isSpanned=true,gameLeft=2560/1.3125,gameRight=5120/1.3125,gameTop=1440/1.3125,gameBottom=0,
        workspaceLeft=0,workspaceRight=2560/1.3125,workspaceTop=1440/1.3125,workspaceBottom=0,
        workspaceWidth=2560/1.3125,workspaceHeight=1440/1.3125}
    db.window[3]=1700
    prepare()
    assert(db.window[3]==1700,"a changed vendor point must win")
    db.window[3]=1882
    db.windowSize={900,500}
    prepare()
    assert(db.window[3]==1882 and db.windowSize[1]==900,"a later manual resize must win")
    db.windowSize=false
    db.windowScale=s+.1
    prepare()
    assert(db.window[3]==1882 and db.windowScale==s+.1,"a new scale must win")
    db.windowScale=s
    prepare()
    WorldMapFrame=map
    map:SetShown(true)
    settle()
    assert(db.window and db.windowScale==s and not db.windowSize and map:GetRight()*s<=metrics.workspaceRight+.5
        and map:GetTop()*s<=metrics.workspaceTop+.5 and map:GetBottom()>=0,
        "closed portrait map was reset on first landscape open")

    -- Forever 71619. The map at the right of a padded 7680 window becomes
    -- unreachable when the window narrows to 5120. Replay the real first Show.
    map:SetShown(false)
    WorldMapFrame=nil
    local zoom, left, top = 1.447691440582275, 3918.285718088813, 1074.187307013194
    local snapshot = addon.API.GetBridgeStorage("OpenMap")
    local function savedAt(x)
        db.windowSize, db.windowScale = {1024,729}, zoom
        db.window = {"TOPLEFT","BOTTOMLEFT",x/zoom,top/zoom}
        snapshot.workspaceSnapshot = {x=x,y=top,width=1024*zoom,height=729*zoom,
            canvasLeft=3900.95,canvasBottom=0,canvasWidth=1950.48,canvasHeight=1097.14,
            windowSize={1024,729},windowScale=zoom,version=version,widthRule=widen and "body" or "outer"}
        return db.window
    end
    local original = savedAt(left)
    UIParent:SetSize(7680/1.3125,1440/1.3125)
    prepare()
    assert(db.window==original, "the original anchor still fits the padded window")
    UIParent:SetSize(5120/1.3125,1440/1.3125)
    original[3]=125
    prepare()
    assert(db.window==original and original[3]==125, "preserve a later custom point")
    original=savedAt(left)
    snapshot.workspaceSnapshot.version="unknown"
    prepare()
    assert(db.window==original,"an unconfirmed snapshot must not move the map")
    original=savedAt(left)
    db.windowSize[2]=700
    prepare()
    assert(db.window==original,"preserve a later custom size")
    local edge=UIParent:GetWidth()-40
    original=savedAt(edge)
    snapshot.workspaceSnapshot.canvasLeft=edge-10
    prepare()
    assert(db.window==original,"40 units of title are reachable")
    snapshot.workspaceSnapshot.x=edge+.2
    prepare()
    assert(db.window==original,"rounding a reachable title must not move it")
    original[3]=(edge+.25)/zoom
    prepare()
    assert(db.window~=original,"less than 40 units of title trigger OpenMap recovery")
    for _,wx in ipairs({0,2560/1.3125}) do
        metrics.workspaceLeft,metrics.workspaceRight=wx,wx+2560/1.3125
        original=savedAt(left)
        prepare()
        local translated=assert(db.window)
        assert(translated~=original and math.abs(translated[3]*zoom-wx-17.34)<.1,
            "translate relative to the workspace on either side")
        prepare()
        assert(db.window==translated, "the second preparation must do nothing")
        WorldMapFrame=map
        map:SetShown(true)
        settle()
        assert(db.window==translated and db.windowSize[1]==1024 and db.windowSize[2]==729
            and db.windowScale==zoom, "OpenMap reset the map after aim padding was removed")
        map:SetShown(false)
        WorldMapFrame=nil
    end
    WorldMapFrame=map
end
print("PASS: OpenMap " .. version .. mode .. " Window.lua placement, quest toggle, reopen and late span")
