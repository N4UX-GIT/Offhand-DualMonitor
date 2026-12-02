-- Bridges/LibWindow/Bridge.lua: LibWindow-1.1 windows across the seam follow the game rectangle,
-- windows wholly on one monitor and dragged windows are left alone, saves that are not drags are
-- undone (position always, scale only when the save changed it), edits of the data and profile
-- switches are followed and never written over, the library is found late and re-hooked after an
-- upgrade, and the file is inert off Forever.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/LibWindow/Bridge.lua"
local ID = "LibWindow"
local MAJOR = "LibWindow-1.1"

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

local function Diag(token, message)
    local diag = Client.Diagnostics() or ""
    assert(diag:find(token, 1, true), message .. ": expected " .. token .. ", got " .. diag)
end

local function Storage(storage, want, message)
    for key, value in pairs(want) do
        local got = storage[key]
        local same = got == value
            or (type(got) == "number" and type(value) == "number" and math.abs(got - value) < 0.001)
        assert(same, string.format("%s: %s expected %s, got %s",
            message, key, tostring(value), tostring(storage[key])))
    end
    for key, value in pairs(storage) do
        assert(want[key] ~= nil, string.format("%s: %s must be empty, got %s", message, key, tostring(value)))
    end
end

local function NoCounts(message)
    local frames, timers, tickers, slashes = Client.Counts()
    assert(frames == 0 and timers == 0 and tickers == 0 and slashes == 0,
        message .. ": the bridge must create no frame, timer, ticker or slash command")
end

-- A mock LibWindow-1.1 written like the real one (LibWindow-1.1.lua revision 18): the functions live
-- on the library table and call each other through it. Defining it again on the same table is an
-- upgrade, as LibStub does it: new function values, the window list kept.
local function DefineLibWindow(lib)
    lib.windowData = lib.windowData or {}
    local function name(frame, key)
        local names = lib.windowData[frame].names
        if names then
            if names[key] then return names[key] end
            if names.prefix then return names.prefix .. key end
        end
        return key
    end
    local function set(frame, key, value) lib.windowData[frame].storage[name(frame, key)] = value end
    local function get(frame, key) return lib.windowData[frame].storage[name(frame, key)] end
    function lib.RegisterConfig(frame, storage, names)
        if not lib.windowData[frame] then lib.windowData[frame] = {} end
        lib.windowData[frame].names = names
        lib.windowData[frame].storage = storage
    end
    function lib.SavePosition(frame)
        local parent = frame:GetParent()
        local s = frame:GetScale()
        local left, top = frame:GetLeft() * s, frame:GetTop() * s
        local right, bottom = frame:GetRight() * s, frame:GetBottom() * s
        local pwidth, pheight = parent:GetWidth(), parent:GetHeight()
        local x, y, point
        if left < (pwidth - right) and left < math.abs((left + right) / 2 - pwidth / 2) then
            x = left; point = "LEFT"
        elseif (pwidth - right) < math.abs((left + right) / 2 - pwidth / 2) then
            x = right - pwidth; point = "RIGHT"
        else
            x = (left + right) / 2 - pwidth / 2; point = ""
        end
        if bottom < (pheight - top) and bottom < math.abs((bottom + top) / 2 - pheight / 2) then
            y = bottom; point = "BOTTOM" .. point
        elseif (pheight - top) < math.abs((bottom + top) / 2 - pheight / 2) then
            y = top - pheight; point = "TOP" .. point
        else
            y = (bottom + top) / 2 - pheight / 2
        end
        if point == "" then point = "CENTER" end
        set(frame, "x", x)
        set(frame, "y", y)
        set(frame, "point", point)
        set(frame, "scale", s)
        frame:ClearAllPoints()
        frame:SetPoint(point, frame:GetParent(), point, x / s, y / s)
    end
    function lib.RestorePosition(frame)
        local x, y, point = get(frame, "x"), get(frame, "y"), get(frame, "point")
        local s = get(frame, "scale")
        if s then frame:SetScale(s) else s = frame:GetScale() end
        if not x or not y then x = 0; y = 0; point = "CENTER" end
        x = x / s
        y = y / s
        frame:ClearAllPoints()
        if not point and y == 0 then point = "CENTER" end
        if not point then
            frame:SetPoint("TOPLEFT", frame:GetParent(), "BOTTOMLEFT", x, y)
            return
        end
        frame:SetPoint(point, frame:GetParent(), point, x, y)
    end
    return lib
