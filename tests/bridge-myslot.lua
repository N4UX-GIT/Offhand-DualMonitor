-- Bridges/Myslot/Bridge.lua: inert loads, the unnamed main window reached through
-- LibStub("Myslot-5.0").MainFrame (absent LibStub, library not yet registered, then published),
-- moved onto the game rectangle, dragged, unspanned and right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/Myslot/Bridge.lua"
local ID = "Myslot"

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

-- gui.lua: an unnamed frame on UIParent, SetPoint("CENTER", 0, 0), then Hide.
local function MainFrame()
    local f = Client.Frame(nil, UIParent, { shown = false })
    f:SetPoint("CENTER", 0, 0)
    return f
end

-- LibStub with the silent lookup: libs[name], nil (no error) when missing and silent.
local libs = {}
local function UseLibStub()
    libs = {}
    LibStub = setmetatable({}, { __call = function(_, name, silent)
        if libs[name] == nil and not silent then error("Cannot find a library instance of " .. tostring(name)) end
        return libs[name]
    end })
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Myslot is not loaded
Inert(nil, "without Myslot")

-- 3. Inert on a non-Forever client
Inert({ loaded = { Myslot = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Without LibStub the bridge finds nothing and raises no error
Client.Reset({ loaded = { Myslot = true } })
Client.LoadOffhand()
local main = MainFrame()
Client.Load(PATH)
assert(Listed(), "the bridge must register when Myslot is loaded on Forever")
Client.Tick()
Expect(main, "CENTER>CENTER 0.0,0.0", "without LibStub the main window must not be found")
Diag("MyslotAnchors=0/1", "diagnostics must count no moved window without LibStub")

-- 5. LibStub present, Myslot-5.0 not registered yet (before ADDON_LOADED): still nothing, no error
UseLibStub()
Client.Tick()
Expect(main, "CENTER>CENTER 0.0,0.0", "before Myslot-5.0 is registered the main window must not be found")
assert(next(Client.Errors()) == nil, "the silent lookup must raise no error")

-- 6. Myslot-5.0 published with MainFrame: the next tick moves it, game on the left half
libs["Myslot-5.0"] = { MainFrame = main }
Client.Tick()
Expect(main, "CENTER>CENTER -1280.0,0.0", "the main window must move to the game monitor")
Diag("MyslotAnchors=1/1", "diagnostics must count the moved main window")
main:Show()
Expect(main, "CENTER>CENTER -1280.0,0.0", "the main window must stay on the game monitor when shown")

-- 7. The game on the right half: CENTER delta 1280,0
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(main, "CENTER>CENTER 1280.0,0.0", "the main window must follow the game to the right half")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()

-- 8. Unspanned puts it back
Client.spanned = false
Client.Tick()
Expect(main, "CENTER>CENTER 0.0,0.0", "unspanned, the main window must go back to its default")
Client.spanned = true
Client.Tick()
Expect(main, "CENTER>CENTER -1280.0,0.0", "spanned again, the main window must move to the game monitor")

-- 9. A dragged window is left alone, spanned or not
main:ClearAllPoints()
main:SetPoint("CENTER", UIParent, "CENTER", 400, 80)
Client.Tick()
Expect(main, "CENTER>CENTER 400.0,80.0", "a dragged main window must be left alone")
Client.spanned = false
Client.Tick()
Expect(main, "CENTER>CENTER 400.0,80.0", "unspanned, a dragged main window must stay where the player put it")

-- 10. A MainFrame that is not a frame is ignored
libs["Myslot-5.0"] = { MainFrame = "not a frame" }
Client.Tick()
Diag("MyslotAnchors=0/1", "diagnostics must count no moved window")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: Myslot bridge (inert loads, no LibStub, silent lookup, get spot, dragged, unspanned, right half)")
