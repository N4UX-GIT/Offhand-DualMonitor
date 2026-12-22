-- Lua 5.1. Mock engine coordinates: 768 units high before effective scale.
local addon = { companionFullVersion="2.1.2-beta.18", companionMinVersion="2.1.2-beta.18",
    db = {enabled=true, deckWidthRatio=0.36, hudScale=0.7,
    gameBottomPixels=6, primaryPosition="RIGHT"}, Debug=function() end, Print=error }
local pw, ph, uiScale = 4000, 2560, 0.8
local function near(a,b) assert(math.abs(a-b)<0.01, tostring(a).." ~= "..tostring(b)) end
UIParent = {GetWidth=function() return pw/ph*768/uiScale end,
    GetHeight=function() return 768/uiScale end,
    GetEffectiveScale=function() return uiScale end}
GetPhysicalScreenSize=function() return pw,ph end
InCombatLockdown=function() return false end
local cvars = { useUiScale = "1" }
GetFramerate = function() return 73.5 end
GetCVar = function(name) 
    if name == "uiScale" then return tostring(uiScale) end
    return cvars[name] 
end
SetCVar = function(name, value) 
    if name == "uiScale" then uiScale = tonumber(value) or uiScale end
    cvars[name] = tostring(value) 
end
local function frame(parent, w, h)
    local f={parent=parent, scale=1, width=w or 100, height=h or 50, points={}}
    function f:GetFrameLevel() return self.level or 1 end
    function f:SetFrameLevel(v) self.level=v end
    function f:GetParent() return self.parent end
    function f:GetScale() return self.scale end
    function f:SetScale(v) self.scale=v end
    function f:GetWidth() return self.width end
    function f:GetHeight() return self.height end
    function f:GetEffectiveScale() return self.scale*(self.parent and self.parent:GetEffectiveScale() or 1) end
    function f:SetScrollChild(c) self.scrollChild = c end
    function f:SetVerticalScroll(v) self.verticalScroll = v end
    function f:SetPoint(point, relative, relativePoint, x, y)
        self.points[point]={relative,relativePoint,x,y}
    end
    function f:GetNumPoints() local n=0; for _ in pairs(self.points) do n=n+1 end; return n end
    function f:GetPoint(i)
        local n=0
        for point, v in pairs(self.points) do n=n+1; if n==i then return point,unpack(v) end end
    end
    function f:ClearAllPoints() self.points={};self.allPoints=nil;self.clears=(self.clears or 0)+1 end
    function f:SetClampedToScreen() end
    function f:SetSize(w,h) self.width,self.height=w,h end
    function f:IsShown() return true end
    function f:SetAllPoints(owner) self.allPoints=owner or self.parent;self.points={} end
    return f
end
WorldFrame=frame(nil)
MainMenuBar=frame(UIParent,1024,53)
MainActionBar=frame(UIParent,454,35)
ActionButton1=frame(MainActionBar,36,36)
PlayerFrame=frame(UIParent)
TargetFrame=frame(UIParent)
MinimapCluster=frame(UIParent)
ChatFrame1=frame(UIParent)
MicroMenuContainer=frame(UIParent)
MicroMenu=frame(MicroMenuContainer)
BagsBar=frame(UIParent)
MainMenuBarBackpackButton=frame(BagsBar)
CharacterBag0Slot=frame(BagsBar)
CharacterBag1Slot=frame(BagsBar)
CharacterBag2Slot=frame(BagsBar)
CharacterBag3Slot=frame(BagsBar)
OffhandDB={}
assert(loadfile("Core/ManualCanvas.lua"))("Offhand",addon)
assert(loadfile("Core/Viewport.lua"))("Offhand",addon)
assert(loadfile("Core/HUDCompatibility.lua"))("Offhand",addon)
assert(loadfile("Core/HUDTransientPolicy.lua"))("Offhand",addon)
assert(loadfile("Core/HUDRecovery.lua"))("Offhand",addon)
assert(loadfile("Core/HUDTransientFrames.lua"))("Offhand",addon)
assert(loadfile("Core/SeamRedirect.lua"))("Offhand",addon)
local initialPreview=addon.Viewport:GetManualPreviewMetrics()
assert(addon.ManualCanvas:RememberFromMetrics(initialPreview,"Geometry test","MANUAL"))
local function worldPixels()
    local bl,tr=WorldFrame.points.BOTTOMLEFT,WorldFrame.points.TOPRIGHT
    local factor=WorldFrame:GetEffectiveScale()*ph/768
    return bl[3]*factor,bl[4]*factor,(tr[3]-bl[3])*factor,(tr[4]-bl[4])*factor
end
function WorldFrame:GetRect()
    local bl,tr=self.points.BOTTOMLEFT,self.points.TOPRIGHT
    return bl[3],bl[4],tr[3]-bl[3],tr[4]-bl[4]
end
for _,scale in ipairs({0.56,0.8,1,1.2}) do
    uiScale=scale
    addon.Viewport:Apply()
    local x,y,w,h=worldPixels()
    near(x,1440); near(y,6); near(w,2560); near(h,1440)
    local snapshot=addon.Viewport:CaptureDiagnostics(false)
    assert(snapshot.viewportMatches and not addon.db.lastGeometryCheck)
    near(snapshot.frames.WorldFrame.x,x); near(snapshot.frames.WorldFrame.y,y)
    addon.SeamRedirect:AlignHUDFrames()
    local p=MainMenuBar.points.BOTTOM
    local factor=MainMenuBar:GetEffectiveScale()*ph/768
    near(p[3]*factor,2720); near(p[4]*factor,6)
    near(MainMenuBar:GetEffectiveScale(),ActionButton1:GetEffectiveScale())
    -- Native child scales inherit UIParent without per-frame overrides.
    near(MainMenuBar:GetEffectiveScale(),uiScale)
end
local snapshot=addon.Viewport:CaptureDiagnostics()
assert(addon.db.lastGeometryCheck==snapshot and snapshot.viewportMatches)
local savedRect=WorldFrame.GetRect
local secret={}
WorldFrame.GetRect=function() return 0,secret,1,1 end
issecretvalue=function(value) return value==secret end
local restricted=addon.Viewport:CaptureDiagnostics(false)
assert(not restricted.viewportMatches and not restricted.frames.WorldFrame and addon.db.lastGeometryCheck==snapshot)
WorldFrame.GetRect,issecretvalue=savedRect,nil
addon.db.primaryPosition="LEFT"
addon.Viewport:Apply()
local x,y,w,h=worldPixels()
near(x,0); near(w,2560)
addon.db.primaryPosition="RIGHT"
addon.db.deckWidthRatio=0.55
addon.Viewport:Apply()
x,y,w,h=worldPixels()
near(x,2200); near(w,1800); near(h,1013)
addon.db.deckWidthRatio=0.36
addon.db.aspectRatioMode="FILL"
addon.db.gameHeightRatio=1
addon.Viewport:Apply()
x,y,w,h=worldPixels()
near(y+h,ph)
addon.db.deckWidthRatio=0/0
addon.db.customAspectRatio=0
addon.db.aspectRatioMode="CUSTOM"
local m=addon.Viewport:GetMetrics()
assert(m.gameWidth>0 and m.gameHeight>0 and m.gameTop<=m.screenHeight)
print("PASS: physical seam, cross-scale anchors, HUD fit, nested scale, left primary, fill bounds, invalid input")

do
    local oldDB, oldAccount, oldW, oldH = addon.db, OffhandDB, pw, ph
    pw, ph = 3840, 1140
    OffhandDB = {}
    addon.db = {enabled=true, layoutPreset="LANDSCAPE_DUAL", primaryPosition="RIGHT",
        deckWidthRatio=0.5, gameHeightRatio=0.5625, gameBottomPixels=0}
    local preview = addon.Viewport:GetManualPreviewMetrics()
    assert(preview.arMode == "FILL" and preview.gamePixelHeight == 1140)
    assert(addon.ManualCanvas:RememberFromMetrics(preview, nil, "MANUAL"))
    local function checkBounds(height, bottom)
        addon.Viewport:Apply()
        local left, y, width, h = worldPixels()
        near(left, 1920); near(y, bottom); near(width, 1920); near(h, height)
    end
    checkBounds(1140, 0)
    addon.db.aspectRatioMode = "16_9"
    checkBounds(1080, 0)
    addon.db.aspectRatioMode = "FILL"
    checkBounds(641, 0) -- existing custom height is retained until Fill is selected
    addon.ManualCanvas:UseFullHeight()
    checkBounds(1140, 0)
    addon.db.gameBottomPixels = 20
    checkBounds(1120, 20)
    addon.db, OffhandDB, pw, ph = oldDB, oldAccount, oldW, oldH
