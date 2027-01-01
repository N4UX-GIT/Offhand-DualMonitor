local addon = { db = { enabled=true, savedWorkspacePositions={} }, Canvas={} }
local queue, tick, onEvent = {}, nil, nil
local combat = false
local inputReserved = false
local targetSelected = false
UnitExists = function(unit) return unit == "target" and targetSelected end
local nativePairs, globalScans = pairs, 0
pairs = function(value)
    if value == _G then globalScans = globalScans + 1 end
    return nativePairs(value)
end
local bagnonLoaded=false
local baganatorLoaded=true
C_AddOns = { IsAddOnLoaded = function(name)
    return (name == "Baganator" and baganatorLoaded) or (name == "Bagnon" and bagnonLoaded)
end }
local baganatorCallbacks = {}
Baganator = { CallbackRegistry = {
    RegisterCallback = function(_, event, callback) baganatorCallbacks[event] = callback end,
} }
InCombatLockdown = function() return combat end
addon.IsBlizzardInputReserved = function() return inputReserved end
C_Timer = {
    After = function(delay, fn) queue[#queue+1] = { delay=delay, fn=fn } end,
    NewTicker = function(_, fn) tick = fn; return {} end,
}
CreateFrame = function() return {
    RegisterEvent=function() end,
    SetScript=function(_, _, fn) onEvent=fn end,
} end
UIParent = { GetEffectiveScale=function() return 0.5 end }
local function flush()
    local count=0
    while #queue>0 do
        count=count+1; assert(count<100, "unbounded restore retry")
        table.sort(queue, function(a,b) return a.delay < b.delay end)
        local item=table.remove(queue,1); item.fn()
    end
end
local name="Baganator_CategoryViewBackpackViewFrameTest"
local bag={shown=false,x=100,y=300,height=100,scripts={}}
function bag:GetName() return name end
function bag:GetParent() return UIParent end
function bag:IsVisible() return self.shown end
function bag:IsShown() return self.shown end
function bag:GetEffectiveScale() return 0.5 end
function bag:GetLeft() return self.x end
function bag:GetTop() return self.y end
function bag:GetBottom() return self.y-self.height end
function bag:GetHeight() return self.height end
function bag:HookScript(s,fn) self.scripts[s]=fn end
function bag:Show() self.shown=true; if self.scripts.OnShow then self.scripts.OnShow() end end
function bag:Hide() self.shown=false; if self.scripts.OnHide then self.scripts.OnHide() end end
local canManagePanels=true
addon.Canvas.CanManagePanelsFromAddon=function() return canManagePanels end
addon.Canvas.IsFrameOnWorkspace=function(f) return f.x < 1440 end
function addon.Canvas:RestoreWorkspacePosition(f)
    local p=addon.db.savedWorkspacePositions[f:GetName()]; f.x=p.x; f.y=p.y
end
_G[name]=bag
local bagnon={shown=false,x=130,y=330,height=110,scripts={},id="inventory"}
setmetatable(bagnon,{__index=bag})
function bagnon:GetName() return "BagnonFrameinventory" end
local bagnonShows=0
Bagnon={Frames={}}
function Bagnon.Frames:Get(id)
    assert(id=="inventory")
    return bagnon
end
function Bagnon.Frames:Show(id)
    assert(id=="inventory")
    bagnonShows=bagnonShows+1
    bagnon:Show()
    return bagnon
end
function Bagnon.Frames:Hide(id)
    assert(id=="inventory")
    bagnon:Hide()
    return bagnon
end
local childName=name.."TitleText"
local child={scripts={}}
function child:GetName() return childName end
function child:GetParent() return bag end
function child:HookScript(s,fn) self.scripts[s]=fn end
_G[childName]=child
addon.db.savedWorkspacePositions[childName]={x=1,y=2}
addon.db.openWorkspacePanels={[childName]=true}
addon.db.baganatorWorkspacePanels={[childName]={x=1,y=2}}
-- An item button remains locally shown even when its parent bag is hidden.
BGRLiveItemButton1={IsShown=function() return true end}
local toggles=0
ToggleAllBags=function() toggles=toggles+1; if bag.shown then bag:Hide() else bag:Show() end end
GameMenuFrame={shown=false}
function GameMenuFrame:IsShown() return self.shown end
function GameMenuFrame:Show() self.shown=true end
function GameMenuFrame:Hide() self.shown=false end
CloseAllBags=function() bag:Hide() end
ShowUIPanel=function(panel) panel:Show() end
HideUIPanel=function(panel) panel:Hide() end
local nativeEscape
ToggleGameMenu=function()
    if nativeEscape and nativeEscape() then return end
    if GameMenuFrame.shown then GameMenuFrame:Hide() else GameMenuFrame:Show() end
end
hooksecurefunc=function(target, methodOrCallback, maybeCallback)
    local owner, name, callback
    if type(target)=="table" then
        owner, name, callback=target,methodOrCallback,maybeCallback
    else
        owner, name, callback=_G,target,methodOrCallback
    end
    local original=owner[name]
    owner[name]=function(...)
        local result=original(...)
        callback(...)
        return result
    end
end
assert(loadfile("Core/CanvasForeverBags.lua"))("Offhand",addon)
assert(loadfile("Core/BagPersistence.lua"))("Offhand",addon)
dofile("tests/support/core-bridges.lua").Load(addon, { "Bridges/ArkInventory/Bags.lua", "Bridges/Baganator/Data.lua",
    "Bridges/Baganator/Bags.lua", "Bridges/Bagnaros/Bags.lua", "Bridges/Bagnon/Bags.lua", "Bridges/BagSmith/Bridge.lua",
    "Bridges/BagSmith/Bags.lua", "Bridges/BetterBags/Bags.lua", "Bridges/EllesmereUI/Bridge.lua",
    "Bridges/EllesmereUI/Bags.lua", "Bridges/ElvUI/Bags.lua" })
local tracker=addon.BagPersistence

local function CheckTargetEscape(frame, close)
    local previousEscape = nativeEscape
    local previousForever = addon.isForever
    addon.isForever = true
    targetSelected = true
    GameMenuFrame.shown = false
    frame:Show()
    flush()
    tick()
    local name = frame:GetName()
    local savedPosition = addon.db.savedWorkspacePositions[name]
    assert(addon.db.baganatorWorkspacePanels[name],
        "the test must start with a tracked workspace bag")
    nativeEscape = function()
        if frame:IsShown() then close(); return true end
        if targetSelected then targetSelected = false; return true end
    end
    ToggleGameMenu(); flush()
    assert(not frame:IsShown() and targetSelected and not GameMenuFrame.shown,
        name .. ": the first Escape must leave the bag closed for native target dismissal")
    assert(not addon.db.baganatorWorkspacePanels[name]
            and addon.db.savedWorkspacePositions[name] == savedPosition,
        name .. ": yielding must clear open intent and keep the saved bag position")
    ToggleGameMenu(); flush()
    assert(not frame:IsShown() and not targetSelected and not GameMenuFrame.shown,
        name .. ": the second Escape must reach native target dismissal")
    nativeEscape = previousEscape
    addon.isForever = previousForever
end
addon.isForever = true
onEvent(nil,"PLAYER_LOGIN"); onEvent(nil,"PLAYER_ENTERING_WORLD"); flush()
addon.isForever = false
assert(tracker.frames[name] == bag and tracker.frames[childName] == nil,
    "Baganator child regions must not be mistaken for backpack roots")
assert(tracker.IsSelfAnchoredRoot(bag, name)
    and not tracker.IsSelfAnchoredRoot(child, childName),
    "popup ownership must recognize the backpack root without claiming its children")
assert(globalScans == 1,
    "Baganator discovery must scan globals only once during lifecycle initialization")
for _ = 1, 15 do tick() end
assert(globalScans == 1,
    "the persistence ticker must never rescan the global namespace")
assert(type(baganatorCallbacks.BackpackFrameChanged) == "function",
    "Baganator frame replacement discovery must use its lifecycle callback")
assert(type(baganatorCallbacks.BagShow) == "function",
    "Baganator lazy initialization must use its bag-show lifecycle callback")
assert(addon.db.savedWorkspacePositions[childName] == nil
        and addon.db.openWorkspacePanels[childName] == nil
        and addon.db.baganatorWorkspacePanels[childName] == nil,
    "legacy Baganator child-region persistence records must be removed")

onEvent(nil, "PLAYER_CONTROL_LOST")
onEvent(nil, "PLAYER_CONTROL_GAINED")
flush()
assert(not tracker.paused and not bag.shown, "ordinary control gain resumes capture without opening bags")

-- Baganator's gamepad combat CloseAll and the root hide are synchronous,
-- but the provider may hear CloseAll on either side of its own hide handler.
do
    local now, opens = 1, 0
    local previousTime, previousSyndicator = GetTime, Syndicator
    local previousGamepad = GamepadMode
    -- Model 71346 duplicate registration and the distinction between
    -- activating a frame and switching control away from the character.
    local manager = {isUIFocused = false}
    GamepadMode = {FrameControlsManager = manager}
    function manager:SkipGamepadAutoFocus(frame) frame.skipGamepadAutoFocus = true end
    function manager:ReenableGamepadAutoFocus(frame) frame.skipGamepadAutoFocus = nil end
    function manager:FrameShown(frame, popup)
        assert(frame == bag and frame.shown and not combat)
        if self.registered == frame then return false end
        self.registered = frame
        self.isUIFocused = not (popup and frame.skipGamepadAutoFocus)
        return true
    end
    GetTime = function() return now end
    Syndicator = { API = { GetCurrentCharacter = function() return "Current" end } }
    Baganator.CallbackRegistry.TriggerEvent = function(_, event)
        assert(event == "BagShow" and not combat)
        opens = opens + 1
        bag:Show()
        C_Timer.After(0, function() manager:FrameShown(bag, false, true) end)
    end
    addon.isForever, addon.IsGamepadUIEnabled = true, function() return true end
    canManagePanels = false -- native Gamepad UI still owns ordinary panel management
    local function enter(open, hideFirst)
        now = now + 1
        assert(not combat, "Forever dispatches entry before lockdown")
        if not hideFirst then onEvent(nil, "PLAYER_REGEN_DISABLED") end
        if open and hideFirst then bag:Hide() end
        baganatorCallbacks.CloseAll()
        if open and not hideFirst then bag:Hide() end
        if hideFirst then onEvent(nil, "PLAYER_REGEN_DISABLED") end
        combat = true
        flush()
        assert(not bag.shown)
    end
    local function leave()
        now = now + 1
        combat = false
        onEvent(nil, "PLAYER_REGEN_ENABLED")
        flush()
    end
    for _, hideFirst in ipairs({false, true}) do
        bag:Show()
        enter(true, hideFirst)
        leave()
        assert(bag.shown and manager.registered == bag and not manager.isUIFocused,
            "the deferred vendor announcement must leave movement with the player")
        assert(bag.skipGamepadAutoFocus == nil, "an automatic restore must not tag later opens")
        bag:Hide()
        manager.registered = nil -- vendor OnHide
    end
    manager.isUIFocused = true
    bag:Show(); enter(true); leave()
    assert(not bag.shown and manager.isUIFocused, "leave another focused panel alone")
    manager.isUIFocused = false
    GamepadMode = nil
    bag:Show(); enter(true); leave()
    assert(not bag.shown, "do not steal movement when passive registration is unavailable")
    GamepadMode = {FrameControlsManager = manager}
    bag.IsProtected = function() return true end
    bag:Show(); enter(true); leave()
    assert(not bag.shown, "do not tag a protected frame")
    bag.IsProtected = nil
    addon.IsGamepadUIEnabled = function() return false end
    bag:Show(); enter(true); leave()
    assert(not bag.shown, "keyboard mode must never trigger gamepad recovery")
    addon.IsGamepadUIEnabled = function() return true end
    bag:Show(); bag:Hide(); enter(false); leave()
    assert(not bag.shown, "a voluntary close before combat must survive combat exit")
    bag:Show()
    assert(manager:FrameShown(bag, false, true) and manager.isUIFocused,
        "a subsequent manual open still receives normal gamepad focus")
    bag:Hide()
    manager.isUIFocused, manager.registered = false, nil
    enter(false); leave()
    assert(opens == 2 and not bag.shown, "a closed backpack stays closed")
    bag.x = 2000; bag:Show(); enter(true); leave()
    assert(not bag.shown, "a Mainhand bag stays closed")
    bag.x = 100; bag:Show(); combat = true; bag:Hide(); leave()
    assert(not bag.shown, "an unrelated combat hide is not the vendor's combat close")
    bag:Show(); enter(true); addon.db.persistentWorkspacePanels = false; leave()
    assert(not bag.shown, "disabling persistence cancels the pending open")
    addon.db.persistentWorkspacePanels = nil
    bag:Show(); enter(true); onEvent(nil, "PLAYER_LEAVING_WORLD"); leave()
    assert(not bag.shown and opens == 2, "combat intent cannot cross world changes")
    onEvent(nil, "PLAYER_ENTERING_WORLD"); flush()
    local compat = addon.CanvasCompatibility
    local owners = {"Baganator"}
    addon.CanvasCompatibility = {GetActiveBagOwners = function() return owners end}
    addon.db.keepBagToggleOpen = true
    bag:Show(); flush(); tick()
    assert(tracker:GetSavedPosition() == name, "Gamepad must capture the visible workspace bag")
    local function reload()
        onEvent(nil, "PLAYER_LOGOUT")
        if bag.shown then bag:Hide() end
        manager.registered = nil
        bag.x = 2000
        onEvent(nil, "PLAYER_ENTERING_WORLD", false, true)
        flush()
    end
    reload()
    assert(bag.shown and bag.x == 100 and opens == 3 and not manager.isUIFocused and toggles == 0,
        "an open Gamepad backpack must return passively on Offhand without toggling")
    bag:Hide(); flush(); tick()
    assert(not tracker:GetSavedPosition(), "keep-open on the bag key must not override explicit close")
    reload()
    assert(not bag.shown and opens == 3, "explicit close survives reload")
    bag.x = 100; bag:Show(); flush()
    addon.db.restoreWorkspaceOnReload = false
    reload()
    assert(not bag.shown and opens == 3, "respect the separate reload preference")
    addon.db.restoreWorkspaceOnReload = nil
    tracker.nativeBagHandoff = {x=120,y=300,coordinateVersion=2}
    reload()
    assert(bag.shown and bag.x == 120 and opens == 4 and not manager.isUIFocused,
        "a native handoff also uses passive registration")
    owners[2] = "Bagnon"
    reload()
    assert(not bag.shown and opens == 4, "never pick an owner in a conflict")
    owners[2] = nil
    manager.isUIFocused = true
    reload()
    assert(not bag.shown and opens == 4 and manager.isUIFocused, "leave a focused panel alone")
    addon.CanvasCompatibility, addon.db.keepBagToggleOpen, bag.x = compat, nil, 100
    addon.isForever, addon.IsGamepadUIEnabled, canManagePanels = false, nil, true
    GetTime, Syndicator, Baganator.CallbackRegistry.TriggerEvent = previousTime, previousSyndicator, nil
    GamepadMode = previousGamepad
end

do
    addon.isForever = true
    local function begin(map, reload)
        bag.shown, toggles = false, 0
        addon.db.openWorkspacePanels.WorldMapFrame = map
        addon.db.baganatorWorkspacePanels = {[name]={x=100,y=300,coordinateVersion=2}}
        onEvent(nil, "PLAYER_ENTERING_WORLD", not reload, reload)
        assert(#queue == 1 and queue[1].delay == 0.5)
        table.remove(queue,1).fn()
    end
    begin(true, true)
    assert(not bag.shown and #queue == 1 and queue[1].delay == 0)
    table.remove(queue,1).fn()
    assert(not bag.shown and #queue == 1 and queue[1].delay == 0)
    flush()
    assert(bag.shown and toggles == 1 and not tracker.paused)
    begin(true, true)
    bag:Show()
    bag:Hide()
    flush()
    assert(not bag.shown and toggles == 0 and not tracker.paused, "honor a close during the redraw")
    begin(true, true)
    combat = true
    flush()
    assert(not bag.shown and tracker.waitingForCombat)
    combat = false
    onEvent(nil, "PLAYER_REGEN_ENABLED")
    flush()
    assert(bag.shown and toggles == 1)
    begin(true, true)
    onEvent(nil, "PLAYER_LEAVING_WORLD")
    flush()
    assert(not bag.shown and toggles == 0, "discard an earlier session's restore")
    begin(true, true)
    addon.db.restoreWorkspaceOnReload = false
    flush()
    assert(not bag.shown and toggles == 0, "ignored a change to the restore preference")
    addon.db.restoreWorkspaceOnReload = true
    local previousMain = addon.db.savedMainPositions
    addon.db.savedMainPositions = {WorldMapFrame={x=125, y=100}}
    begin(true, true)
    assert(bag.shown and toggles == 1, "a Mainhand map must not delay the bag")
    flush()
    addon.db.savedMainPositions = previousMain
    begin(true, false)
    assert(bag.shown and toggles == 1, "preserve fresh login timing")
    flush()
    begin(nil, true)
    assert(bag.shown and toggles == 1, "preserve bag-only reload timing")
    flush()
    bag:Hide()
    flush()
    addon.isForever, toggles = false, 0
end

-- A newly created character can inherit the account profile's saved-open bag.
-- Do not restore it while Blizzard owns input for the intro; resume only after
-- PLAYER_CONTROL_GAINED so Escape remains the cinematic skip/menu key.
addon.db.baganatorWorkspacePanels={[name]={x=100,y=300,coordinateVersion=2}}
inputReserved=true
onEvent(nil,"PLAYER_CONTROL_LOST")
onEvent(nil,"PLAYER_ENTERING_WORLD"); flush()
assert(not bag.shown and tracker.waitingForInput,
    "intro input ownership must defer inherited replacement-bag restoration")
inputReserved=false
onEvent(nil,"PLAYER_CONTROL_GAINED"); flush()
assert(bag.shown and not tracker.waitingForInput,
    "replacement-bag restoration must resume after Blizzard returns control")
toggles=0
bag:Show(); tick()
assert(addon.db.baganatorWorkspacePanels[name].x==100)
assert(addon.db.baganatorWorkspacePanels[name].y==300
    and addon.db.baganatorWorkspacePanels[name].coordinateVersion==2,
    "addon bag snapshots must store the top edge used by Canvas restoration")

local positionBeforeRelayout = addon.db.savedWorkspacePositions[name]
bag.shown=false; bag.x=2000; bag:Show()
assert(addon.db.savedWorkspacePositions[name] == positionBeforeRelayout,
    "vendor auto-open must not clear the workspace record before Baganator lays out the bag")
bag.x=100; flush()
assert(addon.db.savedWorkspacePositions[name].x == 100,
    "bag show must capture the settled workspace geometry")
positionBeforeRelayout=addon.db.savedWorkspacePositions[name]
local openBeforeRelayout=addon.db.baganatorWorkspacePanels[name]
bag.x=nil; tick()
assert(addon.db.savedWorkspacePositions[name] == positionBeforeRelayout
    and addon.db.baganatorWorkspacePanels[name] == openBeforeRelayout,
    "temporarily unresolved geometry must preserve Baganator's saved anchor and open intent")
bag.x=100; tick()
-- UI teardown hides the bag before leaving; deferred hide must not erase state.
bag:Hide(); onEvent(nil,"PLAYER_LEAVING_WORLD"); flush(); tick()
assert(addon.db.baganatorWorkspacePanels[name])
bag.x=2000
onEvent(nil,"PLAYER_ENTERING_WORLD"); flush()
assert(bag.shown and bag.x==100 and toggles==1, "restore root bag and position despite shown item button")
onEvent(nil,"PLAYER_LEAVING_WORLD"); onEvent(nil,"PLAYER_ENTERING_WORLD"); flush()
assert(toggles==1, "already-open bag must not toggle closed")
bag:Hide(); flush(); assert(not next(addon.db.baganatorWorkspacePanels), "manual close must persist")
onEvent(nil,"PLAYER_LEAVING_WORLD"); onEvent(nil,"PLAYER_ENTERING_WORLD"); flush()
assert(not bag.shown and toggles==1)
bag.x=2000; bag:Show(); tick()
assert(not next(addon.db.baganatorWorkspacePanels) and not addon.db.savedWorkspacePositions[name],
    "a settled move to Mainhand must clear the old workspace placement and open intent")
bag.x=100; tick(); bag:Hide(); onEvent(nil,"PLAYER_LEAVING_WORLD"); flush()
combat=true; onEvent(nil,"PLAYER_ENTERING_WORLD"); flush(); assert(not bag.shown)
combat=false; onEvent(nil,"PLAYER_REGEN_ENABLED"); flush(); assert(bag.shown)
addon.db.restoreWorkspaceOnReload=false; tick()
assert(addon.db.baganatorWorkspacePanels[name],
    "reload preference must not disable the independent Escape snapshot")
onEvent(nil,"PLAYER_LEAVING_WORLD"); bag:Hide(); flush()
onEvent(nil,"PLAYER_ENTERING_WORLD"); flush()
assert(not bag.shown and not next(addon.db.baganatorWorkspacePanels),
    "disabled reload preference must not reopen the bag")
-- Roots can be created after entering the world (lazy addon initialization).
addon.db.restoreWorkspaceOnReload=true
addon.db.baganatorWorkspacePanels={[name]={x=110,y=210}}
bag.shown=false; _G[name]=nil; tracker.frames={}
onEvent(nil,"PLAYER_ENTERING_WORLD")
table.sort(queue, function(a,b) return a.delay < b.delay end)
table.remove(queue,1).fn()
assert(#queue>0 and not bag.shown)
_G[name]=bag; flush(); assert(bag.shown and bag.x==110 and bag.y==310
    and addon.db.baganatorWorkspacePanels[name].coordinateVersion==2,
    "Beta 18 bottom-edge snapshots must migrate to top-edge coordinates")

do
    local original = addon.Canvas.RestoreWorkspacePosition
    local pending = {}
    tracker.escapePending = pending
    addon.Canvas.RestoreWorkspacePosition = function() error("injected bag restore failure") end
    local ok, err = pcall(tracker.RestoreAfterEscape, tracker, pending)
    assert(not ok and tostring(err):find("injected bag restore failure") and not tracker.restoring)
    addon.Canvas.RestoreWorkspacePosition = original
end

-- Forever calls CloseAllBags immediately before ToggleGameMenu for Escape.
-- Keep that paired hide distinct from B and close-button intent.
bag.x=100; bag.y=300; tick()
CloseAllBags(); ToggleGameMenu(); flush()
assert(bag.shown and GameMenuFrame.shown and addon.db.baganatorWorkspacePanels[name],
    "Escape must preserve an addon-owned workspace bag while opening the Game Menu")
CloseAllBags(); ToggleGameMenu(); flush()
assert(bag.shown and not GameMenuFrame.shown and addon.db.baganatorWorkspacePanels[name],
    "second Escape must preserve the bag while closing the Game Menu")

-- Baganator is also a UISpecialFrame and can be hidden directly by Escape,
-- bypassing CloseAllBags. Its OnHide/Game Menu pair must use the same repair.
bag:Hide(); ToggleGameMenu(); flush()
assert(bag.shown and GameMenuFrame.shown and addon.db.baganatorWorkspacePanels[name],
    "a direct UISpecialFrame hide paired with ToggleGameMenu must preserve Baganator")
ToggleGameMenu(); flush()
ToggleAllBags(); flush()
assert(not bag.shown and not next(addon.db.baganatorWorkspacePanels),
    "the explicit bag toggle must still close the bag and clear its open snapshot")

-- Baganator retains its native registration when Offhand replays its anchor.
-- Native title drags must retire Offhand's intent before the next Escape,
-- even when it arrives before our regular capture tick.
addon.isForever = true
CheckTargetEscape(bag, CloseAllBags)
CheckTargetEscape(bag, function() bag:Hide() end)
bag.x=100; bag:Show(); flush()
assert(addon.db.baganatorWorkspacePanels[name], "expected a visible Offhand bag")
bag.x=1800
assert(bag.scripts.OnDragStop, "Baganator drag completion must reconcile Escape ownership")
bag.scripts.OnDragStop()
assert(not addon.db.baganatorWorkspacePanels[name] and not addon.db.savedWorkspacePositions[name],
    "native drag to Mainhand must retire Offhand's Escape state in the same turn")
nativeEscape=function() bag:Hide(); return true end
ToggleGameMenu(); flush()
assert(not bag.shown, "Escape immediately after a native Mainhand drag must close the bag")
ToggleAllBags(); flush(); ToggleGameMenu(); flush()
assert(not bag.shown, "opening Baganator with B on Mainhand must not restore old Offhand Escape state")
ToggleAllBags(); flush()
bag.x=100; bag.scripts.OnDragStop()
ToggleGameMenu(); flush()
assert(bag.shown and addon.db.baganatorWorkspacePanels[name],
    "dragging back to Offhand must restore workspace Escape protection")
nativeEscape=nil
bag:Hide(); flush()
GameMenuFrame.shown=false
addon.isForever = false

-- EllesmereUI's bag replacement is a supported root alongside Baganator.
local eui={shown=true,x=120,y=320,scripts={}}
setmetatable(eui,{__index=bag})
function eui:GetName() return "EUI_MainBagFrame" end
EUI_MainBagFrame=eui
EllesmereUIDB={bagsVisible=true}
tracker:Discover(); tick()
assert(tracker.frames.EUI_MainBagFrame and addon.db.baganatorWorkspacePanels.EUI_MainBagFrame,
    "EllesmereUI's main bag root must participate in workspace persistence")

-- EllesmereUI Edit Mode moves its root without invoking Offhand's drag-stop
-- handler. A later map repair must not consume the old workspace position.
addon.db.openWorkspacePanels={EUI_MainBagFrame=true}
addon.db.savedWorkspacePositions.EUI_MainBagFrame={x=120,y=320,coordinateVersion=2}
eui.x=2000
tracker:Capture()
assert(not addon.db.baganatorWorkspacePanels.EUI_MainBagFrame
    and not addon.db.savedWorkspacePositions.EUI_MainBagFrame
    and not addon.db.openWorkspacePanels.EUI_MainBagFrame,
    "moving the EllesmereUI bag to Mainhand must retire every stale workspace record")
eui.x=120
tracker:Capture()

-- EllesmereUI records false only for a deliberate X/bag-key close. Its Escape
-- proxy merely hides the frame, so this signal prevents a stale Offhand open
-- snapshot from undoing the user's explicit close on their next Escape press.
eui:Hide()
EllesmereUIDB.bagsVisible=false
CloseAllBags(); ToggleGameMenu(); flush()
assert(not eui.shown and not addon.db.baganatorWorkspacePanels.EUI_MainBagFrame,
    "an explicit EllesmereUI close must cancel restoration on the next Escape")

-- EllesmereUI owns its Escape proxy and bag visibility state. Offhand must not
-- reopen the root from OnHide: doing so can re-enter Edit Mode/Game Menu state.
EllesmereUIDB.bagsVisible=true
eui:Show(); tick()
eui:Hide(); flush()
assert(not eui.shown,
    "Offhand must not reopen an EllesmereUI bag from its OnHide callback")

-- Bagnon registers its top-level inventory window in UISpecialFrames. Preserve
-- that root when Escape hides it directly, but respect its own X/B hide API.
eui.shown=false
bag.shown=false
bagnonLoaded=true
onEvent(nil,"ADDON_LOADED","Bagnon"); flush()
assert(tracker.frames.BagnonFrameinventory == bagnon,
    "Bagnon's public inventory root must be discovered without a global scan")
assert(tracker.callbacksInstalled.Bagnon,
    "Bagnon's lazy root observer must be enabled")
assert(bagnon.scripts.OnShow == nil and bagnon.scripts.OnHide == nil,
    "Offhand must not install scripts in Bagnon's Gamepad focus ancestry")
bagnon.x=130; bagnon.y=330; bagnon:Show(); tick()
assert(addon.db.baganatorWorkspacePanels.BagnonFrameinventory,
    "a visible workspace Bagnon inventory must be captured")
GameMenuFrame.shown=false
bagnon:Hide(); ToggleGameMenu(); flush()
assert(bagnon.shown and GameMenuFrame.shown and bagnonShows==1,
    "Escape must restore Bagnon's inventory through its public frame manager")
ToggleGameMenu(); flush()
onEvent(nil,"PLAYER_LEAVING_WORLD")
bagnon:Hide()
onEvent(nil,"PLAYER_ENTERING_WORLD"); flush()
assert(bagnon.shown and bagnonShows==2,
    "reload restoration must reopen Bagnon through its public frame manager")
Bagnon.Frames:Hide("inventory"); tick(); flush()
assert(not bagnon.shown and not next(addon.db.baganatorWorkspacePanels),
    "Bagnon's explicit close API must clear the independent open snapshot")

baganatorLoaded = false
CheckTargetEscape(bagnon, function() Bagnon.Frames:Hide("inventory") end)
baganatorLoaded = true

-- Forever Gamepad mode owns Bagnon's visibility and Blizzard focus routing.
-- Keep the saved intent but perform no reopen or root lifecycle participation.
addon.db.baganatorWorkspacePanels.BagnonFrameinventory={
    x=130,y=330,coordinateVersion=2,
}
canManagePanels=false
GameMenuFrame.shown=false
ToggleGameMenu(); flush(); tick()
assert(not bagnon.shown and addon.db.baganatorWorkspacePanels.BagnonFrameinventory
        and bagnon.scripts.OnShow == nil and bagnon.scripts.OnHide == nil,
    "Gamepad UI must retain Bagnon intent without reopening or hooking its root")

-- Outside native Gamepad focus, Professions and Options are temporary panel
-- transitions rather than explicit Bagnon closes. Restore through the public
-- manager after both their opening and closing transactions.
canManagePanels=true
local professions={name="ProfessionsFrame",shown=false}
function professions:GetName() return self.name end
function professions:Show() self.shown=true end
function professions:Hide() self.shown=false end
function professions:IsShown() return self.shown end
local settings={name="SettingsPanel",shown=false}
function settings:GetName() return self.name end
function settings:Show() self.shown=true end
function settings:Hide() self.shown=false end
function settings:IsShown() return self.shown end
addon.Canvas.IsForeverBagPreservingPanel=function(_, frame)
    return frame == professions or frame == settings
end
bagnon:Show(); tick()
local transitionShows=bagnonShows
bagnon:Hide(); ShowUIPanel(professions); flush()
assert(bagnon.shown and bagnonShows==transitionShows+1,
    "opening Professions must restore a tracked Offhand Bagnon root")
bagnon:Hide(); HideUIPanel(professions); flush()
assert(bagnon.shown and bagnonShows==transitionShows+2,
    "closing Professions must restore a tracked Offhand Bagnon root")
assert(bagnon.scripts.OnShow == nil and bagnon.scripts.OnHide == nil,
    "panel transition recovery must not hook Bagnon's protected root")

-- Settings intentionally owns the native panel slot while visible. Reopening
-- Bagnon during that transaction produces a visible flash and its audio cue.
-- Hold the saved snapshot until Settings closes, then restore exactly once.
local settingsShows=bagnonShows
bagnon:Hide(); ShowUIPanel(settings); flush()
tick()
assert(not bagnon.shown and bagnonShows==settingsShows,
    "visible Settings must defer Bagnon restoration without an opening cue")
HideUIPanel(settings); flush()
assert(bagnon.shown and bagnonShows==settingsShows+1,
    "closing Settings must restore the previously open Offhand Bagnon root once")

-- Forever's Options button hides the Game Menu and opens Settings. On close,
-- Settings hides its panel and returns to the Game Menu via ToggleGameMenu.
addon.isForever = true
bagnon:Hide(); flush(); tick()
EUI_MainBagFrame = nil
bag:Show(); flush(); tick()
targetSelected = true
GameMenuFrame:Show()
HideUIPanel(GameMenuFrame)
CloseAllBags(); ShowUIPanel(settings); flush(); tick()
assert(not bag.shown and addon.db.baganatorWorkspacePanels[name],
    "Options must keep the hidden Baganator backpack's open intent across visibility samples")
local optionsOpens = toggles
local optionsPosition = addon.db.baganatorWorkspacePanels[name]
HideUIPanel(settings); ToggleGameMenu(); flush()
assert(bag.shown and targetSelected and GameMenuFrame:IsShown() and toggles == optionsOpens + 1,
    "closing Options must restore Baganator without consuming target or changing the menu")
assert(bag.x == optionsPosition.x and bag.y == optionsPosition.y,
    "Options must restore Baganator to the saved workspace position")
targetSelected = false
GameMenuFrame:Hide()
bag:Hide(); flush(); tick()
ShowUIPanel(settings); flush(); tick()
HideUIPanel(settings); ToggleGameMenu(); flush()
assert(not bag.shown, "closing Options must leave an already closed backpack closed")
GameMenuFrame:Hide()
bag:Show(); flush(); tick()
CloseAllBags(); ShowUIPanel(settings); flush()
bag:Show(); flush(); tick()
bag:Hide(); flush(); tick()
HideUIPanel(settings); ToggleGameMenu(); flush()
assert(not bag.shown, "a manual reopen and close while Options is visible must cancel restoration")
GameMenuFrame:Hide()
EUI_MainBagFrame = eui

-- Forever's Escape dispatcher can claim Escape via CloseSpecialWindows
-- without changing menu visibility. It must restore the exact EUI root.
addon.isForever = true
addon.Canvas.IsForeverBagPreservingPanelShown = function() return settings.shown end
bagnon.shown, bagnonLoaded = false, false
eui.scripts = {}
tracker.frames.EUI_MainBagFrame = nil
tracker:Discover(false)
assert(not next(eui.scripts), "Forever Ellesmere bags must be observed outside their frame tree")
local refreshed = 0
function eui:RefreshInventory() refreshed = refreshed + 1 end
function eui:GetNumPoints() return self.positionReady and 1 or 0 end
local reagent = setmetatable({shown=true,x=110,y=320,scripts={}}, {__index=bag})
function reagent:RefreshInventory() self.refreshed = (self.refreshed or 0) + 1 end
EUI_ReagentBagFrame = reagent
CloseSpecialWindows = function()
    if eui.shown then eui:Hide(); reagent:Hide(); return true end
end
nativeEscape = function()
    if not GameMenuFrame.shown then return CloseSpecialWindows() end
end
tracker:InstallEscapeHooks()
GameMenuFrame.shown = false
eui:Show(); bag:Show(); tick()
local beforeToggles = toggles
ToggleGameMenu(); flush()
assert(eui.shown and refreshed == 1 and toggles == beforeToggles and bag.shown
    and GameMenuFrame.shown and reagent.shown and reagent.refreshed == 1,
    "Escape must open the Game Menu and restore the exact workspace Ellesmere root")
ToggleGameMenu(); flush()
assert(eui.shown and refreshed == 1 and not GameMenuFrame.shown,
    "the next Escape must dismiss the menu and leave the Ellesmere bag open")

bag:Hide(); flush()
CheckTargetEscape(eui, CloseSpecialWindows)
eui:Show(); tick()

CloseSpecialWindows(); ShowUIPanel(settings); flush(); tick()
assert(not eui.shown and refreshed == 1 and not GameMenuFrame.shown,
    "Options and other unpaired panel cleanup must not trigger the Escape restore")
HideUIPanel(settings); flush()
eui:Show(); tick()
ToggleGameMenu()
EllesmereUIDB.bagsVisible = false
flush()
assert(not eui.shown and refreshed == 1 and not GameMenuFrame.shown,
    "a deliberate close must win over deferred Escape recovery")

-- A still-open bag retains reload intent. EUI applies its own position when
-- its startup completes. Offhand must not replay stale coordinates over it.
bag.shown, baganatorLoaded = false, false
EllesmereUI = {_bagsDB={profile={enhancedBags=true}}}
EllesmereUIDB.bagsVisible = true
eui:Show(); tick()
onEvent(nil, "PLAYER_LEAVING_WORLD")
eui:Hide()
eui.x, eui.positionReady = 720, false
local reloadToggles = 0
ToggleAllBags = function() reloadToggles = reloadToggles + 1; eui:Show() end
onEvent(nil, "PLAYER_ENTERING_WORLD")
local attempt = table.remove(queue, 1)
attempt.fn()
assert(reloadToggles == 0, "the reload must wait until EllesmereUI has installed the bag layout")
eui.positionReady = true
flush()
assert(eui.shown and eui.x == 720 and reloadToggles == 1,
    "reload must reopen an isolated Ellesmere bag at its native saved anchor")
onEvent(nil, "PLAYER_LEAVING_WORLD")
eui:Hide()
bag:Show()
baganatorLoaded = true
onEvent(nil, "PLAYER_ENTERING_WORLD"); flush()
assert(not eui.shown and reloadToggles == 1 and bag.shown,
    "reload must skip an ambiguous shared toggle and leave the other provider alone")

local scaleRestored = 0
EllesmereUI._ModuleNS = {EllesmereUIBags={_bagsInternals={ApplyBagScale=function()
    scaleRestored = scaleRestored + 1
end}}}
eui:Show(); tick()
onEvent(nil, "PLAYER_LEAVING_WORLD")
eui:Hide()
onEvent(nil, "PLAYER_ENTERING_WORLD"); flush()
assert(eui.shown and refreshed == 2 and eui.x == 720 and reloadToggles == 1
    and scaleRestored == 1 and bag.shown,
    "when both providers are loaded, reload must restore only Ellesmere's saved root")

eui:Show(); tick()
canManagePanels = false
ToggleGameMenu(); flush()
assert(not eui.shown and refreshed == 2,
    "native Gamepad Escape and focus must not be overridden by the replacement-bag path")

local callbacks, registrations = {}, 0
EventRegistry = { RegisterCallback = function(_, event, callback, owner)
    registrations = registrations + 1
    callbacks[event] = function() callback(owner) end
end }
canManagePanels = true
onEvent(nil, "PLAYER_LOGIN")
onEvent(nil, "PLAYER_LOGIN")
flush()
local openTalents = callbacks["PlayerSpellsFrame.OpenFrame"]
assert(openTalents and registrations == 1, "Forever must observe the native Player Spells opening once")
PlayerSpellsFrame = { shown = true, talentTabID = 2, tab = 2,
    IsShown = function(self) return self.shown end,
    GetTab = function(self) return self.tab end }
local function openWorkspaceBags()
    EllesmereUIDB.bagsVisible = true
    eui:Show()
    reagent:Show()
    tick()
end
openWorkspaceBags()
eui:Hide()
reagent:Hide()
local beforeTalents = refreshed
local beforeReagent = reagent.refreshed
openTalents()
assert(not eui.shown, "bag restoration must run outside Blizzard's panel-open stack")
flush()
assert(eui.shown and refreshed == beforeTalents + 1 and reagent.shown
    and reagent.refreshed == beforeReagent + 1 and not GameMenuFrame.shown and reloadToggles == 1,
    "Talents must restore the two previously visible Ellesmere workspace roots without a bag or menu toggle")

for _, exclude in ipairs({"spellbook", "closed-panel", "explicit-close", "combat", "gamepad", "mainhand", "no-open-intent", "loading"}) do
    openWorkspaceBags()
    eui:Hide()
    reagent:Hide()
    if exclude == "spellbook" then PlayerSpellsFrame.tab = 3 end
    if exclude == "mainhand" then eui.x = 2000 end
    if exclude == "no-open-intent" then tick() end
    openTalents()
    if exclude == "closed-panel" then PlayerSpellsFrame.shown = false end
    if exclude == "explicit-close" then EllesmereUIDB.bagsVisible = false end
    if exclude == "combat" then combat = true end
    if exclude == "gamepad" then canManagePanels = false end
    if exclude == "loading" then onEvent(nil, "PLAYER_LEAVING_WORLD") end
    flush()
    assert(not eui.shown and not reagent.shown and refreshed == beforeTalents + 1,
        "Talents must leave bags closed for " .. exclude)
    PlayerSpellsFrame.tab, PlayerSpellsFrame.shown = 2, true
    combat, canManagePanels, eui.x = false, true, 720
end

-- Stock Forever closes registered special frames both before clearing a target
-- on Escape and when opening a centered Settings panel.
EUI_MainBagFrame = nil
bag:Hide(); flush()
onEvent(nil, "PLAYER_ENTERING_WORLD"); flush()
assert(loadfile("Core/CanvasAddonEscape.lua"))("Offhand", addon)
local other = {shown=false}
function other:IsShown() return self.shown end
function other:Hide() self.shown = false end
_G.TestSpecialWindow = other
UISpecialFrames = {"TestSpecialWindow", name}
local function NativeCloseSpecialWindows()
    local closed = false
    for _, key in pairs(UISpecialFrames) do
        local frame = _G[key]
        if frame:IsShown() then frame:Hide(); closed = true end
    end
    return closed
end
local parkingParent = {IsShown=function() return false end}
local function NativeBag(id, parent)
    return {
        shown=false,
        GetParent=function() return parent end,
        IsShown=function(self) return self.shown end,
        GetBagID=function() return id end,
        GetNumPoints=function(self) return self.points or 1 end,
        GetScript=function(self, script) return self[script] end,
    }
end
ContainerFrameCombinedBags = NativeBag(0, parkingParent)
ContainerFrame3 = NativeBag(0, parkingParent)
ContainerFrame4 = NativeBag(2, parkingParent)
ContainerFrame5 = NativeBag(3, UIParent)
local nativeBags = {[0]=ContainerFrame3, [2]=ContainerFrame4, [3]=ContainerFrame5}
CloseBackpack = function() ContainerFrameCombinedBags.shown = false end
CloseBag = function(id) nativeBags[id].shown = false end
nativeEscape = function()
    if NativeCloseSpecialWindows() then return true end
    if ContainerFrame3.shown or ContainerFrame4.shown or ContainerFrameCombinedBags.shown then
        CloseBag(0); CloseBag(2); CloseBackpack()
        return true
    end
    if targetSelected then targetSelected = false; return true end
end
local hideCalls, hide = 0, bag.Hide
function bag:Hide() hideCalls = hideCalls + 1; hide(self) end
GameMenuFrame:Hide()
bag.x = 100
bag:Show()
assert(#UISpecialFrames == 1, "an already positioned bag must stay open even before deferred capture")
flush(); tick()
bag.x = nil
tick()
assert(#UISpecialFrames == 1 and tracker.escapeRegistrations[bag],
    "a Baganator rebuild must keep an excluded backpack protected until its anchor resolves")
bag.x = 100
targetSelected = true
other.shown = true
ToggleGameMenu(); flush()
assert(not other.shown and targetSelected and bag.shown and hideCalls == 0,
    "Escape must dismiss another special window without hiding Baganator")
ContainerFrame3.shown, ContainerFrame4.shown, ContainerFrame5.shown = true, true, true
tick()
assert(not ContainerFrame3.shown and not ContainerFrame4.shown and ContainerFrame5.shown,
    "only the parked native bags should close, using their bag IDs instead of frame indices")
ContainerFrame5.shown = false
ToggleGameMenu(); flush()
assert(not targetSelected and bag.shown and hideCalls == 0,
    "native Escape must clear the target without blinking the workspace backpack")
ContainerFrameCombinedBags.shown = true
targetSelected = true
tick()
ToggleGameMenu(); flush()
assert(not targetSelected and bag.shown and hideCalls == 0,
    "a parked combined bag must also leave the first Escape free to clear the target")
ToggleGameMenu(); flush()
assert(GameMenuFrame:IsShown() and bag.shown and hideCalls == 0,
    "Escape must open the menu without hiding the backpack")
HideUIPanel(GameMenuFrame)
NativeCloseSpecialWindows(); ShowUIPanel(settings); flush(); tick()
assert(settings.shown and bag.shown and hideCalls == 0,
    "Options must leave the workspace backpack open through native cleanup")
HideUIPanel(settings); ToggleGameMenu(); flush()
assert(bag.shown and hideCalls == 0, "returning to the Game Menu must leave the bag visible")
bag:Hide()
ContainerFrame3.shown = true
flush()
assert(not ContainerFrame3.shown, "closing the workspace backpack must not leave a native bag open")
ToggleGameMenu(); flush()
assert(not bag.shown and hideCalls == 1 and UISpecialFrames[2] == name,
    "an explicit bag close must restore its registration and survive the next Escape")
local togglesBeforeStaleSnapshot = toggles
addon.db.baganatorWorkspacePanels[name] = { x=100, y=300, coordinateVersion=2 }
ToggleGameMenu(); flush()
assert(not bag.shown and toggles == togglesBeforeStaleSnapshot,
    "an unpaired Escape must not reopen a closed Baganator from a stale snapshot")
tracker:ForgetOpenSnapshot(name)
bag:Show(); flush()
bag.x = 2000; bag.scripts.OnDragStop()
assert(UISpecialFrames[2] == name and UISpecialFrames[1] == "TestSpecialWindow",
    "moving the backpack to Mainhand must restore its own native registration immediately")
ContainerFrame3.shown = true
tick()
assert(ContainerFrame3.shown, "Mainhand Baganator must leave native bag state alone")
ToggleGameMenu(); flush()
assert(not bag.shown and hideCalls == 2, "Escape must still close the Mainhand backpack")
bag.x = 100; bag:Show(); flush()
addon.db.persistentWorkspacePanels = false; tick()
assert(UISpecialFrames[2] == name, "disabling workspace persistence must restore native bag dismissal")
addon.db.persistentWorkspacePanels = true; tick()
canManagePanels = false; tick()
assert(UISpecialFrames[2] == name, "handing off to native Gamepad mode must release the bag registration")
canManagePanels = true; tick()
local shutdownPosition = addon.db.baganatorWorkspacePanels[name]
assert(shutdownPosition and #UISpecialFrames == 1)
bag:Hide(); onEvent(nil, "PLAYER_LEAVING_WORLD"); flush()
assert(addon.db.baganatorWorkspacePanels[name] == shutdownPosition,
    "a hide before the shutdown event must keep the workspace backpack's reopen snapshot")

-- Companion can finish the display span after World has already loaded.
local spanned = false
addon.Viewport = {GetMetrics = function() return {isSpanned=spanned} end}
tracker.frames = {[name] = bag}
addon.db.baganatorWorkspacePanels = {[name] = shutdownPosition}
local coldOpens = 0
ToggleAllBags = function() coldOpens = coldOpens + 1; bag:Show() end
bag.x = 2000
onEvent(nil, "PLAYER_ENTERING_WORLD"); flush(); tick()
assert(coldOpens == 0 and not bag.shown and addon.db.baganatorWorkspacePanels[name] == shutdownPosition,
    "cold login must hold the saved bag while the workspace is unavailable")
spanned = true
tracker:ResumeWhenWorkspaceReady(); tracker:ResumeWhenWorkspaceReady(); flush()
assert(coldOpens == 1 and bag.shown and bag.x == shutdownPosition.x and bag.y == shutdownPosition.y,
    "a late workspace span must reopen the bag once at its saved position")

-- A restored window can clamp an open backpack to Mainhand. Its rectangle
-- is still there when the span returns, before the display debounce restores
-- saved workspace panels. The bag ticker runs several times in that interval.
local beforeResize = addon.db.savedWorkspacePositions[name]
local openBeforeResize = addon.db.baganatorWorkspacePanels[name]
assert(loadfile("Core/CanvasPanelPlacement.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasCompatibility.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasBackpackState.lua"))("Offhand", addon)
local function no() return false end
addon.CanvasPanelPlacement.InstallSingleScreen(addon.Canvas, {
    IsContextBoundPanel = no, IsForeverEditModeFrame = no, IsForeverProfessionsPanel = no, IsUnsafeForPanelMutation = no,
})
function bag:IsClampedToScreen() return self.clamped end
function bag:SetClampedToScreen(value) self.clamped = value end
function bag:ClearAllPoints() self.recoveryPoint = nil end
function bag:SetPoint(point, parent, relative, dx, dy)
    self.recoveryPoint, self.parent, self.relative, self.dx, self.dy = point, parent, relative, dx, dy
end
function bag:GetPoint() return self.recoveryPoint, self.parent, self.relative, self.dx, self.dy end
function bag:GetNumPoints() return self.recoveryPoint and 1 or 0 end
addon.Canvas:PrepareSingleScreenRecovery({isSpanned = true})
spanned, bag.x, addon._displayGeometryTransitionActive = false, 2000, true
tick()
local singleWindow = {isSpanned = false, topologyStatus = "MISMATCH"}
addon.Canvas:PrepareSingleScreenRecovery(singleWindow)
assert(bag.shown and bag.clamped and bag.recoveryPoint == "BOTTOMRIGHT",
    "single-window recovery must keep an open backpack reachable when its previous clamp was released")
bag.recoveryPoint = "CENTER"
addon.Canvas:PrepareSingleScreenRecovery(singleWindow)
assert(bag.shown and bag.recoveryPoint == "CENTER",
    "a clamped backpack must keep its native placement through subsequent recovery passes")
addon._displayGeometryTransitionActive = false
tick()
spanned, addon._displayGeometryTransitionActive = true, true
tick(); tick()
assert(addon.db.savedWorkspacePositions[name] == beforeResize
    and addon.db.baganatorWorkspacePanels[name] == openBeforeResize,
    "transient Mainhand coordinates during re-span must preserve the open backpack's Offhand position")
addon.Canvas:RestoreWorkspacePosition(bag)
addon._displayGeometryTransitionActive = false
tick()
assert(bag.shown and bag.x == beforeResize.x and bag.y == beforeResize.y and coldOpens == 1,
    "the settled display restore must reposition the still-open backpack without toggling it")

-- VSync followed by another span without reload. Capture sees the restored
-- window's temporary anchor before the generic layout pass has replaced it.
do
    local restore, restores = addon.Canvas.RestoreWorkspacePosition, 0
    function addon.Canvas:RestoreWorkspacePosition(f)
        restores = restores + 1
        restore(self, f)
        f:SetClampedToScreen(false)
        f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", f.x, f.y)
    end
    local function shrink()
        spanned, bag.x, bag.clamped = false, 2000, false
        addon.Canvas:PrepareSingleScreenRecovery(singleWindow)
        assert(bag.recoveryPoint=="BOTTOMRIGHT" and bag.clamped)
        bag.dx, bag.dy = -31.999992370605, 139.99998474121
        tick()
    end
    shrink()
    spanned, combat = true, true
    tick()
    assert(addon.db.savedWorkspacePositions[name] and restores==0,
        "the temporary anchor must preserve the saved bag through lockdown")
    combat = false
    tick(); tick()
    assert(restores==1 and bag.x==beforeResize.x and bag.y==beforeResize.y and coldOpens==1,
        "re-span must retire the recovery anchor without reopening the backpack")
    shrink()
    bag:Hide(); flush()
    spanned = true
    tick()
    assert(not bag.shown and restores==1, "do not reopen a bag closed during recovery")
    bag:Show(); flush(); tick()
    assert(restores==2 and bag.x==beforeResize.x, "first deliberate reopen must reclaim the saved position")
    shrink()
    spanned = true
    bag:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -85, 100)
    tick()
    assert(restores==2 and not addon.db.savedWorkspacePositions[name],
        "a deliberate Mainhand move must supersede the temporary anchor")
    bag.x = beforeResize.x
    tick()
    addon.Canvas.RestoreWorkspacePosition = restore
end

spanned, addon._displayGeometryTransitionActive = false, true
addon.Canvas:PrepareSingleScreenRecovery(singleWindow)
addon._displayGeometryTransitionActive = false
bag:Hide(); flush()
spanned, addon._displayGeometryTransitionActive = true, true
tick(); tracker:ResumeWhenWorkspaceReady(); flush()
addon._displayGeometryTransitionActive = false
tick()
assert(not bag.shown and coldOpens == 1, "closing the backpack in the restored window must survive re-span")
ToggleAllBags = function() end
baganatorLoaded, bagnonLoaded = false, true
local bagnonName = bagnon:GetName()
_G[bagnonName] = bagnon
Bagnon.Overrides, Bagnon.NumBags = {Disabled=parkingParent}, 4
UISpecialFrames = {"TestSpecialWindow", bagnonName}
bagnon:Show()
ContainerFrame3.shown = true
ContainerFrame6 = NativeBag(7, parkingParent)
ContainerFrame6.shown = true
tracker:Discover(false)
tick()
assert(#UISpecialFrames == 1 and not ContainerFrame3.shown and ContainerFrame6.shown,
    "Bagnon protection must remove its inventory entry and close only parked player bags")
targetSelected = true
ToggleGameMenu(); flush()
assert(not targetSelected and bagnon.shown, "first Escape must clear the target with Bagnon open")
bagnon.x = 2000
tick()
assert(UISpecialFrames[2] == bagnonName, "Bagnon must regain Escape registration on Mainhand")
bagnon:Hide()
bagnonLoaded = false

local query = C_AddOns.IsAddOnLoaded
C_AddOns.IsAddOnLoaded = function(addonName) return addonName == "ArkInventory" or query(addonName) end
ArkInventory = {Const={Location={Bag=1}}}
ARKINV_Frame1 = setmetatable({shown=true,x=100,scripts={},ARK_Data={loc_id=1}}, {__index=bag})
function ARKINV_Frame1:GetName() return "ARKINV_Frame1" end
UISpecialFrames = {"TestSpecialWindow", "ARKINV_Frame1"}
tick()
assert(#UISpecialFrames == 1, "ArkInventory's Offhand inventory must leave the Escape list")
targetSelected = true
other.shown = true
ToggleGameMenu(); flush()
assert(not other.shown and targetSelected and ARKINV_Frame1.shown,
    "another open window must retain Escape priority")
ToggleGameMenu(); flush()
assert(not targetSelected and ARKINV_Frame1.shown, "Escape must clear the target with ArkInventory open")
ARKINV_Frame1.x = 2000
tick()
assert(UISpecialFrames[2] == "ARKINV_Frame1", "ArkInventory must regain Escape registration on Mainhand")

ARKINV_Frame1:Hide()
do
    local previousQuery = C_AddOns.IsAddOnLoaded
    C_AddOns.IsAddOnLoaded = function(name) return name == "Bagnaros" or previousQuery(name) end
    local frame = setmetatable({shown=true, x=100, scripts={}}, {__index=bag})
    function frame:GetName() return "BagnarosInventoryFrame" end
    BagnarosInventoryFrame = frame
    frame.controller = {kind="inventory", main=frame}
    UISpecialFrames = {"BagnarosBankFrame", "BagnarosInventoryFrame"}
    tick()
    assert(#UISpecialFrames == 1 and UISpecialFrames[1] == "BagnarosBankFrame",
        "only Bagnaros' verified Offhand inventory leaves the native close list")
    frame.x = 2000
    tick()
    assert(UISpecialFrames[2] == "BagnarosInventoryFrame", "Mainhand restores Bagnaros' native close")
    frame.x, frame.controller.main = 100, nil
    tick()
    assert(#UISpecialFrames == 2, "a name match alone cannot claim the Bagnaros frame")
    BagnarosInventoryFrame, C_AddOns.IsAddOnLoaded = nil, previousQuery
end
local nextName = "BetterBagsNextBackpack"
local nextBag = setmetatable({shown=true,x=100,scripts={}}, {__index=bag})
function nextBag:GetName() return nextName end
_G[nextName], BetterBagsSneakyFrame = nextBag, parkingParent
local cleanups = 0
local vendor = {Bags={Backpack={frame=nextBag}}, backpackShouldClose=false}
function vendor:CloseSpecialWindows(interactingFrame)
    if interactingFrame then return end
    self.backpackShouldClose = true
    cleanups = cleanups + 1
    C_Timer.After(0, function()
        if not self.backpackShouldClose then return end
        self.backpackShouldClose = false
        self.Bags.Backpack.frame:Hide()
    end)
end
LibStub = function() return {GetAddon=function() return vendor end} end
C_AddOns.IsAddOnLoaded = function(addonName) return addonName == "BetterBags" or query(addonName) end
UISpecialFrames = {"TestSpecialWindow", nextName}
ContainerFrame3.shown = true
tick()
assert(#UISpecialFrames == 1 and not ContainerFrame3.shown, "BetterBags owns its parked native backpack")
nativeEscape = function()
    local closed = NativeCloseSpecialWindows()
    vendor:CloseSpecialWindows()
    if closed then return true end
    if targetSelected then targetSelected = false; return true end
end
targetSelected = true
other.shown = true
ToggleGameMenu(); flush()
assert(not other.shown and targetSelected and nextBag.shown and cleanups == 1,
    "Escape must dismiss another registered window first and retain BetterBags")
ToggleGameMenu(); flush()
assert(not targetSelected and nextBag.shown and cleanups == 2,
    "Escape must clear the target and retain BetterBags while letting its other cleanup run")
do
    local previousPanel, previousStack = PlayerSpellsFrame, debugstack
    PlayerSpellsFrame = {Show=function() end, IsShown=function() return true end,
        GetName=function() return "PlayerSpellsFrame" end}
    debugstack = function() return "Blizzard_UIParentPanelManager/Shared/UIParentPanelManager.lua: in function 'ShowUIPanel'" end
    vendor:CloseSpecialWindows()
    ShowUIPanel(PlayerSpellsFrame)
    flush()
    assert(nextBag.shown and not vendor.backpackShouldClose,
        "opening the PlayerSpells center panel must cancel only its queued BetterBags close")
    addon.db.independentWorkspacePanels = false
    vendor:CloseSpecialWindows()
    ShowUIPanel(PlayerSpellsFrame)
    flush()
    assert(not nextBag.shown, "turning independent windows off must leave the native panel close intact")
    addon.db.independentWorkspacePanels = true
    nextBag:Show()
    PlayerSpellsFrame, debugstack = previousPanel, previousStack
end
vendor:CloseSpecialWindows(); flush()
assert(not nextBag.shown and cleanups == 5,
    "a close outside the Escape transaction must still close BetterBags")
nextBag:Show()
nextBag.x = 2000
tick()
assert(UISpecialFrames[2] == nextName, "BetterBags must regain normal Escape handling on Mainhand")
ToggleGameMenu(); flush()
assert(not nextBag.shown, "Escape must close BetterBags on Mainhand")

local smith = setmetatable({shown=true,x=100,scripts={}}, {__index=bag})
function smith:GetName() return "BagSmithFrame" end
BagSmithFrame = smith
local smithView = {frame=smith, isMain=true, Hide=function(self) self.frame:Hide() end}
smith.view = smithView
addon.HUDCompatibility = {GetBagSmithParkingParent=function() return parkingParent end}
addon.API.GetBridgeNamespace("BagSmith").GetParkingParent = function() return parkingParent end
C_AddOns.IsAddOnLoaded = function(addonName) return addonName == "BagSmith" or query(addonName) end
local smithEscape
debugstack = function()
    local stack = "Interface/AddOns/BagSmith/Core/Hooks.lua:139\nin function '" .. (smithEscape or "CloseAllBags") .. "'"
    return smithEscape and stack .. "\nBlizzard_GameMenuEsc/Blizzard_GameMenuEsc.lua" or stack
end
UISpecialFrames = {"TestSpecialWindow", "BagSmithFrame"}
ContainerFrame3.shown = true
tick()
assert(#UISpecialFrames == 1 and not ContainerFrame3.shown,
    "only the protected BagSmith backpack and its parked native bag should leave Escape handling")
nativeEscape = function()
    local closed = NativeCloseSpecialWindows()
    smithEscape = "CloseAllBags"
    smithView:Hide()
    smithEscape = nil
    if closed then return true end
    if targetSelected then targetSelected = false; return true end
end
targetSelected = true
ToggleGameMenu(); flush()
assert(not targetSelected and smith.shown, "Escape must clear the target and keep BagSmith visible")
smithEscape = "GameMenuFrame_Show"
smithView:Hide()
smithEscape = nil
assert(smith.shown, "the centering cleanup while Escape opens the Game Menu must leave BagSmith visible")
smithView:Hide()
assert(not smith.shown, "BagSmith close paths outside Escape must still run")
smith:Show()
smith.x = 2000
tick()
assert(UISpecialFrames[2] == "BagSmithFrame", "BagSmith must regain Escape handling on Mainhand")
ToggleGameMenu(); flush()
assert(not smith.shown, "Escape must close BagSmith on Mainhand")

local elv = setmetatable({shown=true,x=100,scripts={}}, {__index=bag})
function elv:GetName() return "ElvUI_ContainerFrame" end
ElvUIParent, ElvUI_ContainerFrame = {}, elv
function elv:GetParent() return ElvUIParent end
local elvBags = {BagFrame=elv}
function elvBags:CloseAllBags() self.BagFrame:Hide(); ContainerFrame3.shown = false end
function elvBags:ToggleAllBags()
    if ContainerFrame3.shown then self.BagFrame:Show() else self:CloseAllBags() end
end
ElvUI = {{UIParent=ElvUIParent, GetModule=function() return elvBags end}}
C_AddOns.IsAddOnLoaded = function(addonName) return addonName == "ElvUI" or query(addonName) end
UISpecialFrames = {"TestSpecialWindow", "ElvUI_ContainerFrame"}
ContainerFrame3.shown, ContainerFrame3.points, ContainerFrame4.shown = true, 0, true
ContainerFrame3.OnShow = function() end
tick()
assert(#UISpecialFrames == 1 and not ContainerFrame3.shown and ContainerFrame4.shown,
    "ElvUI must leave the Escape list and only its unanchored native containers should close")
nativeEscape = function()
    local closed = NativeCloseSpecialWindows()
    smithEscape = "CloseAllBags"
    elvBags:CloseAllBags()
    smithEscape = nil
    if closed then return true end
    if targetSelected then targetSelected = false; return true end
end
targetSelected = true
ToggleGameMenu(); flush()
assert(not targetSelected and elv.shown, "Escape must clear the target and retain ElvUI on Offhand")
local escapeStack = debugstack
debugstack = function()
    return "Blizzard_UIParentPanelManager/Shared/UIParentPanelManager.lua in function 'ShowUIPanel'\n"
        .. "Blizzard_Settings_Shared/Blizzard_SettingsPanel.lua"
end
elvBags:CloseAllBags()
assert(elv.shown, "opening Blizzard Options must retain the ElvUI backpack on Offhand")
debugstack = escapeStack
ContainerFrame3.shown = true
elvBags:ToggleAllBags()
assert(not elv.shown and not ContainerFrame3.shown,
    "the first explicit toggle must still close ElvUI even when Offhand cleared the native open bit")
ContainerFrame3.shown = true
elvBags:ToggleAllBags()
assert(elv.shown, "the next explicit toggle must reopen ElvUI")
elv.x = 2000
tick()
assert(UISpecialFrames[2] == "ElvUI_ContainerFrame", "ElvUI must regain Escape handling on Mainhand")
ToggleGameMenu(); flush()
assert(not elv.shown, "Escape must close ElvUI on Mainhand")

-- DaylightUI's bag Escape handling lives in the built-in DaylightUI bridge;
-- exercise it here through the same registry and services the game uses.
if not addon.Bridges then assert(loadfile("Core/Bridges.lua"))("Offhand", addon) end
local daylightBridge = {Offhand = addon}
assert(loadfile("Bridges/DaylightUI/Bags.lua"))("Offhand", daylightBridge)
assert(addon.Bridges:Register("DaylightUI", {contract = 1,
    RefreshBags = function(_, services) daylightBridge.Bags.Refresh(services) end,
    GetBagFrames = function() return daylightBridge.Bags.GetFrames() end}))
local daylight = setmetatable({shown=true,x=100,scripts={}}, {__index=bag})
local daylightProxy = setmetatable({shown=true,x=2000,scripts={}}, {__index=bag})
local daylightProxyName = "DaylightUIEscape7"
function daylightProxy:GetName() return daylightProxyName end
function daylightProxy:Hide() self.shown = false; daylight:Hide() end
DaylightUIBag, _G[daylightProxyName] = daylight, daylightProxy
daylight.__duiEsc = daylightProxy
local openClose = {
    hidden=parkingParent,
    GameWindows=function() return {ContainerFrame3} end,
    AnyOpen=function() return ContainerFrame3.shown end,
    CloseGame=function() ContainerFrame3.shown = false end,
}
function openClose.Follow()
    daylight.shown = openClose.held or openClose.AnyOpen()
    daylightProxy.shown = daylight.shown
end
local daylightModule = {enabled=true, ns={window=daylight, OpenClose=openClose}}
DaylightUI = {GetModule=function() return daylightModule end}
C_AddOns.IsAddOnLoaded = function(addonName) return addonName == "DaylightUI_Bags" or query(addonName) end
UISpecialFrames = {"TestSpecialWindow", daylightProxyName}
ContainerFrame3.shown = true
tick()
assert(#UISpecialFrames == 1 and openClose.held and not openClose.AnyOpen(),
    "DaylightUI must remove just its backpack proxy and hold its open Offhand bag")
nativeEscape = function()
    local closed = NativeCloseSpecialWindows()
    openClose.held = nil
    smithEscape = "CloseAllBags"
    openClose.Follow()
    smithEscape = nil
    if closed then return true end
    if targetSelected then targetSelected = false; return true end
end
targetSelected = true
ToggleGameMenu(); flush()
assert(not targetSelected and daylight.shown, "Escape must clear the target and retain DaylightUI on Offhand")
local daylightEscapeStack = debugstack
debugstack = function()
    return "Blizzard_UIParentPanelManager/Shared/UIParentPanelManager.lua in function 'ShowUIPanel'\n"
        .. "Blizzard_Settings_Shared/Blizzard_SettingsPanel.lua"
end
openClose.held = nil
openClose.Follow()
assert(daylight.shown and openClose.held, "opening Blizzard Options must retain DaylightUIBag on Offhand")
debugstack = daylightEscapeStack
openClose.held = nil
openClose.CloseGame()
openClose.Follow()
tick()
assert(not daylight.shown and UISpecialFrames[2] == daylightProxyName,
    "DaylightUI's ordinary toggle must close the held bag and restore its proxy")
ContainerFrame3.shown = true
openClose.Follow()
tick()
assert(daylight.shown and openClose.held, "DaylightUI must reopen on Offhand using its normal toggle")
daylight.x = 2000
tick()
assert(UISpecialFrames[2] == daylightProxyName, "DaylightUI must regain Escape handling on Mainhand")
ToggleGameMenu(); flush()
assert(not daylight.shown, "Escape must close DaylightUI on Mainhand")

local ellesmere = setmetatable({shown=true,x=100,scripts={}}, {__index=bag})
function ellesmere:GetName() return "EUI_MainBagFrame" end
function ellesmere:RefreshInventory() end
EUI_MainBagFrame, EUI_Bags = ellesmere, ellesmere
EllesmereUIDB = {bagsVisible=true}
local sharedProxy = setmetatable({shown=true,scripts={}}, {__index=bag})
function sharedProxy:GetName() return "EllesmereUI_EscapeProxy" end
EllesmereUI_EscapeProxy = sharedProxy
local bank = setmetatable({shown=false,scripts={}}, {__index=bag})
local registered = {[ellesmere]=true,[bank]=true}
local function RefreshEllesmereProxy()
    sharedProxy.shown = (registered[ellesmere] and ellesmere.shown) or bank.shown
end
function sharedProxy:Hide()
    self.shown = false
    if bank.shown then bank:Hide()
    elseif registered[ellesmere] then ellesmere:Hide() end
    RefreshEllesmereProxy()
end
local forgotten, registrations = 0, 0
EllesmereUI = {
    _ModuleNS={EllesmereUIBags={BlizzardBagsParked=true}},
    _ForgetEscapeClose=function(frame)
        forgotten = forgotten + 1
        registered[frame] = nil
        RefreshEllesmereProxy()
    end,
    RegisterEscapeClose=function(frame)
        registrations = registrations + 1
        registered[frame] = true
    end,
}
C_AddOns.IsAddOnLoaded = function(addonName) return addonName == "EllesmereUIBags" or query(addonName) end
UISpecialFrames = {"TestSpecialWindow", "EllesmereUI_EscapeProxy"}
ContainerFrameCombinedBags.shown, ContainerFrame3.shown = true, true
tick(); tick()
assert(not registered[ellesmere] and not sharedProxy.shown and forgotten == 1
    and not ContainerFrameCombinedBags.shown and not ContainerFrame3.shown,
    "only EllesmereUI's Offhand backpack registration and parked native bags should be excluded")
nativeEscape = function()
    if NativeCloseSpecialWindows() then return true end
    if targetSelected then targetSelected = false; return true end
end
targetSelected = true
ToggleGameMenu(); flush()
assert(not targetSelected and ellesmere.shown, "Escape must clear the target and retain EllesmereUI on Offhand")
targetSelected = true
bank.shown = true
RefreshEllesmereProxy()
ToggleGameMenu(); flush()
assert(not bank.shown and targetSelected and ellesmere.shown,
    "EllesmereUI's shared proxy must still close its other windows before clearing the target")
EllesmereUIDB.bagsVisible = false
ellesmere:Hide()
tick()
assert(not registered[ellesmere] and not ellesmere.shown and registrations == 0,
    "an explicit EllesmereUI bag close must stay closed without repeating the vendor hooks")
EllesmereUIDB.bagsVisible = true
ellesmere:Show()
tick()
assert(ellesmere.shown and not registered[ellesmere], "the reopened EllesmereUI backpack must regain protection")
ellesmere.x = 2000
tick(); tick()
assert(registered[ellesmere] and sharedProxy.shown and registrations == 1,
    "moving the EllesmereUI backpack to Mainhand must restore its shared-proxy dismissal once")
ToggleGameMenu(); flush()
assert(not ellesmere.shown, "Escape must close EllesmereUI on Mainhand")

print("PASS: addon bag reload, Escape, explicit close, Baganator, Bagnon and EllesmereUI roots")

