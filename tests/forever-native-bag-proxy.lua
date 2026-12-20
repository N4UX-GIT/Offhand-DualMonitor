-- Forever native bag movement must be provided by an addon-owned sibling
-- without installing any script, hook, or field on the protected bag tree.

local addon = {
    isForever = true,
    modules = {},
    db = {
        enabled = true,
        savedWorkspacePositions = {
            ContainerFrameCombinedBags = {
                x = 120, y = 900,
                canvasWidth = 1440, canvasHeight = 1440,
                canvasLeft = 0, canvasBottom = 0,
            },
        },
        savedMainPositions = {},
        openWorkspacePanels = { ContainerFrameCombinedBags = true },
        nativeBackpackWorkspacePosition = {
            x = 120, y = 900,
            canvasWidth = 1440, canvasHeight = 1440,
            canvasLeft = 0, canvasBottom = 0,
        },
    },
}
local profileSnapshotWrites = 0
addon.ForeverPersistence = {
    SaveWorkspacePosition = function() end,
    ClearPosition = function() end,
    SaveOpenPanels = function() end,
    SaveProfileSnapshot = function(_, incrementRevision)
        assert(incrementRevision == true,
            "panel ownership snapshots must advance the Forever revision")
        profileSnapshotWrites = profileSnapshotWrites + 1
        return true
    end,
}

local metrics = {
    isSpanned = true,
    screenWidth = 4000, screenHeight = 2560,
    workspaceLeft = 0, workspaceRight = 1440,
    workspaceBottom = 0, workspaceTop = 1440,
    workspaceWidth = 1440, workspaceHeight = 1440,
    gameLeft = 1440, gameRight = 4000,
    gameBottom = 0, gameTop = 1440,
}
addon.Viewport = { GetMetrics = function() return metrics end }
InCombatLockdown = function() return false end
local unitCombat = false
UnitAffectingCombat = function(unit) return unit == "player" and unitCombat end

UIParent = {
    GetWidth = function() return 4000 end,
    GetHeight = function() return 2560 end,
    GetEffectiveScale = function() return 1 end,
}

GameMenuFrame = {
    shown = false,
    IsShown = function(self) return self.shown end,
    Show = function(self) self.shown = true end,
    Hide = function(self) self.shown = false end,
}
local mouseFoci = {}
GetMouseFoci = function() return mouseFoci end
local optionFrameOpen = false
IsOptionFrameOpen = function() return optionFrameOpen and 1 or nil end
Settings = {
    OpenToCategory = function()
        ToggleAllBags()
        optionFrameOpen = true
    end,
}
C_SettingsUtil = {
    OpenSettingsPanel = function()
        ToggleAllBags()
        optionFrameOpen = true
    end,
}

hooksecurefunc = function(target, method, callback)
    if type(target) == "string" then
        callback = method
        local original = _G[target]
        _G[target] = function(...)
            local results = { original(...) }
            callback(...)
            return unpack(results)
        end
    else
        local original = target[method]
        target[method] = function(self, ...)
            local results = { original(self, ...) }
            callback(self, ...)
            return unpack(results)
        end
    end
end

local function makeFrame(name, width, height)
    local frame = {
        name = name, width = width or 300, height = height or 500,
        shown = false, points = {}, scripts = {},
        nativeHookCalls = 0, nativeScriptCalls = 0,
        nativeMouseCalls = 0, nativeDragRegistrations = 0,
    }
    function frame:GetName() return self.name end
    function frame:GetWidth() return self.width end
    function frame:GetHeight() return self.height end
    function frame:GetEffectiveScale() return 1 end
    function frame:GetScale() return self.scale or 1 end
    function frame:SetScale(value) self.scale = value end
    function frame:IsShown() return self.shown end
    function frame:Show() self.shown = true end
    function frame:Hide() self.shown = false end
    function frame:ClearAllPoints() self.points = {} end
    function frame:SetPoint(point, relativeTo, relativePoint, x, y)
        self.points[1] = { point, relativeTo, relativePoint, x or 0, y or 0 }
    end
    function frame:GetLeft() return self.points[1] and self.points[1][4] or nil end
    function frame:GetTop() return self.points[1] and self.points[1][5] or nil end
    function frame:GetBottom()
        local top = self:GetTop()
        return top and top - self.height or nil
    end
    function frame:GetNumPoints() return #self.points end
    function frame:GetPoint(index) return unpack(self.points[index or 1] or {}) end
    function frame:SetMovable() self.movableCalls = (self.movableCalls or 0) + 1 end
    function frame:StartMoving() self.startMovingCalls = (self.startMovingCalls or 0) + 1 end
    function frame:StopMovingOrSizing() self.stopMovingCalls = (self.stopMovingCalls or 0) + 1 end
    function frame:HookScript() self.nativeHookCalls = self.nativeHookCalls + 1 end
    function frame:SetScript(name, fn)
        self.nativeScriptCalls = self.nativeScriptCalls + 1
        self.scripts[name] = fn
    end
    function frame:EnableMouse() self.nativeMouseCalls = self.nativeMouseCalls + 1 end
    function frame:RegisterForDrag() self.nativeDragRegistrations = self.nativeDragRegistrations + 1 end
    return frame
end

local created = {}
CreateFrame = function(_, name, parent)
    local frame = makeFrame(name, 100, 24)
    frame.parent = parent
    function frame:SetFrameStrata() end
    function frame:SetFrameLevel() end
    function frame:SetSize(width, height) self.width, self.height = width, height end
    created[#created + 1] = frame
    if name then _G[name] = frame end
    return frame
end

local bag = makeFrame("ContainerFrameCombinedBags", 420, 620)
bag.CloseButton = {}
bag:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 2200, 1100)
bag:Show()
_G.ContainerFrameCombinedBags = bag
CloseAllBags = function() bag:Hide() end
local nativeOpenerDeclinesHiddenLogicalState = false
local nativePanelBlocksBagAPIs = false
ToggleAllBags = function()
    if nativePanelBlocksBagAPIs then
        bag:Hide()
    elseif nativeOpenerDeclinesHiddenLogicalState then
        nativeOpenerDeclinesHiddenLogicalState = false
        bag:Hide()
    else
        CloseAllBags()
    end
end
local onNativeOpen
ToggleBackpack = function()
    if bag:IsShown() then bag:Hide() else
        bag:Show()
        if onNativeOpen then onNativeOpen() end
    end
end
local targetSelected = false
UnitExists = function(unit) assert(unit == "target"); return targetSelected end
local nativeToggleGameMenuCalls = 0
ToggleGameMenu = function()
    nativeToggleGameMenuCalls = nativeToggleGameMenuCalls + 1
    if bag:IsShown() then
        CloseAllBags()
        return
    end
    if targetSelected then targetSelected = false; return end
    if GameMenuFrame:IsShown() then
        GameMenuFrame:Hide()
    else
        GameMenuFrame:Show()
    end
end

assert(loadfile("Core/MainhandGeometry.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasCompatibility.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasFrameState.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasPanelRegistry.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasPersistence.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasBackpackState.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasForeverBags.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasForeverMap.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasChat.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasProfessions.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasPanelMotion.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasMapPresentation.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasPanelLifecycle.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasPanelPlacement.lua"))("Offhand", addon)
assert(loadfile("Core/Canvas.lua"))("Offhand", addon)
assert(loadfile("Core/HUDCompatibility.lua"))("Offhand", addon)
dofile("tests/support/core-bridges.lua").Load(addon, { "Bridges/Bagnon/Bridge.lua" })
assert(addon.Canvas:EnableForeverNativeBagProxy(),
    "Forever bag proxy controller was not created")

local controller = _G.OffhandForeverNativeBagController
assert(controller and controller.parent == UIParent,
    "Forever bag controller must be owned by UIParent")

-- First span has no bag placement history. Blizzard's native bottom-right
-- anchor follows the entire canvas, which need not be a visible display.
local initialDB, initialMetrics = addon.db, metrics
addon.db = { enabled = true }
metrics = {
    isSpanned = true, screenWidth = 6000, screenHeight = 2032,
    gameLeft = 0, gameRight = 3440, gameBottom = 592, gameTop = 2032,
    workspaceLeft = 3440, workspaceRight = 6000,
    workspaceBottom = 0, workspaceTop = 1440,
    workspaceWidth = 2560, workspaceHeight = 1440,
}
ContainerFrameCombinedBags = nil
controller.scripts.OnUpdate(controller, 0.001)
ContainerFrameCombinedBags = bag
bag:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 9000, 9000)
controller.scripts.OnUpdate(controller, 0.001)
assert(bag:GetLeft() >= metrics.workspaceLeft + 12
        and bag:GetLeft() + bag:GetWidth() <= metrics.workspaceRight - 12
        and bag:GetTop() <= metrics.workspaceTop - 12
        and bag:GetBottom() >= metrics.workspaceBottom + 12,
    "first-span combined bags must open visibly without saved positions or window Restore")
