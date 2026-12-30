-- One-shot feedback. No native panel is parented, moved or faded by this module.
local _, Offhand = ...
local Visuals = {}
Offhand.WorkspaceVisuals = Visuals
local gold, teal = {.92,.77,.45}, {.32,.79,.78}
local function Blocked()
    return (Offhand.db and Offhand.db.enabled==false) or (InCombatLockdown and InCombatLockdown()) or Offhand._displayGeometryTransitionActive
        or (Offhand.IsBlizzardInputReserved and Offhand:IsBlizzardInputReserved())
end
local function Reduced()
    return Offhand.SetupVisuals:IsMotionReduced()
end
local function Finite(x)
    return not (issecretvalue and issecretvalue(x)) and type(x)=="number"
        and x==x and math.abs(x)<1000000
end
local function Tint(region, color, alpha)
    region:SetVertexColor(color[1],color[2],color[3],alpha or 1)
end
local function Ink(parent, color, alpha)
    local t=parent:CreateTexture(nil,"ARTWORK")
    t:SetTexture("Interface\\Buttons\\WHITE8X8")
    Tint(t,color,alpha)
    return t
end
local function Rect(t,x,y,w,h)
    t:ClearAllPoints()
    t:SetPoint("BOTTOMLEFT",t:GetParent(),"BOTTOMLEFT",x,y)
    t:SetSize(w,h)
end
local function Outline(parent)
    local f=CreateFrame("Frame",nil,parent)
    f:EnableMouse(false)
    f:Hide()
    local fill=Ink(f,teal,.12)
    fill:SetAllPoints(f)
    for _,edge in ipairs({"TOP","BOTTOM","LEFT","RIGHT"}) do
        local line=Ink(f,gold)
        local across=edge=="TOP" or edge=="BOTTOM"
        line:SetPoint(across and edge.."LEFT" or "TOP"..edge)
        line:SetPoint(across and edge.."RIGHT" or "BOTTOM"..edge)
        if across then line:SetHeight(2) else line:SetWidth(2) end
    end
    return f
end

local flashes={}
local drawings=setmetatable({}, {__mode="k"})
local function Stop(f)
    f:SetScript("OnUpdate",nil)
    f:Hide()
end
local function Tick(f,dt)
    f.age=f.age+dt
    if f.age>=1 or Blocked() then Stop(f); return end
    f:SetAlpha(Reduced() and 1 or math.min(1,.35+f.age*5,(1-f.age)*4))
end
local function Flash(x,y,w,h)
    if Blocked() or not Finite(x) or not Finite(y) or not Finite(w) or not Finite(h) then return end
    local right,top=math.min(UIParent:GetWidth(),x+w),math.min(UIParent:GetHeight(),y+h)
    x,y=math.max(0,x),math.max(0,y)
    if right-x<6 or top-y<6 then return end
    local index=1
    while flashes[index] and flashes[index]:IsShown() do index=index+1 end
    local f=flashes[index]
    if not f then
        f=Outline(UIParent)
        f:SetFrameStrata("TOOLTIP")
        flashes[index]=f
    end
    Rect(f,x,y,right-x,top-y)
    f.age=0
    f:SetAlpha(Reduced() and 1 or .35)
    f:SetScript("OnUpdate",Tick)
    f:Show()
end

function Visuals:Placement(plan)
    -- The planner works on closed panels. Clip the footprint to its destination.
    if plan and not plan.fallback then
        local bottom=math.max(plan.bottom,plan.y-plan.height)
        Flash(plan.x,bottom,math.min(plan.width,plan.right-plan.x),plan.y-bottom)
    end
end

function Visuals:RefreshMotion()
    for _,f in ipairs(flashes) do if f:IsShown() then f:SetAlpha(1) end end
    local reduced=Reduced()
    for f in pairs(drawings) do
        if f.replay then
            if reduced then f.replay:Hide() else f.replay:Show() end
        end
        if reduced then f:Finish() end
    end
end


