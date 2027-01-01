-- Simulated Forever 1.60.1.71542. The native points and widths come from
-- the Modern preset. This test checks clamp math, not the native renderer.
local addon = {isForever=true, db={enabled=true}}
local locked = false
InCombatLockdown = function() return locked end
UIParent = {
    GetWidth=function() return 4266.666 end, GetHeight=function() return 1200 end,
    GetEffectiveScale=function() return .64 end,
}
assert(loadfile("Core/MainhandGeometry.lua"))("Offhand", addon)
assert(loadfile("Core/Mainhand.lua"))("Offhand", addon)
local main = addon.Mainhand
local rect = {isSpanned=true, left=2133.333, right=4266.666, bottom=0, top=1200}
local root = {insets={-5, 6, 7, -8}, clamped=false, x=0, y=175, scale=.64}
local writes, anchorWrites = 0, 0
function root:GetPoint() return "BOTTOM", UIParent, "BOTTOM", self.x, self.y end
function root:GetNumPoints() return 1 end
function root:GetWidth() return 573 end
function root:GetEffectiveScale() return self.scale end
function root:IsForbidden() return self.forbidden end
function root:IsProtected() return true end
function root:CanChangeProtectedState() return not self.blocked end
function root:IsUserPlaced() return self.placed end
function root:GetClampRectInsets() return unpack(self.insets) end
function root:IsClampedToScreen() return self.clamped end
function root:SetClampRectInsets(...) self.insets, writes = {...}, writes+1 end
function root:SetClampedToScreen(value)
    if self.denied then error("cannot enable") end
    self.clamped, writes = value, writes+1
end
function root:SetPoint() anchorWrites = anchorWrites+1 end
root.ClearAllPoints = root.SetPoint
BottomManagedFrameContainer = root
local function projected()
    local middle = (-root.insets[1]+573/2)*root.scale/.64
    assert(root.clamped and math.abs(middle - (rect.left+rect.right)/2) < .01)
    assert(root.insets[2] == 6 and root.insets[3] == 7 and root.insets[4] == -8)
    assert(root.x == 0 and anchorWrites == 0)
end
local function restored()
    assert(not root.clamped and table.concat(root.insets,",") == "-5,6,7,-8")
end
for _, key in ipairs({"blocked","forbidden","placed"}) do
    root[key] = true
    main:UpdateModernRoots(rect)
    root[key] = nil
end
locked = true
main:UpdateModernRoots(rect)
locked = false
addon.isForever = false
main:UpdateModernRoots(rect)
addon.isForever = true
assert(writes == 0)
root.denied = true
main:UpdateModernRoots(rect)
restored()
root.denied = nil
main:UpdateModernRoots(rect)
projected()
local first = writes
root.y = 292
main:UpdateModernRoots(rect)
assert(root.y == 292 and writes == first, "vertical reflow rewrote the root")
root.scale = .8
-- Forever returns the new insets before moving an already clamped stack.
-- Simulate the stale center surviving the write until a new clamp pass.
local nativeClamp = root.SetClampedToScreen
local stale = true
function root:GetCenter() return stale and 2913 or (rect.left+rect.right)*.64/(2*self.scale) end
function root:SetClampedToScreen(value)
    nativeClamp(self,value)
    if not value then stale=false end
end
main:UpdateModernRoots(rect)
projected()
assert(not stale, "the scaled stack was left at the old center")
local settledWrites=writes
main:UpdateModernRoots(rect)
assert(writes==settledWrites,"a settled clamp was reapplied")
root.SetClampedToScreen, root.GetCenter = nativeClamp, nil
locked = true
main:UpdateModernRoots(nil)
projected()
locked = false
-- The native insets can be reported in the restored window's UI units.
for i, value in ipairs(root.insets) do root.insets[i] = value * root.scale / .64 end
root.scale = .64
main:UpdateModernRoots(nil)
restored()
for _, key in ipairs({"left","right","bottom","top"}) do
    main:UpdateModernRoots(rect)
    projected()
    local saved = rect[key]
    rect[key] = key == "bottom" and -32 or 0
    main:UpdateModernRoots(rect)
    restored()
    rect[key] = saved