assert(not addon.db.nativeBackpackWorkspacePosition,
    "a default opening must not invent a player-saved bag position")

-- Reopening after Blizzard reanchors must use the same visible default.
bag:Hide()
controller.scripts.OnUpdate(controller, 0.001)
bag:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 9000, 9000)
bag:Show()
controller.scripts.OnUpdate(controller, 0.001)
assert(bag:GetLeft() + bag:GetWidth() <= metrics.workspaceRight - 12,
    "unsaved native bag reopen must not require manually moving the bag first")

-- A bottom-right canvas void also exists with Mainhand on the right and the
-- workspace higher on the left. Use the workspace rectangle, not UIParent.
metrics.gameLeft, metrics.gameRight = 2560, 6000
metrics.gameBottom, metrics.gameTop = 592, 2032
metrics.workspaceLeft, metrics.workspaceRight = 0, 2560
metrics.workspaceBottom, metrics.workspaceTop = 592, 2032
controller.scripts.OnUpdate(controller, 0.001)
assert(bag:GetLeft() >= 12 and bag:GetLeft() + bag:GetWidth() <= 2548
        and bag:GetBottom() >= 604,
    "first-span bags must fit a vertically offset left workspace too")

local initialHeight = bag.height
bag.height = 1800
controller.scripts.OnUpdate(controller, 0.001)
assert(bag:GetTop() <= metrics.workspaceTop - 12,
    "an oversized combined bag must retain a reachable title on the visible display")
bag.height = initialHeight

-- Effective scales differ on a real span. Root anchor arguments are local to
-- the bag, while the display rectangles are in UIParent units.
local initialBagScale, initialParentScale = bag.GetEffectiveScale, UIParent.GetEffectiveScale
bag.GetEffectiveScale = function() return 0.75 end
UIParent.GetEffectiveScale = function() return 0.496 end
controller.scripts.OnUpdate(controller, 0.001)
local firstSpanFactor = 0.75 / 0.496
assert(bag:GetLeft() * firstSpanFactor >= metrics.workspaceLeft + 12 - 0.01
        and (bag:GetLeft() + bag:GetWidth()) * firstSpanFactor <= metrics.workspaceRight - 12 + 0.01
        and bag:GetTop() * firstSpanFactor <= metrics.workspaceTop - 12 + 0.01
        and bag:GetBottom() * firstSpanFactor >= metrics.workspaceBottom + 12 - 0.01,
    "first-span default bag placement must convert effective scales exactly once")
bag.GetEffectiveScale, UIParent.GetEffectiveScale = initialBagScale, initialParentScale

-- The same default works for the individual backpack presentation.
ContainerFrameCombinedBags, ContainerFrame1 = nil, makeFrame("ContainerFrame1", 178, 300)
ContainerFrame1:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 9000, 9000)
ContainerFrame1:Show()
controller.scripts.OnUpdate(controller, 0.001)
assert(ContainerFrame1:GetLeft() >= metrics.workspaceLeft + 12
        and ContainerFrame1:GetLeft() + ContainerFrame1:GetWidth() <= metrics.workspaceRight - 12
        and ContainerFrame1:GetBottom() >= metrics.workspaceBottom + 12,
    "individual Blizzard backpack must also open visibly on its first span")
do
    local oldManager, oldParent = ContainerFrameSettingsManager, ContainerFrameContainer
    ContainerFrameSettingsManager = { IsUsingCombinedBags = function() return false end }
    ContainerFrameContainer = {}
    ContainerFrame2 = makeFrame("ContainerFrame2", 178, 140)
    function ContainerFrame2:IsForbidden() return false end
    function ContainerFrame2:IsProtected() return false end
    function ContainerFrame2:IsAnchoringRestricted() return false end
    function ContainerFrame2:GetParent() return ContainerFrameContainer end
    function ContainerFrame2:GetID() return 1 end
    ContainerFrame2:Show()
    ContainerFrame1:Hide()
    ContainerFrame2:SetPoint("BOTTOMRIGHT", ContainerFrameContainer, "BOTTOMRIGHT", 9000, 0)
    controller.scripts.OnUpdate(controller, 0.001)
    assert(ContainerFrame2:GetLeft() >= metrics.workspaceLeft
        and ContainerFrame2:GetLeft() + ContainerFrame2:GetWidth() <= metrics.workspaceRight
        and ContainerFrame2:GetBottom() >= metrics.workspaceBottom,
        "closing the backpack must keep the surviving satchel inside the workspace")
    ContainerFrame2, ContainerFrameSettingsManager, ContainerFrameContainer = nil, oldManager, oldParent
end
ContainerFrame1, ContainerFrameCombinedBags = nil, bag

local function AssertDefaultYield(label)
    bag:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 9000, 9000)
    controller.scripts.OnUpdate(controller, 0.001)
    assert(bag:GetLeft() == 9000 and bag:GetTop() == 9000,
        "first-span placement must yield during " .. label)
end
addon.db.enabled = false
AssertDefaultYield("disabled addon")
addon.db.enabled = true
metrics.isSpanned = false
AssertDefaultYield("single-screen layout")
metrics.isSpanned = true
InCombatLockdown = function() return true end
AssertDefaultYield("combat")
InCombatLockdown = function() return false end
Bagnon = {}
AssertDefaultYield("replacement bag ownership")
Bagnon = nil
addon.Mainhand = {IsNativeGamepadInterface = function() return true end}
AssertDefaultYield("native Gamepad ownership")
addon.Mainhand = nil
addon.db, metrics = initialDB, initialMetrics
controller.scripts.OnUpdate(controller, 0.11)

assert(bag.nativeHookCalls == 0 and bag.nativeScriptCalls == 0
        and bag.nativeMouseCalls == 0 and bag.nativeDragRegistrations == 0,
    "proxy setup must not install input or scripts on the native bag")
local restored = bag.points[1]
assert(restored and restored[1] == "TOPLEFT" and restored[2] == UIParent
        and math.abs(restored[4] - 120) < 0.01 and math.abs(restored[5] - 900) < 0.01,
    "proxy controller did not restore the saved native bag root position")

unitCombat = true
local gatherOK, gatherWhy, gatherMoved = addon.Canvas:GatherSafeUIToMainhand()
assert(not gatherOK and gatherWhy == "combat" and gatherMoved == 0,
    "Canvas recovery ignored player combat while lockdown state lagged")
unitCombat = false

-- Recovery must transfer both the visible native bag and its persistence
-- ownership to Mainhand. A raw SetPoint without this cleanup appears to work
-- until the bag is reopened, when the proxy restores the stale workspace
-- snapshot.
gatherOK, gatherWhy, gatherMoved = addon.Canvas:GatherSafeUIToMainhand()
assert(gatherOK and not gatherWhy and gatherMoved == 1,
    "Mainhand recovery did not count the tracked native bag")
assert(profileSnapshotWrites == 1,
    "Mainhand recovery must commit its ownership transfer before a reload")
assert(addon.db.savedWorkspacePositions.ContainerFrameCombinedBags == nil
        and addon.db.nativeBackpackWorkspacePosition == nil,
    "Mainhand recovery left native bag workspace ownership behind")
assert(addon.db.savedMainPositions.ContainerFrameCombinedBags
        and addon.db.savedMainPositions.ContainerFrameCombinedBags.x >= metrics.gameLeft,
    "Mainhand recovery did not persist the native bag's recovered position")
bag:Hide()
bag:Show()
controller.scripts.OnUpdate(controller, 0.11)
assert(bag:GetLeft() >= metrics.gameLeft,
    "reopened native bag returned to its retired workspace position")

-- Forever can mark ordinary UIPanels protected. The recovery button is a
-- hardware action, so known UIPanels may move while Edit Mode/HUD frames stay
-- excluded by Canvas' stricter ownership checks.
local character = makeFrame("CharacterFrame", 430, 600)
character:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 200, 1000)
character:Show()
function character:IsProtected() return true end
local map = makeFrame("WorldMapFrame", 700, 500)
map:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 500, 1100)
map:Show()
function map:IsProtected() return true end
_G.CharacterFrame, _G.WorldMapFrame = character, map
local forbidden = makeFrame("ForbiddenPanel", 300, 300)
function forbidden:IsForbidden() error("forbidden object") end
_G.ForbiddenPanel = forbidden
UIPanelWindows = { CharacterFrame = {}, WorldMapFrame = {}, ForbiddenPanel = {} }
addon.db.savedWorkspacePositions.CharacterFrame = { x = 200, y = 1000 }
addon.db.savedWorkspacePositions.WorldMapFrame = { x = 500, y = 1100 }
addon.db.openWorkspacePanels.CharacterFrame = true
addon.db.openWorkspacePanels.WorldMapFrame = true

