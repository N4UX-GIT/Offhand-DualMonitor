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
    assert(priority and key == "PAD2" and action == "TOGGLEUIFOCUS")
    overrides[owner] = action; overrideWrites = overrideWrites + 1
end
ClearOverrideBindings = function(owner) overrides[owner] = nil end
local closeClick = "CLICK InputFunctionBindingButton_PAD2:LeftButton"
local nativeAction, competingAction = closeClick, nil
local navSet = {name = "SmartNavigationBindings_12"}
local activeBack = {type = "InputFunctionBinding", set = navSet, isActive = true}
SmartNavigation = {navigationBindings = {name = navSet.name}}
GamepadSharedUtility = {InputBindingManager = {activeBindings = {PAD2 = activeBack}}}
GetBindingAction = function(key, overridesEnabled)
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
print("PASS: contextual Gamepad Back without Escape registration or native menu mutation")
