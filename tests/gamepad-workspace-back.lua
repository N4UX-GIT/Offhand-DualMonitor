-- Contextual B must not register with, reorder, or invoke the native Escape
-- dispatcher. A private-list registration regression reached SpellStopCasting
-- in both Gamepad and keyboard mode before the addon callback could run.
local combat, gamepad, reserved = false, true, false
local panels, overrides = {}, {}
local overrideWrites = 0
local function frame()
    local result = { attributes = {}, shown = false }
    function result:GetAttribute(key) return self.attributes[key] end
    function result:SetAttribute(key, value) self.attributes[key] = value end
    function result:ClearBindings() overrides[self] = nil end
    function result:IsShown() return self.shown end
    function result:RegisterEvent() end
    function result:SetScript() end
    return result
end
UIParent = frame()
GameMenuFrame = frame()
GameMenuFrame:SetAttribute("UIPanelLayout-area", "center")
GameMenuFrame.SetAttribute = function() error("native menu metadata must remain untouched") end
UIPanelWindows = { GameMenuFrame = { area = "center" } }
CreateFrame = function() return frame() end
RegisterStateDriver = function(_, state, condition)
    assert(state == "combat" and condition == "[combat] combat; nocombat")
end
InCombatLockdown = function() return combat end
GameMenuEscPriority = { AddOn = 8 }
RegisterGameMenuEscHandler = function() error("addon registration taints the shared Escape list") end
GameMenuFrame_Show = function() error("addon must not enter native Game Menu focus code") end
ToggleGameMenu = function() error("addon must not invoke the protected Escape dispatch") end
SpellStopCasting = function() error("casting must remain under native input ownership") end
SetOverrideBinding = function(owner, priority, key, action)
    assert(priority and key == "PAD2" and (action == "TOGGLEUIFOCUS" or action == "CLICK MerchantFrameCloseButton:LeftButton"))
    overrides[owner] = action; overrideWrites = overrideWrites + 1
end
ClearOverrideBindings = function(owner) overrides[owner] = nil end
local closeClick = "CLICK InputFunctionBindingButton_PAD2:LeftButton"
local nativeAction, competingAction = closeClick, nil
local navSet = {name = "SmartNavigationBindings_12"}
local activeBack = {type = "InputFunctionBinding", set = navSet, isActive = true}
SmartNavigation = {navigationBindings = {name = navSet.name}}
GamepadSharedUtility = {InputBindingManager = {activeBindings = {PAD2 = activeBack}}}
local stickAction = "CLICK InputFunctionBindingButton_PADLSTICK:LeftButton"
C_KeyBindings = {GetBindingContextForAction = function(action)
    assert(action == "TOGGLEUIFOCUS")
    return 9
end}
GetBindingAction = function(key, overridesEnabled, context)
    if key == "PADLSTICK" then
        if overridesEnabled then return stickAction end
        assert(context == 9, "read the controller binding context for the underlying stick assignment")
        return "TOGGLEAUTORUN"
    end
    if key ~= "PAD2" then return "" end
    if not overridesEnabled then return "ACTIONBUTTON2" end
    if competingAction then return competingAction end
    for _, action in pairs(overrides) do return action end
    return nativeAction
end
SaveBindings = function() error("contextual Back must not change saved bindings") end
RunBinding = function() error("addon Lua must not execute protected focus work") end
local focusedPanel, otherPanel = frame(), frame()
focusedPanel.shown, otherPanel.shown = true, true
focusedPanel.GetName = function() return "WorldMapFrame" end
focusedPanel.Show = function() error("must never reopen a workspace panel") end
focusedPanel.Hide = function() error("must never hide a workspace panel") end
otherPanel.Show, otherPanel.Hide = focusedPanel.Show, focusedPanel.Hide
panels = { focusedPanel, otherPanel }
local focusManager = { isUIFocused = true, focusedFrame = focusedPanel }
GamepadMode = { FrameControlsManager = focusManager }
local addon = {
    isForever = true, db = { enabled = true },
    IsBlizzardInputReserved = function() return reserved end,
    Mainhand = {
        IsNativeGamepadInterface = function() return gamepad end,
        GetRect = function() return { isSpanned = true } end,
        GetShownForeverGamepadWorkspacePanels = function() return panels end,
    },
}
assert(loadfile("Core/WorkspaceBehavior.lua"))("Offhand", addon)
local behavior = addon.WorkspaceBehavior
assert(behavior:RefreshGamepadWorkspaceBack())
local owner = behavior.gamepadBackOwner
assert(overrides[owner] == "TOGGLEUIFOCUS",
    "focused workspace Back must dispatch directly to Blizzard's focus binding")
