-- Forever 71542, Baganator 876, closed on reload then opened with B.
local Client = dofile("tests/support/bridge-client.lua")
Client.Reset({loaded={Baganator=true}})
local addon = Client.LoadOffhand()
local span = {isSpanned=true, topologyMode="DUAL_DISPLAY",
    workspaceLeft=0, workspaceRight=2560, workspaceTop=1440, workspaceBottom=0,
    gameLeft=2560, gameRight=5120, gameTop=1440, gameBottom=0}
addon.db, addon.isForever, addon.modules = {enabled=true}, true, {}
addon.Viewport = {GetMetrics=function() return span end}
Client.Load("Core/PopupBounds.lua")
Client.Load("Bridges/Baganator/Data.lua")
Client.Load("Bridges/Baganator/Bags.lua")
Client.Load("Core/BagPersistence.lua")
local events, roots, writes = {}, {}, 0
Baganator = {CallbackRegistry={RegisterCallback=function(_, key, cb) events[key]=cb end}}
local name = "Baganator_SingleViewBackpackViewFrameblizzard"
local bag = Client.Frame(name, UIParent)
roots[name] = bag
bag.IsVisible = bag.IsShown
local set = bag.SetPoint
function bag:SetPoint(...)
    writes = writes+1
    return set(self,...)
end
local function open(left,bottom,w,h,scale)
    bag:Show()
    bag:SetScale(scale)
    bag.left, bag.bottom, bag.right, bag.top = left/scale,bottom/scale,(left+w)/scale,(bottom+h)/scale
    bag:ClearAllPoints()
    set(bag,"BOTTOMRIGHT",UIParent,"BOTTOMRIGHT",bag.right-5120/scale,bag.bottom)
end
local function x() return select(4,bag:GetPoint()) end
local function yes() return true end
local services = {DiscoverEnabled=yes,TrackEnabled=yes,GetRoots=function() return roots end,
    Discover=function(deep) assert(deep);roots[name]=bag end}
local provider=addon.Bridges:GetBagProviders()[1].provider
assert(provider.InstallCallbacks(services))
local function show() events.BagShow(); Client.RunTimers() end
-- Core registers the provider's scripts once for this root. Baganator
-- ViewManagement/Initialize.lua ToggleBackpackView bypasses BagShow,
-- calls SetShown first, then sizes the visible bag in UpdateForCharacter.
bag:Hide()
local capture
function addon.BagPersistence:Capture() capture=x() end
assert(addon.BagPersistence:RegisterRoot(name,bag))
assert(not addon.BagPersistence:RegisterRoot(name,bag))
local function ToggleBackpackView()
    bag:SetShown(not bag:IsShown())
    if bag:IsVisible() then open(2054,26,523,574,1) end
end
ToggleBackpackView()
assert(writes==0, "do not write from the vendor's OnShow stack")
Client.RunTimers()
assert(x()==-2560 and writes==1, "right edge of the reopened backpack must stop at the seam")
assert(capture==x(), "workspace capture must see the corrected position")
show()
addon.Bridges:DisplaySettled()
assert(writes==1, "repeated bag events must not accumulate offsets")
span.isSpanned=false
addon.Bridges:DisplaySettled()
assert(x()==-2543 and writes==2, "release only the temporary anchor on restore")
span.isSpanned=true
ToggleBackpackView()
ToggleBackpackView()
ToggleBackpackView()
Client.RunTimers()
assert(writes==2 and not bag:IsVisible(), "a quick close must cancel the correction")
Client.combat=true
ToggleBackpackView()
Client.combat=false
Client.RunTimers()
assert(writes==2, "combat opens must not queue positioning work")
ToggleBackpackView()
ToggleBackpackView()
Client.combat=true
Client.RunTimers()
Client.combat=false
assert(writes==2, "combat after showing a bag must also block placement")
open(2054,26,523,574,.8)
bag:Hide()
events.BagShow()
bag:Show()
Client.RunTimers()
assert(x()==-2560/.8 and writes==3, "vendor can show its scaled view after our listener")
set(bag,"BOTTOMRIGHT",UIParent,"BOTTOMRIGHT",-100,12)
span.isSpanned=false
addon.Bridges:DisplaySettled()
assert(x()==-100 and writes==3, "restore overwrote a native title drag")
span.isSpanned=true
open(2022,14,523,574,1)
show()
open(2543,26,523,574,1)
show()
open(2298.5,26,523,574,1)
show()
open(2054,26,523,574,1)
Client.combat=true; show(); Client.combat=false
addon._displayGeometryTransitionActive=true; show(); addon._displayGeometryTransitionActive=false
bag.protected=true; show(); bag.protected=false
IsMouseButtonDown=yes; show(); IsMouseButtonDown=nil
span.paddedDualDisplay=true; show(); span.paddedDualDisplay=nil
span.workspaceRegions={}; show(); span.workspaceRegions=nil
set(bag,"TOPLEFT",UIParent,"TOPLEFT",0,0)
show()
assert(writes==3,"ineligible, fitting, and Mainhand bags must keep their own points")
span.workspaceLeft, span.workspaceRight, span.gameLeft, span.gameRight=2560,5120,0,2560
open(2543,26,523,574,1)
roots[name]=nil
show()
assert(x()==-2037 and writes==4,"mirror the correction for a right-hand workspace")
span.workspaceLeft, span.gameRight = 0, 5120
span.workspaceTop, span.gameBottom = 720, 720
open(810,163,523,574,1)
show()
assert(select(5,bag:GetPoint())==146 and x()==-3787 and writes==5,"a stacked seam only needs a vertical shift")
open(810,0,523,721,1)
show()
assert(writes==5,"do not move or rescale a backpack taller than the workspace")
span.workspaceTop, span.gameBottom, span.workspaceBottom, span.gameTop=1440,0,720,720
open(810,703,523,574,1)
show()
assert(select(5,bag:GetPoint())==720 and writes==6, "allow the workspace above Mainhand")
local versions={Baganator="878",Syndicator="296"}
C_AddOns.GetAddOnMetadata=function(folder) return versions[folder] end
local zone=provider.GetWorkspaceZoneBackpack
assert(zone()==bag)
versions.Baganator="879";assert(zone()==bag)
versions.Syndicator="297";assert(not zone())
versions.Syndicator="296";versions.Baganator="880";assert(not zone())
versions.Baganator=nil;versions.Syndicator=nil;assert(not zone())
versions.Baganator="879";versions.Syndicator="296"
bag.parent={};assert(not zone(),"a reparented cached bag is no longer ours")
bag.parent=UIParent;assert(zone()==bag)
local other="Baganator_CategoryViewBackpackViewFrameblizzard"
roots[other]=Client.Frame(other,UIParent)
roots[other].IsVisible=roots[other].IsShown;roots[other]:Show()
assert(not zone(),"two visible roots are ambiguous")
assert(writes==6,"root discovery never writes")
print("PASS: Baganator reopen at workspace seam, scale, native drag and restore")
