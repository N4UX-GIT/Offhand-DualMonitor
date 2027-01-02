-- Bridges/ForeverLevelingBiS/Bridge.lua: inert loads, the main window, wish list and What's new
-- window moved from their default spots onto the game rectangle (scaled defaults included),
-- saved and dragged windows left alone, and the game on the right half; the tooltip editor and
-- its dim layer on the game rectangle, and the wish toast refitted as the addon re-anchors it on
-- every frame (popping in at a smaller scale, holding, fading up).
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/ForeverLevelingBiS/Bridge.lua"
local ID = "ForeverLevelingBiS"
local FOLDER = "ForeverLevelingBiS"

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

-- UI.lua Create: the Scale setting first, then TOP -> UIParent TOP 0, -120 / scale.
local function MainWindow(scale)
    local f = Client.Frame("ForeverLevelingBiSFrame", UIParent)
    f:SetScale(scale or 1)
    f:SetPoint("TOP", UIParent, "TOP", 0, -120 / f:GetScale())
    return f
end

-- WishList.lua Place without a saved position: TOPRIGHT -90 / k, -330 / k with k its own scale.
local function WishList(scale)
    local f = Client.Frame("ForeverLevelingBiSWishList", UIParent)
    f:SetScale(scale or 1)
    local k = f:GetScale()
    f:ClearAllPoints()
    f:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -90 / k, -330 / k)
    return f
end

local function WhatsNew()                            -- WhatsNew.lua
    local f = Client.Frame("ForeverLevelingBiSWhatsNew", UIParent)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
    return f
end

-- TooltipEditor.lua Create: the dim layer fills UIParent, the editor hangs from UIParent's top.
local function TooltipEditor()
    local dim = Client.Frame(nil, UIParent, { shown = false })
    dim:SetAllPoints(UIParent)
    local f = Client.Frame("ForeverLevelingBiSTooltipEditor", UIParent, { shown = false })
    f:SetPoint("TOP", UIParent, "TOP", 0, -110)
    f.dim = dim
    return f, dim
end

-- WishToast.lua Create and Step (TOP = 150, IN = 0.4, OUT = 0.6, FROM_SCALE = 0.7, RISE = 16):
-- the scale first, then TOP 0,(rise - TOP) / scale. Step here takes the age directly.
local function WishToast()
    local f = Client.Frame("ForeverLevelingBiSWishToast", UIParent, { kind = "Button", shown = false })
    f:SetPoint("TOP", UIParent, "TOP", 0, -150)
    return f
end
local function Step(f, age)
    f.age = age
    local scale, rise = 1, 0
    if age < 0.4 then
        scale = 0.7
    elseif age >= f.till then
        rise = 16 * (age - f.till) / 0.6
    end
    f:SetScale(scale)
    f:SetPoint("TOP", UIParent, "TOP", 0, (rise - 150) / scale)
end

local DIM_LEFT = "BOTTOMLEFT>BOTTOMLEFT 0.0,0.0 | TOPRIGHT>BOTTOMLEFT 2560.0,1440.0"
local DIM_RIGHT = "BOTTOMLEFT>BOTTOMLEFT 2560.0,0.0 | TOPRIGHT>BOTTOMLEFT 5120.0,1440.0"
local FILL = "TOPLEFT>TOPLEFT 0.0,0.0 | BOTTOMRIGHT>BOTTOMRIGHT 0.0,0.0"

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Forever Leveling BiS is not loaded
Inert(nil, "without Forever Leveling BiS")

-- 3. Inert on a non-Forever client
Inert({ loaded = { [FOLDER] = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active: every window moves from its default spot to the game rectangle (left half)
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
local main, wish, news = MainWindow(), WishList(), WhatsNew()
Client.Load(PATH)
assert(Listed(), "the bridge must register when Forever Leveling BiS is loaded on Forever")
Client.Tick()
Expect(main, "TOP>TOP -1280.0,-120.0", "the main window must move to the game monitor")
Expect(wish, "TOPRIGHT>TOPRIGHT -2650.0,-330.0", "the wish list must move to the game monitor's top right")
Expect(news, "CENTER>CENTER -1280.0,80.0", "the What's new window must move to the game monitor")
Diag("ForeverLevelingBiSAnchors=3/5", "diagnostics must count three moved windows")

-- 7. The game on the right half: the moved windows follow
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(main, "TOP>TOP 1280.0,-120.0", "the main window must follow the game to the right half")
Expect(news, "CENTER>CENTER 1280.0,80.0", "the What's new window must follow the game to the right half")
Expect(wish, "TOPRIGHT>TOPRIGHT -90.0,-330.0", "on the right half the wish list is back at the screen's top right")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()

-- 6. A dragged window is left alone; unspanned puts moved windows back
main:ClearAllPoints()
main:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 500, 1300)   -- OnDragStop: TOPLEFT from GetLeft/GetTop
Client.Tick()
Expect(main, "TOPLEFT>BOTTOMLEFT 500.0,1300.0", "a dragged window must be left alone")
Client.spanned = false
Client.Tick()
Expect(wish, "TOPRIGHT>TOPRIGHT -90.0,-330.0", "unspanned, the wish list must go back to its default")
Expect(news, "CENTER>CENTER 0.0,80.0", "unspanned, the What's new window must go back to its default")
Expect(main, "TOPLEFT>BOTTOMLEFT 500.0,1300.0", "unspanned, a dragged window must stay where the player put it")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 5. A window created after the bridge loaded is picked up by the next tick
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
Client.Load(PATH)
local late = WhatsNew()
Client.Tick()
Expect(late, "CENTER>CENTER -1280.0,80.0", "a window created later must be moved by the next tick")

-- 8. Scaled defaults: the offsets are divided by the frame's own scale, as the addon does
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
local small, bigWish = MainWindow(0.8), WishList(1.25)
Client.Load(PATH)
Client.Tick()
Expect(small, "TOP>TOP -1600.0,-150.0", "a main window at scale 0.8 must still be found at its default and moved")
Expect(bigWish, "TOPRIGHT>TOPRIGHT -2120.0,-264.0", "a wish list at scale 1.25 must still be found at its default and moved")
-- UI.ResetPosition puts the window back at the default after a drag
small:ClearAllPoints()
small:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 10, 900)
Client.Tick()
Expect(small, "TOPLEFT>BOTTOMLEFT 10.0,900.0", "a dragged scaled window must be left alone")
small:ClearAllPoints()
small:SetPoint("TOP", UIParent, "TOP", 0, -120 / small:GetScale())
Client.Tick()
Expect(small, "TOP>TOP -1600.0,-150.0", "a window reset to its default must be moved again")
-- A saved wish list position (WishList.lua SavePosition) is not the default
local saved = WishList(1)
saved:ClearAllPoints()
saved:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 300, -200)
Client.Tick()
Expect(saved, "TOPLEFT>TOPLEFT 300.0,-200.0", "a saved wish list position must be left alone")

