-- Regression checks for ActionStatus, OverlayPlayerCastingBarFrame, and Edit Mode CastBar placement.

local function frame(name, w, h)
    local f = {
        name = name, w = w or 200, h = h or 40,
        points = {}, shown = false, scale = 1, scripts = {}, events = {},
    }
    function f:GetName() return self.name end
    function f:GetParent() return self.parent end
    function f:SetParent(parent) self.parent = parent end
    function f:SetFrameStrata(value) self.strata = value end
    function f:SetFrameLevel(value) self.level = value end
    function f:EnableMouse(value) self.mouse = value end
    function f:SetClampedToScreen(value) self.clamped = value end
    function f:IsClampedToScreen() return self.clamped end
    function f:SetIgnoreParentScale(value) self.ignoreParentScale = value end
    function f:IsIgnoringParentScale() return self.ignoreParentScale == true end
    function f:IsUserPlaced() return self.userPlaced == true end
    function f:IsForbidden() return false end
    function f:IsProtected() return self.protected == true end
    function f:IsShown() return self.shown end
    function f:Show()
        self.shown = true
        if self.scripts.OnShow then self.scripts.OnShow(self) end
    end
    function f:Hide() self.shown = false end
    function f:GetEffectiveScale() return self.scale end
    function f:GetWidth() return self.w end
    function f:GetHeight() return self.h end
    function f:ClearAllPoints() self.points = {}; self.allPoints = nil end
    function f:SetPoint(...) self.points[#self.points + 1] = { ... } end
    function f:SetAllPoints(target)
        self.allPoints = target
        self.points = { { "TOPLEFT", target, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", target, "BOTTOMRIGHT", 0, 0 } }
    end
    function f:GetNumPoints() return #self.points end
    function f:GetPoint(index)
        local p = self.points[index or 1]
        if p then return unpack(p) end
    end
    function f:HookScript(name, fn)
        local orig = self.scripts[name]
        self.scripts[name] = function(...)
            if orig then orig(...) end
            fn(...)
        end
    end
    function f:RegisterEvent(event) self.events[event] = true end
    function f:SetScript(name, fn) self.scripts[name] = fn end
    return f
end

UIParent = frame("UIParent", 4000, 2560)
UIParent:Show()
function UIParent:GetEffectiveScale() return 1 end
function UIParent:GetWidth() return 4000 end
function UIParent:GetHeight() return 2560 end
function UIParent:GetChildren() return end
WorldFrame = frame("WorldFrame", 4000, 2560)

InCombatLockdown = function() return false end
UnitAffectingCombat = function() return false end
UnitName = function() return "Tester" end
GetCVar = function() return "Keyboard" end
local hookCalls = 0
hooksecurefunc = function(arg1, arg2, arg3)
    if type(arg1) == "table" and type(arg2) == "string" and type(arg3) == "function" then
        hookCalls = hookCalls + 1
        local orig = arg1[arg2]
        arg1[arg2] = function(self, ...)
            local ret = orig and orig(self, ...)
            arg3(self, ...)
            return ret
        end
    elseif type(arg1) == "string" and type(arg2) == "function" then
        local orig = _G[arg1]
        _G[arg1] = function(...)
            local ret = orig and orig(...)
            arg2(...)
            return ret
        end
    end
end

local timers = {}
C_Timer = {
    After = function(_, fn)
        timers[#timers + 1] = fn
    end,
}

local function flushTimers()
    local batch = timers
    timers = {}
    for _, fn in ipairs(batch) do fn() end
end

CreateFrame = function(_, name, parent)
    local f = frame(name)
    f.parent = parent
    if name then _G[name] = f end
    return f
end

-- Part 1: ActionStatus and OverlayPlayerCastingBarFrame via SeamRedirect
local metrics = {
    gameLeft = 1440, gameBottom = 6, gameRight = 4000, gameTop = 1446,
    gameWidth = 2560, gameHeight = 1440,
    workspaceLeft = 0, workspaceBottom = 0, workspaceRight = 1440, workspaceTop = 2560,
    workspaceWidth = 1440, workspaceHeight = 2560,
    hudScale = 1, isSpanned = true,
}

local addon = {
    db = { enabled = true, seamRedirect = true, savedWorkspacePositions = {}, savedMainPositions = {} },
    isRetail = true,
    Viewport = { GetMetrics = function() return metrics end },
    HUD = {},
    Print = function() end,
    RunOrQueueCombat = function(_, fn) fn() end,
}

assert(loadfile("Core/HUDCompatibility.lua"))("Offhand", addon)
assert(loadfile("Core/HUDTransientPolicy.lua"))("Offhand", addon)
assert(loadfile("Core/HUDRecovery.lua"))("Offhand", addon)
assert(loadfile("Core/HUDTransientFrames.lua"))("Offhand", addon)
assert(loadfile("Core/SeamRedirect.lua"))("Offhand", addon)

ActionStatus = frame("ActionStatus", 4000, 2560)
ActionStatus:SetParent(UIParent)
ActionStatus.ignoreParentScale = true
ActionStatus:SetAllPoints(UIParent)
function ActionStatus:UpdateParent()
    self:ClearAllPoints()
    local target = self.alternateParentFrame or (UIParent:IsShown() and UIParent or WorldFrame)
    self:SetParent(target)
    self:SetAllPoints(target)
end
function ActionStatus:DisplayMessage(msg)
    self.lastMessage = msg
    self:Show()
end

OverlayPlayerCastingBarFrame = frame("OverlayPlayerCastingBarFrame", 208, 11)
OverlayPlayerCastingBarFrame:SetParent(UIParent)
OverlayPlayerCastingBarFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
OverlayCastBarAnchor = frame("OverlayCastBarAnchor", 208, 11)

addon.SeamRedirect:HookMainhandTransientFrames()
addon.SeamRedirect:PositionMainhandTransientFrames(metrics)

assert(ActionStatus:GetNumPoints() == 2 and ActionStatus:IsIgnoringParentScale() == false,
    "ActionStatus must be bounded to Mainhand and join parent scale")
local asBL = { ActionStatus:GetPoint(1) }
local asTR = { ActionStatus:GetPoint(2) }
assert(asBL[1] == "BOTTOMLEFT" and asBL[2] == UIParent and asBL[3] == "BOTTOMLEFT"
    and asBL[4] == metrics.gameLeft and asBL[5] == metrics.gameBottom,
    "ActionStatus bottom-left must match Mainhand")
assert(asTR[1] == "TOPRIGHT" and asTR[2] == UIParent and asTR[3] == "BOTTOMLEFT"
    and asTR[4] == metrics.gameRight and asTR[5] == metrics.gameTop,
    "ActionStatus top-right must match Mainhand")

-- Calling Blizzard's UpdateParent / DisplayMessage must immediately re-bound ActionStatus.
ActionStatus:UpdateParent()
assert(ActionStatus:GetNumPoints() == 2 and ActionStatus:GetPoint(1) == "BOTTOMLEFT"
    and select(4, ActionStatus:GetPoint(1)) == metrics.gameLeft,
    "ActionStatus UpdateParent post-hook must restore Mainhand bounds")
ActionStatus:ClearAllPoints()
ActionStatus:SetAllPoints(UIParent)
ActionStatus:DisplayMessage("MUSIC_ENABLED")
assert(ActionStatus:GetNumPoints() == 2 and select(4, ActionStatus:GetPoint(1)) == metrics.gameLeft,
    "ActionStatus DisplayMessage post-hook must restore Mainhand bounds")
flushTimers()

-- Alt+Z (WorldFrame parent) and alternateParentFrame must yield and restore native fill.
ActionStatus:SetParent(WorldFrame)
addon.SeamRedirect:PositionMainhandTransientFrames(metrics)
assert(ActionStatus.allPoints == WorldFrame, "ActionStatus must yield and fill WorldFrame when UI is hidden")

ActionStatus:SetParent(UIParent)
addon.SeamRedirect:PositionMainhandTransientFrames(metrics)
assert(ActionStatus:GetNumPoints() == 2 and select(4, ActionStatus:GetPoint(1)) == metrics.gameLeft,
    "ActionStatus must resume Mainhand bounds on UIParent")

ActionStatus.alternateParentFrame = frame("PhotoModeOverlay", 1000, 1000)
addon.SeamRedirect:PositionMainhandTransientFrames(metrics)
assert(ActionStatus.allPoints == UIParent, "ActionStatus must yield when Blizzard sets an alternateParentFrame")

ActionStatus.alternateParentFrame = nil
addon.SeamRedirect:PositionMainhandTransientFrames(metrics)
assert(ActionStatus:GetNumPoints() == 2 and select(4, ActionStatus:GetPoint(1)) == metrics.gameLeft,
    "ActionStatus must resume Mainhand bounds once alternateParentFrame clears")

-- Classic-style nil parent ActionStatus must still bind and restore cleanly.
ActionStatus:SetParent(nil)
ActionStatus:SetAllPoints(UIParent)
addon.SeamRedirect:PositionMainhandTransientFrames(metrics)
assert(ActionStatus:GetNumPoints() == 2 and select(4, ActionStatus:GetPoint(1)) == metrics.gameLeft,
    "Classic ActionStatus with nil parent must still bind to Mainhand")

-- OverlayPlayerCastingBarFrame: centered on UIParent -> centered on Mainhand.
assert(OverlayPlayerCastingBarFrame:GetNumPoints() == 1, "OverlayPlayerCastingBarFrame should have one anchor")
local ocPoint = { OverlayPlayerCastingBarFrame:GetPoint(1) }
assert(ocPoint[1] == "CENTER" and ocPoint[2] == UIParent and ocPoint[3] == "BOTTOMLEFT"
    and ocPoint[4] == (metrics.gameLeft + metrics.gameRight) / 2
    and ocPoint[5] == (metrics.gameBottom + metrics.gameTop) / 2,
    "OverlayPlayerCastingBarFrame centered on UIParent must center on Mainhand")

-- Disable/unspan restores ActionStatus and OverlayPlayerCastingBarFrame.
metrics.isSpanned = false
addon.SeamRedirect:PositionMainhandTransientFrames(metrics)
assert(ActionStatus.allPoints == UIParent, "unspanning must restore ActionStatus SetAllPoints(UIParent)")
local restoredOverlay = { OverlayPlayerCastingBarFrame:GetPoint(1) }
assert(restoredOverlay[1] == "CENTER" and restoredOverlay[2] == UIParent and restoredOverlay[3] == "CENTER"
    and restoredOverlay[4] == 0 and restoredOverlay[5] == 0,
    "unspanning must restore OverlayPlayerCastingBarFrame native anchor")

-- Re-span, but attach OverlayPlayerCastingBarFrame to Professions' OverlayCastBarAnchor first.
metrics.isSpanned = true
OverlayPlayerCastingBarFrame:ClearAllPoints()
OverlayPlayerCastingBarFrame:SetPoint("CENTER", OverlayCastBarAnchor, "CENTER", 0, 0)
addon.SeamRedirect:PositionMainhandTransientFrames(metrics)
local profOverlay = { OverlayPlayerCastingBarFrame:GetPoint(1) }
assert(profOverlay[2] == OverlayCastBarAnchor,
    "OverlayPlayerCastingBarFrame anchored to Blizzard OverlayCastBarAnchor must not be moved")

-- Part 2: MainhandEditMode default CastBar placement, Gamepad preservation, and targeted recovery
Enum = {
    EditModeLayoutType = { Account = 1 },
    InputDeviceInterfaceType = { Gamepad = 2 },
    EditModeSystem = {
        ActionBar = 10, CastBar = 15, StatusTrackingBar = 20,
        ExtraAbilities = 30, VehicleLeaveButton = 40,
        EncounterBar = 50, LossOfControl = 60,
        Minimap = 70, BuffFrame = 71, DamageMeter = 72,
    },
    EditModeActionBarSystemIndices = {
        MainBar = 1, StanceBar = 8, PetActionBar = 9,
        PossessActionBar = 10, ClassBar = 11,
    },
    EditModeUnitFrameSystemIndices = { Party = 7, Raid = 8 },
}

Constants = { EditModeConsts = { EditModeMaxLayoutsPerType = 10 } }
local function copyTable(v, seen)
    if type(v) ~= "table" then return v end
    seen = seen or {}
    if seen[v] then return seen[v] end
    local r = {}
    seen[v] = r
    for k, item in pairs(v) do r[copyTable(k, seen)] = copyTable(item, seen) end
    return r
end

MainMenuBar = frame("MainMenuBar", 1000, 40)
MainMenuBar.left, MainMenuBar.right = 2000, 3000
MainMenuBar:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 0)
ActionButton1 = frame("ActionButton1", 40, 40); ActionButton1.left = 2050
MainMenuBarBackpackButton = frame("MainMenuBarBackpackButton", 40, 40); MainMenuBarBackpackButton.right = 3100
StatusTrackingBarManager = frame("StatusTrackingBarManager", 1000, 12)
StanceBar = frame("StanceBar", 240, 36)
PetActionBar = frame("PetActionBar", 400, 36)
PlayerCastingBarFrame = frame("PlayerCastingBarFrame", 208, 11)
PlayerCastingBarFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
GamepadMainActionBarFrame = frame("GamepadMainActionBarFrame", 600, 80)
MinimapCluster = frame("MinimapCluster", 180, 180)

local modernPreset = {
    layoutName = "Modern", layoutIndex = 0, layoutType = 1, interfaceStyle = 1,
    systems = {
        { system = Enum.EditModeSystem.ActionBar, systemIndex = Enum.EditModeActionBarSystemIndices.MainBar,
          isInDefaultPosition = true,
          anchorInfo = { point = "BOTTOM", relativeTo = "UIParent", relativePoint = "BOTTOM", offsetX = 0, offsetY = 0 } },
        { system = Enum.EditModeSystem.CastBar, systemIndex = 1,
          isInDefaultPosition = true,
          anchorInfo = { point = "CENTER", relativeTo = "UIParent", relativePoint = "CENTER", offsetX = 0, offsetY = 0 } },
        { system = Enum.EditModeSystem.StatusTrackingBar, systemIndex = 1,
          isInDefaultPosition = true,
          anchorInfo = { point = "BOTTOMLEFT", relativeTo = "UIParent", relativePoint = "BOTTOMLEFT", offsetX = 0, offsetY = 0 } },
    },
}
local gamepadPreset = {
    layoutName = "Gamepad", layoutIndex = 1, layoutType = 1, interfaceStyle = 2,
    systems = {
        { system = Enum.EditModeSystem.CastBar, systemIndex = 1,
          isInDefaultPosition = true,
          anchorInfo = { point = "BOTTOM", relativeTo = "GamepadMainActionBarFrame", relativePoint = "TOP", offsetX = 0, offsetY = 20 } },
        { system = Enum.EditModeSystem.Minimap, systemIndex = 1,
          isInDefaultPosition = true,
          anchorInfo = { point = "TOPRIGHT", relativeTo = "UIParent", relativePoint = "TOPRIGHT", offsetX = 0, offsetY = 0 } },
    },
}

local layoutData = { activeLayout = 1, layouts = {} }
local saved
EditModePresetLayoutManager = {
    presetLayoutInfo = { modernPreset, gamepadPreset },
    GetCopyOfPresetLayouts = function(self) return copyTable(self.presetLayoutInfo) end,
}
C_EditMode = {
    GetLayouts = function() return layoutData end,
    SaveLayouts = function(data) saved = data; layoutData = data end,
    SetActiveLayout = function(id) layoutData.activeLayout = id end,
    OnLayoutAdded = function(index, activate) if activate then layoutData.activeLayout = index end end,
}
EditModeManagerFrame = {
    editModeActive = false,
    IsShown = function() return false end,
    UpdateLayoutInfo = function() end,
    GetRegisteredSystemFrame = function(_, sys, idx)
        if sys == Enum.EditModeSystem.ActionBar and idx == 1 then return MainMenuBar end
        if sys == Enum.EditModeSystem.CastBar then return PlayerCastingBarFrame end
        if sys == Enum.EditModeSystem.StatusTrackingBar then return StatusTrackingBarManager end
    end,
}

local editModeAddon = {
    db = { enabled = true }, isForever = false, isRetail = true,
    L = setmetatable({}, { __index = function(_, key) return key end }),
    Viewport = { GetMetrics = function() return metrics end },
    RunOrQueueCombat = function(_, fn) fn() end,
}
OffhandCharDB, OffhandDB = {}, {}
local reloadRuntime = {}
assert(loadfile("Core/ClientRuntime.lua"))("Offhand", reloadRuntime)
editModeAddon.GetReloadUIFunction = reloadRuntime.GetReloadUIFunction
assert(loadfile("Core/HUDCompatibility.lua"))("Offhand", editModeAddon)
assert(loadfile("Core/MainhandGeometry.lua"))("Offhand", editModeAddon)
assert(loadfile("Core/MainhandCompatibility.lua"))("Offhand", editModeAddon)
assert(loadfile("Core/MainhandGamepad.lua"))("Offhand", editModeAddon)
assert(loadfile("Core/MainhandEditMode.lua"))("Offhand", editModeAddon)
assert(loadfile("Core/Mainhand.lua"))("Offhand", editModeAddon)
editModeAddon.Mainhand:Update("test")

assert(editModeAddon.Mainhand:CreateOrUpdateEditModeLayout(), "Modern layout generation failed")
local castEntry
for _, entry in ipairs(saved.layouts[1].systems) do
    if entry.system == Enum.EditModeSystem.CastBar then castEntry = entry end
end
assert(castEntry and castEntry.isInDefaultPosition == false,
    "default CastBar must be marked customized out of BottomManagedFrameContainer")
assert(castEntry.anchorInfo.relativeTo == "UIParent"
    and castEntry.anchorInfo.relativePoint == "BOTTOM"
    and castEntry.anchorInfo.point == "CENTER"
    and castEntry.anchorInfo.offsetX == 720
    and castEntry.anchorInfo.offsetY > 80 and castEntry.anchorInfo.offsetY < 400,
    "default CastBar must sit above the Mainhand action bars, not centered on UIParent or mid-screen")

-- Targeted CastBar repair restores CastBar inside the active custom layout without disturbing unrelated systems.
saved.layouts[1].systems[1].anchorInfo.offsetX = 1234
castEntry.anchorInfo = { point = "CENTER", relativeTo = "UIParent", relativePoint = "CENTER", offsetX = 0, offsetY = 0 }
castEntry.isInDefaultPosition = true
assert(editModeAddon.Mainhand:CreateOrUpdateEditModeLayout({ repairFrameName = "PlayerCastingBarFrame" }),
    "targeted PlayerCastingBarFrame repair must succeed")
local repairedCast = saved.layouts[1].systems[2]
assert(repairedCast.isInDefaultPosition == false
    and repairedCast.anchorInfo.relativeTo == "UIParent"
    and repairedCast.anchorInfo.relativePoint == "BOTTOMLEFT"
    and repairedCast.anchorInfo.offsetX == (metrics.gameLeft + metrics.gameRight) / 2
    and repairedCast.anchorInfo.offsetY > metrics.gameBottom and repairedCast.anchorInfo.offsetY < metrics.gameTop,
    "targeted CastBar repair must place CastBar inside Mainhand bottom center")
assert(saved.layouts[1].systems[1].anchorInfo.offsetX == 1234,
    "targeted CastBar repair must preserve unrelated system edits")

-- Gamepad preset (Forever native Gamepad UI) keeps GamepadMainActionBarFrame-relative CastBar anchor.
local origGetCVar = GetCVar
GetCVar = function(name)
    if name == "GamePadEnable" then return "1" end
    return "Gamepad"
end
C_InputInterfaceStyle = { GetCurrentStyle = function() return 2 end }
editModeAddon.isForever, editModeAddon.isRetail = true, false
layoutData = { activeLayout = 2, layouts = {} }
OffhandCharDB, OffhandDB = {}, {}
local padOk, padWhy = editModeAddon.Mainhand:CreateOrUpdateEditModeLayout()
assert(padOk, "Gamepad layout generation failed: " .. tostring(padWhy))
local padCast = saved.layouts[1].systems[1]
assert(padCast.anchorInfo.relativeTo == "GamepadMainActionBarFrame" and padCast.isInDefaultPosition == true,
    "Gamepad CastBar must keep its GamepadMainActionBarFrame anchor")
editModeAddon.isForever, editModeAddon.isRetail = false, true
GetCVar = origGetCVar

print("PASS: ActionStatus bounds, OverlayPlayerCastingBarFrame centering, and EditMode CastBar placement/recovery")
