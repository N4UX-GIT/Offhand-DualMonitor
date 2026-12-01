--[[
    EllesmereUI DataBars bars at the vendor's own default point follow the game
    rectangle (Bridges/EllesmereUI/Windows.lua, shared anchor fitter).

    The vendor model follows EllesmereUIDataBars 9.4 ApplyBarPosition: with no
    full length, no valid screen edge and a savedPos without a point the bar gets
    ClearAllPoints and SetPoint("CENTER", UIParent, "CENTER", 0, 0); a saved point
    is applied as stored. Unlock Mode links (ApplyAnchorPosition) write a
    UIParent point from the link and are reported by EllesmereUI.IsUnlockAnchored.
--]]

local combat = false
InCombatLockdown = function() return combat end
local screenWidth = 3840
UIParent = {
    GetWidth = function() return screenWidth end,
    GetHeight = function() return 1080 end,
    GetEffectiveScale = function() return 1 end,
}
C_Timer = { NewTicker = function() return {} end, After = function(_, fn) fn() end }
hooksecurefunc = function(target, method, fn)
    local original = target[method]
    target[method] = function(...)
        local result = original(...)
        fn(...)
        return result
    end
end

local rect = { left = 0, right = 1920, bottom = 0, top = 1080, isSpanned = true }
local geometryCallbacks = {}
local addon = {
    isForever = true,
    db = { enabled = true },
    MainhandGeometry = { GetCurrentRect = function() return rect end },
}

local Frame = {}
Frame.__index = Frame
local function NewBar(id)
    local bar = setmetatable({ points = {}, scripts = {}, scale = 1, writes = 0 }, Frame)
    _G["EllesmereUIDataBarsBar" .. id] = bar
    return bar