local gatherSkipped
gatherOK, gatherWhy, gatherMoved, gatherSkipped = addon.Canvas:GatherSafeUIToMainhand()
assert(gatherOK and not gatherWhy and gatherMoved == 2 and gatherSkipped == 1,
    "Mainhand recovery did not move and count protected ordinary UIPanels")
assert(profileSnapshotWrites == 2,
    "ordinary UIPanel recovery must commit the complete ownership snapshot")
assert(addon.db.savedWorkspacePositions.CharacterFrame == nil
        and addon.db.savedWorkspacePositions.WorldMapFrame == nil,
    "Mainhand recovery retained ordinary UIPanel workspace ownership")
assert(character:GetLeft() >= metrics.gameLeft and map:GetLeft() >= metrics.gameLeft,
    "Mainhand recovery did not place ordinary UIPanels inside the game viewport")
character:Hide()
character:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 200, 1000)
character:Show()
addon.Canvas:RestoreWorkspacePosition(character)
assert(character:GetLeft() >= metrics.gameLeft,
    "reopened Character frame returned to its retired workspace position")

-- Restore the workspace fixture for the proxy drag lifecycle checks below.
local workspaceBagPosition = {
    x = 120, y = 900,
    canvasWidth = 1440, canvasHeight = 1440,
    canvasLeft = 0, canvasBottom = 0,
}
addon.db.savedWorkspacePositions.ContainerFrameCombinedBags = workspaceBagPosition
addon.db.savedMainPositions.ContainerFrameCombinedBags = nil
addon.db.openWorkspacePanels.ContainerFrameCombinedBags = true
addon.db.nativeBackpackWorkspacePosition = workspaceBagPosition
addon.db.nativeBackpackWorkspaceOpen = true
bag:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 120, 900)

local handle
for _, frame in ipairs(created) do
    if frame ~= controller and frame.parent == UIParent and frame.scripts.OnDragStart then
        handle = frame
        break
    end
end
assert(handle and handle.scripts.OnDragStart and handle.scripts.OnDragStop,
    "Forever bag proxy must expose a UIParent-owned drag grip")
local snapshotsBeforeBagDrag = profileSnapshotWrites
handle.scripts.OnDragStart(handle)
assert(bag.startMovingCalls == 1 and bag.movableCalls == 1,
    "hardware drag did not start native root movement")
bag:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 260, 880)
handle.scripts.OnDragStop(handle)
assert(bag.stopMovingCalls == 1,
    "hardware drag did not stop native root movement")
assert(profileSnapshotWrites == snapshotsBeforeBagDrag + 1,
    "workspace bag drop must refresh the complete Forever snapshot")
local saved = addon.db.savedWorkspacePositions.ContainerFrameCombinedBags
assert(saved and math.abs(saved.x - 260) < 0.01 and math.abs(saved.y - 880) < 0.01,
    "proxy drag did not persist the new workspace position")

-- The adapter must also retire the shared workspace snapshot when the player
-- drags the bag back across the seam. Otherwise the observer immediately
-- reapplies the old Offhand anchor and makes the bag appear impossible to
-- return to Mainhand.
snapshotsBeforeBagDrag = profileSnapshotWrites
handle.scripts.OnDragStart(handle)
bag:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 1900, 1100)
handle.scripts.OnDragStop(handle)
assert(addon.db.savedWorkspacePositions.ContainerFrameCombinedBags == nil
        and addon.db.nativeBackpackWorkspacePosition == nil,
    "Mainhand drop must retire the backpack-family workspace snapshot")
assert(profileSnapshotWrites == snapshotsBeforeBagDrag + 1,
    "Mainhand bag drop must refresh the complete Forever snapshot")
local mainSaved = addon.db.savedMainPositions.ContainerFrameCombinedBags
assert(mainSaved and mainSaved.x >= metrics.gameLeft,
    "Mainhand drop must persist a Mainhand position")
controller.scripts.OnUpdate(controller, 0.11)
assert(bag:GetLeft() >= metrics.gameLeft,
    "proxy observer must not pull a Mainhand bag back to the workspace")
do
    local setOpen = addon.Canvas.SetWorkspacePanelOpen
    addon.Canvas.SetWorkspacePanelOpen = function() error("steady Mainhand bag re-saved open intent") end
    for i = 1, 60 do controller.scripts.OnUpdate(controller, 1/60) end
    addon.Canvas.SetWorkspacePanelOpen = setOpen
end

-- Move the bag back to Offhand, then verify the independent workspace contract:
-- Escape and system-panel cleanup preserve the open bag, while B and the native
-- close button remain explicit closers.
snapshotsBeforeBagDrag = profileSnapshotWrites
handle.scripts.OnDragStart(handle)
bag:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 240, 860)
handle.scripts.OnDragStop(handle)
assert(profileSnapshotWrites == snapshotsBeforeBagDrag + 1,
    "returning the bag to Offhand must commit workspace ownership immediately")
local nativeOpenCalls = 0
OpenAllBags = function()
    nativeOpenCalls = nativeOpenCalls + 1
    if nativePanelBlocksBagAPIs then return end
    if nativeOpenerDeclinesHiddenLogicalState then return end
    bag:Show()
end
ToggleGameMenu()
assert(not bag:IsShown() and not GameMenuFrame:IsShown(),
    "Forever's native first Escape should be consumed by the open bag")
controller.scripts.OnUpdate(controller, 0.001)
assert(nativeOpenCalls > 0 and bag:IsShown() and GameMenuFrame:IsShown(),
    "Offhand must restore a tracked workspace bag after Escape")
assert(nativeToggleGameMenuCalls == 1,
    "bag observation must not re-enter protected ToggleGameMenu")

ToggleGameMenu()
controller.scripts.OnUpdate(controller, 0.001)
assert(not GameMenuFrame:IsShown() and bag:IsShown(),
    "second Escape must close the Game Menu while preserving the workspace bag")
assert(nativeToggleGameMenuCalls == 2,
    "bag observation must not add Game Menu toggles")

-- A selected target must remain reachable through Blizzard's Escape order.
local targetEscapePosition = addon.db.nativeBackpackWorkspacePosition
local targetEscapeOpens = nativeOpenCalls
targetSelected = true
ToggleGameMenu()
controller.scripts.OnUpdate(controller, 0.001)
assert(not bag:IsShown() and not GameMenuFrame:IsShown()
        and addon.db.nativeBackpackWorkspaceOpen == nil,
    "targeted Escape must respect the native bag close instead of cycling the menu")
assert(nativeOpenCalls == targetEscapeOpens and targetSelected,
    "targeted Escape must not reopen bags or clear the target from addon code")
assert(addon.db.nativeBackpackWorkspacePosition == targetEscapePosition,
    "native Escape dismissal must preserve saved bag placement")
ToggleGameMenu()
controller.scripts.OnUpdate(controller, 0.001)
assert(not targetSelected and not GameMenuFrame:IsShown() and not bag:IsShown(),
    "the next native Escape must be able to clear the selected target")
OpenAllBags()
controller.scripts.OnUpdate(controller, 0.001)
assert(bag:IsShown(), "player-driven reopening must retain saved workspace placement")

-- Missing or unreadable target state must yield rather than invent focus.
local unitExistsBefore = UnitExists
for _,query in ipairs({false, function() error("restricted target query") end}) do
    UnitExists = query or nil
    ToggleGameMenu()
    controller.scripts.OnUpdate(controller, 0.001)
    assert(not bag:IsShown() and not GameMenuFrame:IsShown(),
        "unknown target state must leave native Escape dismissal intact")
    UnitExists = unitExistsBefore
    OpenAllBags()
    controller.scripts.OnUpdate(controller, 0.001)
end

-- Native Gamepad UI owns both bag visibility and Game Menu focus. Its Escape
-- result must stand, while the saved position and workspace-open intent remain
-- available for a later player-driven open.
local gamepadUI = true
addon.IsGamepadUIEnabled = function() return gamepadUI end
local opensBeforeGamepadEscape = nativeOpenCalls
ToggleGameMenu()
controller.scripts.OnUpdate(controller, 0.001)
controller.scripts.OnUpdate(controller, 0.001)
assert(nativeOpenCalls == opensBeforeGamepadEscape and not bag:IsShown()
        and not GameMenuFrame:IsShown(),
    "Gamepad UI Escape must not reopen bags or toggle the Game Menu from addon code")
local trackedBefore = addon.db.nativeBackpackWorkspaceOpen
addon.db.nativeBackpackWorkspaceOpen = true
assert(addon.Canvas:RestoreTrackedWorkspaceBag() == false
        and nativeOpenCalls == opensBeforeGamepadEscape and not bag:IsShown()
        and addon.db.nativeBackpackWorkspaceOpen == true,
    "Gamepad UI must not restore a tracked bag from addon code or forget it")
addon.db.nativeBackpackWorkspaceOpen = trackedBefore
gamepadUI = false
OpenAllBags()
controller.scripts.OnUpdate(controller, 0.001)
assert(bag:IsShown() and math.abs(bag:GetLeft() - 240) < 0.01,
    "a player-opened bag must return to its saved workspace position")