end

-- LibStub(major, silent) returns the library and its minor version.
local function DefineLibStub(lib, minor)
    LibStub = setmetatable({ libs = { [MAJOR] = lib }, minors = { [MAJOR] = minor } },
        { __call = function(self, major) return self.libs[major], self.minors[major] end })
end

-- The mock client's GetLeft/GetBottom/GetRight/GetTop only return fields. These windows work their
-- rectangle out from their single anchor on UIParent instead (in their own units, like the real
-- client), so a window follows every SetPoint; with any other anchor they use the fields.
local function Factors(point)
    local fx, fy = 0.5, 0.5
    if point:find("LEFT", 1, true) then fx = 0 elseif point:find("RIGHT", 1, true) then fx = 1 end
    if point:find("BOTTOM", 1, true) then fy = 0 elseif point:find("TOP", 1, true) then fy = 1 end
    return fx, fy
end

local function Rect(frame)
    local point, rel, relPoint, x, y = frame:GetPoint(1)
    if frame:GetNumPoints() ~= 1 or rel ~= UIParent then
        return frame.left, frame.bottom, frame.right, frame.top
    end
    local k = UIParent:GetEffectiveScale() / frame:GetEffectiveScale()
    local rx, ry = Factors(relPoint)
    local px, py = Factors(point)
    local left = UIParent:GetWidth() * k * rx + x - frame.width * px
    local bottom = UIParent:GetHeight() * k * ry + y - frame.height * py
    return left, bottom, left + frame.width, bottom + frame.height
end

local function Window(name, parent, options)
    local frame = Client.Frame(name, parent or UIParent, options)
    frame:SetSize(320, 200)
    function frame:GetLeft() return (Rect(self)) end
    function frame:GetBottom() return (select(2, Rect(self))) end
    function frame:GetRight() return (select(3, Rect(self))) end
    function frame:GetTop() return (select(4, Rect(self))) end
    return frame
end

local function World(options)
    Client.Reset(options)
    Client.LoadOffhand()
    local lib = DefineLibWindow({})
    DefineLibStub(lib, 18)
    return lib
end

local function Registers(lib, name, storage, names, parent, options)
    local frame = Window(name, parent, options)
    lib.RegisterConfig(frame, storage, names)
    lib.RestorePosition(frame)
    return frame, storage
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2./3. Off Forever the file is inert, with or without the library.
local lib = World({ toc = 120107 })
Registers(lib, "WinOff", {})
local before = Client.Counts()
Client.Load(PATH)
assert(Client.Counts() == before, "off Forever the bridge must create nothing")
assert(not Registered(), "off Forever the bridge must not register")
Client.Reset({ toc = 120107 })
Client.LoadOffhand()
Client.Load(PATH)
NoCounts("off Forever without the library")
assert(not Registered(), "off Forever without the library the bridge must not register")

-- Forever without the library: registered, nothing created, the library shown as absent.
Client.Reset()
Client.LoadOffhand()
Client.Load(PATH)
assert(Registered(), "on Forever the bridge must register before the library exists")
Client.Tick()
Client.Tick("layout")
NoCounts("Forever without the library")
Diag("LibWindowAnchors=0/0 LibWindowRepairs=0 LibWindowLib=-", "the library must show as absent")
LibStub = setmetatable({}, { __call = function() return nil end })
Client.Tick()
NoCounts("Forever with LibStub but without LibWindow")
Diag("LibWindowLib=-", "LibStub without LibWindow must show the library as absent")
assert(next(Client.Errors()) == nil, "the absent library must raise no error")

