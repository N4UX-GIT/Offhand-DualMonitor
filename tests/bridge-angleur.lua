-- Bridges/Angleur/Bridge.lua: inert loads, the status button, config panel, Advanced Angling
-- window and dialogs moved from their default spots onto the game rectangle, the config
-- panel's LEFT spot, a scaled status button, dragged and re-anchored frames, unspanned and
-- right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/Angleur/Bridge.lua"
local ID = "Angleur"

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

-- AngleurForever.xml: the root holder, the status button and the config panel under it.
local function Root()
    local root = Client.Frame("Angleur", UIParent)
    local visual = Client.Frame("Angleur_Visual", root)
    visual:SetPoint("CENTER", UIParent, "CENTER")
    local panel = Client.Frame("Angleur_ConfigPanel", root, { shown = false })
    panel:SetPoint("CENTER", UIParent, "LEFT", 500, 100)
    return visual, panel
end

local function Advanced()                            -- modules/singular/advancedAngling.lua
    local f = Client.Frame("Angleur_AdvancedAnglingPanel", UIParent, { shown = false })
    f:SetPoint("CENTER", UIParent, "CENTER")
    return f
end

local function Plater()                              -- AngleurForever.xml: no parent
    local f = Client.Frame("Angleur_PlaterFrame", nil, { shown = false })
    f:SetPoint("CENTER", 0, 40)
    return f
end

local function CloseWarning()                        -- Legolando_HelpTipTemplate.xml (firstInstall.lua)
    local f = Client.Frame("Angleur_HelpTip_CloseWarning", UIParent, { shown = false })
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 100)
    return f
end

local function RedoWarning(panel)                    -- tabs/tiny_base.lua: parent is the redo button
    local redo = Client.Frame(nil, panel)
    local f = Client.Frame("Angleur_RedoTutorial_WarningFrame", redo, { shown = false })
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 100)
    return f
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Angleur is not loaded
Inert(nil, "without Angleur")

-- 3. Inert on a non-Forever client
Inert({ loaded = { Angleur = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active, game on the left half: CENTER delta -1280,0; LEFT delta 0,0
Client.Reset({ loaded = { Angleur = true } })
Client.LoadOffhand()
local visual, panel = Root()
local advanced, plater = Advanced(), Plater()
Client.Load(PATH)
assert(Listed(), "the bridge must register when Angleur is loaded on Forever")
Client.Tick()
Expect(visual, "CENTER>CENTER -1280.0,0.0", "the status button must move to the game monitor")
Expect(panel, "CENTER>LEFT 500.0,100.0", "the config panel is already 500 from the game's left edge")
Expect(advanced, "CENTER>CENTER -1280.0,0.0", "the Advanced Angling window must move to the game monitor")
Expect(plater, "CENTER>CENTER -1280.0,40.0", "the parentless Plater notice must move to the game monitor")
Diag("AngleurAnchors=3/6", "diagnostics must count three moved frames")

-- 5. Frames created after the bridge loaded (the tutorial warnings) are picked up by the next tick
local close, redo = CloseWarning(), RedoWarning(panel)
Client.Tick()
Expect(close, "CENTER>CENTER -1280.0,100.0", "the abandon-tutorial warning created later must move")
Expect(redo, "CENTER>CENTER -1280.0,100.0", "the redo-tutorial warning created later must move")
Diag("AngleurAnchors=5/6", "diagnostics must count five moved frames")

-- 7. The game on the right half: CENTER delta 1280,0; LEFT delta 2560,0
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(visual, "CENTER>CENTER 1280.0,0.0", "the status button must follow the game to the right half")
Expect(panel, "CENTER>LEFT 3060.0,100.0", "the config panel must go 500 from the right half's left edge")
Expect(plater, "CENTER>CENTER 1280.0,40.0", "the Plater notice must follow the game to the right half")
Expect(redo, "CENTER>CENTER 1280.0,100.0", "the redo warning must follow the game to the right half")

-- The game in the middle of three monitors: LEFT delta 1280,0
Client.rect = { 1280, 0, 3840, 1440 }
Client.Tick()
Expect(panel, "CENTER>LEFT 1780.0,100.0", "the config panel must go 500 from the middle game's left edge")
Expect(visual, "CENTER>CENTER 0.0,0.0", "a centred game puts the status button back on its own spot")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()
Expect(panel, "CENTER>LEFT 500.0,100.0", "back on the left half the config panel must return to its default")
Expect(visual, "CENTER>CENTER -1280.0,0.0", "back on the left half the status button must move again")

-- 6. Dragged and re-anchored frames are left alone; unspanned puts moved frames back
visual:ClearAllPoints()
visual:SetPoint("CENTER", panel, "CENTER", 180, 180)          -- visual.lua Reset beside a config control
panel:ClearAllPoints()
panel:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 900, 870)   -- addonsTab.lua, under the Settings button
advanced:ClearAllPoints()
advanced:SetPoint("CENTER", UIParent, "CENTER", 400, 80)      -- dragged
Client.Tick()
Expect(visual, "CENTER>CENTER@Angleur_ConfigPanel 180.0,180.0", "a status button parked by Reset must be left alone")
Expect(panel, "TOPLEFT>BOTTOMLEFT 900.0,870.0", "a config panel under the Settings button must be left alone")
Expect(advanced, "CENTER>CENTER 400.0,80.0", "a dragged Advanced Angling window must be left alone")
Client.spanned = false
Client.Tick()
Expect(plater, "CENTER>CENTER 0.0,40.0", "unspanned, the Plater notice must go back to its default")
Expect(close, "CENTER>CENTER 0.0,100.0", "unspanned, the abandon warning must go back to its default")
Expect(redo, "CENTER>CENTER 0.0,100.0", "unspanned, the redo warning must go back to its default")
Expect(advanced, "CENTER>CENTER 400.0,80.0", "unspanned, a dragged window must stay where the player put it")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 8. A status button restored from AngleurConfig.visualLocation is not touched; a scaled one moves
--    in its own units (visual.lua SetScale(visualScale))
Client.Reset({ loaded = { Angleur = true } })
Client.LoadOffhand()
visual = Root()
visual:ClearAllPoints()
visual:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 300, 900)
Client.Load(PATH)
Client.Tick()
Expect(visual, "TOPLEFT>BOTTOMLEFT 300.0,900.0", "a saved status button spot must be left alone")
Client.Reset({ loaded = { Angleur = true } })
Client.LoadOffhand()
visual = Root()
visual:SetScale(1.6)
Client.Load(PATH)
Client.Tick()
Expect(visual, "CENTER>CENTER -800.0,0.0", "a scaled status button must move by the shift in its own units")

-- 9. Diagnostics and errors
Diag("AngleurAnchors=1/6", "diagnostics must count one moved frame")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: Angleur bridge (inert loads, frames fit, LEFT spot, scaled, dragged, unspanned, right half)")
