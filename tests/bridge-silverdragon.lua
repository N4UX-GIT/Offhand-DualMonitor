-- Bridges/SilverDragon/Bridge.lua: inert loads, SilverDragon's popup anchor, browser and
-- history windows moved from their default spots onto the game rectangle, dragged frames,
-- and LibWindow saves of a moved frame put back to SilverDragon's factory default.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/SilverDragon/Bridge.lua"
local ID = "SilverDragon"

local function Expect(frame, want, message)
    local got = Client.Point(frame)
    assert(got == want, string.format("%s: expected %s, got %s", message, want, got))
end

local function Listed()
    for _, id in ipairs(Client.addon.Bridges:List()) do
        if id == ID then return true end
    end
    return false
end

local function Inert(options, message)
    Client.Reset(options)
    Client.LoadOffhand()
    Client.Load(PATH)
    local frames, timers, tickers, slashes = Client.Counts()
    assert(frames == 0 and timers == 0 and tickers == 0 and slashes == 0,
        message .. ": the bridge must create no frame, timer, ticker or slash command")
    assert(not Listed(), message .. ": the bridge must not register")
end

local function Diag(token, message)
    local text = Client.Diagnostics() or ""
    assert(string.find(text, token, 1, true), string.format("%s: expected %s in %s", message, token, text))
end

-- A LibWindow-1.1 stand-in: RegisterConfig/RestorePosition as SilverDragon uses them, and
-- SavePosition with LibWindow's own nearest-edge rule, from the rect the test gives the frame.
local function NewLibWindow()
    local lib = { windowData = {}, minor = 1 }
    function lib.RegisterConfig(frame, storage)
        lib.windowData[frame] = { storage = storage }
    end
    function lib.RestorePosition(frame)
        local s = lib.windowData[frame].storage
        frame:SetScale(s.scale or 1)
        frame:ClearAllPoints()
        frame:SetPoint(s.point, UIParent, s.point, s.x, s.y)
    end
    function lib.SavePosition(frame)
        local s = lib.windowData[frame].storage
        local left, right, bottom, top = frame.left, frame.right, frame.bottom, frame.top
        local pw, ph = UIParent:GetWidth(), UIParent:GetHeight()
        local x, y, point
        if left < pw - right and left < math.abs((left + right) / 2 - pw / 2) then
            x, point = left, "LEFT"
        elseif pw - right < math.abs((left + right) / 2 - pw / 2) then
            x, point = right - pw, "RIGHT"
        else
            x, point = (left + right) / 2 - pw / 2, ""
        end
        if bottom < ph - top and bottom < math.abs((bottom + top) / 2 - ph / 2) then
            y, point = bottom, "BOTTOM" .. point
        elseif ph - top < math.abs((bottom + top) / 2 - ph / 2) then
            y, point = top - ph, "TOP" .. point
        else
            y = (bottom + top) / 2 - ph / 2
        end
        if point == "" then point = "CENTER" end
        s.x, s.y, s.point, s.scale = x, y, point, 1
        frame:ClearAllPoints()
        frame:SetPoint(point, UIParent, point, x, y)
    end
    return lib
end

local function UseLibStub(lib)
    LibStub = setmetatable({}, { __call = function(_, name)
        if name == "LibWindow-1.1" then return lib, lib.minor end
    end })
end

local function Rect(frame, left, bottom, width, height)
    frame.left, frame.bottom, frame.right, frame.top = left, bottom, left + width, bottom + height
end

-- SilverDragon as targets/module.lua, Browser/browser.lua and History/module.lua set it up.
local function NewSilverDragon(lib)
    local db = {
        anchor = { point = "BOTTOMRIGHT", x = -260, y = 270, scale = 1 },
        browser = { point = "CENTER", x = 0, y = 0, scale = 1 },
        history = { point = "LEFT", x = 50, y = 0, scale = 1 },
    }
    local module = {}
    SilverDragon = { GetModule = function(_, name) if name == "ClickTarget" then return module end end }
    local anchor = Client.Frame(nil, UIParent, { shown = false })
    lib.RegisterConfig(anchor, db.anchor)
    lib.RestorePosition(anchor)
    module.anchor = anchor
    return module, db
end

