local root,combat=.64,false
local timers,hooks={},{}
UIParent={GetScale=function()return root end}
InCombatLockdown=function()return combat end
C_Timer={After=function(_,fn)timers[#timers+1]=fn end}
hooksecurefunc=function(t,k,fn)
 local old=t[k];hooks[#hooks+1]={t,k};t[k]=function(...)old(...);fn(...)end
end
local a={db={enabled=true},Viewport={GetMetrics=function()return{isSpanned=true}end}}
local calls=0
function a:ApplyFullLayout(preserveScale)
 assert(preserveScale==true,'external scale change must preserve player-selected root')
 assert(not combat);calls=calls+1
end
EllesmereUIDB={ppUIScale=.64}
EllesmereUI={PP={perfect=768/1440}}
local pp=EllesmereUI.PP
function pp.UpdateMult()pp.mult=pp.perfect/EllesmereUIDB.ppUIScale end
function pp.SetUIScale(v)if combat then return end;EllesmereUIDB.ppUIScale=v;root=v;pp.UpdateMult()end
local Bridges=dofile('tests/support/core-bridges.lua').Load(a,{'Bridges/EllesmereUI/Bridge.lua','Bridges/EllesmereUI/Scale.lua'})
local c=a.API.GetBridgeNamespace('EllesmereUI').Scale
c:Refresh()
root=.4344242424;c:Refresh()
assert(math.abs(pp.mult-pp.perfect/root)<1e-9,'pixel grid retained saved scale after Offhand root change')
assert(EllesmereUIDB.ppUIScale==.64,'pixel-grid sync rewrote the saved EUI scale')
pp.UpdateMult();assert(math.abs(pp.mult-pp.perfect/root)<1e-9,'vendor refresh lost the actual pixel grid')
for _=1,4 do c:Refresh()end
assert(#hooks==2,'scale hooks duplicated')
pp.SetUIScale(.8);pp.SetUIScale(.9)
assert(#timers==1,'slider changes must coalesce')
table.remove(timers,1)();assert(calls==1 and root==.9,'layout did not retain the selected scale')
pp.SetUIScale(.7);a.db.enabled=false;table.remove(timers,1)();assert(calls==1,'disabled addon ran delayed geometry')
pp.UpdateMult();assert(pp.mult==pp.perfect/.7,'disabled adapter changed vendor behavior')
a.db.enabled=true;combat=true;pp.SetUIScale(.85);assert(#timers==0,'combat setter queued unsafe layout')
combat=false;pp.SetUIScale(.85);combat=true;table.remove(timers,1)();assert(calls==1,'combat callback ran layout')
combat=false;pp.SetUIScale(.85);table.remove(timers,1)();assert(calls==2)
a.Viewport.GetMetrics=function()return{isSpanned=false}end
pp.SetUIScale(.75);assert(#timers==0,'unspanned setter requested spanned geometry')
pp.perfect=0/0;pp.UpdateMult=function()pp.mult=.123 end;c:Refresh()
assert(pp.mult==.123,'invalid physical ratio overwrote the vendor result')
EllesmereUI=nil;c:Refresh()

-- The bridge contract: registered before EllesmereUI exists and reached
-- through the RefreshScale dispatcher of the full layout pass.
local ids=Bridges:List()
assert(#ids==1 and ids[1]=='EllesmereUI','the scale bridge must register as EllesmereUI before EllesmereUI exists')
local refreshed=0
EllesmereUI={PP={perfect=768/1440,UpdateMult=function() refreshed=refreshed+1 end}}
a.Viewport.GetMetrics=function()return{isSpanned=true}end
root=.5;Bridges:Refresh('layout');Bridges:Refresh('tick')
assert(refreshed==0,'only RefreshScale may reach the scale adapter')
Bridges:RefreshScale()
assert(refreshed==1 and math.abs(EllesmereUI.PP.mult-EllesmereUI.PP.perfect/.5)<1e-9,
    'RefreshScale must hook a late EllesmereUI and sync its pixel grid')
EllesmereUI.PP.UpdateMult=function() error('vendor boom') end;Bridges:RefreshScale()
assert(Bridges.errors.EllesmereUI and Bridges.errors.EllesmereUI:find('vendor boom',1,true),
    'a failing vendor refresh must be recorded by the dispatcher')
EllesmereUI=nil

-- Scale-change resync: when RefreshScale shifts PP.mult while spanned, EllesmereUI's
-- pixel-grid borders and unit-frame layout refresh once per scale delta, without
-- repeating on unchanged refreshes or while inactive/in combat.
do
    local resnapCalls, pxCalls, reloadCalls = 0, 0, 0
    local scaleMetrics = { isSpanned = true }
    local scaleAddon = {
        db = { enabled = true },
        Viewport = { GetMetrics = function() return scaleMetrics end },
        ApplyFullLayout = function() end,
    }
    dofile('tests/support/core-bridges.lua').Load(scaleAddon, {'Bridges/EllesmereUI/Bridge.lua', 'Bridges/EllesmereUI/Scale.lua'})
    local bridgeScale = scaleAddon.API.GetBridgeNamespace('EllesmereUI').Scale

    root = 0.64
    EllesmereUIDB = { ppUIScale = 0.64 }
    EllesmereUI = {
        PP = {
            perfect = 768 / 1440,
            mult = (768 / 1440) / 0.64,
            UpdateMult = function() EllesmereUI.PP.mult = EllesmereUI.PP.perfect / EllesmereUIDB.ppUIScale end,
            ResnapAllBorders = function() resnapCalls = resnapCalls + 1 end,
        },
        ReapplyPxBorders = function() pxCalls = pxCalls + 1 end,
    }
    _G._EUF_ReloadFrames = function() reloadCalls = reloadCalls + 1 end
    local fonts,visible=0,true
    _G.EllesmereUIQuestTracker={RefreshFonts=function() fonts=fonts+1 end}
    _G.EUI_CustomQuestTracker={IsVisible=function() return visible end}
    timers = {}

    -- Spanning changes UIParent scale without firing UI_SCALE_CHANGED.
    root = 0.4344242424
    bridgeScale:Refresh()
    assert(resnapCalls == 1 and pxCalls == 1 and #timers == 1,
        'pixel-grid shift on Refresh must resnap borders and schedule one coalesced frame reload')
    -- Repeat calls at the same scale do not refire border/reload work.
    bridgeScale:Refresh()
    assert(resnapCalls == 1 and pxCalls == 1 and #timers == 1,
        'unchanged pixel grid must not queue duplicate border/reload passes')
    table.remove(timers, 1)()
    assert(reloadCalls == 1, 'coalesced frame reload must run outside combat while active')
    assert(fonts==1,'the tracker must remeasure once on the new grid')

    -- Combat suppresses both resnap/reload scheduling and pending timer execution.
    root = 0.50
    combat = true
    bridgeScale:Refresh()
    assert(resnapCalls == 1 and pxCalls == 1 and #timers == 0,
        'combat lockdown must prevent scale-change border/reload dispatch')
    combat = false
    bridgeScale:Refresh()
    assert(resnapCalls == 2 and pxCalls == 2 and #timers == 1,
        'scale change after leaving combat must resync borders and schedule reload')
    scaleAddon.db.enabled = false
    table.remove(timers, 1)()
    assert(reloadCalls == 1, 'pending reload must yield if Offhand is disabled before it runs')
    assert(fonts==1)

    _G._EUF_ReloadFrames = nil
    scaleAddon.db.enabled=true
    for _,v in ipairs({.64,.70,.62}) do
        root=v
        visible=v~=.64
        bridgeScale:Refresh()
        assert(#timers==1,'standalone tracker needs a grid update without unit frames')
        combat=v==.70
        table.remove(timers,1)()
        combat=false
        assert(fonts==(v==.62 and 2 or 1),'hidden, inactive or combat tracker was refreshed')
    end
    -- Only the reviewed Gamepad queue can be requested directly. Tracker
    -- remeasurement still runs on the timer with the original safety checks.
    local oldAddOns = C_AddOns
    local api = scaleAddon.API
    local gamepad, forever, core, unit = true, true, "10.2.7", "10.2.7"
    api.IsForeverClient = function() return forever end
    api.IsNativeGamepadInterface = function() return gamepad end
    C_AddOns = {GetAddOnMetadata = function(name, key)
        assert(key == "Version")
        if name == "EllesmereUI" then return core end
        if name == "EllesmereUIUnitFrames" then return unit end
    end}
    local requests = 0
    local function queue() requests = requests + 1 end
    local units = {ReloadFrames = queue}
    EllesmereUI._ModuleNS = {EllesmereUIUnitFrames = units}
    _G._EUF_ReloadFrames = queue
    local function check(direct)
        local before, trackerBefore = requests, fonts
        root = root + .01
        bridgeScale:Refresh()
        bridgeScale:Refresh()
        assert(#timers == 1 and fonts == trackerBefore, "tracker must stay deferred")
        assert(requests == before + (direct and 1 or 0), "unexpected unit refresh timing")
        table.remove(timers, 1)()
        assert(requests == before + 1 and fonts == trackerBefore + 1, "duplicate or missed scale work")
    end
    check(true)
    gamepad = false
    check(false)
    gamepad, forever = true, false
    check(false)
    forever, unit = true, "10.2.8"
    check(false)
    core, unit = "10.2.8", "10.2.7"
    check(false)
    core, units.ReloadFrames = "10.2.7", function() end
    check(false)
    units.ReloadFrames = queue
    local initial, priorFonts = requests, fonts
    root = .64
    bridgeScale:Refresh()
    root = .70
    bridgeScale:Refresh()
    assert(requests == initial + 2 and #timers == 1, "tracker timer swallowed the final grid change")
    table.remove(timers, 1)()
    assert(requests == initial + 2 and fonts == priorFonts + 1, "timer repeated queued unit work")
    local attempts = 0
    units.ReloadFrames = function()
        attempts = attempts + 1
        if attempts == 1 then error("queue unavailable") end
    end
    _G._EUF_ReloadFrames = units.ReloadFrames
    root = .60
    bridgeScale:Refresh()
    table.remove(timers, 1)()
    assert(attempts == 2, "a failed request must retain the deferred fallback")
    units.ReloadFrames, _G._EUF_ReloadFrames = queue, queue
    local replacements = 0
    root = .57
    bridgeScale:Refresh()
    _G._EUF_ReloadFrames = function() replacements = replacements + 1 end
    table.remove(timers, 1)()
    assert(replacements == 1, "a replaced callback must receive the deferred request")
    local before = requests
    _G._EUF_ReloadFrames = queue
    combat, root = true, .53
    bridgeScale:Refresh()
    combat = false
    assert(requests == before and #timers == 0, "in-combat grid change reached the unit queue")
    C_AddOns, _G._EUF_ReloadFrames = oldAddOns, nil
    _G.EllesmereUIQuestTracker,_G.EUI_CustomQuestTracker=nil,nil
    EllesmereUI = nil
end
print('PASS: Ellesmere pixel grid follows actual root; external scale refresh preserves preferences and yields when inactive/combat through the bridge contract')