end
function Frame:SetPoint(point, relative, relativePoint, x, y)
    self.writes = self.writes + 1
    self.points[#self.points + 1] = { point, relative, relativePoint, x or 0, y or 0 }
end
function Frame:ClearAllPoints() self.points = {} end
function Frame:GetNumPoints() return #self.points end
function Frame:GetPoint(index)
    local p = self.points[index or 1]
    if p then return p[1], p[2], p[3], p[4], p[5] end
end
function Frame:GetEffectiveScale() return self.scale end
function Frame:IsProtected() return self.protected == true end
function Frame:IsForbidden() return false end
function Frame:HookScript(script, fn) self.scripts[script] = fn end

-- Vendor model -----------------------------------------------------------------------
local bars = {
    { id = 1 },                                                                   -- new bar
    { id = 2, savedPos = { point = "CENTER", relPoint = "CENTER", x = 0, y = 0 } }, -- saved at the centre
    { id = 3 },                                                                   -- linked in Unlock Mode
    { id = 4, lengthMode = "full" },                                              -- full length
}
local anchors = { EDB_3 = true }
local frames = {}
for _, cfg in ipairs(bars) do frames[cfg.id] = NewBar(cfg.id) end

local function ApplyBarPosition(id)
    local cfg, bar = nil, frames[id]
    for _, c in ipairs(bars) do if c.id == id then cfg = c end end
    if combat and bar:IsProtected() then return end
    bar:ClearAllPoints()
    if cfg.lengthMode == "full" then
        bar:SetPoint("LEFT", UIParent, "BOTTOMLEFT", 0, 540)
        bar:SetPoint("RIGHT", UIParent, "BOTTOMRIGHT", 0, 540)
    elseif cfg.savedPos and cfg.savedPos.point then
        local sp = cfg.savedPos
        bar:SetPoint(sp.point, UIParent, sp.relPoint or sp.point, sp.x or 0, sp.y or 0)
    else
        bar:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
    if anchors["EDB_" .. id] then
        -- ApplyAnchorPosition re-places a linked bar on UIParent from its link.
        bar:ClearAllPoints()
        bar:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
end

local dataBarsAddon = { db = { profile = { bars = bars } } }
EllesmereUI = {
    Lite = { GetAddon = function(name) if name == "EllesmereUIDataBars" then return dataBarsAddon end end },
    IsUnlockAnchored = function(key) return anchors[key] == true end,
}
for _, cfg in ipairs(bars) do ApplyBarPosition(cfg.id) end

local CoreBridges = dofile("tests/support/core-bridges.lua")
CoreBridges.Load(addon)
addon.API.RegisterGeometryCallback = function(owner, fn) geometryCallbacks[owner] = fn; return true end
local Bridges = CoreBridges.Load(addon, { "Bridges/Shared/DefaultAnchors.lua",
    "Bridges/EllesmereUI/Bridge.lua", "Bridges/EllesmereUI/Windows.lua" })
local geometry = assert(geometryCallbacks[addon.API.GetBridgeNamespace("EllesmereUI").DataBars],
    "the DataBars fitter must follow geometry changes")

local function X(id) return frames[id].points[1][4] end
local function Point(id) return frames[id].points[1] end
local function Snapshot(id)
    local copy = {}
    for i, p in ipairs(frames[id].points) do copy[i] = table.concat({ p[1], tostring(p[2]), p[3], p[4], p[5] }, ",") end
    return table.concat(copy, ";")
end
local saved2, linked3, full4 = Snapshot(2), Snapshot(3), Snapshot(4)

-- Left Mainhand: the game centre is 960 left of UIParent's.
Bridges:Refresh("tick")
assert(Point(1)[1] == "CENTER" and Point(1)[3] == "CENTER" and X(1) == -960 and Point(1)[5] == 0,
    "a bar at the vendor default must sit at the game rectangle's centre")
assert(Snapshot(2) == saved2 and Snapshot(3) == linked3 and Snapshot(4) == full4,
    "saved, linked and full-length bars must be untouched")

-- The vendor re-applies its default on every apply: the bar is back at once.
for _ = 1, 3 do ApplyBarPosition(1) end
assert(X(1) == -960 and #frames[1].points == 1, "repeated vendor re-apply must stay on the game centre")
ApplyBarPosition(2); ApplyBarPosition(3)
assert(Snapshot(2) == saved2 and Snapshot(3) == linked3, "re-applied saved and linked bars must stay untouched")

-- Right Mainhand, then the span ends.
rect.left, rect.right = 1920, 3840
Bridges:Refresh("tick")
assert(X(1) == 960, "right Mainhand: the bar must follow the game rectangle")
rect.isSpanned = false
assert(geometry() == true, "the geometry callback stays registered")
assert(X(1) == 0 and Snapshot(2) == saved2, "unspanned: the bar must return to the vendor default")
ApplyBarPosition(1)
Bridges:Refresh("tick")
assert(X(1) == 0, "unspanned: the vendor default must stay")
rect.isSpanned = true
Bridges:Refresh("tick")
assert(X(1) == 960, "spanned again: the bar must move again")

-- Unlock Mode owns every bar while it is open; a bar it saves is the player's.
EllesmereUI._unlockActive = true
ApplyBarPosition(1)
Bridges:Refresh("tick")
assert(X(1) == 0, "nothing may move while Unlock Mode is open")
EllesmereUI._unlockActive = nil
Bridges:Refresh("tick")
assert(X(1) == 960, "after Unlock Mode the default bar follows the game rectangle again")
bars[1].savedPos = { point = "CENTER", relPoint = "CENTER", x = 960, y = 0 }
rect.isSpanned = false
Bridges:Refresh("tick")
assert(X(1) == 960, "a bar saved where the fitter had put it must never be moved back")
bars[1].savedPos = nil
ApplyBarPosition(1)

-- A protected bar does not move in combat; the next refresh after combat moves it.
frames[1].protected = true
combat = true
Bridges:Refresh("tick")
assert(X(1) == 0, "a protected bar must not move in combat")
rect.isSpanned = true
Bridges:Refresh("tick")
assert(X(1) == 0, "a protected bar must not move in combat while spanned either")
combat = false
Bridges:Refresh("tick")
assert(X(1) == 960, "after combat the protected bar moves")

-- A bar created later is found from the profile; a deleted bar is left alone.
bars[#bars + 1] = { id = 5 }
frames[5] = NewBar(5)
ApplyBarPosition(5)
Bridges:Refresh("layout")
assert(X(5) == 960, "a new bar must be picked up from the profile")
table.remove(bars)
rect.isSpanned = false
Bridges:Refresh("tick")
assert(X(5) == 960, "a bar no longer in the profile is left alone")

-- No DataBars, or no EllesmereUI: nothing happens and nothing errors.
EllesmereUI.Lite = nil
Bridges:Refresh("tick")
EllesmereUI = nil
Bridges:Refresh("tick")
assert(not Bridges.errors.EllesmereUI, "missing vendor surface must be tolerated: " .. tostring(Bridges.errors.EllesmereUI))

print("PASS: DataBars bars at the vendor default follow the game rectangle; saved, linked, full, unlock and combat cases stay untouched")