behavior:RefreshGamepadWorkspaceBack()
assert(overrideWrites == 1, "unchanged refresh must be idempotent")
-- Blizzard uses the same physical click button for every group's PAD2
-- function. Only SmartNavigation's own AttemptClose can stand in for Back.
activeBack.set = {name = "PanelAbilityBindings_18"}
behavior:RefreshGamepadWorkspaceBack()
assert(not overrides[owner], "a different native function using the same click must get its key back")
activeBack.set = navSet
-- On Forever the map and combined bags install their own Back binding groups
-- above (or instead of) SmartNavigation. The same click also handles nested UI.
local function footer(panel, name)
    return {parentFrame = panel, isShown = true, bindings = {name = name}}
end
WorldMapFrame = focusedPanel
WorldMapFrame.worldMapFooter = footer(focusedPanel, "WorldMapFooter_40")
WorldMapFrame.questLogFooter = footer(focusedPanel, "QuestLogFooter_41")
WorldMapFrame.questDetailsFooter = footer(focusedPanel, "QuestDetailsFooter_42")
QuestMapFrame = {DetailsFrame = frame()}
local searching, carrying = false, false
QuestScrollFrame = {SearchBox = {HasFocus = function() return searching end}}
CursorHasItem = function() return carrying end
local function expectBack(group, expected, message)
    activeBack.set = {name = group.name}
    behavior:RefreshGamepadWorkspaceBack()
    assert(overrides[owner] == (expected and "TOGGLEUIFOCUS" or nil), message)
end
expectBack(focusedPanel.worldMapFooter.bindings, true, "map footer Back must release workspace focus")
competingAction = closeClick -- Blizzard reinstalled its click when the footer refreshed.
local previousGroup = focusedPanel.worldMapFooter.bindings
focusedPanel.worldMapFooter.bindings = {name = "WorldMapFooter_52"}
expectBack(previousGroup, false, "the previous footer generation must release the override")
expectBack(focusedPanel.worldMapFooter.bindings, true, "the refreshed top-level route must resume")
competingAction = nil
QuestMapFrame.DetailsFrame.shown = true
expectBack(focusedPanel.worldMapFooter.bindings, false, "map Back must first close quest details")
QuestMapFrame.DetailsFrame.shown = false
focusedPanel.worldMapFooter.isShown = false
expectBack(focusedPanel.worldMapFooter.bindings, false, "a stale hidden footer cannot authorize Back")
focusedPanel.worldMapFooter.isShown = true
expectBack(focusedPanel.questDetailsFooter.bindings, false, "details footer must keep its page Back")
expectBack(focusedPanel.questLogFooter.bindings, true, "top-level quest list Back must release focus")
searching = true
expectBack(focusedPanel.questLogFooter.bindings, false, "quest search must retain native Back")
searching = false
ContainerFrameCombinedBags = otherPanel
otherPanel.gamepadFooter = footer(otherPanel, "ContainerFrameCombinedBagsFooter_50")
focusManager.focusedFrame = otherPanel
expectBack(otherPanel.gamepadFooter.bindings, true, "bag footer Back must release workspace focus")
-- A separate Focus button and the keyboard keep-open options are independent
-- of contextual Back. Change persistence without opening another panel.
do
    local savedGetBindingKey = GetBindingKey
    GetBindingKey = function(action, _, context)
        assert(action == "TOGGLEUIFOCUS" and context == 9)
        return "PADBACK"
    end
    for _, panel in ipairs({WorldMapFrame, ContainerFrameCombinedBags}) do
        focusManager.focusedFrame = panel
        local group = (panel.worldMapFooter or panel.gamepadFooter).bindings
        for _, keepOpen in ipairs({false, true}) do
            addon.db.keepMapToggleOpen, addon.db.keepBagToggleOpen = keepOpen, keepOpen
            addon.db.persistentWorkspacePanels = true
            expectBack(group, true, "persistent workspace Back must release focus even with a separate focus key")
            addon.db.persistentWorkspacePanels = false
            expectBack(group, false, "disabling persistence must immediately release the focused panel's Back key")
            assert(GetBindingAction("PAD2", true) == closeClick and behavior:GetGamepadFocusBindingKeys() == "PADBACK",
                "native Back and the assigned Focus key must both be available")
        end
    end
    GetBindingKey = savedGetBindingKey
    addon.db.keepMapToggleOpen, addon.db.keepBagToggleOpen, addon.db.persistentWorkspacePanels = nil, nil, nil
    expectBack(otherPanel.gamepadFooter.bindings, true, "default persistence must resume contextual Back")
