-- Bridges/Ace3/Bridge.lua: AceGUI Frame and Window containers follow the game rectangle while they
-- are centred by AceGUI, dragged windows and other containers are left alone, AceConfigDialog's
-- OpenFrames are picked up on non-tick refreshes, a late or upgraded library is (re)hooked, and the
-- bridge is inert off Forever and creates nothing before the library exists.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/Ace3/Bridge.lua"
local ID = "Ace3"

local function Registered()
    for _, id in ipairs(Client.addon.Bridges:List()) do
        if id == ID then return true end
    end
    return false
end

local function Expect(frame, want, message)
    local got = Client.Point(frame)
    assert(got == want, string.format("%s: expected %s, got %s", message, want, got))
end

local function Diag(want, message)
    local diag = Client.Diagnostics() or ""
    assert(diag:find(want, 1, true), message .. ": expected " .. want .. ", got " .. diag)
end

local function NoCounts(label)
    local frames, timers, tickers, slashes = Client.Counts()
    assert(frames == 0 and timers == 0 and tickers == 0 and slashes == 0,
        label .. ": the bridge must create no frame, timer, ticker or slash command")
end

-- Mock LibStub: a callable table, LibStub(major, silent) returns the library and its minor.
local function DefineLibStub()
    local libs = {}
    LibStub = setmetatable({ libs = libs }, { __call = function(_, major)
        local entry = libs[major]
        if entry then return entry[1], entry[2] end
    end })
    return libs
end

-- Mock AceGUI-3.0 (minor 41) shaped like AceGUI-3.0.lua: Create takes a pooled widget or calls the
-- type's Constructor, then OnAcquire; Release clears the anchors, hides and pools the widget. The
-- Frame and Window Constructors end with AceGUI:RegisterAsContainer(widget) as the real ones do.
local function NewAceGUI()
    local AceGUI, pools, constructors = {}, {}, {}

    function AceGUI:RegisterAsContainer(widget)
        widget.children = {}
        widget.content.obj = widget
        widget.frame.obj = widget
        return widget
    end

    local function SetStatusTable(self, status)
        self.status = status
        self:ApplyStatus()
    end

    local function OnRelease(self)
        self.status = nil
        for k in pairs(self.localstatus) do self.localstatus[k] = nil end
    end

    -- AceGUIContainer-Frame.lua ApplyStatus
    local function FrameApplyStatus(self)
        local status = self.status or self.localstatus
        local frame = self.frame
        frame:ClearAllPoints()
        if status.top and status.left then
            frame:SetPoint("TOP", UIParent, "BOTTOM", 0, status.top)
            frame:SetPoint("LEFT", UIParent, "LEFT", status.left, 0)
        else
            frame:SetPoint("CENTER")
        end
    end

    -- AceGUIContainer-Window.lua ApplyStatus (no ClearAllPoints there)
    local function WindowApplyStatus(self)
        local status = self.status or self.localstatus
        local frame = self.frame
        if status.top and status.left then
            frame:SetPoint("TOP", UIParent, "BOTTOM", 0, status.top)
            frame:SetPoint("LEFT", UIParent, "LEFT", status.left, 0)
        else
            frame:SetPoint("CENTER", UIParent, "CENTER")
        end
    end

    local function OnAcquire(self)
        self.frame:SetParent(UIParent)
        self:ApplyStatus()
        self.frame:Show()
    end

    constructors.Frame = function()
        local frame = CreateFrame("Frame", nil, UIParent)
        frame:Hide()
        local widget = { localstatus = {}, frame = frame, content = CreateFrame("Frame", nil, frame), type = "Frame",
            OnAcquire = OnAcquire, OnRelease = OnRelease, ApplyStatus = FrameApplyStatus,
            SetStatusTable = SetStatusTable }
        return AceGUI:RegisterAsContainer(widget)
    end

    constructors.Window = function()
        local frame = CreateFrame("Frame", nil, UIParent)
        local self = { type = "Window", localstatus = {}, frame = frame,
            OnAcquire = OnAcquire, OnRelease = OnRelease, ApplyStatus = WindowApplyStatus,
            SetStatusTable = SetStatusTable }
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        self.content = CreateFrame("Frame", nil, frame)
        AceGUI:RegisterAsContainer(self)
        return self
    end

    -- Not a window: centred here only to prove the bridge ignores it.
    constructors.SimpleGroup = function()
        local frame = CreateFrame("Frame", nil, UIParent)
        frame:SetPoint("CENTER")
        local widget = { frame = frame, content = CreateFrame("Frame", nil, frame), type = "SimpleGroup",
            OnAcquire = function() end }
        return AceGUI:RegisterAsContainer(widget)
    end

    function AceGUI:Create(kind)
        pools[kind] = pools[kind] or {}
        local widget = next(pools[kind])
        if widget then pools[kind][widget] = nil else widget = constructors[kind]() end
        widget:OnAcquire()
        return widget
    end

    function AceGUI:Release(widget)
        widget.frame:Hide()
        widget:OnRelease()
        widget.frame:ClearAllPoints()
        pools[widget.type][widget] = true
    end

    return AceGUI
