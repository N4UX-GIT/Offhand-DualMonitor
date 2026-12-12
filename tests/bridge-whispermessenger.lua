-- Bridges/WhisperMessenger/Bridge.lua: inert loads, the floating button, the window, its compact
-- reset spot and the two dialogs moved from their default spots onto the game rectangle, the
-- classic window's saved offsets put back (per character and shared), the compact layout's
-- state left alone, dragged and saved spots left alone, the saved variables absent, unspanned
-- and right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/WhisperMessenger/Bridge.lua"
local ID = "WhisperMessenger"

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

local function Near(a, b) return type(a) == "number" and math.abs(a - b) < 0.01 end

-- Persistence/Schema.lua NewCharacterState; settings.compactLayout false is the classic layout.
local function Saved(compact, share)
    local window = { anchorPoint = "CENTER", relativePoint = "CENTER", x = 0, y = 0, width = 900, height = 560 }
    _G.WhisperMessengerDB = { settings = { shareWidgetPosition = share } }
    if not compact then _G.WhisperMessengerDB.settings.compactLayout = false end
    _G.WhisperMessengerCharacterDB = { window = window,
        icon = { anchorPoint = "CENTER", relativePoint = "CENTER", x = 0, y = 0 } }
    if share then
        _G.WhisperMessengerDB.sharedWindow = { anchorPoint = "CENTER", relativePoint = "CENTER", x = 0, y = 0 }
    end
end

-- UI/ToggleIcon/ToggleIcon.lua
local function Icon()
    local f = Client.Frame("WhisperMessengerToggleIcon", UIParent, { kind = "Button" })
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    return f
end

-- UI/MessengerWindow/ChromeBuilder.lua: SetScale(windowScale), then the initial state's anchor.
local function Window(scale, x, y)
    local f = Client.Frame("WhisperMessengerWindow", UIParent, { shown = false, scale = scale or 1 })
    f:SetPoint("CENTER", UIParent, "CENTER", x or 0, y or 0)
    return f
end

-- WindowResize.lua stop -> buildState (captureFramePosition = GetPoint) -> PositionSlots.write,
-- which stores a copy (the per-character table is replaced; shared: the account table).
local function Resize(f)
    local point, _, relative, x, y = f:GetPoint()
    local nextState = { anchorPoint = point, relativePoint = relative, x = x, y = y, width = 900, height = 560 }
    local account = _G.WhisperMessengerDB
    if account.settings.shareWidgetPosition == true then
        account.sharedWindow = nextState
    else
        _G.WhisperMessengerCharacterDB.window = nextState
    end
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Whisper Messenger is not loaded
Inert(nil, "without WhisperMessenger")