end
main:UpdateModernRoots(rect)
root.x = 77
main:UpdateModernRoots(rect)
restored()
assert(root.x == 77 and anchorWrites == 0)
root.x, root.clamped = 0, true
main:UpdateModernRoots(rect)
projected()
main:UpdateModernRoots(nil)
assert(root.clamped and root.insets[1] == -5)
main:UpdateModernRoots(rect)
root.insets[1] = -88
for _=1,3 do main:UpdateModernRoots(rect) end
main:UpdateModernRoots(nil)
assert(root.insets[1] == -88, "overwrote another owner's clamp")

-- Forever 71542, Restore Window after /reload. The native resize
-- contracts -2864.27 to -1644.44 before the next Lua layout pass.
local width = UIParent.GetWidth
local function narrow() return 2243.9 end
local oldHook = hooksecurefunc
hooksecurefunc = function(frame, key, callback)
    local original = frame[key]
    frame[key] = function(...) original(...); callback(...) end
end
root.insets, root.clamped = {-5,6,7,-8}, false
main:UpdateModernRoots(rect)
UIParent.GetWidth = narrow
root.insets[1] = -1644.44
main:UpdateModernRoots(nil)
restored()
UIParent.GetWidth = width
-- Portrait workspace on the right. After Restore Window, the right inset
-- alone fits, but the 573-unit stack no longer fits alongside it.
local oldHeight = UIParent.GetHeight
UIParent.GetWidth = function() return 4000/1.3125 end
UIParent.GetHeight = function() return 2560/1.3125 end
main:UpdateModernRoots({isSpanned=true,left=0,right=2560/1.3125,bottom=0,top=1440/1.3125})
assert(math.abs(root.insets[2]-1785.9)<.1)
UIParent.GetWidth, UIParent.GetHeight = narrow, oldHeight
root.insets[2] = 2041.4
main:UpdateModernRoots(nil)
restored()
UIParent.GetWidth = width
main:UpdateModernRoots(rect)
UIParent.GetWidth = narrow
root:SetClampRectInsets(-80,0,0,0)
main:UpdateModernRoots(nil)
assert(root.insets[1] == -80 and root.clamped, "foreign resize clamp was discarded")
UIParent.GetWidth, hooksecurefunc = width, oldHook

