local function copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, child in pairs(value) do result[key] = copy(child) end
    return result
end

CopyTable = copy
date = function() return "today" end
InCombatLockdown = function() return false end
CreateFrame = function() return {RegisterEvent = function() end, SetScript = function() end} end
UIParent = {GetEffectiveScale = function() return 0.8 end}
local signature = "right"
local offhand = {isLegacyWrath = true, API = {RegisterGeometryCallback = function() end}, Mainhand = {}}
local rect = {left = 800, bottom = 50, width = 1200, height = 700,
    screenWidth = 2400, screenHeight = 1200, isSpanned = true}
local function loadBridge()
    assert(loadfile("Core/Bridges.lua"))("Offhand", offhand)
    offhand.API.GetMainhandRect = function() return offhand.Mainhand:GetRect() end
    offhand.API.GetGeometrySignature = function() return signature end
    assert(loadfile("Bridges/DragonUI/Layout.lua"))("Offhand", offhand)
    return assert(offhand.Bridges:Get("DragonUI"))
end
offhand.Mainhand.GetRect = function() return rect end
local bridge = loadBridge()
assert(not bridge:GetProvider())
local working = {version = 1, widgets = {
    player = {anchor = "TOPLEFT", posX = 10, posY = -10},
    minimap = {anchor = "TOPRIGHT", posX = -6, posY = -6},
    buffs = {anchor = "TOPRIGHT", posX = -100, posY = -15, custom_position = false}},
    lootroll = {anchor = "BOTTOM", x = 0, y = 10}}
local store = {["Offhand Mainhand"] = {user = true}}
local native = {currentName = "Original"}
function native:GetStore() return store end
function native:UniqueName(base) return store[base] and base .. " (2)" or base end
function native:Snapshot() return copy(working) end
function native:Restore(snapshot) working = copy(snapshot) return true end
function native:RefreshPanel() end
function native:Apply() return true end
function native:Load(name)
    self:Restore(store[name].data)
    if self.fail then return false end
    self.currentName = name
    return true
end
DragonUI = {db = {profile = {}, GetCurrentProfile = function() return "fixture" end},
    EditableFrames = {player = {frame = {GetEffectiveScale = function() return 0.4 end}}},
    EditorMode = {IsActive = function(self) return self.active end}, PositionPresets = native}
OffhandCharDB = {}
DragonUI.EditorMode.active = true
assert(select(2, bridge:Generate(rect)) == "open")
DragonUI.EditorMode.active = false
native.fail = true
assert(select(2, bridge:Generate(rect)) == "save")
assert(not store["Offhand Mainhand (2)"] and native.currentName == "Original" and working.widgets.player.posX == 10)
native.fail = false
local ok, name, count = bridge:Generate(rect)
assert(ok and count == 4 and store["Offhand Mainhand"].user)
assert(working.widgets.player.posX == 1610 and working.widgets.player.posY == -910)
assert(working.widgets.minimap.posX == -406 and working.widgets.buffs.posX == -500 and working.widgets.buffs.custom_position)
assert(working.lootroll.x == 200 and working.lootroll.y == 60)
assert(select(2, bridge:Generate(rect)) == name and working.widgets.player.posX == 1610)
local shifted = copy(rect)
shifted.left = shifted.left - 100
signature = "shifted"
working.widgets.player.posX = working.widgets.player.posX + 8
bridge:Update(shifted)
assert(working.widgets.player.posX == 1418 and store[name].data.widgets.player.posX == 1410)
signature = "right"
bridge:Update(rect)
assert(working.widgets.player.posX == 1618)
native.currentName = nil
bridge:Update(rect)
assert(native.currentName == name)
bridge:Update({isSpanned = false})
assert(native.currentName == "Original" and working.widgets.player.posX == 10)
bridge:Update(rect)
assert(native.currentName == name and working.widgets.player.posX == 1618)
native.currentName = "Manual selection"
bridge:Update({isSpanned = false})
assert(native.currentName == "Manual selection" and not OffhandCharDB.dragonUILayout.resume)

MainMenuBar, MinimapCluster, ContainerFrame1 = {}, {}, {}
local modules = {}
function DragonUI:IsModuleEnabled(name) return modules[name] end
assert(loadfile("Core/HUDCompatibility.lua"))("Offhand", offhand)
local hud = offhand.HUDCompatibility
assert(not hud.HasCustomActionBarAddon() and not hud.HasCustomMinimapAddon() and not hud.HasCustomBagAddon())
modules.mainbars, modules.minimap, modules.bagster = true, true, true
assert(hud.HasCustomActionBarAddon() and hud.HasCustomMinimapAddon() and hud.HasCustomBagAddon())
DragonUI.UF = {IsEnabled = function(name) return name == "player" end}
assert(hud.IsBridgeOwnedHUDFrame({}, "PlayerFrame") and not hud.IsBridgeOwnedHUDFrame({}, "TargetFrame"))

-- Only a current Companion observation can resume the preset synchronously.
local function checkFirstEntry(observed, enabled, spanned, expectedImmediate, restored)
    local onEvent, delayed
    CreateFrame = function() return {
        RegisterEvent = function() end,
        SetScript = function(_, _, callback) onEvent = callback end,
    } end
    C_Timer = {NewTimer = function(_, callback)
        delayed = callback
        return {Cancel = function() end}
    end}
    hooksecurefunc = function() end
    offhand.db = {enabled = enabled}
    offhand.Viewport = {observedWrathTopology = observed, observedWrathRestore = restored}
    local current = {isSpanned = spanned}
    offhand.Mainhand.GetRect = function() return current end
    local bridge = loadBridge()
    local calls = 0
    bridge.Update = function(_, r)
        assert(r == current)
        calls = calls + 1
    end
    onEvent(nil, "PLAYER_ENTERING_WORLD")
    assert(calls == expectedImmediate)
    delayed()
    assert(calls == expectedImmediate + 1)
    onEvent(nil, "PLAYER_ENTERING_WORLD")
    assert(calls == expectedImmediate + 1)
end
OffhandCompanionTopology = {}
checkFirstEntry(OffhandCompanionTopology, true, true, 1)
checkFirstEntry({}, true, true, 0)
checkFirstEntry(nil, true, true, 0)
checkFirstEntry(OffhandCompanionTopology, false, true, 0)
checkFirstEntry(OffhandCompanionTopology, true, false, 0)
checkFirstEntry(nil, true, false, 1, OffhandCompanionTopology)
checkFirstEntry(nil, true, false, 0, {})
checkFirstEntry(nil, true, true, 0, OffhandCompanionTopology)
checkFirstEntry(nil, false, false, 0, OffhandCompanionTopology)
OffhandCompanionTopology = nil
checkFirstEntry(nil, true, false, 0)
