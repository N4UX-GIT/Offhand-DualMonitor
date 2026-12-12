-- Exercise the normal settings handlers with closed, read-only native windows.
local addon = {L={}, db={enabled=true, openWorkspacePanels={Other=true}}}
GetLocale = function() return "enUS" end
CLOSE, CANCEL = "Close", "Cancel"
local combat, shown, eligible = false, false, true
InCombatLockdown = function() return combat end
UIParent = {GetEffectiveScale=function() return 1 end}
for _, path in ipairs({"Locales/enUS.lua", "Core/WorkspaceRegions.lua", "Core/WorkspaceProfiles.lua",
    "Core/CanvasPersistence.lua", "Core/WorkspaceRouting.lua","UI/WorkspaceOptions.lua"}) do
    assert(loadfile(path))("Offhand", addon)
end
local function Native(width, height)
    return {IsShown=function() return shown end, GetWidth=function() return width end,
        GetHeight=function() return height end, GetEffectiveScale=function() return 1 end}
end
WorldMapFrame, CharacterFrame = Native(640, 400), Native(300, 400)
addon.Canvas = {CanPreviewPanel=function() return eligible end,
    RestoreWorkspacePosition=function() error("A preview moved a native window") end}
local m={isSpanned=true, gameLeft=0, gameBottom=0, gameRight=1200, gameTop=850,
    workspaceLeft=1200, workspaceBottom=0, workspaceRight=2200, workspaceTop=800,
    workspaceWidth=1000, workspaceHeight=800,primaryWorkspaceRegion="wide",
    workspaceRegions={{id="wide",x=1200,y=0,width=1000,height=800},
        {id="narrow",x=2200,y=0,width=500,height=900}}}