end
carrying = true
expectBack(otherPanel.gamepadFooter.bindings, false, "Back must cancel the held item first")
carrying = false
local cursorQuery = CursorHasItem
CursorHasItem = nil
expectBack(otherPanel.gamepadFooter.bindings, false, "unknown cursor state must keep native Back")
CursorHasItem = function() error("restricted query") end
expectBack(otherPanel.gamepadFooter.bindings, false, "an unreadable cursor state must keep native Back")
CursorHasItem = cursorQuery
expectBack({name = "ContainerFrameBagItemSearchBoxFooter_51"}, false, "bag search must keep native Back")
focusManager.focusedFrame = focusedPanel
expectBack(otherPanel.gamepadFooter.bindings, false, "a different panel's footer cannot authorize an override")
activeBack.set = navSet
for _, action in ipairs({"ACTIONBUTTON2", "JUMP", "CLICK UserButton:LeftButton", "", "TOGGLEUIFOCUS"}) do
    nativeAction = action
    behavior:RefreshGamepadWorkspaceBack()
    assert(not overrides[owner], "an effective player or external binding must be left alone: " .. action)
end
nativeAction = closeClick
behavior:RefreshGamepadWorkspaceBack()
competingAction = "ACTIONBUTTON4"
local writesBeforeConflict = overrideWrites
behavior:RefreshGamepadWorkspaceBack()
assert(not overrides[owner] and overrideWrites == writesBeforeConflict,
    "a new higher-priority action must not be overwritten or shadowed by a dormant Offhand binding")
competingAction = nil
GamepadSharedUtility.InputBindingManager.activeBindings.PAD2 = nil
behavior:RefreshGamepadWorkspaceBack()
assert(not overrides[owner], "unknown native routing must leave bindings alone")
GamepadSharedUtility.InputBindingManager.activeBindings.PAD2 = activeBack
behavior:RefreshGamepadWorkspaceBack()
assert(focusedPanel.shown and otherPanel.shown and focusManager.focusedFrame == focusedPanel)
GameMenuFrame.shown = true
behavior:RefreshGamepadWorkspaceBack()
assert(not overrides[owner], "a shown Game Menu must retain native Back")
GameMenuFrame.shown = false
focusManager.isUIFocused = false
behavior:RefreshGamepadWorkspaceBack()
assert(not overrides[owner], "gameplay B must retain its native action")
focusManager.isUIFocused = true
focusManager.focusedFrame = frame()
behavior:RefreshGamepadWorkspaceBack()
assert(not overrides[owner], "Mainhand focus must retain native Back")
focusManager.focusedFrame = focusedPanel
focusedPanel.dismissOnUnfocus = true
behavior:RefreshGamepadWorkspaceBack()
assert(not overrides[owner], "temporary dismissal must retain its native action")
focusedPanel.dismissOnUnfocus = nil
behavior:RefreshGamepadWorkspaceBack()
-- An NPC window on Offhand still needs Blizzard's native close/interaction
-- binding. It must not inherit the persistent-book focus-only Back action.
assert(loadfile("Core/CanvasPanelRegistry.lua"))("Offhand", addon)
local focusedName = "WorldMapFrame"
focusedPanel.GetName = function() return focusedName end
for _, name in ipairs({"MerchantFrame", "QuestFrame", "GossipFrame", "TaxiFrame",
    "FlightMapFrame", "MailFrame", "OpenMailFrame", "AuctionHouseFrame"}) do
    focusedName = name
    behavior:RefreshGamepadWorkspaceBack()
    assert(not overrides[owner], name .. " must retain native interaction Back")
    assert(focusedPanel.shown, "binding policy must never hide interaction windows itself")
