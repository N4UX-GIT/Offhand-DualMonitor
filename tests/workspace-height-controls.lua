-- Exercise the real mouse/keyboard capture and its lifetime without a live game.
StaticPopupDialogs = {}
local legacy, combat, cursorX, cursorY
function CreateFrame()
    local frame = {shown = true, scripts = {}, events = {}}
    function frame:SetSize(w, h) self.width, self.height = w, h end
    function frame:SetWidth(w) self.width = w end
    function frame:SetText(text) self.text = text end
    function frame:SetPoint(...) self.point = {...} end
    function frame:ClearAllPoints() self.point = nil end
    function frame:SetAllPoints(target) self.cover = target end
    function frame:SetFrameStrata(strata) self.strata = strata end
    function frame:SetEnabled(enabled) self.enabled = enabled end
    function frame:EnableMouse(enabled) self.mouse = enabled end
    function frame:EnableKeyboard(enabled) self.keyboard = enabled end
    if not legacy then
        function frame:SetPropagateKeyboardInput(enabled) self.propagate = enabled end
    end
    function frame:CreateFontString() return CreateFrame() end
    function frame:SetScript(event, fn) self.scripts[event] = fn end
    function frame:RegisterEvent(event) self.events[event] = true end
    function frame:UnregisterAllEvents() self.events = {} end
    function frame:IsVisible() return self.shown end
    function frame:Show() self.shown = true end
    function frame:Hide()
        if not self.shown then return end
        self.shown = false
        if self.scripts.OnHide then self.scripts.OnHide(self) end
    end
    return frame
end
UIParent = {GetEffectiveScale = function() return 0.5 end}
function GetCursorPosition() return cursorX, cursorY end
function InCombatLockdown() return combat end

