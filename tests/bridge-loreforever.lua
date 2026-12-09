-- Bridges/LoreForever/Bridge.lua: inert loads, the panel, floating player and pop-ups moved from
-- their default spots onto the game rectangle on the left and right halves, T.PlaceMovable
-- re-anchoring on show refitted at once, the move bar's three spots on one frame, the subtitles and
-- live sky left alone, late pop-ups, dragged and saved spots, unspanned.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/LoreForever/Bridge.lua"
local ID = "LoreForever"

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

local function Make(name, point, x, y, options)
    local f = Client.Frame(name, UIParent, options)
    f:SetPoint(point, UIParent, point, x, y)
    return f
end

-- Theme.lua T.Movable: home { point, x, y } (CENTER when left out); T.PlaceMovable on every show
-- anchors the saved share of the screen (TOP on BOTTOMLEFT) or the home spot.
local function Movable(name, home)
    home = home or { "CENTER", 0, 0 }
    local f = Client.Frame(name, UIParent, { shown = false })
    function f.Place(self)
        self:ClearAllPoints()
        if self.saved then
            self:SetPoint("TOP", UIParent, "BOTTOMLEFT", self.saved[1], self.saved[2])
        else
            self:SetPoint(home[1], UIParent, home[1], home[2], home[3])
        end
    end
    f:HookScript("OnShow", f.Place)
    f:Place()
    return f
end

-- Move.lua PlaceBar: one of three spots, anchored again only when the choice changes.
local function Bar(f, point, y)
    f:ClearAllPoints()
    f:SetPoint(point, UIParent, point, 0, y)
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Lore Forever is not loaded
Inert(nil, "without LoreForever")

-- 3. Inert on a non-Forever client
Inert({ loaded = { LoreForever = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active, game on the left half: CENTER and TOP delta -1280,0; BOTTOMLEFT delta 0,0
Client.Reset({ loaded = { LoreForever = true } })
Client.LoadOffhand()
local panel = Make("LoreForeverFrame", "CENTER", 0, 0, { shown = false })
local player = Make("LoreForeverMiniPlayer", "BOTTOMLEFT", 24, 260)
local slip = Movable("LoreForeverPageSlip", { "TOP", 0, -120 })
local pin = Movable("LoreForeverPinArrive", { "TOP", 0, -190 })
local key = Movable("LoreForeverKeyPrompt", { "TOP", 0, -140 })
local ask = Movable("LoreForeverLiveAnswers", { "TOP", 0, -140 })
local record = Movable("LoreForeverJourneyRecordBox")
local bigMap = Movable("LoreForeverJourneyMapWindow")
local share = Movable("LoreForeverShare")
local toast = Make("LoreForeverRecapToast", "TOP", 0, -90)
local bar = Make("LoreForeverMoveBar", "TOP", 0, -40, { shown = false })
local subtitles = Client.Frame("LoreForeverSubtitles", UIParent)
subtitles:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 2260, 120)
local sky = Client.Frame("LoreForeverLiveSky", UIParent)
sky:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 5000, 1400)
Client.Load(PATH)
assert(Listed(), "the bridge must register when LoreForever is loaded on Forever")
Client.Tick()
Expect(panel, "CENTER>CENTER -1280.0,0.0", "the panel must move to the game monitor")
Expect(player, "BOTTOMLEFT>BOTTOMLEFT 24.0,260.0", "the floating player is already on the leftmost game monitor")
Expect(slip, "TOP>TOP -1280.0,-120.0", "the new-page note must move to the game monitor")
Expect(pin, "TOP>TOP -1280.0,-190.0", "the pin card must move to the game monitor")
Expect(key, "TOP>TOP -1280.0,-140.0", "the key prompt must move to the game monitor")
Expect(ask, "TOP>TOP -1280.0,-140.0", "Ask Willo must move to the game monitor")
Expect(record, "CENTER>CENTER -1280.0,0.0", "the journey record box must move to the game monitor")
Expect(bigMap, "CENTER>CENTER -1280.0,0.0", "the journey map must move to the game monitor")
Expect(share, "CENTER>CENTER -1280.0,0.0", "the share window must move to the game monitor")
Expect(toast, "TOP>TOP -1280.0,-90.0", "the recap toast must move to the game monitor")
Expect(bar, "TOP>TOP -1280.0,-40.0", "the move bar at its top spot must move to the game monitor")
Expect(subtitles, "BOTTOMLEFT>BOTTOMLEFT 2260.0,120.0", "the subtitles must be left alone")
Expect(sky, "TOPLEFT>BOTTOMLEFT 5000.0,1400.0", "the live sky must be left alone")
Diag("LoreForeverAnchors=10/17 LoreForeverMoveBarCentre=0/1 LoreForeverMoveBarBottom=0/1",
    "diagnostics must count ten moved windows and no bar spot of the other fitters")

-- 5. T.PlaceMovable on show (and on a scale change or reset) is refitted at once
slip:Show()
Expect(slip, "TOP>TOP -1280.0,-120.0", "the new-page note placed again as it shows must be refitted at once")
slip:Hide()
share:Place()
Expect(share, "CENTER>CENTER -1280.0,0.0", "the share window placed again must be refitted at once")

-- 6. The move bar: each of its three spots is fitted at once as the addon picks it
bar:Show()
Bar(bar, "CENTER", 60)
Expect(bar, "CENTER>CENTER -1280.0,60.0", "the move bar's centre spot must be fitted at once")
Diag("LoreForeverMoveBarCentre=1/1", "the centre fitter must hold the bar")
Bar(bar, "BOTTOM", 220)
Expect(bar, "BOTTOM>BOTTOM -1280.0,220.0", "the move bar's bottom spot must be fitted at once")
Diag("LoreForeverMoveBarCentre=0/1 LoreForeverMoveBarBottom=1/1", "the bottom fitter must hold the bar")
Bar(bar, "TOP", -40)
Expect(bar, "TOP>TOP -1280.0,-40.0", "the move bar back at its top spot must be fitted at once")
Client.Tick()
Expect(bar, "TOP>TOP -1280.0,-40.0", "the three fitters must agree on the bar after a tick")

-- 7. Pop-ups made after the bridge loaded are picked up by the next tick
local willo = Movable("LoreForeverGetWillo", { "TOP", 0, -140 })
local voices = Movable("LoreForeverMoreVoices", { "TOP", 0, -140 })
local picture = Movable("LoreForeverPictureViewer")
local clip = Movable("LoreForeverClipReport")
local export = Movable("LoreForeverExport")
local report = Movable("LoreForeverReport")
Client.Tick()
Expect(willo, "TOP>TOP -1280.0,-140.0", "Get Willo made later must move to the game monitor")
Expect(voices, "TOP>TOP -1280.0,-140.0", "More voices made later must move to the game monitor")
Expect(picture, "CENTER>CENTER -1280.0,0.0", "the picture viewer made later must move to the game monitor")
Expect(clip, "CENTER>CENTER -1280.0,0.0", "the clip report made later must move to the game monitor")
Expect(export, "CENTER>CENTER -1280.0,0.0", "the export window made later must move to the game monitor")
Expect(report, "CENTER>CENTER -1280.0,0.0", "the report window made later must move to the game monitor")
Diag("LoreForeverAnchors=16/17", "diagnostics must count sixteen moved windows")

-- 8. The game on the right half: CENTER and TOP delta 1280,0; BOTTOMLEFT delta 2560,0
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(panel, "CENTER>CENTER 1280.0,0.0", "the panel must follow the game to the right half")
Expect(player, "BOTTOMLEFT>BOTTOMLEFT 2584.0,260.0", "the floating player must move to the game monitor's corner")
Expect(pin, "TOP>TOP 1280.0,-190.0", "the pin card must follow the game to the right half")
Expect(bar, "TOP>TOP 1280.0,-40.0", "the move bar must follow the game to the right half")
Bar(bar, "CENTER", 60)
Expect(bar, "CENTER>CENTER 1280.0,60.0", "the move bar's centre spot must follow the game to the right half")
-- Player.lua placeMini (reset, back from beside the quest window): refitted at once
player:ClearAllPoints()
player:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 24, 260)
Expect(player, "BOTTOMLEFT>BOTTOMLEFT 2584.0,260.0", "the floating player placed again must be refitted at once")
-- UI.lua recentre (Reset windows): refitted at once
panel:ClearAllPoints()
panel:SetPoint("CENTER")
Expect(panel, "CENTER>CENTER 1280.0,0.0", "the panel centred by Reset windows must be refitted at once")
Expect(subtitles, "BOTTOMLEFT>BOTTOMLEFT 2260.0,120.0", "the subtitles must still be left alone")
Expect(sky, "TOPLEFT>BOTTOMLEFT 5000.0,1400.0", "the live sky must still be left alone")

