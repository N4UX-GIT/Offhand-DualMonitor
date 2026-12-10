-- Verify SettingsPanel recovery across UI scales and Init lifecycle events.
local combat = false
InCombatLockdown = function() return combat end
GetBuildInfo = function() return "1.60.1", "71346", "synthetic", 16001 end
GetLocale = function() return "enUS" end
UnitName = function() return "Tester" end
UnitFullName = function() return "Tester", "Realm" end
GetNormalizedRealmName = function() return "Realm" end
GetScreenWidth = function() return 3840 end
GetScreenHeight = function() return 1080 end
GetPhysicalScreenSize = function() return 3840, 1080 end
strtrim = function(s) return s:match("^%s*(.-)%s*$") end
strsplit = function(_, s) return s:match("^(%S+)%s*(.*)$") end
StaticPopupDialogs, SlashCmdList, UISpecialFrames = {}, {}, {}

local cvars = { gxWindow = "1", gxMaximize = "0" }
GetCVar = function(key) return cvars[key] end
SetCVar = function(key, value) cvars[key] = tostring(value) end
RegisterCVar = function(key, value) if cvars[key] == nil then cvars[key] = value end end

local uiParentScale = 0.711
local metrics = {
    isSpanned = false,
    gameLeft = 0, gameRight = 3840, gameBottom = 0, gameTop = 1080,
    gameWidth = 3840, gameHeight = 1080,
    workspaceLeft = 0, workspaceRight = 0, workspaceBottom = 0, workspaceTop = 0,
}