end
print("PASS: manual 3840x1140 calibration fills Mainhand and respects explicit aspect, height and inset")

do
    local oldDB, oldAccount, oldW, oldH, oldScale = addon.db, OffhandDB, pw, ph, uiScale
    addon.L = {WORKSPACE_SIDE_LEFT="Offhand left", WORKSPACE_SIDE_RIGHT="Offhand right",
        PRESET_STACK_TOP="Offhand below", PRESET_STACK_BOTTOM="Offhand above"}
    assert(loadfile("Core/TopologyDetection.lua"))("Offhand", addon)
    local function checkSide(mainhand, stacked)
        local m = addon.Viewport:GetMetrics()
        assert(m.manualCanvas and m.isSpanned)
        local seam = math.floor((stacked and ph or pw) * addon.db.deckWidthRatio + 0.5)
        local gap = addon.db.bezelGap
        local left = mainhand == "RIGHT" and seam + gap or (stacked and addon.db.gameLeftPixels or 0)
        local bottom = mainhand == "TOP" and seam + gap or 0
        local width = stacked and pw - left or pw - seam - gap
        local height = stacked and ph - seam - gap or ph
        near(m.workspacePixelWidth, stacked and pw or seam)
        near(m.workspacePixelHeight, stacked and seam or ph)
        near(m.workspacePixelLeft, mainhand == "LEFT" and pw - seam or 0)
        near(m.workspacePixelBottom, mainhand == "BOTTOM" and ph - seam or 0)
        addon.Viewport:Apply()
        local x, y, w, h = worldPixels()
        near(x, left); near(y, bottom); near(w, width); near(h, height)
        local rec = addon.TopologyDetection.Detect()
        assert(rec.manualLayout and rec.recommendedPosition == mainhand
            and rec.recommendedDeckRatio == addon.db.deckWidthRatio
            and rec.recommendedPreset == addon.db.layoutPreset)
    end
    local horizontal = {{3840,1080}, {3840,1140}, {3840,1180}, {3840,1181}, {3840,1200},
        {5120,1600}, {4320,1440}, {2560,1024}, {3200,1200}, {7680,2160}}
    for _, mainhand in ipairs({"RIGHT","LEFT","BOTTOM","TOP"}) do
        local stacked = mainhand == "BOTTOM" or mainhand == "TOP"
        for _, size in ipairs(stacked and {{1920,2160},{2560,3040},{1440,3161}} or horizontal) do
            pw, ph = size[1], size[2]
            OffhandDB, addon.db = {}, {enabled=true, bezelGap=3, gameLeftPixels=5}
            -- Select before remembering, as well as through the normal matched path.
            local preset = stacked and "STACKED_VERTICAL" or "LANDSCAPE_DUAL"
            addon.ManualCanvas:SelectLayout(preset, mainhand)
            assert(addon.ManualCanvas:RememberFromMetrics(addon.Viewport:GetManualPreviewMetrics()))
            checkSide(mainhand, stacked)
            addon.db.deckWidthRatio = 0.43
            ph, uiScale = ph + 1, 0.663
            assert(loadfile("Core/ManualCanvas.lua"))("Offhand", addon)
            checkSide(mainhand, stacked)
        end
    end
    addon.db, OffhandDB, pw, ph, uiScale = oldDB, oldAccount, oldW, oldH, oldScale
    addon.L = nil
end
print("PASS: four manual sides survive calibration, asymmetric seams, window resizing and saved-state reuse")

-- Companion topology is authoritative and preserves mixed monitor heights and
-- offsets without guessing from the combined aspect ratio.
pw,ph=5280,2560
OffhandDB.preferredGeometrySource="AUTO"
OffhandCompanionTopology={schema=1,companionVersion="2.1.2-beta.18",physicalWidth=pw,physicalHeight=ph,mode="DUAL_DISPLAY",
    workspace={x=0,y=0,width=1440,height=2560},game={x=1440,y=400,width=3840,height=2160}}
local reported=addon.Viewport:GetMetrics()
assert(reported.topologyStatus=="READY" and reported.gamePixelBottom==400
    and reported.gamePixelWidth==3840 and reported.workspacePixelHeight==2560,
    "portrait/4K diagnostic uses bottom-origin offsets, not Windows display Y")
addon.Viewport:Apply()
x,y,w,h=worldPixels()
near(x,1440);near(y,400);near(w,3840);near(h,2160)

do
    local previousScale = uiScale
    uiScale = 0.525
    pw, ph = 3640, 1920
    OffhandCompanionTopology = {schema=1, companionVersion="2.1.6", physicalWidth=pw, physicalHeight=ph,
        mode="DUAL_DISPLAY", workspace={x=2560,y=0,width=1080,height=1920},
        game={x=0,y=214,width=2560,height=1440}}
    addon.Viewport:Apply()
    OffhandCompanionTopology.game.y = 354
    assert(not addon.Viewport:CaptureDiagnostics(false).viewportMatches,
        "a stale viewport offset must be detected when the backing window size has not changed")
    addon.Viewport:Apply()
    local report = addon.Viewport:CaptureDiagnostics(false)
    assert(report.metrics.topologyStatus == "READY" and report.viewportMatches,
        "the reported landscape and portrait arrangement must fit the expected viewport")
    local world = report.frames.WorldFrame
    near(world.x, 0); near(world.y, 354); near(world.width, 2560); near(world.height, 1440)

    -- A loading-screen scale change can shift the actual workspace while
    -- WorldFrame and the Companion's planned display rectangles still agree.
    local canvas = frame(UIParent)
    addon.canvas = canvas
    canvas.scale = 0.8
    local placedFactor = canvas:GetEffectiveScale() * ph / 768
    local rectReads = 0
    function canvas:GetRect()
        rectReads = rectReads + 1
        return 2560 / placedFactor, 0, 1080 / placedFactor, 1920 / placedFactor
    end
    canvas.scale = 0.8 * 0.96
    addon.Viewport:CaptureDiagnostics(false)
    assert(rectReads == 0, "compact diagnostics sampled the workspace frame")
    local shifted = addon.Viewport:CaptureDiagnostics(false, true)
    local actual = assert(shifted.frames.OffhandCanvasFrame, "full diagnostics missed the primary canvas")
    assert(shifted.viewportMatches and shifted.metrics.workspacePixelLeft == 2560)
    near(actual.x, 2457.6); near(actual.y, 0); near(actual.width, 1036.8); near(actual.height, 1843.2)
    near(actual.scale, canvas:GetEffectiveScale())
    canvas.scale = 0.8
    local aligned = addon.Viewport:CaptureDiagnostics(false, true).frames.OffhandCanvasFrame
    near(aligned.x, 2560); near(aligned.width, 1080); near(aligned.height, 1920)
    assert(rectReads == 2 and addon.db.lastGeometryCheck == snapshot,
        "support snapshots must sample the current scale and preserve the saved check")

    canvas.IsShown = function() return false end
    local hidden = addon.Viewport:CaptureDiagnostics(false, true)
    assert(hidden.canvasStatus == "hidden" and not hidden.frames.OffhandCanvasFrame and rectReads == 2,
        "hidden canvas bounds were reported as visible")
    canvas.IsShown = function() return true end
    canvas.IsForbidden = function() return true end
    assert(not addon.Viewport:CaptureDiagnostics(false, true).frames.OffhandCanvasFrame and rectReads == 2,
        "diagnostics read a forbidden canvas")
    canvas.IsForbidden = nil
    canvas.GetRect = function() return 0, secret, 100, 200 end
    issecretvalue = function(value) return value == secret end
    local unreadable = addon.Viewport:CaptureDiagnostics(false, true)
    assert(unreadable.viewportMatches and not unreadable.frames.OffhandCanvasFrame,
        "restricted canvas input must not invalidate the WorldFrame reading")
    addon.canvas, issecretvalue = nil, nil
    assert(not addon.Viewport:CaptureDiagnostics(false, true).frames.OffhandCanvasFrame,
        "an absent canvas must not inherit planned bounds")
    uiScale = previousScale
