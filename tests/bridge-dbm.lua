-- Bridges/DBM/Bridge.lua: inert loads, DBM's warnings and windows moved from their
-- default spots onto the game rectangle, DBT's unnamed bar anchors found through
-- the live bars, the saved bar spot kept at DBT's default, and the full-screen
-- flash fitted to the game rectangle.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/DBM/Bridge.lua"
local ID = "DBM"
local FOLDER = "DBM-Core"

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

-- DBM's named frames and their default anchors, as its source places them.
local NAMED = {
    DBMWarning = { "CENTER", 0, 260 }, DBMSpecialWarning = { "CENTER", 0, 75 },
    DBMInfoFrame = { "CENTER", 75, -75 }, DBMRangeCheck = { "CENTER", 50, -50 },
    DBMRangeCheckRadar = { "CENTER", 100, -100 }, DBMArrow = { "TOP", 0, -150 },
    DBMHyperLinks = { "TOP", 0, -200 }, DBMUpdateReminder = { "TOP", 0, -230 },
    DBMNotesEditor = { "TOP", 0, -230 },
    DBMRaidChecksFrame = { "CENTER", 0, 170 }, DBMBattleRezTimerFrame = { "CENTER", 0, 100 },
    DBM_GUI_OptionsFrame = { "CENTER", 0, 0 },
    DBM_GUI_ModOptions = { "CENTER", 0, 0 },                      -- DBM-GUI modules/PanelPrototype.lua createModOptionsDialog
}

-- Left half: CENTER and TOP shift by -1280.
local LEFT = {
    DBMWarning = "CENTER>CENTER -1280.0,260.0", DBMSpecialWarning = "CENTER>CENTER -1280.0,75.0",
    DBMInfoFrame = "CENTER>CENTER -1205.0,-75.0", DBMRangeCheck = "CENTER>CENTER -1230.0,-50.0",
    DBMRangeCheckRadar = "CENTER>CENTER -1180.0,-100.0", DBMArrow = "TOP>TOP -1280.0,-150.0",
    DBMHyperLinks = "TOP>TOP -1280.0,-200.0", DBMUpdateReminder = "TOP>TOP -1280.0,-230.0",
    DBMNotesEditor = "TOP>TOP -1280.0,-230.0",
    DBMRaidChecksFrame = "CENTER>CENTER -1280.0,170.0", DBMBattleRezTimerFrame = "CENTER>CENTER -1280.0,100.0",
    DBM_GUI_OptionsFrame = "CENTER>CENTER -1280.0,0.0", DBM_GUI_ModOptions = "CENTER>CENTER -1280.0,0.0",
}

local function Named(name)
    local spot = NAMED[name]
    local f = Client.Frame(name, UIParent)
    f:SetPoint(spot[1], spot[2], spot[3])
    return f
end

local function Flash()                               -- DBM-Flash.lua
    local f = Client.Frame("DBMFlash", UIParent)
    f:SetAllPoints(UIParent)
    f:Hide()
    return f
end

-- A DBT stand-in (DBT.lua): three unnamed anchors on UIParent, Rearrange from
-- Options, SavePosition from the anchors, and bars made as children of the small anchor.
local function NewDBT()
    local small = CreateFrame("Frame", nil, UIParent)
    small:SetPoint("TOPRIGHT", 223, -260)
    local huge = CreateFrame("Frame", nil, UIParent)
    huge:SetPoint("CENTER", 0, -120)
    local hidden = CreateFrame("Frame", nil, UIParent)
    hidden:SetPoint("BOTTOMLEFT", 0, 0)
    local dbt = { bars = {}, count = 0, Options = {
        TimerPoint = "TOPRIGHT", TimerX = -223, TimerY = -260,
        HugeTimerPoint = "CENTER", HugeTimerX = 0, HugeTimerY = -120,
    } }
    function dbt:Rearrange()
        local o = self.Options
        small:ClearAllPoints()
        huge:ClearAllPoints()
        hidden:ClearAllPoints()
        small:SetPoint(o.TimerPoint, UIParent, o.TimerPoint, o.TimerX, o.TimerY)
        huge:SetPoint(o.HugeTimerPoint, UIParent, o.HugeTimerPoint, o.HugeTimerX, o.HugeTimerY)
        hidden:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", 9999, 0)
    end
    function dbt:SavePosition()
        local point, _, _, x, y = small:GetPoint(1)
        self.Options.TimerPoint, self.Options.TimerX, self.Options.TimerY = point, x, y
        point, _, _, x, y = huge:GetPoint(1)
        self.Options.HugeTimerPoint, self.Options.HugeTimerX, self.Options.HugeTimerY = point, x, y
    end
    function dbt:Bar(kind)
        self.count = self.count + 1
        local frame = CreateFrame("Frame", "DBT_Bar_" .. self.count, small)
        local bar = { frame = frame }
        if kind == "huge" then
            bar.enlarged = true
            frame:SetPoint("TOP", huge, "TOP", 0, 0)
        elseif kind == "hidden" then
            bar.isHidden = true
            frame:SetPoint("TOP", hidden, "TOP", 9999, 0)
        elseif kind == "dummy" then
            bar.dummy, bar.enlarged = true, true
            frame:SetParent(UIParent)
            frame:SetPoint("TOP", UIParent, "TOP", 0, 0)
        else
            frame:SetPoint("TOP", small, "TOP", 0, 0)
        end
        self.bars[bar] = true
        return bar
    end
    dbt:Rearrange()
    DBT = dbt
    return dbt, small, huge, hidden
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when DBM is not loaded
Inert(nil, "without DBM")