-- 3. Inert on a non-Forever client
Inert({ loaded = { WhisperMessenger = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active, classic layout, game on the left half: CENTER delta -1280,0 (at scale 1.25 -1024)
Client.Reset({ loaded = { WhisperMessenger = true } })
Client.LoadOffhand()
Saved(false)
local icon, window = Icon(), Window(1.25)
Client.Load(PATH)
assert(Listed(), "the bridge must register when WhisperMessenger is loaded on Forever")
Client.Tick()
Expect(icon, "CENTER>CENTER -1280.0,0.0", "the floating button must move to the game monitor")
Expect(window, "CENTER>CENTER -1024.0,0.0", "the window must move to the game monitor")
Diag("WhisperMessengerAnchors=2/4", "diagnostics must count two moved frames")
Diag("WhisperMessengerResets=0/1", "diagnostics must count no moved reset spot")

-- 5. The dialogs, built on first use after load, are picked up by the next tick
local export = Client.Frame("WhisperMessengerExportPanel", UIParent)
export:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
local dialog = Client.Frame("WhisperMessengerTwoFieldDialog", UIParent)
dialog:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
Client.Tick()
Expect(export, "CENTER>CENTER -1280.0,0.0", "the export panel must move to the game monitor")
Expect(dialog, "CENTER>CENTER -1280.0,120.0", "the two-field dialog must move to the game monitor")

-- 6. A resize stores the moved offsets: the next refresh puts the default back, the window stays
window:Show()
Resize(window)
assert(Near(_G.WhisperMessengerCharacterDB.window.x, -1024), "the resize must have stored the moved offsets")
Client.Tick()
local state = _G.WhisperMessengerCharacterDB.window
assert(state.x == 0 and state.y == 0 and state.width == 900, "the saved offsets must go back to the default 0,0")
Expect(window, "CENTER>CENTER -1024.0,0.0", "the window must stay on the game monitor after the resize")

-- 7. The game on the right half
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(icon, "CENTER>CENTER 1280.0,0.0", "the floating button must follow the game to the right half")
Expect(window, "CENTER>CENTER 1024.0,0.0", "the window must follow the game to the right half")
Expect(dialog, "CENTER>CENTER 1280.0,120.0", "the dialog must follow the game to the right half")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()

-- 8. A dragged window and its saved offsets are left alone; unspanned puts the others back
window:ClearAllPoints()
window:SetPoint("CENTER", UIParent, "CENTER", -700, 50)
Resize(window)
Client.Tick()
Expect(window, "CENTER>CENTER -700.0,50.0", "a dragged window must be left alone")
assert(_G.WhisperMessengerCharacterDB.window.x == -700, "the player's saved offsets must not be touched")
Client.spanned = false
Client.Tick()
Expect(icon, "CENTER>CENTER 0.0,0.0", "unspanned, the floating button must go back to its default")
Expect(export, "CENTER>CENTER 0.0,0.0", "unspanned, the export panel must go back to its default")
Expect(window, "CENTER>CENTER -700.0,50.0", "unspanned, a dragged window must stay where the player put it")
Client.spanned = true
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 9. "Share position": the account copy is the one put back
Client.Reset({ loaded = { WhisperMessenger = true } })
Client.LoadOffhand()
Saved(false, true)
window = Window()
Client.Load(PATH)
Client.Tick()
Resize(window)
local character = _G.WhisperMessengerCharacterDB.window
Client.Tick()
assert(_G.WhisperMessengerDB.sharedWindow.x == 0, "the shared saved offsets must go back to the default 0,0")
assert(character.x == 0 and _G.WhisperMessengerCharacterDB.window == character, "the character copy must not be touched")
Expect(window, "CENTER>CENTER -1280.0,0.0", "the window must stay on the game monitor")

-- 10. Compact layout: the window moves, its state is left alone; the reset spot follows by the next tick
Client.Reset({ loaded = { WhisperMessenger = true } })
Client.LoadOffhand()
Saved(true)
window = Window()
Client.Load(PATH)
Client.Tick()
Expect(window, "CENTER>CENTER -1280.0,0.0", "the compact window at its first spot must move to the game monitor")
Resize(window)
Client.Tick()
assert(Near(_G.WhisperMessengerCharacterDB.window.x, -1280), "the compact layout's state must not be touched")
window:ClearAllPoints()
window:SetPoint("TOPLEFT", UIParent, "CENTER", -180, 320)
Client.Tick()
Expect(window, "TOPLEFT>CENTER -1460.0,320.0", "the compact reset spot must move to the game monitor")
Diag("WhisperMessengerResets=1/1", "diagnostics must count the moved reset spot")
Client.spanned = false
Client.Tick()
Expect(window, "TOPLEFT>CENTER -180.0,320.0", "unspanned, the compact reset spot must go back to its default")
Client.spanned = true

-- 11. A button restored from a saved drag (CENTER on BOTTOMLEFT) is not touched
Client.Reset({ loaded = { WhisperMessenger = true } })
Client.LoadOffhand()
Saved(false)
icon = Client.Frame("WhisperMessengerToggleIcon", UIParent)
icon:SetPoint("CENTER", UIParent, "BOTTOMLEFT", 900, 400)
Client.Load(PATH)
Client.Tick()
Expect(icon, "CENTER>BOTTOMLEFT 900.0,400.0", "a saved button spot must be left alone")
Diag("WhisperMessengerAnchors=0/4", "diagnostics must count no moved frames")

-- 12. Without the saved variables the accessors do nothing and raise nothing
Client.Reset({ loaded = { WhisperMessenger = true } })
Client.LoadOffhand()
_G.WhisperMessengerDB, _G.WhisperMessengerCharacterDB = nil, nil
window = Window()
Client.Load(PATH)
Client.Tick()
Expect(window, "CENTER>CENTER -1280.0,0.0", "without the saved variables the window must still move")
_G.WhisperMessengerDB = { settings = "not a table" }
_G.WhisperMessengerCharacterDB = { window = "not a table" }
Client.Tick()
Expect(window, "CENTER>CENTER -1280.0,0.0", "malformed saved variables must not disturb the window")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")
_G.WhisperMessengerDB, _G.WhisperMessengerCharacterDB = nil, nil

print("PASS: WhisperMessenger bridge (inert loads, windows fit, classic and shared saves, compact layout and reset, dragged, saved spot, no saved variables, unspanned, right half)")
