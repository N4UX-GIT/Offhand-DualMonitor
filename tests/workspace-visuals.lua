local addon={db={enabled=true}}
local reduced,combat=false,false
addon.SetupVisuals={IsMotionReduced=function() return reduced end}
function InCombatLockdown() return combat end
local frames={}
local function Widget(parent)
    local f={parent=parent,shown=true,scripts={}}
    function f:GetParent() return self.parent end
    function f:SetSize(w,h) self.w,self.h=w,h end
    function f:SetWidth(w) self.w=w end
    function f:SetHeight(h) self.h=h end
    function f:GetWidth() return self.w end
    function f:GetHeight() return self.h end
    function f:SetPoint(a,b,c,x,y) self.x,self.y=x,y end
    function f:SetAllPoints() end
    function f:ClearAllPoints() end
    function f:SetTexture() end
    function f:SetAlpha(a) self.alpha=a end
    function f:SetVertexColor(...) self.color={...} end
    function f:EnableMouse(on) self.mouse=on end
    function f:SetFrameStrata(s) self.strata=s end
    function f:GetFrameLevel() return 2 end
    function f:SetFrameLevel(l) self.level=l end
    function f:GetScript(k) return self.scripts[k] end
    function f:SetScript(k,v) self.scripts[k]=v end
    function f:Show() self.shown=true end
    function f:Hide() self.shown=false end
    function f:IsShown() return self.shown end
    function f:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
    function f:CreateTexture()
        self.textures=self.textures or {}
        local item=Widget(self)
        self.textures[#self.textures+1]=item
        return item
    end
    function f:CreateFontString() return Widget(self) end
    function f:SetWordWrap() end
    function f:SetTextColor() end
    function f:SetText(value) self.text=value end
    function f:step(dt) if self.scripts.OnUpdate then self.scripts.OnUpdate(self,dt) end end
    return f
end
function CreateFrame(_,_,parent)
    local f=Widget(parent)
    frames[#frames+1]=f
    return f
end
UIParent=Widget()
UIParent:SetSize(3200,1200)
function UIParent:GetEffectiveScale() return .8 end
assert(loadfile("UI/WorkspaceVisuals.lua"))("Offhand",addon)
local v=addon.WorkspaceVisuals
local plan={x=1410,y=700,bottom=100,right=1600,width=300,height=620}
v:Placement(plan)
local cue=frames[1]
assert(cue.x==1410 and cue.y==100 and cue.w==190 and cue.h==600 and cue.mouse==false)
cue:step(.24); assert(cue.alpha==1)
cue:step(.58); assert(cue.alpha<1)
reduced=true; v:RefreshMotion(); assert(cue.alpha==1)
cue:step(.2); assert(not cue.shown and not cue.scripts.OnUpdate)
plan.fallback=true; v:Placement(plan); assert(not cue.shown)
plan.fallback=nil; v:Placement(plan)
assert(#frames==1 and cue.alpha==1)
combat=true; cue:step(.01); v:Placement(plan)
assert(not cue.shown and not cue.scripts.OnUpdate)
combat=false; reduced=false
addon._displayGeometryTransitionActive=true;v:Placement(plan);assert(not cue.shown)
addon._displayGeometryTransitionActive=nil
print("PASS: placement cues clip, reuse, ignore clicks and stop on combat or timeout")


local window=Widget(UIParent)
function window:GetRect() return 40,60,400,240 end
function window:GetEffectiveScale() return .4 end
local unsafe={IsForbidden=function() return true end}
local fault={IsVisible=function() error("retired") end}
local hidden=Widget(UIParent); hidden:Hide()
local second=Widget(UIParent)
second.GetEffectiveScale=window.GetEffectiveScale
function second:GetRect() return 2000,50,400,200 end
v:Recovery({unsafe,fault,hidden,window,second})
assert(#frames==2 and cue.x==20 and cue.y==30 and cue.w==200 and cue.h==120)
assert(frames[2].x==1000 and frames[2].mouse==false and not window.x)
for _,f in ipairs(frames) do f:step(1); assert(not f.scripts.OnUpdate) end
window.IsProtected=function() return true end
v:Recovery({window}); assert(not cue.shown)
print("PASS: recovered windows use separate scaled outlines and skip protected, hidden and retired roots")


local board=Widget(UIParent)
local a={0,0,100,90,path="AL"}
local b={100,0,190,90,path="AR",panel="CharacterFrame"}
local leaves={a,b}
local x,y=35,15
v:BeginZone(board,"AL",function() return leaves,x,y end)
local zone=frames[#frames]
assert(zone.alpha==0 and not zone.mouse)
x=100; zone:step(.01)
assert(zone.x==100 and zone.w==90 and zone.alpha>0)
x=190;zone:step(.01);assert(zone.alpha==0)
v:EndZone(board,b)
zone:step(.15);assert(zone.alpha>.48 and zone.alpha<.52)
zone:step(.16);assert(not zone.shown and not zone.scripts.OnUpdate)
reduced=true
v:BeginZone(board,"AL",function() return leaves,120,10 end)
v:EndZone(board,b);zone:step(.16)
assert(zone.alpha==1)
zone:step(.16);assert(not zone.shown)
addon.Viewport={GetMetrics=function() return {} end}
addon.WorkspaceZones={Layout=function() return leaves end,Assigned=function(_,_,n) return n==b.panel end,
    RuntimeBounds=function() return leaves end}
function GetCursorPosition() return 96,32 end
function IsMouseButtonDown() return true end
v:PanelDrag("Other"); assert(frames[#frames]==zone)
v:PanelDrag("CharacterFrame")
local target=frames[#frames]
assert(target~=zone and target.x==100 and target.alpha>0)
v:PanelSnap(second)
assert(not target.shown and cue.shown)
cue:step(1)
v:PanelDrag("CharacterFrame")
combat=true;target:step(.01)
assert(not target.shown and not target.scripts.OnUpdate)
combat=false;reduced=false
print("PASS: valid zone targets, canceled drags, snap, combat and static feedback")


local metrics={gameLeft=1600,gameRight=3200,gameTop=1200,gameBottom=0,
    workspaceLeft=0,workspaceRight=1600,workspaceTop=1200,workspaceBottom=0,isSpanned=true}
addon.Viewport.GetMetrics=function() return metrics end
addon.WorkspaceRouting={GetGroups=function() return {{id="map",frames={"WorldMapFrame"}}} end}
addon.WorkspaceZones=nil
local active={name="Current",state={savedWorkspacePositions={WorldMapFrame={x=30,y=600}}}}
local other={name="Next",state={savedMainPositions={WorldMapFrame={x=2430,y=900}}}}
addon.db.savedWorkspacePositions=active.state.savedWorkspacePositions
addon.db.workspaceProfiles={items={a=active,b=other},active="a"}
v:PreviewProfile(board,8,"a","b")
local preview=board.comparison
local marker=preview.right.blocks[3]
local start=marker.x
assert(preview.left.blocks[1].alpha==.24 and preview.left.blocks[2].alpha==.27)
assert(preview.right.blocks[1].alpha==.24 and preview.right.blocks[2].alpha==.27)
assert(marker.alpha==.86,"profile markers must be brighter than the monitor fill")
preview:step(.14); assert(marker.x>start and marker.x<70)
v:PreviewProfile(board,8,"a","b")
assert(marker.x>start,"refresh restarted the profile transition")
preview:step(.2)
assert(not preview.scripts.OnUpdate and marker.x>70 and preview.left.blocks[3].x==start)
assert(addon.db.workspaceProfiles.active=="a" and not addon.db.savedMainPositions)
v:PreviewProfile(board,8,"a","a"); assert(not preview.shown)
local i=#frames+1
v:Switched(active,other)
local popup=frames[i]
assert(popup.mouse==false and popup.diagram.scripts.OnUpdate)
reduced=true; v:RefreshMotion()
assert(not popup.diagram.scripts.OnUpdate and popup.scripts.OnUpdate and popup.diagram.right.blocks[3].x>100)
popup:step(2); assert(not popup.shown)
v:Switched(other,active)
assert(popup.shown and not popup.diagram.scripts.OnUpdate)
combat=true;popup:step(.01);assert(not popup.shown)
combat=false;reduced=false
print("PASS: side-by-side previews, switch timeout, preference changes and no profile mutations")


other.state=nil
v:PreviewProfile(board,8,"a","b")
assert(not preview.shown)
other.state={workspaceZones="zones"}
addon.WorkspaceZones={Valid=function(_,z) return z=="zones" end,Bounds=function() return {b} end}
v:PreviewProfile(board,8,"a","b")
preview:step(1)
assert(preview.shown and preview.right.count==3 and preview.right.blocks[3].x<10)
assert(preview.right.blocks[3].alpha==.78 and preview.right.blocks[2].alpha==.27)
print("PASS: skipped invalid profile and projected a saved zone")

function addon.SetupVisuals:AddReplayButton(f)
    f.replay=Widget(f)
    f.replay:Hide()
    f.replay:SetScript("OnClick",function() f:Replay() end)
end
local card=Widget(UIParent)
card:SetHeight(140)
local top,seam=v:Example(card,"seam")
assert(top==216 and card.h==top and seam.scripts.OnUpdate and seam.replay.shown)
local fixed,moving=seam.textures[5],seam.textures[9]
local initial=moving.x
seam:step(.31)
assert(moving.x==initial+11 and fixed.x==43)
seam:step(.32)
assert(moving.x==initial+22 and not seam.scripts.OnUpdate)
seam.replay.scripts.OnClick()
assert(moving.x==initial)
local _,scale=v:Example(card,"scale",nil,336)
local bar=scale.textures[#scale.textures]
assert(bar.w==6 and scale.x==336)
scale:step(.31)
assert(bar.w==9)
reduced=true; v:RefreshMotion()
assert(not scale.scripts.OnUpdate and bar.w==12 and moving.x==initial+22)
local h=card.h
local nextTop,focus=v:Example(card,"focus",120)
local ring=frames[#frames]
assert(nextTop==196 and card.h==h and ring.x==220 and not ring.mouse)
for _,f in ipairs({seam,scale,focus}) do
    assert(not f.replay.shown and not f.mouse and not f.scripts.OnUpdate)
    f:Replay();assert(not f.scripts.OnUpdate)
end
reduced=false;v:RefreshMotion()
assert(focus.replay.shown and not focus.scripts.OnUpdate)
focus.scripts.OnShow(focus);assert(ring.x==164)
focus.scripts.OnHide(focus);assert(not focus.scripts.OnUpdate)
combat=true;focus:Replay();assert(not focus.scripts.OnUpdate and ring.x==220)
assert(addon.db.workspaceProfiles.active=="a" and not addon.db.savedMainPositions)
print("PASS: seam, UI scale and focus pairs, replay, instant motion toggle, combat and card sizing")