-- The library found late: the next refresh adopts and moves its window across the seam.
lib = DefineLibWindow({})
DefineLibStub(lib, 18)
local late = Registers(lib, "WinLate", {})
Expect(late, "CENTER>CENTER 0.0,0.0", "the late library's window starts on the seam")
Client.Tick()
Expect(late, "CENTER>CENTER -1280.0,0.0", "a library found late must be adopted on the next refresh")
Diag("LibWindowAnchors=1/1 LibWindowRepairs=0 LibWindowLib=18", "the late library must show its minor")
local lateNew = Registers(lib, "WinLateNew", {})
Expect(lateNew, "CENTER>CENTER -1280.0,0.0", "a library found on a tick must be hooked at once")

-- 4. Active, game on the left half of 5120x1440 (CENTER/BOTTOM delta -1280,0). Windows are 320x200.
lib = World()
local holder = Client.Frame("Holder", UIParent)
local winA, storeA = Registers(lib, "WinA", {})                                       -- CENTER 0,0: 2400..2720
local winB, storeB = Registers(lib, "WinB", { point = "CENTER", x = 0, y = -200 })    -- across the seam
local winC = Registers(lib, "WinC", { point = "TOPLEFT", x = 100, y = -100 })          -- wholly on Mainhand
local winD = Registers(lib, "WinD", { point = "RIGHT", x = -100, y = 0 })              -- wholly on the far monitor
local namesE = { x = "posX", prefix = "main_" }
local winE, storeE = Registers(lib, "WinE", { posX = 0, main_y = 150, main_point = "BOTTOM" }, namesE)
-- scale 0.8: CENTER 0,100 in its own units; UIParent is 6400 wide there, the window 3040..3360,
-- that is 2432..2688 in UIParent units; moved by -1280 * 1.25 = -1600.
local winF, storeF = Registers(lib, "WinF", { point = "CENTER", x = 0, y = 80, scale = 0.8 })
local winG = Registers(lib, "WinG", {}, nil, holder)                                   -- parent is not UIParent
winG.left, winG.bottom, winG.right, winG.top = 2400, 620, 2720, 820
local embeddedSave = lib.SavePosition   -- a copy an addon embedded before the bridge hooked the library
Client.Load(PATH)
assert(Registered(), "the bridge must register on Forever")
Client.Tick()
Expect(winA, "CENTER>CENTER -1280.0,0.0", "an empty storage window across the seam must move")
Expect(winB, "CENTER>CENTER -1280.0,-200.0", "a stored CENTER 0,-200 window must move")
Expect(winC, "TOPLEFT>TOPLEFT 100.0,-100.0", "a window wholly on Mainhand must be left alone")
Expect(winD, "RIGHT>RIGHT -100.0,0.0", "a window wholly on the other monitor must be left alone")
Expect(winE, "BOTTOM>BOTTOM -1280.0,150.0", "a window saved through a names mapping must move")
assert(winF:GetScale() == 0.8, "the stored scale must be applied by the library")
Expect(winF, "CENTER>CENTER -1600.0,100.0", "a scale 0.8 window's offsets must follow its scale")
Expect(winG, "CENTER>CENTER@Holder 0.0,0.0", "a window parented elsewhere must be ignored")
Diag("LibWindowAnchors=4/6 LibWindowRepairs=0 LibWindowLib=18", "diagnostics must count the windows")

-- A RestorePosition of a held window puts it back on the fitted spot at once.
lib.RestorePosition(winA)
Expect(winA, "CENTER>CENTER -1280.0,0.0", "a restore must be fitted again at once")

-- 5. Windows registered after load: through the RegisterConfig hook, and (an addon that embedded the
-- functions before the hook) through the sweep on the next tick.
local winH = Window("WinH")
lib.RegisterConfig(winH, {})
Diag("LibWindowAnchors=4/7", "RegisterConfig must add a spot at once")
lib.RestorePosition(winH)
Expect(winH, "CENTER>CENTER -1280.0,0.0", "a window registered after load must move on its restore")
local winI = Window(nil)
lib.windowData[winI] = { storage = {} }
winI:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
Expect(winI, "CENTER>CENTER 0.0,0.0", "an unhooked registration waits for the sweep")
Client.Tick()
Expect(winI, "CENTER>CENTER -1280.0,0.0", "an unhooked registration must be adopted on the next tick")

