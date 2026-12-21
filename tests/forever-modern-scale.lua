-- Simulated Forever 1.60.1.71542. The recorded maximized window had a
-- 0.64 UIParent scale (1200 UI units high), while uiScale reported 1.
local root, writes, controller, external = 0.64, 0, false, false
UIParent = {
    GetScale = function() return root end,
    SetScale = function(_, value) root, writes = value, writes + 1 end,
}
GetBuildInfo = function() return "1.60.1", "71542", "", 16001 end
GetCVar = function(key) if key == "uiScale" then return "1" end end
SetCVar = function(key) error("unexpected CVar write " .. key) end
InCombatLockdown = function() return false end
local metrics = {
    isSpanned = true, physicalWidth = 5120, physicalHeight = 1440,
    gamePixelWidth = 2560, gamePixelHeight = 1440,
}
local function loadProfile(account, forever)
    OffhandDB, OffhandCharDB = account, {}
    local addon = {isForever = forever ~= false}
    assert(loadfile("Core/Config.lua"))("Offhand", addon)
    assert(loadfile("Core/Viewport.lua"))("Offhand", addon)
    assert(loadfile("Core/MainhandCompatibility.lua"))("Offhand", addon)
    assert(loadfile("UI/Controls.lua"))("Offhand", addon)
    addon:InitializeConfig()
    addon.Viewport.GetMetrics = function() return metrics end
    addon.IsGamepadUIEnabled = function() return controller end
    addon.Bridges = {HasRole = function(_, role) return role == "hud.controller" and external end}
    addon.db.enabled = true
    return addon
end
local function near(a, b)
    assert(math.abs(a - b) < 0.00001, tostring(a) .. " expected " .. tostring(b))
end
local function check(addon, expected)
    addon.Viewport:ApplyGlobalScale()
    near(root, expected)
end

for _, profile in ipairs({{}, {hudScale = 0.70, hudScaleExplicit = false}}) do
    root, writes = 0.64, 0
    local addon = loadProfile(profile)
    local controls = addon.UIControls
    check(addon, 0.64)
    near(controls.GetHUDScale(), 0.64)
    root = 0.83
    check(addon, 0.83)
    assert(writes == 0, "default changed the native scale during an equal-height span")

    -- Restore a formerly manual value without capturing it as the baseline.
    controls.SetHUDScale(0.70)
    check(addon, 0.70)
    local button, refreshed = {}, 0
    function button:SetScript(event, callback) self[event] = callback end
    addon.ApplyFullLayout = function() check(addon, 0.83) end
    controls.BindNativeHUDScaleReset(button, function()
        refreshed = refreshed + 1
        near(controls.GetHUDScale(), 0.83)
    end)
    button:OnClick()
    assert(refreshed == 1 and not addon.db.hudScaleExplicit, "reset retained a manual override")
    -- A 70% preset selection counts even when native already displayed 70%.
    root = 0.70
    addon.ApplyFullLayout = function() check(addon, 0.70) end
    controls.SelectHUDScale({GetValue = function() return 0.70 end}, 0.70)
    assert(addon.db.hudScaleExplicit, "clicking an unchanged preset retained automatic scaling")
    controls.SetHUDScale(nil)
    root = 0.64
    metrics.physicalHeight = 2560
    check(addon, 0.36)
    local count = writes
    for i = 1, 10 do check(addon, 0.36) end
    assert(writes == count, "repeated display events compounded the scale")
    near(controls.GetHUDScale(), 0.64)
    metrics.physicalHeight = 1440
    check(addon, 0.64)

    -- Honor a new external owner even when Offhand last supplied a
    -- geometry-corrected value, and preserve it through a subsequent unspan.
    metrics.physicalHeight = 2560
    check(addon, 0.36)
    root = 0.8
    check(addon, 0.45)
    metrics.isSpanned = false
    check(addon, 0.8)
    metrics.isSpanned, metrics.physicalHeight = true, 1440
    root = 0.64

    controller = true
    check(addon, 0.70)
    controller, external = false, true
    check(addon, 0.70)
    external = false
    check(addon, 0.64)
    controls.SetHUDScale(0.70)
    check(addon, 0.70)
    root = 0.64
    addon = loadProfile(OffhandDB)
    check(addon, 0.70)
    metrics.isSpanned = false
    check(addon, 0.64)
    metrics.isSpanned = true
end
-- Pre-54 profiles retain the UI-unit seam. Already-upgraded auto profiles
-- remain eligible for manual recovery, including a rounded 70% thumb.
root = .62
metrics.physicalWidth = 4480
local existing = loadProfile({hudScale=.70,firstRunComplete=true})
assert(existing:IsSetupComplete() and existing:IsWelcomeDismissed())
assert(existing.db.hudScaleExplicit)
check(existing,.70)
local boundary = metrics.gamePixelWidth*768/metrics.physicalHeight
assert(boundary/root < 2010 and boundary/.62 > 2010)
root = .62
local reloaded=loadProfile(OffhandDB)
assert(reloaded:IsSetupComplete() and reloaded:IsWelcomeDismissed() and not reloaded:GetOnboardingResumeStep())
check(reloaded,.70)
root = .62
local auto = loadProfile({hudScale=.70,hudScaleExplicit=false,firstRunComplete=true})
check(auto,.62)
auto.ApplyFullLayout = function() check(auto,.70) end
auto.UIControls.SelectHUDScale({GetValue=function() return .69999999 end},.70)
assert(auto.db.hudScaleExplicit and auto:IsSetupComplete())
root = .62
check(loadProfile(OffhandDB),.70)
root = .62
local a = loadProfile({profiles={Default={hudScale=.70}, Alt={enabled=true,hudScale=.65},
    Auto={enabled=true,hudScale=.70,hudScaleExplicit=false}, Manual={enabled=true,hudScale=.85,hudScaleExplicit=false}}})
assert(OffhandDB.profiles.Alt.hudScaleExplicit and not OffhandDB.profiles.Auto.hudScaleExplicit)
a.Print=function() end
a.ApplyFullLayout=function(self) self.Viewport:ApplyGlobalScale() end
assert(not a:CopyProfile("Default") and a.db.hudScaleExplicit)
assert(a:CopyProfile("Alt") and a.db.hudScaleExplicit)
near(root,.65)
a:SetProfile("Auto")
near(root,.62)
a:SetProfile("Manual")
near(root,.85)
a:SetProfile("New")
near(root,.62)
assert(not a.db.hudScaleExplicit and a:CopyProfile("Alt"))
near(root,.65)
a:ResetConfig()
near(root,.62)
assert(not a.db.hudScaleExplicit and OffhandDB.profiles.Alt.hudScaleExplicit)
check(loadProfile({hudScale = 0.65}), 0.65)
root = 0.64
check(loadProfile({}, false), 0.70)
print("PASS: Forever native scale, resizing, user changes, explicit overrides and controller isolation")