addon.Viewport={GetMetrics=function() return m end}
local widgets={}
local function Widget(_, _, parent)
    local f={shown=true,scripts={},parent=parent}
    function f:SetPoint(point,owner,relative,x,y) self.x,self.y=x,y end
    function f:SetSize(w,h) self.width,self.height=w,h end
    function f:SetWidth(w) self.width=w end
    function f:SetHeight(h) self.height=h end
    function f:GetWidth() return self.width end
    function f:GetHeight() return self.height end
    function f:SetText(t) self.text=t end
    function f:GetText() return self.text end
    function f:GetFontString() return self end
    function f:CreateFontString() return Widget(nil,nil,self) end
    function f:CreateTexture() return Widget(nil,nil,self) end
    function f:SetScript(event,callback) self.scripts[event]=callback end
    function f:Show() self.shown=true end
    function f:Hide() self.shown=false end
    function f:RegisterForDrag() self.dragWidget=true end
    function f:EnableMouse(value) self.mouseEnabled=value end
    function f:GetEffectiveScale() return 0.8 end
    for _,name in ipairs({"SetJustifyH","SetWordWrap","SetEnabled","SetAutoFocus","SetMaxLetters",
        "ClearAllPoints","SetTexture","SetVertexColor","ClearFocus"}) do f[name]=function() end end
    widgets[#widgets+1]=f
    return f
end
addon.UIControls={CreateFrame=Widget, FitCompactParagraph=function() return 14 end,
    MeasureWrappedText=function() return 14 end}
local confirm, confirmation, mapSettingsOpened
addon.WorkspaceOptions.Build({panels=Widget(),profiles=Widget(),appearance=Widget()}, Widget,
    {Confirm=function(_,message,callback) confirmation,confirm=message,callback end,
     ShowMapSettings=function() mapSettingsOpened=true end})
local function Button(text)
    for _, f in ipairs(widgets) do
        if f.scripts.OnClick and f:GetText()==text then return f end
    end
    error("Unknown button "..text)
end
local function Click(label) local f=Button(label); f.scripts.OnClick(f) end
local L,r,db=addon.L,addon.WorkspaceRouting,addon.db
local function ChooseWorkspace(id)
    local items = {}
    local old = MenuUtil
    MenuUtil = {CreateContextMenu = function(owner, populate)
        populate(owner, {CreateRadio = function(_, label, checked, select, value)
            items[value] = {label = label, checked = checked(value), pick = function() select(value) end}
        end})
    end}
    Click(L.WORKSPACE_ROUTE_DESTINATION.."  "..L.WORKSPACE_ROUTE_MAINHAND)
    assert(items.MAINHAND.checked and items.wide and items.narrow, "Show each available screen before selecting a position")
    items[id].pick()
    MenuUtil = old
end
local ghost
for _,f in ipairs(widgets) do if f.dragWidget then ghost=f end end
assert(ghost)
local cursorX,cursorY=0,0
GetCursorPosition=function() return cursorX,cursorY end
local function Drag(x,y)
    ghost.scripts.OnMouseDown(ghost,"LeftButton")
    ghost.scripts.OnDragStart(ghost)
    cursorX,cursorY=cursorX+x,cursorY+y
    ghost.scripts.OnUpdate(ghost)
    ghost.scripts.OnDragStop(ghost)
    ghost.scripts.OnMouseUp(ghost,"LeftButton")
    assert(not ghost.scripts.OnUpdate)
end

-- WoW cursor y increases upward. Reproduce physical screen positions on the
-- 4000 x 2560 span with enough space below the ghost to avoid board clamping.
local originalMap = WorldMapFrame
WorldMapFrame = Native(200,120)
Click(L.WORKSPACE_PLAN_EDIT)
ChooseWorkspace("wide")
local startX,startY = ghost.x,ghost.y
local function CheckGhostDelta(x,y)
    local scale=ghost.parent:GetEffectiveScale()
    assert(math.abs((ghost.x-startX)*scale-x)<0.001 and math.abs((ghost.y-startY)*scale-y)<0.001,
        "The ghost must follow all pointer travel since mouse-down")
end
cursorX,cursorY=1011,2560-911
ghost.scripts.OnMouseDown(ghost,"LeftButton")
cursorX,cursorY=1013,2560-914
ghost.scripts.OnMouseUp(ghost,"LeftButton")
ghost.scripts.OnDragStart(ghost)
assert(not ghost.scripts.OnUpdate)
CheckGhostDelta(0,0)
cursorX,cursorY=1011,2560-911
ghost.scripts.OnMouseDown(ghost,"LeftButton")
cursorX,cursorY=1024,2560-960
CheckGhostDelta(0,0)
ghost.scripts.OnDragStart(ghost)
CheckGhostDelta(13,-49)
cursorX,cursorY=1037,2560-995
ghost.scripts.OnMouseUp(ghost,"LeftButton") -- release can precede native OnDragStop
ghost.scripts.OnDragStop(ghost)
CheckGhostDelta(26,-84)
assert(not ghost.scripts.OnUpdate and not db.savedWorkspacePositions)

startX,startY=ghost.x,ghost.y
ghost.scripts.OnMouseDown(ghost,"RightButton")
ghost.scripts.OnDragStart(ghost)
assert(not ghost.scripts.OnUpdate)
ghost.scripts.OnMouseDown(ghost,"LeftButton")
combat=true
ghost.scripts.OnDragStart(ghost)
combat=false
assert(not ghost.scripts.OnUpdate)
CheckGhostDelta(0,0)
ghost.scripts.OnMouseDown(ghost,"LeftButton")
ghost.scripts.OnDragStart(ghost)
cursorX,cursorY=cursorX+5,cursorY+2
combat=true
ghost.scripts.OnUpdate(ghost)
combat=false
assert(not ghost.scripts.OnUpdate)
CheckGhostDelta(0,0)
ghost.scripts.OnMouseDown(ghost,"LeftButton")
ghost.scripts.OnDragStart(ghost)
addon.db={}
cursorX,cursorY=cursorX+3,cursorY+6
ghost.scripts.OnUpdate(ghost)
addon.db=db
assert(not ghost.scripts.OnUpdate)
CheckGhostDelta(0,0)
ghost.scripts.OnMouseDown(ghost,"LeftButton")
ghost.scripts.OnDragStart(ghost)
ghost.scripts.OnHide(ghost)
assert(not ghost.scripts.OnUpdate)
ghost.scripts.OnMouseDown(ghost,"LeftButton")
Click(CANCEL)
Click(L.WORKSPACE_PLAN_EDIT)
ghost.scripts.OnDragStart(ghost)
assert(not ghost.scripts.OnUpdate, "A pending press must not move a new plan")
Click(CANCEL)
WorldMapFrame = originalMap

Click(L.WORKSPACE_PLAN_EDIT)
ChooseWorkspace("wide")
Drag(10,-10)
Click(CANCEL)
assert(not db.savedWorkspacePositions and not db.savedMainPositions and not db.workspacePanelRoutes)
Click(L.WORKSPACE_PLAN_EDIT)
ChooseWorkspace("wide")
Drag(14.4,-14.4) -- board ratio .18, dialog scale .8 => 100 UIParent units
Click(L.WORKSPACE_PLAN_APPLY)
local saved=db.savedWorkspacePositions.WorldMapFrame
assert(math.abs(saved.x-1312)<0.01 and math.abs(saved.y-688)<0.01 and saved.regionId=="wide")
assert(saved.regionX>0 and saved.regionY<1 and db.openWorkspacePanels.Other and not db.openWorkspacePanels.WorldMapFrame)
assert(r:SetRule("map","narrow") and r:GetPlacement("map",m).source=="WORKSPACE_PLAN_MANUAL")
local narrow=assert(r:BeginPlan("map",m,"narrow"))
assert(narrow.fallback and r:ApplyPlan(narrow,m) and db.savedWorkspacePositions.WorldMapFrame.regionId=="narrow")
local regions=m.workspaceRegions
m.workspaceRegions={regions[1]}
local current=r:GetPlacement("map",m)
assert(current.missing=="narrow" and current.target=="wide" and db.savedWorkspacePositions.WorldMapFrame.regionId=="narrow")
m.workspaceRegions=regions
local draft=assert(r:BeginPlan("map",m,"MAINHAND"))
combat=true; assert(not r:ApplyPlan(draft,m)); combat=false
eligible=false; assert(not r:ApplyPlan(draft,m)); eligible=true
shown=true; assert(not r:ApplyPlan(draft,m)); shown=false
m.gameRight=m.gameRight+1; assert(not r:ApplyPlan(draft,m)); m.gameRight=m.gameRight-1
assert(r:ApplyPlan(draft,m) and not db.savedWorkspacePositions.WorldMapFrame)
assert(db.savedMainPositions.WorldMapFrame and not r:BeginPlan("spells",m))
do
    local owner
    addon.CanvasCompatibility = {GetWorldMapExternalOwner=function() return owner end,
        GetWorldMapOwnerFacts=function(name) return name == "OpenMap" and {placementHelpKey="WORKSPACE_PLAN_OPENMAP"} end,
        ShouldYieldWorldMap=function(name) return owner and name=="WorldMapFrame" end,
        ShouldYieldFrameToExternalOwner=function() return false end}
    local record = db.savedMainPositions.WorldMapFrame
    owner = "OpenMap"
    shown = true
    addon.WorkspaceOptions:Refresh()
    local function HasText(text)
        for _, f in ipairs(widgets) do if f.shown and f:GetText() == text then return true end end
    end
    assert(HasText(L.WORKSPACE_PLAN_OPENMAP) and not Button(L.WORKSPACE_PLAN_EDIT).shown,
        "the card must show the map owner's placement instructions before a player clicks")
    assert(Button(L.MAP_SETTINGS).shown)
    Click(L.MAP_SETTINGS)
    local _, reason, activeOwner = r:BeginPlan("map",m)
    assert(mapSettingsOpened and reason=="WORKSPACE_PLAN_MAP_OWNER" and activeOwner==owner)
    owner = "LeatrixMaps"
    addon.WorkspaceOptions:Refresh()
    assert(HasText(string.format(L.WORKSPACE_PLAN_MAP_OWNER,owner)) and not Button(L.MAP_SETTINGS).shown
        and db.savedMainPositions.WorldMapFrame==record, "a saved Offhand position cannot take ownership from another map addon")
    owner = nil
    eligible = false
    addon.WorkspaceOptions:Refresh()
    Click(L.WORKSPACE_PLAN_EDIT)
    assert(HasText(L.WORKSPACE_PLAN_CLOSE) and not Button(CANCEL).shown and Button(CLOSE).shown,
        "a visible native panel tells the player to close it and offers just one dismissal")
    Click(CLOSE)
    shown, eligible, addon.CanvasCompatibility = false, true, nil
end

db.savedMainPositions.CharacterFrame={x=600,y=820}
db.savedMainPositions.AchievementFrame={x=20,y=400}
db.savedMainPositions.EncounterJournal={x=20,y=400}
AchievementFrame=Native(300,300); AchievementFrame.IsShown=function() return true end
EncounterJournal=Native(1500,1000)
local peers=r:GetPlanPeers(assert(r:BeginPlan("map",m)),m)
assert(#peers==1 and peers[1].current.name=="CharacterFrame" and peers[1].x==600)
Click(L.WORKSPACE_PLAN_EDIT)
local outline
for _,f in ipairs(widgets) do
    if f.label and f.label:GetText()==L.WORKSPACE_ROUTE_CHARACTER then outline=f end
end
assert(outline and outline.shown and outline.mouseEnabled==false and not outline.dragWidget)
local longLabel = "Extremely long translated character panel name"
local oldLabel = L.WORKSPACE_ROUTE_CHARACTER
L.WORKSPACE_ROUTE_CHARACTER = longLabel
addon.WorkspaceOptions:Refresh()
local fullPeerLabel
for _, f in ipairs(widgets) do
    if f:GetText() and f:GetText():find(L.WORKSPACE_PLAN_HELP,1,true)
        and f:GetText():find(longLabel,1,true) then fullPeerLabel = true end
end
assert(fullPeerLabel,"A narrow outline must also display the complete panel name in the wrapped text")
L.WORKSPACE_ROUTE_CHARACTER = oldLabel
local peerPosition=db.savedMainPositions.CharacterFrame
ChooseWorkspace("wide")
assert(not outline.shown and db.savedMainPositions.CharacterFrame==peerPosition)
Click(CANCEL)

-- A starter creates its own preset without touching windows, even when the
-- underlying frame has never loaded. Restore the earlier preset to undo it.
db.savedMainPositions,db.savedWorkspacePositions,db.workspacePanelRoutes={},{},{}
WorldMapFrame=nil
local profiles=addon.WorkspaceProfiles
addon.WorkspaceOptions:Refresh()
local starterButton=Button(L.WORKSPACE_PLAN_STARTER)
assert(starterButton.shown)
Click(L.WORKSPACE_PLAN_STARTER)
assert(confirmation:find(string.format(L.WORKSPACE_PLAN_ASSIGNMENT,L.WORKSPACE_ROUTE_MAP,
    string.format(L.WORKSPACE_PLAN_REGION,1)),1,true))
assert(confirmation:find(string.format(L.WORKSPACE_PLAN_ASSIGNMENT,L.WORKSPACE_ROUTE_CHARACTER,L.WORKSPACE_ROUTE_MAINHAND),1,true))
confirm()
local list,active=profiles:List()
assert(#list==2 and active~="default" and db.workspacePanelRoutes.map=="wide" and db.workspacePanelRoutes.character=="MAINHAND")
assert(db.workspaceProfiles.items[active].name==L.WORKSPACE_PLAN_STARTER and not starterButton.shown)
assert(not r:ApplyStarter(m),"Duplicate starter over existing rules")
assert(profiles:Activate("default",true) and not next(db.workspacePanelRoutes))
local savedCharacter={x=10,y=20}
db.savedMainPositions.CharacterFrame=savedCharacter
m.workspaceRegions,m.primaryWorkspaceRegion=nil,nil
addon.WorkspaceOptions:Refresh()
Click(L.WORKSPACE_PLAN_STARTER_MAP)
assert(confirm and not db.savedWorkspacePositions.WorldMapFrame)
assert(confirmation:find(string.format(L.WORKSPACE_PLAN_ASSIGNMENT,L.WORKSPACE_ROUTE_MAP,L.WORKSPACE_PLAN_OFFHAND),1,true))
assert(not confirmation:find(L.WORKSPACE_ROUTE_CHARACTER,1,true),"A preserved assignment was offered as a change")
db.workspacePanelRoutes.map="MAINHAND"
confirm()
assert(not db.savedWorkspacePositions.WorldMapFrame and select(2,profiles:List())=="default",
    "A changed assignment must require a fresh confirmation")
db.workspacePanelRoutes.map=nil
addon.WorkspaceOptions:Refresh()
Click(L.WORKSPACE_PLAN_STARTER_MAP)
confirm()
local standard=db.savedWorkspacePositions.WorldMapFrame
assert(db.workspaceProfiles.items[db.workspaceProfiles.active].name==L.WORKSPACE_PLAN_STARTER_MAP)
assert(standard.x==1212 and standard.y==788 and standard.canvasWidth==1000 and not standard.regionId)
assert(db.savedMainPositions.CharacterFrame==savedCharacter and not next(db.workspacePanelRoutes))
AchievementFrame=nil
local message
addon.Print=function(_,fmt,...) message=string.format(fmt,...) end
profiles:RunCommand("load Default")
assert(select(2, profiles:List())=="default" and message==string.format(L.WORKSPACE_PROFILE_ACTIVE,"Default"))
assert(not db.savedWorkspacePositions.WorldMapFrame)
assert(db.savedMainPositions.CharacterFrame.x==10 and db.openWorkspacePanels.Other)
-- An externally owned map can leave just Character eligible. A displayed
-- offer cannot silently change scope before the click or its confirmation.
db.savedMainPositions.CharacterFrame=nil
addon.WorkspaceOptions:Refresh()
local mapOwned=false
addon.CanvasCompatibility={ShouldYieldWorldMap=function(name) return mapOwned and name=="WorldMapFrame" end,
    ShouldYieldFrameToExternalOwner=function() return false end}
mapOwned=true
confirmation=nil
Click(L.WORKSPACE_PLAN_STARTER)
assert(not confirmation and message==L.WORKSPACE_PLAN_CHANGED and starterButton:GetText()==L.WORKSPACE_PLAN_STARTER_CHARACTER)
Click(L.WORKSPACE_PLAN_STARTER_CHARACTER)
assert(confirmation:find(string.format(L.WORKSPACE_PLAN_ASSIGNMENT,L.WORKSPACE_ROUTE_CHARACTER,L.WORKSPACE_ROUTE_MAINHAND),1,true))
assert(not confirmation:find(L.WORKSPACE_ROUTE_MAP,1,true))
mapOwned=false
confirm()
assert(message==L.WORKSPACE_PLAN_CHANGED and db.workspaceProfiles.active=="default" and not db.savedMainPositions.CharacterFrame)
mapOwned=true
addon.WorkspaceOptions:Refresh()
Click(L.WORKSPACE_PLAN_STARTER_CHARACTER)
confirm()
assert(message==string.format(L.WORKSPACE_PROFILE_ACTIVE,L.WORKSPACE_PLAN_STARTER_CHARACTER))
assert(db.workspaceProfiles.items[db.workspaceProfiles.active].name==L.WORKSPACE_PLAN_STARTER_CHARACTER)
assert(db.savedMainPositions.CharacterFrame and not db.savedWorkspacePositions.WorldMapFrame and not starterButton.shown)
assert(profiles:Activate("default",true))
addon.CanvasCompatibility=nil
-- A shallow, horizontally spanned workspace must allow a panel to reduce its
-- size on open and keep its title reachable if it remains too tall.
AchievementFrame=Native(640,400)
m.workspaceHeight,m.workspaceTop=300,300
local oversized=assert(r:BeginPlan("achievements",m,"WORKSPACE"))
assert(oversized.overflow and not oversized.fallback and r:ApplyPlan(oversized,m))
local _,restoredY=addon.CanvasPersistence.ResolveWorkspacePosition(m,db.savedWorkspacePositions.AchievementFrame,640,400)
assert(restoredY==oversized.y and restoredY==288,"The normal restore must match the flat-span preview")
local _,fittedY=addon.CanvasPersistence.ResolveWorkspacePosition(m,db.savedWorkspacePositions.AchievementFrame,400,260)
assert(fittedY==288,"A panel which fits on open should reuse the intended anchor")
db.savedWorkspacePositions="corrupt"
assert(not r:ApplyStarter(m) and not r:BeginPlan("map",m))
StaticPopupDialogs={}
OffhandCharDB={wizardWorkspaceReadyPending=true}
local opened
addon.Options={ShowPanelLayout=function() opened="panels" end, ShowMapSettings=function() opened="map" end}
addon.ShowPopup=function() return true end
assert(loadfile("UI/Wizard.lua"))("Offhand",addon)
assert(addon.Wizard:ShowPendingWorkspaceReady())
local dialog=StaticPopupDialogs.OFFHAND_WORKSPACE_READY
assert(dialog.button2==L.TAB_PANEL_LAYOUT and dialog.button3==L.MAP_SETTINGS)
dialog.OnCancel(nil,nil,"timeout"); assert(not opened)
dialog.OnCancel(nil,nil,"clicked"); assert(opened=="panels")
dialog.OnAlt(); assert(opened=="map")
do
    addon.AddonScanner = {inventoryOnly=true}
    addon.Options.ShowAddonBrowser = function() opened = "inventory" end
    OffhandCharDB.wizardWorkspaceReadyPending = "firstCalibration"
    assert(addon.Wizard:ShowPendingWorkspaceReady())
    local offer = StaticPopupDialogs.OFFHAND_WORKSPACE_READY
    assert(offer.button1 == L.SCAN_BROWSE and offer.button2 == L.WHATS_NEW_DONE and not offer.button3)
    offer.OnAccept()
    assert(opened == "inventory" and not addon.Wizard:ShowPendingWorkspaceReady())
    OffhandCharDB.wizardWorkspaceReadyPending = true
    assert(addon.Wizard:ShowPendingWorkspaceReady())
    assert(StaticPopupDialogs.OFFHAND_WORKSPACE_READY.button1 == L.POPUP_BTN_GOT_IT,
        "repeat calibration and legacy pending completions must skip addon discovery")
    addon.AddonScanner = nil
end
-- Existing display names belong to the player, including names generated by
-- an older locale and a custom preset named exactly like the current suggestion.
addon.db={enabled=true}
WorldMapFrame,CharacterFrame=nil,nil
local existing={}
for i,name in ipairs({"Map and character starter","Disposition carte et personnage","Friday raid",L.WORKSPACE_PLAN_STARTER}) do
    assert(profiles:Create(name,true))
    addon.db.savedMainPositions={EncounterJournal={x=i*100,y=700}}
    assert(profiles:Save())
    existing[name]=select(2,profiles:List())
end
assert(profiles:Activate("default",true))
local ok,createdName=r:ApplyStarter(m)
assert(ok and createdName==L.WORKSPACE_PLAN_STARTER.." (2)")
for name,id in pairs(existing) do
    assert(addon.db.workspaceProfiles.items[id].name==name)
    profiles:RunCommand("load "..name)
    assert(select(2,profiles:List())==id and addon.db.savedMainPositions.EncounterJournal)
end
print("PASS: closed-panel settings drag, discard, fit fallback, guarded apply, starter presets on standard and custom spans, and calibration entry")