-- Snapshot the settled position only. Never anchor to a provider or a protected frame.
local function Recovered(frame)
    if (frame.IsForbidden and frame:IsForbidden()) or (frame.IsProtected and frame:IsProtected())
        or not frame:IsVisible() then return end
    local x,y,w,h=frame:GetRect()
    local scale=frame:GetEffectiveScale()
    if not Finite(x) or not Finite(y) or not Finite(w) or not Finite(h) or not Finite(scale) then return end
    local ratio=scale/UIParent:GetEffectiveScale()
    Flash(x*ratio,y*ratio,w*ratio,h*ratio)
end

function Visuals:Recovery(windows)
    if Blocked() then return end
    for _,frame in ipairs(windows) do pcall(Recovered,frame) end
end


-- Only preview valid destinations. Draft swaps use exactly the hit test used on drop.
local function Contains(r,x,y)
    return x>=r[1] and x<r[3] and y>=r[2] and y<r[4]
end
local function ClearZone(f)
    f.read=nil
    Stop(f)
end
local function DrawZone(f,r)
    if r==f.leaf then return end
    f.leaf=r
    if not r then f:SetAlpha(0); return end
    Rect(f,r[1],r[2],math.max(1,r[3]-r[1]),math.max(1,r[4]-r[2]))
    f:SetAlpha(.85)
end
local function TrackZone(f)
    if Blocked() or (IsMouseButtonDown and not IsMouseButtonDown("LeftButton")) then
        ClearZone(f);return
    end
    local leaves,x,y=f.read()
    if not leaves then ClearZone(f);return end
    for _,r in ipairs(leaves) do
        if r.path~=f.source and Contains(r,x,y) then DrawZone(f,r);return end
    end
    DrawZone(f,nil)
end
local function Settle(f,dt)
    f.age=f.age+dt
    if f.age>=.3 or Blocked() then ClearZone(f);return end
    f:SetAlpha(Reduced() and 1 or 1-f.age/.3)
end
local zones={}
function Visuals:BeginZone(parent,source,read)
    if Blocked() then return end
    local f=zones[parent]
    if not f then
        f=Outline(parent)
        if parent==UIParent then f:SetFrameStrata("TOOLTIP")
        else f:SetFrameLevel(parent:GetFrameLevel()+4) end
        f:SetScript("OnHide",function(self)
            self.read=nil
            self:SetScript("OnUpdate",nil)
            if self:IsShown() then self:Hide() end
        end)
        zones[parent]=f
    end
    f.source,f.read,f.leaf=source,read,nil
    Rect(f,0,0,1,1)
    f:SetAlpha(0)
    f:SetScript("OnUpdate",TrackZone)
    f:Show()
    TrackZone(f)
end
function Visuals:EndZone(parent,leaf)
    local f=zones[parent]
    if not f then return end
    if not leaf or Blocked() then ClearZone(f);return end
    DrawZone(f,leaf)
    f.read=nil
    f.age=0
    f:SetAlpha(1)
    f:SetScript("OnUpdate",Settle)
    f:Show()
end

-- Live drags only indicate the existing assignment. Never create a new route.
function Visuals:PanelDrag(name)
    local z=Offhand.WorkspaceZones
    if not z or Blocked() then return end
    local layout=z:Layout()
    if not z:Assigned(layout,name) then return end
    local leaves=z:RuntimeBounds(layout,Offhand.Viewport:GetMetrics())
    for _,r in ipairs(leaves or {}) do
        if r.panel==name then
            local target={r}
            self:BeginZone(UIParent,nil,function()
                if z:Layout()~=layout then return end
                local x,y=GetCursorPosition()
                local s=UIParent:GetEffectiveScale()
                return target,x/s,y/s
            end)
            return
        end
    end
end
function Visuals:PanelSnap(frame)
    self:EndZone(UIParent)
    if not Blocked() then pcall(Recovered,frame) end
end


-- Small diagrams share one playback policy. Draw only while the picture changes.
local function Step(f,dt)
    f.age=f.age+dt
    if Blocked() or Reduced() or f.age>=f.duration then f:Finish();return end
    local t=f.age/f.duration
    f:Draw(t*t*(3-2*t))
