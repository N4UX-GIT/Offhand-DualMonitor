local combat, reserved, gamepad, events, timer = false, false, false
local metrics = {isSpanned=true, workspaceRight=2200, workspaceTop=720, workspaceWidth=900, workspaceHeight=720}
local addon = {isForever=true, tocVersion=16001, db={enabled=true},
    Viewport={GetMetrics=function() return metrics end},
    Canvas={CanManagePanelsFromAddon=function() return not gamepad end},
    IsBlizzardInputReserved=function() return reserved end}
assert(loadfile("Core/WorkspaceRegions.lua"))("Offhand", addon)
function InCombatLockdown() return combat end
function CreateFrame()
    events = {RegisterEvent=function() end, SetScript=function(self, _, handler) self.onEvent=handler end}
    return events
end
C_Timer = {After=function(_, fn) assert(not timer, "duplicate pending refresh"); timer=fn end}
local function settle()
    if timer then local fn=timer; timer=nil; fn() end
end
local function nativeFrame(point, w, h, scale)
    return {point=point, width=w, height=h, scale=scale, parent=UIParent, shown=true, writes=0, hooks={},
        GetPoint=function(self) return unpack(self.point) end,
        GetNumPoints=function() return 1 end,
        GetParent=function(self) return self.parent end,
        IsUserPlaced=function(self) return self.userPlaced end,
        IsProtected=function(self) return self.protected end,
        IsForbidden=function(self) return self.forbidden end,
        GetWidth=function(self) return self.width end, GetHeight=function(self) return self.height end,
        GetEffectiveScale=function(self) return self.scale end, IsShown=function(self) return self.shown end,
        HookScript=function(self, key, fn) assert(not self.hooks[key], "duplicate hook"); self.hooks[key]=fn end,
        ClearAllPoints=function(self) assert(not combat); self.point={} end,
        SetPoint=function(self, ...) assert(not combat); self.writes=self.writes+1; self.point={...} end}
end
UIParent = {GetEffectiveScale=function() return 1 end}
BattlefieldMapMixin = {OnShow=function() end}
BattlefieldMapTabMixin = {OnDragStop=function() end}
-- Any writes to the separate full map or Blizzard's visibility/persistence
-- APIs are errors. The local map only exposes its native geometry and hooks.
WorldMapFrame = setmetatable({}, {__index=function() error("World Map was accessed") end})
function SetCVar() error("native CVar was written") end
function ToggleBattlefieldMap() error("visibility changed") end
function BattlefieldMap_LoadUI() error("forced load") end

local source = assert(loadfile("Core/ZoneMap.lua"))
source("Offhand", addon)
local zone = addon.ZoneMap
zone:Refresh()
addon.db.zoneMapDestination=true
zone:Refresh()
events.onEvent(nil, "ADDON_LOADED", "AnotherAddon")
assert(not timer)
local function setFrames(p, x, y)
    BattlefieldMapTab=nativeFrame({p, UIParent, "BOTTOMRIGHT", x,y}, 68, 32, 1)
    BattlefieldMapTab.OnDragStop=BattlefieldMapTabMixin.OnDragStop
    BattlefieldMapFrame=nativeFrame({"TOPLEFT", BattlefieldMapTab, "BOTTOMLEFT", 0,-5}, 300,200,1)
    BattlefieldMapFrame.OnShow=BattlefieldMapMixin.OnShow
    return BattlefieldMapTab, BattlefieldMapFrame
end
local tab,map=setFrames("BOTTOMRIGHT",-440,320)
events.onEvent(nil, "ADDON_LOADED", "Blizzard_BattlefieldMap")
assert(tab.writes==0 and not next(map.hooks))
BattlefieldMapOptions={}
settle()
assert(tab.point[1]=="TOPLEFT" and tab.point[4]==1884 and tab.point[5]==704)
assert(map.writes==0 and map.point[2]==tab and not next(BattlefieldMapOptions))
zone:Refresh()
assert(tab.writes==1, "identical layout should avoid frame writes")
map.shown=false
map.hooks.OnHide(); settle()
assert(tab.point[1]=="BOTTOMRIGHT" and tab.point[4]==-440 and tab.point[5]==320)
map.shown=true
combat=true; map.hooks.OnShow(); settle()
assert(tab.writes==2)
combat=false
events.onEvent(nil, "PLAYER_REGEN_ENABLED"); settle()
assert(tab.writes==3)

