-- Bridges/Shared/DefaultAnchors.lua: availability, game rectangle deltas, the
-- default-anchor fitter, the parent holder, registration, and inert load.
local Client = dofile("tests/support/bridge-client.lua")

local function Load(options)
    Client.Reset(options)
    local addon = Client.LoadOffhand()
    return addon, addon.API.GetBridgeNamespace("Shared")
end

local function Delta(Shared, point, ex, ey)
    local dx, dy = Shared.PointDelta(point)
    assert(dx == ex and dy == ey, string.format("PointDelta(%s) must be %s,%s, got %s,%s",
        point, tostring(ex), tostring(ey), tostring(dx), tostring(dy)))
end

-- 1. Forbidden strings
Client.ForbiddenStrings("Bridges/Shared/DefaultAnchors.lua")

-- 2. Inert load
local addon, Shared = Load()
local frames, timers, tickers, slashes = Client.Counts()
assert(frames == 0 and timers == 0 and tickers == 0 and slashes == 0,
    "loading the shared helper must create no frame, timer, ticker or slash command")
assert(#addon.Bridges:List() == 0, "loading the shared helper must register no bridge")
assert(type(Shared.NewAnchorFitter) == "function", "the shared helper must fill the Shared namespace")

-- 3. Available
addon, Shared = Load({ loaded = { Questie = true } })
assert(Shared.Available("Questie") == true, "a loaded addon on the Forever client must be available")
assert(Shared.Available("RareScanner") == false, "an addon that is not loaded must not be available")
assert(Shared.Available(nil) == false and Shared.Available("") == false, "a missing name must not be available")
addon, Shared = Load({ loaded = { Questie = true }, toc = 120107 })
assert(Shared.Available("Questie") == false, "the retail client must not be Forever")
addon, Shared = Load({ loaded = { Questie = true }, toc = 11508 })
assert(Shared.Available("Questie") == false, "the classic client must not be Forever")

-- 4. GameRect, IsSpanned, PointDelta
addon, Shared = Load()
assert(Shared.IsSpanned() == true, "the left half must count as spanned")
local l, b, r, t, sw, sh = Shared.GameRect()
assert(l == 0 and b == 0 and r == 2560 and t == 1440 and sw == 5120 and sh == 1440,
    "GameRect must return the game rectangle and the screen size")
Delta(Shared, "CENTER", -1280, 0)
Delta(Shared, "TOP", -1280, 0)
Delta(Shared, "TOPRIGHT", -2560, 0)
Delta(Shared, "BOTTOMLEFT", 0, 0)
Client.rect = { 2560, 0, 5120, 1440 }
Delta(Shared, "CENTER", 1280, 0)
Delta(Shared, "TOPLEFT", 2560, 0)
Delta(Shared, "RIGHT", 0, 0)
Client.rect = { 0, 0, 2560, 1080 }
assert(select(2, Shared.PointDelta("TOP")) == -360, "TOP must drop to a shorter game monitor's top")
assert(select(2, Shared.PointDelta("CENTER")) == -180, "CENTER must drop to a shorter game monitor's middle")
assert(select(2, Shared.PointDelta("BOTTOM")) == 0, "BOTTOM must stay on a shorter game monitor's bottom")
addon, Shared = Load({ spanned = false })
assert(Shared.IsSpanned() == false, "an unspanned client must not count as spanned")
for _, point in ipairs({ "CENTER", "TOP", "TOPRIGHT", "BOTTOMLEFT", "LEFT", "RIGHT", "BOTTOM" }) do
    Delta(Shared, point, 0, 0)
end

-- 5. Anchor fitter
addon, Shared = Load()
local spots = {
    A = { "CENTER", "CENTER", 0, 120 },
    B = { "TOPRIGHT", "TOPRIGHT", -260, -160 },
    C = { "BOTTOM", "BOTTOM", 0, 128 },
    D = { "TOP", "TOP", 0, -140 },
    E = { "CENTER", "CENTER", 330, 20 },
    F = { "CENTER", "CENTER", 0, 0 },
    G = { "CENTER", "CENTER", 0, 0 },
    Missing = { "CENTER", "CENTER", 0, 0 },
}
local A = Client.Frame("A", UIParent)
A:SetPoint("CENTER", 0, 120)
local B = Client.Frame("B", UIParent)
B:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -260, -160)
local C = Client.Frame("C", UIParent, { protected = true, scale = 0.8, ignoreParentScale = true })
C:SetPoint("BOTTOM", UIParent, 0, 128)
local D = Client.Frame("D", UIParent, { scale = 2 })
D:SetPoint("TOP", UIParent, "TOP", 0, -140)
local E = Client.Frame("E", UIParent)
E:SetPoint("TOPLEFT", 500, -300)
local F = Client.Frame("F", UIParent)
F:SetPoint("CENTER", 0, 0)
F:SetPoint("TOP", 0, 0)
local Other = Client.Frame("Other", UIParent)
local G = Client.Frame("G", UIParent)
G:SetPoint("CENTER", Other, "CENTER", 0, 0)

