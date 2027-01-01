-- Read-only support checks. No per-frame hooks, saved history or free-form
-- text from addons. Positions are converted to physical client pixels.
local _, Offhand = ...
local Checks = {}
Offhand.SupportChecks = Checks
local api = Offhand.API
local function secret(v) return issecretvalue and issecretvalue(v) end
local function number(v)
    return not secret(v) and type(v)=="number" and math.abs(v)<1e7
end
local function round(v) return math.floor(v+.5) end
local function rect(x,y,w,h)
    return {left=x,bottom=y,right=x+w,top=y+h}
end
local function bounds(r)
    return string.format("%d,%d %dx%d",round(r.left),round(r.bottom),round(r.right-r.left),round(r.top-r.bottom))
end
local function overlap(a,b)
    return math.max(0,math.min(a.right,b.right)-math.max(a.left,b.left))
        *math.max(0,math.min(a.top,b.top)-math.max(a.bottom,b.bottom))
end
local function inside(a,b)
    return a.left>=b.left-2 and a.bottom>=b.bottom-2 and a.right<=b.right+2 and a.top<=b.top+2
end
local function area(r) return (r.right-r.left)*(r.top-r.bottom) end
local function display()
    local r,m=Offhand.MainhandGeometry.GetCurrentRect()
    m=m or {}
    local w,h=m.physicalWidth,m.physicalHeight
    if not (number(w) and number(h) and w>0 and h>0 and r.screenWidth>0 and r.screenHeight>0) then return end
    local sx,sy=w/r.screenWidth,h/r.screenHeight
    local function scaled(b)
        return rect(b.left*sx,b.bottom*sy,(b.right-b.left)*sx,(b.top-b.bottom)*sy)
    end
    local game=scaled(r)
    local screens={game}
    local used=area(game)
    for _,b in ipairs(api.GetWorkspaceRects()) do
        local slot=scaled(b)
        for _,other in ipairs(screens) do
            if math.min(other.right,slot.right)-math.max(other.left,slot.left)>2
                and math.min(other.top,slot.top)-math.max(other.bottom,slot.bottom)>2 then return end
        end
        screens[#screens+1]=slot
        used=used+area(slot)
    end
    local scale=UIParent:GetEffectiveScale()
    if not number(scale) or scale<=0 then return end
    local transition=api.IsGeometryTransitionActive and api.IsGeometryTransitionActive()
    return {screens=screens,sx=sx/scale,sy=sy/scale,scale=scale,span=r.isSpanned,
        unused=math.max(0,round((1-used/(w*h))*100)),aim=m.controllerAimActive==true,
        transition=transition,active=Offhand.db and Offhand.db.enabled and not transition}
end

local function measure(frame,d)
    if secret(frame) or not frame then return nil,"absent" end
    if frame.IsForbidden and frame:IsForbidden() then return nil,"restricted" end
    local visible=frame:IsVisible()
    if secret(visible) then return nil,"restricted" end
    if not visible then return nil,"hidden" end
    if frame.GetEffectiveAlpha then
        local a=frame:GetEffectiveAlpha()
        if secret(a) then return nil,"restricted" end
        if a==0 then return nil,"transparent" end
    end
    local x,y,w,h=frame:GetRect()
    local s=frame:GetEffectiveScale()
    if not (number(x) and number(y) and number(w) and number(h) and number(s)) then return nil,"unmeasured" end
    if w<=0 or h<=0 or s<=0 then return nil,"empty" end
    local kx,ky=d.sx*s,d.sy*s
    return rect(x*kx,y*ky,w*kx,h*ky)
end

local function location(r,d)
    local hit,covered=0,0
    for i,screen in ipairs(d.screens) do
        if inside(r,screen) then return i==1 and "Mainhand" or "workspace"..(i-1) end
        local n=overlap(r,screen)
        if n>0 then hit=hit+1; covered=covered+n end
    end
    if hit==0 then return "outside displays" end
    if hit>1 then return "crosses seam" end
    if covered<area(r) then return "clipped" end
end

-- A short session trace of observations, never a copy of an addon table,
-- a frame name, a Lua error or a chat message.
local history, previous, centers = {}, {}, {}
local function record(value)
    if history[#history]==value then return end
    if #history>=12 then table.remove(history,1) end
    history[#history+1]=value
end
local function change(key,value)
    local old=previous[key]
    if old and old~=value then record(key.." "..old.." -> "..value) end
    previous[key]=value
end
local events={failed="operation failed",recovered="operation recovered",rejected="anchor rejected",restored="anchor restored"}
function Checks.Observe(id,event)
    if events[event] and type(id)=="string" and id:match("^[%w_!%-%.]+$") and #id<=48
        and Offhand.AddonResilience:Registration(id) then record(id.." "..events[event]) end
end

local roles={player=true,target=true,chat=true,tracker=true,minimap=true,bar=true,buffs=true,
    bags=true,map=true,controller=true,short=true,standard=true,arrow=true,window=true}
local facts={scale=true,restores=true,held=true,zoom=true,default=true,custom=true,keepOpen=true,assigned=true}
local Probe={}
Probe.__index=Probe
local function label(self,role,index)
    local name=self.owner.." "..role
    if number(index) and index>=1 and index<=99 then name=name..round(index) end
    return name
end
function Probe:Value(key,value)
    if not facts[key] or secret(value) or self.sample then return end
    if type(value)=="boolean" then value=value and "yes" or "no"
    elseif number(value) then value=string.format("%.3g",value)
    else return end
    self.values[#self.values+1]=key.."="..value
end
function Probe:Frame(role,frame,index,policy)
    if not roles[role] or self.count>=48 then return end
    local key=label(self,role,index)
    self.count=self.count+1
    local ok,r,reason=pcall(measure,frame,self.d)
    if not ok or not r then
        if not self.sample and reason~="absent" and reason~="hidden" and reason~="transparent" then
            self.detail[#self.detail+1]=key.." "..(ok and reason or "unavailable")
        end
        return
    end
    local loc=location(r,self.d)
    local issue=loc=="outside displays" or loc=="crosses seam" or loc=="clipped"
        or (policy=="main" and loc~="Mainhand")
    local info=key.." "..loc.." "..bounds(r)
    if policy~="observe" and issue then
        self.warn[#self.warn+1]=info
    else
        self.detail[#self.detail+1]=info
    end
    if role~="window" then
        local x,y=round((r.left+r.right)/2),round((r.bottom+r.top)/2)
        local old=centers[key]
        if previous[key]==loc and old and (math.abs(x-old.x)>64 or math.abs(y-old.y)>64) then
            record(("%s moved %d,%d -> %d,%d"):format(key,old.x,old.y,x,y))
        end
        centers[key]={x=x,y=y}
        if not previous[key] and issue and policy~="observe" then record(key.." "..loc) end
        change(key,loc)
    end
    self.frames[role]=r
    self.measured=self.measured+1
    return r
end

-- Only finite measurements and known labels cross this boundary. The
-- callback never gets the report buffers or persistent state.
local function collect(p,owner,fn)
    p.owner,p.values=owner,{}
    local before,attempts=p.measured,p.count
    local sink={
        Frame=function(_,...) Probe.Frame(p,...) end,
        Value=function(_,...) Probe.Value(p,...) end,
    }
    if not pcall(fn,sink) then
        p.warn[#p.warn+1]=owner.." check unavailable"
        return
    end
    if not p.sample and (#p.values>0 or p.measured>before) then
        local suffix=#p.values>0 and " "..table.concat(p.values," ") or ""
        -- A state-only provider may control a shared frame measured separately.
        local visible=p.count>attempts and (" visible="..(p.measured-before)) or ""
        p.notes[#p.notes+1]=owner..visible..suffix
    end
end
local function scan(sample,advanced)
    local p=setmetatable({frames={},measured=0,count=0,notes={},detail={},warn={},sample=sample},Probe)
    local ok,d=pcall(display)
    if not ok or not d then return p end -- the main report checks invalid geometry
    p.d=d
    local function note(line) p.notes[#p.notes+1]=line end
    if not sample then
        local parts={}
        for i,slot in ipairs(d.screens) do
            parts[i]=(i==1 and "Main " or "W"..(i-1).." ")..bounds(slot)
        end
        note("px from bottom left | "..table.concat(parts," | "))
        if d.unused>0 then note(("Outside selected regions %d%%"):format(d.unused)) end
        if d.aim or api.IsGamepadUIEnabled() then note("Align aim "..(d.aim and "on" or "off")) end
        local viewport=Offhand.Viewport
        if viewport and viewport.GetSetupDisplaySizes then
            local valid,_,_,sizes,count=pcall(viewport.GetSetupDisplaySizes,viewport)
            if valid and number(count) and (count>2 or advanced) then
                local list={}
                for i=1,math.min(#sizes,6) do
                    local item=sizes[i]
                    if number(item.width) and number(item.height) then
                        list[#list+1]=("%dx%d"):format(item.width,item.height)
                    end
                end
                note(("Client displays %d "):format(count)..table.concat(list,", "))
            end
        end
    end
    if not d.active then
        if d.transition then note("Display change pending. Reload before comparing positions.") end
        return p
    end
    change("UI scale",string.format("%.3f",d.scale))
    change("Mainhand",bounds(d.screens[1]))
    if InCombatLockdown and InCombatLockdown() then
        note("Frame checks deferred in combat")
        return p
    end
    if EditModeManagerFrame and EditModeManagerFrame:IsShown() then
        note("Exit Edit Mode to check normal positions")
        return p
    end
    if not sample and d.span and Offhand.Viewport and Offhand.Viewport.CaptureDiagnostics then
        local success,snap=pcall(Offhand.Viewport.CaptureDiagnostics,Offhand.Viewport,false,false)
        if success and snap and snap.frames and snap.frames.WorldFrame then
            if not snap.viewportMatches then p.warn[#p.warn+1]="World viewport differs from Mainhand"
            elseif advanced then note("World viewport matches Mainhand") end
        end
    end
    local bridges=Offhand.Bridges
    if bridges and bridges.VisitSupport then
        bridges:VisitSupport(function(id,fn) collect(p,id,fn) end)
    end
    local seen=p.frames
    collect(p,"HUD",function(probe)
        if not seen.player then probe:Frame("player",PlayerFrame) end
        if not seen.target then probe:Frame("target",TargetFrame) end
        if not seen.tracker then probe:Frame("tracker",ObjectiveTrackerFrame) end
        if not seen.chat then probe:Frame("chat",ChatFrame1) end
        if not seen.bags then probe:Frame("bags",ContainerFrameCombinedBags) end
        -- Track the rendered map rather than an empty Blizzard container.
        probe:Frame("minimap",Minimap)
        probe:Frame("buffs",BuffFrame)
        if api.IsGamepadUIEnabled() then probe:Frame("controller",GamepadActionBar,nil,"main") end
        if not seen.bar then
            probe:Frame("bar",MainActionBar or MainMenuBar,1)
            probe:Frame("bar",MultiBarRight,4)
            probe:Frame("bar",MultiBarLeft,5)
        end
    end)
    if seen.player and seen.chat and overlap(seen.player,seen.chat)>16 then
        p.warn[#p.warn+1]="Chat and player rectangles overlap. Check custom positions."
    end
    local map=WorldMapFrame
    p.owner="World"
    if p:Frame("map",map) and not sample then
        local state=Offhand.MapScale and Offhand.MapScale:GetState()
        if state then
            local owner=state.scaleOwner or state.owner
            local known=not secret(owner) and type(owner)=="string" and #owner<=40
                and owner:match("^[%w_.%-]+$") and Offhand.AddonResilience:Registration(owner)
            local mode=state.available and (state.autoFit and "Auto-Fit" or "fixed") or "external/locked"
            local scale=state.available and number(state.value) and (" %d%%"):format(round(state.value*100)) or ""
            note("Map "..(known and owner or (owner and "external" or "Blizzard")).." "..mode..scale
                ..(state.zone and " zone" or ""))
        end
        if map.GetCanvasScale then
            local valid,z=pcall(map.GetCanvasScale,map)
            if valid and number(z) then note(("Map canvas zoom %.2f"):format(z)) end
        end
    end
    if not sample then
        local db=Offhand.db
        local panels=db.openWorkspacePanels or {}
        if seen.map or seen.bags or next(panels) then
            note("Workspace restore "..(db.persistentWorkspacePanels and "on" or "off")
                .." | saved map "..(panels.WorldMapFrame and "open" or "closed")
                .." | bags "..(db.keepBagToggleOpen and "keep open" or "toggle"))
        end
        if C_EditMode and C_EditMode.GetLayouts then
            local valid,layouts=pcall(C_EditMode.GetLayouts)
            if valid and type(layouts)=="table" and number(layouts.activeLayout) then
                note("Edit Mode layout #"..round(layouts.activeLayout))
            end
        end
        -- Registered window rules only. Never emit custom global or profile names.
        local rules=db.addonScanner or {}
        local roots={}
        p.owner="Saved"
        local function inspect(records)
            if type(records)~="table" then return end
            for name,rule in pairs(records) do
                if p.count>=48 then return end
                if type(name)=="string" and type(rule)=="table" and not roots[name] then
                    local frame=rawget(_G,name)
                    if frame then
                        roots[name]=true
                        p:Frame("window",frame,p.count+1)
                    end
                end
            end
        end
        inspect(db.learnedAddonWindows)
        inspect(rules.placements)
        inspect(rules.rules)
    end
    return p
end

local capture
function Checks.Run(advanced)
    local p=scan(false,advanced)
    local rows={}
    local function add(line) rows[#rows+1]=line end
    for _,line in ipairs(p.warn) do add("Check "..line) end
    if capture then add("Capturing changes for 10s") end
    for i=#history,math.max(1,#history-(advanced and 11 or 2)),-1 do
        add("Earlier "..history[i])
    end
    for _,line in ipairs(p.notes) do add(line) end
    for _,line in ipairs(p.detail) do
        if advanced or line:find(" short%d") or line:find(" arrow ") or line:find(" standard%d") then add(line) end
    end
    return rows,#p.warn,p.measured
end

-- No continuous polling. Automatic checks are short, coalesced bursts around
-- loading and geometry changes. Manual capture always ends after 40 intervals.
local function sample()
    if not Offhand.db or not Offhand.db.enabled or (InCombatLockdown and InCombatLockdown()) then return end
    pcall(scan,true)
end
function Checks.Start(done)
    if capture or not C_Timer or not C_Timer.After then return false end
    local step=0
    local token={}
    capture=token
    local function tick()
        if token~=capture then return end
        sample()
        step=step+1
        if step<=40 and pcall(C_Timer.After,.25,tick) then return end
        capture=nil
        if done then pcall(done) end
    end
    tick()
    return true
end
function Checks.Running() return capture~=nil end
if CreateFrame and C_Timer and C_Timer.After then
    local listener=CreateFrame("Frame")
    local pending=false
    listener:RegisterEvent("PLAYER_ENTERING_WORLD")
    listener:RegisterEvent("UI_SCALE_CHANGED")
    listener:RegisterEvent("DISPLAY_SIZE_CHANGED")
    listener:SetScript("OnEvent",function()
        if pending then return end
        pending=true
        C_Timer.After(0,sample)
        C_Timer.After(1,sample)
        C_Timer.After(5,function() pending=false; sample() end)
    end)
end