nativeOpenCalls = opensBeforeGamepadEscape

-- Some Forever builds complete the second Escape natively: both the menu and
-- bag are hidden before the observer runs. That dismissal must restore the bag
-- without starting the three-second system-panel navigation grace period.
GameMenuFrame:Show()
bag:Show()
controller.scripts.OnUpdate(controller, 0.001)
GameMenuFrame:Hide()
bag:Hide()
addon.Canvas._foreverNativeBagCloseObserved = true
addon.Canvas._foreverNativeGameMenuToggleObserved = true
controller.scripts.OnUpdate(controller, 0.001)
assert(bag:IsShown() and not GameMenuFrame:IsShown(),
    "native second Escape must restore the bag while dismissing the Game Menu")
ToggleBackpack()
controller.scripts.OnUpdate(controller, 0.001)
assert(not bag:IsShown(),
    "the ToggleBackpack B binding must respond immediately after Game Menu dismissal")
ToggleBackpack()
controller.scripts.OnUpdate(controller, 0.001)
assert(bag:IsShown(),
    "the ToggleBackpack B binding must reopen immediately after Game Menu dismissal")
-- No time-based grace may remain after the Escape transaction. Even an
-- otherwise unclassified native hide on the following update must be accepted
-- instead of being reopened for three seconds.
bag:Hide()
controller.scripts.OnUpdate(controller, 0.001)
assert(not bag:IsShown(),
    "no post-Game-Menu timer may override a subsequent native bag close")
bag:Show()
controller.scripts.OnUpdate(controller, 0.001)

-- Native Chat Settings closes the workspace backpack during ShowUIPanel.
-- Preserve open intent through that navigation without borrowing its frame
-- scripts, and retain a later explicit B close while the dialog remains open.
ChatConfigFrame = makeFrame("ChatConfigFrame", 745, 605)
ChatConfigFrame:Show()
local chatConfigHooks = ChatConfigFrame.nativeHookCalls
bag:Hide()
controller.scripts.OnUpdate(controller, 0.001)
assert(bag:IsShown() and addon.db.nativeBackpackWorkspaceOpen == true,
    "Chat Settings must restore the tracked workspace backpack")
assert(ChatConfigFrame.nativeHookCalls == chatConfigHooks,
    "bag preservation must not install Chat Settings scripts")
ToggleAllBags()
controller.scripts.OnUpdate(controller, 0.001)
assert(not bag:IsShown() and addon.db.nativeBackpackWorkspaceOpen == nil,
    "explicit B close must win while Chat Settings remains open")
ChatConfigFrame:Hide()
controller.scripts.OnUpdate(controller, 0.001)
assert(not bag:IsShown(), "closing Chat Settings must not undo an explicit B close")
bag:Show()
controller.scripts.OnUpdate(controller, 0.001)

-- System panels may temporarily hide the bag, but the tracked workspace-open
-- intent must survive and recovery must use Blizzard's bag APIs.
SettingsPanel = makeFrame("SettingsPanel", 900, 700)
SettingsPanel:SetPoint("CENTER", UIParent, "CENTER", 0, 500)
SettingsPanel:Show()
local settingsNativeHooks = SettingsPanel.nativeHookCalls
addon.Mainhand = { IsNativeGamepadInterface = function() return true end }
Settings:OpenToCategory()
addon.Mainhand = nil
local settingsPoint = SettingsPanel.points[1]
assert(settingsPoint and settingsPoint[1] == "CENTER" and settingsPoint[2] == UIParent
        and settingsPoint[3] == "CENTER"
        and math.abs(settingsPoint[4] - 720) < 0.01
        and math.abs(settingsPoint[5] + 560) < 0.01,
    "native gamepad Settings must be centered on Mainhand through the external opening observer")
assert(SettingsPanel.nativeHookCalls == settingsNativeHooks
        and SettingsPanel._OffhandMainhandHooked == nil,
    "native gamepad Settings recovery must not hook or annotate the Blizzard frame")
-- Forever 71427 reports that bags cannot open during Settings and
-- sometimes while returning to the Game Menu. Both repair paths must wait.
do
    local before = addon.Canvas.nativeBagRestoreRequests
    local opens = nativeOpenCalls
    local toggles, oldToggle = 0, ToggleAllBags
    ToggleAllBags = function() toggles = toggles + 1 end
    ContainerFrame_AllowedToOpenBags = function() return false end
    bag:Hide()
    assert(not addon.Canvas:RestoreTrackedWorkspaceBag())
    for i=1,10 do controller.scripts.OnUpdate(controller, 1/60) end
    assert(addon.Canvas.nativeBagRestoreRequests == before and nativeOpenCalls == opens
        and toggles == 0 and addon.db.nativeBackpackWorkspaceOpen,
        "a blocked panel must preserve intent without attempting opens or toggles")
    ContainerFrame_AllowedToOpenBags = function() error("unreadable") end
    assert(not addon.Canvas:RestoreTrackedWorkspaceBag() and nativeOpenCalls == opens)
    ContainerFrame_AllowedToOpenBags = function() return true end
    SettingsPanel:Hide()
    controller.scripts.OnUpdate(controller, 1/60)
    assert(bag:IsShown() and addon.Canvas.nativeBagRestoreRequests == before+1,
        "panel exit must recover once permission returns")
    ContainerFrame_AllowedToOpenBags, ToggleAllBags = nil, oldToggle
    SettingsPanel:Show()
end
nativeOpenerDeclinesHiddenLogicalState = true
bag:Hide()
controller.scripts.OnUpdate(controller, 0.001)
assert(bag:IsShown(),
    "Settings transition must restore the tracked workspace bag")
SettingsPanel:Hide()

AddonList = makeFrame("AddonList", 500, 600)
-- A failed system-panel restoration can leave a request across frames.
-- Change ownership or intent before the next update, while the panel stays up.
do
    local function poll() controller.scripts.OnUpdate(controller, 1/60) end
    local function retry(change)
        local db = addon.db
        local custom = addon.HasCustomBagAddon
        local before = addon.Canvas.nativeBagRestoreRequests or 0
        if change == "both" then ContainerFrame1 = makeFrame("ContainerFrame1") end
        AddonList:Show()
        nativePanelBlocksBagAPIs = true
        bag:Hide()
        poll()
        local first = addon.Canvas.nativeBagRestoreRequests - before
        assert(first == 1, change .. " expected one attempt per update, got " .. first)
        nativePanelBlocksBagAPIs = false
        if change == "withdraw" then addon.Canvas:SetWorkspacePanelOpen(bag, false)
        elseif change == "profile" then
            addon.db = {}
            for key,value in pairs(db) do addon.db[key] = value end
            addon.db.openWorkspacePanels = {ContainerFrameCombinedBags=true}
            addon.Canvas._foreverNativeBagExplicitCloseObserved = true
        elseif change == "gamepad" then
            addon.Mainhand = {IsNativeGamepadInterface=function() return true end}
        elseif change == "logout" then addon._loggingOut = true
        elseif change == "unspan" then metrics.isSpanned = false
        elseif change == "provider" then addon.HasCustomBagAddon = function() return true end
        end
        poll()
        if change == "both" then
            assert(bag:IsShown() and addon.Canvas.nativeBagRestoreRequests == before + 2)
        else
            assert(addon.Canvas.nativeBagRestoreRequests == before + 1, change .. " replayed stale bag request")
            if change == "profile" then
                assert(addon.db.nativeBackpackWorkspaceOpen, "old retry cleared the new profile")
            end
            if change == "gamepad" then addon.Mainhand = nil end
            addon._loggingOut, metrics.isSpanned, addon.HasCustomBagAddon = nil, true, custom
            poll()
            assert(not bag:IsShown(), change .. " left a stale retry queued")
        end
        ContainerFrame1, addon.db = nil, db
        bag:Show()
        AddonList:Hide()
        poll()
    end
    for _, change in ipairs({"withdraw", "profile", "logout", "unspan", "provider", "gamepad", "both"}) do
        retry(change)
    end
end

AddonList:Show()
nativePanelBlocksBagAPIs = true
bag:Hide()
controller.scripts.OnUpdate(controller, 0.001)
assert(not bag:IsShown() and addon.db.nativeBackpackWorkspaceOpen == true,
    "a modal API rejection must retain the workspace-open intent without showing a shell")
for i = 1, 12 do controller.scripts.OnUpdate(controller, 1/60) end
local exhaustedCalls = nativeOpenCalls
for i = 1, 60 do controller.scripts.OnUpdate(controller, 1/60) end
assert(nativeOpenCalls == exhaustedCalls and addon.db.nativeBackpackWorkspaceOpen,
    "a blocked modal must exhaust its retry budget and retain the open intent")
nativePanelBlocksBagAPIs = false
AddonList:Hide()

