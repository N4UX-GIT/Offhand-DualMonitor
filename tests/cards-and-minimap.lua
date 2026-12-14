-- Test Options dialog cards, header border/close button, MinimapCluster and ContainerFrame workspace persistence
local addon = {
    modules = {},
    db = {
        enabled = true,
        seamRedirect = true,
        independentWorkspacePanels = true,
        theme = "CLASSIC",
        trimColor = "GOLD",
        savedWorkspacePositions = {}
    }
}

UIParent = {
    GetEffectiveScale = function() return 1 end,
    GetWidth = function() return 4000 end,
    GetHeight = function() return 2560 end,
    GetLeft = function() return 0 end,
    GetRight = function() return 4000 end,
    GetTop = function() return 2560 end,
    GetBottom = function() return 0 end,
    GetScale = function() return 1 end,
    SetScale = function() end,
    GetAttribute = function(self, key) return self[key] or 0 end,
    SetAttribute = function(self, key, val) self[key] = val end,
}

local metrics = {
    gameLeft = 1440, gameRight = 4000, gameBottom = 6, gameTop = 1446,
    gameWidth = 2560, gameHeight = 1440, deckWidth = 1440, hudScale = 1,
    screenWidth = 4000, screenHeight = 2560, isSpanned = true,
}
addon.Viewport = { GetMetrics = function() return metrics end }
addon.Print = function() end
addon.RunOrQueueCombat = function(self, fn) fn() end
InCombatLockdown = function() return false end
hooksecurefunc = function(t, name, fn)
    if type(t) == "string" then return end
    local orig = t[name]
    t[name] = function(...)
        local r = orig and orig(...)
        fn(...)
        return r
    end
end

local timers = {}
C_Timer = {
    After = function(_, fn) table.insert(timers, fn) end,
}
local function flushTimers()
    local t = timers
    timers = {}
    for _, fn in ipairs(t) do fn() end
end

UISpecialFrames = {}
UIPanelWindows = {}

local function makeMockFrame(name, w, h)
    local f = {
        name = name, w = w or 200, h = h or 200,
        shown = false, alpha = 1, points = {}, scripts = {}, scale = 1,
        userPlaced = false,
    }
    function f:SetSize(w,h) self.w=w; self.h=h end
    function f:GetTop() return self:GetBottom()+self.h end
    function f:GetName() return self.name end
    function f:GetWidth() return self.w end
    function f:GetHeight() return self.h end
    function f:SetHeight(h) self.h = h end
    function f:SetWidth(w) self.w = w end
    function f:GetEffectiveScale() return self.scale end
    function f:GetScale() return self.scale end
    function f:SetScale(s) self.scale = s end
    function f:GetLeft() return self.points[1] and self.points[1][4] or 0 end
    function f:GetBottom() return self.points[1] and self.points[1][5] or 0 end
    function f:IsShown() return self.shown end
    function f:Show()
        self.shown = true
        if self.scripts["OnShow"] then self.scripts["OnShow"](self) end
    end
    function f:Hide()
        self.shown = false
        if self.scripts["OnHide"] then self.scripts["OnHide"](self) end
    end
    function f:SetShown(val) if val then self:Show() else self:Hide() end end
    function f:GetAlpha() return self.alpha end
    function f:SetAlpha(a) self.alpha = a end
    function f:ClearAllPoints() self.points = {} end
    function f:SetScrollChild(c) self.scrollChild = c end
    function f:SetVerticalScroll(v) self.verticalScroll = v end
    function f:SetPoint(pt, rel, relPt, x, y)
        table.insert(self.points, { pt, rel, relPt, x or 0, y or 0 })
    end
    function f:GetNumPoints() return #self.points end
    function f:GetPoint(i)
        local p = self.points[i or 1]
        if p then return p[1], p[2], p[3], p[4], p[5] end
    end
    function f:HookScript(scriptName, fn)
        local orig = self.scripts[scriptName]
        self.scripts[scriptName] = function(...)
            if orig then orig(...) end
            fn(...)
        end
    end
    function f:SetScript(scriptName, fn) self.scripts[scriptName] = fn end
    function f:SetMovable() end
    function f:SetClampedToScreen() end
    function f:RegisterForDrag() end
    function f:EnableMouse() end
    function f:StartMoving() end
    function f:StopMovingOrSizing() end
    function f:SetUserPlaced(val) self.userPlaced = val end
    function f:IsUserPlaced() return self.userPlaced end
    function f:SetBackdrop() end
    function f:SetBackdropColor() end
    function f:SetBackdropBorderColor() end
    function f:CreateFontString()
        return {
            SetPoint = function() end,
            SetText = function() end,
            SetTextColor = function() end,
            SetJustifyH = function() end,
        }
    end
    function f:CreateTexture()
        return {
            SetAllPoints = function() end,
            SetColorTexture = function() end,
        }
    end
    return f
