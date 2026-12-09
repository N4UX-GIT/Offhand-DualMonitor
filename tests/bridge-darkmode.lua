-- Bridges/DarkMode/Bridge.lua: inert loads, the settings and "What's New" windows moved from
-- their default spots onto the game rectangle, a window created later, a settings window
-- restored from its saved (dragged) point, a resized window, the profiler left alone,
-- unspanned and right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/DarkMode/Bridge.lua"
local ID = "DarkMode"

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

-- settings.lua BuildDMSettings: CreateUIWindow with pTab {"CENTER"} (libs/D4Lib/UI/D4UIWindow.lua),
-- then the saved point from DarkMode:GetElePoint("DMSettings") when there is one.
local function Settings(saved)
    local f = Client.Frame("DMSettings", UIParent, { shown = false })
    f:SetPoint("CENTER")
    if saved then
        f:ClearAllPoints()
        f:SetPoint(saved[1], UIParent, saved[2], saved[3], saved[4])
    end
    return f
end

local function WhatsNew()                            -- libs/D4Lib/UI/D4UIWhatsNew.lua through CreateUIWindow
    local f = Client.Frame("DMWhatsNew", UIParent, { shown = false })
    f:SetPoint("CENTER")
    return f
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when DarkMode is not loaded
Inert(nil, "without DarkMode")

-- 3. Inert on a non-Forever client
Inert({ loaded = { DarkMode = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active, game on the left half: CENTER delta -1280,0
Client.Reset({ loaded = { DarkMode = true } })
Client.LoadOffhand()
local settings = Settings()
Client.Load(PATH)
assert(Listed(), "the bridge must register when DarkMode is loaded on Forever")
Client.Tick()
Expect(settings, "CENTER>CENTER -1280.0,0.0", "the settings window must move to the game monitor")
Diag("DarkModeAnchors=1/2", "diagnostics must count one moved window")

-- 5. A window created after the bridge loaded (What's New, two seconds after login) is picked up by the next tick
local whatsNew = WhatsNew()
Client.Tick()
Expect(whatsNew, "CENTER>CENTER -1280.0,0.0", "the What's New window created later must move to the game monitor")
whatsNew:Show()
Expect(whatsNew, "CENTER>CENTER -1280.0,0.0", "the What's New window must stay on the game monitor when shown")

-- 6. The profiler windows (they save their position on hide) are not touched
local profiler = Client.Frame("DarkModeProfiler", UIParent)
profiler:SetPoint("CENTER")
Client.Tick()
Expect(profiler, "CENTER>CENTER 0.0,0.0", "the profiler window must be left alone")

-- 7. The game on the right half: CENTER delta 1280,0
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(settings, "CENTER>CENTER 1280.0,0.0", "the settings window must follow the game to the right half")
Expect(whatsNew, "CENTER>CENTER 1280.0,0.0", "the What's New window must follow the game to the right half")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()

-- 8. A resized window (the grip re-anchors TOPLEFT to BOTTOMLEFT) is left alone; unspanned puts moved windows back
whatsNew:ClearAllPoints()
whatsNew:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 1020, 980)
Client.Tick()
Expect(whatsNew, "TOPLEFT>BOTTOMLEFT 1020.0,980.0", "a resized What's New window must be left alone")
Client.spanned = false
Client.Tick()
Expect(settings, "CENTER>CENTER 0.0,0.0", "unspanned, the settings window must go back to its default")
Expect(whatsNew, "TOPLEFT>BOTTOMLEFT 1020.0,980.0", "unspanned, a resized window must stay where the player put it")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 9. A settings window restored from its saved point (a drag the player saved) is not touched
Client.Reset({ loaded = { DarkMode = true } })
Client.LoadOffhand()
settings = Settings({ "CENTER", "CENTER", 312, -48 })
Client.Load(PATH)
Client.Tick()
Expect(settings, "CENTER>CENTER 312.0,-48.0", "a saved settings window spot must be left alone")
settings:Show()
Expect(settings, "CENTER>CENTER 312.0,-48.0", "a saved settings window spot must be left alone when shown")

-- 10. Diagnostics and errors
Diag("DarkModeAnchors=0/2", "diagnostics must count no moved windows")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: DarkMode bridge (inert loads, windows fit, late window, profiler, resized, saved spot, unspanned, right half)")
