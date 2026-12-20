--[[
    EllesmereUI Unlock Mode "Center on Screen" while spanned (Bridges/EllesmereUI/Windows.lua).

    The vendor surface is modelled on EllesmereUI 9.4 (EUI_UnlockMode_Movers.lua
    CreateMover/BuildCogMenu/MakeActionItem, EUI_UnlockMode_Tools.lua NudgeMover,
    EllesmereUI_PixelPerfect.lua ToPixels/FromPixels): movers and cog buttons are
    anonymous children of EllesmereUnlockMode, the cog menu is an anonymous child
    anchored TOPLEFT to the cog button's BOTTOMLEFT and rebuilt (new item buttons)
    on every open, and every move goes through EllesmereUI._unlockNudge.
--]]

local combat = false
InCombatLockdown = function() return combat end
local screenWidth = 3840
UIParent = {
    GetWidth = function() return screenWidth end,
    GetHeight = function() return 1080 end,
    GetEffectiveScale = function() return 1 end,
}
C_Timer = { NewTicker = function() return {} end, After = function() end }

local rect = { left = 0, right = 1920, bottom = 0, top = 1080, isSpanned = true }
local addon = {
    isForever = true,
    db = { enabled = true },
    MainhandGeometry = { GetCurrentRect = function() return rect end },
}

-- Frames ------------------------------------------------------------------------
local Frame = {}
Frame.__index = Frame
local function NewFrame(kind, parent)
    local frame = setmetatable({ kind = kind, points = {}, children = {}, regions = {},
        scripts = {}, hooks = {}, shown = true }, Frame)
    if parent then frame:SetParent(parent) end
    return frame
end
function Frame:GetObjectType() return self.kind end
function Frame:SetParent(parent)
    if self.parent then
        for index, child in ipairs(self.parent.children) do
            if child == self then table.remove(self.parent.children, index) break end
        end
    end
    self.parent = parent
    if parent then table.insert(parent.children, self) end
end
function Frame:GetChildren() return unpack(self.children) end
function Frame:GetNumChildren() return #self.children end
function Frame:GetRegions() return unpack(self.regions) end
function Frame:SetPoint(point, relative, relativePoint, x, y)
    self.points[1] = { point, relative, relativePoint, x or 0, y or 0 }
end
function Frame:ClearAllPoints() self.points = {} end
function Frame:GetNumPoints() return #self.points end
function Frame:GetPoint(index)
    local p = self.points[index or 1]
    if p then return p[1], p[2], p[3], p[4], p[5] end
end
function Frame:Show() self.shown = true end
function Frame:Hide() self.shown = false end
function Frame:IsShown() return self.shown end
function Frame:IsVisible() return self.shown end
function Frame:SetScript(script, fn) self.scripts[script] = fn; self.hooks[script] = nil end
function Frame:HookScript(script, fn)
    self.hooks[script] = self.hooks[script] or {}
    table.insert(self.hooks[script], fn)
    self.hookCount = (self.hookCount or 0) + 1
end
function Frame:Click(button)
    if self.scripts.OnClick then self.scripts.OnClick(self, button) end
    for _, fn in ipairs(self.hooks.OnClick or {}) do fn(self, button) end
end
function Frame:GetEffectiveScale() return 1 end

local function NewLabel(owner, text)
    local label = { GetObjectType = function() return "FontString" end, GetText = function() return text end }
    table.insert(owner.regions, label)
end

-- Vendor model --------------------------------------------------------------------
local nudges = 0
EllesmereUI = {
    PP = { mult = 0.5 },
    L = function(text) return text end,
    _unlockRegisteredElements = {},
}
local PP = EllesmereUI.PP
function PP.ToPixels(coord)
    if coord == 0 then return 0 end
    return math.floor(coord / PP.mult + 0.5 + 0.001)
end
function PP.FromPixels(px)
    if px == 0 then return 0 end
    return px * PP.mult
end

local overlay = NewFrame("Frame")
EllesmereUnlockMode = overlay

-- A bar is one CENTER point on UIParent; its rectangle follows the offsets.
local function NewBar(width, x, y)
    local bar = NewFrame("Frame")
    bar.width = width
    bar:SetPoint("CENTER", UIParent, "CENTER", x, y)
    function bar:GetLeft()
        if self.noRect then return nil end
        return screenWidth / 2 + self.points[1][4] - self.width / 2
    end
    function bar:GetRight()
        if self.noRect then return nil end
        return self:GetLeft() + self.width
    end
    return bar
