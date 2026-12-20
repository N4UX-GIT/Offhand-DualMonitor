-- Only stock.py supplies a temporary tree of hash-checked inputs. Keep
-- vendor code in a separate environment from Offhand's UI and profiles.
local root, configure = ...
local function idle() end
local ns = {
    CORE = "core", DB = {db = {profile = {layout = {}, layouts = {}}}}, StyleRegistry = {kit = {}},
    Combat = {WhenCalm = idle, InLockdown = idle},
    Compat = {EditMode = {OnLayouts = idle, IsReady = idle}, Minimap = {OnDrawn = idle}, Systems = {OnPlaced = idle}},
    Events = {On = idle, Send = idle, RegisterEvent = idle}, Diag = {Record = idle},
    Secret = {CanAccess = function() return true end}, Scheduler = {Debounce = idle},
    Pure = {Schema = {DEFAULT_LAYOUT = "centered"}},
}
local w, h, scale
local parent = {
    GetSize = function() return w / scale, h / scale end,
    GetEffectiveScale = function() return 768 * scale / h end,
}
local env = setmetatable({
    UIParent = parent, GetPhysicalScreenSize = function() return w, h end,
    InCombatLockdown = function() return false end,
    CreateFrame = function()
        return {SetAllPoints = idle, SetPoint = idle, ClearAllPoints = idle, SetSize = idle, SetWidth = idle}
    end,
}, {__index = _G})
env._G = env
local function loadSource(path)
    setfenv(assert(loadfile(root .. "/" .. path .. ".lua")), env)("DefaultUIPlusPlus", ns)
end
loadSource("Pure/LayoutMath")
loadSource("Pure/MoverMath")
for _, name in ipairs({"Base", "Classic", "Centered", "Bottom", "Focused", "Side", "Compact",
                       "RoleTank", "RoleHealer", "RoleDamage"}) do loadSource("Layout/Presets/" .. name) end
loadSource("Layout/Zones")
if configure then configure(ns) end
loadSource("Layout/Layout")
local layout = ns.Layout
layout.Scale = {GameScale = parent.GetEffectiveScale, PixelsPerUnit = function() return scale end}
return function(name, width, height, px)
    w, h, scale = width, height, px
    layout:SetArrangement("fixture", "layout", name)
    layout:SetArrangement("fixture", "units", name == "classic" and "topleft" or "around")
    layout:SetArrangement("fixture", "menu", name == "classic" and "in" or "out")
    layout:SetArrangement("fixture", "smallBars", "stance")
    layout:SetArrangement("fixture", "gridShown", "on")
    layout:SetArrangement("fixture", "meter", "classic")
    local solved = layout.Zones:Compute()
    assert(not solved.mainhand)
    local result, anchors = {}, {}
    for key, p in pairs(solved.placements) do
        if solved.zones[p.zone] and not p.hang then
            local b = ns.Pure.LayoutMath.Resolve(solved.zones[p.zone], p.point, p.relPoint, p.x, p.y, p.width, p.height)
            result[key] = {b.left, b.bottom, p.width, p.height}
            anchors[key] = {zone = solved.zones[p.zone], point = p.point, relative = p.relPoint, x = p.x, y = p.y}
        end
    end
    -- Match Core/Bridge.lua's api:Screen() on narrow and stacked spans.
    return result, anchors, ns.Pure.LayoutMath.AspectClass(width, height)
end
