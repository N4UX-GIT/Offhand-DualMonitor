-- DefaultUI++ 0.8.5 Minimap/SmallMap and the Forever map canvas.
local Client = dofile("tests/support/bridge-client.lua")
Client.Reset({width = 2244, height = 1200})
local addon = Client.LoadOffhand()
local metrics = {isSpanned=false, gameLeft=2133, gameRight=4266, gameBottom=0, gameTop=1200}
addon.isForever, addon.db, addon.modules = true, {enabled=true}, {}
addon.Viewport = {GetMetrics=function() return metrics end}
Client.Load("Core/PopupBounds.lua")
Client.Load("Bridges/DefaultUIPlusPlus/Bridge.lua")
local version, place = "v0.8.5", {shown=true}
C_AddOns.GetAddOnMetadata = function() return version end
DefaultUIPlusPlusDB = {profiles={Stock={modules={minimap={mapPlace=place}}}}}
local api = {}
function api:Modules() return {{key="minimap", state="enabled"}} end
function api:On() end
function api:ProfileName() return "Stock" end
DefaultUIPlusPlus = {OptionsAPI=function() return api end}
local scans, getChildren = 0, UIParent.GetChildren
function UIParent:GetChildren() scans=scans+1; return getChildren(self) end
local function frame(parent, level)
    local f = Client.Frame(nil,parent)
    function f:GetFrameLevel() return level end
    f.IsVisible = f.IsShown
    return f
end
local function root()
    local f = frame(UIParent, 1000)
    f:SetFrameStrata("LOW")
    f:SetSize(430,290)
    f:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",28.05,839.74)
    function f:IsClampedToScreen() return true end
    function f:IsMovable() return true end
    return f
end
local map, other = root(), root()
frame(map,9500)
local canvas = frame(map,1001)
function canvas:GetMapID() return 1453 end
canvas:SetPoint("TOPLEFT",map,"TOPLEFT",5,-5)
canvas:SetPoint("BOTTOMRIGHT",map,"BOTTOMRIGHT",-5,5)
local scroll = frame(canvas,1002)
canvas.ScrollContainer = scroll
local content = frame(scroll,1003)
scroll.Child = content
scroll.left, scroll.right, scroll.top, scroll.bottom = 33,453,835,555
-- In close-up the 1002x668 canvas uses a distinct effective scale.
local zoom = 1512/1002
content:SetScale(zoom)
local function offsets(left,top)
    content.left,content.right = left/zoom,(left+1512)/zoom
    content.top,content.bottom = top/zoom,(top-1008)/zoom
end
local horizontal, vertical = 0,0
local staleX, staleY
function scroll:IsZoomingIn() return self.zooming end
scroll.IsZoomingOut = scroll.IsZoomingIn
function scroll:IsPanning() return self.panning end
function scroll:GetCurrentScrollX() return .743 end
function scroll:GetCurrentScrollY() return .5 end
function scroll:GetNormalizedHorizontalScroll() return staleX or .743 end
function scroll:GetNormalizedVerticalScroll() return staleY or .5 end
function scroll:SetNormalizedHorizontalScroll(x)
    assert(x == .743)
    staleX = nil
    horizontal = horizontal+1
    offsets(243 - 1512*x,content.top*zoom)
end
function scroll:SetNormalizedVerticalScroll(y)
    assert(y == .5)
    staleY = nil
    vertical = vertical+1
    offsets(content.left*zoom,1199)
end
offsets(243-1512*.743,1199)
-- The provider can defer constructing its window until the big map
-- closes. Misses afterwards must not trigger unbounded UIParent scans.
WorldMapFrame = frame(UIParent,20)
map:SetFrameStrata("MEDIUM")
for i=1,5 do Client.Tick() end
assert(scans==0)
WorldMapFrame:Hide()
for i=1,20 do Client.Tick() end
assert(scans==2)
WorldMapFrame:Show()
Client.Tick()
WorldMapFrame:Hide()
map:SetFrameStrata("LOW")
scans=0
Client.Tick("layout")
assert(horizontal == 0 and vertical == 0)
local normal = Client.Point(map)
-- After spanning the same normalized pan, the displayed child misses
-- its viewport completely. Defer until the display and combat settle.
UIParent:SetSize(4266,1520)
metrics.gameBottom,metrics.gameTop=120,1220
metrics.isSpanned=true
offsets(-1558,1199)
addon._displayGeometryTransitionActive = true
Client.Tick("layout")
addon._displayGeometryTransitionActive = false
Client.combat=true
Client.Tick()
assert(horizontal == 0 and Client.Point(map) == normal)
Client.combat=false
IsMouseButtonDown = function(key) return key=="LeftButton" end
Client.Tick()
assert(horizontal==0 and Client.Point(map)==normal)
IsMouseButtonDown = nil
Client.Tick()
assert(Client.Point(map)=="TOPLEFT>BOTTOMLEFT 2161.1,890.0",Client.Point(map))
assert(horizontal==1 and vertical==0 and Client.Point(other)==normal)
for i=1,20 do Client.Tick() end
assert(scans==1 and horizontal==1 and vertical==0, "settled map must not rescan or scroll again")
-- DPP80-switch samples 288-307. The frame is on Mainhand, but the
-- zoomed child ends at x2504 before the viewport starts at x2600.
-- Reproduce the late offset without another UIParent size change.
local function lateShift()
    offsets(33 + (690 - 2600)/1.2,1199)
    assert(content.right*zoom < scroll.left)