end

local function NudgeMover(dx, dy, mover)
    if combat then return end
    local element = mover.element
    nudges = nudges + 1
    if element.anchor then
        element.anchor.offsetX = element.anchor.offsetX + dx
        element.anchor.offsetY = element.anchor.offsetY + dy
    end
    local p = element.bar.points[1]
    element.bar:SetPoint(p[1], p[2], p[3], p[4] + dx, p[5] + dy)
    if element.stored.point == "CENTER" then
        element.stored.x, element.stored.y = element.stored.x + dx, element.stored.y + dy
    end
    mover:ClearAllPoints()
    mover:SetPoint("TOPLEFT", element.bar, "TOPLEFT", 0, 0)
end
EllesmereUI._unlockNudge = NudgeMover

-- Center on Screen, as MakeActionItem's onClick computes it. An EllesmereUI
-- that does not expose its nudge function still nudges through its own.
local function VendorCenter(mover)
    if combat then return end
    local element, pp = mover.element, EllesmereUI.PP
    if not pp.ToPixels or not pp.FromPixels then return end
    local nudge = EllesmereUI._unlockNudge or NudgeMover
    local curPx
    if not element.anchor and element.stored.point == "CENTER" then curPx = pp.ToPixels(element.stored.x) end
    if curPx == nil then
        local left, right = element.bar:GetLeft(), element.bar:GetRight()
        if not (left and right) then return end
        curPx = pp.ToPixels((left + right) * 0.5 - UIParent:GetWidth() * 0.5)
    end
    if curPx ~= 0 then nudge(pp.FromPixels(-curPx), 0, mover, true) end
    mover:ReanchorToBar()
end

local function NewMover(key, element)
    local mover = NewFrame("Button", overlay)
    local cog = NewFrame("Button", overlay)
    local menu
    mover._barKey, mover._cogBtn, mover.element = key, cog, element
    mover:SetPoint("TOPLEFT", element.bar, "TOPLEFT", 0, 0)
    function mover:ReanchorToBar() self.reanchors = (self.reanchors or 0) + 1 end
    local function Close() if menu then menu:Hide() end end
    local function Item(text, onClick)
        local item = NewFrame("Button", menu)
        NewLabel(item, text)
        item:SetScript("OnClick", function() Close(); onClick() end)
        return item
    end
    local function Build()
        if menu then
            for _, child in ipairs({ menu:GetChildren() }) do child:Hide(); child:SetParent(nil) end
        end
        menu = menu or NewFrame("Frame", overlay)
        menu:SetPoint("TOPLEFT", cog, "BOTTOMLEFT", 0, -2)
        Item("Element Options", function() end)
        -- A cog X step: the same nudge call with the same fourth argument.
        Item("X +1", function() EllesmereUI._unlockNudge(PP.FromPixels(1), 0, mover, true) end)
        Item(element.centerText or "Center on Screen", function() VendorCenter(mover) end)
        Item("Relative to Screen", function() end)
        menu:Show()
    end
    local function Toggle()
        if menu and menu:IsShown() then Close() else Build() end
    end
    cog:SetScript("OnClick", Toggle)
    mover._openCogMenu = Toggle
    mover:SetScript("OnClick", function(_, button)
        if button == "RightButton" then mover._openCogMenu() end
    end)
    function mover.Menu() return menu end
    function mover.ClickItem(text)
        for _, child in ipairs({ menu:GetChildren() }) do
            if child.regions[1].GetText() == text then child:Click("LeftButton") return end
        end
        error("no menu item " .. text)
    end
    return mover
end

local function Element(width, x, stored, anchor)
    return { bar = NewBar(width, x, 0), stored = stored, anchor = anchor }
end

dofile("tests/support/core-bridges.lua").Load(addon, { "Bridges/EllesmereUI/Bridge.lua",
    "Bridges/Shared/HUDGeometry.lua", "Bridges/EllesmereUI/Layout.lua", "Bridges/EllesmereUI/Windows.lua" })
local Windows = assert(addon.API.GetBridgeNamespace("EllesmereUI").Windows)

local function X(mover) return mover.element.bar.points[1][4] end
local function Y(mover) return mover.element.bar.points[1][5] end