-- 3. Inert on a non-Forever client
Inert({ loaded = { [FOLDER] = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active: every frame moves from its default spot to the game rectangle (left half)
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
local frames = {}
for name in pairs(NAMED) do
    if name ~= "DBMInfoFrame" then frames[name] = Named(name) end
end
local flash = Flash()
local dbt, small, huge, hidden = NewDBT()
Client.Load(PATH)
assert(Listed(), "the bridge must register when DBM is loaded on Forever")
local addons = Client.addon.Bridges:Get(ID).addons
assert(type(addons) == "table" and #addons == 3 and addons[1] == "DBM-Core" and addons[2] == "DBM-StatusBarTimers"
    and addons[3] == "DBM-GUI", "the bridge must cover DBM-Core, DBM-StatusBarTimers and DBM-GUI")
Client.Tick()
for name in pairs(frames) do
    Expect(frames[name], LEFT[name], name .. " must move to the game monitor")
end
Expect(small, "TOPRIGHT>TOPRIGHT -223.0,-260.0", "the small bar anchor must wait until a bar shows it")
Diag("DBMBarAnchors=0", "no bar anchor is known before the first bar")
Expect(flash, "BOTTOMLEFT>BOTTOMLEFT 0.0,0.0 | TOPRIGHT>BOTTOMLEFT 2560.0,1440.0",
    "the hidden flash must be fitted to the game rectangle")

-- 8. Bar anchors: dummy and hidden bars never name an anchor
local dummy = dbt:Bar("dummy")
dbt:Bar("hidden")
Client.Tick()
Diag("DBMBarAnchors=1", "a hidden bar only names the small anchor (its parent)")
Expect(small, "TOPRIGHT>TOPRIGHT -2783.0,-260.0", "the small bar anchor must move to the game monitor's top-right")
Expect(hidden, "TOPRIGHT>TOPRIGHT 9999.0,0.0", "the hidden bar anchor must be left alone")
assert(dummy.frame:GetParent() == UIParent, "a dummy bar must be left alone")
dbt:Bar("huge")
Client.Tick()
Diag("DBMBarAnchors=2", "an enlarged bar names the huge anchor")
Expect(huge, "CENTER>CENTER -1280.0,-120.0", "the huge bar anchor must move to the game monitor")

-- 5. A frame created after the bridge loaded is picked up by the next tick
local info = Named("DBMInfoFrame")
Client.Tick()
Expect(info, LEFT.DBMInfoFrame, "a late info frame must move on the next tick")
Diag("DBMAnchors=15/15", "diagnostics must count fifteen moved frames")
Diag("DBMFlash=game", "diagnostics must show the fitted flash")

-- 8. SavePosition after a click (no drag) keeps DBT's defaults in the profile
dbt:SavePosition()
assert(dbt.Options.TimerPoint == "TOPRIGHT" and dbt.Options.TimerX == -223 and dbt.Options.TimerY == -260,
    "a save while the small anchor sits where the bridge put it must keep the default")
assert(dbt.Options.HugeTimerPoint == "CENTER" and dbt.Options.HugeTimerX == 0 and dbt.Options.HugeTimerY == -120,
    "a save while the huge anchor sits where the bridge put it must keep the default")
Diag("DBMBarSaves=2", "diagnostics must count both kept saves")

-- 8. Rearrange puts the anchors back at the profile's spot; the hook refits at once
dbt:Rearrange()
Expect(small, "TOPRIGHT>TOPRIGHT -2783.0,-260.0", "Rearrange must be followed by a refit of the small anchor")
Expect(huge, "CENTER>CENTER -1280.0,-120.0", "Rearrange must be followed by a refit of the huge anchor")

-- 6. A dragged frame is left alone, and so is a save after a drag
local arrow = frames.DBMArrow
arrow:ClearAllPoints()
arrow:SetPoint("TOP", UIParent, "TOP", 300, -400)
small:ClearAllPoints()
small:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -500, -300)
Client.Tick()
Expect(arrow, "TOP>TOP 300.0,-400.0", "a dragged arrow must be left alone")
Expect(small, "TOPRIGHT>TOPRIGHT -500.0,-300.0", "a dragged bar anchor must be left alone")
dbt:SavePosition()
assert(dbt.Options.TimerX == -500 and dbt.Options.TimerY == -300, "a save after a drag must keep the dragged spot")

-- 8. Frames anchored elsewhere are not touched
local warning = frames.DBMSpecialWarning
local other = Client.Frame("SomeHolder", UIParent)
warning:ClearAllPoints()
warning:SetPoint("CENTER", other, "CENTER", 0, 75)
flash:ClearAllPoints()
flash:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
Client.Tick()
Expect(warning, "CENTER>CENTER@SomeHolder 0.0,75.0", "a warning anchored to another frame must be left alone")
Expect(flash, "CENTER>CENTER 0.0,0.0", "a flash someone else re-anchored must be left alone")
Diag("DBMFlash=-", "diagnostics must show the flash released")
flash:ClearAllPoints()
flash:SetAllPoints(UIParent)
Client.Tick()

-- 6. Unspanned: moved frames go back to DBM's defaults
Client.spanned = false
Client.Tick()
Expect(frames.DBMWarning, "CENTER>CENTER 0.0,260.0", "unspanned, the warning must return to its default")
Expect(frames.DBMHyperLinks, "TOP>TOP 0.0,-200.0", "unspanned, the link popup must return to its default")
Expect(huge, "CENTER>CENTER 0.0,-120.0", "unspanned, the huge bar anchor must return to its default")
Expect(arrow, "TOP>TOP 300.0,-400.0", "unspanned, the dragged arrow stays where the player put it")
Expect(flash, "TOPLEFT>TOPLEFT 0.0,0.0 | BOTTOMRIGHT>BOTTOMRIGHT 0.0,0.0", "unspanned, the flash must fill UIParent again")
Client.spanned = true
Client.Tick()
Expect(frames.DBMWarning, LEFT.DBMWarning, "spanned again, the warning must move again")

-- 7. Game on the right half
Client.Reset({ loaded = { [FOLDER] = true }, rect = { 2560, 0, 5120, 1440 } })
Client.LoadOffhand()
local rWarning, rArrow = Named("DBMWarning"), Named("DBMArrow")
local rFlash = Flash()
local rDbt, rSmall, rHuge = NewDBT()
rDbt:Bar("huge")
Client.Load(PATH)
Client.Tick()
Expect(rWarning, "CENTER>CENTER 1280.0,260.0", "right half: the warning must move right")
Expect(rArrow, "TOP>TOP 1280.0,-150.0", "right half: the arrow must move right")
Expect(rHuge, "CENTER>CENTER 1280.0,-120.0", "right half: the huge bar anchor must move right")
Expect(rSmall, "TOPRIGHT>TOPRIGHT -223.0,-260.0", "right half: the small bar anchor is already on the game monitor")
Expect(rFlash, "BOTTOMLEFT>BOTTOMLEFT 2560.0,0.0 | TOPRIGHT>BOTTOMLEFT 5120.0,1440.0",
    "right half: the flash must cover the right half only")

-- 9. Diagnostics and errors
Diag("DBMAnchors=3/15", "right half: three frames moved")
assert(next(Client.Errors()) == nil, "the bridge must not record an error")

print("PASS: DBM bridge (inert, warnings and windows, bar anchors, saved bar spot, flash, dragged, unspanned, right half)")
