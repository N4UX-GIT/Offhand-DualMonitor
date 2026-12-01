-- Bridges/BtWQuests/Bridge.lua: inert loads, the journal moved from its default
-- spot onto the game rectangle, a dragged journal, and the game on the right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/BtWQuests/Bridge.lua"
local ID = "BtWQuests"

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

-- The journal as BtWQuests.xml anchors it: <Anchor point="CENTER" x="0" y="0"/> on UIParent.
local function Journal()
    local f = Client.Frame("BtWQuestsFrame", UIParent, { shown = false })
    f:SetPoint("CENTER", 0, 0)
    return f
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when BtWQuests is not loaded
Inert(nil, "without BtWQuests")

-- 3. Inert on a non-Forever client
Inert({ loaded = { BtWQuests = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active: the journal moves to the middle of the game monitor (left half)
Client.Reset({ loaded = { BtWQuests = true } })
Client.LoadOffhand()
local journal = Journal()
Client.Load(PATH)
assert(Listed(), "the bridge must register when BtWQuests is loaded on Forever")
Client.Tick()
Expect(journal, "CENTER>CENTER -1280.0,0.0", "the journal must move to the game monitor")
Diag("BtWQuestsAnchors=1/1", "diagnostics must count the moved journal")

-- 8. Opening it re-fits at once (OnShow hook) after BtWQuests puts it back
journal:ClearAllPoints()
journal:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
journal:Show()
Expect(journal, "CENTER>CENTER -1280.0,0.0", "the OnShow hook must fit the journal as it opens")

-- 7. The game on the right half: the moved journal follows
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(journal, "CENTER>CENTER 1280.0,0.0", "the journal must follow the game to the right half")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()
Expect(journal, "CENTER>CENTER -1280.0,0.0", "the journal must follow the game back to the left half")

-- 6. A dragged journal is left alone; unspanned puts a moved journal back
Client.spanned = false
Client.Tick()
Expect(journal, "CENTER>CENTER 0.0,0.0", "unspanned, the journal must go back to its default")
Client.spanned = true
journal:ClearAllPoints()
journal:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 300, 900)
Client.Tick()
Expect(journal, "TOPLEFT>BOTTOMLEFT 300.0,900.0", "a dragged journal must be left alone")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 5. A journal created after the bridge loaded is picked up by the next tick
Client.Reset({ loaded = { BtWQuests = true } })
Client.LoadOffhand()
Client.Load(PATH)
Client.Tick()
local late = Journal()
Client.Tick()
Expect(late, "CENTER>CENTER -1280.0,0.0", "a journal created later must be moved by the next tick")

-- 7. The game on the right half from the start, with a scaled journal
Client.Reset({ loaded = { BtWQuests = true }, rect = { 2560, 0, 5120, 1440 } })
Client.LoadOffhand()
local scaled = Journal()
scaled:SetScale(0.8)
Client.Load(PATH)
Client.Tick()
Expect(scaled, "CENTER>CENTER 1600.0,0.0", "right half: the offset must be in the journal's own units")

-- 9. Diagnostics and errors
Diag("BtWQuestsAnchors=1/1", "diagnostics must count the moved journal")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: BtWQuests bridge")
