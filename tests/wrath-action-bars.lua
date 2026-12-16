-- Model the reporter's 3840x2160 backing window with two 1920x1080 displays in the upper half.
local addon = {isLegacyWrath = true, clientBuild = "12340", API = {}, db = {enabled = true}}
local m = {companionTopology = true, topologyMode = "DUAL_DISPLAY", isSpanned = true,
    gameLeft = 1950, gameBottom = 1097, gameRight = 3900, gameTop = 2194,
    workspaceLeft = 0, workspaceBottom = 1097, workspaceRight = 1950, workspaceTop = 2194}
UIParent = {GetEffectiveScale = function() return 0.35 end,
    GetWidth = function() return 3900 end, GetHeight = function() return 2194 end}
local combat = false
InCombatLockdown = function() return combat end
addon.Viewport = {GetMetrics = function() return m end}
for _, name in ipairs({"Core/WorkspaceRegions.lua", "Core/MainhandGeometry.lua", "Core/AddonResilience.lua", "Core/Bridges.lua",
    "Bridges/Shared/WrathActionBars.lua"}) do assert(loadfile(name))("Offhand", addon) end
local function bar(id, x, y, factor)
    local f = {id = id, x = x, y = y, shown = true, writes = 0, parent = UIParent}
    function f:GetNumPoints() return 1 end
    function f:GetPoint() return "BOTTOM", self.parent, "BOTTOM", self.x, self.y end
    function f:GetParent() return UIParent end
    function f:SetPoint(p, parent, rp, nx, ny)
        assert(not combat and p == "BOTTOM" and rp == p and parent == UIParent)
        self.x, self.y, self.writes = nx, ny, self.writes + 1
    end
    function f:IsShown() return self.shown end
    function f:GetEffectiveScale() return 0.35 * factor end
    function f:GetLeft() return 1950 / factor + self.x - 200 end
    function f:GetTop() return self.y + 40 end
    function f:GetWidth() return 400 end
    function f:GetHeight() return 40 end
    return f
end
local a, b = bar(1, 0, 0, 0.8), bar(1, -510, 41.75, 1)
local float = bar(2, -1000, 1400, 1)
local hidden = bar(3, 0, 0, 1)
hidden.shown = false
local attached = bar(4, 0, 0, 1)
attached.parent = a
Dominos = {Frame = {GetAll = function() return pairs({a, float, hidden, attached, menu = {}}) end}}
local module = {actionbars = {b}}
b.module = module
Bartender4 = {GetModule = function(_, name, silent) assert(name == "ActionBars" and silent); return module end}
local bars = addon.WrathActionBars
combat = true
bars:Update(m)
assert(a.writes == 0 and b.writes == 0)
combat = false
bars:Update(m)
for _, f in ipairs({a, b}) do
    local left, top, width, height = addon.WorkspaceRegions:FrameRect(f)
    assert(f.writes == 1 and left >= m.gameLeft and left + width <= m.gameRight
        and top - height >= m.gameBottom and top <= m.gameTop)
end
bars:Update(m)
assert(a.writes == 1 and b.writes == 1 and float.writes == 0 and hidden.writes == 0 and attached.writes == 0)
-- Drag the second provider's bar to a new visible location, then restore the native window.
b.x, b.y = 450, 1300
bars:Update()
assert(a.x == 0 and a.y == 0 and b.x == 450 and b.y == 1300 and b.writes == 1)
-- The report is read-only and includes the provider's actual display surface.
local lines = {}
function addon:Print(fmt, ...) lines[#lines + 1] = string.format(fmt, ...) end
IsAddOnLoaded = function() return 1 end
GetAddOnMetadata = function(name) return name == "Dominos" and "1.16.2" or "4.4.2" end
for _, f in ipairs({a, b, float, attached, hidden}) do
    f.IsVisible = f.IsShown
    f.GetAlpha = function() return 1 end
end
a.header = {IsVisible = function() return false end, GetAlpha = function() return 0 end}
bars:Report()
assert(table.concat(lines, "\n"):find("Dominos 1 | visible=false | alpha=0.00", 1, true))
assert(a.writes == 2 and b.writes == 1)
Bartender4.GetModule = function() error("provider changed") end
bars:Update(m)
assert(a.writes == 3, "a broken Bartender4 must not stop Dominos discovery")
bars:Update()
assert(a.writes == 4 and a.x == 0 and a.y == 0)
print("PASS: stock Wrath Dominos and Bartender4 bar geometry, UI scale, ownership, combat and Restore")