-- 8a. A save that is not a drag (a click): LibWindow stores LEFT 1120,0; the values from before
-- (all empty) go back and the window back on its fitted spot.
lib.SavePosition(winA)
Storage(storeA, {}, "a save while held must restore the empty storage")
Expect(winA, "CENTER>CENTER -1280.0,0.0", "a save while held must keep the window on its fitted spot")
Diag("LibWindowRepairs=1", "the repair must be counted")
lib.SavePosition(winE)
Storage(storeE, { posX = 0, main_y = 150, main_point = "BOTTOM" }, "a repair must write through the names mapping")
Expect(winE, "BOTTOM>BOTTOM -1280.0,150.0", "the mapped window must stay on its fitted spot")
Diag("LibWindowRepairs=2", "the mapped repair must be counted")

-- 8b. A real drag: the player's values are kept and the window is not moved again, even across the seam.
winB:ClearAllPoints()
winB:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 2300, 300)
lib.SavePosition(winB)
Storage(storeB, { point = "BOTTOM", x = -100, y = 300, scale = 1 }, "a drag must keep the player's values")
Expect(winB, "BOTTOM>BOTTOM -100.0,300.0", "a dragged window stays where LibWindow saved it")
Client.Tick()
Client.Tick("layout")
Expect(winB, "BOTTOM>BOTTOM -100.0,300.0", "a dragged window across the seam must not be moved again")
-- LibWindow's own drag (isDragging) counts as a drag although this mock window did not move.
lib.windowData[winF].isDragging = true
lib.SavePosition(winF)
lib.windowData[winF].isDragging = false
Storage(storeF, { point = "LEFT", x = 1152, y = 80, scale = 0.8 }, "a LibWindow drag must keep the saved values")
Client.Tick()
Expect(winF, "LEFT>LEFT 1440.0,100.0", "a window saved during a LibWindow drag must be left alone")
Diag("LibWindowRepairs=2", "drags must not count as repairs")

-- 8c. A protected window saved in combat: the data goes back at once, the anchor after combat.
local winP, storeP = Registers(lib, "WinP", {}, nil, nil, { protected = true })
Expect(winP, "CENTER>CENTER -1280.0,0.0", "a protected window must move out of combat")
Client.Tick()
Client.combat = true
lib.SavePosition(winP)
Storage(storeP, {}, "the data must go back in combat")
Expect(winP, "LEFT>LEFT 1120.0,0.0", "a protected window must not be re-anchored in combat")
Client.Tick()
Expect(winP, "LEFT>LEFT 1120.0,0.0", "a protected window must wait for combat to end")
Client.combat = false
Client.Tick()
Expect(winP, "CENTER>CENTER -1280.0,0.0", "the protected window must be restored and fitted after combat")
Diag("LibWindowRepairs=3", "the combat repair must be counted once")

-- 8d. Saves through an embedded, unhooked SavePosition (RCLootCouncil's f:SavePosition() on a
-- mouse-up) are seen by the next sweep: a click is repaired, a real move is kept as a drag.
local winM, storeM = Registers(lib, "WinM", {})
local winN, storeN = Registers(lib, "WinN", { point = "CENTER", x = 0, y = 0 })
Client.Tick()
embeddedSave(winM)
Storage(storeM, { point = "LEFT", x = 1120, y = 0, scale = 1 }, "the unhooked save stores the fitted spot")
Diag("LibWindowRepairs=3", "an unhooked save is not seen before the next sweep")
Client.Tick()
Storage(storeM, {}, "an unhooked save while held must be repaired on the next tick")
Expect(winM, "CENTER>CENTER -1280.0,0.0", "the repaired window must be back on its fitted spot")
Diag("LibWindowRepairs=4", "the unhooked repair must be counted")
winN:ClearAllPoints()
winN:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 2300, 300)
embeddedSave(winN)
Client.Tick()
Client.Tick("layout")
Storage(storeN, { point = "BOTTOM", x = -100, y = 300, scale = 1 }, "an unhooked save after a move must be kept")
Expect(winN, "BOTTOM>BOTTOM -100.0,300.0", "an unhooked drag across the seam must not be moved again")
Diag("LibWindowRepairs=4", "an unhooked drag must not count as a repair")
-- The hook path and the sweep path see one save once.
lib.SavePosition(winM)
Diag("LibWindowRepairs=5", "the hooked save must be repaired")
Client.Tick()
Client.Tick("layout")
Storage(storeM, {}, "the hooked repair must hold over the following sweeps")
Expect(winM, "CENTER>CENTER -1280.0,0.0", "the hooked repair must keep the fitted spot")
Diag("LibWindowRepairs=5", "the hook path and the sweep path together must count one repair")