end
local function Drawing(parent,w,h)
    local f=CreateFrame("Frame",nil,parent)
    f:SetSize(w,h)
    f:EnableMouse(false)
    function f:Finish()
        self:SetScript("OnUpdate",nil)
        if self.Draw and self:IsVisible() then self:Draw(1) end
    end
    function f:Play(seconds)
        self.age,self.duration=0,seconds
        if Blocked() or Reduced() or not self:IsVisible() then self:Finish();return end
        self:Draw(0)
        self:SetScript("OnUpdate",Step)
    end
    f:SetScript("OnHide",function(self) self:SetScript("OnUpdate",nil) end)
    drawings[f]=true
    return f
end
local function Text(parent,value)
    local label=parent:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    label:SetWordWrap(false)
    label:SetText(value)
    return label
end

-- Project only saved geometry and routes. Reading a profile must never load it,
-- ask a provider to open, or write through to its saved position tables.
local function Layout(state,m,w,h)
    local cw,ch=UIParent:GetWidth(),UIParent:GetHeight()
    local scale=math.min(w/cw,h/ch)
    local ox,oy=(w-cw*scale)/2,(h-ch*scale)/2
    local rects={}
    local function Add(key,x,y,width,height,color,opacity)
        if not Finite(x) or not Finite(y) or not Finite(width) or not Finite(height) then return end
        local ww,hh=math.min(w,math.max(3,width*scale)),math.min(h,math.max(3,height*scale))
        rects[key]={math.min(w-ww,math.max(0,ox+x*scale)),math.min(h-hh,math.max(0,oy+y*scale)),ww,hh,color,opacity}
    end
    local regions=m.workspaceRegions
    if not regions or #regions==0 then
        regions={{x=m.workspaceLeft,y=m.workspaceBottom,width=m.workspaceRight-m.workspaceLeft,
            height=m.workspaceTop-m.workspaceBottom}}
    end
    local main={x=m.gameLeft,y=m.gameBottom,width=m.gameRight-m.gameLeft,height=m.gameTop-m.gameBottom}
    local function Region(id)
        for _,r in ipairs(regions) do if r.id==(id or m.primaryWorkspaceRegion) then return r end end
        return regions[1]
    end
    Add("0game",main.x,main.y,main.width,main.height,gold,.24)
    for i,r in ipairs(regions) do Add("0work"..i,r.x,r.y,r.width,r.height,teal,.27) end
    local function Mark(name,r,p,slot)
        local x,y=Finite(p.x) and p.x,Finite(p.y) and p.y
        if Finite(p.regionX) and Finite(p.regionY) then
            x,y=r.x+r.width*p.regionX,r.y+r.height*p.regionY
        end
        local rw=Finite(p.width) and p.width or r.width*.26
        local rh=Finite(p.height) and p.height or r.height*.33
        Add("2"..name,x or r.x+r.width*(.08+slot%3*.28),
            (y or r.y+r.height*(slot<3 and .9 or .48))-rh,rw,rh,r==main and gold or teal,.86)
    end
    local routes=state.workspacePanelRoutes or {}
    local work,game=state.savedWorkspacePositions or {},state.savedMainPositions or {}
    for index,g in ipairs(Offhand.WorkspaceRouting:GetGroups()) do
        local target=routes[g.id]
        if target and not work[g.frames[1]] and not game[g.frames[1]] then
            Mark(g.frames[1],target=="MAINHAND" and main or Region(target),{},index-1)
        end
    end
    for name,p in pairs(work) do if type(p)=="table" then Mark(name,Region(p.regionId),p,0) end end
    for name,p in pairs(game) do if type(p)=="table" then Mark(name,main,p,0) end end
    local zones=Offhand.WorkspaceZones
    if zones and zones:Valid(state.workspaceZones) then
        for _,leaf in ipairs(zones:Bounds(state.workspaceZones,m) or {}) do
            if leaf.panel then
                Add("2"..leaf.panel,leaf[1],leaf[2],leaf[3]-leaf[1],leaf[4]-leaf[2],teal,.78)
            end
        end
    end
    return rects
