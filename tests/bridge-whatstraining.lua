-- Bridges/WhatsTraining/Bridge.lua: inert loads, the training window, recipe source popup,
-- settings window and Train All confirmation moved from their default spots onto the game rectangle, a saved
-- (dragged) training window, unspanned and right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/WhatsTraining/Bridge.lua"
local ID = "WhatsTraining"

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

-- FloatingFrame.lua through wt.MakeMovable (Utils.lua): the saved WT_FloatingFramePoint when
-- there is one, else SetPoint("CENTER", 0, 0).
local function Training(saved)
    local f = Client.Frame("WhatsTrainingFloatingFrame", UIParent, { shown = false })
    if saved then
        f:SetPoint(saved[1], UIParent, saved[2], saved[3], saved[4])
    else
        f:SetPoint("CENTER")
    end
    return f
end

-- Crafting/RecipeSources/Popup.lua through wt.MakeMovable with defaultY 30.
local function RecipeSources()
    local f = Client.Frame("WhatsTrainingRecipeSources", UIParent, { shown = false })
    f:SetPoint("CENTER", 0, 30)
    return f
end

local function Settings()                            -- Forever/Settings.lua
    local f = Client.Frame("WhatsTrainingSettings", UIParent, { shown = false })
    f:SetPoint("CENTER")
    return f
end

local function Confirmation()                        -- Forever/Trainer.lua createConfirmation
    local f = Client.Frame("WhatsTrainingTrainAllConfirmation", UIParent, { shown = false })
    f:SetPoint("TOP", UIParent, "TOP", 0, -135)
    return f
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when What's Training? is not loaded
Inert(nil, "without WhatsTraining")

-- 3. Inert on a non-Forever client
Inert({ loaded = { WhatsTraining = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active, game on the left half: CENTER and TOP delta -1280,0
Client.Reset({ loaded = { WhatsTraining = true } })
Client.LoadOffhand()
local training, settings = Training(), Settings()
Client.Load(PATH)
assert(Listed(), "the bridge must register when WhatsTraining is loaded on Forever")
Client.Tick()
Expect(training, "CENTER>CENTER -1280.0,0.0", "the training window must move to the game monitor")
Expect(settings, "CENTER>CENTER -1280.0,0.0", "the settings window must move to the game monitor")
Diag("WhatsTrainingAnchors=2/4", "diagnostics must count two moved windows")

-- 5. Frames created after the bridge loaded (on the first Train All, on the first recipe source
-- lookup) are picked up by the next tick
local confirm = Confirmation()
local sources = RecipeSources()
Client.Tick()
Expect(confirm, "TOP>TOP -1280.0,-135.0", "the confirmation created later must move to the game monitor")
Expect(sources, "CENTER>CENTER -1280.0,30.0", "the recipe source popup created later must move to the game monitor")

-- 7. The game on the right half: CENTER and TOP delta 1280,0
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(training, "CENTER>CENTER 1280.0,0.0", "the training window must follow the game to the right half")
Expect(confirm, "TOP>TOP 1280.0,-135.0", "the confirmation must follow the game to the right half")
Expect(sources, "CENTER>CENTER 1280.0,30.0", "the recipe source popup must follow the game to the right half")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()

-- 6. A dragged window is left alone; unspanned puts moved windows back
settings:ClearAllPoints()
settings:SetPoint("CENTER", UIParent, "CENTER", 400, 80)
sources:ClearAllPoints()
sources:SetPoint("TOP", UIParent, "TOP", -200, -300)
Client.Tick()
Expect(settings, "CENTER>CENTER 400.0,80.0", "a dragged settings window must be left alone")
Expect(sources, "TOP>TOP -200.0,-300.0", "a dragged recipe source popup must be left alone")
Client.spanned = false
Client.Tick()
Expect(training, "CENTER>CENTER 0.0,0.0", "unspanned, the training window must go back to its default")
Expect(confirm, "TOP>TOP 0.0,-135.0", "unspanned, the confirmation must go back to its default")
Expect(settings, "CENTER>CENTER 400.0,80.0", "unspanned, a dragged settings window must stay where the player put it")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 8. A training window restored from WT_FloatingFramePoint (a drag the player saved) is not touched
Client.Reset({ loaded = { WhatsTraining = true } })
Client.LoadOffhand()
training = Training({ "TOPLEFT", "BOTTOMLEFT", 300, 900 })
Client.Load(PATH)
Client.Tick()
Expect(training, "TOPLEFT>BOTTOMLEFT 300.0,900.0", "a saved training window spot must be left alone")

-- 9. Diagnostics and errors
Diag("WhatsTrainingAnchors=0/4", "diagnostics must count no moved windows")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: WhatsTraining bridge (inert loads, windows fit, dragged, saved spot, unspanned, right half)")
