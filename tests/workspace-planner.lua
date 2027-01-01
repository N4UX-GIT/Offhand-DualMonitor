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
local function Widget(_, name, parent)
    local f={shown=true,scripts={},name=name,parent=parent}
    function f:SetPoint(point,owner,relative,x,y) self.x,self.y=x,y end
    function f:SetSize(w,h) self.width,self.height=w,h end
    function f:SetWidth(w) self.width=w end
    function f:SetHeight(h) self.height=h end
    function f:GetWidth() return self.width end
    function f:GetHeight() return self.height end
    function f:GetFrameLevel() return 1 end
    function f:RegisterEvent() end
    function f:SetText(t) self.text=t end
    function f:GetText() return self.text end
    function f:GetFontString() return self end
    function f:CreateFontString() return Widget(nil,nil,self) end
    function f:CreateTexture() return Widget(nil,nil,self) end
    function f:SetScript(event,callback) self.scripts[event]=callback end
    function f:Show() self.shown=true end
    function f:Hide()
        if not self.shown then return end
        self.shown=false
        if self.scripts.OnHide then self.scripts.OnHide(self) end
    end
    function f:RegisterForDrag() self.dragWidget=true end
    function f:EnableMouse(value) self.mouseEnabled=value end
    function f:GetEffectiveScale() return 0.8 end
    for _,name in ipairs({"SetJustifyH","SetWordWrap","SetEnabled","SetAutoFocus","SetMaxLetters",
        "ClearAllPoints","SetAllPoints","SetFrameLevel","SetFrameStrata","SetTexture","SetColorTexture",
        "SetVertexColor","ClearFocus"}) do f[name]=function() end end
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
    addon.WorkspaceZones = {HasPanel = function(_, name) return name == "WorldMapFrame" end}
    addon.WorkspaceOptions:Refresh()
    assert(HasText(L.WORKSPACE_ZONES_MAP_PLACEMENT) and not HasText(L.WORKSPACE_PLAN_OPENMAP)
        and not Button(L.WORKSPACE_PLAN_EDIT).shown and Button(L.MAP_SETTINGS).shown,
        "an assigned map must show zone instructions in place of the provider's free placement help")
    addon.WorkspaceZones = nil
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

