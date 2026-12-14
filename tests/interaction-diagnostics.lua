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
assert(not listener and not next(timers))
combat=true
run("dungeon","capture")
assert(not listener)
combat=false
run("dungeon","capture")
local expiry=timers[1][2]
run("merchant","capture")
assert(has("diag dungeon") and not registered.MERCHANT_SHOW)
local calls=0
WorldMapFrame={IsVisible=function() calls=calls+1 return true end}
ContainerFrame1={IsForbidden=function() return true end, IsVisible=function() error("forbidden") end}
combat=true
event("PLAYER_REGEN_DISABLED")
now=3
for i=1,10000 do event("CURRENT_SPELL_CAST_CHANGED") end
event("BAG_OPEN")
event("BAG_CLOSED")
assert(calls==1 and #timers==1)
combat=false
reads,moves=12,4
event("PLAYER_REGEN_ENABLED")
run("dungeon")
assert(not next(registered) and has("Companion live") and has("instance=party") and has("bags=Bags")
    and has("Spell changes=10000 last=+3.00s") and has("opens=1 closes=1")
    and has("map=visible backpack=forbidden") and has("followReads=2 glideRequests=1"))
local y=100
MerchantFrame={IsShown=function() return true end, IsVisible=function() return true end,
    GetPoint=function() return "TOPLEFT",UIParent,"BOTTOMLEFT" end,
    GetLeft=function() return 100 end, GetBottom=function() return y end,
    GetWidth=function() return 200 end, GetHeight=function() return 400 end,
    GetEffectiveAlpha=function() return 1 end,
    SetPoint=function() error("moved merchant") end, Show=function() error("opened merchant") end}
timers={}
run("merchant","capture")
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
assert(#output==26)
print("PASS: bounded Forever captures isolate events, skip spell payloads, track follow deltas and merchant clipping")
