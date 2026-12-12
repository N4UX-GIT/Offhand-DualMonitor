-- Bridges/DoesItDie/Bridge.lua: inert loads, the options window and the tick viewer moved from
-- their default spots onto the game rectangle, the tick viewer re-anchored by the addon before
-- each open, a viewer centred on the options window, dragged, unspanned and right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/DoesItDie/Bridge.lua"
local ID = "DoesItDie"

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

local function Options()                             -- Options.lua createWindow
    local f = Client.Frame("DoesItDieOptions", UIParent, { shown = false })
    f:SetPoint("CENTER")
    return f
end

-- Options.lua createTickViewer: hidden, no anchor until toggleTickViewer places it.
local function TickViewer()
    return Client.Frame("DoesItDieLearnedTicks", UIParent, { shown = false })
end

-- Options.lua toggleTickViewer
local function Toggle(viewer, options)
    if viewer:IsShown() then return viewer:Hide() end
    viewer:ClearAllPoints()
    if options and options:IsShown() then
        viewer:SetPoint("CENTER", options, "CENTER", 0, 0)
    else
        viewer:SetPoint("CENTER")
    end
    viewer:Show()
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when DoesItDie is not loaded
Inert(nil, "without DoesItDie")

-- 3. Inert on a non-Forever client
Inert({ loaded = { DoesItDie = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active, game on the left half: CENTER delta -1280,0
Client.Reset({ loaded = { DoesItDie = true } })
Client.LoadOffhand()
local options = Options()
Client.Load(PATH)
assert(Listed(), "the bridge must register when DoesItDie is loaded on Forever")
Client.Tick()
Expect(options, "CENTER>CENTER -1280.0,0.0", "the options window must move to the game monitor")
Diag("DoesItDieAnchors=1/2", "diagnostics must count one moved window")

-- 5. The tick viewer, created after the bridge loaded, is picked up by the next tick
local viewer = TickViewer()
Toggle(viewer)
Client.Tick()
Expect(viewer, "CENTER>CENTER -1280.0,0.0", "the tick viewer created later must move to the game monitor")

-- 6. Re-anchored to the default before the next open, it is fitted at once by the OnShow hook
Toggle(viewer)
Toggle(viewer)
Expect(viewer, "CENTER>CENTER -1280.0,0.0", "the tick viewer re-anchored on open must be fitted at once")

-- 7. Centred on the options window while that is shown: it follows the window and is left alone
Toggle(viewer)
options:Show()
Toggle(viewer, options)
Client.Tick()
Expect(viewer, "CENTER>CENTER@DoesItDieOptions 0.0,0.0", "a tick viewer on the options window must be left alone")
options:Hide()
Toggle(viewer)

-- 8. The game on the right half: CENTER delta 1280,0
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(options, "CENTER>CENTER 1280.0,0.0", "the options window must follow the game to the right half")
Toggle(viewer)
Expect(viewer, "CENTER>CENTER 1280.0,0.0", "the tick viewer must open on the game on the right half")
Toggle(viewer)
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()

-- 9. A dragged window is left alone; unspanned puts moved windows back
options:ClearAllPoints()
options:SetPoint("CENTER", UIParent, "CENTER", 400, 80)
Client.Tick()
Expect(options, "CENTER>CENTER 400.0,80.0", "a dragged options window must be left alone")
Toggle(viewer)
Client.spanned = false
Client.Tick()
Expect(viewer, "CENTER>CENTER 0.0,0.0", "unspanned, the tick viewer must go back to its default")
Expect(options, "CENTER>CENTER 400.0,80.0", "unspanned, a dragged options window must stay where the player put it")

-- 10. Diagnostics and errors
Diag("DoesItDieAnchors=0/2", "diagnostics must count no moved windows")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: DoesItDie bridge (inert loads, windows fit, late viewer, re-anchored on open, on options, dragged, unspanned, right half)")