end

-- A world with LibStub and AceGUI (and optionally AceConfigDialog) defined before the bridge loads.
local function World(options)
    Client.Reset(options or { loaded = {} })
    Client.LoadOffhand()
    local libs = DefineLibStub()
    local gui = NewAceGUI()
    libs["AceGUI-3.0"] = { gui, 41 }
    return gui, libs
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 3. Inert on a non-Forever client (even with the library present)
World({ toc = 120107 })
Client.Load(PATH)
NoCounts("retail client")
assert(not Registered(), "retail client: the bridge must not register")

-- 2. Forever without the library: registered, creates nothing, shows the library as absent
Client.Reset()
Client.LoadOffhand()
Client.Load(PATH)
assert(Registered(), "the bridge must register on Forever before the library exists")
Client.Tick()
Client.Tick("layout")
NoCounts("no library")
Diag("Ace3Anchors=0/0 Ace3Lib=-", "diagnostics without the library")
assert(next(Client.Errors()) == nil, "no library: the bridge must raise no error")

-- 4./5. Active, game on the left half of 5120x1440: CENTER delta -1280,0.
-- A Frame and a Window created after load are moved as they show.
local gui, libs = World()
local hookedAtLoad
Client.Load(PATH)
hookedAtLoad = gui.RegisterAsContainer
local frameWidget = gui:Create("Frame")
Expect(frameWidget.frame, "CENTER>CENTER -1280.0,0.0", "a new Frame must move as it shows")
local windowWidget = gui:Create("Window")
Client.RunTimers()
Expect(windowWidget.frame, "CENTER>CENTER -1280.0,0.0", "a new Window (built shown) must move on the next frame")
Client.Tick()
Expect(frameWidget.frame, "CENTER>CENTER -1280.0,0.0", "the Frame must stay on the game rectangle")
Expect(windowWidget.frame, "CENTER>CENTER -1280.0,0.0", "the Window must stay on the game rectangle")
Diag("Ace3Anchors=2/2 Ace3Lib=41", "diagnostics with two moved windows")

-- AceGUI re-centres a window without showing it again (SetStatusTable): the next tick fits it.
frameWidget:SetStatusTable({})
Expect(frameWidget.frame, "CENTER>CENTER 0.0,0.0", "SetStatusTable re-centres on the seam")
Client.Tick()
Expect(frameWidget.frame, "CENTER>CENTER -1280.0,0.0", "a re-centred Frame must move on the next tick")

-- 8. A re-centre on reuse from the pool is moved again (no new spot)
gui:Release(frameWidget)
Expect(frameWidget.frame, "none", "a released widget has no anchor")
local reused = gui:Create("Frame")
assert(reused == frameWidget, "the mock pool must hand the same widget back")
Expect(reused.frame, "CENTER>CENTER -1280.0,0.0", "a pooled Frame re-centred on reuse must move as it shows")
gui:Release(windowWidget)
local reusedWindow = gui:Create("Window")
assert(reusedWindow == windowWidget, "the mock pool must hand the same Window back")
Expect(reusedWindow.frame, "CENTER>CENTER -1280.0,0.0", "a pooled Window re-centred on reuse must move as it shows")
Diag("Ace3Anchors=2/2", "reuse must add no spot")

-- 6. A window with the two dragged anchors is left alone
local dragged = gui:Create("Frame")
dragged:SetStatusTable({ top = 900, left = 300, width = 700, height = 500 })
Client.Tick()
Client.Tick("layout")
Expect(dragged.frame, "TOP>BOTTOM 0.0,900.0 | LEFT>LEFT 300.0,0.0", "a dragged Frame must be left alone")
local draggedWindow = gui:Create("Window")
draggedWindow:SetStatusTable({ top = 800, left = 200 })
Client.Tick()
Client.RunTimers()
Expect(draggedWindow.frame, "CENTER>CENTER 0.0,0.0 | TOP>BOTTOM 0.0,800.0 | LEFT>LEFT 200.0,0.0",
    "a dragged Window (three anchors, Window's ApplyStatus keeps CENTER) must be left alone")