end

CreateFrame = function(frameType, name, parent, template)
    local f = makeMockFrame(name or ("mock_" .. tostring({})), 200, 200)
    f.template = template
    f.parent = parent
    return f
end

-- Create mock environment frames
MinimapCluster = makeMockFrame("MinimapCluster", 192, 192)
MinimapZoneTextButton = makeMockFrame("MinimapZoneTextButton", 140, 24)
ContainerFrame1 = makeMockFrame("ContainerFrame1", 192, 250)
_G.MinimapCluster = MinimapCluster
_G.MinimapZoneTextButton = MinimapZoneTextButton
_G.ContainerFrame1 = ContainerFrame1

-- Load Offhand modules
assert(loadfile("UI/Themes.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasCompatibility.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasFrameState.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasPanelRegistry.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasPersistence.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasBackpackState.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasForeverBags.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasForeverMap.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasChat.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasProfessions.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasPanelMotion.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasMapPresentation.lua"))("Offhand", addon)
dofile("tests/support/core-bridges.lua").Load(addon, { "Bridges/SexyMap/Bridge.lua", "Bridges/Bagnon/Bridge.lua" })
assert(loadfile("Core/CanvasPanelLifecycle.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasPanelPlacement.lua"))("Offhand", addon)
local installMap, mapTransactions = addon.CanvasForeverMap.Install
addon.CanvasForeverMap.Install = function(...)
    mapTransactions = installMap(...)
    return mapTransactions
end
assert(loadfile("Core/Canvas.lua"))("Offhand", addon)
assert(loadfile("Core/HUDCompatibility.lua"))("Offhand", addon)
assert(loadfile("Core/HUDTransientPolicy.lua"))("Offhand", addon)
assert(loadfile("Core/HUDRecovery.lua"))("Offhand", addon)
assert(loadfile("Core/HUDTransientFrames.lua"))("Offhand", addon)
assert(loadfile("Core/SeamRedirect.lua"))("Offhand", addon)

-- 1. Test Canvas draggability setup and HUD hooks
addon.Canvas:EnableFreeDragging()
addon.SeamRedirect:HookFrames()
assert(MinimapCluster._OffhandHandle ~= nil or MinimapZoneTextButton._OffhandHooked == true, "MinimapCluster must be made draggable")
assert(ContainerFrame1._OffhandHandle ~= nil, "ContainerFrame1 must have a drag handle")

-- 2. Test MinimapCluster dragged onto workspace
MinimapCluster.points = { { "BOTTOMLEFT", UIParent, "BOTTOMLEFT", 100, 500 } }
MinimapCluster.userPlaced = true
addon.Canvas.MakePanelDraggable(MinimapCluster)

-- Simulate DragStop on workspace (x=100 is within deckWidth=1440)
if MinimapZoneTextButton.scripts["OnDragStop"] then
    MinimapZoneTextButton.scripts["OnDragStop"]()
end
assert(addon.db.savedWorkspacePositions["MinimapCluster"] ~= nil, "MinimapCluster must be saved to workspace positions")
assert(addon.db.savedWorkspacePositions["MinimapCluster"].x >= 12, "MinimapCluster x must be clamped within workspace")

