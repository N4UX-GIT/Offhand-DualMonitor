-- Bridges/Auctionator/Bridge.lua: Auctionator's four dialogs follow the game rectangle while they
-- are at Auctionator's default (TOP 0,-135 on UIParent), dragged or otherwise anchored dialogs are
-- left alone, and the bridge is inert when not active.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/Auctionator/Bridge.lua"
local ID = "Auctionator"

local function Registered()
    for _, id in ipairs(Client.addon.Bridges:List()) do
        if id == ID then return true end
    end
    return false
end

local function Inert(options, label)
    Client.Reset(options)
    Client.LoadOffhand()
    Client.Load(PATH)
    local frames, timers, tickers, slashes = Client.Counts()
    assert(frames == 0 and timers == 0 and tickers == 0 and slashes == 0,
        label .. ": the bridge must create no frame, timer, ticker or slash command")
    assert(not Registered(), label .. ": the bridge must not register")
end

local function Expect(frame, want, message)
    local got = Client.Point(frame)
    assert(got == want, string.format("%s: expected %s, got %s", message, want, got))
end

-- Source/Components/Dialogs.lua GenerateDialog: AuctionatorDialog<n> on UIParent, TOP 0,-135.
local function Dialog(index, hidden)
    local dialog = Client.Frame("AuctionatorDialog" .. index, UIParent, { shown = not hidden })
    dialog:SetPoint("TOP", 0, -135)
    dialog:SetSize(450, 100)
    return dialog
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Auctionator is not loaded
Inert({}, "Auctionator not loaded")

-- 3. Inert on a non-Forever client
Inert({ loaded = { Auctionator = true }, toc = 120107 }, "retail client")

-- 4. Active, game on the left half (0..2560 of 5120): TOP delta (0 + 2560) / 2 - 2560 = -1280, 0.
Client.Reset({ loaded = { Auctionator = true } })
Client.LoadOffhand()
local dialog1, dialog2 = Dialog(1), Dialog(2)
Client.Load(PATH)
assert(Registered(), "the bridge must register when Auctionator is loaded on Forever")
Client.Tick()
Expect(dialog1, "TOP>TOP -1280.0,-135.0", "the first dialog must move to the top of the game rectangle")
Expect(dialog2, "TOP>TOP -1280.0,-135.0", "the second dialog must move to the top of the game rectangle")
assert(Client.Diagnostics():find("AuctionatorAnchors=2/4", 1, true),
    "diagnostics must count the moved dialogs, got " .. tostring(Client.Diagnostics()))

-- 5. A dialog created after the bridge loaded (Auctionator makes them on first use) is picked up
local dialog3 = Dialog(3)
Client.Tick()
Expect(dialog3, "TOP>TOP -1280.0,-135.0", "a dialog created later must be moved by the next tick")

-- A dialog back at the default as it shows is moved by the OnShow hook, without a tick.
dialog1:Hide()
dialog1:ClearAllPoints()
dialog1:SetPoint("TOP", 0, -135)
dialog1:Show()
Expect(dialog1, "TOP>TOP -1280.0,-135.0", "a dialog at its default must move as it shows")

-- 6. A dragged dialog is left alone; unspanned puts moved dialogs back
dialog2:ClearAllPoints()
dialog2:SetPoint("TOP", UIParent, "TOP", 300, -200)
Client.Tick()
Expect(dialog2, "TOP>TOP 300.0,-200.0", "a dragged dialog must be left alone")
Client.spanned = false
Client.Tick()
Expect(dialog1, "TOP>TOP 0.0,-135.0", "unspanned must put the first dialog back at Auctionator's default")
Expect(dialog3, "TOP>TOP 0.0,-135.0", "unspanned must put the third dialog back at Auctionator's default")
Expect(dialog2, "TOP>TOP 300.0,-200.0", "unspanned must leave the dragged dialog alone")

-- 7. The game on the right half (2560..5120): TOP delta (2560 + 5120) / 2 - 2560 = 1280, 0.
Client.spanned = true
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(dialog1, "TOP>TOP 1280.0,-135.0", "the first dialog must follow the game to the right half")
Expect(dialog3, "TOP>TOP 1280.0,-135.0", "the third dialog must follow the game to the right half")
Expect(dialog2, "TOP>TOP 300.0,-200.0", "the dragged dialog must stay where the player put it")

-- 8. Must not touch: a dialog with a second anchor, one anchored to another frame, and a hidden
-- dialog first shown after the bridge loaded is moved as it shows.
local holder = Client.Frame("AuctionFrame", UIParent)
local dialog4 = Dialog(4, true)
dialog4:ClearAllPoints()
dialog4:SetPoint("TOP", holder, "TOP", 0, -135)
Client.Tick()
Expect(dialog4, "TOP>TOP@AuctionFrame 0.0,-135.0", "a dialog anchored to another frame must be left alone")
dialog4:ClearAllPoints()
dialog4:SetPoint("TOP", 0, -135)
dialog4:SetPoint("BOTTOM", 0, 100)
Client.Tick()
Expect(dialog4, "TOP>TOP 0.0,-135.0 | BOTTOM>BOTTOM 0.0,100.0", "a dialog with two anchors must be left alone")
dialog4:ClearAllPoints()
dialog4:SetPoint("TOP", 0, -135)
dialog4:Show()
Expect(dialog4, "TOP>TOP 1280.0,-135.0", "a hidden dialog at its default must move as it first shows")

-- 9. Diagnostics and errors
local diag = Client.Diagnostics()
assert(type(diag) == "string" and diag:find("AuctionatorAnchors=3/4", 1, true),
    "diagnostics must show AuctionatorAnchors, got " .. tostring(diag))
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: Auctionator bridge (inert load, dialog fit, late dialog, OnShow, dragged, unspanned, right half, must-not-touch)")
