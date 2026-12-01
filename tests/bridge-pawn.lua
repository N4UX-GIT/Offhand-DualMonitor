-- Bridges/Pawn/Bridge.lua: inert loads, Pawn's main window and string dialogs moved from their
-- default centre onto the game rectangle, dragged windows, and the game on the right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/Pawn/Bridge.lua"
local ID = "Pawn"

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

-- PawnUI.xml: <Anchor point="CENTER" relativeTo="UIParent" relativePoint="CENTER" />
local function Window(name)
    local f = Client.Frame(name, UIParent, { shown = false })
    f:SetPoint("CENTER", UIParent, "CENTER")
    return f
end

local NAMES = { "PawnUIFrame", "PawnUIStringDialogSingleLine", "PawnUIStringDialogMultiLine" }

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Pawn is not loaded
Inert(nil, "without Pawn")

-- 3. Inert on a non-Forever client
Inert({ loaded = { Pawn = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active: every window moves to the centre of the game rectangle (left half)
Client.Reset({ loaded = { Pawn = true } })
Client.LoadOffhand()
local frames = {}
for _, name in ipairs(NAMES) do frames[name] = Window(name) end
Client.Load(PATH)
assert(Listed(), "the bridge must register when Pawn is loaded on Forever")
Client.Tick()
for _, name in ipairs(NAMES) do
    Expect(frames[name], "CENTER>CENTER -1280.0,0.0", name .. " must move to the game monitor")
end
Diag("PawnAnchors=3/3", "diagnostics must count three moved windows")

-- 7. The game on the right half: the moved windows follow
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(frames.PawnUIFrame, "CENTER>CENTER 1280.0,0.0", "the main window must follow the game to the right half")
Expect(frames.PawnUIStringDialogMultiLine, "CENTER>CENTER 1280.0,0.0",
    "the multi-line dialog must follow the game to the right half")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()

-- 6. A dragged window is left alone; unspanned puts moved windows back
local main = frames.PawnUIFrame
main:ClearAllPoints()
main:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 300, 1100)
Client.Tick()
Expect(main, "TOPLEFT>BOTTOMLEFT 300.0,1100.0", "a dragged window must be left alone")
Client.spanned = false
Client.Tick()
Expect(frames.PawnUIStringDialogSingleLine, "CENTER>CENTER 0.0,0.0", "unspanned, the dialog must go back to its default")
Expect(main, "TOPLEFT>BOTTOMLEFT 300.0,1100.0", "unspanned, a dragged window must stay where the player put it")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 5. A window created after the bridge loaded is picked up by the next tick
Client.Reset({ loaded = { Pawn = true } })
Client.LoadOffhand()
Client.Load(PATH)
local late = Window("PawnUIStringDialogSingleLine")
Client.Tick()
Expect(late, "CENTER>CENTER -1280.0,0.0", "a window created later must be moved by the next tick")

-- 8. A window shown at its default is fitted by the OnShow hook, before any tick
late:Hide()
late:ClearAllPoints()
late:SetPoint("CENTER", UIParent, "CENTER")
late:Show()
Expect(late, "CENTER>CENTER -1280.0,0.0", "a window shown at its default must be fitted on show")

-- 7. The game on the right half from the start
Client.Reset({ loaded = { Pawn = true }, rect = { 2560, 0, 5120, 1440 } })
Client.LoadOffhand()
local rightMain, rightSingle = Window("PawnUIFrame"), Window("PawnUIStringDialogSingleLine")
Client.Load(PATH)
Client.Tick()
Expect(rightMain, "CENTER>CENTER 1280.0,0.0", "right half: the main window must move to the game monitor")
Expect(rightSingle, "CENTER>CENTER 1280.0,0.0", "right half: the single-line dialog must move to the game monitor")

-- 9. Diagnostics and errors
Diag("PawnAnchors=2/3", "diagnostics must count two moved windows")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: Pawn bridge")
