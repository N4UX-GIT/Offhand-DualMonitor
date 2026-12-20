-- Forever 71542 centers EditModeManagerFrame on UIParent during ShowUIPanel.
-- Observe the completed call before any timer or recovery ticker runs.
local combat, controller
local observers = {}
local function postShow(frame)
    for _, observe in ipairs(observers) do observe(frame) end
end
function InCombatLockdown() return combat end
function ShowUIPanel() end
function hooksecurefunc(name, fn)
    assert(type(name) == "string", "must not install handlers on Blizzard frames")
    if name == "ShowUIPanel" then observers[#observers + 1] = fn end
end
C_Timer = { After = function() end }
local width = 5120
UIParent = {
    GetWidth = function() return width end,
    GetHeight = function() return 1440 end,
    GetEffectiveScale = function() return 1 end,
}
local metrics = {
    isSpanned = true, gameLeft = 2560, gameRight = 5120, gameBottom = 0, gameTop = 1440,
    workspaceLeft = 0, workspaceRight = 2560, workspaceBottom = 0, workspaceTop = 1440,
}
local addon = {
    isForever = true, db = { enabled = true },
    Mainhand = { IsControllerLayout = function() return controller end },
    Viewport = { GetMetrics = function() return metrics end },
}
for _, file in ipairs({ "HUDCompatibility", "HUDTransientPolicy", "HUDRecovery",
    "HUDTransientFrames", "SeamRedirect" }) do
    assert(loadfile("Core/" .. file .. ".lua"))("Offhand", addon)
end
local manager = { writes = 0, shown = true }
EditModeManagerFrame = manager
function manager:IsForbidden() return self.forbidden end
function manager:IsProtected() return self.protected end
function manager:IsUserPlaced() return self.user end
function manager:IsShown() return self.shown end
function manager:GetParent() return UIParent end
function manager:GetPoint() return unpack(self.point) end
function manager:GetNumPoints() return 1 end
function manager:GetWidth() return 612 end
function manager:GetHeight() return 903 end
function manager:GetLeft() return width / 2 + self.point[4] - 306 end
function manager:GetBottom() return (self.point[1] == "TOP" and 537 or 268.5) + self.point[5] end
function manager:ClearAllPoints() self.point = nil end
function manager:SetPoint(...)
    self.point, self.writes = { ... }, self.writes + 1
end
function manager:open()
    self.point = { "TOP", UIParent, "TOP", 0, -140 }
    postShow(self)
end
addon.HUD:HookFrames()
local count = #observers
addon.HUD:HookFrames()
assert(count == #observers, "duplicate panel observer")
manager:open()
assert(manager:GetLeft() == 3534 and manager:GetBottom() == 268.5 and manager.writes == 1)
postShow(manager)
addon.HUD:UpdateForeverEditModeControlsRecovery()
assert(manager.writes == 1, "the existing ticker must not move a recovered panel")
for _, flag in ipairs({ "user", "forbidden", "protected" }) do
    manager[flag] = true
    manager:open()
    manager[flag] = nil
end
controller = true
manager:open()
controller, combat = nil, true
manager:open()
combat, addon.db.autoRecoverEditModeControls = nil, false
manager:open()
addon.db.autoRecoverEditModeControls, addon._displayGeometryTransitionActive = nil, true
manager:open()
addon._displayGeometryTransitionActive, metrics.isSpanned = nil, false
manager:open()
metrics.isSpanned = true
EditModeLayoutDialog = { IsShown = function() return true end }
manager:open()
EditModeLayoutDialog = nil
manager.point[4] = 120
postShow(manager)
assert(manager.writes == 1 and manager.point[4] == 120, "unconfirmed or custom position was touched")
-- An unequal span can fully contain the native window in the workspace.
width = 6400
metrics.gameLeft, metrics.gameRight = 0, 2560
metrics.workspaceLeft, metrics.workspaceRight = 2560, 6400
manager:open()
assert(manager.writes == 2 and manager:GetLeft() == 974)
print("Forever Edit Mode entry passed")