-- At the opposite seam, the far right edge constrains both the bottom
-- stack and the manager that owns the boss, durability and tracker frames.
do
    local side = setmetatable({insets={0,0,0,0}, clamped=false}, {__index=root})
    function side:SetClampRectInsets(...) self.insets, writes = {...}, writes+1 end
    function side:GetWidth() return 260 end
    function side:GetPoint() return "TOPRIGHT", UIParent, "TOPRIGHT", -5, -260 end
    RightManagedFrameContainer = side
    local left = {isSpanned=true, left=0,right=2133.333, bottom=0,top=1200}
    local function bar(inset)
        return {GetPoint=function() return "RIGHT",UIParent,"BOTTOMLEFT", left.right-inset, 523 end,
            GetWidth=function() return 45 end, GetEffectiveScale=UIParent.GetEffectiveScale}
    end
    MultiBarRight, MultiBarLeft = bar(5), bar(55)
    root.insets, root.clamped, root.y = {-5,6,7,-8}, false, 150
    main:UpdateModernRoots(left)
    assert(root.clamped and math.abs(width()-root.insets[2]-573/2-left.right/2)<.01)
    assert(side.clamped and math.abs(width()-side.insets[2]-left.right+105)<.01)
    assert(side.insets[3]==260 and root.insets[1]==-5)
    local count = writes
    main:UpdateModernRoots(left)
    assert(count == writes)
    main:UpdateModernRoots(left,true)
    assert(root.clamped and not side.clamped, "provider tracker inherited Blizzard column")
    left.bottom, left.top = 200,1000
    main:UpdateModernRoots(left)
    assert(root.insets[4]==-350 and side.insets[3]==460)
    root.y = 350
    main:UpdateModernRoots(left)
    assert(root.insets[4]==-8, "native stack was raised twice")
    main:UpdateModernRoots(rect)
    projected()
    assert(not side.clamped and side.insets[2]==0)
    main:UpdateModernRoots(nil)
    -- The right stack has a second, vertical inset. Both grow together
    -- on restore, leaving the tracker below the screen without release.
    local old=hooksecurefunc
    hooksecurefunc=function(f,key,callback)
        local fn=f[key]
        f[key]=function(...) fn(...);callback(...) end
    end
    UIParent.GetWidth = function() return 4000/1.3125 end
    UIParent.GetHeight = function() return 2560/1.3125 end
    main:UpdateModernRoots({isSpanned=true,left=0,right=2560/1.3125,bottom=0,top=1440/1.3125})
    assert(side.clamped and math.abs(side.insets[3]-1113.33)<.01)
    for i=1,4 do side.insets[i]=side.insets[i]*1.14305 end
    UIParent.GetWidth,UIParent.GetHeight = narrow,oldHeight
    main:UpdateModernRoots(nil)
    assert(not side.clamped and side.insets[2]==0 and side.insets[3]==0,"portrait manager retained its inset")
    -- 71619, two landscape displays, left Mainhand. Restore contracts
    -- both insets even though UIParent grows taller at the lower UI scale.
    local function landscape()
        UIParent.GetWidth = function() return 3900.95238 end
        UIParent.GetHeight = function() return 1097.142857 end
        main:UpdateModernRoots({isSpanned=true,left=0,right=1950.47619,bottom=0,top=1097.142857})
        assert(math.abs(side.insets[2]-1955.476)<.01 and side.insets[3]==260)
        UIParent.GetWidth, UIParent.GetHeight = function() return 2133 end, oldHeight
    end
    landscape()
    side.insets={0,1079.793,143.569,0}
    main:UpdateModernRoots(nil)
    assert(not side.clamped and side.insets[2]==0 and side.insets[3]==0,"landscape manager retained its inset")
    landscape()
    side:SetClampRectInsets(0,1079.793,143.569,0)
    main:UpdateModernRoots(nil)
    assert(side.clamped and side.insets[2]==1079.793, "foreign proportional clamp must win")
    side.insets,side.clamped={0,0,0,0},false
    -- Forever's native right anchor already includes the width of the
    -- translated action bars. The default tracker also inherits the entire
    -- canvas height minus the minimap and the native bottom margin.
    UIParent.GetWidth = function() return 4000/1.3125 end
    UIParent.GetHeight = function() return 2560/1.3125 end
    local portrait = {isSpanned=true,left=0,right=2560/1.3125,bottom=0,top=1440/1.3125}
    local gap=UIParent:GetWidth()-portrait.right
    function side:GetPoint() return "TOPRIGHT",UIParent,"TOPRIGHT",-gap-105,-260 end
    function side:GetHeight() return self.height end
    function side:SetHeight(v) self.height=v end
    function side:Layout() self.height=self.fixedHeight end
    MinimapCluster={GetHeight=function() return 283 end}
    side.fixedHeight=UIParent:GetHeight()-383
    side:Layout()
    ObjectiveTrackerFrame={
        GetParent=function() return side end,
        IsInDefaultPosition=function() return true end,
        UpdateHeight=function(self) self.height=side:GetHeight()-26 end,
    }
    main:UpdateModernRoots(portrait)
    assert(math.abs(side.insets[2]-gap-105)<.1, "right bar translation counted twice")
    assert(math.abs(side.height-(portrait.top-383))<.1 and ObjectiveTrackerFrame.height==side.height-26,
        "default tracker leaked above the minimap")
    locked=true
    side:Layout()
    assert(side.height==side.fixedHeight,"layout hook ran in combat")
    locked=false
    side:Layout()
    assert(math.abs(side.height-(portrait.top-383))<.1, "native layout dropped the height limit")
    local oldGap=gap
    gap=0
    main:UpdateModernRoots(portrait)
    gap=oldGap
    -- During a scale transition UIParent changes before Blizzard rewrites
    -- fixedHeight. The intervening refresh must keep watching for Layout.
    UIParent.GetWidth = function() return 4000/1.2 end
    UIParent.GetHeight = function() return 2560/1.2 end
    portrait = {isSpanned=true,left=0,right=2560/1.2,bottom=0,top=1440/1.2}
    main:UpdateModernRoots(portrait)
    main:UpdateModernRoots(portrait)
    assert(math.abs(side.insets[2]-1305)<.1, "previous scale's right anchor was added to the new seam")
    gap=1200
    main:UpdateModernRoots(portrait)
    assert(math.abs(side.insets[2]-1305)<.1, "current native anchor displaced right column")
    side.fixedHeight=UIParent:GetHeight()-383
    side:Layout()
    assert(math.abs(side.height-817)<.1 and math.abs(ObjectiveTrackerFrame.height-791)<.1,
        "native height arrived after the scale change")
    main:UpdateModernRoots(nil)
    assert(side.height==side.fixedHeight and ObjectiveTrackerFrame.height==side.height-26)
    side.height=350
    main:UpdateModernRoots(portrait)
    assert(side.height==350,"custom height changed")
    main:UpdateModernRoots(nil)
    MinimapCluster,ObjectiveTrackerFrame=nil,nil
    UIParent.GetWidth,UIParent.GetHeight=narrow,oldHeight
    UIParent.GetWidth,hooksecurefunc=width,old
    restored()
    RightManagedFrameContainer, MultiBarRight, MultiBarLeft = nil,nil,nil
