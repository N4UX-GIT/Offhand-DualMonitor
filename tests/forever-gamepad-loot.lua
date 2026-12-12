-- Native loot bounds, ownership exclusions, and bounded opening observation.
-- This models geometry/lifecycle decisions, not native focus or taint safety.
local rect = { left = 1440, right = 4000, bottom = 0, top = 1440,
    width = 2560, height = 1440, isSpanned = true }
local gamepad, combat = true, false
UIParent = { GetEffectiveScale = function() return 1 end,
    GetWidth = function() return 4000 end, GetHeight = function() return 2560 end }
LootFrameMixin = { Open = function() end, FocusGamepad = function() end }
local function loot()
    local f = { left = 1400, top = 900, width = 220, height = 290,
        scale = 1, isOpen = true, shown = true, writes = 0,
        Open = LootFrameMixin.Open, FocusGamepad = LootFrameMixin.FocusGamepad }
    function f:IsForbidden() return self.forbidden end
    function f:IsProtected() return self.protected end
    function f:IsUserPlaced() return self.userPlaced end
    function f:IsShown() return self.shown end
    function f:GetParent() return UIParent end
    function f:GetEffectiveScale() return self.scale end
    function f:GetLeft() return self.left end
    function f:GetTop() return self.top end
    function f:GetWidth() return self.width end
    function f:GetHeight() return self.height end
    function f:ClearAllPoints() self.writes = self.writes + 1 end
    function f:SetPoint(point, relative, relativePoint, x, y)
        assert(point == "TOPLEFT" and relative == UIParent and relativePoint == "BOTTOMLEFT")
        self.writes = self.writes + 1
        self.left, self.top = x, y
    end
    setmetatable(f, { __index = function(_, name)
        if name == "SetScript" or name == "HookScript" or name == "SetScale"
            or name == "SetMovable" or name == "Show" or name == "Hide" then
            return function() error("must not mutate native loot lifecycle") end
        end
    end })
    return f
end
local addon = { isForever = true, db = { enabled = true },
    Mainhand = { GetRect = function() return rect end },
    MainhandGeometry = { Number = tonumber, IsPlayerCombatRestricted = function() return combat end },
    MainhandCompatibility = { IsNativeGamepadInterface = function() return gamepad end } }
assert(loadfile("Core/MainhandGamepad.lua"))("Offhand", addon)
dofile("tests/support/core-bridges.lua").Load(addon, { "Bridges/ConsolePort/Bridge.lua" })
local function correct(expected, reason)
    local moved, status = addon.Mainhand:ConstrainForeverGamepadLoot()
    assert(moved == expected and (not reason or reason == status),
        "unexpected loot correction: " .. tostring(status))
end
LootFrame = loot()
correct(true, "clamped")
assert(LootFrame.left == 1448 and LootFrame.top == 900, "left seam must use the smallest correction")
correct(false, "contained")
assert(LootFrame.writes == 2, "contained loot must not receive repeated anchor writes")

-- All four edges, mirrored/stacked Mainhand, and differing frame/UIParent scales.
for _, geometry in ipairs({
    { 1440, 0, 4000, 1440 }, { 0, 1120, 1440, 2560 }, { 0, 0, 1920, 1080 },
}) do
    rect.left, rect.bottom, rect.right, rect.top = unpack(geometry)
    rect.width, rect.height = rect.right - rect.left, rect.top - rect.bottom
    for _, scale in ipairs({ 0.5, 1, 1.5 }) do
        for _, edge in ipairs({ "left", "right", "top", "bottom" }) do
            LootFrame = loot()
            LootFrame.scale = scale
            LootFrame.left, LootFrame.top = (rect.left + 100) / scale, (rect.top - 100) / scale
            if edge == "left" then LootFrame.left = (rect.left - 30) / scale end
            if edge == "right" then LootFrame.left = (rect.right - 10) / scale end
            if edge == "top" then LootFrame.top = (rect.top + 30) / scale end
            if edge == "bottom" then LootFrame.top = (rect.bottom + 10) / scale end
            correct(true, "clamped")
            local left, top = LootFrame.left * scale, LootFrame.top * scale
            assert(left >= rect.left and left + LootFrame.width * scale <= rect.right
                and top <= rect.top and top - LootFrame.height * scale >= rect.bottom,
                "loot overflow at " .. edge)
        end
    end
end
UIParent.GetEffectiveScale = function() return 0.5 end
LootFrame = loot()
LootFrame.left, LootFrame.top = -20, 200
correct(true, "clamped")
assert(LootFrame.left * 2 == rect.left + 8, "inherited UIParent scale was ignored")
UIParent.GetEffectiveScale = function() return 1 end