-- Left Mainhand: the game rectangle's centre is 960 left of UIParent's.
local stored = Element(301, 150, { point = "CENTER", relPoint = "CENTER", x = 150, y = 40 })
stored.bar.points[1][5] = 40
local moverA = NewMover("EDB_1", stored)
-- Before the overlay is seen nothing is hooked: the vendor centres on UIParent.
moverA._cogBtn:Click("LeftButton")
moverA.ClickItem("Center on Screen")
assert(X(moverA) == 0 and stored.stored.x == 0, "the vendor action must centre on UIParent")
Windows:Refresh()
assert(moverA.hookCount == 1 and moverA._cogBtn.hookCount == 1, "each mover and cog button is hooked once")
Windows:Refresh(); Windows:Refresh()
assert(moverA.hookCount == 1 and moverA._cogBtn.hookCount == 1, "refreshes must not hook again")

nudges = 0
stored.stored.x = 150; stored.bar.points[1][4] = 150
moverA._cogBtn:Click("LeftButton")
moverA.ClickItem("Center on Screen")
assert(X(moverA) == -960 and stored.stored.x == -960 and nudges == 2,
    "left Mainhand: Center on Screen must end on the game rectangle's centre through the vendor nudge")
assert(Y(moverA) == 40 and stored.stored.y == 40, "the vertical position must stay")
assert(moverA.reanchors == 3, "the mover follows its bar after the further nudge")

-- A rebuilt menu has new items; the right-click opener is observed as well.
nudges = 0
stored.stored.x = -500; stored.bar.points[1][4] = -500
moverA:Click("RightButton")
moverA.ClickItem("Center on Screen")
assert(X(moverA) == -960 and nudges == 2, "the right-click cog menu must centre on Mainhand too")

-- Right Mainhand, an element stored at an edge point: the vendor's live path.
rect.left, rect.right = 1920, 3840
local edge = Element(300, -1200, { point = "TOPRIGHT", relPoint = "TOPRIGHT", x = -20, y = -20 })
local moverB = NewMover("EUI_Edge", edge)
Windows:Refresh()
nudges = 0
moverB._cogBtn:Click("LeftButton")
moverB.ClickItem("Center on Screen")
assert(X(moverB) == 960 and nudges == 2, "right Mainhand: an edge-stored element must end on the game centre")

-- An element linked to another element: the vendor's anchored path.
local linked = Element(200, 333, { point = "CENTER", relPoint = "CENTER", x = 0, y = 0 },
    { target = "EDB_1", offsetX = 333, offsetY = 0 })
local moverC = NewMover("EUI_Linked", linked)
Windows:Refresh()
moverC._cogBtn:Click("LeftButton")
moverC.ClickItem("Center on Screen")
assert(X(moverC) == 960 and linked.anchor.offsetX == 960, "a linked element must follow the vendor's anchored nudge")

-- An element already on UIParent's centre: the vendor does not nudge, Offhand does once.
nudges = 0
stored.stored.x = 0; stored.bar.points[1][4] = 0
moverA._cogBtn:Click("LeftButton")
moverA.ClickItem("Center on Screen")
assert(X(moverA) == 960 and nudges == 1, "an element already on UIParent's centre must move to Mainhand's")

-- Step nudges are never altered, including one that lands on UIParent's centre.
nudges = 0
stored.stored.x = -0.5; stored.bar.points[1][4] = -0.5
moverA._cogBtn:Click("LeftButton")
moverA.ClickItem("X +1")
assert(X(moverA) == 0 and nudges == 1, "a step nudge onto UIParent's centre must not be moved further")

-- A vendor action that stopped early (no rectangle) is left alone.
nudges = 0
stored.stored.point = "TOPLEFT"; stored.bar.points[1][4] = 77; stored.bar.noRect = true
moverA._cogBtn:Click("LeftButton")
moverA.ClickItem("Center on Screen")
assert(X(moverA) == 77 and nudges == 0, "an element the vendor did not centre must stay")
stored.bar.noRect = nil; stored.stored.point = "CENTER"

