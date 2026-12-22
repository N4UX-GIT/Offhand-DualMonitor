local addon = {isForever = true, modules = {}, db = {enabled = true}}
local metrics = {
    isSpanned = true, physicalHeight = 2560, gamePixelHeight = 1440,
    gameLeft = 1000, gameRight = 3000, gameBottom = 100, gameTop = 1100,
    workspaceLeft = 0, workspaceRight = 1000, workspaceBottom = 0, workspaceTop = 1200,
}
addon.Viewport = {GetMetrics = function() return metrics end}
UIParent = {
    GetEffectiveScale = function() return 0.5 end,
    GetHeight = function() return 1000 end,
}

local combat = false
InCombatLockdown = function() return combat end
-- Core and each options bridge create their own event frame; observer.onEvent
-- delivers an event to every frame that registered it.
local frames = {}
CreateFrame = function()
    local f = {events = {}}
    function f:RegisterEvent(event) self.events[event] = true end
    function f:RegisterUnitEvent(event, unit) self.events[event] = unit end
    function f:SetScript(_, script) self.script = script end
    frames[#frames + 1] = f
    return f
end
local observer = {}
function observer.onEvent(_, event, ...)
    for _, f in ipairs(frames) do
        if f.events[event] and f.script then f.script(f, event, ...) end
    end
end
hooksecurefunc = function(target, key, after)
    local native = target[key]
    target[key] = function(...)
        native(...)
        after(...)
    end
end

local function frame(parent, scale, width, height, left, top)
    local f = {
        parent = parent, scale = scale, width = width, height = height,
        left = left, top = top, shown = true, protected = false,
        anchor = {"CENTER", UIParent, "CENTER", 0, 0},
    }
    function f:GetScale() return self.scale end
    function f:GetEffectiveScale()
        return self.scale * (self.parent and self.parent:GetEffectiveScale() or 1)
    end
    function f:GetWidth() return self.width end
    function f:GetHeight() return self.height end
    function f:GetLeft() return self.left end
    function f:GetRight() return self.left + self.width end
    function f:GetTop() return self.top end
    function f:GetBottom() return self.top - self.height end
    function f:GetParent() return self.parent end
    function f:GetName() return self.name end
    function f:GetNumPoints() return self.anchor and 1 or 0 end
    function f:GetPoint() return unpack(self.anchor, 1, 5) end
    function f:IsShown() return self.shown end
    f.IsVisible = f.IsShown
    function f:IsProtected() return self.protected end
    function f:IsForbidden() return false end
    function f:SetScale(value) self.scale = value end
    function f:SetHeight(value) self.height = value end
    function f:ClearAllPoints() self.anchor = nil end
    function f:SetPoint(...) self.anchor = {...} end
    return f
end

assert(loadfile("Core/PopupBounds.lua"))("Offhand", addon)
dofile("tests/support/core-bridges.lua").Load(addon, {"Bridges/ItemRack/Bridge.lua", "Bridges/Questie/Options.lua"})
addon.PopupBounds:Initialize()

-- Settings already loaded, Setup created on demand by the same DPP factory.
do
    local settings, setup = frame(UIParent,1,800,600,600,900), frame(UIParent,1,700,540,650,870)
    local trial, save = frame(UIParent,1,420,140,790,570),frame(UIParent,1,420,140,790,570)
    local widgets = {SettingsOutside=function() end, SettingsParts=function(_, f)
        if f==settings or f==setup then return {dragon=true,search=f==settings} end
        if f==trial or f==save then
            return {title={GetText=function() return f==trial and "Localized size" or "Save" end}}
        end
    end}
    function widgets:SettingsFrame() end
    for _, f in ipairs({settings,setup,trial,save}) do
        function f:HookScript(name, cb) self[name]=cb end
        function f:IsMovable() return self==settings end
        function f:SetMovable(v) self.movable=v end
        function f:RegisterForDrag(b) self.button=b end
        function f:StartMoving() self.drag=true end
        function f:StopMovingOrSizing() self.drag=false end
    end
    function UIParent:GetChildren() return settings end
    local events, addons, timer = {}, C_AddOns, C_Timer
    C_AddOns = {GetAddOnMetadata=function() return "v0.8.5" end}
    C_Timer = {After=function(_, callback) callback() end}
    function widgets:SettingsCheckWidth(check) return check.width or 0 end
    local options = {style={Widgets=widgets,Kit=function() return {height=30} end},
        Modules=function() return {} end, On=function(_, key, cb)
            local before = events[key]
            events[key] = function(...)
                if before then before(...) end
                cb(...)
            end
        end}
    DefaultUIPlusPlus={OptionsAPI=function() return options end}
    assert(loadfile("Bridges/DefaultUIPlusPlus/Bridge.lua"))("Offhand",addon)
    local bridge=addon.Bridges:Get("DefaultUIPlusPlus")
    bridge:Refresh("load")
    local function scaledMap(scale)
        return addon.Bridges:HasRole("map.nativeScaleMultiplier",function(entry) return entry.matches(scale) end)
    end
    function options:Values(key,element)
        assert(key=="windows" and element=="questlog")
        return {version="forever",size=120}
    end
    assert(not scaledMap(1.2))
    events.MODULE_STATE_CHANGED("windows","enabled")
    assert(scaledMap(1.2) and not scaledMap(1.37))
    C_AddOns.GetAddOnMetadata = function(folder)
        return folder == "DefaultUIPlusPlus" and "v0.8.7" or "v0.8.5"
    end
    assert(not scaledMap(1.2), "mixed DPP versions must leave the native map alone")
    C_AddOns.GetAddOnMetadata = function() return "v0.8.7" end
    assert(scaledMap(1.2), "0.8.7 uses the same map multiplier")
    events.MODULE_STATE_CHANGED("windows","disabled")
    options.Values=nil
    assert(not scaledMap(1.2))
    assert(settings.anchor[4]==1600)
    widgets:SettingsOutside(setup)
    assert(setup.movable and setup.button=="LeftButton")
    setup:OnShow()
    assert(setup.anchor[4]==1650)
    setup:OnDragStart()
    setup.left=50
    setup:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",50,870)
    setup:OnDragStop()
    assert(setup.drag==false and setup.anchor[4]==50)
    settings.left=600
    settings:SetPoint("CENTER",UIParent,"CENTER",0,0)
    addon.PopupBounds:RefreshAddonOptions()
    assert(settings.anchor[4]==1600 and setup.anchor[4]==50)
    -- DPP's fixed size trial is created without a SettingsOutside call.
    -- Its Save prompt has the same dimensions and must remain untouched.
    local lib, oldWidth=LibStub, UIParent.GetWidth
    LibStub={GetLibrary=function() return {GetLocale=function(_, name)
        assert(name=="DefaultUIPlusPlus_Options")
        return {SIZE_TITLE="Localized size"}
    end} end}
    function UIParent:GetWidth() return 3000 end
    function UIParent:GetChildren() return settings,setup,trial,save end
    function trial:GetFrameStrata() return "FULLSCREEN_DIALOG" end
    save.GetFrameStrata=trial.GetFrameStrata
    widgets:SettingsFrame(UIParent,{strata="FULLSCREEN_DIALOG",height=140,width=420,movable=false})
    assert(trial.OnShow and not save.OnShow and not trial.movable and not trial.OnDragStart)
    trial:OnShow()
    assert(trial.anchor[1]=="CENTER" and trial.anchor[4]==500 and trial.anchor[5]==100)
    metrics.isSpanned=false
    addon.PopupBounds:RefreshAddonOptions()
    assert(trial.anchor[4]==0 and trial.anchor[5]==0)
    trial.shown=false
    LibStub,UIParent.GetWidth=lib,oldWidth
    assert(settings.anchor[1]=="CENTER" and setup.anchor[4]==50)
    metrics.isSpanned=true
    -- A panel can stay visible through ApplyFullLayout without OnShow.
    addon._displayGeometryTransitionActive=true
    bridge:Refresh("layout")
    bridge:Refresh("tick")
    assert(settings.anchor[1]=="CENTER")
    addon._displayGeometryTransitionActive=false
    bridge:Refresh("tick")
    assert(settings.anchor[4]==1600 and setup.anchor[4]==50)
    settings:SetPoint("CENTER",UIParent,"CENTER",0,0)
    bridge:Refresh("tick")
    assert(settings.anchor[1]=="CENTER", "settled panels should not poll")
    local toolbar = frame(UIParent,1,800,30,600,900)
    toolbar.HookScript = settings.HookScript
    function toolbar:IsMovable() return true end
    function toolbar:GetFrameStrata() return "DIALOG" end
    function toolbar:GetScript() return function() end end
    local check = {IsForbidden=toolbar.IsForbidden,GetObjectType=function() return "CheckButton" end}
    function toolbar:GetChildren() return check,check end
    function UIParent:GetChildren() return toolbar end
    local ns = addon.API.GetBridgeNamespace("DefaultUIPlusPlus")
    events.MOVER_TOGGLED(true)
    assert(not ns.MoverToolbar and not toolbar.OnShow, "a foreign dialog must not be moved")
    events.MOVER_TOGGLED(false)
    check.width = 82
    events.MOVER_TOGGLED(true)
    assert(ns.MoverToolbar == toolbar and toolbar.anchor[4] == 1600 and toolbar.OnShow)
    local oldWidth, oldHeight = UIParent.GetWidth, UIParent.GetHeight
    function UIParent:GetWidth() return 3000 end
    function UIParent:GetHeight() return 1200 end
    toolbar:SetPoint("TOP", UIParent, "TOP", 0, -96)
    for i = 1, 2 do
        toolbar:OnShow()
        assert(toolbar.anchor[1]=="TOP" and toolbar.anchor[4]==500 and toolbar.anchor[5]==-196)
    end
    metrics.isSpanned=false
    toolbar:OnShow()
    assert(toolbar.anchor[4]==0 and toolbar.anchor[5]==-96)
    metrics.isSpanned=true
    UIParent.GetWidth, UIParent.GetHeight = oldWidth, oldHeight
    assert(events.LAYOUT_ELEMENTS_CHANGED and events.SCALE_CHANGED)
    local hud = addon.API.GetBridgeNamespace("HUD")
    local bounds, delta = hud.Bounds, addon.API.GetGameAnchorDelta
    local function outline(label, visible)
        local f = frame(UIParent,1,120,40,935,900)
        f.shown = visible
        f:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",935,860)
        local text = {GetObjectType=function() return "FontString" end, GetText=function() return label end}
        function f:GetChildren()
            return {IsForbidden=f.IsForbidden, GetRegions=function() return text,text end}
        end
        return f
    end
    local root = frame(UIParent,1,3000,1200,0,1200)
    root.GetScript = toolbar.GetScript
    function root:GetFrameStrata() return "HIGH" end
    function root:GetChildren()
        return outline("Player",true),outline("Main",true),outline("Cast",false),outline("Cast",true),
            outline("Raid Warning",true),outline("Pet Cast",true),outline("Pet Cast",true)
    end
    function UIParent:GetChildren() return toolbar,root end
    local api = {Modules=function() return {{key="bars"}} end}
    function api:Elements(owner)
        if owner=="core" then return {{key="hud.raidwarning",label="Raid Warning"}} end
        return {{key="unit.player",label="Player"},{key="bar.main",label="Main"},
            {key="cast.player",label="Cast"},{key="cast.pet",label="Pet Cast"}}
    end
    function hud.Bounds(f)
        if f then return {left=f.left,bottom=f:GetBottom(),width=f.width,height=f.height} end
    end
    function addon.API.GetGameAnchorDelta() return 500,0 end
    local rect = {isSpanned=true,left=1000,right=3000,bottom=0,top=1200,width=2000,height=1200}
    local positions = ns.GetMoverExtras(api,rect,{})
    assert(positions["cast.player"].x==1435 and positions["hud.raidwarning"].x==1435)
    local centered = ns.GetMoverExtras(api,rect,{},{["cast.player"]={left=1863,bottom=228}})
    assert(centered["cast.player"].x==1863 and centered["cast.player"].y==228)
    rect.isSpanned=false
    assert(not ns.GetMoverExtras(api,rect,{}))
    local single = ns.GetMoverExtras(api,rect,{},{["cast.player"]={left=1863,bottom=228}})
    assert(single["cast.player"].y==228 and not single["hud.raidwarning"])
    local clip = outline("Tracked Bars",true)
    clip.left, clip.top, clip.width, clip.height = -46,770,330,80
    local before, getElements, getChildren = BuffBarCooldownViewer, api.Elements, root.GetChildren
    BuffBarCooldownViewer = frame(UIParent,1,330,63,0,753)
    function api:Elements(owner)
        if owner=="core" then return {{key="hud.cooldownbars",label="Tracked Bars"}} end
        return getElements(self,owner)
    end
    function root:GetChildren() return clip,getChildren(self) end
    local screen = {isSpanned=false,left=0,right=2244,bottom=0,top=1200,width=2244,height=1200}
    local correction = ns.GetMoverExtras(api,screen,{},nil,true)
    assert(correction["hud.cooldownbars"].x==0 and correction["hud.cooldownbars"].y==690)
    assert(not correction["cast.player"] and not ns.GetMoverExtras(api,screen,{},nil,false))
    assert(not ns.GetMoverExtras(api,screen,{["hud.cooldownbars"]={}},nil,true))
    BuffBarCooldownViewer.left = 20
    assert(not ns.GetMoverExtras(api,screen,{},nil,true)["hud.cooldownbars"])
    BuffBarCooldownViewer,api.Elements,root.GetChildren = before,getElements,getChildren
    rect.isSpanned=true
    assert(not positions["cast.pet"] and not ns.GetMoverExtras(api,rect,{["cast.player"]={}})["cast.player"])
    hud.Bounds, addon.API.GetGameAnchorDelta = bounds, delta
    events.MOVER_TOGGLED(false)
    assert(not ns.MoverToolbar)
    toolbar.shown = false
    -- A burst of deferred solves must finish before the MovedRects
    -- callback sees our projected positions. Only the final solve runs.
    local scheduled, refreshed = {}, 0
    function C_Timer.NewTimer(seconds, callback)
        local t = {run=callback, delay=seconds}
        function t:Cancel() self.cancelled=true end
        scheduled[#scheduled+1]=t
        return t
    end
    local cooldowns, early = 0, 0
    ns.Transfer = {RefreshPreset=function(_, moving, settled, unstored)
            if unstored then assert(not moving and settled); early=early+1; return false end
            refreshed=refreshed+1; return true
        end,
        RefreshCooldowns=function() cooldowns=cooldowns+1 end}
    events.LAYOUT_CHANGED()
    events.LAYOUT_ELEMENTS_CHANGED()
    events.LAYOUT_CHANGED()
    bridge:Refresh("tick")
    assert(refreshed==0 and scheduled[1].cancelled and #scheduled==2)
    scheduled[2].run()
    -- Even a frame slower than 200 ms must finish the provider's
    -- MovedRects comparison before Offhand may project stored bars.
    bridge:Refresh("tick")
    local afterRegistration
    function options:Soon(key, delay, callback)
        assert(key == "Offhand.cooldowns.registered" and delay == 0)
        afterRegistration = callback
    end
    local reset
    options:On("LAYOUT_CHANGED", function() reset=true end)
    options:On("SCALE_CHANGED", function() reset=true end)
    bridge:DisplaySettled()
    assert(early==1 and refreshed==0 and #scheduled==3 and cooldowns==3)
    options.Soon = nil
    assert(afterRegistration)()
    assert(cooldowns==4 and refreshed==0)
    -- Late PlaceAll after a display settle can reset the player and
    -- corners again. Request the same unstored-only pass immediately.
    function ns.Transfer:LostProjection() return reset end
    events.LAYOUT_CHANGED()
    assert(early==2 and refreshed==0)
    reset=false
    events.SCALE_CHANGED()
    assert(early==3 and refreshed==0)
    local verifier = frames[#frames]
    local resized
    local band = {HookScript=function(_, event, fn)
        assert(not resized and event=="OnSizeChanged")
        resized=fn
    end}
    ns.WatchBand(band)
    ns.WatchBand(band)
    reset=false
    resized()
    verifier.script(verifier)
    assert(early==3)
    reset=true
    verifier.script(verifier)
    assert(early==4 and refreshed==0)
    combat=true
    verifier.script(verifier)
    combat=false
    reset=false
    verifier.script(verifier)
    assert(early==4 and refreshed==0 and verifier.script==nil)
    ns.Transfer.LostProjection=nil
    assert(scheduled[3].cancelled)
    scheduled[4].run()
    assert(refreshed==0)
    scheduled[5].run()
    assert(refreshed==1)
    -- A resize can cause a separate single-piece placement without
    -- LAYOUT_CHANGED. Neither a bare offset write nor our correction
    -- should trigger another pass.
    do
        local part = {SetPoint=function() end, ClearAllPoints=function() end}
        function part:HookScript(key, fn) assert(not self[key]); self[key]=fn end
        ns.WatchCooldown(part)
        ns.WatchCooldown(part)
        local oldTime, now = GetTime, 20
        GetTime = function() return now end
        local before = cooldowns
        part:ClearAllPoints(); part:SetPoint()
        part:OnSizeChanged(); part:SetPoint()
        assert(cooldowns==before)
        part:ClearAllPoints(); part:SetPoint(); part:SetPoint()
        assert(cooldowns==before+1 and refreshed==1)
        -- A same-frame PlaceAll must not consume the pending size job.
        now = now + 1
        part:ClearAllPoints(); part:SetPoint()
        part:ClearAllPoints(); part:SetPoint()
        assert(cooldowns==before+2 and refreshed==1)
        GetTime = oldTime
    end
    local clock, delay, run = GetTime
    GetTime = function() return 10 end
    ns.Transfer.centeredDefaults = true
    function C_Timer.After(seconds, callback)
        assert(not run, "DPP solve already pending")
        delay, run = seconds, callback
    end
    events.LAYOUT_CHANGED()
    assert(delay == 0)
    run()
    run = nil
    for i=1,40 do events.LAYOUT_CHANGED(); events.LAYOUT_ELEMENTS_CHANGED() end
    assert(refreshed==2 and delay>0 and delay<=.1)
    run()
    assert(refreshed==3)
    GetTime=clock
    -- DPP reads the chat before it sends LAYOUT_CHANGED, and once
    -- again on the frame after Edit Mode closes or a layout is applied.
    local holder, queue, projected, previous = {ClearAllPoints=function() end}, {}, false, EventRegistry
    function holder:HookScript(event,cb) self[event]=cb end
    local close, jobs = nil, {}
    function options:Soon(key, delay, cb)
        assert(delay == 0)
        jobs[#jobs+1] = cb
    end
    EventRegistry = {RegisterCallback=function(_, event, cb, owner, arg)
        if event == "EditMode.Exit" then
            assert(arg, "a bound callback must run before DPP queues its notification")
            close = function() cb(owner, arg) end
        end
    end}
    function C_Timer.After(_, cb) queue[#queue+1]=cb end
    function ns.Transfer:SuspendChat(f)
        assert(f == holder)
        if not projected then return end
        projected = false
        return true
    end
    function ns.Transfer:ResumeChat(f)
        assert(f == holder and not projected)
        projected = true
        return true
    end
    function ns.Transfer:RefreshPreset()
        refreshed = refreshed + 1
        projected = ns.WatchChat(holder)
        return true
    end
    -- DPP appends listeners. Chat registers Frame.Layout before holding
    -- the window. Offhand may already have registered its preset listener.
    local layout = events.LAYOUT_CHANGED
    local apply
    events.LAYOUT_CHANGED = function()
        layout()
        if apply then jobs[#jobs+1] = apply end
    end
    function options:On(key, callback)
        local before = events[key]
        events[key] = function(...)
            if before then before(...) end
            callback(...)
        end
    end
    local function flush()
        local first = queue
        queue = {}
        for _,cb in ipairs(first) do cb() end
    end
    -- A timer that runs mid-resize cannot fit against the interim
    -- canvas. The settled callback consumes the queued layout exactly
    -- once, starting the first chat read before the next render.
    local beforeFit = refreshed
    jobs[#jobs+1] = function() assert(not projected, "initial Frame.Apply read clamped chat") end
    addon._displayGeometryTransitionActive = true
    events.SCALE_CHANGED()
    flush()
    bridge:Refresh("layout")
    addon.Bridges:DisplaySettled()
    assert(refreshed == beforeFit and not close and #queue == 1)
    addon._displayGeometryTransitionActive = false
    addon.Bridges:DisplaySettled()
    assert(refreshed == beforeFit + 1 and close and not projected and not ns.WatchChat(holder))
    local watch = frames[#frames]
    flush()
    assert(refreshed == beforeFit + 1 and not projected and #queue == 0, "duplicate DPP fit after resize")
    local function settle(ready)
        assert(scheduled[#scheduled].delay == (ready and 0 or .4), "unexpected DPP chat delay")
        for _=1,ready and 2 or 3 do
            assert(not projected)
            scheduled[#scheduled].run()
        end
        flush()
        assert(projected and #queue==0)
    end
    -- Finish on the same DPP scheduler tick as the last native read.
    -- An unpaired update must still invalidate this fast path.
    local initial = scheduled[#scheduled]
    assert(#jobs == 2 and initial.delay == 0)
    table.remove(jobs,1)()
    table.remove(jobs,1)()
    assert(projected and initial.cancelled and refreshed == beforeFit+2 and #queue == 0)
    initial.run()
    assert(projected and refreshed == beforeFit+2 and initial == scheduled[#scheduled])
    function holder:SetWidth(w) self:OnSizeChanged(w,220) end
    ns.SetChatWidth(holder,413)
    assert(projected and initial == scheduled[#scheduled], "own width change must not drop the first clamp")
    holder:OnSizeChanged(413,221)
    assert(not projected, "a later holder resize must still suspend projection")
    settle()
    -- Restore and span again with the same holder. A new geometry
    -- change before the queued read finishes must keep the fallback.
    ns.WatchChat(nil)
    projected = false
    assert(not ns.WatchChat(holder) and #jobs == 1)
    watch.script(watch,"DISPLAY_SIZE_CHANGED")
    table.remove(jobs,1)()
    assert(not projected)
    settle()
    ns.WatchChat(nil)
    projected = false
    assert(not ns.WatchChat(holder) and #jobs == 1)
    combat = true
    table.remove(jobs,1)()
    assert(not projected)
    combat = false
    settle(true)
    -- A single-screen holder still attached at its old size can be
    -- projected before DPP's .25s resize solve. The next PlaceAll
    -- must still sample unclamped chat, even on this first render.
    ns.WatchChat(nil)
    projected = false
    local originalFit = ns.Transfer.RefreshPreset
    function ns.Transfer:RefreshPreset(_, settled)
        self.RefreshPreset = originalFit
        assert(settled)
        projected = ns.WatchChat(holder, true)
        return true
    end
    bridge:Refresh("layout")
    bridge:DisplaySettled()
    assert(projected, "warm display handoff waited for a slow DPP solve")
    -- Scale.announce places the holder and then Chat's SCALE_CHANGED
    -- listener synchronously calls SetSize even if its size is unchanged.
    -- Boot's older resize job can run before the deferred chat read.
    local function warmScale(invalidate)
        local count = #jobs
        GetTime = function() return 20.185 end
        holder:ClearAllPoints()
        holder:ClearAllPoints()
        apply = function() assert(not projected, "next Frame.Apply read projected chat") end
        events.LAYOUT_CHANGED()
        apply = nil
        assert(not projected, "DPP scale-change SetSize cached a projected chat origin")
        if invalidate then watch.script(watch, "DISPLAY_SIZE_CHANGED") end
        for i = 1, count do table.remove(jobs,1)() end
        assert((not not projected) == (not invalidate), "wrong chat clamp at render")
        GetTime = function() return 20.966 end
        local due = jobs
        jobs = {}
        for _,cb in ipairs(due) do cb() end
        GetTime = clock
        if invalidate then
            assert(not projected, "old callback won the resize race")
            settle()
        end
        assert(projected and #jobs == 0)
    end
    warmScale(false)
    flush()
    ns.WatchChat(nil)
    projected = ns.WatchChat(holder,true)
    warmScale(true)
    ns.WatchChat(nil)
    projected = ns.WatchChat(holder,true)
    assert(projected and #jobs == 1)
    table.remove(jobs,1)()
    assert(projected, "a missing scale announcement moved chat")
    flush()
    if arg and arg[1] == "--stock-chat" then
        assert(loadfile("scripts/dpp-mainhand-qa/chat-order.lua"))(arg[2],
            function() return projected end, function() watch.script(watch, "UPDATE_CHAT_WINDOWS") end, settle)
    end
    -- A new invalidation inside the synchronous pass must still run
    -- on the queued callback that the settled fit would usually skip.
    local fit = ns.Transfer.RefreshPreset
    function ns.Transfer:RefreshPreset()
        self.RefreshPreset = fit
        events.LAYOUT_ELEMENTS_CHANGED()
        return fit(self)
    end
    beforeFit = refreshed
    bridge:Refresh("layout")
    bridge:DisplaySettled()
    assert(refreshed == beforeFit + 1 and #queue == 1)
    flush()
    assert(refreshed == beforeFit + 2 and projected and #queue == 0)
    local function refit(activate, resize, nested, immediate)
        if activate then watch.script(watch, "EDIT_MODE_LAYOUTS_UPDATED") end
        holder:ClearAllPoints()
        assert(not projected, "DPP's point read must be unclamped")
        apply = function()
            assert(not projected, "DPP's size read must be unclamped")
            if resize then holder:OnSizeChanged() end
            -- The next solve can start before the first Frame.Apply
            -- has finished. Each tick must finish back on Mainhand.
            if nested == "place" then
                holder:ClearAllPoints() -- Frame.Apply -> SetDefault -> place(chat) alone
                assert(not projected)
            elseif nested then refit(false, false) end
        end
        local start = refreshed
        events.LAYOUT_CHANGED()
        apply = nil
        assert(projected, "an unchanged DPP layout flashed chat on the workspace")
        if immediate ~= nil then
            assert(refreshed == start + (immediate and 1 or 0), "wrong timing for settled Centered cooldown fit")
        end
        flush()
        if immediate ~= nil then assert(refreshed == start+1, "duplicate Centered scan during deferred read") end
        local due = jobs
        jobs = {}
        for _, cb in ipairs(due) do cb() end
        if nested == "place" then
            assert(projected, "Frame.Apply's own placement left chat on Offhand")
            table.remove(jobs,1)() -- unused pre-read for an unpaired clear
        end
        assert(#jobs == 0 and projected == not resize)
        if resize then settle() end
    end
    local now = 30
    GetTime = function() return now end
    -- DPP 0.8.7 runs a queued PlaceAll before Boot's refit in the same
    -- scheduler tick. Only the refit announces LAYOUT_CHANGED.
    holder:ClearAllPoints()
    refit(false, false)
    bridge:Refresh("layout")
    flush()
    now = now + .2
    refit(false, false, false, true)
    refit(false, false, false, false)
    GetTime = clock
    refit(false, false)
    refit(false, false, "place")
    refit(true, false)
    refit(false, true)
    local restore = addon.Bridges:GetRoleEntry("hud.chat", "DefaultUIPlusPlus_Chat").beforeLayoutRestore
    local finish = restore()
    watch.script(watch, "EDIT_MODE_LAYOUTS_UPDATED")
    assert(projected and #jobs == 1, "restore flashed chat before the scheduled layout read")
    jobs[#jobs+1] = function() assert(not projected, "restore blocked DPP's native layout read") end
    finish()
    local read = table.remove(jobs, 1)
    read()
    table.remove(jobs, 1)()
    table.remove(jobs, 1)()
    assert(projected, "layout restore left native chat unclamped for one tick")
    refit(false, false, true)
    -- An unrelated refresh while Move Frames is open can run before
    -- Done. Leave an actual drag suspended for the full review.
    local mouse, dragging = IsMouseButtonDown, false
    IsMouseButtonDown = function(button) return button == "LeftButton" and dragging end
    events.MOVER_TOGGLED(true)
    flush()
    refit(false, false)
    dragging = true
    holder:ClearAllPoints()
    events.LAYOUT_CHANGED()
    assert(not projected and #jobs == 0, "do not reapply a clamp during a drag")
    -- Finish the separate .2 s preset debounce and its deferred read.
    local preset = table.remove(scheduled)
    assert(preset.delay == .2)
    preset.run()
    table.remove(scheduled).run()
    dragging = false
    events.MOVER_TOGGLED(false)
    flush()
    settle()
    IsMouseButtonDown = mouse
    restore()
    table.remove(jobs, 1)()
    assert(projected, "a cancelled restore suspended chat")
    watch.script(watch, "EDIT_MODE_LAYOUTS_UPDATED")
    scheduled[#scheduled].run()
    local beforeExit = scheduled[#scheduled]
    close()
    assert(beforeExit.cancelled, "exit must restart the pending read window")
    settle(true)
    -- A concurrent display transition still needs the full guard.
    addon._displayGeometryTransitionActive=true
    watch.script(watch, "EDIT_MODE_LAYOUTS_UPDATED")
    addon._displayGeometryTransitionActive=false
    settle()
    local function cycle(begin)
        local count = refreshed
        events.SCALE_CHANGED() -- another refresh was already queued
        begin()
        assert(not projected, "SetPoint would sample Mainhand chat against the full-span band")
        events.LAYOUT_CHANGED()
        flush()
        assert(refreshed > count, "the other rows should not wait for the chat module")
        assert(not projected, "Edit Mode's next-frame read should still see stock chat")
        local stale = scheduled[#scheduled]
        holder:OnSizeChanged() -- Frame.Apply sets size before its new anchor
        assert(stale.cancelled)
        holder:ClearAllPoints()
        local latest=#scheduled
        stale.run()
        assert(latest==#scheduled and not projected)
        settle()
    end
    cycle(function() holder:OnSizeChanged(); holder:ClearAllPoints() end)
    -- 0.8.5 notifies Layout on its scheduler, then Systems places
    -- the same holder the following tick. Neither tick may paint
    -- unclamped chat or let DPP measure chat over its full-span bar.
    local function exit(changed, refit)
        close()
        assert(projected, "EditMode.Exit sent chat to the workspace")
        jobs[#jobs+1] = function()
            assert(not projected, "DPP measured Mainhand chat on Edit Mode exit")
            jobs[#jobs+1] = function()
                assert(not projected, "DPP measured Mainhand chat on its second read")
                if changed then holder:ClearAllPoints() end
                if refit then
                    apply = function() assert(not projected, "exit refit hid the native size read") end
                    events.LAYOUT_CHANGED()
                    apply = nil
                end
            end
            events.EDIT_MODE_CHANGED(false)
        end
        for pass = 1, 2 do
            local due = jobs
            jobs = {}
            for _, cb in ipairs(due) do cb() end
            assert((projected or false) == (not changed or pass == 1 or refit == true), "wrong chat clamp at render")
        end
        -- A clear alone must retain the slow fallback. A paired refit
        -- must also restore the clamp after the next Frame.Apply.
        local due = jobs
        jobs = {}
        for _,cb in ipairs(due) do cb() end
        if refit then assert(projected, "chat flashed during post-exit Frame.Apply") end
        assert(#jobs == 0)
    end
    exit()
    exit(true, true)
    exit(true)
    settle()
    local soon = options.Soon
    options.Soon = function() error("scheduler unavailable") end
    cycle(close)
    options.Soon = soon
    cycle(events.LAYOUT_CHANGED)
    for _,event in ipairs({"DISPLAY_SIZE_CHANGED","UI_SCALE_CHANGED","EDIT_MODE_LAYOUTS_UPDATED",
        "PLAYER_SPECIALIZATION_CHANGED","UPDATE_CHAT_WINDOWS"}) do
        assert(watch.events[event])
        cycle(function() watch.script(watch,event) end)
    end
    -- A live re-enable can reorder DPP's subscribers. The paired
    -- projection must stop rather than get ahead of its size read.
    events.MODULE_STATE_CHANGED("chat", "disabled")
    events.MODULE_STATE_CHANGED("chat", "enabled")
    cycle(function() holder:ClearAllPoints() end)
    assert(#jobs == 0)
    EventRegistry=previous
    ns.Transfer=nil
    C_AddOns, C_Timer = addons, timer
    UIParent.GetChildren=nil
end

-- ItemRackOptions loads on demand and resets its scale every time it opens.
ItemRackOptFrame = frame(nil, 1, 288, 348, 780, 750)
ItemRackUser = {OptScale = 1}
ItemRackOpt = {ReflectOptScale = function(scale) ItemRackOptFrame:SetScale(scale or ItemRackUser.OptScale) end}
local leftDock = {xoff = 0, yoff = 8, xstart = -44, ystart = -8, xdir = -1, ydir = -1}
local rightDock = {xoff = 0, yoff = 8, xstart = 8, ystart = -8, xdir = 1, ydir = -1}
local slot = frame(ItemRackOptFrame, 1, 36, 36, 920, 500)
slot.name = "ItemRackOptInv4"
ItemRackMenuFrame = frame(slot, 0.85, 92, 52, 710, 602)
ItemRackMenu1 = frame(ItemRackMenuFrame, 1, 36, 36, 710, 602)
ItemRack = {
    DockInfo = {TOPLEFTTOPRIGHT = leftDock, TOPRIGHTTOPLEFT = rightDock},
    currentDock = "TOPLEFTTOPRIGHT", menuDock = "TOPRIGHT", mainDock = "TOPLEFT", Menu = {100},
    MenuOnHide = function() ItemRackMenuFrame.shown = false end,
    ReflectMenuScale = function(scale) ItemRackMenuFrame:SetScale(scale) end,
    BuildMenu = function()
        ItemRackMenu1:SetPoint("TOPLEFT", ItemRackMenuFrame, "TOPRIGHT", -44, -8)
    end,
}
-- Calculate the mirror's geometry for the placement check after anchoring.
function ItemRackMenuFrame:SetPoint(point, relative, relativePoint, x, y)
    self.anchor = {point, relative, relativePoint, x, y}
    self.left = point == "TOPLEFT" and 1100 or 710
end
ItemRackMenuFrame:SetPoint("TOPRIGHT", slot, "TOPLEFT", 0, 8)
observer.onEvent(observer, "ADDON_LOADED", "ItemRackOptions")
ItemRackOpt.ReflectOptScale()
assert(ItemRackOptFrame.scale == 0.5625 and ItemRackUser.OptScale == 1,
    "parentless Options did not preserve its native preset while spanning")
assert(ItemRackOptFrame.anchor[1] == "TOPLEFT", "Options overlapping the seam was not fitted")
ItemRack.BuildMenu()
assert(ItemRackMenuFrame.anchor[1] == "TOPLEFT" and ItemRackMenuFrame.anchor[2] == slot
        and ItemRackMenu1.anchor[3] == "TOPLEFT" and ItemRackMenu1.anchor[4] == 8,
    "seam-facing flyout did not mirror its dock and item together")
ItemRack.BuildMenu()
assert(ItemRackMenuFrame.anchor[1] == "TOPLEFT" and ItemRackMenu1.anchor[4] == 8,
    "rebuilding a mirrored flyout lost its inward layout")

-- A vertical wrap chosen against the whole canvas can be taller than Mainhand.
ItemRackMenuFrame.height = 1300
ItemRackMenuFrame:SetPoint("TOPRIGHT", slot, "TOPLEFT", 0, 8)
ItemRack.BuildMenu()
local fitScale = ItemRackMenuFrame:GetScale()
assert(fitScale < 0.85 and ItemRackMenuFrame.height * ItemRackMenuFrame:GetEffectiveScale()
        / UIParent:GetEffectiveScale() < metrics.gameTop - metrics.gameBottom,
    "an oversized wrapped flyout exceeded the physical display")
ItemRack.BuildMenu()
assert(ItemRackMenuFrame:GetScale() == fitScale, "rebuilding repeatedly shrank the same flyout")
ItemRack.MenuOnHide()
assert(ItemRackMenuFrame:GetScale() == 0.85, "closing a large flyout retained Offhand's scale")
ItemRackMenuFrame.shown = true
ItemRack.BuildMenu()
ItemRack.ReflectMenuScale(0.95)
ItemRack.MenuOnHide()
assert(ItemRackMenuFrame:GetScale() == 0.95, "closing restored a stale vendor scale")

local engine = {}
function engine:ShowFrame()
    QuestieStandaloneSettings = QuestieStandaloneSettings or frame(UIParent, 1, 675, 1365, 720, 1300)
end
QuestieLoader = {_modules = {QuestieOptionsEngine = engine}}
observer.onEvent(observer, "ADDON_LOADED", "Questie")
engine:ShowFrame()
local questie = QuestieStandaloneSettings
assert(questie.height == 700 and questie.anchor[1] == "TOPLEFT",
    "Questie's lazily created Options did not use Mainhand's height")

-- Preserve a dragged anchor and restore both vendor sizes when the span ends.
questie:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 1300, 100)
ItemRackUser.OptScale = 1.6
ItemRackOpt.ReflectOptScale()
assert(math.abs(ItemRackOptFrame.scale - 0.9) < 0.0001 and ItemRackUser.OptScale == 1.6)
combat = true
metrics.isSpanned = false
addon.PopupBounds:ApplyLayout()
assert(questie.height == 700 and math.abs(ItemRackOptFrame.scale - 0.9) < 0.0001,
    "Options layout was changed in combat")
combat = false
UIParent.GetHeight = function() return 1200 end
observer.onEvent(observer, "PLAYER_REGEN_ENABLED")
assert(questie.height == 840 and questie.anchor[1] == "BOTTOMLEFT"
        and ItemRackOptFrame.scale == 1.6 and ItemRackOptFrame.anchor[1] == "CENTER",
    "unspanning failed to release owned sizing and preserve user placement")

print("PASS: ItemRack and Questie Options follow physical display bounds and release their state")