end
focusedName = "WorldMapFrame"
behavior:RefreshGamepadWorkspaceBack()
assert(overrides[owner] == "TOGGLEUIFOCUS", "standalone workspace focus policy did not resume")
combat = true
local combatBody = assert(loadstring(owner:GetAttribute("_onstate-combat")))
setfenv(combatBody, { self = owner, newstate = "combat" })
combatBody()
assert(not overrides[owner], "secure combat transition must clear the override")
nativeAction = "ACTIONBUTTON2"
assert(not behavior:RefreshGamepadWorkspaceBack() and GetBindingAction("PAD2", true) == "ACTIONBUTTON2",
    "polling in combat must preserve the restored gameplay binding with a panel still open")
local diagnostics = behavior:GetGamepadWorkspaceBackDiagnostics()
assert(diagnostics:find("PADLSTICK=TOGGLEAUTORUN/" .. stickAction, 1, true))
issecretvalue = function(value) return value == "restricted stick action" end
stickAction = "restricted stick action"
assert(behavior:GetGamepadStickDiagnostics() == "PADLSTICK=TOGGLEAUTORUN/?")
issecretvalue = nil
stickAction = "CLICK InputFunctionBindingButton_PADLSTICK:LeftButton"
assert(diagnostics:find("back:native", 1, true) and diagnostics:find("focus:UI,frame:WorldMapFrame,combat:yes", 1, true)
        and diagnostics:find("PAD2=ACTIONBUTTON2/ACTIONBUTTON2", 1, true),
    "combat diagnostics must show the effective route after the secure clear even before normal polling resumes")
behavior:CaptureGamepadCombatBindings()
combat = false
focusManager.isUIFocused = false
assert(behavior:GetGamepadWorkspaceBackDiagnostics():find("LastCombatEntry=" .. diagnostics, 1, true),
    "opening chat or leaving combat must not erase the captured native routing")
focusManager.isUIFocused = true
behavior:RefreshGamepadWorkspaceBack()
assert(not overrides[owner], "combat exit cannot replace a gameplay binding while focus is still present")
nativeAction = closeClick
combat, gamepad = false, false
assert(not behavior:RefreshGamepadWorkspaceBack() and not overrides[owner],
    "keyboard mode must neither retain Back nor register an Escape callback")
gamepad = true
behavior:RefreshGamepadWorkspaceBack()
addon.Bridges = {HasRole = function(_, role) return role == "hud.controller" end}
assert(not behavior:RefreshGamepadWorkspaceBack() and not overrides[owner],
    "an external controller must own every physical key")
addon.Bridges = nil
behavior:RefreshGamepadWorkspaceBack()
reserved = true
assert(not behavior:RefreshGamepadWorkspaceBack() and not overrides[owner])
reserved, panels = false, {}
assert(not behavior:RefreshGamepadWorkspaceBack() and not overrides[owner])
assert(GameMenuFrame:GetAttribute("UIPanelLayout-area") == "center"
        and UIPanelWindows.GameMenuFrame.area == "center"
        and behavior.HandleGamepadWorkspaceEscape == nil
        and behavior:GetGamepadWorkspaceBackDiagnostics():find("escape:native", 1, true),
    "Escape and Game Menu must remain native after the taint rollback")