end

-- Exercise the native drawer through the real party dock. The manager
-- can arrive after the last geometry notification.
local function noop() end
local region = {}
main.CreateAnchor = function() return region end
main.rect = rect
CreateFrame = function()
    return {SetFrameStrata=noop, EnableMouse=noop, ClearAllPoints=noop,
        SetAllPoints=function(self,bounds) self.bounds=bounds end,
        SetClipsChildren=function(self,clips) self.clips=clips end}
end
hooksecurefunc = function(frame, method, callback)
    local original = frame[method]
    frame[method] = function(...) original(...) callback(...) end
end
local drawer = {parent=UIParent, point={"TOPLEFT",UIParent,"TOPLEFT",-200,-140}, protected=true}
function drawer:GetParent() return self.parent end
function drawer:SetParent(parent) assert(not self.protected) self.parent=parent end
function drawer:GetNumPoints() return 1 end
function drawer:GetPoint() return unpack(self.point) end
function drawer:SetPoint(...) assert(not self.protected) self.point={...} end
function drawer:IsProtected() return self.protected end
CompactRaidFrameManager = drawer
main:UpdateModernRoots(rect)
assert(drawer.parent == UIParent)
drawer.protected = false
main:UpdateModernRoots(rect)
local clip = drawer.parent
assert(clip.bounds == region and clip.clips and drawer.point[2] == clip and drawer.point[5] == -140)
assert(drawer.point[4]+222 == 22)
drawer:SetPoint("TOPLEFT",UIParent,"TOPLEFT",0,-140)
assert(drawer.point[2] == clip and drawer.point[4]+222 == 222)
main.rect = {isSpanned=false}
main:RefreshLeaderTools()
main:UpdateModernRoots(nil)
assert(drawer.parent == UIParent and drawer.point[2] == UIParent)
print("PASS: Modern managed bottom clamp, scaled reflow, restoration and native raid drawer")