-- 6. Unspanned puts moved windows back at their stored anchor; dragged and untouched ones stay.
Client.spanned = false
Client.Tick()
Expect(winA, "CENTER>CENTER 0.0,0.0", "unspanned must put the empty storage window back")
Expect(winE, "BOTTOM>BOTTOM 0.0,150.0", "unspanned must put the mapped window back")
Expect(winH, "CENTER>CENTER 0.0,0.0", "unspanned must put the later window back")
Expect(winP, "CENTER>CENTER 0.0,0.0", "unspanned must put the protected window back")
Expect(winB, "BOTTOM>BOTTOM -100.0,300.0", "unspanned must leave the dragged window alone")
Expect(winC, "TOPLEFT>TOPLEFT 100.0,-100.0", "unspanned must leave the Mainhand window alone")

-- 7. The game on the right half (CENTER/BOTTOM delta +1280,0).
Client.spanned = true
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(winA, "CENTER>CENTER 1280.0,0.0", "the window must follow the game to the right half")
Expect(winE, "BOTTOM>BOTTOM 1280.0,150.0", "the mapped window must follow the game to the right half")
Expect(winD, "RIGHT>RIGHT -100.0,0.0", "a window wholly on the right-half game needs nothing")
Expect(winC, "TOPLEFT>TOPLEFT 100.0,-100.0", "a window wholly on the left monitor must be left alone")
Expect(winB, "BOTTOM>BOTTOM -100.0,300.0", "the dragged window must stay")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()
Expect(winA, "CENTER>CENTER -1280.0,0.0", "the window must follow the game back to the left half")

-- 8e. A library upgrade replaces the functions (and drops the hooks): ticks do not hook again, the
-- next non-tick refresh does, once. The unhooked save in between is caught by that refresh's sweep.
DefineLibWindow(lib)
LibStub.minors[MAJOR] = 19
Client.Tick()
lib.SavePosition(winA)
Diag("LibWindowRepairs=5", "the upgraded, unhooked SavePosition must not be repaired by a hook")
Client.Tick("layout")
Diag("LibWindowLib=19", "the upgraded minor must show")
Diag("LibWindowRepairs=6", "the sweep must repair the unhooked save")
for key in pairs(storeA) do storeA[key] = nil end
lib.RestorePosition(winA)
Expect(winA, "CENTER>CENTER -1280.0,0.0", "the upgraded RestorePosition must be hooked again")
Client.Tick("layout")
Client.Tick()
lib.SavePosition(winA)
Storage(storeA, {}, "the upgraded SavePosition must be hooked again")
Diag("LibWindowRepairs=7", "the re-hooked SavePosition must run once per save")

-- 8f. More than 64 windows: ticks stop sweeping, non-tick refreshes still do.
for _ = 1, 70 do lib.RegisterConfig(Client.Frame(nil, holder), {}) end
Client.Tick("layout")
local winK = Window("WinK")
lib.windowData[winK] = { storage = {} }
winK:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
Client.Tick()
Expect(winK, "CENTER>CENTER 0.0,0.0", "a tick must not sweep more than 64 windows")
Client.Tick("layout")
Expect(winK, "CENTER>CENTER -1280.0,0.0", "a non-tick refresh must still sweep")

