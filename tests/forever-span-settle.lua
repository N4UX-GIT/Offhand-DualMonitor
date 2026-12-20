-- Exercise the real event handler and read-only Companion metric resolution.
StaticPopupDialogs, SlashCmdList = {}, {}
GetBuildInfo = function() return "1.60.1", "71542", "", 16001 end
local event, timer, combat
CreateFrame = function(_, name)
    return {RegisterEvent=function() end, SetScript=function(_, script, fn)
        if script == "OnEvent" and name == "OffhandEventFrame" then event = fn end
    end}
end
InCombatLockdown = function() return combat end
C_Timer = {NewTimer=function(delay, fn)
    timer = {delay=delay, run=fn, Cancel=function(self) self.cancelled=true end}
    return timer
end}
local addon = {}
assert(loadfile("Core/Init.lua"))("Offhand", addon)
addon.isForever, addon.db, addon.Mainhand = true, {enabled=true}, {rect={isSpanned=false}}
assert(loadfile("Core/Viewport.lua"))("Offhand", addon)
local scale, width, physical, preference = .64, 4266.67, 5120, "AUTO"
UIParent = {GetWidth=function() return width end, GetHeight=function() return 1200 end,
    GetEffectiveScale=function() return scale end}
GetPhysicalScreenSize=function() return physical, 1440 end
OffhandCompanionTopology = {schema=1,mode="DUAL_DISPLAY",physicalWidth=5120,physicalHeight=1440,
    game={x=2560,y=0,width=2560,height=1440},workspace={x=0,y=0,width=2560,height=1440}}
local status = "READY"
addon.Viewport.GetCompanionTopology=function()
    if status=="READY" then return OffhandCompanionTopology, status end
    return nil,status
end
addon.ManualCanvas={GetGeometryPreference=function(_,readonly)
    assert(readonly, "probing cannot commit geometry")
    return preference
end}
local log = ""
addon.Viewport.GetMetrics=function() return {isSpanned=true} end
addon.ApplyFullLayout=function() assert(addon._displayGeometryTransitionActive); log=log.."layout " end
addon.Viewport.RefreshForeverTextSize=nil
addon.Viewport.ScheduleSettledCompanionRefresh=nil
addon.RefreshCompanionNoticeState=function() end
addon.Bridges={DisplaySettled=function() assert(not addon._displayGeometryTransitionActive); log=log.."bridge " end}
addon.HUD={UpdateForeverRecoveryLayout=function() log=log.."offer " end}
local function start(delay)
    event(nil,"DISPLAY_SIZE_CHANGED")
    assert(timer.delay==delay,tostring(timer.delay))
    return timer
end
addon._settledDisplaySpanned=false
local opening=start(.05)
addon.Mainhand.rect.isSpanned=true
opening.run()
assert(log=="layout bridge offer " and not addon._displayDebounceTimer)
assert(addon._settledDisplaySpanned==true)
start(.75)
addon._settledDisplaySpanned=false
log=""
local first=start(.05)
local second=start(.05)
assert(first.cancelled)
first.run()
assert(log=="" and timer==second)
scale=.65
second.run()
assert(timer.delay==.70 and log=="")
local stale=timer
start(.05)
stale.run()
assert(stale.cancelled and log=="")
OffhandCompanionTopology.game.x=0
timer.run()
assert(timer.delay==.70 and log=="")
timer.run()
assert(log=="layout bridge offer ")
physical=2560; start(.75)
physical=5120; width=2133; start(.75)
width=4266.67; combat=true; start(.75)
combat=false; addon._settledDisplaySpanned=true; start(.75)
addon._settledDisplaySpanned=false; addon.db.enabled=false; start(.75)
addon.db.enabled=true; status="RESTORED"; start(.75)
status="READY"; preference="MANUAL"; start(.75)
preference="AUTO"; start(.05); addon._loggingOut=true; timer.run()
assert(log=="layout bridge offer ")
print("PASS: exact Companion span confirmation, cancellation and conservative fallback")