-- A window moved off the centre by its addon with one CENTER anchor is left alone too.
local custom = gui:Create("Frame")
custom.frame:ClearAllPoints()
custom.frame:SetPoint("CENTER", UIParent, "CENTER", 150, 40)
Client.Tick()
Expect(custom.frame, "CENTER>CENTER 150.0,40.0", "a Frame placed elsewhere by its addon must be left alone")
-- Gargul-style: the addon centres the widget's frame itself, the same single-anchor shape.
custom.frame:ClearAllPoints()
custom.frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
Client.Tick()
Expect(custom.frame, "CENTER>CENTER -1280.0,0.0", "a Frame its addon centres itself must move")

-- 8. A non-window container type gets no spot
local before = Client.Diagnostics()
local group = gui:Create("SimpleGroup")
Client.Tick()
Client.Tick("layout")
Expect(group.frame, "CENTER>CENTER 0.0,0.0", "a SimpleGroup must not be moved")
assert(Client.Diagnostics() == before, "a SimpleGroup must get no spot, got " .. tostring(Client.Diagnostics()))

-- 8. Scaled frame (0.8): k = 1 / 0.8 = 1.25, so -1280 becomes -1600
local scaled = gui:Create("Frame")
scaled.frame:Hide()
scaled.frame:SetScale(0.8)
scaled.frame:ClearAllPoints()
scaled.frame:SetPoint("CENTER")
scaled.frame:Show()
Expect(scaled.frame, "CENTER>CENTER -1600.0,0.0", "a frame at scale 0.8 must get offsets in its own units")

-- 6. Unspanned puts moved windows back; the dragged ones stay
Client.spanned = false
Client.Tick()
Expect(frameWidget.frame, "CENTER>CENTER 0.0,0.0", "unspanned must put the Frame back")
Expect(windowWidget.frame, "CENTER>CENTER 0.0,0.0", "unspanned must put the Window back")
Expect(scaled.frame, "CENTER>CENTER 0.0,0.0", "unspanned must put the scaled Frame back")
Expect(dragged.frame, "TOP>BOTTOM 0.0,900.0 | LEFT>LEFT 300.0,0.0", "unspanned must leave the dragged Frame alone")
Diag("Ace3Anchors=0/", "unspanned holds nothing")

-- 7. The game on the right half: CENTER delta +1280,0 (scaled: +1600)
Client.spanned = true
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(frameWidget.frame, "CENTER>CENTER 1280.0,0.0", "the Frame must follow the game to the right half")
Expect(windowWidget.frame, "CENTER>CENTER 1280.0,0.0", "the Window must follow the game to the right half")
Expect(scaled.frame, "CENTER>CENTER 1600.0,0.0", "the scaled Frame must follow the game to the right half")

-- 8. The hook is not installed twice while the library keeps its function
Client.Tick("layout")
Client.Tick("map")
assert(gui.RegisterAsContainer == hookedAtLoad, "non-tick refreshes must not hook RegisterAsContainer again")

-- 8. A newer library copy replaces RegisterAsContainer: hooked again on the next non-tick refresh
gui.RegisterAsContainer = function(self, widget)
    widget.children = {}
    widget.frame.obj = widget
    return widget
end
local replaced = gui.RegisterAsContainer
Client.Tick()
assert(gui.RegisterAsContainer == replaced, "a tick must not hook the replaced function")
local missed = gui:Create("Frame")
Expect(missed.frame, "CENTER>CENTER 0.0,0.0", "a window built while the hook is lost is not seen yet")
Client.Tick("layout")
assert(gui.RegisterAsContainer ~= replaced, "a non-tick refresh must hook the replaced function")
local rehooked = gui.RegisterAsContainer
Client.Tick("layout")
assert(gui.RegisterAsContainer == rehooked, "the replaced function must be hooked once only")
local late = gui:Create("Frame")
Expect(late.frame, "CENTER>CENTER 1280.0,0.0", "a window built after the re-hook must move as it shows")
Diag("Ace3Lib=41", "the minor stays reported")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 8. AceConfigDialog OpenFrames: a widget built before the bridge loaded is picked up on a
-- "layout" refresh, not on a tick.
gui, libs = World()
local early = gui:Create("Frame")
Client.Load(PATH)
Client.Tick()
Expect(early.frame, "CENTER>CENTER 0.0,0.0", "a window built before the hook is unknown")
libs["AceConfigDialog-3.0"] = { { OpenFrames = { MyAddon = early } }, 94 }
Client.Tick()
Expect(early.frame, "CENTER>CENTER 0.0,0.0", "OpenFrames must not be read on a tick")
Client.Tick("layout")
Expect(early.frame, "CENTER>CENTER -1280.0,0.0", "an OpenFrames window must be picked up on a layout refresh")
Client.Tick("layout")
Diag("Ace3Anchors=1/1 Ace3Lib=41", "an OpenFrames window must get one spot only")