-- 8h. Another owner's windows are never taken: the world map (core places it, also when a map addon
-- registers it with LibWindow) and a window a bridge keeps in place with the preservePopup frame rule.
do
    local world = World()
    assert(Client.addon.Bridges:Register("MeterOwner", { contract = 1,
        data = { frameRules = { preservePopup = { { patterns = { "^MeterBase%d+$" } } } } } }),
        "the stand-in data bridge must register")
    local match = Client.addon.API.MatchesFrameRule
    assert(match("preservePopup", Client.Frame("MeterBase9", UIParent)) == true
        and match("preservePopup", Client.Frame("MeterOther", UIParent)) == false
        and match("noSuchRule", UIParent) == false and match("preservePopup", nil) == false,
        "MatchesFrameRule must answer for a declared rule and be false otherwise")
    local map = Registers(world, "WorldMapFrame", {})
    local meter = Registers(world, "MeterBase1", {})
    local plain = Registers(world, "PlainWindow", {})
    Client.Load(PATH)
    Client.Tick("layout")
    Client.Tick()
    Expect(map, "CENTER>CENTER 0.0,0.0", "the world map must be left to core")
    Expect(meter, "CENTER>CENTER 0.0,0.0", "a preservePopup window must be left alone")
    Expect(plain, "CENTER>CENTER -1280.0,0.0", "an ordinary window beside them must still move")
    Diag("LibWindowAnchors=1/1", "only the ordinary window is counted")
    assert(next(Client.Errors()) == nil, "the bridge must raise no error")
end