end
local function checkRecovered()
    Client.Tick()
    assert(content.left*zoom <= scroll.left and content.right*zoom >= scroll.right,
        "visible DPP map has no terrain after late scroll displacement")
end
lateShift()
checkRecovered()
WorldMapFrame:Show()
lateShift()
for i=1,5 do Client.Tick() end
assert(horizontal==2)
WorldMapFrame:Hide()
scroll.zooming=true
for i=1,5 do Client.Tick() end
scroll.zooming=false
scroll:Hide()
for i=1,5 do Client.Tick() end
scroll:Show()
assert(horizontal==2)
checkRecovered()
-- Ignore a persistent failed write without fighting the provider.
local setHorizontal=scroll.SetNormalizedHorizontalScroll
local ignored=0
function scroll:SetNormalizedHorizontalScroll() ignored=ignored+1 end
Client.Tick()
lateShift()
for i=1,20 do Client.Tick() end
assert(ignored==3, "bound retries when the child does not move")
scroll.SetNormalizedHorizontalScroll=setHorizontal
place.shown=false
Client.Tick()
place.shown=true
checkRecovered()
for i=1,20 do Client.Tick() end
assert(horizontal==4 and vertical==0 and scans==1)
-- Restoring one display releases only our verified projection, then
-- corrects both stale axes after the interactive pan finishes.
metrics.isSpanned=false
UIParent:SetSize(2244,1200)
offsets(-490,920)
addon._displayGeometryTransitionActive=true
Client.spanned=false
metrics.physicalWidth,metrics.physicalHeight=2560,1369
GetPhysicalScreenSize=function() return 2560,1369 end
metrics.topologyStatus="MISMATCH"
GetPhysicalScreenSize=function() return 5120,1440 end
Client.Geometry("DISPLAY_SIZE_CHANGED")
assert(Client.Point(map)~=normal)
-- The bordered client uses MISMATCH even though both live sizes agree.
GetPhysicalScreenSize=function() return 2560,1369 end
Client.Geometry("UI_SCALE_CHANGED")
assert(Client.Point(map)==normal and horizontal==4 and vertical==0,"release before settling without scrolling")
addon._displayGeometryTransitionActive=false
scroll.panning=true
Client.Tick("layout")
for i=1,5 do Client.Tick() end
assert(horizontal==4 and vertical==0 and Client.Point(map)==normal)
scroll.panning=false
Client.Tick()
assert(horizontal==5 and vertical==1)
assert(next(place)=="shown" and not next(place,"shown"))
metrics.isSpanned=true
UIParent:SetWidth(4266)
addon.db.enabled=false
offsets(-1558,1199)
Client.Tick()
assert(horizontal==5 and Client.Point(map)==normal, "disabled Offhand moved or scrolled the small map")
addon.db.enabled=true
version="v0.8.6"
Client.Tick()
assert(Client.Point(map)==normal)
version="v0.8.7"
map.protected=true
Client.Tick()
assert(Client.Point(map)==normal)
map.protected=false
place.left,place.top,place.width=28.05,839.74,430
Client.Tick()
assert(Client.Point(map)==normal,"even a saved position near the default belongs to the player")
place.left,place.top,place.width=nil,nil,nil
Client.Tick()
assert(Client.Point(map)~=normal)
map:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",120,720)
metrics.isSpanned=false
UIParent:SetSize(2244,1200)
metrics.topologyStatus="RESTORED"
Client.Geometry("DISPLAY_SIZE_CHANGED")
Client.Tick()
assert(Client.Point(map)=="TOPLEFT>BOTTOMLEFT 120.0,720.0","release must yield to a later drag")
assert(content:GetScale()==zoom,"scroll recovery must not reset zoom")
-- DPP81-switch. A displayed child can still be in the right place
-- while the native scroll frame holds the previous window's offset.
local hx, vy = horizontal, vertical
staleX = (1054.5515 + 420/(2*zoom))/1002
Client.Tick()
assert(not staleX and horizontal==hx+1 and vertical==vy, "hidden stale horizontal offset survived")
staleY = .72
Client.Tick()
assert(not staleY and vertical==vy+1 and horizontal==hx+1, "stale vertical offset survived")
staleX,staleY = .7431,.5001
for i=1,10 do Client.Tick() end
assert(horizontal==hx+1 and vertical==vy+1, "subpixel rounding should not cause writes")
assert(Client.Point(map)=="TOPLEFT>BOTTOMLEFT 120.0,720.0")
-- A fresh login on a tall portrait span builds DPP's default against
-- the entire canvas. Restoring a window must use its new native height.
UIParent:SetSize(3047.62,1950.48)
metrics.isSpanned,metrics.topologyStatus=true,"READY"
metrics.gameLeft,metrics.gameRight,metrics.gameBottom,metrics.gameTop=0,1950.48,0,1097.14
map:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",28.19,1365.33)
Client.Tick("layout")
assert(Client.Point(map)=="TOPLEFT>BOTTOMLEFT 28.2,768.0",Client.Point(map))
metrics.isSpanned,metrics.topologyStatus=false,"MISMATCH"
UIParent:SetSize(2244,1200)
Client.Tick("layout")
assert(Client.Point(map)=="TOPLEFT>BOTTOMLEFT 28.2,840.0",Client.Point(map))
assert(next(place)=="shown" and not next(place,"shown"))
assert(not next(Client.Errors()))
print("PASS: DPP small map restores its default on Mainhand and recovers stale native pan offsets")