local frames = {}
local function Widget(kind, name, parent, template)
    local f = {
        kind = kind, name = name, parent = parent, template = template,
        shown = true, enabled = true, scripts = {}, children = {}, points = {},
        scale = 1, width = 100, height = 24, text = "", offset = 0,
    }
    function f:RegisterEvent() end
    function f:SetScript(event, fn) self.scripts[event] = fn end
    function f:HookScript() end
    function f:CreateFontString() return Widget("FontString", nil, self) end
    function f:CreateTexture() return Widget("Texture", nil, self) end
    function f:SetFontString(label) self.label = label end
    function f:GetFontString() return self.label or self end
    function f:SetNormalFontObject() end
    function f:SetHighlightFontObject() end
    function f:SetDisabledFontObject() end
    function f:SetWordWrap() end
    function f:SetSize(w, h)
        self.width, self.height = w, h
        self.setSizeCalls = (self.setSizeCalls or 0) + 1
    end
    function f:SetWidth(w) self.width = w end
    function f:SetHeight(h) self.height = h end
    function f:GetWidth() return self.width end
    function f:GetHeight() return self.height end
    function f:GetSize() return self.width, self.height end
    function f:SetScale(s) self.scale = s end
    function f:GetScale() return self.scale end
    function f:GetEffectiveScale() return self.scale * uiParentScale end
    function f:GetLeft() return self.left end
    function f:GetBottom() return self.bottom end
    function f:GetEffectiveAlpha() return 1 end
    function f:ClearAllPoints() self.points = {} end
    function f:SetPoint(point, rel, relPoint, x, y)
        self.points[#self.points + 1] = { point, rel, relPoint, x or 0, y or 0 }
    end
    function f:GetPoint(i) return unpack(self.points[i or 1] or {}) end
    function f:SetText(text) self.text = tostring(text or "") end
    function f:GetText() return self.text end
    function f:SetEnabled(enabled) self.enabled = enabled end
    function f:IsEnabled() return self.enabled end
    function f:IsShown() return self.shown end
    function f:IsVisible() return self.shown end
    function f:Show() self.shown = true end
    function f:Hide() self.shown = false end
    function f:SetUserPlaced(v)
        self.userPlaced = v == true
        self.setUserPlacedCalls = (self.setUserPlacedCalls or 0) + 1
    end
    function f:IsUserPlaced() return self.userPlaced == true end
    function f:IsForbidden() return self.forbidden == true end
    function f:IsProtected() return self.protected == true end
    if name then
        _G[name] = f
        frames[name] = f
    end
    if parent then parent.children[#parent.children + 1] = f end
    return f
end

CreateFrame = Widget
UIParent = Widget("Frame", "UIParent")
UIParent:SetSize(3840, 1080)
function UIParent:GetEffectiveScale() return uiParentScale end

local timers = {}
C_Timer = {
    After = function(_, fn) fn() end,
    NewTimer = function(_, fn)
        local t = { Cancel = function() t.cancelled = true end, fire = fn }
        timers[#timers + 1] = t
        return t
    end,
}

local prints = {}
local externalMark = false
OffhandDB, OffhandCharDB = { enabled = true }, {}
local addon = {}
assert(loadfile("Core/Init.lua"))("Offhand", addon)
addon.isForever, addon.isRetail = true, false
addon.db = OffhandDB
addon.Viewport = { GetMetrics = function() return metrics end }
addon.Bridges = { HasExternalMoverMark = function() return externalMark end }
addon.ApplyFullLayout = function() end
addon.IsGamepadUIEnabled = function() return false end
addon.IsBlizzardInputReserved = function() return false end
addon.Print = function(_, msg) prints[#prints + 1] = msg end
assert(loadfile("Locales/enUS.lua"))("Offhand", addon)
assert(loadfile("Core/Recovery.lua"))("Offhand", addon)

local panel = Widget("Frame", "SettingsPanel")
panel:SetSize(920, 724)
panel.setSizeCalls = 0
panel.userPlaced = true
panel.setUserPlacedCalls = 0

-- 1. Healthy SettingsPanel performs zero writes across all UI scales.
for _, scale in ipairs({ 0.39375, 0.711, 1.0 }) do
    uiParentScale = scale
    assert(not addon.Recovery:RepairSettingsPanelSize(true),
        "healthy 920x724 SettingsPanel must not trigger repair")
    assert(panel.setSizeCalls == 0 and panel.setUserPlacedCalls == 0)
end

-- 2. Shrunken SettingsPanel is restored to 920x724 even at scaled UIParent (0.711 / 0.39375).
uiParentScale = 0.711
panel.width, panel.height = 510, 385
panel.shown = false
assert(addon.Recovery:RepairSettingsPanelSize(true))
assert(panel.width == 920 and panel.height == 724 and not panel.userPlaced
    and #prints == 1 and prints[1]:find("920x724", 1, true),
    "shrunken SettingsPanel must restore to 920x724 and clear userPlaced")

-- Repeated repair check is a no-op once healthy.
assert(not addon.Recovery:RepairSettingsPanelSize(true))
assert(panel.setSizeCalls == 1)

-- 3. Guards: combat, forbidden, protected, external mover, and non-Retail/non-Forever clients leave panel alone.
panel.width, panel.height = 500, 400
combat = true
assert(not addon.Recovery:RepairSettingsPanelSize(true) and panel.width == 500)
combat = false
panel.forbidden = true
assert(not addon.Recovery:RepairSettingsPanelSize(true) and panel.width == 500)
panel.forbidden = false
panel.protected = true
assert(not addon.Recovery:RepairSettingsPanelSize(true) and panel.width == 500)
panel.protected = false
externalMark = true
assert(not addon.Recovery:RepairSettingsPanelSize(true) and panel.width == 500)
externalMark = false
addon.isForever = false
assert(not addon.Recovery:RepairSettingsPanelSize(true) and panel.width == 500)
addon.isForever = true

-- 4. Shown off-screen shrunken SettingsPanel is both resized and re-centered.
metrics.isSpanned = true
panel.shown = true
panel.left, panel.bottom = -2000, -2000
panel.points = {}
assert(addon.Recovery:RepairSettingsPanelSize(false))
assert(panel.width == 920 and panel.height == 724
    and panel.points[1] and panel.points[1][1] == "CENTER",
    "shown off-screen shrunken SettingsPanel must re-center")

-- 5. Init PLAYER_LOGIN and UI_SCALE_CHANGED automatically invoke RepairSettingsPanelSize.
local ev = assert(frames.OffhandEventFrame)
panel.width, panel.height = 500, 380
panel.shown = false
ev.scripts.OnEvent(ev, "PLAYER_LOGIN")
assert(panel.width == 920 and panel.height == 724,
    "PLAYER_LOGIN must repair a shrunken SettingsPanel automatically")

panel.width, panel.height = 505, 390
ev.scripts.OnEvent(ev, "UI_SCALE_CHANGED")
assert(#timers > 0 and timers[#timers].fire)
timers[#timers].fire()
assert(panel.width == 920 and panel.height == 724,
    "Settled UI_SCALE_CHANGED must repair a shrunken SettingsPanel automatically")

print("PASS: SettingsPanel size recovery across UI scales and Init events verified")