EditModeManagerFrame = makeFrame("EditModeManagerFrame", 600, 300)
EditModeManagerFrame:Show()
bag:Hide()
controller.scripts.OnUpdate(controller, 0.001)
assert(bag:IsShown(),
    "Edit Mode transition must restore the tracked workspace bag through Blizzard's API")

ProfessionsBookFrame = makeFrame("ProfessionsBookFrame", 700, 800)
UIPanelWindows.ProfessionsBookFrame = { area = "left", pushable = 0 }
ProfessionsBookFrame:Show()
controller.scripts.OnUpdate(controller, 0.001)
bag:Hide()
controller.scripts.OnUpdate(controller, 0.001)
assert(bag:IsShown() and addon.db.nativeBackpackWorkspaceOpen == true,
    "opening Professions must preserve and restore the tracked workspace bag")
ProfessionsBookFrame:Hide()
bag:Hide()
controller.scripts.OnUpdate(controller, 0.001)
assert(bag:IsShown() and addon.db.nativeBackpackWorkspaceOpen == true,
    "closing Professions must preserve and restore the tracked workspace bag")

nativeOpenerDeclinesHiddenLogicalState = false
ToggleAllBags = function()
    -- Forever may toggle the root directly without calling CloseAllBags.
    if bag:IsShown() then bag:Hide() else bag:Show() end
end
addon.Canvas._foreverNativeToggleAllBagsObserved = nil
addon.Canvas:EnableForeverNativeBagProxy()
EditModeManagerFrame:Hide()
ToggleAllBags()
controller.scripts.OnUpdate(controller, 0.001)
assert(not bag:IsShown(),
    "explicit B close must remain closed without workspace restoration")

ToggleAllBags()
controller.scripts.OnUpdate(controller, 0.001)
assert(bag:IsShown(),
    "B must remain able to reopen the native bag")

ToggleAllBags()
controller.scripts.OnUpdate(controller, 0.001)
assert(not bag:IsShown(),
    "a second explicit B close must remain closed")

-- Teardown preserves a shown bag, but an already-observed explicit close wins.
do
    local oldShown, oldSecret = bag.IsShown, issecretvalue
    local marker = {}
    issecretvalue = function(value) return rawequal(value,marker) end
    bag.IsShown = function() return marker end
    addon.Canvas._foreverNativeBagExplicitCloseObserved = nil
    addon.db.openWorkspacePanels = {ContainerFrame1=true}
    addon.db.nativeBackpackWorkspaceOpen = true
    addon.Canvas:FinalizeForeverNativeBagStateForTransition()
    assert(addon.db.openWorkspacePanels.ContainerFrame1 and not addon.db.openWorkspacePanels.ContainerFrameCombinedBags
        and addon.db.nativeBackpackWorkspaceOpen, "unknown native root must preserve prior backpack intent")
    addon.Canvas._foreverNativeBagExplicitCloseObserved = true
    addon.Canvas:FinalizeForeverNativeBagStateForTransition()
    assert(not addon.db.openWorkspacePanels.ContainerFrame1 and not addon.db.nativeBackpackWorkspaceOpen,
        "explicit player close must remain authoritative when visibility is unavailable")
    bag.IsShown, issecretvalue = oldShown, oldSecret
end
bag:Show()
controller.scripts.OnUpdate(controller, 0.001)
assert(addon.Canvas:FinalizeForeverNativeBagStateForTransition(),
    "teardown must reconcile Forever bag-open state")
assert(addon.db.nativeBackpackWorkspaceOpen == true
        and addon.db.openWorkspacePanels.ContainerFrameCombinedBags == true,
    "shown native backpack must remain tracked for reload restoration")

bag:Show()
controller.scripts.OnUpdate(controller, 0.001)
ToggleAllBags()
assert(addon.Canvas:FinalizeForeverNativeBagStateForTransition(),
    "explicit close must be reconciled at teardown")
assert(addon.db.nativeBackpackWorkspaceOpen == nil
        and addon.db.openWorkspacePanels.ContainerFrameCombinedBags == nil,
    "explicitly closed native backpack must remain closed after reload")

bag:Show()
controller.scripts.OnUpdate(controller, 0.001)
mouseFoci = { bag.CloseButton }
CloseAllBags()
controller.scripts.OnUpdate(controller, 0.001)
mouseFoci = {}
assert(not bag:IsShown(),
    "native close-button click must close without workspace restoration")

-- Native X hides the root before the close post-hook, clearing GetMouseFoci.
-- The still-valid button hit rectangle identifies that same explicit close.
bag:Show()
controller.scripts.OnUpdate(controller, 0.001)
bag.CloseButton.IsForbidden = function() return false end
bag.CloseButton.IsMouseOver = function() return true end
CloseAllBags()
controller.scripts.OnUpdate(controller, 0.001)
assert(not bag:IsShown() and addon.db.nativeBackpackWorkspaceOpen == nil,
    "native X must stay closed when hiding the root clears mouse focus")
bag.CloseButton.IsMouseOver = function() error("restricted hit test") end
bag:Show()
controller.scripts.OnUpdate(controller, 0.001)
CloseAllBags()
controller.scripts.OnUpdate(controller, 0.001)
assert(bag:IsShown(), "an unavailable hit test must retain navigation recovery")
bag.CloseButton.IsMouseOver = nil

-- A normal bag opening starts at Blizzard's bottom-right anchor. The observer
-- runs every rendered frame so the saved root is corrected before that native
-- position can be painted.
bag:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 2200, 700)
bag:Show()
controller.scripts.OnUpdate(controller, 0.001)
assert(math.abs(bag:GetLeft() - 240) < 0.01,
    "first observer frame must remove the default-anchor opening flash")
assert(rawget(bag, "_OffhandDragging") == nil
        and rawget(bag, "_OffhandMovable") == nil
        and rawget(bag, "_OffhandHandle") == nil,
    "proxy adapter must not store Offhand bookkeeping on the native bag")

-- Settled proxy geometry must not generate layout writes on every render frame.
local proxyWrites=0
local originalClear,originalPoint,originalSize=handle.ClearAllPoints,handle.SetPoint,handle.SetSize
handle.ClearAllPoints=function(...) proxyWrites=proxyWrites+1;return originalClear(...) end
handle.SetPoint=function(...) proxyWrites=proxyWrites+1;return originalPoint(...) end
handle.SetSize=function(...) proxyWrites=proxyWrites+1;return originalSize(...) end
for _=1,600 do controller.scripts.OnUpdate(controller,1/60) end
assert(proxyWrites==0,'settled native-bag proxy must not rewrite layout every frame')

handle.scripts.OnDragStart(handle)
bag:SetPoint('TOPLEFT',UIParent,'BOTTOMLEFT',300,850)
controller.scripts.OnUpdate(controller,0.001)
assert(proxyWrites==2 and math.abs(handle:GetLeft()-344)<0.001,
    'dragging must move the proxy immediately without rewriting unchanged size')
handle.scripts.OnDragStop(handle)
controller.scripts.OnUpdate(controller,0.001)
proxyWrites=0
bag.width=bag.width+40
controller.scripts.OnUpdate(controller,0.001)
assert(proxyWrites==1 and math.abs(handle:GetWidth()-(bag:GetWidth()-96))<0.001,
    'bag resize must immediately update only the changed proxy size')

local originalBagScale,originalParentScale=bag.GetEffectiveScale,UIParent.GetEffectiveScale
bag.GetEffectiveScale=function() return 1.25 end
UIParent.GetEffectiveScale=function() return 0.8 end
proxyWrites=0
controller.scripts.OnUpdate(controller,0.001)
assert(proxyWrites>0 and math.abs(handle:GetHeight()-24*1.25/0.8)<0.001,
    'effective-scale changes must update the proxy in the first observer frame')
bag.GetEffectiveScale,UIParent.GetEffectiveScale=originalBagScale,originalParentScale
controller.scripts.OnUpdate(controller,0.001)

-- Inspect actual addon-owned geometry rather than trusting cached last inputs.
handle:SetPoint('TOPLEFT',UIParent,'BOTTOMLEFT',1,1)
proxyWrites=0
controller.scripts.OnUpdate(controller,0.001)
assert(proxyWrites==2,'displaced proxy must be repaired without rewriting its size')
handle:SetSize(1,1)
proxyWrites=0
controller.scripts.OnUpdate(controller,0.001)
assert(proxyWrites==1,'changed proxy dimensions must be repaired without reanchoring')
proxyWrites=0
controller.scripts.OnUpdate(controller,0.001)
assert(proxyWrites==0,'a repaired proxy must return immediately to zero layout writes')
handle:Hide();bag:Hide()
controller.scripts.OnUpdate(controller,0.001)
bag:Show()
controller.scripts.OnUpdate(controller,0.001)
assert(handle:IsShown(),'reopening a bag must show its grip even when geometry is unchanged')
handle.ClearAllPoints,handle.SetPoint,handle.SetSize=originalClear,originalPoint,originalSize