for field, reason in pairs({ forbidden = "forbidden", protected = "protected",
    userPlaced = "external-owner", isInEditMode = "edit-mode" }) do
    LootFrame = loot()
    LootFrame[field] = true
    correct(false, reason)
    assert(LootFrame.writes == 0, "excluded loot root was written")
end
LootFrame = loot()
LootFrame.editModeManuallyShown = true
LootFrame.left = -20
correct(true, "clamped")
LootFrame = loot()
LootFrame.Open = function() end
correct(false, "external-owner")
LootFrame = loot()
LootFrame.FocusGamepad = function() end
correct(false, "external-owner")
LootFrame = loot()
LootFrame.isOpen = false
correct(false, "hidden")
LootFrame.shown = false
correct(false, "hidden")
LootFrame = loot()
EditModeManagerFrame = { IsShown = function() return true end }
correct(false, "edit-mode")
EditModeManagerFrame = nil
combat = true
correct(false, "combat")
combat, gamepad = false, false
correct(false, "inactive")
gamepad, addon.isForever = true, false
correct(false, "inactive")
addon.isForever, addon.db.enabled = true, false
correct(false, "inactive")
addon.db.enabled, rect.isSpanned = true, false
correct(false, "span")
rect.isSpanned = true
ConsolePort = {}
correct(false, "inactive")
ConsolePort = nil
LootFrame = loot()
LootFrame.width = rect.width + 1
correct(false, "oversized")
LootFrame = loot()
LootFrame.scale = 0
correct(false, "geometry")
LootFrame = loot()
LootFrame.top = 0 / 0
correct(false, "geometry")
LootFrame = loot()
issecretvalue = function(value) return value == LootFrame.left end
correct(false, "geometry")
issecretvalue = nil

-- The local padded span has 1671 pixels below Mainhand. A wide localized
-- footer must fit with the Items list, including its native left inset.
rect.left, rect.bottom, rect.right, rect.top = 1440, 1671, 4000, 3111
rect.width, rect.height = 2560, 1440
for _, scale in ipairs({0.5, 1, 1.5}) do
    LootFrame = loot()
    LootFrame.scale = scale
    local footer = loot()
    footer.width, footer.height, footer.scale = 380, 52, scale
    LootFrame.gamepadFooter = {inputLegend = footer}
    correct(true, "centered")
    assert(math.abs((LootFrame.left + 383 / 2) * scale - 2720) < 0.01)
    assert(math.abs((LootFrame.top - 342 / 2) * scale - 2391) < 0.01)
    correct(false, "contained")
    assert(LootFrame.writes == 2)
end

-- An addon-owned controller watches only opening, never installs native hooks.
rect.left, rect.bottom, rect.right, rect.top = 1440, 0, 4000, 1440
rect.width, rect.height = 2560, 1440
local controller = { scripts = {}, events = {} }
function controller:SetScript(event, fn) self.scripts[event] = fn end
function controller:RegisterEvent(event) self.events[event] = true end
CreateFrame = function() return controller end
GamepadMainMenuFrame = { GetWidth = function() return 600 end,
    GetHeight = function() return 600 end, ClearAllPoints = function() end, SetPoint = function() end }
addon.Mainhand.CenterForeverGamepadMainMenu = function() end
addon.Mainhand.CenterForeverGamepadDestinationPanels = function() end
addon.Mainhand.CenterForeverGamepadReticle = function() end
assert(addon.Mainhand:EnableForeverGamepadMainMenuAdapter())
assert(controller.events.PLAYER_REGEN_DISABLED)
local combatCaptures = 0
addon.WorkspaceBehavior = {CaptureGamepadCombatBindings = function() combatCaptures = combatCaptures + 1 end}
controller.scripts.OnEvent(controller, "PLAYER_REGEN_DISABLED")
gamepad = false
controller.scripts.OnEvent(controller, "PLAYER_REGEN_DISABLED")
gamepad = true
assert(combatCaptures == 1, "only native gamepad mode needs the combat entry snapshot")
assert(controller.events.LOOT_OPENED and controller.events.LOOT_CLOSED)
controller.scripts.OnUpdate(controller, 1.1) -- initial interface settlement
LootFrame = loot()
controller.scripts.OnUpdate(controller, 0.1)
assert(LootFrame.writes == 0, "idle observer must not inspect/move loot without an open event")
controller.scripts.OnEvent(controller, "LOOT_OPENED")
assert(LootFrame.writes == 0, "do not reposition during native opening")
controller.scripts.OnUpdate(controller, 0.005)
assert(LootFrame.writes == 2, "first render update must not wait for the panel timer")
controller.scripts.OnUpdate(controller, 0.6)
LootFrame.left = -20
controller.scripts.OnUpdate(controller, 1)
assert(LootFrame.writes == 2, "observer must stop after the opening interval")
controller.scripts.OnEvent(controller, "LOOT_OPENED")
controller.scripts.OnEvent(controller, "LOOT_CLOSED")
controller.scripts.OnUpdate(controller, 0.1)
assert(LootFrame.writes == 2, "closed loot must cancel pending correction")
controller.scripts.OnEvent(controller, "LOOT_OPENED")
controller.scripts.OnUpdate(controller, 0.6)
assert(LootFrame.writes == 2, "a stalled frame must not apply an expired correction")
controller.scripts.OnEvent(controller, "LOOT_OPENED")
gamepad = false
controller.scripts.OnUpdate(controller, 0.1)
gamepad = true
controller.scripts.OnUpdate(controller, 0.1)
controller.scripts.OnUpdate(controller, 1.1)
assert(LootFrame.writes == 2, "interface changes must cancel pending correction")
assert(LootFrame.SetPoint and addon.Mainhand:GetForeverGamepadLootDiagnostics())
local legend = loot()
GamepadPersistentInputLegend = legend
legend.x, legend.y, legend.scale = 5, -5, 0.5
function legend:GetNumPoints() return 1 end
function legend:GetPoint() return "TOPLEFT", UIParent, "TOPLEFT", self.x, self.y end
function legend:SetPoint(p, rel, edge, x, y)
    assert(p == "TOPLEFT" and rel == UIParent and edge == "TOPLEFT")
    self.x, self.y, self.writes = x, y, self.writes + 1
