local addon = {fullVersion="candidate", clientBuild="71346", isForever=true,
    db={savedWorkspacePositions={}}, HUD={}, HUDCompatibility={}, BagPersistence={frames={}},
    CanvasCompatibility={GetActiveBagOwners=function() return {"Bags"} end,
        GetWorldMapExternalOwner=function() return "Map" end},
    Viewport={GetMetrics=function() return {gameLeft=0, gameBottom=0, gameRight=1000, gameTop=800,
        workspaceLeft=0, workspaceBottom=800, workspaceRight=1000, workspaceTop=1600, companionVersion="live"} end}}
local reads, moves = 10, 3
addon.Bridges = {CallMap=function(_, owner, method)
    assert(owner=="Map")
    if method=="GetFollowDiagnostics" then return reads,moves,true end
    return "test provider"
end}
local output, timers, registered = {}, {}, {}
local now, combat = 0, false
local ticks, metricReads = 12, 0
Enum = {AddOnProfilerMetric={CountTimeOver50Ms=8}}
C_AddOnProfiler = {
    IsEnabled=function() return true end,
    GetAddOnMetric=function(name,metric)
        assert(name=="Offhand" and metric==8)
        metricReads=metricReads+1
        return ticks
    end,
}
function addon:Print(...) output[#output+1] = string.format(...) end
local function has(s) return table.concat(output,"\n"):find(s,1,true) end
GetTime = function() return now end
IsInInstance = function() return true,"party" end
InCombatLockdown = function() return combat end
UIParent = {GetEffectiveScale=function() return 1 end}
C_Timer = {After=function(delay, fn) timers[#timers+1]={delay,fn} end}
local listener
CreateFrame = function()
    assert(not listener)
    listener = {
        RegisterEvent=function(_, event) registered[event]=true end,
        UnregisterAllEvents=function() registered={} end,
        SetScript=function(self, name, fn) self[name]=fn end,
    }
    return listener
end
local function run(mode,action)
    output={}
    addon:RunInteractionDiagnostics(mode,action or "")
end
local function event(name)
    assert(registered[name])
    listener:OnEvent(name)
end
assert(loadfile("Core/HUDRecovery.lua"))("Offhand",addon)
addon.HUDRecovery.Install(addon.HUD)
assert(loadfile("Core/InteractionDiagnostics.lua"))("Offhand",addon)
assert(not listener and not next(timers) and metricReads==0)
combat=true
run("dungeon","capture")
assert(not listener)
combat=false
run("dungeon","capture")
local expiry=timers[1][2]
assert(registered.LUA_WARNING and metricReads==1)
run("merchant","capture")
assert(has("diag dungeon") and not registered.MERCHANT_SHOW)
local calls=0
WorldMapFrame={IsVisible=function() calls=calls+1 return true end}
ContainerFrame1={IsForbidden=function() return true end, IsVisible=function() error("forbidden") end}
combat=true
event("PLAYER_REGEN_DISABLED")
now=3
for i=1,10000 do event("CURRENT_SPELL_CAST_CHANGED") end
local payload=setmetatable({}, {__tostring=function() error("read warning") end})
for i=1,100 do
    now=3+i/100
    listener:OnEvent("LUA_WARNING",payload)
end
assert(metricReads==1 and registered.LUA_WARNING)
event("BAG_OPEN")
event("BAG_CLOSED")
assert(calls==1 and #timers==1)
combat=false
reads,moves=12,4
ticks=14
ContainerFrameCombinedBags={IsVisible=function() return true end}
ContainerFrame2={IsVisible=function() return true end}
event("PLAYER_REGEN_ENABLED")
run("dungeon")
assert(not next(registered) and has("Companion live") and has("instance=party") and has("bags=Bags")
    and has("Spell changes=10000 last=+3.00s") and has("opens=1 closes=1")
    and has("map=visible backpack=forbidden") and has("followReads=2 glideRequests=1"))
assert(has("Shared timestamps=0 warnings=0 spell changes=0 peak warnings=0"))
assert(metricReads==2 and has("Lua warnings (all)=100 first=+3.01s last=+4.00s")
    and has("Offhand ticks >50ms=2") and has("combined=visible") and has("otherContainersVisible=1"))
ticks=25
run("dungeon")
assert(metricReads==2 and has("Offhand ticks >50ms=2"))
local y=100
MerchantFrame={IsShown=function() return true end, IsVisible=function() return true end,
    GetPoint=function() return "TOPLEFT",UIParent,"BOTTOMLEFT" end,
    GetLeft=function() return 100 end, GetBottom=function() return y end,
    GetWidth=function() return 200 end, GetHeight=function() return 400 end,
    GetEffectiveAlpha=function() return 1 end,
    SetPoint=function() error("moved merchant") end, Show=function() error("opened merchant") end}
timers={}
run("merchant","capture")
assert(not registered.LUA_WARNING)
expiry()
event("MERCHANT_SHOW")
assert(#timers==5)
y=-390
timers[2][2]()
y=-450
timers[3][2]()
event("MERCHANT_CLOSED")
y=3200
timers[4][2]()
timers[5][2]()
combat=true
timers[1][2]()
run("merchant")
assert(not next(registered) and has("fit=full") and has("fit=partial") and has("fit=outside")
    and has("anchor=TOPLEFT/UIParent/BOTTOMLEFT") and has("deferred:combat") and not has("3200"))
combat=false
run("dungeon","capture")
for i=1,30 do if next(registered) then event("PLAYER_ENTERING_WORLD") end end
assert(not next(registered))
run("dungeon")
assert(#output==27 and has("Lua warnings (all)=0") and has("Offhand ticks >50ms=0"))
run("dungeon","capture")
ticks=1
run("dungeon")
assert(has("Offhand ticks >50ms=unavailable"))
C_AddOnProfiler.GetAddOnMetric=function() error("disabled") end
run("dungeon","capture")
run("dungeon")
assert(has("Offhand ticks >50ms=unavailable"))
C_AddOnProfiler=nil
local register=listener.RegisterEvent
listener.RegisterEvent=function(self,name)
    if name=="LUA_WARNING" then return false end
    return register(self,name)
end
run("dungeon","capture")
event("CURRENT_SPELL_CAST_CHANGED")
run("dungeon")
assert(has("Lua warnings (all)=unavailable") and has("Spell changes=1")
    and has("Offhand ticks >50ms=unavailable") and not next(registered))
assert(has("Shared timestamps=unavailable"))
listener.RegisterEvent=register
-- Warning and spell delivery order varies. Use the exact GetTime value,
-- including the final group at Stop. Printed times can round to the same
-- hundredth even when the samples were distinct.
run("dungeon","capture")
now=5
for i=1,100 do listener:OnEvent("LUA_WARNING",payload) end
event("CURRENT_SPELL_CAST_CHANGED")
now=5.001
event("CURRENT_SPELL_CAST_CHANGED")
now=5.002
event("LUA_WARNING")
now=6
event("CURRENT_SPELL_CAST_CHANGED")
event("LUA_WARNING")
event("BAG_OPEN")
event("CURRENT_SPELL_CAST_CHANGED")
event("LUA_WARNING")
run("dungeon")
local shared="Shared timestamps=2 warnings=102 spell changes=3 peak warnings=100"
assert(has(shared) and has("Lua warnings (all)=103") and has("Spell changes=4"))
run("dungeon")
assert(has(shared), "rereading must not count the last group twice")
run("dungeon","capture")
event("CURRENT_SPELL_CAST_CHANGED")
event("LUA_WARNING")
timers[#timers][2]()
run("dungeon")
assert(has("Shared timestamps=1 warnings=1 spell changes=1 peak warnings=1"))
listener.RegisterEvent=function(self,name)
    if name=="CURRENT_SPELL_CAST_CHANGED" then return false end
    return register(self,name)
end
run("dungeon","capture")
event("LUA_WARNING")
run("dungeon")
assert(has("Shared timestamps=unavailable") and has("unsupported=CURRENT_SPELL_CAST_CHANGED"))
-- Named trials inspect only the security state of visible native fields.
listener.RegisterEvent=register
local checks, secret=0, {}
issecretvalue=function(v) return v==secret end
local function button()
    return {IsForbidden=function() return false end, IsVisible=function() return true end,
        itemContextMatchResult=3}
end
local slot,gear,bar=button(),button(),button()
local attributed=true
issecurevariable=function(b,key)
    assert(not combat and key=="itemContextMatchResult")
    checks=checks+1
    if b==slot then
        if attributed then return false,"Offhand" end
        return true
    end
    if b==gear then return false,"OtherName" end
    if b==bar then return true end
    error("unavailable")
end
local root=button()
root.Items={slot,button(),button(),button(),button()}
root.Items[2].IsForbidden=function() return true end
root.Items[3].itemContextMatchResult=nil
root.Items[4].itemContextMatchResult=secret
root.Items[5].IsVisible=function() return false end
root.size=#root.Items
root.GetBagSize=function() error("getter can mutate the frame") end
ContainerFrameCombinedBags=root
ContainerFrame1,ContainerFrame2=nil,nil
MainMenuBarBackpackButton=bar
addon.Canvas={nativeBagRestoreRequests=1,nativeBagShows=1}
run("dungeon","capture")
run("dungeon")
assert(checks==0)
run("dungeon","restored")
assert(checks==2)
combat=true
event("PLAYER_REGEN_DISABLED")
for i=1,1000 do event("CURRENT_SPELL_CAST_CHANGED") end
event("LUA_WARNING")
assert(checks==2)
combat=false
event("PLAYER_REGEN_ENABLED")
run("dungeon")
assert(checks==4 and has("restored") and has("bags=1/0/0/3") and has("bar=0/1/0/0"))
attributed=false
addon.Canvas.nativeBagShows=2
run("dungeon","manual")
event("CURRENT_SPELL_CAST_CHANGED")
run("dungeon")
assert(has("bags=0/1/0/3") and has("req=1 shows=2") and has("Manual trial includes"))
addon.Canvas.nativeBagRestoreRequests=0
run("dungeon","compare")
assert(has("Manual trial includes"), "compare must use the recorded session count")
run("dungeon","manual")
run("dungeon")
assert(not has("Manual trial includes") and has("req=0 shows=2"))
root.size=nil
run("dungeon","manual")
run("dungeon")
assert(has("bags=0/0/0/0*") and root.size==nil)
ContainerFrameCombinedBags=nil
run("dungeon","closed")
run("dungeon")
assert(has("bags=0/0/0/0"))
CharacterHeadSlot=gear
run("dungeon","gear")
run("dungeon")
assert(has("gear=0/0/1/0") and not has("OtherName"))
local count=checks
run("dungeon","compare")
assert(#output==5 and has("restored") and has("manual") and has("closed") and has("gear")
    and has("spells=1000") and has("warnings=1") and checks==count)
assert(has("Shared timestamps=1 warnings=1 spell changes=1000 peak warnings=1"))
run("dungeon","manual")
combat=true
run("dungeon")
assert(has("deferred:combat") and checks==count+2)
combat=false
issecurevariable=nil
run("dungeon","restored")
run("dungeon")
assert(has("unavailable") and not next(registered))
print("PASS: Forever captures and bounded native item field comparisons")