-- The zone editor participates in the settings card stack and edits a draft.
do
    addon.isForever = true
    assert(loadfile("Core/WorkspaceZones.lua"))("Offhand",addon)
    assert(loadfile("UI/WorkspaceZoneEditor.lua"))("Offhand",addon)
    local zones = addon.WorkspaceZones
    addon.db = {enabled = true}
    addon.Canvas.CanManagePanelsFromAddon=function() return false end
    local sliders, zoneCard = {}, nil
    addon.UIControls.CreateFrame = function(...)
        local frame=Widget(...)
        function frame:LockHighlight() self.highlighted=true end
        function frame:UnlockHighlight() self.highlighted=false end
        function frame:SetEnabled(value) self.enabled=value end
        function frame:SetNumeric(value) self.numeric=value end
        function frame:EnableKeyboard(value) self.keyboard=value end
        function frame:SetPropagateKeyboardInput(value) self.propagate=value end
        function frame:SetScale(value) self.scale=value end
        function frame:GetScale() return self.scale or 1 end
        return frame
    end
    addon.UIControls.CreateNativeSlider = function(_,label,_,_,_,get,set)
        local slider=Widget()
        function slider:UpdateText() self.value=get() end
        sliders[label]=set
        return slider
    end
    addon.UIControls.SetSliderEnabled=function() end
    function zones:Apply(layout) addon.db.workspaceZones=self:Copy(layout); return true end
    local controls=addon.WorkspaceOptions.Build({panels=Widget(),profiles=Widget(),appearance=Widget()}, function(_,title)
        local card=Widget()
        function card:RegisterEvent() end
        function card:IsVisible() return true end
        function card:HookScript() end
        if title==L.WORKSPACE_ZONES_TITLE then zoneCard=card end
        return card
    end,{})
    assert(controls.zones==zoneCard)
    sliders[L.WORKSPACE_ZONES_DIVIDER](60)
    sliders[L.WORKSPACE_ZONES_SPACING](4)
    Click(L.WORKSPACE_ZONES_SPLIT_ACROSS)
    assert(not addon.db.workspaceZones)
    Click(L.WORKSPACE_ZONES_APPLY)
    assert(addon.db.workspaceZones.nodes.A.percent==60 and #zones:Leaves(addon.db.workspaceZones)==4)
    assert(addon.db.workspaceZones.inset==4)

    local overlay, handle
    local outlines = {}
    for _, f in ipairs(widgets) do if f.name=="OffhandZoneEditor" then overlay=f end end
    for _, f in ipairs(widgets) do
        if f.parent==overlay then
            if f.mouseEnabled==false then outlines[#outlines+1]=f end
            if not handle and f.dragWidget then handle=f end
        end
    end
    local function ClickOverlay(text)
        for _, f in ipairs(widgets) do
            if type(f.parent)=="table" and f.parent.parent==overlay and f.scripts.OnClick and f:GetText()==text then
                f.scripts.OnClick(f)
                return
            end
        end
        error("Missing overlay button: "..text)
    end
    local function DragDivider(delta)
        cursorY = m.workspaceTop*(1-.6)+2 -- Grab off center to verify no initial jump.
        handle.scripts.OnMouseDown(handle,"LeftButton")
        handle.scripts.OnDragStart(handle)
        local upper,lower=outlines[1].height,outlines[3].height
        cursorY=cursorY+delta
        handle.scripts.OnUpdate(handle)
        handle.scripts.OnDragStop(handle)
        assert(not handle.scripts.OnUpdate and outlines[1].height==upper-delta and outlines[3].height==lower+delta,
            "The divider gives space from one neighboring zone to the other")
        assert(addon.db.workspaceZones.nodes.A.percent==60, "Feedback changes only the draft")
    end
    Click(L.WORKSPACE_ZONES_EDIT_ON_SCREEN)
    assert(overlay.shown)
    DragDivider(-30)
    ClickOverlay(CANCEL)
    assert(not overlay.shown and addon.db.workspaceZones.nodes.A.percent==60)
    Click(L.WORKSPACE_ZONES_EDIT_ON_SCREEN)
    DragDivider(-30)
    ClickOverlay(L.WORKSPACE_ZONES_APPLY)
    assert(not overlay.shown and addon.db.workspaceZones.nodes.A.percent==70)
    Click(L.WORKSPACE_ZONES_EDIT_ON_SCREEN)
    local mapLabel
    for _, f in ipairs(widgets) do
        if type(f.parent)=="table" and f.parent.parent==overlay
            and f:GetText()==L.WORKSPACE_ROUTE_MAP and f.scripts.OnDragStart then mapLabel=f; break end
    end
    assert(mapLabel, "The overlay must offer a drag handle for a docked map")
    local leaves=zones:Bounds(addon.db.workspaceZones,m)
    local destination=leaves[2]
    mapLabel.scripts.OnDragStart(mapLabel)
    cursorX,cursorY=(destination[1]+destination[3])/2,(destination[2]+destination[4])/2
    mapLabel.scripts.OnDragStop(mapLabel)
    assert(mapLabel:GetText()~=L.WORKSPACE_ROUTE_MAP, "The map label changes zones in the draft")
    assert(zones:Assigned(addon.db.workspaceZones,"WorldMapFrame")==leaves[1].path)
    ClickOverlay(L.WORKSPACE_ZONES_APPLY)
    assert(zones:Assigned(addon.db.workspaceZones,"WorldMapFrame")==destination.path)
    Click(L.WORKSPACE_ZONES_EDIT_ON_SCREEN)
    overlay.scripts.OnEvent(overlay,"PLAYER_REGEN_DISABLED")
    assert(not overlay.shown and addon.db.workspaceZones.nodes.A.percent==70)
    -- Two physical pixels per UI unit, a nested split, and a fixed window.
    -- The editor can sample provider state before / after a drag, never during one.
    local moving, shift, focus
    local mock = {IsShown=function() return true end}
    function zones:MeasurePanel(name)
        assert(not moving)
        return {frame=mock,name=name,width=80,height=45,current=1,ratio=1}
    end
    m.physicalWidth,m.physicalHeight,m.screenWidth,m.screenHeight=4400,600,2200,300
    IsShiftKeyDown=function() return shift end
    GetCurrentKeyBoardFocus=function() return focus end
    local function Tool(text)
        for _,f in ipairs(widgets) do
            if f.scripts.OnClick and f:GetText()==text and f.parent and f.parent.parent
                and f.parent.parent.parent==overlay then return f end
        end
        error("Missing tool "..text)
    end
    local function ToolClick(text)
        local f=Tool(text)
        f.scripts.OnClick(f)
    end
    local function DragPreview(ghost,dx,dy,during)
        ghost.scripts.OnMouseDown(ghost,"LeftButton")
        moving=true
        ghost.scripts.OnDragStart(ghost)
        cursorX,cursorY=cursorX+dx,cursorY-dy
        ghost.scripts.OnUpdate(ghost)
        if during then during() end
        moving=false
        ghost.scripts.OnDragStop()
    end
    Click(L.WORKSPACE_ZONES_EDIT_ON_SCREEN)
    local mini, miniGrip = {},nil
    for _,f in ipairs(widgets) do
        if f.mark and f.mark.caption then mini[#mini+1]=f end
        if f.knob and f.line and f.dragWidget and not miniGrip then miniGrip=f end
    end
    assert(#mini==zones.maxZones and miniGrip)
    local board=mini[1].parent
    local function GridLines(parent)
        local x,y={},{}
        for _,f in ipairs(widgets) do
            if f.parent==parent and f.shown and not f.dragWidget then
                if f.width and f.height and f.height>2 and math.abs(f.width*m.physicalWidth/m.screenWidth-1)<.00001 then x[#x+1]=f.x end
                if f.height and f.width and f.width>2 and math.abs(f.height*m.physicalHeight/m.screenHeight-1)<.00001 then y[#y+1]=f.y end
            end
        end
        return x,y
    end
    local xs,ys=GridLines(overlay)
    local mx,my=GridLines(board)
    assert(Tool(L.WORKSPACE_ZONES_GRID).highlighted and not Tool(L.WORKSPACE_ZONES_SNAP).highlighted)
    assert(#xs>10 and #ys>10 and xs[2]-xs[1]==8 and ys[1]-ys[2]==8)
    assert(#mx>10 and #my>10 and math.abs(mx[1]/board.width-8/m.workspaceWidth)<.00001)
    assert(mini[3].mark.caption.shown and not mini[3].mark.value.shown,
        "Keep the small cell legible by hiding the dimension line")
    ToolClick(L.WORKSPACE_ZONES_GRID)
    local allX,allY=GridLines(overlay)
    assert(#allX>=#xs and #allY>=#ys and (#allX>#xs or #allY>#ys))
    local allocated=#widgets
    ToolClick(L.WORKSPACE_ZONES_GRID_ALL)
    assert(#GridLines(board)==#mx and #GridLines(overlay)==0)
    ToolClick(L.WORKSPACE_ZONES_GRID_PREVIEW)
    assert(#widgets==allocated and #GridLines(overlay)==#xs and #GridLines(board)==#mx)
    local k=board.width/m.workspaceWidth*board.parent:GetScale()
    local readout,header,pins=nil,nil,{}
    for _,f in ipairs(widgets) do
        if f.parent==overlay and type(f.text)=="table" then readout=f end
        if f.parent==board.parent and f.dragWidget then header=f end
        if f.strokes then pins[#pins+1]=f end
    end
    assert(#pins==9 and #pins[1].strokes>0 and readout and header)
    DragPreview(mini[3],13*k,4*k,function()
        assert(readout.shown and readout.text:GetText()=="X  26 px     Y  8 px")
    end)
    assert(not readout.shown)
    assert(math.abs(outlines[3].ghost.x-outlines[3].x-4-13)<.001)
    assert(math.abs(mini[3].mark.x-17*board.width/m.workspaceWidth)<.001)
    local function CheckGrid(index)
        local zone=outlines[index]
        local x,y=GridLines(overlay)
        assert(#x>0 and #y>0)
        for _,v in ipairs(x) do
            assert(v>=zone.x and v<zone.x+zone.width and (v-m.workspaceLeft)*2%16==0)
        end
        for _,v in ipairs(y) do
            assert(v>=zone.y and v<zone.y+zone.height and (m.workspaceTop-v)*2%16==0)
        end
    end
    CheckGrid(3)
    local before=outlines[1].height
    DragPreview(miniGrip,0,9*k,function()
        assert(readout.shown and readout.text:GetText():find("px   |   ",1,true))
        CheckGrid(3)
    end)
    assert(not readout.shown)
    assert(math.abs(outlines[1].height-before-9)<.001)
    ClickOverlay(CANCEL)
    assert(addon.db.workspaceZones.showGrid and not addon.db.workspaceZones.placements)
    Click(L.WORKSPACE_ZONES_EDIT_ON_SCREEN)
    ToolClick(L.WORKSPACE_ZONES_SNAP)
    local panel=outlines[3].panel
    panel.scripts.OnClick(panel)
    local ghost=outlines[3].ghost
    local left,top=outlines[3].x,outlines[3].y+outlines[3].height
    assert(ghost.shown and ghost.x==left+4 and ghost.y==top-4-45)
    DragPreview(ghost,17,9)
    assert((ghost.x-m.workspaceLeft)*2%16==0 and (m.workspaceTop-ghost.y-45)*2%16==0)
    local anchor=ghost.x
    shift=true
    DragPreview(ghost,3,0)
    shift=false
    assert(ghost.x==anchor+3)
    overlay.scripts.OnKeyDown(overlay,"RIGHT")
    assert(ghost.x==anchor+3.5 and not overlay.propagate)
    focus=true
    overlay.scripts.OnKeyDown(overlay,"LEFT")
    assert(ghost.x==anchor+3.5 and overlay.propagate)
    focus=nil
    local input
    for _,f in ipairs(widgets) do if f.numeric and f.parent==Tool("16 px").parent then input=f; break end end
    input:SetText("37")
    input.scripts.OnEnterPressed(input)
    assert(ghost.x==left+4+37/2)
    DragPreview(ghost,1000,1000)
    assert(ghost.x+ghost.width==left+outlines[3].width-4 and ghost.y==outlines[3].y+4)
    pins[1].scripts.OnClick(pins[1])
    assert(pins[1].tone=="gold")
    assert(ghost.x==left+4 and ghost.y==top-4-45)
    assert(not addon.db.workspaceZones.placements)
    overlay.scripts.OnEvent(overlay,"PLAYER_REGEN_DISABLED")
    assert(not addon.db.workspaceZones.placements and not addon.db.workspaceZones.snapGrid)
    Click(L.WORKSPACE_ZONES_EDIT_ON_SCREEN)
    assert(Tool(L.WORKSPACE_ZONES_GRID).highlighted)
    ToolClick(L.WORKSPACE_ZONES_GRID)
    ToolClick(L.WORKSPACE_ZONES_GRID_ALL)
    ToolClick(L.WORKSPACE_ZONES_SNAP)
    assert(not Tool(L.WORKSPACE_ZONES_GRID_PREVIEW).highlighted)
    cursorY=90
    handle.scripts.OnMouseDown(handle,"LeftButton")
    handle.scripts.OnDragStart(handle)
    cursorY=84
    handle.scripts.OnDragStop()
    assert(math.abs(outlines[1].height-216)<.001)
    panel.scripts.OnClick(panel)
    DragPreview(ghost,17,0)
    ClickOverlay(L.WORKSPACE_ZONES_APPLY)
    local saved=addon.db.workspaceZones
    assert(saved.gridMode=="preview" and saved.snapGrid and not saved.showGrid and saved.nodes.A.percent==72)
    assert(saved.placements[saved.nodes.ARL].x>0)
    local finalX=ghost.x
    Click(L.WORKSPACE_ZONES_EDIT_ON_SCREEN)
    panel.scripts.OnClick(panel)
    assert(not Tool(L.WORKSPACE_ZONES_GRID_PREVIEW).highlighted and #GridLines(board)>0 and #GridLines(overlay)==0)
    assert(ghost.x==finalX and Tool(L.WORKSPACE_ZONES_SNAP).highlighted)
    ClickOverlay(CANCEL)
    -- Upgrade a saved QA9t layout with no grid preferences on a landscape span.
    m.workspaceLeft,m.workspaceRight,m.workspaceWidth=0,1950,1950
    m.workspaceBottom,m.workspaceTop,m.workspaceHeight=0,1097,1097
    m.gameLeft,m.gameRight,m.gameTop=1950,3900,1097
    m.physicalWidth,m.physicalHeight,m.screenWidth,m.screenHeight=5120,1440,3900,1097
    addon.db.workspaceZones={inset=1,mapScale="AUTO",nodes={
        A={axis="x",percent=77},AL="WorldMapFrame",AR={axis="y",percent=55},
        ARL="ContainerFrameCombinedBags",ARR="PrimaryChatWindow"}}
    function zones:MeasurePanel(name)
        if name=="WorldMapFrame" then
            return {frame=mock,name=name,width=1200,height=850,current=1,ratio=1,mapAPI={},mapOwner="OpenMap"}
        end
        return {frame=mock,name=name,width=432,height=440,current=1,ratio=1}
    end
    addon.CanvasCompatibility={GetActiveBagOwners=function() return {"Baganator"} end}
    Click(L.WORKSPACE_ZONES_EDIT_ON_SCREEN)
    assert(Tool(L.WORKSPACE_ZONES_GRID).highlighted and not Tool(L.WORKSPACE_ZONES_SNAP).highlighted)
    assert(mini[1].mark.caption:GetText()=="OpenMap" and mini[2].mark.caption:GetText()=="Baganator")
    assert(mini[2].mark.value.shown and mini[2].mark.value:GetText()=="567 x 578")
    assert(math.abs(board.width/board.height-2560/1440)<.0001)
    assert(math.abs(mini[1].width/board.width-.77)<.0001)
    assert(math.abs(mini[2].height/board.height-.55)<.0001)
    assert(not mini[4].shown)
    local toolbar=board.parent
    local x,y=toolbar.x,toolbar.y
    DragPreview(header,37,20)
    assert(toolbar.x==x+37 and toolbar.y==y-20)
    ClickOverlay("-")
    assert(toolbar.height==48 and not board.shown and not Tool("16 px").parent.shown)
    DragPreview(header,-5000,5000)
    assert(toolbar.x>=m.gameLeft+300 and toolbar.y>=48)
    ClickOverlay("+")
    assert(board.shown and toolbar.y>=toolbar.height and Tool("16 px").parent.shown)
    ClickOverlay("-")
    ClickOverlay(CANCEL)
    assert(addon.db.workspaceZones.showGrid==nil and addon.db.workspaceZones.nodes.A.percent==77)
    addon.db.workspaceZones=zones:Copy(addon.db.workspaceZones)
    addon.db.workspaceZones.showGrid=false
    Click(L.WORKSPACE_ZONES_EDIT_ON_SCREEN)
    assert(board.shown and toolbar.x==x and toolbar.y==y)
    assert(#GridLines(overlay)==0 and #GridLines(board)>0 and not Tool(L.WORKSPACE_ZONES_GRID_PREVIEW).highlighted)
    ToolClick(L.WORKSPACE_ZONES_GRID_PREVIEW)
    assert(Tool(L.WORKSPACE_ZONES_GRID).highlighted and #GridLines(overlay)>0)
    ClickOverlay("-")
    ClickOverlay(L.WORKSPACE_ZONES_APPLY)
    assert(addon.db.workspaceZones.gridMode=="selected" and addon.db.workspaceZones.showGrid)
    local remove=Button(L.WORKSPACE_ZONES_REMOVE)
    combat=true
    zoneCard.scripts.OnEvent()
    assert(not remove.enabled)
end
print("PASS: closed-panel settings drag, discard, fit fallback, guarded apply, starter presets on standard and custom spans, and calibration entry")