end
local function update() controller.scripts.OnUpdate(controller, 1.1) end
legend.protected = true
update()
legend.protected, combat = false, true
update()
assert(legend.writes == 0)
combat = false
update(); update()
assert(legend.x == 2885 and legend.y == -2245 and legend.writes == 1)
rect.isSpanned = false
update()
assert(legend.x == 5 and legend.y == -5 and legend.writes == 2)
rect.isSpanned = true
update()
legend.x = 30
update()
gamepad = false
update(); update()
assert(legend.x == 30 and legend.writes == 3, "leave a third-party anchor alone")

-- The editor and the alternate action bar have independent UIParent points.
local function editorPart(parent, point, y)
    local f = loot()
    f.x, f.y, f.point, f.protected = 0, y, point, true
    function f:GetParent() return parent end
    function f:GetNumPoints() return 1 end
    function f:GetPoint() return self.point, UIParent, self.point, self.x, self.y end
    function f:SetPoint(p, rel, edge, x, nextY)
        assert(not combat and p == point and rel == UIParent and edge == point)
        self.x, self.y, self.writes = x, nextY, self.writes + 1
    end
    return f
end
gamepad = true
update(); update()
do
    local bag = loot()
    ContainerFrameCombinedBags = bag
    function bag:GetBottom() return self.bottom end
    bag.bottom, bag.height = 300, 400
    local function row()
        local f = loot()
        f.y, f.height = 0, 44
        function f:GetParent() return bag end
        function f:GetNumPoints() return 1 end
        function f:GetPoint() return "TOPLEFT", bag, "BOTTOMLEFT", 0, self.y end
        function f:SetPoint(p, parent, edge, x, y)
            assert(not combat and p == "TOPLEFT" and parent == bag and edge == "BOTTOMLEFT" and x == 0)
            self.y, self.writes = y, self.writes + 1
        end
        return f
    end
    local normal, search, hint = row(), row(), loot()
    bag.gamepadFooter, bag.ContainerFrameBagItemSearchBoxFooterinputLegend = {inputLegend=normal}, search
    bag.FocusJumpHint, normal.shown = hint, false
    update()
    assert(search.y == -16 and normal.y == 0, "leave room for the focus button")
    normal.shown, normal.scale = true, 0.5
    update(); update()
    assert(search.writes == 1 and normal.y == -128 and normal.writes == 1, "separate search and bag actions once")
    search.shown, hint.shown, combat = false, false, true
    update()
    assert(search.y == -16 and normal.y == -128, "defer through combat")
    combat = false
    update()
    assert(search.y == 0 and normal.y == 0, "restore when the conflict ends")
    bag.bottom, search.shown = 2, true
    update()
    assert(search.y - search.height >= bag.height + 30 and normal.y * normal.scale - 22 > search.y,
        "a bottom-docked bag needs both rows above the drag handle")
    normal.y, rect.isSpanned = 12, false
    update()
    assert(normal.y == 12 and search.y == 0, "release only our own offsets")
    rect.isSpanned, ContainerFrameCombinedBags = true, nil