end

pw,ph=5360,1440
-- Model the explicit Companion selection, which hands geometry ownership back
-- from a previously remembered manual canvas to the generated exact bridge.
OffhandDB.preferredGeometrySource="AUTO"
OffhandCompanionTopology={schema=1,companionVersion="2.1.2-beta.18",physicalWidth=5360,physicalHeight=1440,mode="DUAL_DISPLAY",
    workspace={x=0,y=360,width=1920,height=1080},game={x=1920,y=0,width=3440,height=1440}}
local tm=addon.Viewport:GetMetrics()
assert(tm.companionTopology and tm.gamePixelWidth==3440 and tm.gamePixelHeight==1440
    and tm.companionVersionStatus=="MATCH")
OffhandCompanionTopology.companionVersion="2.1.2-beta.12"
tm=addon.Viewport:GetMetrics()
assert(tm.companionVersionStatus=="MISMATCH" and tm.companionVersion=="2.1.2-beta.12"
    and tm.expectedCompanionVersion=="2.1.2-beta.18")
OffhandCompanionTopology.companionVersion="2.1.2-beta.19"
tm=addon.Viewport:GetMetrics()
assert(tm.companionVersionStatus=="MATCH",
    "a newer Companion beta must satisfy the addon's declared minimum version")
OffhandCompanionTopology.companionVersion="2.1.2"
tm=addon.Viewport:GetMetrics()
assert(tm.companionVersionStatus=="MATCH",
    "a stable Companion release must satisfy an older beta minimum")
OffhandCompanionTopology.companionVersion="future-build"
tm=addon.Viewport:GetMetrics()
assert(tm.companionVersionStatus=="UNKNOWN",
    "an unparseable future Companion version must not produce a false update warning")
OffhandCompanionTopology.companionVersion="2.1.2-beta.18"
tm=addon.Viewport:GetMetrics()
assert(tm.workspacePixelLeft==0 and tm.workspacePixelBottom==360 and tm.workspacePixelHeight==1080)
addon.Viewport:Apply()
x,y,w,h=worldPixels()
near(x,1920); near(y,0); near(w,3440); near(h,1440)

-- Remembered manual canvas takes precedence when its size matches the live window,
-- while a stale mismatched manual canvas yields cleanly to a READY Companion bridge.
do
    local prevPref = OffhandDB.preferredGeometrySource
    local prevSchema = OffhandDB.manualCanvasSchema
    local prevCanvases = OffhandDB.manualCanvases
    local prevTopo = OffhandCompanionTopology
    local prevPw, prevPh, prevScale = pw, ph, uiScale

    OffhandDB.manualCanvasSchema = 1
    OffhandDB.preferredGeometrySource = "MANUAL"
    OffhandDB.manualCanvases = {
        ["stale-3840x1052"] = {
            schema = 1, name = "Stale manual", source = "MANUAL",
            referenceWidth = 3840, referenceHeight = 1052,
            referenceAspect = 3840 / 1052, uiCanvasAspect = 3840 / 1052,
            measurementMode = "PHYSICAL_CANVAS", arrangement = "SIDE_BY_SIDE",
            primaryPosition = "LEFT",
            game = { x = 0.5, y = 0, width = 0.5, height = 1 },
            workspace = { x = 0, y = 0, width = 0.5, height = 1 },
            confirmed = true,
        }
    }
    pw, ph = 3840, 1080
    uiScale = 0.8
    OffhandCompanionTopology = {
        schema = 1, companionVersion = "2.1.2-beta.18",
        physicalWidth = 3840, physicalHeight = 1080, mode = "SPLIT_ULTRAWIDE",
        workspace = { x = 0, y = 0, width = 1920, height = 1080 },
        game = { x = 1920, y = 0, width = 1920, height = 1080 },
    }
    local fallenBack = addon.Viewport:GetMetrics()
    assert(fallenBack.companionTopology == true and fallenBack.isSpanned == true
        and fallenBack.companionFallbackFromManual == true
        and fallenBack.physicalWidth == 3840 and fallenBack.physicalHeight == 1080,
        "mismatched manual canvas must fall back cleanly to READY Companion topology")

    -- Stale Companion topology must remain non-spanned when manual also mismatches.
    pw, ph = 2560, 1080
    local staleBoth = addon.Viewport:GetMetrics()
    assert(not staleBoth.isSpanned and not staleBoth.companionTopology,
        "stale Companion topology must not activate when both manual and Companion mismatch")

    -- Matching remembered manual canvas still wins over Companion under MANUAL preference.
    pw, ph = 3840, 1052
    OffhandCompanionTopology = {
        schema = 1, companionVersion = "2.1.2-beta.18",
        physicalWidth = 3840, physicalHeight = 1052, mode = "SPLIT_ULTRAWIDE",
        workspace = { x = 0, y = 0, width = 1920, height = 1052 },
        game = { x = 1920, y = 0, width = 1920, height = 1052 },
    }
    local matchedManual = addon.Viewport:GetMetrics()
    assert(matchedManual.manualCanvas == true and not matchedManual.companionTopology,
        "matching remembered manual canvas must retain priority when MANUAL preference is active")

    OffhandDB.preferredGeometrySource = prevPref
    OffhandDB.manualCanvasSchema = prevSchema
    OffhandDB.manualCanvases = prevCanvases
    OffhandCompanionTopology = prevTopo
    pw, ph, uiScale = prevPw, prevPh, prevScale
end
pw,ph=2560,2520
OffhandCompanionTopology={schema=1,physicalWidth=2560,physicalHeight=2520,mode="DUAL_DISPLAY",
    workspace={x=200,y=1440,width=1920,height=1080},game={x=0,y=0,width=2560,height=1440}}
tm=addon.Viewport:GetMetrics()
assert(tm.workspacePixelBottom==1440 and tm.workspacePixelHeight==1080 and tm.gamePixelWidth==2560)
addon.Viewport:Apply()
x,y,w,h=worldPixels()
near(x,0); near(y,0); near(w,2560); near(h,1440)
OffhandCompanionTopology.physicalWidth=9999
tm=addon.Viewport:GetMetrics()
assert(not tm.isSpanned and tm.topologyStatus=="MISMATCH" and tm.gamePixelWidth==2560)

-- Classic/TBC can report only Mainhand's native resolution after the Companion
-- has resized the window. The complete UI canvas aspect still proves that the
-- exact topology is active. Accept it, but reject the same file after the
-- window returns to Mainhand's single-monitor aspect.
pw,ph=2560,1440
OffhandCompanionTopology={schema=1,physicalWidth=4000,physicalHeight=2560,mode="DUAL_DISPLAY",
    workspace={x=0,y=0,width=1440,height=2560},game={x=1440,y=6,width=2560,height=1440}}
local originalGetWidth, originalGetHeight = UIParent.GetWidth, UIParent.GetHeight
UIParent.GetWidth=function() return (4000/2560)*768/uiScale end
UIParent.GetHeight=function() return 768/uiScale end
tm=addon.Viewport:GetMetrics()
assert(tm.companionTopology and tm.topologyStatus=="READY"
        and tm.physicalWidth==4000 and tm.physicalHeight==2560
        and tm.gamePixelWidth==2560 and tm.workspacePixelWidth==1440,
    "Classic Mainhand-sized physical report must accept matching spanned canvas topology")
UIParent.GetWidth=function() return (2560/1440)*768/uiScale end
tm=addon.Viewport:GetMetrics()
assert(not tm.isSpanned and tm.topologyStatus=="MISMATCH",
    "restored single-monitor canvas must reject stale Companion topology")

-- Renderer diagnostics stay read-only and distinguish the complete spanned
-- window bounds from the Mainhand viewport. A saved gxWindowedResolution is
-- evidence to report, not a replacement for the live physical dimensions.
pw,ph=4480,1440
UIParent.GetWidth=function() return (4480/1440)*768/uiScale end
UIParent.GetHeight=function() return 768/uiScale end
OffhandCompanionTopology={schema=1,companionVersion="2.1.2-beta.18",physicalWidth=4480,physicalHeight=1440,mode="DUAL_DISPLAY",
    workspace={x=2560,y=0,width=1920,height=1080},game={x=0,y=0,width=2560,height=1440}}
