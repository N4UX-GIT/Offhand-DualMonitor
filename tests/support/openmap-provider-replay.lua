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
function Frame:GetHeight() return self.height end
function Frame:GetWidth() return self.width end
function Frame:SetHeight(height) self.height = height end
function Frame:SetSize(width, height) self.width, self.height = width, height end
function Frame:GetScale() return self.scale end
function Frame:SetScale(scale) self.scale = scale end
function Frame:GetEffectiveScale() return self.scale * UIParent:GetEffectiveScale() end
function Frame:SetPoint(...) self.point = {...} end
function Frame:GetPoint() if self.point then return unpack(self.point) end end
function Frame:ClearAllPoints() self.point = nil end
function Frame:GetNumPoints() return self.point and 1 or 0 end
function Frame:GetLeft()
    local point, _, relativePoint, x = self:GetPoint()
    assert(relativePoint == "BOTTOMLEFT", "unmodeled relative anchor")
    if point == "TOP" then return x - self.width/2 end
    assert(point == "TOPLEFT", "unmodeled map anchor")
    return x
end
function Frame:GetRight() return self:GetLeft() + self.width end
function Frame:GetTop() return self.point[5] end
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
local module = {db=db, defaults={}, Skipped=function(feature) return feature == "WindowGrips" end}
local ns = {version=version, L={}, RegisterEvent=noop, Safe={}}
function ns:GetModule(name) assert(name=="worldmap"); return module end
function ns.Safe.Finite(...)
    for _, n in ipairs({...}) do
        if type(n) ~= "number" or n ~= n or math.abs(n) == math.huge then return false end
    end
    return true
end

local vendor = {
    type=type, next=next, pairs=pairs, ipairs=ipairs, pcall=pcall, setmetatable=setmetatable, math=math,
    UIParent=UIParent, CreateFrame=newFrame, InCombatLockdown=InCombatLockdown,
    C_Timer={After=function(delay, fn) assert(delay==0); timers[#timers+1]=fn end},
    hooksecurefunc=function(obj, name, fn)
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
print("PASS: OpenMap " .. version .. mode .. " Window.lua placement, quest toggle, reopen and late span")