local fitter = Shared.NewAnchorFitter(spots)
assert(fitter.spots == spots and fitter.moves == 0, "a new fitter must keep its spots and start with no moves")
Client.combat = true
fitter:Refresh()
assert(Client.Point(A) == "CENTER>CENTER -1280.0,120.0", "A must move to the game centre: " .. Client.Point(A))
assert(Client.Point(B) == "TOPRIGHT>TOPRIGHT -2820.0,-160.0", "B must move to the game's top right: " .. Client.Point(B))
assert(Client.Point(C) == "BOTTOM>BOTTOM 0.0,128.0", "a protected frame must not move in combat: " .. Client.Point(C))
assert(Client.Point(D) == "TOP>TOP -640.0,-140.0", "D's offset must be in its own scale: " .. Client.Point(D))
assert(Client.Point(E) == "TOPLEFT>TOPLEFT 500.0,-300.0", "a dragged frame must be left alone: " .. Client.Point(E))
assert(Client.Point(F) == "CENTER>CENTER 0.0,0.0 | TOP>TOP 0.0,0.0", "a frame with two anchors must be left alone")
assert(Client.Point(G) == "CENTER>CENTER@Other 0.0,0.0", "a frame anchored to another frame must be left alone")
assert(#(C.hooks.OnShow or {}) == 0, "a protected frame must get no OnShow hook")
assert(#(A.hooks.OnShow or {}) == 1, "an unprotected frame must get one OnShow hook")
Client.combat = false
fitter:Refresh()
assert(Client.Point(C) == "BOTTOM>BOTTOM -1600.0,128.0", "C must move once combat ends: " .. Client.Point(C))
assert(fitter.moves == 4, "four frames must have moved, got " .. fitter.moves)
fitter:Refresh()
assert(fitter.moves == 4 and #(A.hooks.OnShow) == 1, "a second Refresh must change nothing and hook nothing again")
local moved, seen, total = fitter:Count()
assert(moved == 4 and seen == 7 and total == 8,
    string.format("Count must be 4, 7, 8, got %d, %d, %d", moved, seen, total))
assert(Shared.Describe("X", fitter) == "X=4/8", "Describe must read label=moved/total: " .. Shared.Describe("X", fitter))

-- The addon re-anchors A at its default as it opens it again.
A:Hide()
A:ClearAllPoints()
A:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
A:Show()
assert(Client.Point(A) == "CENTER>CENTER -1280.0,120.0", "re-showing A must fit it at once: " .. Client.Point(A))
assert(fitter.moves == 5, "the OnShow fit must count as one move")
Client.RunTimers()
assert(Client.Point(A) == "CENTER>CENTER -1280.0,120.0" and fitter.moves == 5, "the next-frame fit must change nothing")

-- The game rectangle moves: frames follow from where the fitter last put them.
Client.rect = { 2560, 0, 5120, 1440 }
fitter:Refresh()
assert(Client.Point(A) == "CENTER>CENTER 1280.0,120.0", "A must follow the game rectangle: " .. Client.Point(A))
assert(Client.Point(B) == "TOPRIGHT>TOPRIGHT -260.0,-160.0", "B must follow to the screen's top right: " .. Client.Point(B))

-- Unspanned: everything goes back to the addon's own default.
Client.spanned = false
fitter:Refresh()
assert(Client.Point(A) == "CENTER>CENTER 0.0,120.0", "A must go back to its default: " .. Client.Point(A))
assert(Client.Point(C) == "BOTTOM>BOTTOM 0.0,128.0", "C must go back to its default: " .. Client.Point(C))
assert(Client.Point(D) == "TOP>TOP 0.0,-140.0", "D must go back to its default: " .. Client.Point(D))
moved = fitter:Count()
assert(moved == 0, "frames back at their defaults must not count as moved, got " .. moved)

-- The player drags A after the fitter moved it.
Client.spanned = true
Client.rect = { 0, 0, 2560, 1440 }
fitter:Refresh()
assert(Client.Point(A) == "CENTER>CENTER -1280.0,120.0", "A must move again when spanned again")
A:ClearAllPoints()
A:SetPoint("CENTER", UIParent, "CENTER", -900, 300)
fitter:Refresh()
Client.rect = { 2560, 0, 5120, 1440 }
fitter:Refresh()
assert(Client.Point(A) == "CENTER>CENTER -900.0,300.0", "a frame the player dragged must be left alone: " .. Client.Point(A))
assert(fitter:Fit("Missing") == false and fitter:Fit("Nowhere") == false, "a missing frame or spot must not fit")

-- 6. Parent holder
addon, Shared = Load()
local before = Client.Counts()
local holder = Shared.NewParentHolder("OffhandTestHolder")
assert(Client.Counts() == before + 1, "a holder must create exactly one frame")
assert(_G.OffhandTestHolder == holder.frame and holder.frame:GetParent() == UIParent and holder.taken == 0,
    "the holder frame must be named and sit on UIParent")
assert(Client.Point(holder.frame) == "BOTTOMLEFT>BOTTOMLEFT 0.0,0.0", "the holder must sit at UIParent's bottom-left")
local icon = Client.Frame("Icon", UIParent)
local other = Client.Frame("OtherParent", UIParent)
assert(holder:Adopt(icon) == true and icon:GetParent() == holder.frame, "adopting must move the icon under the holder")
icon:SetParent(UIParent)
assert(icon:GetParent() == holder.frame, "SetParent(UIParent) must end under the holder")
icon:SetParent(other)
assert(icon:GetParent() == other, "SetParent to another frame must be kept")
assert(holder:Adopt(icon) == false and holder.taken == 1, "adopting twice must count once")
local loose = Client.Frame("Loose", other)
assert(holder:Adopt(loose) == true and loose:GetParent() == other and holder.taken == 2,
    "adopting an icon not on UIParent must leave its parent")
assert(holder:Adopt("icon") == false and holder:Adopt({}) == false and holder.taken == 2, "a non-frame must be refused")

-- 7. Register
addon, Shared = Load()
local reasons = {}
local bridge = {}
function bridge:Refresh(reason) reasons[#reasons + 1] = reason end
local ok = Shared.Register("Test", bridge)
local ids = addon.Bridges:List()
assert(ok == true and ids[1] == "Test" and bridge.contract == 1, "Register must register with contract 1")
Client.Tick()
assert(reasons[1] == "tick", "a tick must reach the bridge's Refresh")
Client.Geometry()
assert(reasons[2] == "geometry", "a geometry change must reach the bridge's Refresh")
Client.Geometry()
assert(reasons[3] == "geometry", "the geometry callback must stay registered")
local broken, second = {}, {}
function broken:Refresh() error("boom") end
function second:Refresh(reason) second.reason = reason end
assert(Shared.Register("Broken", broken) == true and Shared.Register("Second", second) == true)
Client.Tick("layout")
assert(type(Client.Errors().Broken) == "string" and Client.Errors().Broken:find("boom", 1, true),
    "a failing Refresh must be recorded")
assert(second.reason == "layout", "a failing bridge must not stop the next one")
Client.Geometry()
assert(second.reason == "geometry", "a failing geometry Refresh must not stop the next one")
local failed, why = Shared.Register("Bad", "not a table")
assert(failed == false and why == "bridge", "registering a non-table must fail")

-- Holds and Count forget a frame the player moved after the fitter did.
do
    local _, Fresh = Load()
    local held = Client.Frame("HeldWindow", UIParent)
    held:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
    local fitter = Fresh.NewAnchorFitter({ HeldWindow = { "CENTER", "CENTER", 0, 120 } })
    assert(fitter:Holds("HeldWindow") == false, "an untouched frame is not held")
    fitter:Refresh()
    assert(fitter:Holds("HeldWindow") == true and fitter:Count() == 1, "a moved frame is held")
    held:ClearAllPoints()
    held:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 300, -200)
    assert(fitter:Holds("HeldWindow") == false and fitter:Count() == 0,
        "a frame dragged after the fitter moved it is no longer held or counted")
    fitter:Refresh()
    assert(Client.Point(held) == "TOPLEFT>TOPLEFT 300.0,-200.0", "the dragged frame stays where the player put it")
    assert(Fresh.IsForever() == true, "the Forever test is exposed for bridges that register before their addon")
end

-- A spot with get = function reaches a frame that has no global name.
do
    local _, Fresh = Load()
    local owner = {}
    local calls = 0
    local fitter = Fresh.NewAnchorFitter({
        ["Unnamed alert"] = { "TOP", "TOP", 0, -120, get = function() calls = calls + 1; return owner.alert end },
        ["Broken getter"] = { "CENTER", "CENTER", 0, 0, get = function() error("boom") end },
    })
    fitter:Refresh()
    local moved, seen, total = fitter:Count()
    assert(moved == 0 and seen == 0 and total == 2, "a getter returning nil or failing is a frame not there yet")
    owner.alert = Client.Frame(nil, UIParent)
    owner.alert:SetPoint("TOP", UIParent, "TOP", 0, -120)
    fitter:Refresh()
    assert(Client.Point(owner.alert) == "TOP>TOP -1280.0,-120.0", "an unnamed frame from a getter is fitted")
    assert(fitter:Holds("Unnamed alert") == true and fitter:Count() == 1 and calls > 0, "and held and counted")
    assert(_G["Unnamed alert"] == nil, "the label is never looked up or created as a global")
    Client.spanned = false
    fitter:Refresh()
    assert(Client.Point(owner.alert) == "TOP>TOP 0.0,-120.0", "and returned to its default when unspanned")
    Client.spanned = true
end

-- A spot with when = function(frame) is only moved off the addon's spot while it agrees.
do
    local _, Fresh = Load()
    local allow = false
    local window = Client.Frame("GuardedWindow", UIParent)
    window:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    local fitter = Fresh.NewAnchorFitter({
        GuardedWindow = { "CENTER", "CENTER", 0, 0, when = function(frame) return frame == window and allow end },
    })
    fitter:Refresh()
    assert(Client.Point(window) == "CENTER>CENTER 0.0,0.0", "a spot whose when is false stays at the addon's spot")
    allow = true
    fitter:Refresh()
    assert(Client.Point(window) == "CENTER>CENTER -1280.0,0.0", "and moves once when agrees")
    allow = false
    Client.rect = { 2560, 0, 5120, 1440 }
    fitter:Refresh()
    assert(Client.Point(window) == "CENTER>CENTER 1280.0,0.0", "a frame the fitter holds follows the layout whatever when says")
    Client.spanned = false
    fitter:Refresh()
    assert(Client.Point(window) == "CENTER>CENTER 0.0,0.0", "and returns when unspanned")
    Client.spanned = true
    Client.rect = { 0, 0, 2560, 1440 }
end

-- A spot with default = function(frame) computes the addon's own offsets; delta names
-- the point whose shift applies.
do
    local _, Fresh = Load()
    local x0 = 100
    local window = Client.Frame("ComputedWindow", UIParent)
    window:SetPoint("CENTER", UIParent, "CENTER", 100, 0)
    local fitter = Fresh.NewAnchorFitter({
        ComputedWindow = { "CENTER", "CENTER", default = function(frame)
            assert(frame == window, "default gets the frame")
            return x0, 0
        end },
    })
    fitter:Refresh()
    assert(Client.Point(window) == "CENTER>CENTER -1180.0,0.0", "a computed default is fitted: " .. Client.Point(window))
    x0 = 200
    fitter:Refresh()
    assert(Client.Point(window) == "CENTER>CENTER -1080.0,0.0", "a held frame follows the changed default: " .. Client.Point(window))
    window:ClearAllPoints()
    window:SetPoint("CENTER", UIParent, "CENTER", 200, 0)
    fitter:Refresh()
    assert(Client.Point(window) == "CENTER>CENTER -1080.0,0.0", "the addon's new default is fitted on every fit")
    x0 = nil
    window:ClearAllPoints()
    window:SetPoint("CENTER", UIParent, "CENTER", 200, 0)
    fitter:Refresh()
    assert(Client.Point(window) == "CENTER>CENTER 200.0,0.0", "a default that gives no two numbers moves nothing")

    local seam = Client.Frame("SeamWindow", UIParent)
    seam:SetPoint("TOP", UIParent, "BOTTOMLEFT", 2560, 1107.5)
    local plain = Client.Frame("PlainSeamWindow", UIParent)
    plain:SetPoint("TOP", UIParent, "BOTTOMLEFT", 2560, 1107.5)
    local seams = Fresh.NewAnchorFitter({
        SeamWindow = { "TOP", "BOTTOMLEFT", delta = "TOP",
            default = function() return UIParent:GetWidth() / 2, UIParent:GetHeight() - 332.5 end },
        PlainSeamWindow = { "TOP", "BOTTOMLEFT", 2560, 1107.5 },
    })
    seams:Refresh()
    assert(Client.Point(seam) == "TOP>BOTTOMLEFT 1280.0,1107.5", "delta shifts by the TOP point: " .. Client.Point(seam))
    assert(Client.Point(plain) == "TOP>BOTTOMLEFT 2560.0,1107.5", "without delta the BOTTOMLEFT shift is zero")
    Client.rect = { 0, 0, 2560, 1080 }
    seams:Refresh()
    assert(Client.Point(seam) == "TOP>BOTTOMLEFT 1280.0,747.5", "delta follows a shorter game monitor's top: " .. Client.Point(seam))
    Client.rect = { 0, 0, 2560, 1440 }
end

-- A spot with refit = true is fitted again as soon as the addon re-anchors it.
do
    local _, Fresh = Load()
    local bar = Client.Frame("RefitBar", UIParent)
    bar:SetPoint("TOP", UIParent, "TOP", 0, -100)
    local guarded = Client.Frame("RefitGuarded", UIParent, { protected = true })
    guarded:SetPoint("TOP", UIParent, "TOP", 0, -200)
    local fitter = Fresh.NewAnchorFitter({
        RefitBar = { "TOP", "TOP", 0, -100, refit = true },
        RefitGuarded = { "TOP", "TOP", 0, -200, refit = true },
    })
    fitter:Refresh()
    assert(Client.Point(bar) == "TOP>TOP -1280.0,-100.0" and fitter.refits == 0 and fitter.moves == 2,
        "the first fit is a move, not a refit")
    bar:ClearAllPoints()
    bar:SetPoint("TOP", UIParent, "TOP", 0, -100)
    assert(Client.Point(bar) == "TOP>TOP -1280.0,-100.0", "the addon's SetPoint back to its default is fitted at once")
    assert(fitter.refits == 1 and fitter.moves == 3, "one refit, and the fitter's own SetPoint does not recurse")
    fitter:Refresh()
    bar:ClearAllPoints()
    bar:SetPoint("TOP", UIParent, "TOP", 0, -100)
    assert(fitter.refits == 2 and #bar.hooks.OnShow == 1, "Refresh hooks nothing again")
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 10, -10)
    assert(Client.Point(bar) == "TOPLEFT>TOPLEFT 10.0,-10.0" and fitter.refits == 2, "a dragged frame is left alone")
    assert(rawget(guarded, "SetPoint") == nil, "a protected frame's SetPoint is never hooked")
end

-- fitter:Add learns a spot at run time; fitter:Watch hooks and fits one spot.
do
    local _, Fresh = Load()
    local fitter = Fresh.NewAnchorFitter({})
    local late = Client.Frame("LateWindow", UIParent)
    late:SetPoint("CENTER", UIParent, "CENTER", 0, 50)
    assert(fitter:Add("LateWindow", { "CENTER", "CENTER", 0, 50 }) == true, "a new spot is added")
    assert(Client.Point(late) == "CENTER>CENTER -1280.0,50.0" and #late.hooks.OnShow == 1, "and watched and fitted at once")
    assert(fitter:Add("LateWindow", { "CENTER", "CENTER", 0, 0 }) == false, "a name already there is refused")
    assert(fitter:Add("Bad", { 1, "CENTER" }) == false and fitter:Add("Worse", "CENTER") == false
        and fitter.spots.Bad == nil and fitter.spots.Worse == nil, "a malformed spot is refused")
    late:ClearAllPoints()
    late:SetPoint("CENTER", UIParent, "CENTER", 0, 50)
    assert(fitter:Watch("LateWindow") == true and #late.hooks.OnShow == 1, "Watch fits again without a second hook")
    assert(fitter:Watch("LateWindow") == false, "Watch returns Fit's result")
end

-- saved: the addon's saved offsets are kept at its default while the fitter holds the frame.
do
    local _, Fresh = Load()
    local db = { x = 0, y = 80 }
    local writes = 0
    local window = Client.Frame("SavingWindow", UIParent)
    window:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
    local fitter = Fresh.NewAnchorFitter({
        SavingWindow = { "CENTER", "CENTER", 0, 80, saved = {
            read = function(frame) assert(frame == window); return db.x, db.y end,
            write = function(x, y, frame) assert(frame == window); writes = writes + 1; db.x, db.y = x, y end,
        } },
    })
    assert(fitter:KeepSaved("SavingWindow") == false and fitter.saves == 0, "nothing is kept before the fitter holds it")
    fitter:Refresh()
    assert(Client.Point(window) == "CENTER>CENTER -1280.0,80.0" and writes == 0,
        "saved offsets that are not the fitter's are never written")
    db.x, db.y = -1280, 80   -- the addon saves the current anchor on mouse-up
    fitter:Refresh()
    assert(db.x == 0 and db.y == 80 and writes == 1 and fitter.saves == 1, "Refresh puts the default back in the save")
    fitter:Refresh()
    assert(writes == 1, "a save already at the default is not written again")
    db.x, db.y = -1280, 80
    assert(fitter:KeepSaved("SavingWindow") == true and db.x == 0 and fitter.saves == 2, "a bridge's own save hook may call it")
    db.x, db.y = nil, nil
    assert(fitter:KeepSaved("SavingWindow") == false, "no saved offsets: nothing written")
    window:ClearAllPoints()
    window:SetPoint("CENTER", UIParent, "CENTER", -900, 300)
    db.x, db.y = -900, 300   -- the player dragged it and the addon saved that
    fitter:Refresh()
    assert(db.x == -900 and db.y == 300 and writes == 2 and fitter:KeepSaved("SavingWindow") == false,
        "a dragged window's save is never touched")
    assert(fitter:KeepSaved("Nowhere") == false, "a missing spot keeps nothing")
end

-- Count has no side effect: a frame put back on the fitter's offsets is held again.
do
    local _, Fresh = Load()
    local window = Client.Frame("CountedWindow", UIParent)
    window:SetPoint("CENTER", UIParent, "CENTER", 0, 10)
    local fitter = Fresh.NewAnchorFitter({ CountedWindow = { "CENTER", "CENTER", 0, 10 } })
    fitter:Refresh()
    window:ClearAllPoints()
    window:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 5, -5)
    assert(fitter:Count() == 0, "a frame elsewhere is not counted")
    window:ClearAllPoints()
    window:SetPoint("CENTER", UIParent, "CENTER", -1280, 10)
    assert(fitter:Holds("CountedWindow") == true and fitter:Count() == 1, "Count forgot nothing")
end

-- Rect fitter: frames the addon fills UIParent with.
do
    local _, Fresh = Load()
    local holder = {}
    local region = Client.Frame("RectRegion", UIParent)
    region:SetAllPoints(UIParent)
    region.texture = Client.Frame(nil, region)
    region.texture:SetAllPoints(UIParent)
    local notice = Client.Frame("RectNotice", UIParent, { scale = 0.5 })
    notice:SetAllPoints(UIParent)
    local guard = Client.Frame("RectGuard", UIParent, { protected = true })
    guard:SetAllPoints(UIParent)
    local zero = Client.Frame("RectZero", UIParent, { scale = 0 })
    zero:SetAllPoints(UIParent)
    local bad = Client.Frame("RectBad", UIParent)
    bad:SetAllPoints(UIParent)
    bad.GetNumPoints = function() error("boom") end
    local before = Client.Counts()
    local rect = Fresh.NewRectFitter({
        Region = { name = "RectRegion", regions = { "texture", "missing" } },
        Notice = "RectNotice",
        Guard = "RectGuard",
        Late = { get = function() return holder.frame end },
        Zero = "RectZero",
        Bad = "RectBad",
        Gone = "RectNowhere",
    })
    assert(Client.Counts() == before and rect.fits == 0 and rect:State("Region") == "-"
        and #(region.hooks.OnShow or {}) == 0, "a new rect fitter creates and hooks nothing")
    local SCREEN = "TOPLEFT>TOPLEFT 0.0,0.0 | BOTTOMRIGHT>BOTTOMRIGHT 0.0,0.0"
    Client.combat = true
    rect:Refresh()
    assert(rect:State("Region") == "game"
        and Client.Point(region) == "BOTTOMLEFT>BOTTOMLEFT 0.0,0.0 | TOPRIGHT>BOTTOMLEFT 2560.0,1440.0",
        "a full-screen frame is anchored to the game rectangle: " .. Client.Point(region))
    assert(Client.Point(region.texture) == "TOPLEFT>TOPLEFT@RectRegion 0.0,0.0 | BOTTOMRIGHT>BOTTOMRIGHT@RectRegion 0.0,0.0",
        "its texture fills the frame instead of UIParent: " .. Client.Point(region.texture))
    assert(rect:State("Notice") == "game"
        and Client.Point(notice) == "BOTTOMLEFT>BOTTOMLEFT 0.0,0.0 | TOPRIGHT>BOTTOMLEFT 5120.0,2880.0",
        "the offsets are in the frame's own scale: " .. Client.Point(notice))
    assert(rect:State("Guard") == "wait" and Client.Point(guard) == SCREEN, "a protected frame waits out combat")
    assert(rect:State("Late") == "-" and rect:State("Zero") == "-" and rect:State("Gone") == "-"
        and rect:State("Bad") == "error", "no frame or a bad scale is -, a throwing fit is error")
    assert(rect.fits == 2 and #region.hooks.OnShow == 1 and #(guard.hooks.OnShow or {}) == 0,
        "one OnShow hook per unprotected frame")
    Client.combat = false
    assert(rect:Fit("Guard") == "game" and rect.fits == 3, "the protected frame is fitted once combat ends")
    rect:Refresh()
    assert(rect.fits == 3 and #region.hooks.OnShow == 1, "a second Refresh writes and hooks nothing")

    holder.frame = Client.Frame(nil, UIParent, { shown = false })
    holder.frame:SetAllPoints(UIParent)
    rect:Refresh()
    assert(rect:State("Late") == "game" and rect.fits == 4, "a frame from a getter is fitted")
    holder.frame:ClearAllPoints()
    holder.frame:SetAllPoints(UIParent)   -- the addon fills UIParent again as it opens it
    holder.frame:Show()
    assert(Client.Point(holder.frame) == "BOTTOMLEFT>BOTTOMLEFT 0.0,0.0 | TOPRIGHT>BOTTOMLEFT 2560.0,1440.0"
        and rect.fits == 5, "a frame is fitted as it shows")
    assert(rect:Describe("R") == "RBad=error RGone=- RGuard=game RLate=game RNotice=game RRegion=game RZero=- RFills=5",
        "Describe lists every label sorted, then the fits: " .. rect:Describe("R"))

    Client.rect = { 2560, 0, 5120, 1440 }
    rect:Refresh()
    assert(Client.Point(region) == "BOTTOMLEFT>BOTTOMLEFT 2560.0,0.0 | TOPRIGHT>BOTTOMLEFT 5120.0,1440.0",
        "the frame follows the game rectangle: " .. Client.Point(region))
    assert(Client.Point(region.texture) == "TOPLEFT>TOPLEFT@RectRegion 0.0,0.0 | BOTTOMRIGHT>BOTTOMRIGHT@RectRegion 0.0,0.0",
        "and its texture still fills it")

    notice:ClearAllPoints()
    notice:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    rect:Refresh()
    assert(rect:State("Notice") == "other" and Client.Point(notice) == "CENTER>CENTER 0.0,0.0",
        "a frame someone else re-anchored is left alone")

    local fits = rect.fits
    Client.spanned = false
    rect:Refresh()
    assert(rect:State("Region") == "screen" and Client.Point(region) == SCREEN, "unspanned, the frame fills UIParent again")
    assert(Client.Point(region.texture) == SCREEN, "and its texture fills UIParent again: " .. Client.Point(region.texture))
    assert(rect:State("Guard") == "screen" and rect:State("Late") == "screen" and rect:State("Zero") == "screen",
        "every own frame is screen when unspanned")
    assert(rect:State("Notice") == "other" and Client.Point(notice) == "CENTER>CENTER 0.0,0.0", "and stays left alone")
    assert(rect.fits == fits + 3, "three frames were given back")
    rect:Refresh()
    assert(rect.fits == fits + 3, "a frame already on the screen is not written again")
    Client.spanned = true
    Client.rect = { 0, 0, 2560, 1440 }
end

-- HookOnce: one post-hook per owner, method and key.
do
    local _, Fresh = Load()
    local calls, seen, other = 0, nil, 0
    local owner = { Save = function(_, value) return value end }
    local function onSave(_, value) calls = calls + 1; seen = value end
    assert(Fresh.HookOnce(owner, "Missing", "Test", onSave) == false, "a missing method is not hooked yet")
    assert(Fresh.HookOnce(owner, "Save", "Test", onSave) == true, "a method is hooked")
    local first = owner.Save
    assert(Fresh.HookOnce(owner, "Save", "Test", onSave) == true and owner.Save == first, "a repeated call hooks nothing more")
    assert(owner:Save(5) == 5 and calls == 1 and seen == 5, "the hook gets the arguments and the result is kept")
    assert(Fresh.HookOnce(owner, "Save", "Other", function() other = other + 1 end) == true and owner.Save ~= first,
        "a different key is a second hook")
    owner:Save(1)
    assert(calls == 2 and other == 1, "both hooks run once per call")
    assert(Fresh.HookOnce(owner, "Save", "Broken", function() error("boom") end) == true)
    assert(owner:Save(3) == 3 and calls == 3, "a failing hook breaks nothing")
    assert(Fresh.HookOnce(owner, "Save", "", onSave) == false and Fresh.HookOnce(owner, "Save", nil, onSave) == false,
        "a key is required")
    owner.Late = function() end
    assert(Fresh.HookOnce(owner, "Late", "Test", onSave) == true, "a method that appears later is hooked then")
    local doubled = 0
    assert(Fresh.HookOnce(nil, "OffhandTestGlobalHook", "Test", onSave) == false, "a missing global is not hooked yet")
    _G.OffhandTestGlobalHook = function(a) return a * 2 end
    assert(Fresh.HookOnce(nil, "OffhandTestGlobalHook", "Test", function(a) doubled = doubled + a end) == true)
    assert(Fresh.HookOnce(nil, "OffhandTestGlobalHook", "Test", function(a) doubled = doubled + a end) == true)
    assert(OffhandTestGlobalHook(4) == 8 and doubled == 4, "a global function is post-hooked once")
    _G.OffhandTestGlobalHook = nil
end

-- Register's addons argument: the folders the bridge covers besides its id.
do
    local core, Fresh = Load()
    local covering, folders = {}, { "CoveredFolder" }
    assert(Fresh.Register("CoveringBridge", covering, nil, folders) == true and covering.addons == folders,
        "Register sets bridge.addons")
    assert(core.Bridges:ListForAddon("CoveredFolder")[1] == covering, "and the bridge covers that folder")
    local own = { addons = { "Kept" } }
    assert(Fresh.Register("OwnAddons", own, nil, { "Ignored" }) == true and own.addons[1] == "Kept",
        "a bridge's own addons field wins")
end

-- also: one frame with several default anchors (a reset that centres it, presets).
do
    local _, Fresh = Load()
    local list = Client.Frame("AlsoList", UIParent)
    list:SetPoint("CENTER", UIParent, "CENTER", -85, 0)
    local reset = { "CENTER", "CENTER", 0, 0 }
    local preset = { "TOP", "TOP", default = function() return 0, -50 end }
    local fitter = Fresh.NewAnchorFitter({
        AlsoList = { "CENTER", "CENTER", -85, 0, also = { "junk", { 1, "CENTER" }, { "CENTER" }, reset, preset } },
    })
    fitter:Refresh()
    assert(Client.Point(list) == "CENTER>CENTER -1365.0,0.0" and fitter.moved[list][3] == nil,
        "a frame at the spot's own default is fitted from the spot: " .. Client.Point(list))
    list:ClearAllPoints()
    list:SetPoint("CENTER", UIParent, "CENTER", 0, 0)   -- the addon's reset centres the held frame
    fitter:Refresh()
    assert(Client.Point(list) == "CENTER>CENTER -1280.0,0.0" and fitter.moved[list][3] == reset,
        "a frame at an alternative default is fitted from it: " .. Client.Point(list))
    assert(fitter:Holds("AlsoList") == true and fitter:Count() == 1, "and held and counted")
    Client.rect = { 2560, 0, 5120, 1440 }
    fitter:Refresh()
    assert(Client.Point(list) == "CENTER>CENTER 1280.0,0.0", "the alternative follows the layout: " .. Client.Point(list))
    list:ClearAllPoints()
    list:SetPoint("CENTER", UIParent, "CENTER", -85, 0)   -- and back to the spot while held
    fitter:Refresh()
    assert(Client.Point(list) == "CENTER>CENTER 1195.0,0.0" and fitter.moved[list][3] == nil,
        "switching back to the spot's default is fitted from the spot: " .. Client.Point(list))
    list:ClearAllPoints()
    list:SetPoint("TOP", UIParent, "TOP", 0, -50)
    fitter:Refresh()
    assert(Client.Point(list) == "TOP>TOP 1280.0,-50.0" and fitter.moved[list][3] == preset,
        "an alternative with its own point and default: " .. Client.Point(list))
    assert(fitter:Holds("AlsoList") == true and fitter:Count() == 1, "held on the alternative's point")
    Client.spanned = false
    fitter:Refresh()
    assert(Client.Point(list) == "TOP>TOP 0.0,-50.0" and fitter.moved[list] == nil and fitter:Count() == 0,
        "unspanned, the frame returns to the alternative's default and is forgotten")
    Client.spanned = true
    Client.rect = { 0, 0, 2560, 1440 }
    list:ClearAllPoints()
    list:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    fitter:Refresh()
    list:ClearAllPoints()
    list:SetPoint("CENTER", UIParent, "CENTER", -900, 300)
    fitter:Refresh()
    assert(Client.Point(list) == "CENTER>CENTER -900.0,300.0" and fitter:Holds("AlsoList") == false,
        "a dragged frame is left alone")
    assert(fitter.moves == 7, "one move per fit, got " .. fitter.moves)

    -- A spot without also, or with only malformed entries, moves exactly as before.
    local plain = Client.Frame("PlainSpot", UIParent)
    plain:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
    local junk = Client.Frame("JunkAlso", UIParent)
    junk:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
    local plains = Fresh.NewAnchorFitter({ PlainSpot = { "CENTER", "CENTER", 0, 120, refit = true } })
    local junks = Fresh.NewAnchorFitter({ JunkAlso = { "CENTER", "CENTER", 0, 120, refit = true, also = { 7, {} } } })
    for _, case in ipairs({ { plains, plain, "PlainSpot" }, { junks, junk, "JunkAlso" } }) do
        local fit, frame, name = case[1], case[2], case[3]
        fit:Refresh()
        frame:ClearAllPoints()
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
        local last = fit.moved[frame]
        assert(Client.Point(frame) == "CENTER>CENTER -1280.0,120.0" and fit.moves == 2 and fit.refits == 1
            and last[1] == -1280 and last[2] == 120 and last[3] == nil and fit:Holds(name) == true,
            name .. " moves as before: " .. Client.Point(frame))
    end

    -- saved with an alternative writes that alternative's default back.
    local db = { x = 0, y = 0 }
    local saving = Client.Frame("AlsoSaving", UIParent)
    saving:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    local saves = Fresh.NewAnchorFitter({
        AlsoSaving = { "CENTER", "CENTER", -85, 0, also = { { "CENTER", "CENTER", 0, 0 } }, saved = {
            read = function() return db.x, db.y end,
            write = function(x, y) db.x, db.y = x, y end,
        } },
    })
    saves:Refresh()
    db.x, db.y = -1280, 0
    saves:Refresh()
    assert(db.x == 0 and db.y == 0 and saves.saves == 1, "the alternative's default is saved, not the spot's")
end

-- NewPopupStack: an addon's pooled dialogs, only the head at the spot moves.
do
    local core, Fresh = Load()
    core.db = { enabled = true, seamRedirect = true }
    local stack = Fresh.NewPopupStack("PoolPopup")
    assert(stack.enabled == core.API.IsPopupRedirectEnabled, "the stack follows the popup redirect setting")
    stack:Refresh()
    assert(select(3, stack:Count()) == 0, "no dialog made yet, nothing learned")
    local p1 = Client.Frame("PoolPopup1", UIParent)
    p1:SetPoint("TOP", UIParent, "TOP", 0, -135)
    local p2 = Client.Frame("PoolPopup2", UIParent)
    p2:SetPoint("TOP", p1, "BOTTOM", 0, 0)
    local p4 = Client.Frame("PoolPopup4", UIParent)
    p4:SetPoint("TOP", UIParent, "TOP", 0, -135)
    stack:Refresh()
    assert(Client.Point(p1) == "TOP>TOP -1280.0,-135.0", "the head moves to the game's top: " .. Client.Point(p1))
    assert(Client.Point(p2) == "TOP>BOTTOM@PoolPopup1 0.0,0.0", "a dialog under another is left alone")
    assert(Client.Point(p4) == "TOP>TOP 0.0,-135.0" and stack.spots.PoolPopup4 == nil and select(3, stack:Count()) == 2,
        "learning stops at the first gap")
    p1:ClearAllPoints()
    p1:SetPoint("TOP", UIParent, "TOP", 0, -135)
    assert(Client.Point(p1) == "TOP>TOP -1280.0,-135.0" and stack.refits == 1, "a re-anchored head is fitted at once")
    local p3 = Client.Frame("PoolPopup3", UIParent)
    p3:SetPoint("TOP", p2, "BOTTOM", 0, 0)
    stack:Refresh()
    assert(select(3, stack:Count()) == 4 and Client.Point(p4) == "TOP>TOP -1280.0,-135.0",
        "dialogs that appear are learned on the next Refresh")
    p2:ClearAllPoints()
    p2:SetPoint("TOP", UIParent, "TOP", 0, -135)   -- the head closed: the next becomes the head
    assert(Client.Point(p2) == "TOP>TOP -1280.0,-135.0" and stack.refits == 2, "the new head is fitted at once")
    assert(Fresh.Describe("Pool", stack) == "Pool=3/4", "Describe works on a stack: " .. Fresh.Describe("Pool", stack))
    core.db.seamRedirect = false
    stack:Refresh()
    assert(Client.Point(p1) == "TOP>TOP 0.0,-135.0" and Client.Point(p2) == "TOP>TOP 0.0,-135.0"
        and stack:Count() == 0, "popup redirection off: dialogs return to the addon's spot")
    core.API.IsPopupRedirectEnabled = nil
    assert(Fresh.NewPopupStack("PoolPopup").enabled == nil, "no redirect test: always enabled")
end

-- NewPopupStack with a name function, its own spot and max.
do
    local core, Fresh = Load()
    core.db = { enabled = true, seamRedirect = true }
    for i = 1, 3 do
        Client.Frame("FnPopup" .. i, UIParent):SetPoint("CENTER", UIParent, "CENTER", 0, 100)
    end
    local capped = Fresh.NewPopupStack(function(i) return "FnPopup" .. i end, { "CENTER", "CENTER", 0, 100 }, 2)
    capped:Refresh()
    assert(Client.Point(FnPopup1) == "CENTER>CENTER -1280.0,100.0" and Client.Point(FnPopup2) == "CENTER>CENTER -1280.0,100.0"
        and Client.Point(FnPopup3) == "CENTER>CENTER 0.0,100.0" and select(3, capped:Count()) == 2, "max caps the scan")
    local odd = Fresh.NewPopupStack(function(i)
        if i == 2 then return 42 end
        return "FnPopup" .. i
    end, { "CENTER", "CENTER", 0, 100 })
    odd:Refresh()
    assert(select(3, odd:Count()) == 1, "a name that is not a string ends the scan")
    local broken = Fresh.NewPopupStack(function() error("boom") end)
    broken:Refresh()
    assert(select(3, broken:Count()) == 0, "a failing name function learns nothing")
    local allow = false
    Client.Frame("GatedPopup1", UIParent):SetPoint("TOP", UIParent, "TOP", 0, -135)
    local gated = Fresh.NewPopupStack("GatedPopup", { "TOP", "TOP", 0, -135, when = function() return allow end })
    gated:Refresh()
    assert(Client.Point(GatedPopup1) == "TOP>TOP 0.0,-135.0", "NewPopupStack forwards spot.when (blocked)")
    allow = true
    gated:Refresh()
    assert(Client.Point(GatedPopup1) == "TOP>TOP -1280.0,-135.0", "NewPopupStack forwards spot.when (allowed)")
end

-- NewPairFitter: frames with exactly two anchors on UIParent.
do
    local _, Fresh = Load()
    local function strip(name, options)
        local f = Client.Frame(name, UIParent, options)
        f:SetPoint("TOP", UIParent, "TOP", 0, 0)
        f:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 0)
        return f
    end
    local STRIP = { { "TOP", "TOP", 0, 0 }, { "BOTTOM", "BOTTOM", 0, 0 } }
    local owner = {}
    local s = strip("PairStrip")
    local inset = Client.Frame("PairInset", UIParent)
    inset:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 20, -30)
    inset:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -20, 30)
    local swapped = Client.Frame("PairSwapped", UIParent)
    swapped:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 0)
    swapped:SetPoint("TOP", UIParent, "TOP", 0, 0)
    local elsewhere = Client.Frame("PairElsewhere", UIParent)
    elsewhere:SetPoint("TOP", UIParent, "TOP", 0, 0)
    elsewhere:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 50)
    local single = Client.Frame("PairSingle", UIParent)
    single:SetPoint("TOP", UIParent, "TOP", 0, 0)
    local other = Client.Frame("PairOther", UIParent)
    local hanging = Client.Frame("PairHanging", UIParent)
    hanging:SetPoint("TOP", other, "TOP", 0, 0)
    hanging:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 0)
    local scaled = strip("PairScaled", { scale = 2 })
    local guarded = strip("PairGuarded", { protected = true })
    local refit = strip("PairRefit")
    local spots = {
        PairStrip = { STRIP[1], STRIP[2] },
        PairInset = { { "TOPLEFT", "TOPLEFT", 20, -30 }, { "BOTTOMRIGHT", "BOTTOMRIGHT", -20, 30 } },
        PairSwapped = { STRIP[1], STRIP[2] },
        PairElsewhere = { STRIP[1], STRIP[2] },
        PairSingle = { STRIP[1], STRIP[2] },
        PairHanging = { STRIP[1], STRIP[2] },
        PairScaled = { STRIP[1], STRIP[2] },
        PairGuarded = { STRIP[1], STRIP[2] },
        PairRefit = { STRIP[1], STRIP[2], refit = true },
        ["Unnamed strip"] = { STRIP[1], STRIP[2], get = function() return owner.strip end },
        PairMissing = { STRIP[1], STRIP[2] },
    }
    local pair = Fresh.NewPairFitter(spots)
    local LEFT_STRIP = "TOP>TOP -1280.0,0.0 | BOTTOM>BOTTOM -1280.0,0.0"
    Client.combat = true
    pair:Refresh()
    assert(Client.Point(s) == LEFT_STRIP, "a full-height strip moves to the game rectangle: " .. Client.Point(s))
    assert(Client.Point(inset) == "TOPLEFT>TOPLEFT 20.0,-30.0 | BOTTOMRIGHT>BOTTOMRIGHT -2580.0,30.0",
        "each anchor moves by its own point's shift: " .. Client.Point(inset))
    assert(Client.Point(swapped) == LEFT_STRIP, "the two points may be in either order: " .. Client.Point(swapped))
    assert(Client.Point(elsewhere) == "TOP>TOP 0.0,0.0 | BOTTOM>BOTTOM 0.0,50.0"
        and Client.Point(single) == "TOP>TOP 0.0,0.0"
        and Client.Point(hanging) == "TOP>TOP@PairOther 0.0,0.0 | BOTTOM>BOTTOM 0.0,0.0",
        "other anchors, one anchor, or an anchor on another frame are left alone")
    assert(Client.Point(scaled) == "TOP>TOP -640.0,0.0 | BOTTOM>BOTTOM -640.0,0.0", "offsets in the frame's own scale")
    assert(Client.Point(guarded) == "TOP>TOP 0.0,0.0 | BOTTOM>BOTTOM 0.0,0.0" and #(guarded.hooks.OnShow or {}) == 0
        and rawget(guarded, "SetPoint") == nil, "a protected frame waits out combat and is never hooked")
    assert(pair.moves == 5 and #s.hooks.OnShow == 1, "five moves, one OnShow hook each, got " .. pair.moves)
    local moved, seen, total = pair:Count()
    assert(moved == 5 and seen == 9 and total == 11, string.format("Count must be 5, 9, 11, got %d, %d, %d", moved, seen, total))
    Client.combat = false
    pair:Refresh()
    assert(Client.Point(guarded) == LEFT_STRIP and pair.moves == 6, "the protected frame moves once combat ends")
    pair:Refresh()
    assert(pair.moves == 6 and #s.hooks.OnShow == 1, "a second Refresh changes and hooks nothing")

    refit:ClearAllPoints()
    refit:SetPoint("TOP", UIParent, "TOP", 0, 0)
    assert(Client.Point(refit) == "TOP>TOP 0.0,0.0" and pair.refits == 0, "a half-written pair is not fitted")
    refit:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 0)
    assert(Client.Point(refit) == LEFT_STRIP and pair.refits == 1 and pair.moves == 7,
        "the second SetPoint is fitted at once, without recursion: " .. Client.Point(refit))

    owner.strip = Client.Frame(nil, UIParent)
    owner.strip:SetPoint("TOP", UIParent, "TOP", 0, 0)
    owner.strip:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 0)
    pair:Refresh()
    assert(Client.Point(owner.strip) == LEFT_STRIP and pair:Holds("Unnamed strip") == true, "a frame from get is fitted")

    Client.rect = { 2560, 0, 5120, 1440 }
    pair:Refresh()
    assert(Client.Point(s) == "TOP>TOP 1280.0,0.0 | BOTTOM>BOTTOM 1280.0,0.0", "the strip follows the layout: " .. Client.Point(s))
    assert(Client.Point(inset) == "TOPLEFT>TOPLEFT 2580.0,-30.0 | BOTTOMRIGHT>BOTTOMRIGHT -20.0,30.0",
        "the inset follows the layout: " .. Client.Point(inset))
    s:ClearAllPoints()
    s:SetPoint("CENTER", UIParent, "CENTER", 100, 100)
    assert(pair:Holds("PairStrip") == false, "a dragged frame is no longer held")
    assert(Fresh.Describe("P", pair) == "P=6/11", "Describe works on a pair fitter: " .. Fresh.Describe("P", pair))

    Client.spanned = false
    pair:Refresh()
    assert(Client.Point(inset) == "TOPLEFT>TOPLEFT 20.0,-30.0 | BOTTOMRIGHT>BOTTOMRIGHT -20.0,30.0"
        and Client.Point(swapped) == "TOP>TOP 0.0,0.0 | BOTTOM>BOTTOM 0.0,0.0" and pair:Count() == 0,
        "unspanned, the defaults are written back and the frames forgotten")
    assert(Client.Point(s) == "CENTER>CENTER 100.0,100.0", "and the dragged frame stays where it is")
    assert(pair:Fit("PairMissing") == false and pair:Fit("Nowhere") == false, "a missing frame or spot does not fit")
    local nanScale = strip("PairNaN")
    nanScale.GetEffectiveScale = function() return 0 / 0 end
    local nanPair = Fresh.NewPairFitter({ PairNaN = { STRIP[1], STRIP[2] } })
    nanPair:Refresh()
    assert(Client.Point(nanScale) == "TOP>TOP 0.0,0.0 | BOTTOM>BOTTOM 0.0,0.0" and nanPair.moves == 0,
        "a NaN effective scale is ignored safely")
    Client.spanned = true
    Client.rect = { 0, 0, 2560, 1440 }
