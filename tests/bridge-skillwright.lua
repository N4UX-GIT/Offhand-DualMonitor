-- Bridges/Skillwright/Bridge.lua: inert loads, the guide and the LibForever settings window
-- moved from their default spots onto the game rectangle, the guide refitted when SW.Anchor
-- re-anchors it, an attached guide (beside ProfessionsFrame) and a saved guide left alone,
-- dragged, unspanned and right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/Skillwright/Bridge.lua"
local ID = "Skillwright"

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

-- UI/Window.lua Build: SetPoint("CENTER", UIParent, "CENTER", 260, 40); LibForever's Restore
-- then puts a saved SkillwrightDB.pos on TOPLEFT/BOTTOMLEFT.
local function Guide(saved)
    local f = Client.Frame("SkillwrightFrame", UIParent, { shown = false })
    if saved then
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", saved[1], saved[2])
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 260, 40)
    end
    return f
end

-- UI/Window.lua SW.Anchor: ClearAllPoints, then beside ProfessionsFrame when attached
-- (AttachBeside, right side first), else the saved spot, else the default again.
local function Anchor(f, attached, saved)
    f:ClearAllPoints()
    if attached then
        f:SetPoint("TOPLEFT", ProfessionsFrame, "TOPRIGHT", 4, 0)
    elseif saved then
        f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", saved[1], saved[2])
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 260, 40)
    end
end

local function Welcome()                             -- Libs/LibForever-1.0/Welcome.lua Build
    local f = Client.Frame("LibForeverWelcome", UIParent, { shown = false })
    f:SetPoint("CENTER", 0, 40)
    return f
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Skillwright is not loaded
Inert(nil, "without Skillwright")

-- 3. Inert on a non-Forever client
Inert({ loaded = { Skillwright = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active, game on the left half: CENTER delta -1280,0
Client.Reset({ loaded = { Skillwright = true } })
Client.LoadOffhand()
local professions = Client.Frame("ProfessionsFrame", UIParent)
professions:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 100, -100)
local guide = Guide()
Client.Load(PATH)
assert(Listed(), "the bridge must register when Skillwright is loaded on Forever")
Client.Tick()
Expect(guide, "CENTER>CENTER -1020.0,40.0", "the guide must move to the game monitor")
Diag("SkillwrightAnchors=1/2", "diagnostics must count the moved guide")

-- 5. The settings window, built on first use after the bridge loaded, is picked up by the next tick
local welcome = Welcome()
welcome:Show()
Client.Tick()
Expect(welcome, "CENTER>CENTER -1280.0,40.0", "the settings window created later must move to the game monitor")
Diag("SkillwrightAnchors=2/2", "diagnostics must count two moved windows")

-- 6. SW.Anchor puts the guide back on its default (SW.ShowWindow, the 0.1 s re-measure): refitted at once
Anchor(guide)
Expect(guide, "CENTER>CENTER -1020.0,40.0", "the guide must be refitted as soon as SW.Anchor re-anchors it")

-- 7. Attached beside ProfessionsFrame the guide is not at the default anchor: left alone, also on ticks
Anchor(guide, true)
Expect(guide, "TOPLEFT>TOPRIGHT@ProfessionsFrame 4.0,0.0", "an attached guide must stay beside the profession window")
guide:Show()
Client.Tick()
Expect(guide, "TOPLEFT>TOPRIGHT@ProfessionsFrame 4.0,0.0", "an attached guide must not be pulled back by a tick")
Diag("SkillwrightAnchors=1/2", "diagnostics must not count an attached guide as moved")
-- Detached again (profession window closed, both sides taken): back on the default, refitted at once
Anchor(guide)
Expect(guide, "CENTER>CENTER -1020.0,40.0", "a detached guide must be refitted to the game monitor")

-- 8. The game on the right half: CENTER delta 1280,0
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(guide, "CENTER>CENTER 1540.0,40.0", "the guide must follow the game to the right half")
Expect(welcome, "CENTER>CENTER 1280.0,40.0", "the settings window must follow the game to the right half")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()

-- 9. A dragged window is left alone; unspanned puts moved windows back
welcome:ClearAllPoints()
welcome:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 400, 900)
Client.Tick()
Expect(welcome, "TOPLEFT>BOTTOMLEFT 400.0,900.0", "a dragged settings window must be left alone")
Client.spanned = false
Client.Tick()
Expect(guide, "CENTER>CENTER 260.0,40.0", "unspanned, the guide must go back to its default")
Expect(welcome, "TOPLEFT>BOTTOMLEFT 400.0,900.0", "unspanned, a dragged settings window must stay where the player put it")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 10. A guide restored from SkillwrightDB.pos (a drag the player saved) is not touched, also when SW.Anchor runs
Client.Reset({ loaded = { Skillwright = true } })
Client.LoadOffhand()
guide = Guide({ 300, 900 })
Client.Load(PATH)
Client.Tick()
Expect(guide, "TOPLEFT>BOTTOMLEFT 300.0,900.0", "a saved guide spot must be left alone")
Anchor(guide, false, { 300, 900 })
guide:Show()
Client.Tick()
Expect(guide, "TOPLEFT>BOTTOMLEFT 300.0,900.0", "a saved guide spot must be left alone after SW.Anchor")

-- 11. Diagnostics and errors
Diag("SkillwrightAnchors=0/2", "diagnostics must count no moved windows")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: Skillwright bridge (inert loads, windows fit, refit, attached, saved spot, dragged, unspanned, right half)")