-- 7. The game on the right half from the start
Client.Reset({ loaded = { [FOLDER] = true }, rect = { 2560, 0, 5120, 1440 } })
Client.LoadOffhand()
local rightMain, rightNews = MainWindow(), WhatsNew()
Client.Load(PATH)
Client.Tick()
Expect(rightMain, "TOP>TOP 1280.0,-120.0", "right half: the main window must move to the game monitor")
Expect(rightNews, "CENTER>CENTER 1280.0,80.0", "right half: the What's new window must move to the game monitor")

-- 9. Diagnostics and errors
Diag("ForeverLevelingBiSAnchors=2/5", "diagnostics must count two moved windows")
Diag("ForeverLevelingBiSTooltipDim=- ", "no tooltip editor means no dim layer")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 10. The tooltip editor and its dim layer, made on first use after the bridge loaded
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
Client.Load(PATH)
local editor, dim = TooltipEditor()
Client.Tick()
Expect(editor, "TOP>TOP -1280.0,-110.0", "the tooltip editor must move to the game monitor")
Expect(dim, DIM_LEFT, "the dim layer must fill the game rectangle")
Diag("ForeverLevelingBiSTooltipDim=game", "diagnostics must show the dim layer on the game")
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(editor, "TOP>TOP 1280.0,-110.0", "the tooltip editor must follow the game to the right half")
Expect(dim, DIM_RIGHT, "the dim layer must follow the game to the right half")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()
editor:ClearAllPoints()
editor:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 400, 1200)   -- OnDragStop: TOPLEFT from GetLeft/GetTop
Client.Tick()
Expect(editor, "TOPLEFT>BOTTOMLEFT 400.0,1200.0", "a dragged tooltip editor must be left alone")
Client.spanned = false
Client.Tick()
Expect(dim, FILL, "unspanned, the dim layer must fill UIParent again")
Expect(editor, "TOPLEFT>BOTTOMLEFT 400.0,1200.0", "unspanned, a dragged tooltip editor must stay")
Client.spanned = true
Client.Tick()
Expect(dim, DIM_LEFT, "spanned again, the dim layer must go back to the game rectangle")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 11. The wish toast: moved at creation, then refitted after each of the addon's SetPoints
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
Client.Load(PATH)
local toast = WishToast()
Client.Tick()
Expect(toast, "TOP>TOP -1280.0,-150.0", "the hidden toast must move to the game monitor")
toast.age, toast.till = 0, 5                                     -- WishToast.lua Present
toast:Show()
Step(toast, 0)
Expect(toast, "TOP>TOP -1828.6,-214.3", "popping in at scale 0.7 the toast must stay on the game monitor, in its own units")
Step(toast, 1)
Expect(toast, "TOP>TOP -1280.0,-150.0", "holding at scale 1 the toast must stay on the game monitor")
Step(toast, 5.3)
Expect(toast, "TOP>TOP -1280.0,-142.0", "fading up the toast must stay on the game monitor")
toast:Hide()
toast.age, toast.till = 0, 3
toast:Show()
Step(toast, 0.1)
Expect(toast, "TOP>TOP -1828.6,-214.3", "the next toast must pop in on the game monitor")
Client.rect = { 2560, 0, 5120, 1440 }
Step(toast, 2)
Expect(toast, "TOP>TOP 1280.0,-150.0", "after a layout change the next step must land on the right half")
Client.spanned = false
Step(toast, 2.5)
Expect(toast, "TOP>TOP 0.0,-150.0", "unspanned, the toast must stay at the addon's own spot")
Client.spanned = true
toast:ClearAllPoints()
toast:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 100, 100)
Client.Tick()
Expect(toast, "TOPLEFT>BOTTOMLEFT 100.0,100.0", "a toast somewhere else must be left alone")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: Forever Leveling BiS bridge")