metrics.workspaceRegions={{id="side",x=40,y=20,width=640,height=440}}
addon.db.zoneMapDestination="side"
map.scale=.75; tab.scale=.5
zone:Refresh()
assert(tab.point[4]==(680-16-225)/.5 and tab.point[5]==(460-16)/.5)
-- XML positions the stock border 11 map units left and 7 below the map.
-- With different effective scales, each border must still fit in UIParent units.
UIParent.GetEffectiveScale=function() return .8 end
map.scale=1.6; tab.scale=1.2
local region=metrics.workspaceRegions[1]
region.width,region.height=632,520
zone:Refresh()
assert(tab.point[1]=="BOTTOMRIGHT", "the map body fits but its scaled left border is outside")
region.width=638
zone:Refresh()
local tabFactor, mapFactor=tab.scale/UIParent:GetEffectiveScale(), map.scale/UIParent:GetEffectiveScale()
assert(tab.point[1]=="TOPLEFT" and math.abs(tab.point[4]*tabFactor - 11*mapFactor - region.x)<.01,
    "the map and native border must fit exactly against the workspace's left edge")
assert(math.abs(tab.point[5]*tabFactor - (region.y+region.height-16))<.01)
map.scale=2.4; tab.scale=.6
region.width,region.height=1100,671
map.hooks.OnSizeChanged(); settle()
assert(tab.point[1]=="BOTTOMRIGHT" and tab.point[4]==-440 and tab.point[5]==320,
    "the scaled lower border no longer fits; restore exact native offsets")
UIParent.GetEffectiveScale=function() return 1 end
map.scale=.75; tab.scale=.5
region.width,region.height=640,440
zone:Refresh()
addon.db.zoneMapDestination="unplugged"
zone:Refresh()
assert(tab.point[1]=="BOTTOMRIGHT" and addon.db.zoneMapDestination=="unplugged")
addon.db.zoneMapDestination="side"
metrics.workspaceRegions[1].height=100
zone:Refresh()
assert(tab.point[1]=="BOTTOMRIGHT", "map does not fit this workspace")
metrics.workspaceRegions[1].height=440
zone:Refresh()
addon.db.enabled=false; zone:Refresh()
assert(tab.point[1]=="BOTTOMRIGHT" and tab.point[4]==-440)
addon.db.enabled=true; zone:Refresh()
metrics.isSpanned=false; zone:Refresh()
assert(tab.point[1]=="BOTTOMRIGHT")
metrics.isSpanned=true
gamepad=true; zone:Refresh(); gamepad=false
reserved=true; zone:Refresh(); reserved=false
tab.protected=true; zone:Refresh(); tab.protected=false
map.forbidden=true; zone:Refresh(); map.forbidden=false
assert(tab.point[1]=="BOTTOMRIGHT")
zone:Refresh()
local owner={}
tab.point={"CENTER",owner,"CENTER",9,17}
zone:Refresh(); addon.db.zoneMapDestination=nil; zone:Refresh()
assert(tab.point[2]==owner and tab.point[4]==9, "must yield after another owner moves the tab")
addon.db.zoneMapDestination=true
tab.point={"BOTTOMRIGHT",UIParent,"BOTTOMRIGHT",-440,320}
tab.userPlaced=true; zone:Refresh()
assert(tab.point[1]=="BOTTOMRIGHT", "Blizzard saves user-placed tabs at logout")
tab.userPlaced=false; zone:Refresh()
map.point={"CENTER",owner,"CENTER",0,0}; zone:Refresh()
assert(map.point[2]==owner and tab.point[1]=="BOTTOMRIGHT")
assert(not next(BattlefieldMapOptions), "native saved position was changed")

-- Only each inspected client's actual default anchor is eligible.
for _, spec in ipairs({{120105,true,"BOTTOMRIGHT",-520,200},{50504,false,"BOTTOMLEFT",-390,315},
    {11509,false,"BOTTOMLEFT",-390,315},{20506,false,"BOTTOMLEFT",-390,315}}) do
    addon.isForever=false; addon.isRetail=spec[2]; addon.tocVersion=spec[1]
    source("Offhand",addon)
    local t=setFrames(spec[3], spec[4], spec[5])
    addon.ZoneMap:Refresh(); assert(t.point[1]=="TOPLEFT")
    addon.db.zoneMapDestination=nil; addon.ZoneMap:Refresh()
    assert(t.point[1]==spec[3] and t.point[4]==spec[4] and t.point[5]==spec[5])
    addon.db.zoneMapDestination=true
end
local legacy={tocVersion=30300}
source("Offhand",legacy)
assert(not legacy.ZoneMap, "original Wrath has a different map implementation")
print("PASS: independent Zone Map defaults, native ownership, deferred load, combat, restored anchors and workspace fit")