-- 8i. Edits of the data that are not a SavePosition result are the addon's or the player's: kept,
-- taken as the window's data, and the window fitted again from it. Only a save is ever undone.
do
    local world = World()
    local embeddedSave = world.SavePosition
    -- The maintainer's case: a centred window with no stored scale, fitted; its stored scale set to
    -- 1.25 and a tick before the frame applies it.
    local winS, storeS = Registers(world, "WinPendingScale", {})
    -- An independent scale edit on a window that has a stored scale.
    local winT, storeT = Registers(world, "WinScaleEdit", { point = "CENTER", x = 0, y = 80, scale = 0.8 })
    -- An options slider changes stored x while the window has not moved.
    local winU, storeU = Registers(world, "WinSlider", { point = "CENTER", x = 0, y = -200 })
    Client.Load(PATH)
    Client.Tick()
    Expect(winS, "CENTER>CENTER -1280.0,0.0", "the pending-scale window must be fitted")
    Expect(winT, "CENTER>CENTER -1600.0,100.0", "the scaled window must be fitted")
    Expect(winU, "CENTER>CENTER -1280.0,-200.0", "the slider window must be fitted")

    storeS.scale = 1.25
    Client.Tick()
    Storage(storeS, { scale = 1.25 }, "a pending scale edit must survive a tick")
    assert(winS:GetScale() == 1, "the frame must not have the pending scale yet")
    Client.Tick("layout")
    Storage(storeS, { scale = 1.25 }, "a pending scale edit must survive a full refresh")
    world.RestorePosition(winS)
    assert(winS:GetScale() == 1.25, "the library must apply the stored scale")
    Expect(winS, "CENTER>CENTER -1024.0,0.0", "the window must be fitted again at its new scale")
    Storage(storeS, { scale = 1.25 }, "applying the scale must leave the data as the addon set it")
    -- A click save after that: the position goes back, the scale (the frame's own now) stays.
    world.SavePosition(winS)
    Storage(storeS, { scale = 1.25 }, "a save must restore the position and keep the edited scale")
    Expect(winS, "CENTER>CENTER -1024.0,0.0", "the window must stay fitted at its new scale")
    Diag("LibWindowRepairs=1", "the save is the only repair")

    storeT.scale = 1
    Client.Tick()
    Client.Tick("layout")
    Storage(storeT, { point = "CENTER", x = 0, y = 80, scale = 1 }, "an edit of a stored scale must be kept")
    world.RestorePosition(winT)
    Expect(winT, "CENTER>CENTER -1280.0,80.0", "the window must be fitted again at its edited scale")
    Diag("LibWindowRepairs=1", "a scale edit must not count as a repair")

    storeU.x = 50
    Client.Tick()
    Storage(storeU, { point = "CENTER", x = 50, y = -200 }, "a position edit must not be reverted")
    Expect(winU, "CENTER>CENTER -1230.0,-200.0", "the window must follow the edited position")
    Client.Tick("layout")
    Expect(winU, "CENTER>CENTER -1230.0,-200.0", "the edited window must be stable")
    Diag("LibWindowRepairs=1", "a position edit must not count as a repair")
    -- Not taken as a drag: a later click save is still undone, back to the edited data.
    embeddedSave(winU)
    Client.Tick()
    Storage(storeU, { point = "CENTER", x = 50, y = -200 }, "a save after the edit must go back to the edit")
    Expect(winU, "CENTER>CENTER -1230.0,-200.0", "the repaired window must be back on its fitted spot")
    Diag("LibWindowRepairs=2", "the save after the edit must be repaired")
    assert(next(Client.Errors()) == nil, "the edits must raise no error")
end

-- 8j. A profile switch re-registers the window with another table: nothing is written into either
-- table by the bridge, the window follows the new profile, the old one keeps its default.
do
    local world = World()
    local embeddedRegister, embeddedRestore = world.RegisterConfig, world.RestorePosition
    local profile1, profile2 = {}, { point = "CENTER", x = 0, y = -300 }
    local winQ = Registers(world, "WinProfile", profile1)
    Client.Load(PATH)
    Client.Tick()
    Expect(winQ, "CENTER>CENTER -1280.0,0.0", "the first profile's window must be fitted")
    world.SavePosition(winQ)
    Storage(profile1, {}, "a save must keep the first profile's default")
    Diag("LibWindowRepairs=1", "the first profile's save must be repaired")

    world.RegisterConfig(winQ, profile2)
    Client.Tick()
    Client.Tick("layout")
    Storage(profile1, {}, "the old profile must keep its default after the switch")
    Storage(profile2, { point = "CENTER", x = 0, y = -300 }, "the new profile must not be written before its restore")
    world.RestorePosition(winQ)
    Expect(winQ, "CENTER>CENTER -1280.0,-300.0", "the window must follow the new profile")
    Client.Tick()
    Client.Tick("layout")
    Storage(profile1, {}, "the old profile must stay untouched")
    Storage(profile2, { point = "CENTER", x = 0, y = -300 }, "the new profile must stay untouched")
    Diag("LibWindowRepairs=1", "a profile switch must not count as a repair")
    world.SavePosition(winQ)
    Storage(profile2, { point = "CENTER", x = 0, y = -300 }, "a save must go back to the new profile's data")
    Storage(profile1, {}, "a save must never reach the old profile")
    Expect(winQ, "CENTER>CENTER -1280.0,-300.0", "the window must stay on the new profile's fitted spot")
    Diag("LibWindowRepairs=2", "the new profile's save must be repaired")

    -- Back through functions embedded before the hooks: the sweep sees the other table.
    embeddedRegister(winQ, profile1)
    Client.Tick()
    Storage(profile1, {}, "an unhooked switch back must not write the old profile")
    Storage(profile2, { point = "CENTER", x = 0, y = -300 }, "an unhooked switch back must not write the new profile")
    embeddedRestore(winQ)
    Client.Tick()
    Expect(winQ, "CENTER>CENTER -1280.0,0.0", "the window must follow the profile switched back to")
    Storage(profile1, {}, "the profile switched back to must stay at its default")
    Diag("LibWindowRepairs=2", "an unhooked switch must not count as a repair")
    assert(next(Client.Errors()) == nil, "the profile switch must raise no error")
end

-- 8g. Another bridge's own SavePosition repair hooked after this one or before it, restoring through
-- RestorePosition or (like Bridges/SilverDragon) with its own SetPoint: one save leaves the data back
-- at the default and the window on the fitted spot, the other hook does not make this one hook
-- again, the sweep finds nothing left to repair, and nothing loops.
local function OtherRepair(target, frame, storage, restore)
    local busy = false
    hooksecurefunc(target, "SavePosition", function(saved)
        if saved ~= frame or busy then return end
        busy = true
        storage.point, storage.x, storage.y = "CENTER", 0, 0
        if restore then
            target.RestorePosition(frame)
        else
            frame:ClearAllPoints()
            frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        end
        frame:ClearAllPoints()
        frame:SetPoint("CENTER", UIParent, "CENTER", -1280, 0)
        busy = false
    end)
end

for _, case in ipairs({ { false, true }, { true, true }, { false, false }, { true, false } }) do
    local otherFirst, restore = case[1], case[2]
    local order = (otherFirst and "the other hook first" or "the other hook second")
        .. (restore and " with RestorePosition" or " with SetPoint")
    lib = World()
    local winS, storeS = Registers(lib, "WinS", { point = "CENTER", x = 0, y = 0 })
    if otherFirst then OtherRepair(lib, winS, storeS, restore) end
    Client.Load(PATH)
    if not otherFirst then OtherRepair(lib, winS, storeS, restore) end
    Client.Tick("layout")
    Client.Tick()
    Expect(winS, "CENTER>CENTER -1280.0,0.0", order .. ": the window must move")
    -- The other hook first with RestorePosition: that runs this bridge's restore hook, which reads
    -- the data the other hook just put back plus the scale (1) LibWindow saved; that is what goes back.
    local want = (otherFirst and restore) and { point = "CENTER", x = 0, y = 0, scale = 1 }
        or { point = "CENTER", x = 0, y = 0 }
    for round = 1, 2 do
        lib.SavePosition(winS)
        Storage(storeS, want, order .. ": the data must be back at the default")
        Expect(winS, "CENTER>CENTER -1280.0,0.0", order .. ": the window must stay on the fitted spot")
        Diag("LibWindowRepairs=" .. round, order .. ": one save must be one repair")
        Client.Tick("layout")
        Client.Tick()
        Expect(winS, "CENTER>CENTER -1280.0,0.0", order .. ": the window must be stable after refreshes")
    end
    assert(next(Client.Errors()) == nil, order .. ": the bridge must raise no error")
end

-- 9. Diagnostics and errors
local diag = Client.Diagnostics()
assert(type(diag) == "string" and diag:find("LibWindowAnchors=1/1 LibWindowRepairs=2 LibWindowLib=18", 1, true),
    "diagnostics must show LibWindowAnchors, LibWindowRepairs and LibWindowLib, got " .. tostring(diag))
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- A stationary window does not prove that changes to vendor data came from a save.
do
    local world = World()
    local window, storage = Registers(world, "ProfileWindow", {})
    Client.Load(PATH)
    Client.Tick()
    storage.scale = 1.25
    Client.Tick()
    Storage(storage, { scale = 1.25 }, "retain a scale edit before the vendor applies it")
    world.RestorePosition(window)
    assert(window:GetScale() == 1.25)
    storage.point, storage.x, storage.y = "TOPRIGHT", -80, -60
    Client.Tick()
    Storage(storage, {point="TOPRIGHT", x=-80, y=-60, scale=1.25}, "retain a pending position edit")
    storage.point, storage.x, storage.y = "CENTER", 0, 0
    world.RestorePosition(window)
    Client.Tick()
    -- A different profile can legitimately contain exactly the anchor that a
    -- save of the fitted window would produce. Binding identity distinguishes it.
    local sameAnchor = {}
    world.windowData[window].storage = sameAnchor
    world.SavePosition(window)
    assert(sameAnchor.point and sameAnchor.scale == 1.25, "a new profile owns its own save")
    Client.Tick()
    assert(sameAnchor.point and sameAnchor.scale == 1.25, "a sweep cannot erase the new profile")
    local replacement = { point = "TOPLEFT", x = 70, y = -90, scale = 0.8 }
    world.windowData[window].storage = replacement   -- embedded registration, before RestorePosition
    Client.Tick()
    Storage(replacement, { point = "TOPLEFT", x = 70, y = -90, scale = 0.8 }, "retain new profile")
    world.RestorePosition(window)
    Expect(window, "TOPLEFT>TOPLEFT 87.5,-112.5", "vendor applies the new profile")
    Storage(storage, {point="CENTER", x=0, y=0, scale=1.25}, "retain the previous profile too")
end

print("PASS: LibWindow bridge (inert off Forever, late library, seam windows, Mainhand and far windows left alone, names and scale, save repair, drags, combat, unhooked embedded saves, scale and position edits, profile switch, unspanned, right half, upgrade re-hook, sweep limit, second repair hook)")