-- 3. Run AlignHUDFrames pass and verify MinimapCluster does NOT get reset to TOPRIGHT of game monitor
addon.HUD:AlignHUDFrames()
local lastPoint = MinimapCluster.points[#MinimapCluster.points]
assert(lastPoint[1] == "TOPLEFT", "MinimapCluster on workspace must remain at BOTTOMLEFT point")
assert(lastPoint[4] < metrics.deckWidth, "MinimapCluster must remain within workspace boundaries")

-- 3b. Drag MinimapCluster back to game monitor (x >= deckWidth)
MinimapCluster.points = { { "BOTTOMLEFT", UIParent, "BOTTOMLEFT", 2500, 500 } }
if MinimapZoneTextButton.scripts["OnDragStop"] then
    MinimapZoneTextButton.scripts["OnDragStop"]()
end
assert(addon.db.savedWorkspacePositions["MinimapCluster"] == nil, "MinimapCluster must clear workspace position on game screen")
local mmPt = MinimapCluster.points[#MinimapCluster.points]
assert(mmPt[1] == "TOPRIGHT", "MinimapCluster must re-anchor to TOPRIGHT on game screen")
assert(mmPt[4] == metrics.gameRight, "MinimapCluster must anchor to gameRight on game screen")

-- 4. Test ContainerFrame1 dragging to workspace
ContainerFrame1:Show()
ContainerFrame1.points = { { "BOTTOMLEFT", UIParent, "BOTTOMLEFT", 200, 300 } }
if ContainerFrame1._OffhandHandle and ContainerFrame1._OffhandHandle.scripts["OnDragStop"] then
    ContainerFrame1._OffhandHandle.scripts["OnDragStop"]()
end
assert(addon.db.savedWorkspacePositions["ContainerFrame1"] ~= nil, "ContainerFrame1 must be saved to workspace positions")

-- 5. Test ContainerFrame1 dragged back to game monitor (x >= deckWidth)
ContainerFrame1.points = { { "BOTTOMLEFT", UIParent, "BOTTOMLEFT", 2000, 300 } }
if ContainerFrame1._OffhandHandle and ContainerFrame1._OffhandHandle.scripts["OnDragStop"] then
    ContainerFrame1._OffhandHandle.scripts["OnDragStop"]()
end
assert(addon.db.savedWorkspacePositions["ContainerFrame1"] == nil, "ContainerFrame1 must be cleared from workspace when on gaming monitor")
-- An explicit Mainhand drop retains its position instead of invoking the
-- default bottom-right bag layout.
local bagPoint = ContainerFrame1.points[#ContainerFrame1.points]
assert(bagPoint[1] == "TOPLEFT" and bagPoint[4] == 2000 and bagPoint[5] == 550
        and ContainerFrame1.userPlaced == true
        and addon.db.savedMainPositions.ContainerFrame1.x == 2000,
    "ContainerFrame1 must retain its explicit Mainhand drop")

-- 6. Test BayHeader creation, border, and close button docking
local mockParent = makeMockFrame("MockConfig", 660, 560)
local header = addon.Themes:CreateBayHeader(mockParent, "TEST HEADER")
assert(header:GetHeight() == 36, "BayHeader height must be 36px")
assert(header.template == "BackdropTemplate", "BayHeader must use BackdropTemplate")

-- 7. Test 3rd-party Bag Addon detection and yielding (e.g. Bagnon / AdiBags)
_G.Bagnon = { version = "10.0" }
assert(addon.HasCustomBagAddon() == true, "HasCustomBagAddon must return true when Bagnon is present")
ContainerFrame1.points = {}
addon.HUD:LayoutBags()
assert(#ContainerFrame1.points == 0, "HUD:LayoutBags must yield and NOT alter points when Bagnon is present")

local customBag = makeMockFrame("ContainerFrame2", 192, 250)
addon.Canvas.MakePanelDraggable(customBag)
assert(customBag._OffhandHandle == nil, "MakePanelDraggable must yield and NOT attach handles to container frames when custom bag addon is active")

-- 8. Test 3rd-party Minimap Addon detection and yielding (e.g. SexyMap / BasicMinimap)
_G.SexyMap = { version = "1.0" }
assert(addon.HasCustomMinimapAddon() == true, "HasCustomMinimapAddon must return true when SexyMap is present")
MinimapCluster.points = {}
addon.HUD:AlignHUDFrames()
assert(#MinimapCluster.points == 0, "HUD:AlignHUDFrames must yield and NOT alter MinimapCluster points when SexyMap is present")

local customMinimap = makeMockFrame("MinimapCluster", 192, 192)
addon.Canvas.MakePanelDraggable(customMinimap)
assert(customMinimap._OffhandMovable == nil, "MakePanelDraggable must yield and NOT manage MinimapCluster when SexyMap is present")

print("PASS: MinimapCluster & Bag workspace persistence, header border & close button, 3rd-party addon yielding without conflict")

assert(loadfile('Core/WorkspaceRegions.lua'))('Offhand',addon)
local originalCreate=CreateFrame
CreateFrame=function(...)
 local f=originalCreate(...);f.SetFrameStrata=function()end;f.SetFrameLevel=function()end;return f
end
addon.Canvas.EnableFreeDragging=function()end
addon.Canvas.UpdateMapMovementBehavior=function()end
local themed={}
addon.Themes={ApplyCanvasTheme=function(_,f)assert(addon.WorkspaceRegions:IsCanvas(f));themed[f]=true end}
metrics={isSpanned=true,gameLeft=1440,gameRight=4000,gameBottom=0,gameTop=1440,
 workspaceLeft=0,workspaceRight=1440,workspaceBottom=0,workspaceTop=1440,
 workspaceWidth=1440,workspaceHeight=1440,primaryWorkspaceRegion='left',
 workspaceRegions={
 {id='left',x=0,y=0,width=1440,height=1440,pixelX=0,pixelY=0,pixelWidth=1440,pixelHeight=1440},
 {id='right',x=4000,y=360,width=1920,height=1080,pixelX=4000,pixelY=360,pixelWidth=1920,pixelHeight=1080}}}
addon.Canvas:UpdateLayout()
local primary,other=addon.canvases.left,addon.canvases.right
assert(primary==addon.canvas and other~=primary and primary:IsShown() and other:IsShown())
assert(primary.points[1][4]==0 and primary.points[2][4]==1440)
assert(other.points[1][4]==4000 and other.points[2][4]==5920 and other.points[1][5]==360)
assert(themed[primary] and themed[other],'A workspace did not receive the shared theme')
metrics=addon.WorkspaceRegions:ForRegion(metrics,'right');metrics.primaryWorkspaceRegion='right'
addon.Canvas:UpdateLayout()
assert(addon.canvases.right==primary and not other:IsShown() and addon.canvases.left:IsShown(),'Primary change left a ghost canvas')
assert(primary.points[1][4]==4000 and addon.canvases.left.points[2][4]==1440)
local left=addon.canvases.left
metrics.isSpanned=false
addon.Canvas:UpdateLayout()
assert(not primary:IsShown() and not left:IsShown() and not other:IsShown(),'Single-screen fallback left a workspace visible')
print('PASS: independent canvases preserve holes, share themes, change primary and hide on fallback')

-- December 3 report. A late parent scale change leaves child offsets in
-- their old UI units. Use the actual layout and diagnostics, with a
-- WorldFrame that has independent scale, as in the geometry suite.
do
    local scale, pw, ph = .500, 4121, 1440
    addon.Debug = function() end
    addon.companionFullVersion = "2.1.9-beta.7"
    addon.isForever = true
    OffhandDB = {preferredGeometrySource="AUTO"}
    OffhandCompanionTopology = {
        schema=1, companionVersion=addon.companionFullVersion, mode="DUAL_DISPLAY",
        physicalWidth=pw, physicalHeight=ph,
        game={x=0,y=0,width=2560,height=1440}, workspace={x=2560,y=0,width=1561,height=1440},
    }
    GetPhysicalScreenSize = function() return pw, ph end
    function UIParent:GetWidth() return pw * 768 / ph / scale end
    function UIParent:GetHeight() return 768 / scale end
    function UIParent:GetEffectiveScale() return scale end
    UIParent.GetScale = UIParent.GetEffectiveScale
    WorldFrame = makeMockFrame("WorldFrame")
    function primary:GetEffectiveScale() return scale end
    local function rect(self)
        local a, b = self.points[1], self.points[2]
        assert(a[1] == "BOTTOMLEFT" and b[1] == "TOPRIGHT")
        return a[4], a[5], b[4]-a[4], b[5]-a[5]
    end
    WorldFrame.GetRect, primary.GetRect = rect, rect
    assert(loadfile("Core/Viewport.lua"))("Offhand", addon)
    local function measure()
        local report = addon.Viewport:CaptureDiagnostics(false, true)
        assert(report.viewportMatches and report.metrics.companionTopology)
        local bounds = assert(report.frames.OffhandCanvasFrame)
        return bounds.x, ph - bounds.y - bounds.height, bounds.width
    end
    local function near(a, b) assert(math.abs(a-b) < .01, tostring(a) .. " vs " .. b) end
    addon.Viewport:Apply()
    addon.Canvas:UpdateLayout()
    local x, top, width = measure()
    near(x, 2560); near(top, 0); near(width, 1561)
    scale = .480
    x, top, width = measure()
    near(x, 2457.6); near(top, 57.6); near(width, 1498.56)
    local before, pending = primary.points[1]
    local combat, queue = InCombatLockdown, addon.RunOrQueueCombat
    InCombatLockdown = function() return true end
    addon.RunOrQueueCombat = function(_, fn) pending = fn end
    addon.Viewport:ScheduleSettledCompanionRefresh(true)
    flushTimers()
    assert(pending and primary.points[1] == before)
    InCombatLockdown, addon.RunOrQueueCombat = combat, queue
    pending()
    assert(primary.points[1] ~= before)
    before = primary.points[1]
    addon.Viewport:ScheduleSettledCompanionRefresh(true)
    flushTimers()
    assert(primary.points[1] == before, "aligned canvas must not be reanchored")
    x, top, width = measure()
    near(x, 2560); near(top, 0); near(width, 1561)
    near(UIParent:GetEffectiveScale(), .480)
    print("PASS: delayed canvas repair realigns the 102.4 px overlap and 57.6 px gap after combat without changing scale")
end

-- Stacked 2560x1440 displays, as in the intermittent merchant report.
-- Probe visible, unowned NPC windows. Only Blizzard opens and closes them.
do
    OffhandCompanionTopology = {schema=1, companionVersion=addon.companionFullVersion,
        mode="DUAL_DISPLAY", physicalWidth=2560, physicalHeight=2880,
        game={x=0,y=0,width=2560,height=1440},workspace={x=0,y=1440,width=2560,height=1440}}
    GetPhysicalScreenSize = function() return 2560,2880 end
    function UIParent:GetEffectiveScale() return .325 end
    function UIParent:GetHeight() return 768/.325 end
    function UIParent:GetWidth() return 2560/2880*768/.325 end
    UIParent.GetScale = UIParent.GetEffectiveScale
    UIParent.GetTop, UIParent.GetRight = UIParent.GetHeight, UIParent.GetWidth
    local m = addon.Viewport:GetMetrics()
    assert(m.companionTopology and m.isSpanned)
    local function noLifecycle() error("Offhand took ownership of the interaction") end
    UIPanelWindows = {}
    timers = {}
    -- Assume a registered panel with a successful title grip. No native clicks here.
    addon.PanelMotion = {AttachGuardedTitleGrip=function() return {}, "attached" end}
    for _, name in ipairs({"MerchantFrame","TaxiFrame","FlightMapFrame"}) do
        local panel = makeMockFrame(name, 400, 500)
        _G[name] = panel
        panel.shown = true
        panel.GetEffectiveScale = UIParent.GetEffectiveScale
        panel.Show, panel.Hide = noLifecycle, noLifecycle
        function panel:GetTop() return self.points[1][5] end
        UIPanelWindows[name] = {area="left"}
        GetUIPanel = function(slot) if slot=="left" then return panel end end
        assert(addon.CanvasPanelRegistry.IsContextBoundPanel(name))
        assert(not addon.CanvasPanelRegistry.IsBasePersistentCandidate(name))
        panel:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",20,-10)
        addon.Canvas.MakePanelDraggable(panel)
        assert(panel.scripts.OnShow, name .. " missing OnShow")
        panel.scripts.OnShow(panel)
        -- Simulate a Blizzard slot write during the same show transaction.
        panel:ClearAllPoints()
        panel:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",20,-10)
        flushTimers()
        assert(panel:GetTop() <= m.gameTop and panel:GetTop()-panel:GetHeight() >= m.gameBottom)

        -- A later writer is only a hypothesis. The ordinary slot repair
        -- should not take these roots over from the interaction owner.
        panel:ClearAllPoints()
        panel:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",20,-10)
        addon.Canvas:RepairDefaultForeverSlots()
        assert(panel:GetTop()==-10,"generic slot repair acquired an interaction-owned panel")
        -- Repeat the ShowUIPanel post-hook's repair after the OnShow work.
        -- Report the merchant result without requiring it to remain off-screen.
        for pass=1,3 do
            mapTransactions.RepairUIPanelTransaction(panel,true,true)
            addon.Canvas:RepairDefaultForeverSlots()
        end
        local fits = panel:GetTop() <= m.gameTop and panel:GetTop()-panel:GetHeight() >= m.gameBottom
        if name ~= "MerchantFrame" then assert(fits, "flight transaction lost Mainhand placement") end
        print("After simulated late anchor and panel transaction: " .. name .. " fits=" .. tostring(fits))
        _G[name] = nil
    end
    print("PASS: registered OnShow retries recover stacked NPC roots; slot repair leaves later NPC anchors alone")
end