-- Not spanned, a game rectangle centred on UIParent (stacked displays), combat.
for _, case in ipairs({
    { label = "unspanned", setup = function() rect.isSpanned = false end },
    { label = "stacked", setup = function() rect.isSpanned, rect.left, rect.right = true, 0, screenWidth end },
}) do
    case.setup()
    nudges = 0
    stored.stored.x = 300; stored.bar.points[1][4] = 300
    moverA._cogBtn:Click("LeftButton")
    moverA.ClickItem("Center on Screen")
    assert(X(moverA) == 0 and nudges == 1, case.label .. ": only the vendor's own centring may run")
end
rect.left, rect.right = 0, 1920
nudges = 0
stored.stored.x = 300; stored.bar.points[1][4] = 300
moverA._cogBtn:Click("LeftButton")
combat = true
moverA.ClickItem("Center on Screen")
combat = false
assert(X(moverA) == 300 and nudges == 0, "nothing may move in combat")

-- An EllesmereUI without the surface: no nudge, no pixel helpers, an unknown
-- label, movers without a cog button. Nothing moves and nothing errors.
nudges = 0
EllesmereUI._unlockNudge = nil
moverA._cogBtn:Click("LeftButton")
moverA.ClickItem("Center on Screen")
assert(X(moverA) == 0 and nudges == 1, "without the exposed nudge only the vendor's own centring runs")
EllesmereUI._unlockNudge = NudgeMover
nudges = 0
stored.stored.x = 300; stored.bar.points[1][4] = 300
local toPixels = PP.ToPixels
PP.ToPixels = nil
moverA._cogBtn:Click("LeftButton")
moverA.ClickItem("Center on Screen")
assert(X(moverA) == 300 and nudges == 0, "without the pixel helpers nothing moves")
PP.ToPixels = toPixels
local renamed = Element(200, 120, { point = "CENTER", relPoint = "CENTER", x = 120, y = 0 })
renamed.centerText = "Centre"
local moverD = NewMover("EUI_Renamed", renamed)
Windows:Refresh()
moverD._cogBtn:Click("LeftButton")
moverD.ClickItem("Centre")
assert(X(moverD) == 0 and moverD.Menu().children[3].hookCount == nil,
    "an item without the known label must not be hooked")
local bare = NewFrame("Button", overlay)
bare._barKey = "EUI_Bare"
local cogless = NewFrame("Button", overlay)
cogless._barKey, cogless._openCogMenu = "EUI_Cogless", function() end
Windows:Refresh()
assert(bare.hookCount == nil and cogless.hookCount == nil, "frames without the mover surface must not be hooked")
-- 10.2 creates the lock after notifying listeners. Its scale changes
-- throughout the opening animation, so the centre offset must stay zero.
local onUnlock, pending, anchor = nil, nil, NewFrame("Frame")
addon.API.GetMainhandFrame = function() return anchor end
addon.Viewport = {GetMetrics = function() return rect end}
function EllesmereUI:RegisterUnlockModeListener(owner, fn) assert(owner == Windows); onUnlock = fn end
C_Timer.After = function(delay, fn) assert(delay == 0); pending = fn end
C_AddOns = {GetAddOnMetadata = function() return "10.2.2" end}
addon.API.GetBridgeNamespace("EllesmereUI").bridge:InitializePopupWindows()
onUnlock(true)
local animation = NewFrame("Frame", overlay)
local logo = NewFrame("Frame", animation)
function logo:GetParent() return self.parent end
animation._inner, animation._outer, animation._top, animation._sweepClip = {}, {}, {}, {}
animation._container = logo
function logo:GetWidth() return 411.9992065429688 end
function logo:GetHeight() return 412 end
function logo:IsForbidden() return false end
function logo:IsProtected() return false end
logo:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
pending()
assert(logo.points[1][2] == anchor and logo.points[1][4] == 0 and logo.points[1][5] == 0)
onUnlock(false); pending()
assert(logo.points[1][2] == UIParent)
rect.isSpanned = false; onUnlock(true); pending()
assert(logo.points[1][2] == UIParent)
rect.isSpanned = true; combat = true; onUnlock(true); pending(); combat = false
assert(logo.points[1][2] == UIParent)
onUnlock(true); pending()
logo:SetPoint("CENTER", UIParent, "CENTER", 10, 0)
onUnlock(false); pending()
assert(logo.points[1][4] == 10, "a changed anchor belongs to its current owner")
EllesmereUnlockMode = nil
Windows:Refresh()

print("PASS: EllesmereUI Center on Screen lands on the game rectangle's centre; steps, combat, unspanned and missing surface stay vendor-only")