end
local editor = editorPart(UIParent, "CENTER", 0)
local page = editorPart(editor, "BOTTOM", 25)
GamepadActionBarEditFrame, editor.PageUnit = editor, page
controller.scripts.OnUpdate(controller, 0.005)
assert(editor.x == 720 and editor.y == -560 and page.x == 720 and page.y == 25)
update()
assert(editor.writes == 1 and page.writes == 1)
UIParent.GetWidth = function() return 5440 end
UIParent.GetHeight = function() return 4225 end
rect.bottom, rect.top = 1671, 3111
combat = true
update()
assert(editor.writes == 1 and page.writes == 1)
combat = false
update()
assert(editor.x == 0 and editor.y == 278.5 and page.x == 0 and page.y == 1696)
editor.scale, page.scale = 0.5, 0.5
rect.left, rect.right = 0, 2560
update()
assert(editor.x == -2880 and editor.y == 557 and page.x == -2880 and page.y == 3367)
editor.shown = false
update()
assert(editor.x == 0 and editor.y == 0 and page.x == 0 and page.y == 25)
editor.shown, editor.forbidden = true, true
update()
assert(editor.x == 0 and page.x == 0)
editor.forbidden, editor.point, page.userPlaced = false, "TOP", true
update()
assert(editor.x == 0 and page.x == 0)
editor.point, page.userPlaced = "CENTER", false
update()
assert(editor.x == -2880 and page.x == -2880)
page.x, rect.isSpanned = 44, false
update()
assert(editor.x == 0 and page.x == 44, "restore only anchors still owned by Offhand")
page.x, page.y, rect.isSpanned, ConsolePort = 0, 25, true, {}
update()
assert(editor.x == 0 and page.x == 0, "yield to ConsolePort")
ConsolePort, EditModeManagerFrame = nil, { IsShown = function() return true end }
update()
assert(editor.x == 0 and page.x == 0, "skip HUD Edit Mode")
EditModeManagerFrame = nil
update()
assert(editor.x == -2880 and page.x == -2880)
gamepad = false
update()
assert(editor.x == -2880 and page.x == -2880, "do not write during a mode transition")
update()
assert(editor.x == 0 and page.y == 25, "restore after leaving Gamepad UI")
-- CatalogShopMixin uses a screen-relative point and refits to the whole
-- window on every show. The footer needs space outside the frame.
editor.shown, gamepad = false, true
update(); update()
local shop = loot()
shop.width, shop.height, shop.x, shop.y = 1615, 932, 0, 20
shop.protected, shop.scales = true, 0
function shop:GetNumPoints() return 1 end
function shop:GetPoint() return "CENTER", self.relative, "CENTER", self.x, self.y end
function shop:GetScale() return self.scale end
function shop:SetScale(s)
    assert(not combat)
    self.scale, self.scales = s, self.scales + 1
end
function shop:SetPoint(p, rel, edge, x, y)
    assert(not combat and p == "CENTER" and rel == self.relative and edge == "CENTER")
    self.x, self.y, self.writes = x, y, self.writes + 1
end
function shop:ClearAllPoints() error("do not detach the Store") end
function shop:SetAttribute() error("never operate the Store") end
CatalogShopFrame = shop
UIParent.GetWidth = function() return 4000 end
UIParent.GetHeight = function() return 2560 end
rect.left, rect.bottom, rect.right, rect.top = 1440, 6, 4000, 1446
controller.scripts.OnUpdate(controller, 0.005)
assert(shop.x == 720 and shop.y == -534 and shop.scale == 1)
update()
assert(shop.writes == 1 and shop.scales == 0)
shop.shown = false
update()
assert(shop.x == 0 and shop.y == 20)
shop.relative, shop.shown, combat = UIParent, true, true
rect.left, rect.bottom, rect.right, rect.top = 0, 1100, 1280, 1820
rect.width, rect.height = 1280, 720
update()
assert(shop.writes == 2 and shop.scales == 0)
combat = false
update(); update()
assert(shop.scale == 720 / 1032 and shop.scales == 1)
assert(math.abs(shop.x * shop.scale + 1360) < 0.01)
assert(math.abs((shop.y - 20) * shop.scale - 180) < 0.01)
assert(shop.writes == 3 and addon.Mainhand:GetForeverGamepadDestinationPanelDiagnostics():find("CatalogShopFrame:centered"))
rect.isSpanned = false
update()
assert(shop.x == 0 and shop.y == 20 and shop.scale == 1)
rect.isSpanned, shop.forbidden = true, true
update()
shop.forbidden, shop.x = false, 19
update()
shop.x, shop.scale = 0, 0.8
update()
assert(shop.writes == 4 and shop.scales == 2, "respect custom Store placement and scale")
shop.scale, ConsolePort = 1, {}
update()
assert(shop.writes == 4 and shop.scales == 2)
print("PASS: Forever loot opening, hints, action-bar editor and catalog placement")