cvars.gxWindowedResolution="2544x1342"
cvars.RenderScale="1"
cvars.ResampleQuality="3"
cvars.gxApi="D3D12"
cvars.vsync="1"
cvars.maxFPS="120"
cvars.maxFPSBk="30"
cvars.LowLatencyMode="2"
cvars.MSAAQuality="0"
cvars.MSAAAlphaTest="1"
cvars.ffxAntiAliasingMode="2"
cvars.CMAA2Quality="3"
cvars.textureFilteringMode="5"
cvars.DynamicRenderScale="0"
cvars.ResampleAlwaysSharpen="0"
cvars.ResampleSharpness="0.2"
local performance=addon.Viewport:GetPerformanceDiagnostics(addon.Viewport:GetMetrics())
local originalNamePlateAPI, originalFramerate = C_NamePlate, GetFramerate
C_NamePlate = {GetNamePlates = function() error("support text diagnostics enumerated nameplates") end}
GetFramerate = function() error("support text diagnostics sampled renderer performance") end
local textDiagnostics = addon.Viewport:GetWorldTextDiagnostics(addon.Viewport:GetMetrics())
for _, field in ipairs({"worldTextScale", "originalWorldTextScale", "worldTextScaleCVar",
    "worldTextMethod", "worldTextCompensationEnabled", "worldTextFineTune",
    "worldTextHeightRatio", "worldTextCompensationRatio"}) do
    assert(textDiagnostics[field] == performance[field], "world-text support evidence drifted: " .. field)
end
C_NamePlate, GetFramerate = originalNamePlateAPI, originalFramerate
near(performance.fps,73.5)
near(performance.spanPixels,4480*1440)
near(performance.mainhandPixels,2560*1440)
near(performance.boundsToMainhandRatio,1.75)
assert(performance.gxWindowedResolution=="2544x1342" and performance.renderScale=="1"
    and performance.gxApi=="D3D12" and performance.gxVSync=="1"
    and performance.maxFPS=="120" and performance.lowLatencyMode=="2"
    and performance.msaaAlphaTest=="1" and performance.antiAliasingMode=="2"
    and performance.cmaa2Quality=="3" and performance.textureFilteringMode=="5"
    and performance.dynamicRenderScale=="0" and performance.resampleSharpness=="0.2",
    "performance diagnostics must retain renderer CVars without changing them")
local topologyDiagnostics=addon.Viewport:GetTopologyDiagnostics()
assert(topologyDiagnostics.status=="READY" and topologyDiagnostics.loaded
    and topologyDiagnostics.schema==1 and topologyDiagnostics.accepted
    and topologyDiagnostics.expectedWidth==4480 and topologyDiagnostics.expectedHeight==1440
    and topologyDiagnostics.liveWidth==4480 and topologyDiagnostics.liveHeight==1440,
    "topology diagnostics must expose raw handoff and live renderer dimensions")
pw,ph=2560,1440
OffhandCompanionTopology={schema=1,physicalWidth=4000,physicalHeight=2560,mode="DUAL_DISPLAY",
    workspace={x=0,y=0,width=1440,height=2560},game={x=1440,y=6,width=2560,height=1440}}
addon.isForever=true
UIParent.GetWidth=function() return (4000/2560)*768/uiScale end
tm=addon.Viewport:GetMetrics()
assert(tm.isSpanned and tm.companionTopology and tm.topologyStatus=="READY",
    "Forever must accept a matching canvas with a stale Mainhand-sized physical report")

-- Beta 21 report: Forever 1.60.1 build 70450 reports 2560x1440 while
-- the spanned canvas is 2287x1141 and the Companion bounds are 3640x1816.
OffhandCompanionTopology={schema=1,physicalWidth=3640,physicalHeight=1816,mode="DUAL_DISPLAY",
    workspace={x=0,y=0,width=1080,height=1816},game={x=1080,y=0,width=2560,height=1440}}
UIParent.GetWidth=function() return 2287 end
UIParent.GetHeight=function() return 1141 end
tm=addon.Viewport:GetMetrics()
assert(tm.isSpanned and tm.companionTopology and tm.topologyStatus=="READY"
        and tm.physicalWidth==3640 and tm.physicalHeight==1816
        and tm.gamePixelWidth==2560 and tm.gamePixelHeight==1440
        and tm.workspacePixelWidth==1080,
    "reported Forever canvas must accept the Companion span without guessing monitor geometry")
topologyDiagnostics=addon.Viewport:GetTopologyDiagnostics()
assert(topologyDiagnostics.accepted and topologyDiagnostics.status=="READY"
        and topologyDiagnostics.liveWidth==2560 and topologyDiagnostics.liveHeight==1440
        and topologyDiagnostics.canvasWidth==2287 and topologyDiagnostics.canvasHeight==1141,
    "accepted topology diagnostics must preserve the raw stale physical report")

-- Matching aspect alone cannot authorize unrelated physical dimensions.
pw,ph=1920,1080
tm=addon.Viewport:GetMetrics()
assert(not tm.isSpanned and tm.topologyStatus=="MISMATCH",
    "Forever must reject physical reports that match neither selected display")
pw,ph=2560,1440
UIParent.GetWidth=function() return (2560/1440)*1141 end
tm=addon.Viewport:GetMetrics()
assert(not tm.isSpanned and tm.topologyStatus=="MISMATCH",
    "Forever must reject stale topology after restoring a single-monitor canvas")
topologyDiagnostics=addon.Viewport:GetTopologyDiagnostics()
assert(topologyDiagnostics.status=="MISMATCH" and topologyDiagnostics.loaded
    and not topologyDiagnostics.accepted and topologyDiagnostics.expectedWidth==3640
    and topologyDiagnostics.expectedHeight==1816 and topologyDiagnostics.liveWidth==2560
    and topologyDiagnostics.liveHeight==1440,
    "mismatch diagnostics must preserve both expected topology and live dimensions")
addon.isForever=false
UIParent.GetWidth, UIParent.GetHeight = originalGetWidth, originalGetHeight
OffhandCompanionTopology=nil
addon.isForever=true
addon.db.aspectRatioMode="16_9"
OffhandDB.manualCanvases={}
local foreverPreview=addon.Viewport:GetManualPreviewMetrics()
assert(addon.ManualCanvas:RememberFromMetrics(foreverPreview,"Forever manual","MANUAL"))
tm=addon.Viewport:GetMetrics()
assert(tm.isSpanned and tm.topologyStatus=="ABSENT"
        and tm.gamePixelLeft==922 and tm.gamePixelBottom==6
        and tm.gamePixelWidth==1638 and tm.gamePixelHeight==921,
    "Forever must retain manual percentage geometry when Companion topology is absent")
assert(not addon.Viewport:IsSingleScreenRecovery(tm),
    "Forever manual spanning must not enter Companion recovery")
topologyDiagnostics=addon.Viewport:GetTopologyDiagnostics()
assert(topologyDiagnostics.status=="ABSENT" and not topologyDiagnostics.loaded
    and not topologyDiagnostics.accepted,
    "absent topology diagnostics must remain distinct from a mismatch")

-- An absent generated topology is not proof of a manual span. The ordinary
-- one-monitor Forever window observed during live testing must fail safely
-- until the player explicitly remembers a matching independent canvas.
OffhandDB.manualCanvases={}
pw,ph=2114,1353
tm=addon.Viewport:GetMetrics()
assert(not tm.isSpanned and tm.topologyStatus=="ABSENT"
        and tm.manualCanvasState=="MISMATCH"
        and tm.gamePixelWidth==2114 and tm.workspacePixelWidth==0,
    "an unremembered one-monitor window must use safe single-screen geometry")

-- Match the reported equal-landscape manual span. Without a generated
-- CompanionTopology.lua, a 50/50 preset must still confine WorldFrame to the
-- left monitor instead of treating the full window as the game rectangle.
pw,ph=3835,1059
addon.db.layoutPreset="LANDSCAPE_DUAL"
addon.db.primaryPosition="LEFT"
addon.db.deckWidthRatio=0.50
addon.db.aspectRatioMode="16_9"
addon.db.gameBottomPixels=0
OffhandDB.manualCanvases={}
local landscapePreview=addon.Viewport:GetManualPreviewMetrics()
assert(addon.ManualCanvas:RememberFromMetrics(landscapePreview,"Landscape manual","MANUAL"))
tm=addon.Viewport:GetMetrics()
assert(tm.isSpanned and tm.topologyStatus=="ABSENT"
        and tm.gamePixelLeft==0 and tm.gamePixelWidth==1917
        and tm.gamePixelHeight==1059 and tm.workspacePixelWidth==1918,
    "Forever manual dual-landscape geometry must split the spanned client")