end

-- saved.matches: an addon that saves something other than the anchor offsets.
do
    local _, Fresh = Load()
    local db, writes, mode = {}, 0, nil
    local window = Client.Frame("MatchWindow", UIParent)
    window:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
    local fitter = Fresh.NewAnchorFitter({
        MatchWindow = { "CENTER", "CENTER", 0, 80, saved = {
            matches = function(frame)
                if mode == "error" then error("boom") end
                if mode == "one" then return 1 end
                return frame == window and db.left == frame:GetLeft() and db.top == frame:GetTop()
            end,
            read = function() error("read must not run while matches is there") end,
            write = function(x, y, frame) writes = writes + 1; db = { x = x, y = y } end,
        } },
    })
    assert(fitter:KeepSaved("MatchWindow") == false, "nothing is kept before the fitter holds it")
    fitter:Refresh()
    assert(writes == 0, "a save that does not match the frame is never written")
    window.left, window.top = -1500, 900
    db = { left = -1500, top = 900 }   -- the addon saves the frame's corner on mouse-up
    fitter:Refresh()
    assert(writes == 1 and db.x == 0 and db.y == 80 and fitter.saves == 1, "a matching save gets the default back")
    fitter:Refresh()
    assert(writes == 1, "a save already rewritten no longer matches")
    db = { left = -1500, top = 900 }
    mode = "error"
    assert(fitter:KeepSaved("MatchWindow") == false, "matches erroring writes nothing")
    mode = "one"
    assert(fitter:KeepSaved("MatchWindow") == false and writes == 1, "matches must return literal true")
    mode = nil
    window:ClearAllPoints()
    window:SetPoint("CENTER", UIParent, "CENTER", -900, 300)
    fitter:Refresh()
    assert(writes == 1 and fitter:KeepSaved("MatchWindow") == false, "a dragged window's save is never touched")

    local plain = Client.Frame("ReadWindow", UIParent)
    plain:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    local saved = { x = -1280, y = 0 }
    local reads = Fresh.NewAnchorFitter({
        ReadWindow = { "CENTER", "CENTER", 0, 0, saved = { matches = "not a function",
            read = function() return saved.x, saved.y end,
            write = function(x, y) saved.x, saved.y = x, y end } },
    })
    reads:Refresh()
    assert(saved.x == 0 and reads.saves == 1, "without a matches function, read works as before")
end

print("PASS: shared default-anchor helper, holder, registration and inert load")