-- 9. Dragged and saved spots are left alone; unspanned puts the others back
key.saved = { 1800, 1200 }
key:Show()
Expect(key, "TOP>BOTTOMLEFT 1800.0,1200.0", "a pop-up restored from its saved share must be left alone")
panel:ClearAllPoints()
panel:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 3000, 1300)
toast:ClearAllPoints()
toast:SetPoint("TOP", UIParent, "TOP", 500, -90)
Client.Tick()
Expect(panel, "TOPLEFT>BOTTOMLEFT 3000.0,1300.0", "a dragged panel must be left alone")
Expect(toast, "TOP>TOP 500.0,-90.0", "a moved recap toast must be left alone")
Client.spanned = false
Client.Tick()
Expect(player, "BOTTOMLEFT>BOTTOMLEFT 24.0,260.0", "unspanned, the floating player must go back to its default")
Expect(slip, "TOP>TOP 0.0,-120.0", "unspanned, the new-page note must go back to its default")
Expect(bar, "CENTER>CENTER 0.0,60.0", "unspanned, the move bar must go back to its centre spot")
Expect(key, "TOP>BOTTOMLEFT 1800.0,1200.0", "unspanned, a saved pop-up must stay where the player put it")
Expect(panel, "TOPLEFT>BOTTOMLEFT 3000.0,1300.0", "unspanned, a dragged panel must stay where the player put it")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 10. Nothing made yet: no error, nothing counted
Client.Reset({ loaded = { LoreForever = true } })
Client.LoadOffhand()
Client.Load(PATH)
Client.Tick()
Diag("LoreForeverAnchors=0/17 LoreForeverMoveBarCentre=0/1 LoreForeverMoveBarBottom=0/1",
    "diagnostics must count no moved windows")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: LoreForever bridge (inert loads, windows fit, refit, move bar spots, subtitles and sky left alone, late pop-ups, dragged, saved, unspanned, right half)")
