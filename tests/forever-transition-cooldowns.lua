-- Forever CooldownViewerSettingsDialogs.xml inherits the 320x150 layout
-- and 320x370 import templates. Both anchor to the center of UIParent.
local width, combat = 5120, false
UIParent = {
    GetWidth = function() return width end,
    GetHeight = function() return 1440 end,
    GetEffectiveScale = function() return 1 end,
}
function InCombatLockdown() return combat end
local right = {
    isSpanned = true, gameLeft = 2560, gameRight = 5120, gameBottom = 0, gameTop = 1440,
    workspaceLeft = 0, workspaceRight = 2560, workspaceBottom = 0, workspaceTop = 1440,
}
local left = {
    isSpanned = true, gameLeft = 0, gameRight = 2560, gameBottom = 0, gameTop = 1440,
    workspaceLeft = 2560, workspaceRight = 5120, workspaceBottom = 0, workspaceTop = 1440,
}
local metrics = right
local addon = {
    isForever = true, HUD = {}, db = { enabled = true, seamRedirect = true },
    Viewport = { GetMetrics = function() return metrics end },
}
for _, file in ipairs({ "HUDCompatibility", "HUDTransientPolicy", "HUDRecovery",
    "HUDTransientFrames", "SeamRedirect" }) do
    assert(loadfile("Core/" .. file .. ".lua"))("Offhand", addon)
end
local function dialog(height)
    local f = { point = { "CENTER", UIParent, "CENTER", 0, 0 }, shown = true, writes = 0 }
    function f:GetWidth() return 320 end
    function f:GetHeight() return height end
    function f:GetLeft() return (self.point[3] == "CENTER" and width/2 or 0) + self.point[4] - 160 end
    function f:GetBottom() return (self.point[3] == "CENTER" and 720 or 0) + self.point[5] - height/2 end
    function f:GetPoint() return unpack(self.point) end
    function f:GetNumPoints() return #self.point > 0 and 1 or 0 end
    function f:ClearAllPoints()
        self.writes = self.writes + 1
        self.point = {}
    end
    function f:SetPoint(...)
        self.writes = self.writes + 1
        self.point = {...}
    end
    function f:IsShown() return self.shown end
    function f:IsUserPlaced() return self.placed end
    function f:GetEffectiveScale() return 1 end
    function f:GetParent() return UIParent end
    function f:check(x, writes)
        assert(self:GetLeft() == x - 160 and self:GetBottom() == 720 - height/2,
            "expected center " .. x .. ", observed " .. (self:GetLeft() + 160))
        assert(self.writes == writes, "unexpected anchor churn: " .. self.writes)
    end
    return f
end
local hud = addon.HUD
-- The fast recovery ticker can run before the next transient discovery
-- when a dialog loads on demand. Either ordering must preserve ownership.
hud:PositionMainhandTransientFrames()
local layout, import = dialog(150), dialog(370)
CooldownViewerLayoutDialog = layout
hud:UpdateForeverEditModeControlsRecovery()
layout:check(3840, 2)
CooldownViewerImportLayoutDialog = import
hud:PositionMainhandTransientFrames()
hud:UpdateForeverEditModeControlsRecovery()
layout:check(3840, 2)
import:check(3840, 2)
metrics, combat = left, true
hud:UpdateForeverEditModeControlsRecovery()
hud:PositionMainhandTransientFrames()
layout:check(3840, 2)
import:check(3840, 2)
combat = false
hud:UpdateForeverEditModeControlsRecovery()
hud:PositionMainhandTransientFrames()
layout:check(1280, 4)
import:check(1280, 4)

-- Hidden dialogs can reopen after a window restore. Reset the native point,
-- not just the coordinates for the previous single-monitor resolution.
import.shown = false
width, metrics = 2560, { isSpanned = false, gameLeft = 0, gameRight = 2560, gameBottom = 0, gameTop = 1440 }
hud:PositionMainhandTransientFrames()
hud:UpdateForeverEditModeControlsRecovery()
import.shown = true
for _, f in ipairs({ layout, import }) do
    f:check(1280, 6)
    assert(f.point[3] == "CENTER" and f.point[4] == 0 and f.point[5] == 0)
end
-- The native center can fit entirely on a larger workspace. Only
-- intentionally placed dialogs should stay there.
width = 6400
metrics = {
    isSpanned = true, gameLeft = 3840, gameRight = 6400, gameBottom = 0, gameTop = 1440,
    workspaceLeft = 0, workspaceRight = 3840, workspaceBottom = 0, workspaceTop = 1440,
}
layout.placed = true
layout.point = { "CENTER", UIParent, "CENTER", -1800, 0 }
hud:PositionMainhandTransientFrames()
hud:UpdateForeverEditModeControlsRecovery()
layout:check(1400, 6)
import:check(5120, 8)
print("Forever cooldown dialog transitions passed")