local function NewWindow(lib, name, storage)
    local f = Client.Frame(name, UIParent, { shown = false })
    lib.RegisterConfig(f, storage)
    lib.RestorePosition(f)
    return f
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when SilverDragon is not loaded
Inert(nil, "without SilverDragon")

-- 3. Inert on a non-Forever client
Inert({ loaded = { SilverDragon = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active: every frame moves from its default spot to the game rectangle (left half)
Client.Reset({ loaded = { SilverDragon = true } })
Client.LoadOffhand()
local lib = NewLibWindow()
UseLibStub(lib)
local module, db = NewSilverDragon(lib)
local anchor = module.anchor
local browser = NewWindow(lib, "SilverDragonBrowserFrame", db.browser)
local history = NewWindow(lib, "SilverDragonHistoryFrame", db.history)
local rawSave = lib.SavePosition
Client.Load(PATH)
assert(Listed(), "the bridge must register when SilverDragon is loaded on Forever")
Client.Tick()
Expect(anchor, "BOTTOMRIGHT>BOTTOMRIGHT -2820.0,270.0", "the popup anchor must move to the game monitor's corner")
Expect(browser, "CENTER>CENTER -1280.0,0.0", "the browser must move to the game monitor")
Expect(history, "LEFT>LEFT 50.0,0.0", "the history window is already on the game monitor's left edge")
Diag("SilverDragonAnchors=2/3", "diagnostics must count two moved frames")

-- 8. A popup click or close saves the anchor where this file put it: the default goes back
Rect(anchor, 2050, 270, 250, 100)                    -- BOTTOMRIGHT at 2300,270
lib.SavePosition(anchor)
assert(db.anchor.point == "BOTTOMRIGHT" and db.anchor.x == -260 and db.anchor.y == 270,
    "a save of the moved anchor must leave SilverDragon's factory default in the profile")
Expect(anchor, "BOTTOMRIGHT>BOTTOMRIGHT -2820.0,270.0", "after the save the anchor must stay on the game monitor")
Diag("SilverDragonRepairs=1", "diagnostics must count one repaired save")

-- 8. A newer LibWindow (a higher minor version) replaces SavePosition: hooked by the next refresh
lib.SavePosition = function(frame) rawSave(frame) end
lib.minor = 2
lib.SavePosition(anchor)
assert(db.anchor.point == "BOTTOM" and db.anchor.x == -385, "an unhooked SavePosition stores the moved spot")
lib.RestorePosition(anchor)
db.anchor.point, db.anchor.x, db.anchor.y = "BOTTOMRIGHT", -260, 270
lib.RestorePosition(anchor)
Client.Tick()
Expect(anchor, "BOTTOMRIGHT>BOTTOMRIGHT -2820.0,270.0", "the anchor back at its default must be moved again")
lib.SavePosition(anchor)
assert(db.anchor.point == "BOTTOMRIGHT" and db.anchor.x == -260, "a replaced SavePosition must be hooked again")
Diag("SilverDragonRepairs=2", "diagnostics must count two repaired saves")

-- 8. Must not touch: another addon's LibWindow frame, and a frame with renamed storage keys
local foreign, foreignStore = Client.Frame("OtherWindow", UIParent), { point = "CENTER", x = 0, y = 0 }
lib.RegisterConfig(foreign, foreignStore)
Rect(foreign, 1155, 670, 250, 100)
lib.SavePosition(foreign)
assert(foreignStore.point == "LEFT" and foreignStore.x == 1155, "another addon's saved window must be left alone")
lib.windowData[browser].names = { x = "left" }
Rect(browser, 1155, 670, 250, 100)                   -- CENTER at 1280,720: where this file put it
lib.SavePosition(browser)
assert(db.browser.point == "LEFT" and db.browser.x == 1155, "renamed storage keys must be left alone")
Expect(browser, "LEFT>LEFT 1155.0,0.0", "with renamed keys the save stands")
Diag("SilverDragonRepairs=2", "diagnostics must not count saves left alone")
lib.windowData[browser].names = nil
lib.SavePosition(browser)                            -- still at 1280,720, saved again
assert(db.browser.point == "CENTER" and db.browser.x == 0 and db.browser.y == 0,
    "a save of the browser where this file put it must leave the factory default")
Expect(browser, "CENTER>CENTER -1280.0,0.0", "after the save the browser must stay on the game monitor")
Diag("SilverDragonRepairs=3", "diagnostics must count three repaired saves")

-- 6. An anchor the player alt-dragged is saved as theirs and left alone
Rect(anchor, 1000, 500, 250, 100)
lib.SavePosition(anchor)
assert(db.anchor.point == "LEFT" and db.anchor.x == 1000 and db.anchor.y == -170,
    "a dragged anchor's save must stay as LibWindow wrote it")
Client.Tick()
Expect(anchor, "LEFT>LEFT 1000.0,-170.0", "a dragged anchor must be left alone")

-- 6. Unspanned puts moved frames back; a save then changes nothing
lib.RestorePosition(browser)                         -- the profile holds the factory default again
Client.Tick()
Expect(browser, "CENTER>CENTER -1280.0,0.0", "a browser back at its default must be moved again")
Client.spanned = false
Client.Tick()
Expect(browser, "CENTER>CENTER 0.0,0.0", "unspanned, the browser must go back to its default")
Expect(anchor, "LEFT>LEFT 1000.0,-170.0", "unspanned, a dragged anchor must stay where the player put it")
Rect(browser, 2435, 670, 250, 100)
lib.SavePosition(browser)
assert(db.browser.point == "CENTER" and db.browser.x == 0, "unspanned, a save must stay as LibWindow wrote it")
Diag("SilverDragonRepairs=3", "diagnostics must count no repair unspanned")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 5. Frames created after the bridge loaded are picked up by the next tick
Client.Reset({ loaded = { SilverDragon = true } })
Client.LoadOffhand()
SilverDragon = nil
LibStub = nil
Client.Load(PATH)
lib = NewLibWindow()
UseLibStub(lib)
module, db = NewSilverDragon(lib)
Client.Tick()
Expect(module.anchor, "BOTTOMRIGHT>BOTTOMRIGHT -2820.0,270.0", "an anchor created later must be moved by the next tick")
Rect(module.anchor, 2050, 270, 250, 100)
lib.SavePosition(module.anchor)
assert(db.anchor.point == "BOTTOMRIGHT", "a LibWindow found later must be hooked by a tick")

-- 7. The game on the right half: the anchor's corner is the screen's, the others move
Client.Reset({ loaded = { SilverDragon = true }, rect = { 2560, 0, 5120, 1440 } })
Client.LoadOffhand()
lib = NewLibWindow()
UseLibStub(lib)
module, db = NewSilverDragon(lib)
browser = NewWindow(lib, "SilverDragonBrowserFrame", db.browser)
history = NewWindow(lib, "SilverDragonHistoryFrame", db.history)
Client.Load(PATH)
Client.Tick()
Expect(module.anchor, "BOTTOMRIGHT>BOTTOMRIGHT -260.0,270.0", "right half: the anchor is already in the game monitor's corner")
Expect(browser, "CENTER>CENTER 1280.0,0.0", "right half: the browser must move to the game monitor")
Expect(history, "LEFT>LEFT 2610.0,0.0", "right half: the history window must move to the game monitor")
Rect(history, 2610, 670, 240, 100)                   -- LEFT at 2610,720
lib.SavePosition(history)
assert(db.history.point == "LEFT" and db.history.x == 50 and db.history.y == 0,
    "right half: a save of the moved history window must leave the factory default")
Expect(history, "LEFT>LEFT 2610.0,0.0", "right half: after the save the history window must stay on the game monitor")

-- 8. In combat the anchor (protected once a secure popup hangs off it) waits
Client.Reset({ loaded = { SilverDragon = true }, combat = true })
Client.LoadOffhand()
lib = NewLibWindow()
UseLibStub(lib)
module, db = NewSilverDragon(lib)
module.anchor.protected = true
Client.Load(PATH)
Client.Tick()
Expect(module.anchor, "BOTTOMRIGHT>BOTTOMRIGHT -260.0,270.0", "in combat a protected anchor must not move")
Client.combat = false
Client.Tick()
Expect(module.anchor, "BOTTOMRIGHT>BOTTOMRIGHT -2820.0,270.0", "after combat the anchor must move")

-- 9. Diagnostics and errors
Diag("SilverDragonAnchors=1/3", "diagnostics must count one moved frame")
Diag("SilverDragonRepairs=0", "diagnostics must count no repairs")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: SilverDragon bridge")
