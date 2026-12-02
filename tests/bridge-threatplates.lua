-- Bridges/ThreatPlates/Bridge.lua: the unnamed incompatible-addon warning is found among UIParent's
-- children (never from a tick, at most twice) and follows the game rectangle while it is at Threat
-- Plates' anchor; look-alikes and a dragged dialog are left alone; inert when not active.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/ThreatPlates/Bridge.lua"
local ID = "ThreatPlates"
local FOLDER = "TidyPlates_ThreatPlates"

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

-- Addon.lua ShowIncompatibleAddonDialog: unnamed, DIALOG strata, TOP -> UIParent TOP 0,-135, 320 wide.
local function Dialog(text, width, strata)
    local dialog = CreateFrame("Frame", nil, UIParent)
    dialog:SetFrameStrata(strata or "DIALOG")
    dialog:SetPoint("TOP", UIParent, "TOP", 0, -135)
    dialog:SetWidth(width or 320)
    dialog.Text = dialog:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    dialog.Text:SetText(text or "|cffFFA500Threat Plates Warning|r \n---------------------------------------\n"
        .. "You currently have two nameplate addons enabled")
    dialog:SetHeight(120)
    return dialog
end

local function World()
    Client.Reset({ loaded = { [FOLDER] = true } })
    Client.LoadOffhand()
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Threat Plates is not loaded
Inert({}, "Threat Plates not loaded")

-- 3. Inert on a non-Forever client
Inert({ loaded = { [FOLDER] = true }, toc = 120107 }, "retail client")

-- 4. Active, game on the left half: the warning made before the bridge loads moves (TOP delta -1280,0)
World()
local other = Dialog("Some other addon's notice")
local narrow = Dialog(nil, 200)
local low = Dialog(nil, nil, "HIGH")
local dialog = Dialog()
Client.Load(PATH)
assert(Registered(), "the bridge must register when Threat Plates is loaded on Forever")
local addons = Client.addon.Bridges:Get(ID).addons
assert(type(addons) == "table" and #addons == 1 and addons[1] == "TidyPlates_ThreatPlates",
    "the bridge must cover the TidyPlates_ThreatPlates folder")
Client.Tick()
Expect(dialog, "TOP>TOP -1280.0,-135.0", "the warning must move to the top centre of the game rectangle")
Expect(other, "TOP>TOP 0.0,-135.0", "an unnamed dialog with other text must be left alone")
Expect(narrow, "TOP>TOP 0.0,-135.0", "a dialog of another width must be left alone")
Expect(low, "TOP>TOP 0.0,-135.0", "a dialog of another strata must be left alone")
assert(Client.Diagnostics():find("ThreatPlatesAnchors=1/1 ThreatPlatesWarning=found", 1, true),
    "diagnostics must show the found warning, got " .. tostring(Client.Diagnostics()))

-- A re-shown warning keeps its moved spot; one put back at the default moves as it shows.
dialog:Hide()
dialog:ClearAllPoints()
dialog:SetPoint("TOP", UIParent, "TOP", 0, -135)
dialog:Show()
Expect(dialog, "TOP>TOP -1280.0,-135.0", "the warning must move as it shows")

-- 6. Unspanned puts the warning back; a dragged warning is left alone
Client.spanned = false
Client.Tick()
Expect(dialog, "TOP>TOP 0.0,-135.0", "unspanned must put the warning back at Threat Plates' anchor")
Client.spanned = true
dialog:ClearAllPoints()
dialog:SetPoint("TOP", UIParent, "TOP", 40, -300)
Client.Tick()
Expect(dialog, "TOP>TOP 40.0,-300.0", "a warning somewhere else must be left alone")

-- 7. The game on the right half: TOP delta 1280,0
dialog:ClearAllPoints()
dialog:SetPoint("TOP", UIParent, "TOP", 0, -135)
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(dialog, "TOP>TOP 1280.0,-135.0", "the warning must follow the game to the right half")

-- 5. A warning made after the bridge loaded: never searched from a tick, found by the next
-- refresh that is not a tick.
World()
Client.Load(PATH)
dialog = Dialog()
for _ = 1, 3 do Client.Tick() end
Expect(dialog, "TOP>TOP 0.0,-135.0", "a tick must not search for the warning")
assert(Client.Diagnostics():find("ThreatPlatesWarning=-", 1, true), "no search may run from a tick")
Client.Tick("layout")
Expect(dialog, "TOP>TOP -1280.0,-135.0", "the next refresh that is not a tick must find and move the warning")

-- 8. The search runs at most twice: a warning made after that is never looked for.
World()
Client.Load(PATH)
Client.Tick("layout")
dialog = Dialog()
Client.Tick("persistence")
Client.Tick("geometry")
Expect(dialog, "TOP>TOP 0.0,-135.0", "no search may run after the first two")
assert(Client.Diagnostics():find("ThreatPlatesAnchors=0/1 ThreatPlatesWarning=-", 1, true),
    "diagnostics must show no warning, got " .. tostring(Client.Diagnostics()))

-- 9. Diagnostics and errors
local diag = Client.Diagnostics()
assert(type(diag) == "string" and diag:find("ThreatPlatesAnchors=", 1, true), "diagnostics must show ThreatPlatesAnchors")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: ThreatPlates bridge (inert load, warning search and fit, look-alikes, no tick search, unspanned, dragged, right half)")