-- 8. AceConfigDialog's confirm popup (AceConfigDialog-3.0.lua: unnamed, hidden, CENTER on UIParent).
local function Popup(...)
    local popup = CreateFrame("Frame", nil, UIParent)
    popup:Hide()
    popup:SetPoint(...)
    return popup
end
local function Spots()
    local _, total = (Client.Diagnostics() or ""):match("Ace3Anchors=(%d+)/(%d+)")
    return tonumber(total)
end

-- Built before the bridge loaded: unknown on a tick, picked up on a layout refresh, moved when shown.
gui, libs = World()
local popup = Popup("CENTER", UIParent, "CENTER")
Client.Load(PATH)
libs["AceConfigDialog-3.0"] = { { OpenFrames = {}, popup = popup }, 94 }
Client.Tick()
popup:Show()
Expect(popup, "CENTER>CENTER 0.0,0.0", "the popup must not be read on a tick")
popup:Hide()
Client.Tick("layout")
Diag("Ace3Anchors=1/1", "a layout refresh must give the popup a spot (and fit it while hidden)")
popup:ClearAllPoints()
popup:SetPoint("CENTER", UIParent, "CENTER")   -- back at the library's spot, to see the OnShow fit
popup:Show()
Expect(popup, "CENTER>CENTER -1280.0,0.0", "the popup must move when shown")
Client.Tick("layout")
assert(Spots() == 1, "the popup must get one spot only")
popup:Hide()

-- Present at load: the load refresh already knows it.
gui, libs = World()
popup = Popup("CENTER", UIParent, "CENTER")
libs["AceConfigDialog-3.0"] = { { OpenFrames = {}, popup = popup }, 94 }
Client.Load(PATH)
popup:Show()
Expect(popup, "CENTER>CENTER -1280.0,0.0", "a popup present at load must move when shown")
popup:Hide()

-- Created later (a newer AceConfigDialog builds a new popup): found on the next layout refresh.
local newer = Popup("CENTER", UIParent, "CENTER")
libs["AceConfigDialog-3.0"][1].popup = newer
Client.Tick()
newer:Show()
Expect(newer, "CENTER>CENTER 0.0,0.0", "a new popup must not be read on a tick")
newer:Hide()
Client.Tick("layout")
newer:Show()
Expect(newer, "CENTER>CENTER -1280.0,0.0", "a popup created later must move when shown")
assert(Spots() == 1, "the newer popup must take over the popup spot")

-- Anchored anywhere else: left alone.
gui, libs = World()
local offCentre = Popup("CENTER", UIParent, "CENTER", 0, 50)
local topPopup = Popup("TOP", UIParent, "TOP", 0, 0)
libs["AceConfigDialog-3.0"] = { { OpenFrames = {}, popup = offCentre }, 94 }
Client.Load(PATH)
offCentre:Show()
Client.Tick()
Expect(offCentre, "CENTER>CENTER 0.0,50.0", "a popup off the centre must be left alone")
libs["AceConfigDialog-3.0"][1].popup = topPopup
Client.Tick("layout")
topPopup:Show()
Client.Tick()
Expect(topPopup, "TOP>TOP 0.0,0.0", "a popup with another anchor point must be left alone")
assert(next(Client.Errors()) == nil, "the popup cases must raise no error")

-- 8. The library appears only after the bridge loaded: found on a later refresh
Client.Reset()
Client.LoadOffhand()
Client.Load(PATH)
Client.Tick()
libs = DefineLibStub()
gui = NewAceGUI()
libs["AceGUI-3.0"] = { gui, 41 }
Diag("Ace3Lib=-", "the library is not known before a refresh")
Client.Tick()
Diag("Ace3Lib=41", "a late library must be found on the next refresh")
local lateFrame = gui:Create("Frame")
Expect(lateFrame.frame, "CENTER>CENTER -1280.0,0.0", "a window of a late library must move as it shows")

-- 9. Diagnostics and errors
Diag("Ace3Anchors=1/1 Ace3Lib=41", "final diagnostics")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: Ace3 bridge (inert load, Frame/Window fit on show, pool reuse, dragged, SimpleGroup, OpenFrames, config popup, late and upgraded library, scale, right half, unspanned)")