-- Exercise the production compatibility gate with combined mode's missing
-- individual root. A false replacement owner used to disable this controller.
assert(ContainerFrame1 == nil and ContainerFrameCombinedBags == bag)
assert(loadfile("Core/HUDCompatibility.lua"))("Offhand", addon)
bag:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 9000, 9000)
controller.scripts.OnUpdate(controller, 0.001)
assert(bag:GetLeft() < metrics.workspaceRight and handle:IsShown(),
    "combined-only native bags must still restore through the production ownership gate")

-- Player combat and lockdown can disagree across the transition. Neither
-- native repositioning nor addon-driven bag opening may use that interval.
unitCombat=true
bag:SetPoint('TOPLEFT',UIParent,'BOTTOMLEFT',9000,9000)
controller.scripts.OnUpdate(controller,.001)
assert(bag:GetLeft()==9000,'native bag placement must yield while player combat remains active')
local openBeforeCombat=nativeOpenCalls
bag:Hide()
assert(not addon.Canvas:RestoreTrackedWorkspaceBag(), 'combat restore must refuse native opening')
assert(nativeOpenCalls==openBeforeCombat and addon.Canvas:GetNativeBackpackWorkspacePosition(),
    'combat recovery must preserve intent without opening or toggling native bags')
unitCombat=false
bag:Show()
controller.scripts.OnUpdate(controller,.001)
assert(bag:GetLeft()<metrics.workspaceRight,'settled combat exit must restore the existing saved position')
local originalOpen, originalToggle = OpenAllBags, ToggleAllBags
local beforeRestore = addon.Canvas.nativeBagRestoreRequests or 0
local fallbackCalls=0
bag:Hide()
OpenAllBags=function() unitCombat=true end
ToggleAllBags=function() fallbackCalls=fallbackCalls+1 end
assert(not addon.Canvas:RestoreTrackedWorkspaceBag(), 'a native callback entering combat must stop recovery')
assert(addon.Canvas.nativeBagRestoreRequests == beforeRestore + 1, "a request need not open a bag")
assert(fallbackCalls==0 and addon.Canvas:GetNativeBackpackWorkspacePosition()
    and not addon.Canvas._restoringWorkspaceBagFromEscape,
    'combat entered during native opening must stop fallback toggles and retain intent')
unitCombat=false
do
    local allowed = true
    ContainerFrame_AllowedToOpenBags = function() return allowed end
    OpenAllBags = function() allowed = false end
    addon.Canvas._systemPanelOpeningToken = {}
    assert(not addon.Canvas:RestoreTrackedWorkspaceBag() and fallbackCalls == 0,
        "do not toggle after a new panel blocks the first open")
    addon.Canvas._systemPanelOpeningToken, ContainerFrame_AllowedToOpenBags = nil, nil
end
OpenAllBags,ToggleAllBags=originalOpen,originalToggle
assert(addon.Canvas:RestoreTrackedWorkspaceBag(),'the same pending intent must recover after combat settles')

-- A previously initialized, unrestricted root can be repaired after native
-- combat reopening without opening bags or touching their content/controls.
bag.IsForbidden=function() return false end
bag.IsProtected=function() return false end
bag.CanChangeProtectedState=function() return true end
bag.IsAnchoringRestricted=function() return false end
bag.IsAnchoringSecret=function() return false end
bag.GetParent=function() return UIParent end
local savedBeforeCombat=addon.Canvas:GetNativeBackpackWorkspacePosition()
local snapshotsBeforeCombat=profileSnapshotWrites
local opensBeforeRootRepair=nativeOpenCalls
unitCombat=true
bag:SetPoint('TOPLEFT',UIParent,'BOTTOMLEFT',9000,9000)
controller.scripts.OnUpdate(controller,.001)
assert(bag:GetLeft()<metrics.workspaceRight,
    'an explicitly writable initialized bag root must return to its saved workspace position during combat')
assert(not handle:IsShown(),'combat repair must not expose a drag grip')
-- Separate native bags use Blizzard's ContainerFrameContainer parent, whereas
-- the combined root is directly under UIParent. Preserve both native trees.
ContainerFrameContainer = {
 GetParent=function() return UIParent end,
 IsForbidden=bag.IsForbidden, IsProtected=bag.IsProtected,
 CanChangeProtectedState=bag.CanChangeProtectedState,
 IsAnchoringRestricted=bag.IsAnchoringRestricted, IsAnchoringSecret=bag.IsAnchoringSecret,
}
bag.GetParent=function() return ContainerFrameContainer end
bag:Hide()
controller.scripts.OnUpdate(controller,.001)
bag:Show()
bag:SetPoint('TOPLEFT',ContainerFrameContainer,'BOTTOMLEFT',9000,9000)
controller.scripts.OnUpdate(controller,.001)
assert(bag:GetLeft()<metrics.workspaceRight,
    'a reopened separate native bag must repair while retaining its Blizzard container parent')
do
    local original = ContainerFrame1
    local cold = setmetatable({size=16}, {__index=bag})
    ContainerFrame1 = cold
    function cold:GetID() return 0 end
    function cold:GetPoint() return "BOTTOMRIGHT",ContainerFrameContainer end
    local allowed = addon.CanvasForeverBags.CanRepairCombatAnchor
    assert(not allowed(cold, {}, false), "first-open repair requires the explicit keyboard policy")
    assert(allowed(cold, {}, true), "a natively placed separate backpack can be repaired on its first open")
    cold.size=nil
    assert(not allowed(cold, {}, true), "a root without generated slots must wait")
    cold.size=16
    function cold:GetPoint() return "TOPLEFT",UIParent end
    assert(not allowed(cold, {}, true), "an uninitialized root must have Blizzard's own first anchor")
    ContainerFrame1 = original
end
local nativeContainer=ContainerFrameContainer
ContainerFrameContainer={}
bag.GetParent=function() return nativeContainer end
bag:SetPoint('TOPLEFT',UIParent,'BOTTOMLEFT',9000,9000)
controller.scripts.OnUpdate(controller,.001)
assert(bag:GetLeft()==9000,'an unknown container parent must yield')
ContainerFrameContainer=nativeContainer
nativeContainer.GetParent=function() return {} end
controller.scripts.OnUpdate(controller,.001)
assert(bag:GetLeft()==9000,'a reparented native container must yield')
nativeContainer.GetParent=function() return UIParent end
nativeContainer.IsProtected=function() return true end
controller.scripts.OnUpdate(controller,.001)
assert(bag:GetLeft()==9000,'a protected native container must yield')
nativeContainer.IsProtected=bag.IsProtected
bag.GetParent=function() return UIParent end
assert(addon.Canvas:GetNativeBackpackWorkspacePosition()==savedBeforeCombat
    and profileSnapshotWrites==snapshotsBeforeCombat and nativeOpenCalls==opensBeforeRootRepair,
    'combat root repair must not persist state or invoke native openers')
local previousWorkspace,previousMain,previousCanonical=addon.db.savedWorkspacePositions,addon.db.savedMainPositions,addon.db.nativeBackpackWorkspacePosition
addon.db.savedWorkspacePositions={};addon.db.nativeBackpackWorkspacePosition=nil
addon.db.savedMainPositions={ContainerFrameCombinedBags={x=metrics.gameLeft+80,y=800}}
InCombatLockdown=function() return true end
bag:SetPoint('TOPLEFT',UIParent,'BOTTOMLEFT',9000,9000)
controller.scripts.OnUpdate(controller,.001)
assert(bag:GetLeft()==metrics.gameLeft+80,'combat repair must also honor saved Mainhand placement during lockdown')
addon.db.savedWorkspacePositions,addon.db.savedMainPositions,addon.db.nativeBackpackWorkspacePosition=previousWorkspace,previousMain,previousCanonical
InCombatLockdown=function() return false end
for _,method in ipairs({'IsForbidden','IsProtected','CanChangeProtectedState','IsAnchoringRestricted','IsAnchoringSecret'}) do
 local original=bag[method]
 bag[method]=function() return method~='CanChangeProtectedState' end
 bag:SetPoint('TOPLEFT',UIParent,'BOTTOMLEFT',9000,9000)
 controller.scripts.OnUpdate(controller,.001)
 assert(bag:GetLeft()==9000,'restricted root must defer: '..method)
 bag[method]=nil
 controller.scripts.OnUpdate(controller,.001)
 assert(bag:GetLeft()==9000,'missing capability must defer: '..method)
 bag[method]=original