local metrics = {
    isSpanned = true, manualCanvas = true, manualCanvasID = "canvas1",
    manualCanvasSource = "FANCYZONES", manualCanvasArrangement = "SIDE_BY_SIDE",
    physicalWidth = 4480, physicalHeight = 1440, screenWidth = 2240, screenHeight = 720,
    workspaceLeft = 0, workspaceRight = 960, workspaceBottom = 0, workspaceTop = 720,
    gameLeft = 960, gameRight = 2240, gameBottom = 0, gameTop = 720,
}
local live = metrics
local writes, applied = {}, 0
local accept = true
local addon = {db = {enabled = true, primaryPosition = "RIGHT"}, L = setmetatable({}, {
    __index = function(_, k) return k end,
}), Viewport = {GetMetrics = function() return live end}, ManualCanvas = {}}
function addon.ManualCanvas:SetWorkspaceVerticalBounds(m, bottom, top)
    writes[#writes + 1] = {m, bottom, top}
    return accept
end
assert(loadfile("UI/Controls.lua"))("Offhand", addon)
local function createRow()
    local row = addon.UIControls.CreateWorkspaceHeightControls(UIParent, function() applied = applied + 1 end)
    row:Refresh(live)
    return row
end
local row = createRow()
local function begin()
    row.measureButton.scripts.OnClick()
    local picker = row.picker
    assert(picker.shown and picker.keyboard and picker.mouse and picker.cover == UIParent)
    assert(picker.label.text == "WORKSPACE_HEIGHT_TOP", "a new capture must forget the previous top")
    assert(picker.panel.point[4] == (live.gameLeft + live.gameRight) / 2, "prompt must remain on Mainhand")
    return picker
end
local function click(picker, x, y, button)
    cursorX, cursorY = x * UIParent:GetEffectiveScale(), y * UIParent:GetEffectiveScale()
    picker.scripts.OnMouseDown(picker, button or "LeftButton")
end
local function released(picker)
    assert(not picker.shown and not picker.keyboard and not picker.mouse and not next(picker.events),
        "hiding must release all capture ownership")
end
local function copy(changes)
    local m = {}
    for k, v in pairs(metrics) do m[k] = v end
    for k, v in pairs(changes) do m[k] = v end
    return m
end

assert(row.measureButton.enabled and row.resetButton.enabled)
local p = begin()
assert(p.propagate == false and p.events.DISPLAY_SIZE_CHANGED)
click(p, 1050, 715)
click(p, 500, 0)
assert(p.label.text == "WORKSPACE_HEIGHT_TOP" and #writes == 0)
click(p, 10, 710)
assert(p.label.text == "WORKSPACE_HEIGHT_BOTTOM")
click(p, 400, 715)
click(p, 400, 710)
click(p, 400, 709.75) -- Less than one physical pixel below the first edge.
click(p, 970, 185)
assert(p.shown and #writes == 0 and applied == 0)
click(p, 850, 185)
assert(writes[1][1] == metrics and writes[1][2] == 185 and writes[1][3] == 710 and applied == 1)
released(p)
row.resetButton.scripts.OnClick()
assert(writes[2][1] == metrics and writes[2][2] == 0 and writes[2][3] == 720 and applied == 2)

for _, changed in ipairs({{manualCanvasID = "other"}, {manualCanvasSource = "MANUAL"},
        {physicalWidth = 4000}, {screenHeight = 721}, {workspaceLeft = 960},
        {workspaceBottom = 180}, {companionTopology = true}}) do
    p = begin()
    click(p, 200, 675)
    live = copy(changed)
    click(p, 300, 365)
    released(p)
    assert(#writes == 2 and applied == 2, "a changed layout must cancel the unfinished capture")
    live = metrics
end
p = begin()
row:Refresh(copy({manualCanvasArrangement = "STACKED"}))
released(p)
for _, m in ipairs({copy({isSpanned = false}), copy({manualCanvas = false}),
        copy({manualCanvasID = false}), copy({companionTopology = true}),
        copy({manualCanvasArrangement = "STACKED"})}) do
    live = m
    row:Refresh(m)
    assert(not row.measureButton.enabled and not row.resetButton.enabled)
    row.resetButton.scripts.OnClick()
    row.measureButton.scripts.OnClick()
    released(p)
end
live = metrics
for _, entry in ipairs({{"primaryPosition", "TOP"}, {"primaryPosition", "BOTTOM"},
        {"layoutPreset", "STACKED_VERTICAL"}, {"enabled", false}}) do
    local key, value = entry[1], entry[2]
    local previous = addon.db[key]
    addon.db[key] = value
    row:Refresh(metrics)
    assert(not row.measureButton.enabled and not row.resetButton.enabled)
    row.measureButton.scripts.OnClick()
    row.resetButton.scripts.OnClick()
    released(p)
    addon.db[key] = previous
end
assert(#writes == 2 and applied == 2)
row:Refresh(metrics)
for _, event in ipairs({"DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_LEAVING_WORLD"}) do
    p = begin()
    assert(p.events[event])
    p.scripts.OnEvent(p, event)
    released(p)
end
p = begin()
combat = true
row.scripts.OnEvent(row, "PLAYER_REGEN_DISABLED")
released(p)
assert(not row.measureButton.enabled)
combat = false
row.scripts.OnEvent(row, "PLAYER_REGEN_ENABLED")
assert(row.measureButton.enabled)
p = begin()
row:Hide()
released(p)
row:Show()
p = begin()
click(p, 1, 1, "RightButton")
released(p)
p = begin()
p.scripts.OnKeyDown(p, "ESCAPE")
released(p)
assert(#writes == 2 and applied == 2)

-- A classic frame lacks propagation control. Capture still consumes Escape and
-- releases its keyboard, and both edges can be selected on a right-hand Offhand.
legacy, addon.isLegacyWrath = true, true
addon.db.primaryPosition = "LEFT"
live = copy({manualCanvasSource = "MANUAL", workspaceLeft = 1280, workspaceRight = 2240,
    gameLeft = 0, gameRight = 1280})
row = createRow()
p = begin()
assert(not p.SetPropagateKeyboardInput)
click(p, 1900, 720)
p.scripts.OnKeyDown(p, "ESCAPE")
released(p)
p = begin()
click(p, 2000, 720)
click(p, 1500, 180)
assert(writes[3][1] == live and writes[3][2] == 180 and writes[3][3] == 720 and applied == 3)
released(p)
accept = false
p = begin()
click(p, 1300, 650)
click(p, 1800, 300)
released(p)
row.resetButton.scripts.OnClick()
assert(applied == 3, "rejection must not trigger an extra layout")
print("PASS: manual workspace edge capture, scaling, reset, and cancellation")
