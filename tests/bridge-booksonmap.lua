-- Bridges/BooksOnMap/Bridge.lua: inert loads, the toast, the route card, the guide card and the
-- four windows moved from their default spots onto the game rectangle, a late first-run intro, frame.home kept with the fitter (a
-- home taken at the fitter's spot, at the default, mid-tween, after a geometry change) and put
-- back when unspanned, a dragged home and a saved route card left alone, homes absent or
-- malformed, right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/BooksOnMap/Bridge.lua"
local ID = "BooksOnMap"
local FOLDER = "Books_on_map_Forever"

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

local function Home(f, x, y, message)
    local h = f.home
    assert(type(h) == "table" and h[4] == x and h[5] == y,
        string.format("%s: expected home %s,%s, got %s", message, tostring(x), tostring(y),
            type(h) == "table" and (tostring(h[4]) .. "," .. tostring(h[5])) or tostring(h)))
end

-- Core/Skin.lua S.AnimateOpen: home taken from the first anchor, then a tween towards it. Step
-- stands for one tween frame (v from 0 to 1); Finish for its last.
local function AnimateOpen(f, dx, dy)
    local p, rel, rp, x, y = f:GetPoint(1)
    if not p then return end
    f.home = f.home or { p, rel, rp, x, y }
    f.tween = { h = f.home, dx = dx or 0, dy = dy or -12 }
end

local function Step(f, v)
    local t = f.tween
    f:ClearAllPoints()
    f:SetPoint(t.h[1], t.h[2], t.h[3], t.h[4] + t.dx * (1 - v), t.h[5] + t.dy * (1 - v))
end

local function Finish(f)
    Step(f, 1)
    f.tween = nil
end

-- S.Window: the OnShow hook made with the frame, then the caller's anchor and Hide().
local function Window(name, point, x, y)
    local f = Client.Frame(name, UIParent)
    f:HookScript("OnShow", function(self) AnimateOpen(self) end)
    f:SetPoint(point, x or 0, y or 0)
    f:Hide()
    return f
end

-- modules/Toast.lua create (hidden), then play: Show() and S.AnimateOpen(f, 0, 14).
local function Toast()
    local f = Client.Frame("BooksOnMapForeverToast", UIParent, { kind = "Button" })
    f:SetPoint("TOP", 0, -150)
    f:Hide()
    return f
end

local function Play(f)
    f:Show()
    AnimateOpen(f, 0, 14)
end

-- Core/Skin.lua S.Draggable stop: the dragged anchor replaces home.
local function Drag(f, point, x, y)
    f.tween = nil
    f:ClearAllPoints()
    f:SetPoint(point, UIParent, point, x, y)
    local p, rel, rp, px, py = f:GetPoint(1)
    f.home = { p, rel, rp, px, py }
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Books on map is not loaded (the bridge id is not the folder)
Inert(nil, "without Books_on_map_Forever")
Inert({ loaded = { BooksOnMap = true } }, "with only the bridge id loaded")

-- 3. Inert on a non-Forever client
Inert({ loaded = { [FOLDER] = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active, game on the left half: CENTER and TOP delta -1280,0; hidden windows move, no home yet
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
local options = Window("BooksOnMapForeverOptions", "CENTER")
local whatsNew = Window("BooksOnMapForeverWhatsNew", "CENTER", 0, 40)
local route = Client.Frame("BooksOnMapForeverRoute", UIParent)
route:SetPoint("TOP", 0, -120)
Client.Load(PATH)
assert(Listed(), "the bridge must register when Books_on_map_Forever is loaded on Forever")
assert(Client.addon.Bridges:Get(ID).addons[1] == FOLDER, "the bridge must cover the addon folder")
Client.Tick()
Expect(options, "CENTER>CENTER -1280.0,0.0", "the main window must move to the game monitor")
Expect(whatsNew, "CENTER>CENTER -1280.0,40.0", "the what's new window must move to the game monitor")
Expect(route, "TOP>TOP -1280.0,-120.0", "the route card must move to the game monitor")
assert(options.home == nil, "the bridge must not make a home of its own")
Diag("BooksOnMapAnchors=3/7", "diagnostics must count three moved frames")
Diag("BooksOnMapHomes=0", "diagnostics must count no homes yet")

-- 5. First open: home is taken where the fitter holds it; a tick mid-tween changes nothing
options:Show()
Home(options, -1280, 0, "the first open takes the fitter's spot as home")
Step(options, 0.5)
Client.Tick()
Expect(options, "CENTER>CENTER -1280.0,-6.0", "the fitter must not move a window mid-tween")
Finish(options)
Client.Tick()
Expect(options, "CENTER>CENTER -1280.0,0.0", "the tween must end on the game monitor")
Diag("BooksOnMapHomes=1", "a home at the fitter's spot must be taken over")

-- 6. The game moves to the right half while the window rests: home follows, the next open ends there
options:Hide()
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(options, "CENTER>CENTER 1280.0,0.0", "the main window must follow the game to the right half")
Home(options, 1280, 0, "home must follow the fitter to the right half")
options:Show()
Step(options, 0.3)
Finish(options)
Expect(options, "CENTER>CENTER 1280.0,0.0", "the next open must end on the right half")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()
Home(options, -1280, 0, "home must follow the fitter back to the left half")

-- 7. The toast, created after load and shown in the same call, slides to the default once;
--    the next tick moves it and its home, and the next toast ends on the game monitor
local toast = Toast()
Play(toast)
Home(toast, 0, -150, "the first toast takes the default as home")
Step(toast, 0.2)
Finish(toast)
Expect(toast, "TOP>TOP 0.0,-150.0", "the first toast ends at the default")
Client.Tick()
Expect(toast, "TOP>TOP -1280.0,-150.0", "the toast must move to the game monitor after its first tween")
Home(toast, -1280, -150, "the toast's home at the default must follow the fitter")
toast:Hide()
Play(toast)
Step(toast, 0.5)
Client.Tick()
Finish(toast)
Expect(toast, "TOP>TOP -1280.0,-150.0", "the next toast must end on the game monitor")

-- 8. The game moves mid-tween: nothing then; once the tween ends, the frame and its home follow
toast:Hide()
Play(toast)
Step(toast, 0.4)
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Home(toast, -1280, -150, "home must not change mid-tween")
Finish(toast)
Client.Tick()
Expect(toast, "TOP>TOP 1280.0,-150.0", "the toast must follow the game once its tween ended")
Home(toast, 1280, -150, "the toast's home must follow once its tween ended")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()

-- 9. Unspanned: the frames go back and their homes get the default again
Client.spanned = false
Client.Tick()
Expect(options, "CENTER>CENTER 0.0,0.0", "unspanned, the main window must go back to its default")
Home(options, 0, 0, "unspanned, the main window's home must go back to the default")
Home(toast, 0, -150, "unspanned, the toast's home must go back to the default")
Expect(route, "TOP>TOP 0.0,-120.0", "unspanned, the route card must go back to its default")
Diag("BooksOnMapHomes=0", "unspanned, no home is held")
options:Hide()
options:Show()
Finish(options)
Expect(options, "CENTER>CENTER 0.0,0.0", "unspanned, the next open must end at the default")
Client.spanned = true
Client.Tick()
Home(options, -1280, 0, "spanned again, the home must follow the fitter")

-- 10. A dragged window: its home is the player's and is left alone, also unspanned
Drag(options, "CENTER", -600, 200)
Client.Tick()
Expect(options, "CENTER>CENTER -600.0,200.0", "a dragged window must be left alone")
Home(options, -600, 200, "a dragged home must not be touched")
options:Hide()
options:Show()
Finish(options)
Expect(options, "CENTER>CENTER -600.0,200.0", "a dragged window must open where the player put it")
Client.spanned = false
Client.Tick()
Home(options, -600, 200, "unspanned, a dragged home must not be touched")
Client.spanned = true
Client.Tick()
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 11. A route card restored from routePos is not touched; homes absent or malformed raise nothing
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
route = Client.Frame("BooksOnMapForeverRoute", UIParent)
route:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 300, 900)
local welcome = Window("BooksOnMapForeverWelcome", "CENTER")
Client.Load(PATH)
Client.Tick()
Expect(route, "TOPLEFT>BOTTOMLEFT 300.0,900.0", "a saved route card spot must be left alone")
Expect(welcome, "CENTER>CENTER -1280.0,0.0", "the welcome window must move to the game monitor")
welcome.home = "not a table"
Client.Tick()
welcome.home = { "CENTER", UIParent, "CENTER", "x", 0 }
Client.Tick()
Expect(welcome, "CENTER>CENTER -1280.0,0.0", "a malformed home must not disturb the window")
assert(welcome.home[4] == "x", "a malformed home must not be touched")
Diag("BooksOnMapAnchors=1/7", "diagnostics must count one moved frame")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 3.0.0 lazily creates its curtain, then writes CENTER again on every
-- closing animation step, even after its options window has been fitted.
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
local intro
SlashCmdList.BOOKSONMAP = function()
    intro = intro or Client.Frame("BooksOnMapForeverIntro", UIParent)
    intro:ClearAllPoints()
    intro:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    intro:Show()
end
Client.Load(PATH)
SlashCmdList.BOOKSONMAP("intro")
Expect(intro, "CENTER>CENTER -1280.0,0.0", "first command must fit before the next poll")
for i = 1, 12 do
    intro:ClearAllPoints()
    intro:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    Expect(intro, "CENTER>CENTER -1280.0,0.0", "the closing curtain must follow Mainhand")
end
intro:Hide()
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
SlashCmdList.BOOKSONMAP("intro")
Expect(intro, "CENTER>CENTER 1280.0,0.0", "replay on right Mainhand")
Client.spanned = false
Client.Tick()
Expect(intro, "CENTER>CENTER 0.0,0.0", "no residual offset")
Client.spanned = true
intro:ClearAllPoints()
intro:SetPoint("CENTER", UIParent, "CENTER", 32, -20)
Client.Tick()
Expect(intro, "CENTER>CENTER 32.0,-20.0", "a different placement belongs to the provider")
assert(next(Client.Errors()) == nil)


-- The first library open creates, shows and starts animating in one call.
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
SlashCmdList.BOOKSONMAP = function()
    options = Window("BooksOnMapForeverOptions", "CENTER")
    options:Show()
end
Client.Load(PATH)
SlashCmdList.BOOKSONMAP()
Home(options, -1280, 0, "first slash must update the running animation before a tick")
Finish(options)
Expect(options, "CENTER>CENTER -1280.0,0.0", "animation stays on Mainhand")
assert(next(Client.Errors()) == nil)

-- modules/Exploration.lua createGuide (hidden; TOP 0,-230 unless explorePos) and startGuide:
-- Show(), then S.AnimateOpen(guideFrame, 0, 10).
local function Guide(pos)
    local f = Client.Frame("BooksOnMapForeverExploreGuide", UIParent)
    if pos then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else f:SetPoint("TOP", 0, -230) end
    f:Hide()
    return f
end

local function StartGuide(f)
    f:Show()
    AnimateOpen(f, 0, 10)
end

-- The guide card opened with /bom explore guide is built, shown and animated in the slash handler:
-- fitted with its home before the first draw. modules/Options.lua confirm: an S.Window at CENTER 0,60.
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
local guide
SlashCmdList.BOOKSONMAP = function()
    guide = guide or Guide()
    StartGuide(guide)
end
Client.Load(PATH)
SlashCmdList.BOOKSONMAP("explore guide")
Expect(guide, "TOP>TOP -1280.0,-230.0", "the guide card opened by slash must move to the game monitor")
Home(guide, -1280, -230, "the guide card's home must follow the fitter before the first draw")
Finish(guide)
Expect(guide, "TOP>TOP -1280.0,-230.0", "the guide card's tween must end on the game monitor")
local confirm = Window("BooksOnMapForeverConfirm", "CENTER", 0, 60)
Client.Tick()
Expect(confirm, "CENTER>CENTER -1280.0,60.0", "the confirmation window must move to the game monitor")
confirm:Show()
Home(confirm, -1280, 60, "the confirmation window's first open takes the fitter's spot as home")
Finish(confirm)
Expect(confirm, "CENTER>CENTER -1280.0,60.0", "the confirmation window must open on the game monitor")
Diag("BooksOnMapAnchors=2/7", "diagnostics must count the guide card and the confirmation window")
guide:Hide()
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Home(guide, 1280, -230, "the guide card's home must follow the game to the right half")
Client.spanned = false
Client.Tick()
Expect(guide, "TOP>TOP 0.0,-230.0", "unspanned, the guide card must go back to its default")
Home(guide, 0, -230, "unspanned, the guide card's home must go back to the default")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- A guide card restored from explorePos is left alone
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
guide = Guide({ "TOPLEFT", "TOPLEFT", 400, -300 })
Client.Load(PATH)
StartGuide(guide)
Client.Tick()
Finish(guide)
Expect(guide, "TOPLEFT>TOPLEFT 400.0,-300.0", "a guide card restored from explorePos must be left alone")
Home(guide, 400, -300, "a guide card's saved home must not be touched")

-- A first-run intro held back past 10 seconds (combat, a new character's cinematic:
-- modules/Intro.lua StartIntro) is still hooked in the frame it is created.
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
BooksOnMapForeverDB = { introPending = true }
Client.Load(PATH)
local watcher
local f = EnumerateFrames()
while f do
    if f.name == nil and f:GetScript("OnUpdate") then watcher = f end
    f = EnumerateFrames(f)
end
assert(watcher, "a pending first run must start the discovery watcher")
watcher:GetScript("OnUpdate")(watcher, 30)
assert(watcher:GetScript("OnUpdate"), "the watcher must keep running while the intro is pending")
intro = Client.Frame("BooksOnMapForeverIntro", UIParent)
watcher:GetScript("OnUpdate")(watcher, 0.02)
assert(watcher:GetScript("OnUpdate") == nil, "the watcher must stop once the intro exists")
intro:ClearAllPoints()
intro:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
Expect(intro, "CENTER>CENTER -1280.0,0.0", "the late intro must be fitted as the addon anchors it")
BooksOnMapForeverDB = nil
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: BooksOnMap bridge (inert loads, frames fit, homes kept and put back, mid-tween, dragged, saved route card, malformed home, unspanned, right half)")