end
local secretFlag={}
issecretvalue=function(value) return value==secretFlag end
bag.CanChangeProtectedState=function() return secretFlag end
controller.scripts.OnUpdate(controller,.001)
assert(bag:GetLeft()==9000,'secret security state must defer without truth-testing it')
bag.CanChangeProtectedState=function() return true end
issecretvalue=nil
local originalPoint=bag.SetPoint
local failedWrites=0
bag.SetPoint=function() failedWrites=failedWrites+1;error('simulated rejected root anchor') end
controller.scripts.OnUpdate(controller,.001)
controller.scripts.OnUpdate(controller,.001)
assert(failedWrites==1,'a rejected combat anchor must suspend repair until combat ends')
bag.SetPoint=originalPoint
unitCombat=false
controller.scripts.OnUpdate(controller,.001)
assert(bag:GetLeft()<metrics.workspaceRight,'ordinary recovery must resume when combat settles')
unitCombat=true
bag:SetPoint('TOPLEFT',UIParent,'BOTTOMLEFT',9000,9000)
local silentWrites=0
bag.SetPoint=function() silentWrites=silentWrites+1 end
controller.scripts.OnUpdate(controller,.001)
controller.scripts.OnUpdate(controller,.001)
assert(silentWrites==1,'silent native rejection must also suspend combat repair')
bag.SetPoint=originalPoint
unitCombat=false
controller.scripts.OnUpdate(controller,.001)

bag.IsVisible = function() return false end
bag.GetEffectiveAlpha = function() return 0 end
bag.GetParent = function() return UIParent end
UIParent.GetName = function() return "UIParent" end
local diagnosticLeft, diagnosticTop = bag:GetLeft(), bag:GetTop()
local bagReport = addon.Canvas:GetForeverNativeBagDiagnostics()
assert(bagReport:find("custom=0 proxy=1", 1, true)
        and bagReport:find("ContainerFrame1=absent", 1, true)
        and bagReport:find("shown=true,visible=false,alpha=0,parent=UIParent", 1, true)
        and bagReport:find("rect=", 1, true) and bagReport:find("saved=workspace", 1, true),
    "bag diagnostics must distinguish a shown root from an invisible or transparent bag")
assert(bag:GetLeft() == diagnosticLeft and bag:GetTop() == diagnosticTop,
    "bag diagnostics must not repair or toggle the reported frame")
bag.GetBottom = function() error("unavailable geometry") end
assert(addon.Canvas:GetForeverNativeBagDiagnostics():find("ContainerFrameCombinedBags={unresolved}", 1, true),
    "unreadable native bag geometry must not abort the support report")
print("PASS: Forever native bags use an isolated sibling proxy and persist movement")
print('PASS: proxy no-op layout, immediate drag/resize/scale updates and disturbed geometry repair')

-- Region sizing must use the native controller, without installing a watcher
-- on the bag tree, and must not repeat size writes on an oversized fallback.
assert(loadfile('Core/WorkspaceRegions.lua'))('Offhand',addon)
assert(loadfile('Core/WorkspaceScale.lua'))('Offhand',addon)
addon.IsGamepadUIEnabled=function()return false end
map:Hide()
unitCombat=false;bag:Show();bag.width,bag.height=420,620
bag.GetEffectiveScale=function(self)return self:GetScale()end
metrics.workspaceScaleLayout='native-bags';metrics.primaryWorkspaceRegion='a'
metrics.workspaceRegions={{id='a',x=0,y=0,width=720,height=1440},{id='b',x=720,y=0,width=720,height=1440}}
addon.db={enabled=true,savedWorkspacePositions={ContainerFrameCombinedBags={x=120,y=900,regionId='a'}},savedMainPositions={}}
local sizing=addon.WorkspaceScale
local hooks,scripts=bag.nativeHookCalls,bag.nativeScriptCalls
local defaultPosition = addon.db.savedWorkspacePositions.ContainerFrameCombinedBags
bag:SetScale(1)
bag.width = 900
assert(addon.Canvas:RefreshForeverNativeBagPlacement(bag))
assert(bag:GetScale() == 1 and bag:GetLeft() >= metrics.gameLeft
    and bag:GetLeft() + bag:GetWidth() <= metrics.gameRight,
    'a native-size backpack wider than its custom workspace must fit on Mainhand')
assert(addon.db.savedWorkspacePositions.ContainerFrameCombinedBags == defaultPosition,
    'a temporary fallback must retain the saved workspace position')
bag.width = 420
assert(addon.Canvas:RefreshForeverNativeBagPlacement(bag))
assert(bag:GetLeft() == 120 and bag:GetLeft() + bag:GetWidth() <= 720,
    'the native-size backpack must return to its workspace when it fits again')
assert(sizing:SetSetting(metrics,'a',.5));assert(bag:GetScale()==.5,'Dedicated native controller did not resize bags')
assert(not sizing.watched[bag] and bag.nativeHookCalls==hooks and bag.nativeScriptCalls==scripts,
    'Region sizing installed code on the native bag ancestry')
assert(sizing:SetSetting(metrics,'b',1.25))
addon.db.savedWorkspacePositions.ContainerFrameCombinedBags={x=820,y=1100,regionId='b'}
sizing:Refresh();assert(bag:GetScale()==1.25,'Native bag region transfer used the primary scale')
bag:SetScale(1);addon.Canvas:RefreshForeverNativeBagPlacement(bag)
assert(bag:GetScale()==1.25,'Native bag reset lost its region size')
unitCombat=true;bag:SetScale(1);controller.scripts.OnUpdate(controller,.001)
assert(bag:GetScale()==1,'Native combat anchor repair changed scale')
unitCombat=false;addon.Canvas:RefreshForeverNativeBagPlacement(bag)
assert(bag:GetScale()==1.25)
bag.width=1200;assert(sizing:SetSetting(metrics,'b',.5))
assert(bag:GetScale()==.5,'Native shrink-to-fit failed')
assert(sizing:SetSetting(metrics,'b',1.5))
assert(bag:GetScale()==1 and bag:GetLeft()>=metrics.gameLeft,'Oversized native bag did not use Mainhand fallback')
local nativeScale=bag.SetScale;local sizeWrites=0
bag.SetScale=function(self,v)sizeWrites=sizeWrites+1;nativeScale(self,v)end
addon.Canvas:RefreshForeverNativeBagPlacement(bag);addon.Canvas:RefreshForeverNativeBagPlacement(bag)
assert(sizeWrites==0,'Native fit fallback repeatedly scaled and unscaled the bag')
assert(addon.db.savedWorkspacePositions.ContainerFrameCombinedBags.regionId=='b','Native fallback overwrote workspace intent')
addon.db.savedWorkspacePositions={};addon.db.nativeBackpackWorkspacePosition=nil
assert(sizing:SetSetting(metrics,'a',1.5))
addon.Canvas:RefreshForeverNativeBagPlacement(bag);sizeWrites=0
addon.Canvas:RefreshForeverNativeBagPlacement(bag);addon.Canvas:RefreshForeverNativeBagPlacement(bag)
assert(sizeWrites==0,'A default bag without saved intent repeated fallback scale writes')
print('PASS: region sizing uses native bag placement, keeps reset/combat isolation and avoids fallback scale churn')

-- Combined Bags + separate Reagent/Herb bag (ContainerFrame6, bag ID 5):
-- Closing ContainerFrameCombinedBags from Offhand, or opening the Reagent Bag
-- alone while Combined Bags is closed, must keep the Reagent Bag on Offhand
-- instead of letting Blizzard anchor it to ContainerFrameContainer (Mainhand).
metrics.workspaceRegions = nil
metrics.workspaceLeft, metrics.workspaceRight = 0, 1440
metrics.workspaceBottom, metrics.workspaceTop = 0, 2560
metrics.workspaceWidth, metrics.workspaceHeight = 1440, 2560
metrics.gameLeft, metrics.gameRight = 1440, 4000
metrics.gameBottom, metrics.gameTop = 6, 1446
addon.db = {
    enabled = true,
    savedWorkspacePositions = { ContainerFrameCombinedBags = { x = 220, y = 900 } },
    savedMainPositions = {},
    nativeBackpackWorkspacePosition = { x = 220, y = 900 },
    openWorkspacePanels = { ContainerFrameCombinedBags = true },
    nativeBackpackWorkspaceOpen = true,
}
ContainerFrameContainer = {
    IsForbidden = function() return false end,
    IsProtected = function() return false end,
    GetParent = function() return UIParent end,
}
ContainerFrameSettingsManager = { IsUsingCombinedBags = function() return true end }
local reagentWrites = 0
local reagentPoint = { "BOTTOMRIGHT", ContainerFrameContainer, "BOTTOMRIGHT", -16, 32 }
local reagent = {
    shown = true, left = 3700, top = 300, width = 192, height = 180, scale = 1,
    GetName = function() return "ContainerFrame6" end,
    GetID = function() return 5 end,
    GetParent = function() return ContainerFrameContainer end,
    IsShown = function(self) return self.shown end,
    IsForbidden = function() return false end,
    IsProtected = function() return false end,
    IsAnchoringRestricted = function() return false end,
    GetWidth = function(self) return self.width end,
    GetHeight = function(self) return self.height end,
    GetEffectiveScale = function(self) return self.scale end,
    GetScale = function(self) return self.scale end,
    GetLeft = function(self) return self.left end,
    GetTop = function(self) return self.top end,
    GetPoint = function() return unpack(reagentPoint) end,
    ClearAllPoints = function() end,
    SetPoint = function(self, pt, rel, relPt, x, y)
        reagentWrites = reagentWrites + 1
        reagentPoint = { pt, rel, relPt, x, y }
        self.left, self.top = x, y
    end,
}
ContainerFrame6 = reagent
bag.GetBottom = function(self) return (self.top or 0) - (self.height or 0) end
bag:SetScale(1); bag.width, bag.height = 420, 620
bag:Show()
controller.scripts.OnUpdate(controller, 0.016)
-- User explicitly closes Combined Backpack (B / X button) while Reagent Bag stays open;
-- Blizzard re-anchors Reagent Bag to ContainerFrameContainer (bottom-right of Mainhand).
addon.Canvas._foreverNativeBagExplicitCloseObserved = true
bag:Hide()
reagentPoint = { "BOTTOMRIGHT", ContainerFrameContainer, "BOTTOMRIGHT", -16, 32 }
reagent.left, reagent.top = 3700, 300
reagentWrites = 0
controller.scripts.OnUpdate(controller, 0.016)
assert(reagentWrites == 1 and reagentPoint[2] == UIParent and reagent.left == 220 and reagent.top == 900,
    "Reagent Bag surviving Combined Backpack close must stay on Offhand workspace")