end
local function PaintBoard(board,from,to)
    local order={}
    for key in pairs(to) do order[#order+1]=key end
    table.sort(order)
    board.blocks=board.blocks or {}
    local count=math.min(24,#order)
    for i=1,count do
        local key=order[i]
        local b=to[key]
        local t=board.blocks[i] or Ink(board,b[5])
        t.from,t.to=from[key],b
        Tint(t,b[5])
        t:Show()
        board.blocks[i]=t
    end
    for i=count+1,#board.blocks do board.blocks[i]:Hide() end
    board.count=count
end
local function Progress(board,t)
    for i=1,board.count do
        local block=board.blocks[i]
        local b=block.to
        local a=block.from or b
        local k=1-t
        Rect(block,a[1]*k+b[1]*t,a[2]*k+b[2]*t,
            math.max(2,a[3]*k+b[3]*t-1),math.max(2,a[4]*k+b[4]*t-1))
        -- SetAlpha replaces the texture's vertex alpha on Forever. Keep the
        -- monitor backdrop dim and fade only newly introduced panel markers.
        block:SetAlpha(b[6]*(block.from and 1 or t))
    end
end
local function Comparison(parent,w,h)
    local f=Drawing(parent,2*w+24,h+22)
    local function Board(x)
        local b=CreateFrame("Frame",nil,f)
        b:EnableMouse(false)
        Rect(b,x,0,w,h)
        b.caption=Text(b,"")
        b.caption:SetWidth(w)
        b.caption:SetPoint("BOTTOM",b,"TOP",0,3)
        return b
    end
    f.left,f.right=Board(0),Board(w+24)
    local arrow=Text(f,">")
    arrow:SetPoint("CENTER",f,"CENTER",0,-11)
    arrow:SetTextColor(gold[1],gold[2],gold[3])
    function f:Draw(t) if self.right.count then Progress(self.right,t) end end
    f:SetScript("OnShow",function(self) if self.right.count then self:Finish() end end)
    function f:Compare(first,second,before,after,m,animate)
        -- Invalid or obsolete profile data must never interrupt a settings refresh.
        local ok,a,b=pcall(function() return Layout(before,m,w,h),Layout(after,m,w,h) end)
        if not ok then self:Hide();return false end
        self.left.caption:SetText(first)
        self.right.caption:SetText(second)
        PaintBoard(self.left,a,a)
        PaintBoard(self.right,a,b)
        Progress(self.left,1)
        self:Show()
        if animate then self:Play(.29) else self:Finish() end
        return true
    end
    return f
end
function Visuals:PreviewProfile(parent,top,current,selected)
    local store=Offhand.db and Offhand.db.workspaceProfiles
    local items=type(store)=="table" and type(store.items)=="table" and store.items
    local first,second=items and items[current],items and items[selected]
    local f=parent.comparison
    local m=current~=selected and not Blocked() and Offhand.Viewport and Offhand.Viewport:GetMetrics()
    if type(first)~="table" or type(second)~="table" or not m or not m.isSpanned then
        if f then f:Hide() end
        return
    end
    if not f then
        f=Comparison(parent,103,46)
        f:SetPoint("TOPRIGHT",parent,"TOPRIGHT",-16,-top)
        parent.comparison=f
    end
    local changed=not f:IsShown() or f.before~=current or f.after~=selected
    if not changed and f:GetScript("OnUpdate") then return end
    f.before,f.after=current,selected
    f:Compare(first.name,second.name,Offhand.db,second.state,m,changed)
end
local switched
function Visuals:Switched(first,second)
    if not first or not second or Blocked() then return end
    local m=Offhand.Viewport and Offhand.Viewport:GetMetrics()
    if not m or not m.isSpanned or not Finite(m.gameLeft) or not Finite(m.gameRight) or not Finite(m.gameTop) then return end
    if not switched then
        switched=CreateFrame("Frame",nil,UIParent)
        switched:SetSize(336,86)
        switched:EnableMouse(false)
        switched.diagram=Comparison(switched,156,64)
        switched.diagram:SetPoint("CENTER")
        switched:SetFrameStrata("TOOLTIP")
        local bg=switched:CreateTexture(nil,"BACKGROUND")
        bg:SetTexture("Interface\\Buttons\\WHITE8X8")
        bg:SetVertexColor(.045,.05,.065,.96)
        bg:SetPoint("TOPLEFT",-10,6)
        bg:SetPoint("BOTTOMRIGHT",10,-8)
    end
    switched:ClearAllPoints()
    switched:SetPoint("TOP",UIParent,"BOTTOMLEFT",(m.gameLeft+m.gameRight)*.5,m.gameTop-44)
    switched:Show()
    if not switched.diagram:Compare(first.name,second.name,first.state,second.state,m,true) then
        Stop(switched);return
    end
    switched.age=0
    switched:SetScript("OnUpdate",function(f,dt)
        f.age=f.age+dt
        if f.age>=1.65 or Blocked() then Stop(f);return end
        -- The diagram owns its tween. Timing out the card also works with reduced motion.
    end)
end


-- Paired examples keep both endpoints readable even with motion disabled.
-- No setter or input binding is involved in playing an example.
local function Screen(f,x,kind)
    local function Bar(c,a,dx,y,w,h)
        local bar=Ink(f,c,a)
        Rect(bar,x+dx,y,w,h)
        return bar
    end
    if kind=="scale" then
        Bar(gold,.16,0,0,108,52)
        local bars={}
        for i=1,6 do bars[i]=Ink(f,gold) end
        return function(t)
            local size=6+6*t
            for i,bar in ipairs(bars) do Rect(bar,x+55+(i-4)*(size+2),6,size,size) end
        end
    end
    if kind=="seam" then
        local work,game=Ink(f,teal,.38),Ink(f,gold,.34)
        Bar({.94,.95,.98},1,53,-2,2,56)
        local divider=Ink(f,gold)
        return function(t)
            local edge=32+22*t
            Rect(work,x,0,edge-1,52)
            Rect(game,x+edge+1,0,107-edge,52)
            Rect(divider,x+edge-1,0,2,52)
        end
    end
    Bar(teal,.23,0,0,52,52)
    Bar(gold,.18,56,0,52,52)
    Bar(teal,1,12,34,28,3)
    Bar(teal,.65,12,25,19,3)
    Bar(teal,.65,12,16,24,3)
    Bar(gold,1,74,25,16,2)
    Bar(gold,1,81,18,2,16)
    local focus=Outline(f)
    focus:Show()
    return function(t) Rect(focus,x+4+t*56,4,44,44) end
end

function Visuals:Example(card,kind,top,left)
    local y=top or card:GetHeight()
    local f=Drawing(card,304,64)
    f:SetPoint("TOPLEFT",card,"TOPLEFT",left or 14,-y)
    local bg=f:CreateTexture(nil,"BACKGROUND")
    bg:SetTexture("Interface\\Buttons\\WHITE8X8")
    bg:SetVertexColor(.094,.102,.137,1)
    bg:SetAllPoints(f)
    local origin=Screen(f,12,kind)
    local destination=Screen(f,160,kind)
    local arrow=Text(f,kind=="focus" and "B >" or ">")
    arrow:SetPoint("CENTER",f,"BOTTOMLEFT",140,26)
    arrow:SetTextColor(gold[1],gold[2],gold[3])
    origin(0)
    function f:Draw(t) destination(t) end
    function f:Replay() self:Play(.62) end
    Offhand.SetupVisuals:AddReplayButton(f)
    if not Reduced() then f.replay:Show() end
    f:SetScript("OnShow",f.Replay)
    f:Replay()
    if not top then card:SetHeight(y+76) end
    return y+76,f
end