-- Merchant close may hand control to a previously passive backpack even
-- when there are no ordinary Offhand destination panels.
local merchant, backpack = frame(), frame()
MerchantFrame = merchant
function merchant:IsProtected() return false end
function merchant:IsForbidden() return false end
local workspace, visible = true, backpack
addon.BagPersistence = { GetVisibleBindingRoot = function() return visible end }
addon.Canvas = { IsFrameOnWorkspace = function(f) return f == backpack and workspace end }
function focusManager:ReturnToPlayerControl(f)
    assert(f == merchant and not combat and f.returnToPlayerControl == nil)
    f.returnToPlayerControl = true
end
function focusManager:DisableReturnToPlayerControl(f)
    assert(f == merchant and not combat and f.returnToPlayerControl == true)
    f.returnToPlayerControl = nil
end
local function observe(shop, ui, bag)
    merchant.shown, focusManager.isUIFocused, visible = shop, ui, bag
    focusManager.focusedFrame = shop and merchant or bag
    focusManager.shownFrames = shop and {merchant, bag} or {bag}
    behavior:RefreshGamepadWorkspaceBack()
    assert(not overrides[owner], "merchant and bag retain their own B bindings")
end
observe(false, false, backpack)
observe(true, true, backpack)
assert(merchant.returnToPlayerControl == true)
observe(false, false, backpack)
assert(merchant.returnToPlayerControl == nil)
observe(true, true, backpack)
assert(merchant.returnToPlayerControl == true)
merchant.returnToPlayerControl = false -- native paging
observe(true, true, backpack)
assert(merchant.returnToPlayerControl == false)
merchant.returnToPlayerControl = nil
observe(false, true, backpack)
observe(true, true, backpack)
assert(merchant.returnToPlayerControl == nil, "do not override deliberate bag focus")
observe(false, false, nil)
observe(true, true, backpack)
assert(merchant.returnToPlayerControl == nil, "leave merchant-opened bags alone")
workspace = false
observe(false, false, backpack)
observe(true, true, backpack)
assert(merchant.returnToPlayerControl == nil, "leave Mainhand bags alone")
workspace = true
observe(false, false, backpack)
observe(true, true, backpack)
focusManager.shownFrames[3] = otherPanel
behavior:RefreshGamepadWorkspaceBack()
assert(merchant.returnToPlayerControl == nil, "another panel cancels return")
do
    local bag = ContainerFrameCombinedBags
    MerchantFrameCloseButton = {IsForbidden=function() return false end, GetParent=function() return merchant end}
    addon.Canvas.IsFrameOnWorkspace = function(f) return f == bag end
    observe(false, false, bag)
    visible = nil
    merchant.shown, focusManager.isUIFocused = true, true
    focusManager.focusedFrame, focusManager.shownFrames = merchant, {bag, merchant}
    behavior:RefreshGamepadWorkspaceBack()
    assert(merchant.returnToPlayerControl and not overrides[owner], "passive stock bag must not claim merchant Back")
    panels, focusManager.focusedFrame = {bag}, bag
    activeBack.set = bag.gamepadFooter.bindings
    behavior:RefreshGamepadWorkspaceBack()
    assert(not merchant.returnToPlayerControl and overrides[owner] == "CLICK MerchantFrameCloseButton:LeftButton")
    carrying = true
    expectBack(bag.gamepadFooter.bindings, false, "held item cancellation wins over merchant close")
    carrying = false
    focusManager.shownFrames[3] = otherPanel
    expectBack(bag.gamepadFooter.bindings, false, "an extra popup must retain its own routing")
    focusManager.shownFrames[3] = nil
    expectBack({name = "BagSearch"}, false, "nested bag controls retain Back")
    behavior:RefreshGamepadWorkspaceBack()
    activeBack.set = bag.gamepadFooter.bindings
    behavior:RefreshGamepadWorkspaceBack()
    assert(overrides[owner] == "CLICK MerchantFrameCloseButton:LeftButton")
    merchant.shown = false
    expectBack(bag.gamepadFooter.bindings, true, "bag-only B must resume after merchant closes")
    panels, addon.Canvas.IsFrameOnWorkspace = {}, function(f) return f == backpack and workspace end
    behavior:RefreshGamepadWorkspaceBack()
end
print("PASS: contextual Gamepad Back and passive backpack merchant return")
