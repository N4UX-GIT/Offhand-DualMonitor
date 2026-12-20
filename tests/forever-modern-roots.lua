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
main:UpdateModernRoots(rect)
projected()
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
