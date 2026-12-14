local addon = {isForever = true, db = {enabled = true}}
local combat, gamepad, message
local roots, controls = {}, {}
local parent = {GetEffectiveScale = function() return 1 end,
    IsProtected = function() return false end, IsForbidden = function() return false end,
    GetSourceLocation = function() return "" end, GetHighestFrameLevel = function() return 1 end,
    GetNumChildren = function() return #roots end, GetChildren = function() return unpack(roots) end}
UIParent = parent
UIPanelWindows = {}
ADD, DONE, NONE = "Add", "Done", "None"
local loaded = {ExampleAddon = true, Platynator = true, ForeverDungeonJournal = true,
    DaylightUI = true, DaylightUI_InfoPanel = true, DaylightUI_UnitFrames = true, EllesmereUIChat = true}
C_Timer = {NewTicker = function() error("unexpected ticker in the selection fixture") end}
C_AddOns = {IsAddOnLoaded = function(name) return loaded[name] == true end,
    GetNumAddOns = function() return 0 end, GetAddOnInfo = function() end}
InCombatLockdown = function() return combat end
CreateFrame = function(kind, _, owner)
    local function Noop() end
    local control = {kind = kind, owner = owner, scripts = {}, SetFrameStrata = Noop,
        SetFrameLevel = Noop, SetBackdrop = Noop, SetBackdropColor = Noop, SetBackdropBorderColor = Noop,
        SetPoint = Noop, ClearAllPoints = Noop, SetSize = Noop, SetWidth = Noop,
        RegisterForClicks = Noop, RegisterEvent = Noop, SetEnabled = Noop}
    function control:EnableMouse(flag) self.mouseEnabled = flag end
    function control:CreateFontString()
        return {SetPoint = Noop, SetJustifyH = Noop, SetWidth = Noop,
            SetText = function(font, value) font.text = value end}
    end
    function control:SetScript(key, handler) self.scripts[key] = handler end
    function control:SetText(label) self.label = label end
    function control:Show() self.shown = true end
    function control:Hide()
        self.shown = false
        if self.scripts.OnHide then self.scripts.OnHide(self) end
    end
    controls[#controls + 1] = control
    return control
end

local metrics = {
    isSpanned = true, gameLeft = 500, gameBottom = 0, gameRight = 1000, gameTop = 600,
    workspaceLeft = 0, workspaceBottom = 0, workspaceWidth = 500, workspaceHeight = 600,
}
addon.Viewport = {GetMetrics = function() return metrics end}
addon.UIControls = {StyleSurface = function() end}
function addon:IsGamepadUIEnabled() return gamepad end
function addon:Print(text, ...) message = string.format(text, ...) end
for _, file in ipairs({"Locales/enUS.lua", "Core/WorkspaceRegions.lua", "Core/HUDCompatibility.lua",
    "Core/CanvasCompatibility.lua", "Core/AddonWindowCatalog.lua", "Core/AddonResilience.lua", "Core/Bridges.lua",
    "Core/CanvasAddonEscape.lua", "Core/LearnedAddonWindows.lua", "Bridges/EllesmereUI/Bridge.lua",
    "Bridges/ForeverDungeonJournal/Bridge.lua", "Bridges/Platynator/Bridge.lua",
    "UI/AddonWindowSelection.lua"}) do
    assert(loadfile(file))("Offhand", addon)
end
addon.API.RegisterGeometryCallback = function() end
_G.Offhand = addon
_G.DaylightUI = {Movers = {unlocked = false}}
_G.SlashCmdList = {}
assert(loadfile("Bridges/DaylightUI/Core.lua"))("Offhand", addon)
assert(loadfile("Bridges/DaylightUI/Init.lua"))("Offhand", addon)
local windows, selection = addon.LearnedAddonWindows, addon.AddonWindowSelection

local function Frame(name, frameParent)
    local frame = {shown = true, parent = frameParent or parent, children = {}, writes = 0,
        source = "Interface\\AddOns\\ExampleAddon\\Settings.lua:12", width = 300, height = 400,
        scale = 0.5, points = {{"TOPLEFT", parent, "BOTTOMLEFT", 1200, 1000}}}
    function frame:GetName() return name end
    function frame:GetParent() return self.parent end
    function frame:GetObjectType() return "Frame" end
    function frame:IsMovable() return true end
    function frame:GetSourceLocation() return self.source end
    function frame:IsProtected() return self.protected == true end
    function frame:IsForbidden() return false end
    function frame:IsVisible() return self.shown end
    function frame:IsShown() return self.shown end
    function frame:GetEffectiveAlpha() return 1 end
    function frame:GetFrameStrata() return "MEDIUM" end
    function frame:GetHighestFrameLevel(allChildren) assert(allChildren); return 12 end
    function frame:IsUserPlaced() return true end
    function frame:GetChildren() return unpack(self.children) end
    function frame:GetNumChildren() return #self.children end
    function frame:GetNumPoints() return #self.points end
    function frame:GetPoint(i) return unpack(self.points[i]) end
    function frame:GetLeft() return self.points[1][4] end
    function frame:GetTop() return self.points[1][5] end
    function frame:GetWidth() return self.width end
    function frame:GetHeight() return self.height end
    function frame:GetEffectiveScale() return self.scale end
    function frame:ClearAllPoints() self.points = {} end
    function frame:SetPoint(...)
        self.writes = self.writes + 1
        if self.failNextWrite then self.failNextWrite = nil; error("rejected anchor") end
        self.points = {{...}}
    end
    if name then _G[name] = frame end
    if not frameParent then roots[#roots + 1] = frame end
    return frame
end

local frame = Frame("ExampleConfigFrame")
local child = Frame(nil, frame)
frame.children = {child}
Frame(nil)
local function FindButton(name)
    for _, control in ipairs(controls) do
        if control.shown and control.window and control.window.name == name then return control end
    end
end
local function FindToolbar()
    for _, control in ipairs(controls) do
        if control.shown and control.hint then return control end
    end
end
local target
local function Pick()
    selection:Stop()
    windows:Run("")
    target = assert(FindButton("ExampleConfigFrame"), "the ordinary movable root should be highlighted")
end
local function Accept()
    target.scripts.OnClick(target)
end
local function Reject()
    selection:Stop()
    windows:Run("")
    assert(not FindButton("ExampleConfigFrame"))
    selection:Stop()
end

Pick()
windows:Run("")
assert(not target.shown and not FindToolbar(), "toggling off must remove the toolbar and selection hitboxes")
Accept()
assert(frame.writes == 0 and addon.db.learnedAddonWindows == nil, "leaving mode without clicking must not move a window")
Pick()
frame.points[1][4] = 1220
Accept()
assert(frame.writes == 0 and addon.db.learnedAddonWindows == nil, "a moved window must be highlighted again before saving")
frame.points[1][4] = 1200
Pick()
frame.failNextWrite = true
Accept()
assert(frame:GetLeft() == 1200 and addon.db.learnedAddonWindows == nil, "rejected writes must roll back")
Pick()
Accept()
local saved = addon.db.learnedAddonWindows.ExampleConfigFrame
assert(saved and saved.owner == "ExampleAddon" and saved.file == "settings.lua"
    and saved.x == 0.35 and saved.y == 2/3)
assert(frame:GetLeft() == 350 and frame:GetTop() == 800, "placement uses the frame's effective scale")
assert(not FindButton("ExampleConfigFrame") and FindToolbar(), "adding a window keeps selection mode open")
assert(addon.HUDCompatibility.ShouldPreservePopupPosition(frame, "ExampleConfigFrame"),
    "automatic popup recovery must yield to the active placement")

local second = Frame("AnotherConfigFrame")
assert(not FindButton("AnotherConfigFrame"))
local toolbar = FindToolbar()
toolbar.scripts.OnUpdate(toolbar, 0.25)
local secondButton = assert(FindButton("AnotherConfigFrame"), "a window opened in selection mode must be offered")
assert(toolbar.focusText.text:find("AnotherConfigFrame", 1, true), "the toolbar names the current window")
windows:Run("add")
assert(frame:GetLeft() == 350 and second:GetLeft() == 350 and not secondButton.shown,
    "a second click can save another window in the same session")
for _, control in ipairs(controls) do
    if control.label == DONE then control.scripts.OnClick(control) end
end
assert(not FindToolbar(), "Done exits the selection mode")
windows:Run("forget AnotherConfigFrame")
second.shown = false

-- DingXP 1.3.2 starts a move on the same tracker from its body and its XP
-- bar. Its resize grip only calls StopMovingOrSizing; a locked click does
-- neither. Model that protocol without loading or altering the vendor addon.
do
    local hooks, mouseDown = 0, false
    local previousHook, previousMouse = hooksecurefunc, IsMouseButtonDown
    hooksecurefunc = function(root, method, observe)
        local native = root[method]
        root[method] = function(...) native(...); observe(...) end
        hooks = hooks + 1
    end
    local limitedInput
    IsMouseButtonDown = function()
        if limitedInput then error("mouse query restricted in this hook") end
        return mouseDown
    end
    loaded.DingXP = true
    local tracker = Frame("DingXPTrackerFrame")
    tracker.source = "Interface/AddOns/DingXP/Tracker.lua:152"
    tracker.StartMoving = function() end
    tracker.StopMovingOrSizing = function() end
    local function Drag(x, y)
        mouseDown = true
        tracker:StartMoving()
        tracker.points[1][4], tracker.points[1][5] = x, y
        mouseDown = false
        tracker:StopMovingOrSizing()
    end
    local function Reopen()
        tracker.shown = false
        windows:Refresh()
        tracker.shown = true
        tracker.points[1][4], tracker.points[1][5] = 1200, 950
        windows:Refresh()
    end
    assert(windows:RememberSelection(assert(windows:DescribeSelection(tracker))))
    local record = addon.db.learnedAddonWindows.DingXPTrackerFrame
    Drag(200, 800)
    Reopen()
    assert(tracker:GetLeft() == 200 and tracker:GetTop() == 800,
        "reopening must preserve the last actual drag within Offhand")
    limitedInput = true
    Drag(1400, 850)
    limitedInput = false
    Reopen()
    assert(record.side == "MAINHAND" and tracker:GetLeft() == 1400 and tracker:GetTop() == 850,
        "reopening must preserve a drag wholly inside Mainhand")
    tracker.points[1][4] = 80
    tracker:StopMovingOrSizing()
    tracker:StartMoving() -- addon call outside a mouse gesture
    tracker.points[1][4] = 180
    tracker:StopMovingOrSizing()
    Drag(900, 850) -- straddles the seam after applying the frame's scale
    Reopen()
    assert(tracker:GetLeft() == 1400 and tracker:GetTop() == 850,
        "a resize, unpaired stop or ambiguous drop must keep the last completed placement")
    windows:Run("")
    Drag(1500, 800)
    assert(record.x == 0.4, "in picker mode a drag stays provisional until Update")
    assert(windows:RememberSelection(assert(windows:DescribeSelection(tracker))))
    windows:Run("done")
    assert(tracker:GetLeft() == 350 and not addon.db.learnedAddonWindows.DingXPTrackerFrame.side,
        "Update from Mainhand still explicitly returns the window to Offhand")
    metrics.workspaceRegions = {{id="left", x=0, y=0, width=500, height=600},
        {id="upper", x=160, y=600, width=300, height=600}}
    metrics.primaryWorkspaceRegion = "left"
    Drag(480, 1800)
    Reopen()
    assert(addon.db.learnedAddonWindows.DingXPTrackerFrame.region == "upper"
        and tracker:GetLeft() == 480 and tracker:GetTop() == 1800,
        "a completed drag must remember the chosen workspace in a multi-region layout")
    metrics.workspaceRegions, metrics.primaryWorkspaceRegion = nil, nil
    Drag(1500, 800)
    local restarted = {isForever=true, db=addon.db, Viewport=addon.Viewport, WorkspaceRegions=addon.WorkspaceRegions,
        HUDCompatibility=addon.HUDCompatibility, CanvasCompatibility=addon.CanvasCompatibility}
    assert(loadfile("Core/LearnedAddonWindows.lua"))("Offhand", restarted)
    tracker.points[1][4], tracker.points[1][5] = 350, 700
    restarted.LearnedAddonWindows:Refresh()
    assert(tracker:GetLeft() == 1500 and tracker:GetTop() == 800,
        "a fresh session must restore the learned Mainhand drop from the saved record")
    assert(hooks == 4, "each session installs one observer pair per learned root")
    windows:Run("forget DingXPTrackerFrame")
    tracker.shown = false

    local manager = Frame("DingXPManagerFrame")
    manager.source = "Interface/AddOns/DingXP/Manager.lua:995"
    manager.StartMoving = function() end
    manager.StopMovingOrSizing = function() end
    local scripts = {OnDragStart=manager.StartMoving, OnDragStop=manager.StopMovingOrSizing}
    function manager:GetScript(key) return scripts[key] end
    function manager:HookScript(key, after)
        local before = scripts[key]
        scripts[key] = function(...) before(...); after(...) end
    end
    assert(windows:RememberSelection(assert(windows:DescribeSelection(manager))))
    scripts.OnDragStart(manager)
    manager.points[1][4] = 1480
    scripts.OnDragStop(manager)
    manager.shown = false
    windows:Refresh()
    manager.shown = true
    manager.points[1][4] = 350
    windows:Refresh()
    assert(manager:GetLeft() == 1480,
        "direct native drag scripts cached before method hooks must also save the drop")
    windows:Run("forget DingXPManagerFrame")
    manager.shown = false
    hooksecurefunc, IsMouseButtonDown = previousHook, previousMouse
end

-- Initial catalog roles use their reviewed root, source and shape.
local journal = Frame("ForeverDungeonJournalFrame")
journal.source = "Interface/AddOns/ForeverDungeonJournal/Core/Journal.lua:8997"
local platynator = Frame("PlatynatorCustomiseDialogblizzard")
platynator.source = "Interface/AddOns/Platynator/CustomiseDialog/Main.lua:575"
platynator.Tabs, platynator.CloseButton = {}, {}
local import = Frame("PlatynatorCustomiseDialogImportDialog")
import.source = "Interface/AddOns/Platynator/CustomiseDialog/ImportDialog.lua:9"
import.Tabs, import.CloseButton = {}, {}
frame.shown = false
windows:Run("")
toolbar = FindToolbar()
assert(FindButton("ForeverDungeonJournalFrame") and FindButton("PlatynatorCustomiseDialogblizzard"))
assert(not FindButton("PlatynatorCustomiseDialogImportDialog"), "the catalog must leave the import modal alone")
assert(toolbar.focusText.text:find("ForeverDungeonJournalFrame", 1, true))
windows:Run("next")
assert(toolbar.focusText.text:find("PlatynatorCustomiseDialogblizzard", 1, true))
selection:Refresh()
assert(toolbar.focusText.text:find("PlatynatorCustomiseDialogblizzard", 1, true), "refresh must preserve keyboard focus")
windows:Run("add")
assert(platynator:GetLeft() == 350 and journal.writes == 0 and import.writes == 0)
windows:Run("done")
assert(not FindToolbar())
windows:Run("forget PlatynatorCustomiseDialogblizzard")
frame.shown = true
journal.shown, platynator.shown, import.shown = false, false, false

local function Reopen(x)
    frame.shown = false
    windows:Refresh()
    frame.points[1][4], frame.shown = x, true
    windows:Refresh()
end
Reopen(1300)
assert(frame:GetLeft() == 350, "reopening must restore saved placement")
frame.points[1][4] = 1400
windows:Refresh()
assert(frame:GetLeft() == 1400, "an open window must keep changes made by its owner")
windows:Run("list")
assert(message:find("ExampleConfigFrame", 1, true))
windows:Run("forget ExampleConfigFrame")
assert(not addon.db.learnedAddonWindows.ExampleConfigFrame and frame:GetLeft() == 1400,
    "forget must preserve a position already changed by the owner")

Pick()
Accept()
local records = addon.db.learnedAddonWindows
addon.db = {enabled = true}
windows:Refresh()
assert(frame:GetLeft() == 1400, "profile switch must release Offhand's anchor")
addon.db.learnedAddonWindows = records
frame.shown = false
selection:Stop()
assert(loadfile("Core/LearnedAddonWindows.lua"))("Offhand", addon)
windows = addon.LearnedAddonWindows
assert(loadfile("UI/AddonWindowSelection.lua"))("Offhand", addon)
selection = addon.AddonWindowSelection
windows:Refresh()
assert(frame:GetLeft() == 1400, "reload must not open a closed window")
frame.shown = true
windows:Refresh()
assert(frame:GetLeft() == 350, "a saved profile must restore on first native open")
metrics.isSpanned = false
combat = true
windows:Refresh()
assert(frame:GetLeft() == 350, "release must wait for combat to end")
combat = false
windows:Refresh()
assert(frame:GetLeft() == 1400, "unspan must restore the original anchor if still owned")
metrics.isSpanned = true

-- Same global name with an unrelated or changed source cannot claim the record.
local replacement = Frame("ExampleConfigFrame")
replacement.source = "Interface/AddOns/ExampleAddon/Different.lua:13"
windows:Refresh()
assert(replacement.writes == 0)
assert(addon.AddonResilience:Problem(records.ExampleConfigFrame, replacement) == "changed")
replacement.source = frame.source:gsub(":12", ":67")
replacement.children = {Frame(nil, replacement)}
replacement.children[1].protected = true
windows:Refresh()
assert(replacement.writes == 0, "protected descendants must block restoration")
assert(addon.AddonResilience:Problem(records.ExampleConfigFrame, replacement) == "restricted")
replacement.children[1].protected = false
replacement.shown = false
windows:Refresh()
replacement.shown = true
windows:Refresh()
assert(replacement:GetLeft() == 350, "new instances may match the same stable identity")
assert(not addon.AddonResilience:Problem(records.ExampleConfigFrame, replacement))

windows:Run("forget ExampleConfigFrame")
assert(replacement:GetLeft() == 1200)
gamepad = true
Reject()
gamepad = false
UIPanelWindows.ExampleConfigFrame = {}
Reject()
UIPanelWindows.ExampleConfigFrame = nil
replacement.children[1].protected = true
Reject()
replacement.children[1].protected = false
replacement.source = "Interface/AddOns/ExampleAddon/Libs/Widget.lua:7"
Reject()

replacement.source = frame.source
replacement.points[1][4], replacement.points[1][5] = 2200, 840
metrics.workspaceRegions = {
    {id = "Left", x = 0, y = 0, width = 500, height = 600},
    {id = "Right", x = 1000, y = 0, width = 500, height = 600},
}
metrics.primaryWorkspaceRegion = "Left"
Pick()
combat = true
toolbar = FindToolbar()
toolbar.scripts.OnEvent(toolbar, "PLAYER_REGEN_DISABLED")
assert(not target.shown and not FindToolbar(), "entering combat must remove selection overlays")
combat = false
Pick()
Accept()
assert(records.ExampleConfigFrame.region == "Right" and replacement:GetLeft() == 2200,
    "learning a manually placed window must remember its specific workspace")
replacement.shown = false
windows:Refresh()
replacement.points[1][4], replacement.shown = 1200, true
metrics.workspaceRegions[2] = nil
windows:Refresh()
assert(replacement:GetLeft() == 1200, "do not redirect into a different workspace if the saved display is absent")
frame.shown = false
replacement.shown = false
windows:Refresh()
replacement.points[1][4], replacement.points[1][5] = 1200, 1000
windows:Run("forget ExampleConfigFrame")
selection:Stop()
windows:Run("")
toolbar = FindToolbar()
assert(toolbar and toolbar.hint.text == addon.L.LEARN_WINDOW_NO_TARGET
    and toolbar.focusText.text == addon.L.LEARN_WINDOW_FOCUS_NONE,
    "empty selection mode must explain eligibility and show zero eligible windows")
replacement.shown = true
selection:Refresh()
assert(toolbar.hint.text == addon.L.LEARN_WINDOW_MODE_HELP
    and toolbar.focusText.text:find("ExampleAddon", 1, true)
    and toolbar.focusText.text:find("ExampleConfigFrame", 1, true),
    "eligible selection mode must show instructions and the focused addon/frame")
local pill = assert(FindButton("ExampleConfigFrame"))
assert(pill.mouseEnabled == true and pill.outline and pill.outline.mouseEnabled == false,
    "window outline must be click-through so dragging the window never triggers an accidental click")
assert(pill.labelText.text == addon.L.LEARN_WINDOW_PILL_ADD,
    "unlearned window pill must invite adding to Offhand")
Accept()
selection:Stop()
-- Re-entering selection mode clearly labels an already-remembered window and enables Forget
windows:Run("")
pill = assert(FindButton("ExampleConfigFrame"))
assert(pill.window.remembered == true and pill.labelText.text == addon.L.LEARN_WINDOW_PILL_UPDATE,
    "already-remembered windows must be visibly labeled as saved/updatable")
selection:ForgetFocused()
assert(addon.db.learnedAddonWindows.ExampleConfigFrame == nil,
    "toolbar Forget button must forget the focused remembered window")
selection:Stop()
assert(#windows:ListNames() == 0, "ListNames must return empty when no windows are remembered")

-- DaylightUI HUD/Mover widgets and UI suites must stay excluded while DaylightUIOptions is learnable
local dlInfo = Frame("DaylightUIInfoPanel")
dlInfo.source = "Interface/AddOns/DaylightUI_InfoPanel/Panel.lua:181"
local dlMover = Frame("DaylightUIMoverBar")
dlMover.source = "Interface/AddOns/DaylightUI/Movers.lua:1555"
local euiChat = Frame("EllesmereUIChatHolder")
euiChat.source = "Interface/AddOns/EllesmereUIChat/Chat.lua:42"
local dlOpts = Frame("DaylightUIOptions")
dlOpts.source = "Interface/AddOns/DaylightUI/Options/Panel.lua:386"
replacement.shown = false
windows:Run("")
assert(not FindButton("DaylightUIInfoPanel") and not FindButton("DaylightUIMoverBar")
    and not FindButton("EllesmereUIChatHolder"),
    "suite HUD and mover widgets must never be offered by the generic addon window picker")
assert(FindButton("DaylightUIOptions"),
    "reviewed DaylightUIOptions settings window should remain selectable")
-- DaylightUI unlock/edit mode pauses selection cleanly
_G.DaylightUI = {Movers = {unlocked = true}}
selection:Refresh()
assert(not FindToolbar(), "DaylightUI unlock mode must pause addon window selection")
_G.DaylightUI.Movers.unlocked = false
-- Stale catalog-excluded records saved before suite exclusion are hidden and retired on Refresh
addon.db.learnedAddonWindows = {
    DaylightUIInfoPanel = {owner = "DaylightUI_InfoPanel", file = "panel.lua", x = 0.2, y = 0.8},
    DaylightUIMoverBar = {owner = "DaylightUI", file = "movers.lua", x = 0.2, y = 0.8},
}
assert(#windows:ListNames() == 0, "catalog-excluded stale records must not appear in ListNames")
windows:Refresh()
assert(addon.db.learnedAddonWindows.DaylightUIInfoPanel == nil
    and addon.db.learnedAddonWindows.DaylightUIMoverBar == nil,
    "Refresh must retire stale catalog-excluded suite records without moving them")
assert(dlInfo.writes == 0 and dlMover.writes == 0, "retired suite HUD frames must never be moved")
dlInfo.shown, dlMover.shown, euiChat.shown, dlOpts.shown = false, false, false, false

-- Verify Panel layout > Addon windows card description and multi-paragraph ? help
local cardCalls, createdTexts, settingsButtons = {}, {}, {}
local function MockWidget()
    local w = {scripts = {}}
    function w:SetText(value) self.text = value; settingsButtons[value] = self end
    function w:SetScript(event, script) self.scripts[event] = script end
    local function Noop() end
    function w:CreateFontString()
        local fs = {SetPoint = Noop, SetJustifyH = Noop, SetWidth = Noop, SetHeight = Noop,
            SetWordWrap = Noop, SetTextColor = Noop, ClearAllPoints = Noop, SetJustifyV = Noop}
        function fs:SetText(v) self.text = v; createdTexts[#createdTexts + 1] = v end
        return setmetatable(fs, {__index = function() return Noop end})
    end
    function w:CreateTexture() return setmetatable({}, {__index = function() return Noop end}) end
    function w:GetFontString() return self:CreateFontString() end
    return setmetatable(w, {__index = function() return Noop end})
end
local mockWorkspace = {
    isForever = true,
    db = addon.db,
    L = addon.L,
    LearnedAddonWindows = windows,
    AddonWindowSelection = selection,
    WorkspaceProfiles = {List = function() return {{id = "default", name = "Default"}}, "default" end},
    WorkspaceRouting = {GetGroups = function() return {} end},
    WorkspaceScaleControls = nil,
    UIControls = {
        CreateFrame = MockWidget,
        FitCompactParagraph = function() return 28 end,
    },
}
assert(loadfile("UI/WorkspaceOptions.lua"))("Offhand", mockWorkspace)
local function MockCard(_, title, _, ...)
    cardCalls[title] = {...}
    return MockWidget()
end
local confirmForget
local built = mockWorkspace.WorkspaceOptions.Build({panels = MockWidget(), appearance = MockWidget(), profiles = MockWidget()}, MockCard,
    {Confirm = function(_, text, callback)
        assert(text:find("ExampleConfigFrame", 1, true))
        confirmForget = callback
    end})
assert(built.learning ~= nil, "Forever WorkspaceOptions must build the Addon windows card")
local helpParas = cardCalls[addon.L.LEARN_WINDOW_MODE_TITLE]
assert(helpParas and #helpParas == 3
    and helpParas[1] == addon.L.LEARN_WINDOW_HELP_OVERVIEW
    and helpParas[2] == addon.L.LEARN_WINDOW_HELP_STEPS
    and helpParas[3] == addon.L.LEARN_WINDOW_HELP_ELIGIBLE,
    "Addon windows ? help must provide overview, selection steps, and eligibility rules")
local sawDesc = false
for _, t in ipairs(createdTexts) do
    if t == addon.L.LEARN_WINDOW_CARD_DESC then sawDesc = true end
end
assert(sawDesc, "Addon windows card must render an inline description")
do
    replacement.shown = true
    local current = assert(windows:DescribeSelection(replacement))
    assert(windows:RememberSelection(current))
    replacement.shown = false
    local forgetButton = settingsButtons[addon.L.LEARN_WINDOW_FORGET_SAVED]
    local choose
    MenuUtil = {CreateContextMenu = function(owner, populate)
        assert(owner == forgetButton)
        populate(owner, {CreateButton = function(_, name, action)
            if name == current.name then choose = action end
        end})
    end}
    mockWorkspace.Print = function() end
    mockWorkspace.WorkspaceOptions:Refresh()
    forgetButton.scripts.OnClick(forgetButton)
    assert(choose, "the saved rule for a closed window must be selectable")
    choose()
    assert(confirmForget and addon.db.learnedAddonWindows[current.name], "choosing a rule only opens its confirmation")
    local db = mockWorkspace.db
    mockWorkspace.db = {}
    confirmForget()
    assert(db.learnedAddonWindows[current.name], "ignore old confirmations after switching profiles")
    mockWorkspace.db = db
    forgetButton.scripts.OnClick(forgetButton)
    choose()
    confirmForget()
    assert(not addon.db.learnedAddonWindows[current.name], "forget a closed window through its settings action")
    MenuUtil = nil
end

-- Done re-opens Offhand Settings only when launched from Settings (and never on auto-exit/combat)
local optionsOpened, optionsClosed = 0, 0
addon.Options = {
    Open = function() optionsOpened = optionsOpened + 1 end,
    Close = function() optionsClosed = optionsClosed + 1 end,
}
selection:Stop()
-- Launched via slash/keybind -> Done must NOT reopen Settings
windows:Run("")
toolbar = FindToolbar()
toolbar.done.scripts.OnClick(toolbar.done)
assert(optionsOpened == 0, "Done must not open Settings when selection mode was not launched from Settings")
-- Launched from Settings -> Done reopens Settings
selection:Toggle(true)
assert(optionsClosed >= 1)
toolbar = FindToolbar()
toolbar.done.scripts.OnClick(toolbar.done)
assert(optionsOpened == 1, "Done must reopen Settings when selection mode was launched from Settings")
-- Launched from Settings + combat auto-exit -> must NOT reopen Settings
selection:Toggle(true)
toolbar = FindToolbar()
combat = true
toolbar.scripts.OnEvent(toolbar, "PLAYER_REGEN_DISABLED")
combat = false
assert(optionsOpened == 1, "combat auto-exit must never reopen Settings")
addon.Options = nil

-- The optional scanner uses the same runtime identities as the manual picker.
local clock = 0
GetTime = function() return clock end
UnitGUID = function() return "Player-test" end
local inventoryFolders = {"ExampleAddon", "Offhand", "Dormant", "Later", "OffhandHelper"}
C_AddOns.GetNumAddOns = function() return #inventoryFolders end
C_AddOns.GetAddOnInfo = function(i)
    local name = inventoryFolders[i]
    if name == "BugSack" then return name, "BugSack" end
    if name == "DBM-Core" then return name, "|cffff8000Deadly Boss Mods|r" end
    return name
end
C_AddOns.GetAddOnEnableState = function(name, who)
    assert(who == "Player-test")
    return name == "Dormant" and 0 or 2
end
assert(loadfile("Core/AddonScanner.lua"))("Offhand", addon)
assert(loadfile("Core/FixedAddonWindows.lua"))("Offhand", addon)
local scanner = addon.AddonScanner
local scanFrame = Frame("ScannerSettings")
function scanFrame:IsUserPlaced() return false end
scanFrame.points = {{"CENTER", parent, "CENTER", 0, 0}}
local function tick()
    clock = clock + 5
    scanner:Tick()
end
local function row(name)
    for _, r in ipairs(scanner:WindowsFor("ExampleAddon")) do
        if r.name == name then return r end
    end
end
assert(table.concat(scanner:Inventory(), ",") == "Dormant,ExampleAddon,Later,OffhandHelper",
    "hide only our own folder, including when a different addon name starts with Offhand")
inventoryFolders[2] = "OFFHAND"
assert(table.concat(scanner:Inventory(), ",") == "Dormant,ExampleAddon,Later,OffhandHelper")
inventoryFolders[2] = "Offhand"
assert(scanner:AddonStatus("Dormant") == "DISABLED" and scanner:AddonStatus("Later") == "UNLOADED")
assert(scanner:AddonStatus("ExampleAddon") == "LOADED")
tick()
assert(scanner:Mode() == "off" and scanFrame.writes == 0 and not addon.db.addonScanner)
do
    local owned = scanner:WindowsFor("DaylightUI")
    local names = {}
    for _, named in ipairs(owned) do
        names[#names+1] = named.name
        assert(named.status == "DECLARED" and not named.file)
        scanner:ToggleIgnore(named)
    end
    assert(table.concat(names, ",") == "DaylightUIBook,DaylightUICharacter,DaylightUICraft,DaylightUIGuild,DaylightUILegacy,DaylightUILfg,DaylightUINpc,DaylightUIOptions,DaylightUISocial")
    assert(not addon.db.addonScanner and not _G.DaylightUIBook, "browsing declarations must not create frames or rules")
    assert(not loaded.DaylightUI_Bags and select(2,scanner:AddonStatus("DaylightUI_Bags")))
    local bags = scanner:WindowsFor("DaylightUI_Bags")
    assert(#bags == 2 and bags[1].name == "DaylightUIBag" and bags[2].name == "DaylightUIBank")
    assert(#scanner:WindowsFor("DaylightUI_InfoPanel") == 0, "a sibling folder must not inherit the base addon's windows")
    assert(scanner:WindowsFor("DaylightUI_AuctionHouse")[1].name == "DaylightUIAuctionHouse")
    local book, unnamed = Frame("DaylightUIBook"), Frame(nil)
    book.source, unnamed.source = "Interface/AddOns/DaylightUI/Windows/Frame.lua:424", "Interface/AddOns/DaylightUI/Options/Panel.lua:142"
    book.protected = true
    book.points = {{"CENTER", parent, "CENTER", 75, 10}}
    scanFrame.shown = false
    scanner:SetMode("mainhand")
    assert(book.writes == 0 and book.points[1][4] == 75 and unnamed.writes == 0)
    assert(#scanner:WindowsFor("DaylightUI") == #owned and scanner:WindowsFor("DaylightUI")[1].status == "DECLARED")
    assert(not (addon.db.addonScanner.rules or {}).DaylightUIBook)
    addon.db.learnedAddonWindows.DaylightUIOptions = {owner="DaylightUI", file="options/panel.lua"}
    assert(scanner:WindowsFor("DaylightUI")[8].status == "MANUAL", "a real manual rule takes precedence over the inventory label")
    addon.db.learnedAddonWindows.DaylightUIOptions = nil
    scanner:SetMode("off")
    addon.db.addonScanner = nil
    scanFrame.shown = true
end
scanner:SetMode("review")
assert(row("ScannerSettings").status == "CENTER" and scanFrame.writes == 0 and not addon.db.addonScanner.rules)
-- An identical offset alone is not evidence that Offhand moved this window.
scanFrame.points = {{"CENTER", parent, "CENTER", 120, -80}}
scanner:SetMode("mainhand")
assert(row("ScannerSettings").status == "REVIEW" and not addon.db.addonScanner.rules)
local function recoverInReview()
    scanFrame.points = {{"CENTER", parent, "CENTER", 0, 0}}
    scanner:SetMode("review")
    scanner:CenterRescuedPopup(scanFrame, metrics, 120, -80)
    tick()
    assert(row("ScannerSettings").status == "CENTER" and not addon.db.addonScanner.rules)
    assert(scanFrame.points[1][4] == 120 and scanFrame.points[1][5] == -80)
end
recoverInReview()
scanFrame.points[1][4] = 121
scanner:SetMode("mainhand")
assert(row("ScannerSettings").status == "REVIEW" and scanFrame.points[1][4] == 121)
recoverInReview()
local notUserPlaced = scanFrame.IsUserPlaced
function scanFrame:IsUserPlaced() return true end
scanner:SetMode("mainhand")
assert(row("ScannerSettings").status == "REVIEW" and not addon.db.addonScanner.rules)
scanFrame.IsUserPlaced = notUserPlaced
recoverInReview()
local originalSource = scanFrame.source
scanFrame.source = "Interface/AddOns/ExampleAddon/Replacement.lua:1"
scanner:SetMode("mainhand")
assert(row("ScannerSettings").status == "REVIEW" and not addon.db.addonScanner.rules)
scanFrame.source = originalSource
recoverInReview()
scanner:SetMode("off")
scanner:SetMode("mainhand")
assert(row("ScannerSettings").status == "REVIEW" and not addon.db.addonScanner.rules)
recoverInReview()
local recoveryProfile = addon.db
addon.db = {enabled=true, addonScanner={mode="mainhand"}}
tick()
assert(row("ScannerSettings").status == "REVIEW" and not addon.db.addonScanner.rules)
addon.db = recoveryProfile
-- Recovery can run before the first scanner ticker in the new profile.
scanFrame.points = {{"CENTER", parent, "CENTER", 0, 0}}
scanner:CenterRescuedPopup(scanFrame, metrics, 120, -80)
tick()
assert(row("ScannerSettings").status == "CENTER")
scanner:SetMode("mainhand")
local rule = addon.db.addonScanner.rules.ScannerSettings
assert(rule.owner == "ExampleAddon" and rule.file == "settings.lua")
assert(scanFrame.points[1][3] == "BOTTOMLEFT" and scanFrame.points[1][4] == 1500)
assert(row("ScannerSettings").status == "ACTIVE")
scanner:SetMode("review")
assert(row("ScannerSettings").status == "RULE" and scanFrame.points[1][3] == "CENTER"
    and scanFrame.points[1][4] == 0 and scanFrame.points[1][5] == 0)
scanner:SetMode("mainhand")
local writes = scanFrame.writes
tick()
assert(scanFrame.writes == writes, "a settled rule must not keep writing")
combat = true
metrics.gameRight = 1200
tick()
assert(scanFrame.writes == writes)
combat = false
tick()
assert(scanFrame.points[1][4] == 1700, "a geometry change updates a scanner-owned anchor")
metrics.isSpanned = false
tick()
assert(scanFrame.points[1][3] == "CENTER" and scanFrame.points[1][4] == 0)
assert(row("ScannerSettings").status == "RULE", "a saved rule can be inactive in single-window mode")
metrics.isSpanned = true
tick()
scanner:ToggleIgnore(row("ScannerSettings"))
assert(scanFrame.points[1][3] == "CENTER" and row("ScannerSettings").status == "IGNORED")
tick()
assert(addon.db.addonScanner.rules.ScannerSettings.policy == "ignore")
scanner:ToggleIgnore(row("ScannerSettings"))
assert(row("ScannerSettings").status == "ACTIVE")
scanFrame.points = {{"CENTER", parent, "CENTER", -23, 8}}
tick()
assert(row("ScannerSettings").status == "REVIEW" and scanFrame.points[1][4] == -23)
scanner:SetMode("off")
assert(scanFrame.points[1][4] == -23, "disabling must preserve a later custom anchor")
scanFrame.points = {{"CENTER", parent, "CENTER", 0, 0}}
scanFrame.source = "Interface/AddOns/ExampleAddon/NewFile.lua:2"
scanner:SetMode("mainhand")
assert(row("ScannerSettings").status == "CHANGED" and scanFrame.points[1][4] == 0)
assert(addon.AddonResilience:Problem(addon.db.addonScanner.rules.ScannerSettings, scanFrame) == "changed")
scanner:CenterRescuedPopup(scanFrame,metrics,42,42)
assert(scanFrame.points[1][4]==0,"generic recovery must not override a changed scanner rule")
scanFrame.source = frame.source
scanFrame.children = {Frame(nil, scanFrame)}
scanFrame.children[1].protected = true
assert(not scanner:BeforeRescue(scanFrame, metrics))
tick()
assert(scanFrame.points[1][4] == 0)
scanFrame.children = {}
addon.db.learnedAddonWindows.ScannerSettings = {owner="ExampleAddon", file="settings.lua", x=0, y=1}
tick()
assert(row("ScannerSettings").status == "MANUAL" and scanFrame.points[1][4] == 0)
addon.db.learnedAddonWindows.ScannerSettings = nil
tick()
local prior = addon.db
addon.db = {enabled=true}
tick()
assert(scanFrame.points[1][3] == "CENTER" and not row("ScannerSettings"))
addon.db = prior
local registered = {contract=1, defaultAnchors={ScannerSettings={"CENTER","CENTER",0,0}}}
assert(addon.Bridges:Register("ExampleAddon", registered))
tick()
assert(row("ScannerSettings").status == "COVERED" and scanFrame.points[1][4] == 0)
registered.defaultAnchorsOnly = true
registered.defaultAnchors = {ExampleToast={"TOP","TOP",0,-170}}
tick()
assert(row("ExampleToast").status == "COVERED", "list the transient alert even when hidden")
assert(row("ScannerSettings").status == "ACTIVE", "keep scanning other windows from a toast-only bridge")

-- A bridge registered under another id covers the folders its addons field lists.
assert(not select(2, scanner:AddonStatus("CoveredFolder")), "an uncovered folder has no bridge")
local covering = {contract=1, addons={"CoveredFolder"}, defaultAnchors={CoveredWindow={"CENTER","CENTER",0,0}}}
assert(addon.Bridges:Register("CoveringBridge", covering))
local coveredRows = scanner:WindowsFor("CoveredFolder")
assert(#coveredRows == 1 and coveredRows[1].name == "CoveredWindow" and coveredRows[1].status == "COVERED"
    and coveredRows[1].owner == "CoveredFolder", "a covering bridge's default anchors are COVERED under the folder")
assert(select(2, scanner:AddonStatus("CoveredFolder")) == true, "a covered folder has a bridge")

-- Placement ownership is decided per window across every bridge covering a folder.
do
    -- An alias bridge that only places its listed alert owns that alert, not the folder's other windows.
    local aliasOnly = {contract=1, addons={"AliasFolder"}, defaultAnchorsOnly=true,
        defaultAnchors={AliasToast={"TOP","TOP",0,-170}}}
    assert(addon.Bridges:Register("AliasAlertBridge", aliasOnly))
    assert(scanner:HasPlacementOwner("AliasFolder", "AliasToast") == true, "the alias bridge owns its listed alert")
    assert(scanner:HasPlacementOwner("AliasFolder", "AliasSettings") == false,
        "an anchor-only alias bridge must not claim an unrelated settings window")
    assert(select(2, scanner:AddonStatus("AliasFolder")) == true, "folder-level coverage is still reported")

    -- A directly registered anchor-only bridge plus a second alias bridge: either one's alert is owned.
    local direct = {contract=1, defaultAnchorsOnly=true, defaultAnchors={PairFirstToast={"TOP","TOP",0,-170}}}
    local second = {contract=1, addons={"PairFolder"}, defaultAnchorsOnly=true,
        defaultAnchors={PairSecondToast={"TOP","TOP",0,-220}}}
    assert(addon.Bridges:Register("PairFolder", direct) and addon.Bridges:Register("PairSecondBridge", second))
    assert(scanner:HasPlacementOwner("PairFolder", "PairFirstToast") == true, "the direct bridge's alert is owned")
    assert(scanner:HasPlacementOwner("PairFolder", "PairSecondToast") == true,
        "the second covering bridge's alert must be owned too")
    assert(scanner:HasPlacementOwner("PairFolder", "PairSettings") == false,
        "two anchor-only bridges leave the folder's other windows to the scanner")

    -- One covering bridge that is not anchor-only owns every window of the folder.
    local whole = {contract=1, addons={"PairFolder"}}
    assert(addon.Bridges:Register("PairWholeBridge", whole))
    assert(scanner:HasPlacementOwner("PairFolder", "PairSettings") == true,
        "a full covering bridge owns the folder's windows")
end

-- A large root list uses bounded frame enumeration and still finds a later window.
local large = Frame("LargeAddonSettings")
large.source = "Interface/AddOns/Later/Options.lua:1"
loaded.Later = true
large.points = {{"CENTER", parent, "CENTER", 0, 0}}
function large:IsUserPlaced() return false end
local originalCount, originalChildren = parent.GetNumChildren, parent.GetChildren
local overflowCalls, walked = 0, 0
parent.GetNumChildren = function() return 8192 end
parent.GetChildren = function() overflowCalls = overflowCalls + 1; error("overflow") end
local many = {}
for i = 1, 69 do many[i] = Frame(nil, frame) end
many[70] = large
EnumerateFrames = function(prev)
    walked = walked + 1
    if prev == nil then return many[1] end
    for i, candidate in ipairs(many) do if candidate == prev then return many[i+1] end end
end
scanner:SetMode("mainhand")
assert(walked == 64 and large.writes == 0)
tick()
assert(overflowCalls == 0 and large.writes == 1 and scanner:WindowsFor("Later")[1].name == "LargeAddonSettings")
parent.GetNumChildren, parent.GetChildren = originalCount, originalChildren
EnumerateFrames = nil
local blocked = Frame(nil, large)
large.children, blocked.protected = {blocked}, true
scanner:SetMode("off")
assert(large.points[1][3] == "BOTTOMLEFT", "a newly protected child defers release")
blocked.protected = false
tick()
assert(large.points[1][3] == "CENTER", "deferred release must finish when safe")

-- Exercise the actual settings actions, including browsing with scanning off.
local buttons, labels, editBox = {}, {}, nil
local function Widget()
    local widget = MockWidget()
    widget.scripts, widget.visible = {}, true
    function widget:Show() self.visible = true end
    function widget:Hide() self.visible = false end
    function widget:IsShown() return self.visible end
    function widget:SetScript(key, fn) self.scripts[key] = fn end
    function widget:GetText() return rawget(self, "value") or "" end
    function widget:SetText(value) self.value = value end
    function widget:SetEnabled(value) self.enabled = value end
    function widget:GetThumbTexture() return self:CreateTexture() end
    function widget:SetValue(value)
        if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, value) end
    end
    return widget
end
local function BrowserButton(_, text, _, _, _, action)
    local widget = Widget()
    if text == "" then table.insert(buttons, widget) else buttons[text] = widget end
    widget.click = action
    return widget
end
local oldCreate = CreateFrame
CreateFrame = function(kind)
    local widget = Widget()
    if kind == "EditBox" then editBox = widget end
    return widget
end
addon.UIControls.CreateFrame = CreateFrame
addon.UIControls.FitCompactParagraph = function() return 28 end
addon.UIControls.SetChoiceSelected = function(button, selected) button.selected = selected end
assert(loadfile("UI/AddonScannerOptions.lua"))("Offhand", addon)
local scannerCard = scanner:BuildOptions(Widget(), Widget, function(_, text)
    local label = Widget()
    label:SetText(text)
    labels[#labels+1] = label
    return label
end, BrowserButton)
local function Displays(text)
    for _, label in ipairs(labels) do
        if label.value:find(text, 1, true) then return true end
    end
end
local L = addon.L
local browserReveals = 0
scannerCard.onInventoryOpened = function(inset)
    assert(inset > 0, "the browser must reveal the results section after restacking the full card")
    browserReveals = browserReveals+1
end
assert(buttons[L.SCAN_OFF].selected and Displays(L.SCAN_OFF_HELP) and Displays(L.SCAN_OBSERVE_HELP) and Displays(L.SCAN_AUTO_HELP))
buttons[L.SCAN_SETTINGS].click(buttons[L.SCAN_SETTINGS])
assert(buttons[L.SCAN_SETTINGS].selected and scanner:Mode() == "off", "viewing discovery settings must not start automatic placement")
inventoryFolders[#inventoryFolders + 1] = "DaylightUI"
inventoryFolders[#inventoryFolders + 1] = "DaylightUI_Bags"
inventoryFolders[#inventoryFolders + 1] = "DBM-Core"
inventoryFolders[#inventoryFolders + 1] = "BugSack"
inventoryFolders[#inventoryFolders + 1] = "Baganator"
loaded.Baganator = true
assert(loadfile("Bridges/Baganator/Data.lua"))("Offhand", addon)
assert(loadfile("Bridges/Baganator/Bags.lua"))("Offhand", addon)
assert(loadfile("Bridges/BugSack/Bridge.lua"))("Offhand", addon)
buttons[L.SCAN_BROWSE].click()
editBox.value = "Baganator"
editBox.scripts.OnTextChanged()
assert(Displays(L.SCAN_EMPTY_BAG) and not buttons[L.SCAN_ENABLE_REVIEW]:IsShown(),
    "an integrated self-anchored backpack should explain where to move it even with an empty list")
assert(browserReveals == 1, "expansion reveals the browser once and filtering leaves scrolling alone")
editBox.value = "BugSack"
editBox.scripts.OnTextChanged()
assert(buttons[5].value == "BugSack" and Displays(L.SCAN_DECLARED),
    "an integrated menu is identifiable before the player opens it")
editBox.value = "DaylightUI"
editBox.scripts.OnTextChanged()
assert(Displays("Book") and Displays(L.SCAN_DECLARED) and not Displays("DaylightUIBook"))
buttons[L.SCAN_DETAILS].click()
assert(Displays("DaylightUIBook"))
buttons[L.SCAN_DETAILS].click()
local firstWindow = buttons[5].value
buttons[5].scripts.OnMouseWheel(buttons[5], -1)
assert(buttons[5].value ~= firstWindow, "the window column scrolls independently")
assert(not Displays(L.SCAN_DECLARED) and not buttons[L.SCAN_PICK_POSITION]:IsShown(),
    "a window scrolled out of view cannot retain its instructions or actions")
buttons[5].click()
scannerCard:Refresh()
assert(buttons[5].selected and Displays(buttons[5].value), "refresh keeps the selected window")
assert(not buttons[L.SCAN_FORGET]:IsShown(), "a declared window should have no scanner placement controls")
editBox.value = "DaylightUI_Bags"
editBox.scripts.OnTextChanged()
assert(Displays("Bag") and Displays(L.SCAN_UNLOADED) and Displays(L.SCAN_DECLARED))
for _, query in ipairs({"deadly boss", "DBM"}) do
    editBox.value = query
    editBox.scripts.OnTextChanged()
    assert(Displays("Deadly Boss Mods") and not Displays("|cffff8000"))
end
editBox.value = ""
editBox.scripts.OnTextChanged()
local firstLabel = buttons[1].value
buttons[1].scripts.OnMouseWheel(buttons[1], -1)
assert(buttons[1].value ~= firstLabel)
assert(not Displays(string.format(L.SCAN_WINDOWS_FOR, firstLabel)) and not buttons[L.SCAN_DETAILS]:IsShown(),
    "scrolling past the selected addon clears its results until a visible row is selected")
buttons[1].click()
assert(buttons[1].selected)
editBox.value = "Dormant"
editBox.scripts.OnTextChanged()
assert(Displays("Dormant") and Displays(L.SCAN_DISABLED) and Displays(L.SCAN_EMPTY_DISABLED))
assert(not buttons[L.SCAN_ENABLE_REVIEW]:IsShown())
editBox.value = "OffhandHelper"
editBox.scripts.OnTextChanged()
assert(Displays(string.format(L.SCAN_WINDOWS_FOR, "Offhand Helper")) and buttons[L.SCAN_ENABLE_REVIEW]:IsShown())
buttons[L.SCAN_ENABLE_REVIEW].click()
assert(scanner:Mode() == "review" and buttons[L.SCAN_OBSERVE].selected and Displays(L.SCAN_NO_WINDOWS)
    and editBox.value == "OffhandHelper" and not buttons[L.SCAN_ENABLE_REVIEW]:IsShown())
editBox.value = "LATER"
editBox.scripts.OnTextChanged()
assert(Displays("Later") and Displays("Large Addon Settings"))
buttons[L.SCAN_AUTO].click()
assert(scanner:Mode() == "mainhand" and buttons[L.SCAN_AUTO].selected and not buttons[L.SCAN_OBSERVE].selected)
assert(Displays(L.SCAN_FORGET_HELP))
buttons[L.SCAN_FORGET].click()
assert(Displays(L.SCAN_IGNORED) and Displays(L.SCAN_ALLOW_HELP) and large.points[1][3] == "CENTER")
buttons[L.SCAN_FORGET].click()
assert(Displays(L.SCAN_ACTIVE))
do
    assert(not selection:BrowserSelection(nil) and not selection:BrowserSelection({})
        and not selection:BrowserSelection({name="MissingWindow",owner="Unknown"}))
    local selectedBeforeSwitch = assert(scanner:WindowsFor("Later")[1])
    local profile = addon.db
    addon.db = {enabled=true}
    assert(not selection:BrowserSelection(selectedBeforeSwitch), "stale results must never start a new profile's picker")
    addon.db = profile
    assert(buttons[L.SCAN_PICK_POSITION]:IsShown())
    local browserCreate = CreateFrame
    addon.Options = {Close = function() end, Open = function() optionsOpened = optionsOpened + 1 end}
    CreateFrame = oldCreate
    buttons[L.SCAN_PICK_POSITION].click()
    local bar = assert(FindToolbar())
    assert(FindButton(large:GetName()) and not FindButton("ExampleConfigFrame"), "the result opens the picker for that window alone")
    large.shown = false
    selection:Refresh()
    assert(not FindButton(large:GetName()) and not FindButton("ExampleConfigFrame"), "a hidden selected window must never substitute another frame")
    large.shown = true
    selection:Refresh()
    local opened = optionsOpened
    bar.add.scripts.OnClick()
    assert(not FindToolbar() and optionsOpened == opened + 1 and addon.db.learnedAddonWindows[large:GetName()],
        "explicitly saving the selected window returns to settings")
    assert(windows:ForgetName(large:GetName()))
    CreateFrame = browserCreate
    addon.Options = nil
end
editBox.value = "no addon matches"
editBox.scripts.OnTextChanged()
assert(Displays(L.SCAN_NO_ADDONS) and not buttons[L.SCAN_FORGET]:IsShown())
buttons[L.SCAN_OFF].click()
assert(scanner:Mode() == "off" and buttons[L.SCAN_OFF].selected)

do
    local fixed = addon.FixedAddonWindows
    local oldRight = metrics.gameRight
    metrics.gameRight = 1000
    -- Exercise normal inventory and button handlers with the published toast anchor.
    loaded.BeastTrainingTracker = true
    table.insert(inventoryFolders, "BeastTrainingTracker")
    local toast = Frame("BeastTrainingTrackerToast")
    toast.source = "Interface/AddOns/BeastTrainingTracker/Alerts.lua:127"
    toast.scale, toast.width, toast.height, toast.shown = 1, 360, 64, false
    function toast:GetObjectType() return "Button" end
    function toast:HookScript(key, handler) self[key] = handler end
    function toast:IsMovable() return false end
    toast.points = {{"TOP", parent, "TOP", 0, -170}}
    UIParent.GetWidth = function() return 1000 end
    UIParent.GetHeight = function() return 600 end
    local oldBuild = GetBuildInfo
    GetBuildInfo = function() return "1.60.1", "71139", "", 16001 end
    addon.MainhandGeometry = {GetCurrentRect=function()
        return {left=500,bottom=0,right=1000,top=600,isSpanned=true}
    end}
    addon.db.seamRedirect = true
    assert(loadfile("Bridges/Shared/DefaultAnchors.lua"))("Offhand", addon)
    assert(loadfile("Bridges/BeastTrainingTracker/Bridge.lua"))("Offhand", addon)
    local function check(p, x, y)
        local a = toast.points[1]
        assert(a[1]==p and a[4]==x and a[5]==y, table.concat({a[1],a[4],a[5]},","))
    end
    buttons[L.SCAN_BROWSE].click()
    assert(browserReveals == 1, "collapsing the browser does not scroll the settings page")
    buttons[L.SCAN_OBSERVE].click()
    combat = true
    toast.shown = true
    toast:OnShow()
    toast.shown = false
    scannerCard:OpenInventory()
    editBox.value = ""
    editBox.scripts.OnTextChanged()
    buttons[L.SCAN_RECENT].click()
    assert(Displays(L.SCAN_LEARNED_ALERT) and Displays(L.SCAN_COVERED) and Displays(L.SCAN_ON_MAIN))
    assert(not buttons[L.FIXED_OFF].enabled, "discovery during combat must not enable placement")
    combat = false
    scannerCard:Refresh()
    assert(buttons[L.FIXED_OFF]:IsShown() and buttons[L.FIXED_OFF].enabled and not buttons[L.GROUP_LOOT_RESET].enabled)
    buttons[L.FIXED_OFF].click()
    check("TOPLEFT",70,430)
    assert(not toast.shown and Displays(L.SCAN_PLACED) and Displays(L.SCAN_SAVED_OFF))
    assert(not Displays(L.SCAN_ON_MAIN), "a saved override replaces the default destination")
    toast.shown = true
    tick()
    check("TOPLEFT",70,430)
    toast.shown = false
    local row = scanner:WindowsFor("BeastTrainingTracker")[1]
    local info = assert(fixed:Preview(row))
    assert(info.width==360 and info.height==64)
    local oldFactory, outline = addon.UIControls.CreateFrame
    addon.UIControls.CreateFrame = function(...)
        outline = oldFactory(...)
        function outline:GetLeft() return 530 end
        function outline:GetTop() return 310 end
        return outline
    end
    buttons[L.GROUP_LOOT_MOVE].click()
    assert(outline.visible and not toast.shown)
    outline.scripts.OnMouseUp(outline,"RightButton")
    assert(not outline.visible)
    check("TOPLEFT",70,430)
    buttons[L.GROUP_LOOT_MOVE].click()
    outline.scripts.OnDragStart(outline)
    outline.scripts.OnDragStop(outline)
    addon.UIControls.CreateFrame = oldFactory
    assert(not outline.visible and not toast.shown)
    check("TOPLEFT",530,310)
    buttons[L.GROUP_LOOT_RESET].click()
    check("TOP",250,-170)
    assert(Displays(L.SCAN_ON_MAIN) and not buttons[L.GROUP_LOOT_RESET].enabled)
    buttons[L.FIXED_MAIN].click()
    check("TOPLEFT",570,430)
    toast.points = {{"CENTER",parent,"CENTER",18,25}}
    tick()
    assert(scanner:WindowsFor("BeastTrainingTracker")[1].status=="YIELDED")
    buttons[L.GROUP_LOOT_RESET].click()
    check("CENTER",18,25)

    local window = Frame("SampleFixedWindow")
    function window:IsMovable() return false end
    window.source = "Interface/AddOns/Later/Panel.lua:1"
    window.points = {{"CENTER",parent,"CENTER",0,0}}
    local function fixedRow()
        for _,v in ipairs(scanner:WindowsFor("Later")) do if v.name==window:GetName() then return v end end
    end
    scanner:SetMode("mainhand")
    tick()
    assert(fixedRow().status=="FIXED" and window.writes==0)
    local savedRow = fixedRow()
    assert(not fixed:Place(savedRow, "OFFHAND", 0/0, 100) and window.writes == 0)
    assert(fixed:Place(savedRow,"OFFHAND"))
    metrics.isSpanned = false
    tick()
    assert(window.points[1][1] == "CENTER", "Restore releases the custom anchor")
    metrics.isSpanned = true
    assert(addon.HUDCompatibility.ShouldPreservePopupPosition(window, savedRow.name),
        "popup rescue respects a saved placement before the first spanned tick")
    tick()
    assert(window.points[1][1] == "TOPLEFT", "spanning again reapplies the saved placement")
    local preview = assert(fixed:Preview(savedRow))
    window.points = {{"CENTER",parent,"CENTER",21,37}}
    local priorWrites = window.writes
    assert(not fixed:Place(savedRow,nil,50,350,preview) and window.writes == priorWrites,
        "dropping a stale outline must preserve a later anchor change")
    tick()
    assert(fixed:HasYielded(savedRow.name))
    assert(fixedRow().problem == "yielded", "show the current placement conflict without losing Reset")
    fixed:Reset(savedRow)
    assert(window.points[1][4] == 21 and window.points[1][5] == 37)
    assert(fixed:Place(savedRow,"OFFHAND"))
    combat = true
    assert(not fixed:Place(savedRow,"MAINHAND"))
    combat = false
    window.children = {Frame(nil,window)}
    window.children[1].protected=true
    local writes = window.writes
    fixed:Reset(savedRow)
    assert(window.writes==writes, "release waits for a safe tree")
    window.children = {}
    tick()
    assert(window.points[1][1]=="CENTER" and window.points[1][4]==21, "finish the deferred reset")
    function window:GetObjectType() return "Button" end
    tick()
    assert(fixedRow().status=="IDENTIFY" and not fixed:Place(savedRow,"OFFHAND"))
    scanner:SetMode("off")
    local previous = scanner:RecentWindows()[1]
    toast:OnShow()
    assert(scanner:RecentWindows()[1] == previous, "discovery stays paused when off")
    GetBuildInfo = oldBuild
    metrics.gameRight = oldRight
    table.remove(inventoryFolders)
    editBox.value = "no addon matches"
    editBox.scripts.OnTextChanged()
end

-- Alerts that exist while hidden are listed only when they are placeable.
do
    local fixed = addon.FixedAddonWindows
    local previousRoots, prior = roots, addon.db
    roots, addon.db = {}, {enabled = true}
    local function Alert(name, kind)
        local alert = Frame(name)
        alert.source = "Interface/AddOns/Later/Alerts.lua:1"
        alert.shown, alert.scale, alert.width, alert.height = false, 1, 200, 50
        alert.points = {{"TOP", parent, "TOP", 0, -100}}
        function alert:IsMovable() return false end
        if kind then function alert:GetObjectType() return kind end end
        return alert
    end
    local function listed(name)
        for _, r in ipairs(scanner:WindowsFor("Later")) do if r.name == name then return r end end
    end
    local toast, twoAnchors, empty = Alert("LaterHiddenToast"), Alert("LaterTwoAnchors"), Alert("LaterEmptyAlert")
    twoAnchors.points[2] = {"BOTTOM", parent, "BOTTOM", 0, 100}
    empty.width = 0
    local inspected, source = 0, twoAnchors.GetSourceLocation
    function twoAnchors:GetSourceLocation() inspected = inspected + 1; return source(self) end
    tick()
    assert(not listed("LaterHiddenToast") and inspected == 0, "a hidden alert is not inspected with the scanner off")
    combat = true
    scanner:SetMode("review")
    tick()
    assert(not listed("LaterHiddenToast") and inspected == 0, "a hidden alert is not inspected in combat")
    combat = false
    tick()
    local row = listed("LaterHiddenToast")
    assert(row and row.status == "FIXED" and toast.writes == 0, "a placeable hidden alert is listed without moving it")
    for _, recent in ipairs(scanner:RecentWindows()) do
        assert(recent.name ~= "LaterHiddenToast", "a hidden discovery is not a recent appearance")
    end
    assert(not listed("LaterTwoAnchors") and not listed("LaterEmptyAlert"), "an unplaceable hidden frame is not listed")
    assert(fixed:Place(row, "OFFHAND") and not toast.shown and toast.points[1][1] == "TOPLEFT",
        "a hidden alert can be placed")
    fixed:Reset(row)
    assert(toast.points[1][1] == "TOP" and toast.points[1][5] == -100)
    toast.points[2] = {"BOTTOM", parent, "BOTTOM", 0, 100}
    tick()
    assert(listed("LaterHiddenToast").status == "FIXED", "a hidden frame never downgrades its row")
    toast.points[2] = nil
    tick()
    assert(inspected == 1, "an unplaceable hidden frame is inspected once")
    scanner:SetMode("off")
    scanner:SetMode("review")
    assert(inspected == 2, "turning the scanner off and on rechecks hidden frames")
    twoAnchors.points[2], twoAnchors.shown = nil, true
    tick()
    assert(listed("LaterTwoAnchors").status == "FIXED", "a skipped frame is picked up once visible and placeable")
    assert(scanner:RecentWindows()[1].name == "LaterTwoAnchors", "the first visible appearance enters Recently seen")

    -- A toast that gets its size only when it first fires is found on a later recheck.
    empty.width = 200
    tick()
    assert(not listed("LaterEmptyAlert"), "a skipped hidden frame is not looked at again on the next sweep")
    for _ = 1, 16 do tick() end
    assert(listed("LaterEmptyAlert").status == "FIXED" and empty.writes == 0,
        "a hidden frame that became placeable is listed after the recheck interval")

    -- Hidden candidates fill at most half of the session's rows.
    for i = 1, 61 do Alert("LaterFiller" .. i) end
    tick(); tick()
    assert(#scanner:WindowsFor("Later") == 64)
    local hiddenExtra, visibleExtra = Alert("LaterHiddenExtra"), Alert("LaterVisibleExtra")
    visibleExtra.shown = true
    tick(); tick()
    assert(not listed("LaterHiddenExtra") and listed("LaterVisibleExtra").status == "FIXED"
        and hiddenExtra.writes == 0 and #scanner:WindowsFor("Later") == 65)

    for _, kind in ipairs({"MessageFrame", "ScrollingMessageFrame", "StatusBar"}) do
        Alert("Later" .. kind, kind).shown = true
    end
    local bar = Alert("LaterMovableBar", "StatusBar")
    function bar:IsMovable() return true end
    bar.shown, bar.points = true, {{"CENTER", parent, "CENTER", 0, 0}}
    function bar:IsUserPlaced() return false end
    tick(); tick()
    for _, kind in ipairs({"MessageFrame", "ScrollingMessageFrame", "StatusBar"}) do
        assert(listed("Later" .. kind).status == "FIXED", kind .. " alerts are fixed windows")
    end
    assert(not windows:DescribeSelection(bar) and not listed("LaterMovableBar") and bar.writes == 0,
        "a movable status bar is not a movable window")
    scanner:SetMode("off")
    roots, addon.db = previousRoots, prior
end

-- Both shortcut choices use the existing tools. Reopening the scanner while
-- already browsing must leave the inventory expanded and retain its filter.
local chooserButtons = {}
addon.UIControls.CreateFrame = function(kind)
    local widget = Widget()
    if kind == "Button" then chooserButtons[#chooserButtons + 1] = widget end
    return widget
end
addon.UIControls.FitCompactParagraph = function() return 42 end
local chooser = scanner:CreateToolChooser(Widget(), function() scannerCard:OpenInventory() end)
local close, pick, scan = unpack(chooserButtons)
assert(not chooser:IsShown() and pick.value == addon.L.ADDON_TOOLS_PICK
    and scan.value == addon.L.ADDON_TOOLS_SCAN)
chooser:Show()
close.scripts.OnClick()
assert(not chooser:IsShown())
chooser:Show()
chooser.scripts.OnKeyDown(chooser, "ESCAPE")
assert(not chooser:IsShown())
scanner:SetMode("off")
buttons[addon.L.SCAN_BROWSE].click()
for i = 1, 2 do
    chooser:Show()
    scan.scripts.OnClick()
    assert(not chooser:IsShown() and buttons[addon.L.SCAN_BROWSE].value == addon.L.SCAN_CLOSE)
    assert(scanner:Mode() == "off" and editBox.value == "no addon matches")
end
scannerCard:OpenInventory(true)
assert(scanner:Mode() == "review" and editBox.value == "no addon matches",
    "the calibration action starts review even if the inventory was already open")
-- Reuse the native picker fixture for its toolbar and Settings return path.
addon.UIControls.CreateFrame = nil
CreateFrame = oldCreate
addon.Options = { Close = function() optionsClosed = optionsClosed + 1 end,
    Open = function() optionsOpened = optionsOpened + 1 end }
local beforePick = optionsOpened
chooser:Show()
pick.scripts.OnClick()
assert(not chooser:IsShown() and FindToolbar())
FindToolbar().done.scripts.OnClick()
assert(optionsOpened == beforePick + 1)

-- Run the player entry points against fresh modules and profiles for each
-- official client. An absent or restricted source can never authorize a move.
local function CheckOfficialClient(build, retail, era)
    local client = {tocVersion = build, isRetail = retail, isClassicEra = era, isForever = false,
        L = L, db = {enabled = true}, Viewport = addon.Viewport,
        UIControls = addon.UIControls, Print = addon.Print}
    for _, path in ipairs({"Core/WorkspaceRegions.lua", "Core/HUDCompatibility.lua",
        "Core/CanvasCompatibility.lua", "Core/AddonWindowCatalog.lua", "Core/Bridges.lua",
        "Core/LearnedAddonWindows.lua", "Core/FixedAddonWindows.lua", "Core/AddonScanner.lua",
        "UI/AddonWindowSelection.lua", "UI/AddonScannerOptions.lua"}) do
        assert(loadfile(path))("Offhand", client)
    end
    local tool, learned = client.AddonScanner, client.LearnedAddonWindows
    assert(tool and not tool.inventoryOnly and learned.supportsPlacement)
    local previousRoots = roots
    roots = {}
    local ordinary = Frame("OfficialAddonOptions")
    local fixedRoot = Frame("OfficialAddonAlert")
    function fixedRoot:IsMovable() return false end
    fixedRoot.points = {{"TOP",parent,"TOP",0,0}}
    tool:SetMode("review")
    local rows = tool:WindowsFor("ExampleAddon")
    assert(#rows == 2 and rows[1].name == "OfficialAddonAlert" and rows[1].status == "FIXED")
    assert(rows[2].name == "OfficialAddonOptions" and ordinary.writes == 0 and fixedRoot.writes == 0)
    assert(tool:AddonStatus("Dormant") == "DISABLED")

    local choices = {}
    client.UIControls.CreateFrame = function(kind)
        local widget = Widget()
        if kind == "Button" then choices[#choices+1] = widget end
        return widget
    end
    local opened = false
    local dialog = tool:CreateToolChooser(Widget(), function() opened = true end)
    dialog:Show()
    choices[3].scripts.OnClick()
    assert(opened and not dialog:IsShown())
    client.UIControls.CreateFrame = nil
    dialog:Show()
    choices[2].scripts.OnClick()
    local button = assert(FindButton(ordinary:GetName()))
    button.scripts.OnClick(button)
    client.AddonWindowSelection:Stop()
    assert(client.db.learnedAddonWindows.OfficialAddonOptions and ordinary.writes == 1)
    ordinary.shown = false
    learned:Refresh()
    ordinary.shown = true
    ordinary.points = {{"CENTER",parent,"CENTER",0,0}}
    learned:Refresh()
    assert(ordinary.writes == 2 and ordinary.points[1][1] == "TOPLEFT")
    local restrictedChild = Frame(nil, ordinary)
    restrictedChild.IsAnchoringRestricted = function() return true end
    ordinary.children = {restrictedChild}
    learned:ForgetName(ordinary:GetName())
    assert(ordinary.writes == 2, "wait until the child permits anchor changes before releasing")
    ordinary.children = {}
    learned:Refresh()
    assert(ordinary.points[1][3] == "CENTER")
    function ordinary:IsUserPlaced() return false end
    tool:SetMode("mainhand")
    assert(ordinary.points[1][3] == "BOTTOMLEFT")
    tool:SetMode("off")
    assert(ordinary.points[1][3] == "CENTER")

    assert(client.FixedAddonWindows:Place(rows[1], "OFFHAND"))
    assert(client.FixedAddonWindows:Place(rows[1], "MAINHAND"))
    client.FixedAddonWindows:Reset(rows[1])
    assert(fixedRoot.points[1][1] == "TOP" and fixedRoot.points[1][3] == "TOP")
    local writes = ordinary.writes
    local secret = {}
    issecretvalue = function(value) return value == secret end
    ordinary.source = secret
    assert(not learned:DescribeSelection(ordinary))
    ordinary.source = "Interface/AddOns/ExampleAddon/Settings.lua:12"
    ordinary.children = {Frame(nil, ordinary)}
    ordinary.children[1].IsAnchoringRestricted = function() return true end
    assert(not learned:DescribeSelection(ordinary))
    ordinary.children = {}
    ordinary.isManagedFrame = true
    assert(not learned:DescribeSelection(ordinary) and ordinary.writes == writes)
    issecretvalue = nil
    roots = previousRoots
end
CheckOfficialClient(120105, true, false)
CheckOfficialClient(11509, false, true)
CheckOfficialClient(20506, false, false)
CheckOfficialClient(50504, false, false)

do
    local sourceMethod = parent.GetSourceLocation
    parent.GetSourceLocation = nil
    local partial = {db = {enabled = true, addonScanner = {mode = "mainhand"}},
        CanvasCompatibility = addon.CanvasCompatibility, Bridges = addon.Bridges, API = addon.API}
    for _, path in ipairs({"Core/LearnedAddonWindows.lua", "Core/FixedAddonWindows.lua", "Core/AddonScanner.lua"}) do
        assert(loadfile(path))("Offhand", partial)
    end
    local tool = partial.AddonScanner
    assert(tool.inventoryOnly and #tool:Inventory() > 0 and tool:AddonStatus("Dormant") == "DISABLED")
    tool:SetMode("review")
    tool:Tick()
    assert(tool:Mode() == "off" and not partial.FixedAddonWindows and not partial.LearnedAddonWindows:CanScan())
    assert(partial.db.addonScanner.mode == "mainhand", "browsing with partial APIs preserves saved rules")
    parent.GetSourceLocation = sourceMethod
end

-- CoA exposes the legacy addon list. Browsing must never activate imported
-- discovery rules or recommend a scanner mode the client cannot use.
local legacy = {isLegacyWrath = true, L = L, UIControls = addon.UIControls,
    API = {RegisterGeometryCallback = function() end},
    db = {addonScanner = {mode = "mainhand", rules = {Old = {owner = "DragonUI"}}},
        learnedAddonWindows = {OldManual = {owner = "DragonUI"}}}}
C_AddOns = nil
local folders = {"Offhand", "DragonUI", "DragonUI_Options", "Dormant"}
GetNumAddOns = function() return #folders end
GetAddOnInfo = function(key)
    local name = type(key) == "number" and folders[key] or key
    local enabled = name ~= "Dormant" and 1 or nil
    return name, name, "", enabled, enabled
end
IsAddOnLoaded = function(name) return name == "DragonUI" end
for _, path in ipairs({"Core/Bridges.lua", "Core/CanvasCompatibility.lua",
    "Bridges/DragonUI/Layout.lua", "Core/AddonScanner.lua", "UI/AddonScannerOptions.lua"}) do
    assert(loadfile(path))("Offhand", legacy)
end
local browser = assert(legacy.AddonScanner)
assert(browser.inventoryOnly and table.concat(browser:Inventory(), ",") == "Dormant,DragonUI,DragonUI_Options")
assert(browser:AddonStatus("Dormant") == "DISABLED" and browser:AddonStatus("DragonUI_Options") == "UNLOADED")
local status, integrated = browser:AddonStatus("DragonUI")
assert(status == "LOADED" and integrated)
local rows = browser:WindowsFor("DragonUI")
assert(#rows == 0, "CoA cannot open DragonUI's addon manager without the stock Escape menu")
local stockWrath = {isLegacyWrath = true, API = {RegisterGeometryCallback = function() end}}
GameMenuFrame = {}
assert(loadfile("Core/Bridges.lua"))("Offhand", stockWrath)
assert(loadfile("Bridges/DragonUI/Layout.lua"))("Offhand", stockWrath)
assert(stockWrath.Bridges:GetInventoryWindows("DragonUI").DragonUI_AddonList)
GameMenuFrame = nil
browser:SetMode("review")
assert(browser:Mode() == "off" and legacy.db.addonScanner.mode == "mainhand")
buttons, labels = {}, {}
legacy.UIControls.CreateFrame = function(kind)
    local widget = Widget()
    if kind == "EditBox" then editBox = widget end
    return widget
end
CreateFrame = legacy.UIControls.CreateFrame
local card = browser:BuildOptions(Widget(), Widget, function(_, text)
    local label = Widget()
    label:SetText(text)
    labels[#labels+1] = label
    return label
end, BrowserButton)
card:OpenInventory(true)
assert(browser:Mode() == "off" and legacy.db.addonScanner.mode == "mainhand",
    "browsing after calibration on CoA must preserve the saved placement preference")
assert(Displays(L.SCAN_EMPTY_KNOWN) and not buttons[L.SCAN_OBSERVE] and not buttons[L.SCAN_AUTO])
editBox.value = "dragonui_options"
editBox.scripts.OnTextChanged()
assert(Displays("Dragon UI Options Panel") and Displays(L.SCAN_DECLARED) and not buttons[L.SCAN_RECENT])

local priorProfile = addon.db
addon.db = {enabled=true, addonScanner={mode="review"}}
assert(#scanner:RecentWindows() == 0, "recent discoveries belong to the observed profile")
addon.db = priorProfile
do
    local actions = {}
    legacy.UIControls.CreateFrame = function(kind)
        local widget = Widget()
        if kind == "Button" then actions[#actions+1] = widget end
        return widget
    end
    local opened = false
    local chooser = browser:CreateToolChooser(Widget(), function() opened = true end)
    chooser:Show()
    assert(actions[2].value == L.ADDON_TOOLS_PICK and actions[2].enabled == false)
    assert(actions[2].scripts.OnClick == nil and actions[3].value == L.SCAN_BROWSE)
    actions[3].scripts.OnClick()
    assert(opened and not chooser:IsShown())
end

print("PASS: learned windows confirm identity, restore only placement, yield, and release safely")
