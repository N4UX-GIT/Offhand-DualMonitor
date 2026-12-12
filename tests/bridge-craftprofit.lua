-- Bridges/CraftProfit/Bridge.lua: inert loads, the options window and blocked-actions report
-- moved from their default spots onto the game rectangle, dragged, unspanned and right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/CraftProfit/Bridge.lua"
local ID = "CraftProfit"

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

local function Options()                             -- Options.lua Options:Open
    local f = Client.Frame("CraftProfitOptionsWindow", UIParent)
    f:Hide()
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
    return f
end

local function BlockedCopy()                         -- Blocked.lua Blocked:ShowCopy
    local f = Client.Frame("CraftProfitBlockedCopy", UIParent, { shown = false })
    f:SetPoint("CENTER")
    return f
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when CraftProfit is not loaded
Inert(nil, "without CraftProfit")

-- 3. Inert on a non-Forever client
Inert({ loaded = { CraftProfit = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active, game on the left half: CENTER delta -1280,0
Client.Reset({ loaded = { CraftProfit = true } })
Client.LoadOffhand()
local options = Options()
Client.Load(PATH)
assert(Listed(), "the bridge must register when CraftProfit is loaded on Forever")
Client.Tick()
Expect(options, "CENTER>CENTER -1280.0,40.0", "the options window must move to the game monitor")
Diag("CraftProfitAnchors=1/2", "diagnostics must count one moved window")

-- 5. A window created after the bridge loaded (the first /cf blocked) is picked up by the next tick
local copy = BlockedCopy()
Client.Tick()
Expect(copy, "CENTER>CENTER -1280.0,0.0", "the blocked-actions report created later must move")
Diag("CraftProfitAnchors=2/2", "diagnostics must count two moved windows")

-- 6. The game on the right half: CENTER delta 1280,0
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(options, "CENTER>CENTER 1280.0,40.0", "the options window must follow the game to the right half")
Expect(copy, "CENTER>CENTER 1280.0,0.0", "the report must follow the game to the right half")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()

-- 7. A dragged window is left alone; unspanned puts moved windows back
options:ClearAllPoints()
options:SetPoint("CENTER", UIParent, "CENTER", 400, 80)
Client.Tick()
Expect(options, "CENTER>CENTER 400.0,80.0", "a dragged options window must be left alone")
Client.spanned = false
Client.Tick()
Expect(copy, "CENTER>CENTER 0.0,0.0", "unspanned, the report must go back to its default")
Expect(options, "CENTER>CENTER 400.0,80.0", "unspanned, a dragged window must stay where the player put it")

-- 8. The game on the right half from the start
Client.Reset({ loaded = { CraftProfit = true }, rect = { 2560, 0, 5120, 1440 } })
Client.LoadOffhand()
options = Options()
Client.Load(PATH)
Client.Tick()
Expect(options, "CENTER>CENTER 1280.0,40.0", "right half: the options window must move to the game monitor")

-- 9. Diagnostics and errors
Diag("CraftProfitAnchors=1/2", "diagnostics must count one moved window")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: CraftProfit bridge (inert loads, windows fit, dragged, unspanned, right half)")