addon.Viewport:Apply()
x,y,w,h=worldPixels()
near(x,0); near(y,0); near(w,1917); near(h,1059)

addon.isForever=false
tm=addon.Viewport:GetMetrics()
assert(tm.isSpanned and tm.topologyStatus=="ABSENT",
    "non-Forever clients must retain legacy manual-span geometry")
pw,ph=4000,2560
print("PASS: exact mixed-resolution topology, stale guard, and manual absent-topology spanning")

-- Regression: Blizzard XP scale resets must be repaired before the call returns,
-- without scheduling another full viewport layout or recursively hooking itself.
local timers, combatQueue, combat = {}, {}, false
C_Timer = {After=function(_, fn) timers[#timers+1]=fn end}
InCombatLockdown=function() return combat end
function addon:RunOrQueueCombat(fn)
    if combat then combatQueue[#combatQueue+1]=fn else fn() end
end
function addon:ApplyFullLayout() error('HUD repair rebuilt the full layout') end
function hooksecurefunc(target, method, callback)
    if type(target)=='string' then
        callback=method
        local original=_G[target]
        _G[target]=function(...) original(...); callback(...) end
    else
        local original=target[method]
        target[method]=function(...) original(...); callback(...) end
    end
end
UIParent_ManageFramePositions=function() end
StatusTrackingBarManager=frame(UIParent)
MultiBarBottomLeft=frame(UIParent)
MultiBarBottomRight=frame(UIParent)
StanceBar=frame(UIParent)
ShapeshiftBarFrame=frame(UIParent)
PetActionBar=frame(UIParent)
addon.SeamRedirect:HookFrames()
-- Complete the independent delayed Edit Mode discovery before measuring HUD timers.
while #timers > 0 do table.remove(timers,1)() end
addon.SeamRedirect:AlignHUDFrames()
local expected=StatusTrackingBarManager:GetScale()
local clears=MainMenuBar.clears
for i=1,100 do
    StatusTrackingBarManager:SetScale(1)
    near(StatusTrackingBarManager:GetScale(),expected)
end
assert(#timers==0, 'XP scale correction scheduled a feedback loop')
for i=1,100 do UIParent_ManageFramePositions() end
assert(#timers==1, 'manager notifications were not coalesced')
local callback=table.remove(timers,1); callback()
assert(#timers==0, 'HUD repair scheduled itself')
assert(MainMenuBar.clears==clears, 'unchanged anchors were rewritten')
combat=true
for i=1,100 do StatusTrackingBarManager:SetScale(1) end
addon.SeamRedirect:RequestLayout()
assert(#timers==1)
table.remove(timers,1)()
assert(#combatQueue==1, 'combat recovery was not coalesced')
near(StatusTrackingBarManager:GetScale(),1)
combat=false
combatQueue[1]()
near(StatusTrackingBarManager:GetScale(),expected)
assert(#timers==0)
print('PASS: native scale retained, no HUD feedback, idempotent anchors, combat deferral')

-- Idle Blizzard updates to action bars 2/3 and modern/legacy form bars must
-- restore before SetPoint/SetScale returns, without a visible deferred pass.
combatQueue={}
local bars={MultiBarBottomLeft,MultiBarBottomRight}
-- Form and pet bars belong to native Edit Mode, not the HUD repair loop.
for _,bar in ipairs({StanceBar,ShapeshiftBarFrame,PetActionBar}) do
    assert(not addon.SeamRedirect:IsManagedFrame(bar))
end
for _,bar in ipairs(bars) do
    local wantedScale=bar:GetScale()
    local wanted=bar.points.BOTTOMLEFT
    for i=1,100 do
        bar:SetScale(1)
        near(bar:GetScale(),wantedScale)
        bar:ClearAllPoints()
        bar:SetPoint("CENTER",UIParent,"CENTER",100,200)
        assert(bar:GetNumPoints()==1 and bar.points.BOTTOMLEFT)
        local point=bar.points.BOTTOMLEFT
        assert(point[1]==wanted[1] and point[2]==wanted[2])
        near(point[3],wanted[3]); near(point[4],wanted[4])
    end
end
assert(#timers==0, 'action/form bar repair used a deferred pass')
combat=true
StanceBar:SetScale(1)
addon.SeamRedirect:RequestLayout()
assert(StanceBar:GetScale()==1 and #timers==1)
table.remove(timers,1)()
assert(#combatQueue==1)
combat=false
combatQueue[1]()
near(StanceBar:GetEffectiveScale(),MainMenuBar:GetEffectiveScale())
addon.db.enabled=false
MultiBarBottomLeft:SetScale(1)
assert(MultiBarBottomLeft:GetScale()==1 and #timers==0)
print('PASS: immediate action/form anchors, native scale retained, combat deferral, disabled state')

-- The viewport controls one global baseline; arbitrary addon children inherit it.
addon.db.enabled=true;addon.db.deckWidthRatio=0.36;addon.db.aspectRatioMode="16_9"
OffhandDB.manualCanvases={}
local scalePreview=addon.Viewport:GetManualPreviewMetrics()
assert(addon.ManualCanvas:RememberFromMetrics(scalePreview,"Scale test","MANUAL"))
local writes=0
local worldWrites=0
function UIParent:GetScale() return uiScale end
function UIParent:SetScale(value)
    writes=writes+1;uiScale=value
    -- Simulate reentrant display callbacks during a root scale change.
    addon.Viewport:ApplyGlobalScale()
end
local nativeWorldScale = WorldFrame:GetScale()
local setWorldScale = WorldFrame.SetScale
function WorldFrame:SetScale(value)
    worldWrites=worldWrites+1
    setWorldScale(self,value)
end
local original=uiScale
-- The client CVar can be clamped independently of the actual root scale.
local cvarWrites={}
local worldTextScale=1
local worldTextAvailable=true
local worldTextV2Scale=1
local worldTextV2Available=false
local nameplateSize=5
local friendlyPlayerNames=0
local friendlyPlayerNameWrites={}
local nameplateWidth,nameplateHeight=240,60
local nameplateDimensionWrites=0
local nameplateVisualWrites=0
local nameplateFrame=frame(WorldFrame)
nameplateFrame.scale=0.325
nameplateFrame.width,nameplateFrame.height=240,60
nameplateFrame.unitToken="nameplate1"
local nameplateUnitFrame=frame(nameplateFrame)
nameplateUnitFrame:SetAllPoints(nameplateFrame)
nameplateFrame.UnitFrame=nameplateUnitFrame
local setNameplateVisualScale=nameplateUnitFrame.SetScale
function nameplateUnitFrame:SetScale(value)
    nameplateVisualWrites=nameplateVisualWrites+1
    setNameplateVisualScale(self,value)
end
local friendlyNameplateFrame=frame(WorldFrame)
friendlyNameplateFrame.scale=0.275
friendlyNameplateFrame.width,friendlyNameplateFrame.height=150,45
friendlyNameplateFrame.unitToken="nameplate2"
local friendlyNameplateUnitFrame=frame(friendlyNameplateFrame)
friendlyNameplateUnitFrame:SetAllPoints(friendlyNameplateFrame)
friendlyNameplateUnitFrame.scale=0.8
friendlyNameplateFrame.UnitFrame=friendlyNameplateUnitFrame
C_NamePlate={
    GetNamePlateSize=function() return nameplateWidth,nameplateHeight end,
    GetNamePlates=function() return {nameplateFrame,friendlyNameplateFrame} end,
    SetNamePlateSize=function(width,height)
        nameplateDimensionWrites=nameplateDimensionWrites+1
        nameplateWidth,nameplateHeight=width,height
    end,
}
NamePlateDriverFrame={
    UpdateNamePlateSize=function(_,width,height)
        nameplateWidth,nameplateHeight=width,height
    end,
}
addon.db.originalNameplateSize=3
GetCVar=function(name)
    if name=="uiScale" then return "0.64" end
    if name=="WorldTextScale_v2" then
        return worldTextV2Available and tostring(worldTextV2Scale) or nil
    end
    if name=="WorldTextScale" then
        return worldTextAvailable and tostring(worldTextScale) or nil
    end
    if name=="nameplateSize" then return tostring(nameplateSize) end
    if name=="UnitNameFriendlyPlayerName" then return tostring(friendlyPlayerNames) end
    -- Scaling must preserve player visibility choices even when the legacy
    -- friendly-plate CVar is unavailable.
    if name=="nameplateShowFriends" then return nil end
    if name=="NamePlateHorizontalScale" then return nil end
    if name=="NamePlateVerticalScale" then return nil end
    if name=="nameplateGlobalScale" then return nil end
    return "1"
end
SetCVar=function(name,value)
    cvarWrites[name]=(cvarWrites[name] or 0)+1
    if name=="WorldTextScale_v2" then worldTextV2Scale=tonumber(value) end
    if name=="WorldTextScale" then worldTextScale=tonumber(value) end
    if name=="nameplateSize" then nameplateSize=tonumber(value) end
    if name=="UnitNameFriendlyPlayerName" then
        friendlyPlayerNameWrites[#friendlyPlayerNameWrites+1]=tostring(value)
        -- Retail boolean CVars require their canonical integer token.
        if value=="0" or value=="1" then friendlyPlayerNames=tonumber(value) end
    end
end
addon.isRetail=true
addon.isForever=false
local unknownAddon=frame(UIParent);unknownAddon.scale=1.2
local getSpannedMetrics=addon.Viewport.GetMetrics
addon.Viewport.GetMetrics=function() return {isSpanned=false} end
addon.Viewport:ApplyGlobalScale()
near(friendlyPlayerNames,0)
assert(addon.db.originalFriendlyPlayerName==nil and #friendlyPlayerNameWrites==0,
    "unspanned Offhand changed the player's friendly name visibility")
addon.Viewport.GetMetrics=getSpannedMetrics
addon.Viewport:ApplyGlobalScale()
near(friendlyPlayerNames,0)
assert(#friendlyPlayerNameWrites==0,"spanned scaling forced friendly player names on")
friendlyPlayerNames=1
addon.Viewport:ApplyGlobalScale()
near(friendlyPlayerNames,1)
friendlyPlayerNames=0
addon.Viewport:ApplyGlobalScale()
near(friendlyPlayerNames,0)
assert(#friendlyPlayerNameWrites==0,"scaling overrode a changed player visibility choice")
-- Migrate the old forced-on setting once, then relinquish ownership. A player
-- who already turned names off must never be re-enabled by a stale backup.
addon.db.originalFriendlyPlayerName=0
friendlyPlayerNames=1
addon.Viewport:ApplyGlobalScale()
near(friendlyPlayerNames,0)
assert(addon.db.originalFriendlyPlayerName==nil and #friendlyPlayerNameWrites==1
    and friendlyPlayerNameWrites[1]=="0","legacy forced visibility was not restored once")
addon.db.originalFriendlyPlayerName=1
addon.Viewport:ApplyGlobalScale()
near(friendlyPlayerNames,0)
assert(addon.db.originalFriendlyPlayerName==nil and #friendlyPlayerNameWrites==1,
    "legacy cleanup overwrote the player's newer off preference")
friendlyPlayerNames=1
addon.Viewport:ApplyGlobalScale()
near(friendlyPlayerNames,1)
local expectedHUDScale=1440/2560*0.7
near(uiScale,expectedHUDScale)
near(WorldFrame:GetEffectiveScale(),nativeWorldScale)
near(worldTextScale,expectedHUDScale)
near(nameplateSize,3)
near(nameplateWidth,240)
near(nameplateHeight,60)
near(nameplateFrame:GetScale(),0.325)
near(friendlyNameplateFrame:GetScale(),0.275)
near(addon.Viewport.namePlateCompensationRatio,expectedHUDScale)
near(nameplateUnitFrame:GetEffectiveScale(),expectedHUDScale)
near(friendlyNameplateUnitFrame:GetEffectiveScale(),0.8*expectedHUDScale)
assert(nameplateUnitFrame.allPoints==nil and friendlyNameplateUnitFrame.allPoints==nil,
    "active nameplate UnitFrames retained scale-cancelling SetAllPoints anchors")
near(nameplateUnitFrame:GetWidth(),240)
near(nameplateUnitFrame:GetHeight(),60)
near(friendlyNameplateUnitFrame:GetWidth(),240)
near(friendlyNameplateUnitFrame:GetHeight(),60)
near(unknownAddon:GetEffectiveScale(),uiScale*1.2)
addon.SeamRedirect:AlignHUDFrames()
near(MainMenuBar:GetEffectiveScale(),uiScale)
for i=1,100 do addon.Viewport:ApplyGlobalScale() end
assert(writes==1,"unchanged global scale was rewritten")
assert(worldWrites==0,"native WorldFrame scale was unexpectedly rewritten")
assert(not cvarWrites.uiScale,"layout wrote a clamped uiScale CVar and risks a display feedback loop")
assert(cvarWrites.WorldTextScale==1,"unchanged world text correction was rewritten")
assert(cvarWrites.nameplateSize==1,
    "the prior beta's discrete nameplate setting was not restored exactly once")
assert(nameplateDimensionWrites==0,
    "Offhand changed Blizzard's native nameplate dimensions")
assert(nameplateVisualWrites==1,
    "unchanged visual nameplate compensation was rewritten")
NamePlateDriverFrame:UpdateNamePlateSize(300,75)
near(nameplateWidth,300)
near(nameplateHeight,75)
assert(nameplateDimensionWrites==0,
    "a Blizzard nameplate settings refresh was unexpectedly intercepted")
nameplateUnitFrame:SetScale(1.2)
addon.Viewport:ApplyNamePlateVisualScale(addon.Viewport:GetMetrics())
near(nameplateWidth,300)
near(nameplateHeight,75)
near(nameplateUnitFrame:GetEffectiveScale(),1.2*expectedHUDScale)
assert(nameplateDimensionWrites==0,
    "a Blizzard settings refresh caused Offhand to rewrite native dimensions")
assert(nameplateVisualWrites==3,
    "a Blizzard visual-scale refresh did not establish and compensate a new baseline")
combat=true;addon.db.hudScale=0.65;addon.Viewport:ApplyGlobalScale();assert(writes==1)
combat=false;addon.Viewport:ApplyGlobalScale();assert(writes==2)
near(WorldFrame:GetEffectiveScale(),nativeWorldScale)
near(nameplateUnitFrame:GetEffectiveScale(),1.2*(1440/2560*0.65))
near(worldTextScale,1440/2560*0.65)
assert(nameplateDimensionWrites==0,
    "HUD scale changes rewrote native nameplate dimensions")
assert(addon.Viewport:RestoreNamePlateUnit("nameplate1"),
    "removed nameplate was not restored before pool reuse")
near(nameplateUnitFrame:GetScale(),1.2)
assert(nameplateUnitFrame.allPoints==nameplateFrame,
    "removed nameplate did not recover Blizzard's SetAllPoints contract")
addon.Viewport:ApplyNamePlateVisualScale(addon.Viewport:GetMetrics())
addon.db.enabled=false;addon.Viewport:ApplyGlobalScale();
near(uiScale,original)
near(WorldFrame:GetScale(),nativeWorldScale)
near(worldTextScale,1)
near(nameplateSize,3)
near(friendlyPlayerNames,1)
assert(#friendlyPlayerNameWrites==1,
    "disabling Offhand overwrote the player's current visibility preference")
assert(addon.db.originalFriendlyPlayerName==nil,
    "legacy friendly player-name ownership was retained after migration")
near(nameplateWidth,300)
near(nameplateHeight,75)
near(nameplateFrame:GetScale(),0.325)
near(friendlyNameplateFrame:GetScale(),0.275)
near(nameplateUnitFrame:GetScale(),1.2)
near(friendlyNameplateUnitFrame:GetScale(),0.8)
assert(nameplateUnitFrame.allPoints==nameplateFrame
    and friendlyNameplateUnitFrame.allPoints==friendlyNameplateFrame,
    "disabled layout did not restore Blizzard's pooled nameplate anchors")
assert(cvarWrites.WorldTextScale==3,"original WorldTextScale was not restored exactly once")
assert(cvarWrites.nameplateSize==1,
    "the migrated discrete nameplate setting was unexpectedly rewritten")
assert(nameplateDimensionWrites==0,
    "native nameplate dimensions were unexpectedly changed")
assert(nameplateVisualWrites==7,
    "nameplate visual baseline was not restored exactly once")
assert(worldWrites==1,
    "native WorldFrame scale was unexpectedly changed before restore")

-- World text follows the calculated Mainhand visual baseline only where the
-- physical canvas is taller than Mainhand. Equal-height spans need no automatic
-- correction, but the user fine-tune remains a multiplier in every topology.
local universalMetrics = {
    {name="equal-height side-by-side report", physicalWidth=4480, physicalHeight=1440,
        gamePixelWidth=2560, gamePixelHeight=1440},
    {name="mixed-height side-by-side", physicalWidth=4000, physicalHeight=2560,
        gamePixelWidth=2560, gamePixelHeight=1440},
    {name="vertically stacked", physicalWidth=2560, physicalHeight=2520,
        gamePixelWidth=2560, gamePixelHeight=1440},
    {name="dual 4K-width canvas", physicalWidth=7680, physicalHeight=2160,
        gamePixelWidth=3840, gamePixelHeight=2160},
    {name="single ultrawide split", physicalWidth=5120, physicalHeight=1440,
        gamePixelWidth=2560, gamePixelHeight=1440},
    {name="short Mainhand beside tall workspace", physicalWidth=3360, physicalHeight=2560,
        gamePixelWidth=1920, gamePixelHeight=1080},
}
local nativeGetMetrics = addon.Viewport.GetMetrics
addon.isForever = true
addon.db.hudScale = 0.7
addon.db.worldTextCompensation = true
addon.db.worldTextScale = 1
for _, sample in ipairs(universalMetrics) do
    local calculated = math.max(0.05, math.min(
        sample.gamePixelHeight / sample.physicalHeight,
        sample.gamePixelWidth * 768 / (1100 * sample.physicalHeight))
        * addon.db.hudScale)
    local expectedWorld = math.abs(sample.gamePixelHeight / sample.physicalHeight - 1) <= 0.01
        and addon.db.worldTextScale or calculated * addon.db.worldTextScale
    sample.isSpanned = true
    addon.db.enabled = true
    addon.db.originalWorldTextScale = nil
    addon.Viewport.originalScale = nil
    worldTextScale = 1.25
    addon.Viewport.GetMetrics = function() return sample end
    addon.Viewport:ApplyGlobalScale()
    near(uiScale, calculated)
    near(worldTextScale, 1.25 * expectedWorld)
    local sampleDiagnostics = addon.Viewport:GetPerformanceDiagnostics(sample)
    near(sampleDiagnostics.worldTextCompensationRatio, expectedWorld)
    addon.db.enabled = false
    addon.Viewport:ApplyGlobalScale()
    near(worldTextScale, 1.25)
end
addon.Viewport.GetMetrics = nativeGetMetrics

-- Regression: the reporter's equal-height 5120x1440 span previously returned
-- early with ratio 1, so moving the visible slider to 50% changed no CVar.
local equalHeightMetrics = universalMetrics[5]
addon.db.enabled = true
addon.db.originalWorldTextScale = nil
addon.Viewport.originalScale = nil
worldTextScale = 1
addon.db.worldTextScale = 0.5
addon.Viewport.GetMetrics = function() return equalHeightMetrics end
addon.Viewport:ApplyGlobalScale()
near(worldTextScale, 0.5)
near(addon.Viewport:GetPerformanceDiagnostics(equalHeightMetrics).worldTextCompensationRatio, 0.5)
addon.db.enabled = false
addon.Viewport:ApplyGlobalScale()
near(worldTextScale, 1)
addon.db.worldTextScale = 1
addon.Viewport.GetMetrics = nativeGetMetrics

-- User controls are independent from the global HUD scale: the toggle restores
-- native text while spanned, and fine tuning multiplies only the correction.
local adjustableMetrics = universalMetrics[2]
addon.db.enabled = true
addon.db.originalWorldTextScale = nil
addon.Viewport.originalScale = nil
worldTextScale = 1
addon.Viewport.GetMetrics = function() return adjustableMetrics end
addon.db.worldTextScale = 1.2
addon.Viewport:ApplyGlobalScale()
local adjustableBase = math.max(0.05, math.min(
    adjustableMetrics.gamePixelHeight / adjustableMetrics.physicalHeight,
    adjustableMetrics.gamePixelWidth * 768 / (1100 * adjustableMetrics.physicalHeight))
    * addon.db.hudScale)
near(worldTextScale, adjustableBase * 1.2)
addon.db.worldTextCompensation = false
addon.Viewport:ApplyGlobalScale()
near(worldTextScale, 1)
addon.db.enabled = false
addon.Viewport:ApplyGlobalScale()
addon.db.worldTextCompensation = true
addon.db.worldTextScale = 1
addon.Viewport.GetMetrics = nativeGetMetrics

-- Some clients expose neither supported world-text CVar. Live Forever Beta 22
-- testing also proved that engine-rendered combat/XP text ignores WorldFrame
-- scale, so keep the world root native on any missing-CVar client.
local foreverFallbackMetrics = {
    physicalWidth=4480, physicalHeight=1440,
    gamePixelWidth=2560, gamePixelHeight=1440, isSpanned=true,
}
local foreverExpected = 0.7
local foreverWorldExpected = 1
worldTextAvailable = false
addon.isForever = true
addon.db.enabled = true
addon.db.hudScale = 0.7
addon.db.originalWorldTextScale = nil
addon.Viewport.originalScale = nil
addon.Viewport.GetMetrics = function() return foreverFallbackMetrics end
addon.Viewport:ApplyGlobalScale()
near(uiScale, foreverExpected)
near(WorldFrame:GetScale(), nativeWorldScale)
local fallbackDiagnostics = addon.Viewport:GetPerformanceDiagnostics(foreverFallbackMetrics)
assert(fallbackDiagnostics.worldTextMethod == "UNMANAGED",
    "Forever missing-CVar world text was not reported as unmanaged")
near(fallbackDiagnostics.worldTextCompensationRatio, foreverWorldExpected)
near(fallbackDiagnostics.worldFrameLocalScale, nativeWorldScale)
addon.db.enabled = false
addon.Viewport:ApplyGlobalScale()
near(WorldFrame:GetScale(), nativeWorldScale)

-- Forever exposes the native control as WorldTextScale_v2. Prefer it over the
-- legacy spelling, record the selected key, and restore the same key exactly.
worldTextV2Available = true
worldTextV2Scale = 1
addon.db.enabled = true
addon.Viewport.originalScale = nil
addon.Viewport.GetMetrics = function() return foreverFallbackMetrics end
addon.Viewport:ApplyGlobalScale()
near(worldTextV2Scale, foreverWorldExpected)
assert(addon.db.originalWorldTextScaleCVar == "WorldTextScale_v2",
    "versioned world-text CVar was not selected")
local selectedWorldTextCVar, selectedWorldTextValue =
    addon.Viewport:GetWorldTextScaleControl()
assert(selectedWorldTextCVar == "WorldTextScale_v2",
    "public world-text capability did not report the versioned control")
near(selectedWorldTextValue, foreverWorldExpected)
local versionedDiagnostics = addon.Viewport:GetPerformanceDiagnostics(foreverFallbackMetrics)
assert(versionedDiagnostics.worldTextMethod == "CVAR"
    and versionedDiagnostics.worldTextScaleCVar == "WorldTextScale_v2",
    "versioned world-text CVar diagnostics were not reported")
addon.db.enabled = false
addon.Viewport:ApplyGlobalScale()
near(worldTextV2Scale, 1)
assert(addon.db.originalWorldTextScaleCVar == nil,
    "versioned world-text CVar ownership was not released")
-- Forever 71542. A 50% preference on two 2560x1440 displays must be
-- applied once to the original setting, independently of the HUD slider.
do
    local before = cvarWrites.WorldTextScale_v2 or 0
    worldTextV2Scale = 1.2
    addon.Viewport.GetMetrics = function() return equalHeightMetrics end
    addon.db.enabled, addon.db.worldTextScale = true, 0.5
    for _, hud in ipairs({0.70, 0.64, 0.70}) do
        addon.db.hudScale = hud
        addon.Viewport:ApplyGlobalScale()
        near(uiScale, hud)
        near(worldTextV2Scale, 0.6)
        local diag = addon.Viewport:GetWorldTextDiagnostics(equalHeightMetrics)
        near(diag.originalWorldTextScale, 1.2)
        near(diag.worldTextCompensationRatio, 0.5)
    end
    assert(cvarWrites.WorldTextScale_v2 == before + 1, "HUD changes rewrote world text")
    addon.db.worldTextCompensation = false
    addon.Viewport:ApplyGlobalScale()
    near(worldTextV2Scale, 1.2)
    addon.db.worldTextCompensation = true
    addon.Viewport:ApplyGlobalScale()
    near(worldTextV2Scale, 0.6)
    for _, setting in ipairs({0.10, 0.25, 0.26, 0.40, 0.50, 1, 1.50, 2}) do
        local expected = math.max(0.25, math.min(1.50, setting))
        addon.db.worldTextScale = setting
        addon.Viewport:ApplyGlobalScale()
        near(worldTextV2Scale, 1.2 * expected)
        near(uiScale, 0.70)
        local diag = addon.Viewport:GetWorldTextDiagnostics(equalHeightMetrics)
        assert(diag.worldTextFineTune == expected and diag.worldTextCompensationRatio == expected)
        assert(addon.Viewport:GetPerformanceDiagnostics(equalHeightMetrics).worldTextFineTune == expected)
        assert(addon.db.worldTextScale == setting, "reading the multiplier changed the saved preference")
    end
    addon.db.worldTextScale = 0.25
    addon.Viewport.GetMetrics = function() return universalMetrics[2] end
    addon.Viewport:ApplyGlobalScale()
    near(uiScale, 0.70 * 1440 / 2560)
    assert(math.abs(worldTextV2Scale - 1.2 * 0.25 * 0.70 * 1440 / 2560) < 0.00001,
        "portrait world text must apply the fine tuning once after the height correction")
    addon.Viewport.GetMetrics = function() return {isSpanned = false} end
    addon.Viewport:ApplyGlobalScale()
    near(worldTextV2Scale, 1.2)
    assert(addon.db.originalWorldTextScale == nil and addon.db.originalWorldTextScaleCVar == nil)
    addon.db.enabled, addon.db.worldTextScale = false, 1
    addon.Viewport.GetMetrics = function() return foreverFallbackMetrics end
end
worldTextV2Available = false

-- A hybrid client can retain GetCVar while exposing WorldTextScale only through
-- C_CVar. The namespaced value must win over the legacy nil and avoid fallback.
local namespacedWorldTextScale = 1
C_CVar = {
    GetCVar = function(name)
        return name == "WorldTextScale" and tostring(namespacedWorldTextScale) or nil
    end,
    SetCVar = function(name, value)
        if name == "WorldTextScale" then namespacedWorldTextScale = tonumber(value) end
    end,
}
addon.db.enabled = true
addon.Viewport.originalScale = nil
addon.Viewport.GetMetrics = function() return foreverFallbackMetrics end
addon.Viewport:ApplyGlobalScale()
near(WorldFrame:GetScale(), nativeWorldScale)
near(namespacedWorldTextScale, foreverWorldExpected)
assert(addon.Viewport:GetPerformanceDiagnostics(foreverFallbackMetrics).worldTextMethod
    == "CVAR", "namespaced-only WorldTextScale did not prevent root fallback")
addon.db.enabled = false
addon.Viewport:ApplyGlobalScale()
near(namespacedWorldTextScale, 1)
C_CVar = nil

addon.isForever = false
addon.db.enabled = true
addon.Viewport.originalScale = nil
addon.Viewport.GetMetrics = function() return foreverFallbackMetrics end
addon.Viewport:ApplyGlobalScale()
near(WorldFrame:GetScale(), nativeWorldScale)
assert(addon.Viewport:GetPerformanceDiagnostics(foreverFallbackMetrics).worldTextMethod
    == "UNMANAGED", "non-Forever missing-CVar client unexpectedly scaled WorldFrame")
addon.db.enabled = false
addon.Viewport:ApplyGlobalScale()
worldTextAvailable = true
addon.Viewport.GetMetrics = nativeGetMetrics
print("PASS: inherited global baseline, addon relative scales, no repeated writes, recursion/combat guards, restore")

-- Support output must not replace the saved validation snapshot. Existing
-- callers that intentionally record a geometry check retain that behavior.
local originalWorld = WorldFrame
WorldFrame = {GetRect=function()return 0,0,100,200 end,GetEffectiveScale=function()return 1 end}
addon.Viewport.GetMetrics = function()return {physicalHeight=768,gamePixelLeft=0,
    gamePixelBottom=0,gamePixelWidth=100,gamePixelHeight=200}end
local previousCheck = {marker='existing validation'}
addon.db.lastGeometryCheck = previousCheck
local readOnly = addon.Viewport:CaptureDiagnostics(false)
assert(readOnly.viewportMatches and addon.db.lastGeometryCheck == previousCheck,
    'read-only diagnostics overwrote the saved validation snapshot')
local recorded = addon.Viewport:CaptureDiagnostics()
assert(recorded.viewportMatches and addon.db.lastGeometryCheck == recorded,
    'intentional geometry recording lost its existing default')
WorldFrame = originalWorld
addon.Viewport.GetMetrics = nativeGetMetrics
print('PASS: read-only support geometry and retained explicit validation recording')

-- Exercise actual Companion geometry and the native Forever scale together.
-- Work area restores retain the loaded bridge, with a smaller client canvas.
addon.isForever, addon.isRetail, addon.ManualCanvas = true, false, nil
addon.db = {enabled=true, hudScale=0.70, hudScaleExplicit=false}
worldTextV2Available, worldTextV2Scale = true, 1
local searches = 0
C_NamePlate.GetNamePlates = function() searches = searches + 1; return {} end
C_Timer.After = function(_, fn) fn() end
for _, size in ipairs({
    -- Mainhand w/h, workspace w/h, restored client w/h, side, scale
    {2560,1440,2560,1440,2530,1353,"RIGHT",0.64},
    {2560,1440,2560,1440,2560,1369,"LEFT",0.64},
    {1920,1080,1920,1080,1890,993,"RIGHT",0.80},
    {3840,2160,2560,1440,3810,2073,"LEFT",1},
    {2560,1440,1440,2560,2530,1353,"RIGHT",0.64},
    {2560,1440,1920,1080,2530,1353,"TOP",0.75},
}) do
    local gw,gh,ww,wh,rw,rh,side,scale = unpack(size)
    local gx,gy = side == "RIGHT" and ww or 0, side == "TOP" and wh or 0
    pw = side == "TOP" and math.max(gw,ww) or gw+ww
    ph = side == "TOP" and gh+wh or math.max(gh,wh)
    uiScale = scale
    OffhandCompanionTopology = {
        schema=1, mode="DUAL_DISPLAY", physicalWidth=pw, physicalHeight=ph,
        game={x=gx,y=gy,width=gw,height=gh},
        workspace={x=side == "LEFT" and gw or 0,y=0,width=ww,height=wh},
    }
    local roots,world,text,plates = writes,worldWrites,cvarWrites.WorldTextScale_v2 or 0,searches
    addon._displayGeometryTransitionActive = true
    for i = 1, 5 do addon.Viewport:ScheduleNamePlateVisualScale() end
    assert(searches == plates, "nameplates were enumerated against interim geometry")
    addon.Viewport:ApplyGlobalScale()
    assert(searches == plates+1, "settled scale missed the nameplate refresh")
    addon._displayGeometryTransitionActive = false
    addon.Viewport:Apply()
    local l,b,w,h = worldPixels()
    near(l,gx); near(b,gy); near(w,gw); near(h,gh)
    near(uiScale,scale*gh/ph)
    local mixed = gh ~= ph
    near(worldTextV2Scale,mixed and uiScale or 1)
    pw,ph = rw,rh
    assert(not addon.Viewport:GetMetrics().isSpanned, "stale bridge accepted after restore")
    addon.Viewport:ApplyGlobalScale()
    addon.Viewport:Apply()
    near(uiScale,scale); near(worldTextV2Scale,1)
    assert(WorldFrame.allPoints == UIParent and worldWrites == world,
        "restore wrote native world scale or left renderer constrained")
    assert(writes-roots == (mixed and 2 or 0), "extra root scale write during restore")
    assert((cvarWrites.WorldTextScale_v2 or 0)-text == (mixed and 2 or 0),
        "extra world-text write during restore")
end
print("PASS: Forever native-scale Companion spans and full work-area restores across six geometries")