-- Subsequent OnUpdate ticks must not churn once relocated to UIParent on Offhand.
controller.scripts.OnUpdate(controller, 0.016)
assert(reagentWrites == 1, "Relocated Reagent Bag must not churn SetPoint on subsequent ticks")
-- Standalone Reagent Bag opened while Combined Backpack is already closed:
reagentPoint = { "BOTTOMRIGHT", ContainerFrameContainer, "BOTTOMRIGHT", -16, 32 }
reagent.left, reagent.top = 3700, 300
controller.scripts.OnUpdate(controller, 0.016)
assert(reagentWrites == 2 and reagentPoint[2] == UIParent and reagent.left == 220 and reagent.top == 900,
    "Standalone Reagent Bag opened while Combined Backpack is closed must relocate to Offhand workspace")
ContainerFrame6, ContainerFrameContainer, ContainerFrameSettingsManager = nil, nil, nil
print("PASS: Forever Combined Backpack Reagent Bag stays on Offhand when backpack closes or opens standalone")

-- The native open does its own layout before the binding returns. Check
-- the first observable point separately from the controller's later pass.
local function nativeCorner()
    bag:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", 3700, 300)
end
onNativeOpen = nativeCorner
do
    local function deferred(reason)
        ToggleBackpack()
        assert(bag:GetLeft() == 3700 and bag:GetTop() == 300, reason)
        ToggleBackpack()
    end
    unitCombat = true
    deferred("a combat open must defer to the controller")
    unitCombat = false
    addon._displayGeometryTransitionActive = true
    deferred("a display transition must not use stale geometry")
    addon._displayGeometryTransitionActive = nil
    metrics.isSpanned = false
    deferred("single-screen bag anchors belong to Blizzard")
    metrics.isSpanned = true
    addon.db.enabled = false
    deferred("disabled workspace placement must be inert")
    addon.db.enabled = true
    local gamepad = addon.IsGamepadUIEnabled
    addon.IsGamepadUIEnabled = function() return true end
    deferred("the gamepad adapter owns bag movement")
    addon.IsGamepadUIEnabled = gamepad
    local scaleSetting = sizing.GetSetting
    sizing.GetSetting = function() return 1.25 end
    deferred("a scaled workspace must fit and position the bag in one controller pass")
    sizing.GetSetting = scaleSetting
    local custom = addon.HasCustomBagAddon
    addon.HasCustomBagAddon = function() return true end
    deferred("replacement bag owners must be left alone")
    addon.HasCustomBagAddon = custom
    local protected = bag.IsProtected
    bag.IsProtected = function() return true end
    deferred("a protected root cannot be moved by the post-toggle observer")
    bag.IsProtected = protected
    onNativeOpen = function() bag:SetPoint("BOTTOMRIGHT", makeFrame(nil), "BOTTOMRIGHT", 3700, 300) end
    deferred("an unknown owner must not lose its anchor on open")
    onNativeOpen = nativeCorner
    local snapshots = profileSnapshotWrites
    local profile = addon.db
    addon.db = {enabled = true}
    ToggleBackpack()
    assert(bag:GetLeft() == metrics.workspaceRight - bag:GetWidth() - 12
        and bag:GetTop() == metrics.workspaceBottom + bag:GetHeight() + 12,
        "a fresh profile must use the default workspace corner before the controller runs")
    assert(not addon.db.savedWorkspacePositions, "the default corner must not become a saved drag")
    ToggleBackpack()
    addon.db = profile
    ToggleBackpack()
    assert(bag:GetLeft() == 220 and bag:GetTop() == 900, "native toggle returned with the full-span anchor")
    assert(profileSnapshotWrites == snapshots, "early placement must not write panel ownership")
    local point = bag.points[1]
    controller.scripts.OnUpdate(controller, .016)
    assert(point == bag.points[1], "the first poll rewrote a settled bag anchor")
end
print("PASS: native combined bag toggles return at the workspace anchor before the first controller update")

-- DefaultUI++ 0.8.5 Compat/Bags.First accepts anchors to the window's
-- parent or its own holder. Dress.arrange runs both at Blizzard layout
-- and on the deferred art refresh from the window's show and resize.
do
    local api, events, holder = {}, {}, makeFrame(nil)
    function holder:GetParent() return UIParent end
    function holder:IsForbidden() return false end
    local version, registered, reads = "v0.8.5", true, 0
    function api:Modules() return {{key="bags", state="enabled"}} end
    function api:On(name, callback) events[name] = callback end
    function api:Elements(key)
        assert(key == "bags")
        reads = reads + 1
        return registered and {{key="bags.window"}} or {}
    end
    C_AddOns = {GetAddOnMetadata = function(folder)
        return folder == "DefaultUIPlusPlus" and "v0.8.5" or version
    end}
    DefaultUIPlusPlus = {OptionsAPI = function() return api end}
    dofile("tests/support/core-bridges.lua").Load(addon, {"Bridges/DefaultUIPlusPlus/Bridge.lua"})
    local function dress()
        local _, relative = bag:GetPoint()
        if bag:IsShown() and (relative == bag:GetParent() or relative == holder) then
            bag:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", 0, 0)
        end
    end
    local function reopen()
        if bag:IsShown() then
            ToggleBackpack()
            controller.scripts.OnUpdate(controller, .016)
            assert(not bag:IsShown(), "explicit backpack close must stick")
        end
        onNativeOpen = function()
            nativeCorner()
            dress()
        end
        ToggleBackpack()
        assert(bag:IsShown())
        if registered and version == "v0.8.5" and addon.Bridges:HasRole("bags.nativeWindowAnchor") then
            assert(bag:GetLeft() == 220 and bag:GetTop() == 900, "DPP toggle returned at its initial holder")
        end
        controller.scripts.OnUpdate(controller, .016)
        assert(bag:GetLeft() == 220 and bag:GetTop() == 900)
    end
    local origin
    for i = 1, 3 do
        reopen()
        dress()
        assert(bag:GetLeft() == 220 and bag:GetTop() == 900,
            "deferred dressing returned the combined backpack to Mainhand after the first Offhand placement")
        local point, relative, relativePoint = bag:GetPoint()
        assert(point == "TOPLEFT" and relativePoint == "BOTTOMLEFT" and relative.parent == UIParent
            and not next(relative.scripts) and bag:GetParent() == UIParent,
            "the origin must be an inert sibling, with the bag still parented to UIParent")
        local base, parent, anchor, x, y = relative:GetPoint()
        assert(base == "BOTTOMLEFT" and parent == UIParent and anchor == base and x == 0 and y == 0,
            "the origin must preserve the exact UIParent coordinate system")
        assert(not origin or origin == relative, "reopening must reuse the same origin")
        origin = relative
    end
    local priorReads = reads
    for i = 1, 30 do controller.scripts.OnUpdate(controller, .016) end
    assert(priorReads > 0 and reads == priorReads, "settled bags must not poll the vendor's layout")
    registered = false
    reopen()
    assert(bag.points[1][2] == UIParent, "the Forever card has no vendor bag window")
    registered, version = true, "v0.9.0"
    reopen()
    assert(bag.points[1][2] == UIParent, "unreviewed bag module must keep normal placement")
    version = "v0.8.5"
    events.MODULE_STATE_CHANGED("bags", "off")
    reopen()
    assert(bag.points[1][2] == UIParent, "a disabled bag module must keep normal placement")
end
print("PASS: DefaultUI++ deferred bag dressing preserves Offhand placement on each reopen")
