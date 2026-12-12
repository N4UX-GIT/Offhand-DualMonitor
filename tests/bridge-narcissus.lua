-- Bridges/Narcissus/Bridge.lua: inert loads; the dialogs and corner widgets moved from their default
-- spots onto the game rectangle (left half, right half), the toolbar's tucked-away y followed, refit
-- spots refitted at once, the generic taint alert found through its mixin, a popup made late, a
-- dragged window, unspanned; the vignette and capture backdrop fitted to the game rectangle; the
-- guide strip re-centred (both layouts, a stacked span, after Narcissus sizes it again, in combat,
-- unspanned, never re-entered), the fill shape left alone, and every Narcissus global absent.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/Narcissus/Bridge.lua"
local ID = "Narcissus"
local LOADED = { loaded = { Narcissus = true } }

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

-- WorldFrame:GetSize() as Narcissus reads it, and how often its sizing function ran.
local world = { 5120, 1440 }
local sizings = 0

-- Main.lua Narci_GuideLineFrame_OnSizing, as written (WorldFrame read from world).
local function DefineSizing()
    function Narci_GuideLineFrame_OnSizing(self, offset)
        sizings = sizings + 1
        local W
        local W0, H = world[1], world[2]
        if (W0 and H) and H ~= 0 then
            local ratio = math.floor(W0 / H * 100 + 0.5) / 100
            if ratio == 1.78 then return end
            self:ClearAllPoints()
            self:SetPoint("TOP", UIParent, "TOP", 0, 0)
            self:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 0)
            offset = offset or 0
            W = math.min(H / 9 * 16, W0)
            W = math.floor(W + 0.5)
            self:SetWidth(W - offset)
        else
            W = self:GetWidth()
        end
        local C = W * 0.618
        self.VirtualLineRight:SetPoint("RIGHT", C - W + 32, 0)
    end
end

-- Narcissus.xml: parentless, TOPLEFT/BOTTOMRIGHT on UIParent, then OnLoad runs the sizing function.
local function Guide()
    local f = Client.Frame("Narci_GuideLineFrame", nil)
    f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
    f:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", 0, 0)
    f:SetWidth(world[1])
    f.VirtualLineRight = Client.Frame("Narci_VirtualLineRight", f)
    f.VirtualLineRight:SetPoint("RIGHT", -496, 0)
    Narci_GuideLineFrame_OnSizing(f)
    return f
end

local function Dialog(name, point, x, y)
    local f = Client.Frame(name, nil, { shown = false })
    f:SetPoint(point, UIParent, point, x, y)
    return f
end

-- Modules/ScreenshotTool/Toolbar.lua: SetPoint("BOTTOMLEFT", 0, 0 or -80), no ClearAllPoints.
local function Toolbar()
    local f = Client.Frame("NarciScreenshotToolbar", nil, { shown = false })
    f:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, 0)
    function f:FadeIn() self:SetPoint("BOTTOMLEFT", 0, 0) end
    function f:FadeOut() self:SetPoint("BOTTOMLEFT", 0, -80) end
    return f
end

-- TaintPopup.lua / AddOnError.lua ShowFrame, with StaticPopup1 hidden.
local function TopShow(self)
    self:ClearAllPoints()
    self:SetPoint("TOP", UIParent, "TOP", 0, -135)
    self:Show()
end

local function TaintMixin()
    NarciGenericTaintAlertFrameMixin = { ShowFrame = function(self) TopShow(self) end }
end

-- CreateFrame("Frame", nil, UIParent, "NarciGenericTaintAlertFrameTemplate"): the mixin is copied
-- into the frame as it is made.
local function TaintAlert()
    local f = Client.Frame(nil, UIParent, { shown = false })
    for key, value in pairs(NarciGenericTaintAlertFrameMixin) do f[key] = value end
    return f
end

-- Parentless frames that fill the window (setAllPoints="true").
local function Layer(name)
    local f = Client.Frame(name, nil, { shown = false })
    f:SetAllPoints(UIParent)
    return f
end

local FILL = "TOPLEFT>TOPLEFT 0.0,0.0 | BOTTOMRIGHT>BOTTOMRIGHT 0.0,0.0"
local LEFT_HALF = "BOTTOMLEFT>BOTTOMLEFT 0.0,0.0 | TOPRIGHT>BOTTOMLEFT 2560.0,1440.0"
local RIGHT_HALF = "BOTTOMLEFT>BOTTOMLEFT 2560.0,0.0 | TOPRIGHT>BOTTOMLEFT 5120.0,1440.0"
local STRIP = "TOP>TOP 0.0,0.0 | BOTTOM>BOTTOM 0.0,0.0"

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Narcissus is not loaded
Inert(nil, "without Narcissus")

-- 3. Inert on a non-Forever client
Inert({ loaded = { Narcissus = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active, game on the left half of a 5120x1440 span
Client.Reset(LOADED)
Client.LoadOffhand()
world, sizings = { 5120, 1440 }, 0
DefineSizing()
local guide = Guide()
Expect(guide, STRIP, "Narcissus makes a 16:9 strip on UIParent's centre on a span")
assert(guide:GetWidth() == 2560, "Narcissus gives the strip a 16:9 width")
local exit = Dialog("Narci_ExitConfirmationDialog", "CENTER", 0, 15)
local alert = Dialog("Narci_MsgAlertContainer", "BOTTOMLEFT", 0, 0)
local toolbar = Toolbar()
local dressing = Dialog("NarciDressingRoomTaintAlertFrame", "TOP", 0, -135)
dressing.ShowFrame = TopShow
local showcase = Dialog("NarciOutfitShowcase", "CENTER", 0, 0)
local lighting = Dialog("NarciPhotoModeLightingPresetFrame", "CENTER", 0, 0)
local vignette = Layer("Narci_Vignette")
local backdrop = Layer("Narci_FullScreenAlphaChannel")
TaintMixin()
Client.Load(PATH)
assert(Listed(), "the bridge must register when Narcissus is loaded on Forever")
Client.Tick()
Expect(guide, "TOP>TOP -1280.0,0.0 | BOTTOM>BOTTOM -1280.0,0.0", "the strip must be centred on the game rectangle")
assert(guide:GetWidth() == 2560, "the strip must keep the width Narcissus gave it")
Expect(guide.VirtualLineRight, "RIGHT>RIGHT@Narci_GuideLineFrame -945.9,0.0", "the right line stays where Narcissus put it")
Expect(exit, "CENTER>CENTER -1280.0,15.0", "the exit dialog must move to the game monitor")
Expect(alert, "BOTTOMLEFT>BOTTOMLEFT 0.0,0.0", "the alert corner is already the game rectangle's")
Expect(toolbar, "BOTTOMLEFT>BOTTOMLEFT 0.0,0.0", "the toolbar corner is already the game rectangle's")
Expect(dressing, "TOP>TOP -1280.0,-135.0", "the dressing room taint alert must move to the game monitor")
Expect(showcase, "CENTER>CENTER -1280.0,0.0", "the showcase must move to the game monitor")
Expect(lighting, "CENTER>CENTER -1280.0,0.0", "the lighting presets must move to the game monitor")
Expect(vignette, LEFT_HALF, "the vignette must fill the game rectangle")
Expect(backdrop, LEFT_HALF, "the capture backdrop must fill the game rectangle")
Diag("NarcissusAnchors=4/7", "diagnostics must count four moved frames of seven")
Diag("NarcissusAlphaChannel=game NarcissusVignette=game NarcissusFills=2", "diagnostics must show both layers fitted")
Diag("NarcissusGuide=game/1", "diagnostics must show the strip fitted once")

-- 5. Narcissus sizes the strip again (PLAYER_ENTERING_WORLD, Baseline Offset slider): refitted at
-- once by the post-hook, with the new width; the bridge itself never calls the sizing function.
assert(sizings == 1, "the bridge must not call Narcissus's sizing function")
Narci_GuideLineFrame_OnSizing(guide, -100)
assert(sizings == 2, "one sizing call must run the sizing function once")
Expect(guide, "TOP>TOP -1280.0,0.0 | BOTTOM>BOTTOM -1280.0,0.0", "the strip must be refitted right after Narcissus sizes it")
assert(guide:GetWidth() == 2660, "the strip must keep the width Narcissus just gave it")
Diag("NarcissusGuide=game/2", "the refit after sizing is one more fit")
Client.Tick()
Diag("NarcissusGuide=game/2", "a tick with the strip in place writes nothing")
assert(sizings == 2, "a tick must not call Narcissus's sizing function")
-- A 16:9 WorldFrame (the game rectangle after Offhand's layout): Narcissus returns early, strip kept.
world = { 2560, 1440 }
Narci_GuideLineFrame_OnSizing(guide)
Expect(guide, "TOP>TOP -1280.0,0.0 | BOTTOM>BOTTOM -1280.0,0.0", "an early return leaves the fitted strip")
world = { 5120, 1440 }

-- 6. The game on the right half
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(guide, "TOP>TOP 1280.0,0.0 | BOTTOM>BOTTOM 1280.0,0.0", "the strip must follow the game to the right half")
Expect(exit, "CENTER>CENTER 1280.0,15.0", "the exit dialog must follow the game to the right half")
Expect(alert, "BOTTOMLEFT>BOTTOMLEFT 2560.0,0.0", "the alert must move to the game rectangle's corner")
Expect(toolbar, "BOTTOMLEFT>BOTTOMLEFT 2560.0,0.0", "the toolbar must move to the game rectangle's corner")
Expect(vignette, RIGHT_HALF, "the vignette must follow the game to the right half")
Expect(backdrop, RIGHT_HALF, "the capture backdrop must follow the game to the right half")

-- 7. Refit spots: Narcissus re-anchors and the fitter fits again at once (no tick)
toolbar:FadeOut()
Expect(toolbar, "BOTTOMLEFT>BOTTOMLEFT 2560.0,-80.0", "the tucked-away toolbar must stay in the game rectangle's corner")
Client.Tick()
Expect(toolbar, "BOTTOMLEFT>BOTTOMLEFT 2560.0,-80.0", "a tick must keep the tucked-away y")
toolbar:FadeIn()
Expect(toolbar, "BOTTOMLEFT>BOTTOMLEFT 2560.0,0.0", "the shown toolbar must stay in the game rectangle's corner")
dressing:ShowFrame()
Expect(dressing, "TOP>TOP 1280.0,-135.0", "the dressing room taint alert must be refitted as it shows")

-- 8. A popup made after load is picked up by the next tick, then refitted as it re-anchors
local popup = Dialog("NarciSharedStaticPopup", "TOP", 0, -135)
popup:SetParent(UIParent)
Client.Tick()
Expect(popup, "TOP>TOP 1280.0,-135.0", "the shared popup made later must move to the game monitor")
TopShow(popup)                                       -- StaticPopup.lua TryShow: FindBestPosition
Expect(popup, "TOP>TOP 1280.0,-135.0", "the shared popup must be refitted as it re-anchors")

-- 9. The generic taint alert, made from the mixin after load, is fitted as it shows
local taint = TaintAlert()
taint:ShowFrame()
Expect(taint, "TOP>TOP 1280.0,-135.0", "the generic taint alert must move to the game monitor as it shows")
taint:ShowFrame()
Expect(taint, "TOP>TOP 1280.0,-135.0", "the generic taint alert must be refitted on every show")
Diag("NarcissusAnchors=8/8", "the taint alert must join the spot table, and all eight are moved")
-- Under StaticPopup1 it is anchored to another frame and left alone.
local static1 = Client.Frame("StaticPopup1", UIParent)
taint:ClearAllPoints()
taint:SetPoint("TOP", static1, "BOTTOM", 0, -24)
Client.Tick()
Expect(taint, "TOP>BOTTOM@StaticPopup1 0.0,-24.0", "a taint alert under StaticPopup1 must be left alone")

-- 10. A dragged window is left alone; unspanned puts everything back
showcase:ClearAllPoints()
showcase:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 3000, 900)
Client.Tick()
Expect(showcase, "TOPLEFT>BOTTOMLEFT 3000.0,900.0", "a dragged showcase must be left alone")
toolbar:FadeOut()
Client.spanned = false
Client.Tick()
Expect(guide, STRIP, "unspanned, the strip must get Narcissus's own anchors back")
assert(guide:GetWidth() == 2660, "unspanned, the strip must keep Narcissus's width")
Expect(exit, "CENTER>CENTER 0.0,15.0", "unspanned, the exit dialog must go back to its default")
Expect(alert, "BOTTOMLEFT>BOTTOMLEFT 0.0,0.0", "unspanned, the alert must go back to its default")
Expect(toolbar, "BOTTOMLEFT>BOTTOMLEFT 0.0,-80.0", "unspanned, the toolbar must go back to Narcissus's tucked-away spot")
Expect(popup, "TOP>TOP 0.0,-135.0", "unspanned, the popup must go back to its default")
Expect(vignette, FILL, "unspanned, the vignette must fill UIParent again")
Expect(backdrop, FILL, "unspanned, the capture backdrop must fill UIParent again")
Expect(showcase, "TOPLEFT>BOTTOMLEFT 3000.0,900.0", "unspanned, a dragged showcase must stay where the player put it")
Diag("NarcissusGuide=screen/", "diagnostics must show the strip back at Narcissus's anchors")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 11. Combat: the strip is not moved while secure slot buttons hang off it; the next tick does it
Client.spanned = true
Client.rect = { 0, 0, 2560, 1440 }
Client.combat = true
local pointCount, queried = guide.GetNumPoints, false
guide.GetNumPoints = function(...) queried = true; return pointCount(...) end
Client.Tick()
guide.GetNumPoints = pointCount
assert(not queried, "the guide must not be measured during lockdown")
Expect(guide, STRIP, "in combat the strip must not be moved")
Diag("NarcissusGuide=wait/", "diagnostics must show the strip waiting")
Client.combat = false
Client.Tick()
Expect(guide, "TOP>TOP -1280.0,0.0 | BOTTOM>BOTTOM -1280.0,0.0", "after combat the strip must be fitted")

-- 12. A strip someone else re-anchored is left alone and forgotten
guide:ClearAllPoints()
guide:SetPoint("TOP", UIParent, "TOP", 300, 0)
guide:SetPoint("BOTTOM", UIParent, "BOTTOM", 300, 0)
Client.Tick()
Expect(guide, "TOP>TOP 300.0,0.0 | BOTTOM>BOTTOM 300.0,0.0", "a strip anchored elsewhere must be left alone")
Diag("NarcissusGuide=other/", "diagnostics must show the strip as someone else's")
Client.spanned = false
Client.Tick()
Expect(guide, "TOP>TOP 300.0,0.0 | BOTTOM>BOTTOM 300.0,0.0", "unspanned, a strip anchored elsewhere must stay")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 13. A stacked span (2560x2880, game at the bottom): the strip takes the game's height too
Client.Reset({ loaded = { Narcissus = true }, width = 2560, height = 2880, rect = { 0, 0, 2560, 1440 } })
Client.LoadOffhand()
world, sizings = { 2560, 2880 }, 0
DefineSizing()
guide = Guide()
vignette = Layer("Narci_Vignette")
Client.Load(PATH)
Client.Tick()
Expect(guide, "TOP>TOP 0.0,-1440.0 | BOTTOM>BOTTOM 0.0,0.0", "on a stacked span the strip must span the game rectangle's height")
Expect(vignette, "BOTTOMLEFT>BOTTOMLEFT 0.0,0.0 | TOPRIGHT>BOTTOMLEFT 2560.0,1440.0", "the vignette must fill the bottom game rectangle")
Client.rect = { 0, 1440, 2560, 2880 }
Client.Tick()
Expect(guide, "TOP>TOP 0.0,0.0 | BOTTOM>BOTTOM 0.0,1440.0", "the strip must follow the game to the top")
Client.spanned = false
Client.Tick()
Expect(guide, STRIP, "unspanned, the stacked strip must get Narcissus's own anchors back")

-- 14. The fill shape (a 16:9 WorldFrame at load) is left alone
Client.Reset(LOADED)
Client.LoadOffhand()
world, sizings = { 2560, 1440 }, 0
DefineSizing()
guide = Guide()
Expect(guide, FILL, "Narcissus keeps the XML fill on a 16:9 WorldFrame")
Client.Load(PATH)
Client.Tick()
Expect(guide, FILL, "the guide filling UIParent must be left alone")
Diag("NarcissusGuide=fill/0", "diagnostics must show the fill shape")

-- 15. No re-entry: a sizing call made while the bridge writes the strip is not answered with a fit
Client.Reset(LOADED)
Client.LoadOffhand()
world, sizings = { 5120, 1440 }, 0
DefineSizing()
guide = Guide()
local reentered = false
hooksecurefunc(guide, "SetPoint", function(_, _, _, _, x)
    if not reentered and type(x) == "number" and x ~= 0 then
        reentered = true
        Narci_GuideLineFrame_OnSizing(guide)
    end
end)
Client.Load(PATH)
Client.Tick()
assert(reentered, "the re-entry hook must have run")
assert(sizings == 2, "the sizing function must run only for the load and the one re-entering call")
-- The call made from inside the fit is dropped, so the strip ends half Narcissus's (TOP 0,0) and
-- half this file's; the next tick sees anchors that are neither and leaves them alone.
Diag("NarcissusGuide=other/1", "the bridge must write the strip once and not again from inside its own fit")
assert(next(Client.Errors()) == nil, "re-entry must raise no error")

-- 16. Every Narcissus global absent: no error, then picked up when they appear
Client.Reset(LOADED)
Client.LoadOffhand()
world, sizings = { 5120, 1440 }, 0
Narci_GuideLineFrame_OnSizing = nil
NarciGenericTaintAlertFrameMixin = nil
Client.Load(PATH)
Client.Tick()
Diag("NarcissusAnchors=0/7", "without frames nothing is moved")
Diag("NarcissusAlphaChannel=- NarcissusVignette=- NarcissusFills=0", "without layers nothing is fitted")
Diag("NarcissusGuide=-/0", "without the guide frame nothing is fitted")
assert(next(Client.Errors()) == nil, "absent frames and functions must raise no error")
DefineSizing()
TaintMixin()
guide = Guide()
toolbar = Toolbar()
Client.Tick()
Expect(guide, "TOP>TOP -1280.0,0.0 | BOTTOM>BOTTOM -1280.0,0.0", "a guide frame that appears later must be fitted")
Narci_GuideLineFrame_OnSizing(guide)
Expect(guide, "TOP>TOP -1280.0,0.0 | BOTTOM>BOTTOM -1280.0,0.0", "a sizing function that appears later must be hooked")
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
toolbar:FadeOut()
Expect(toolbar, "BOTTOMLEFT>BOTTOMLEFT 2560.0,-80.0", "a toolbar that appears later must have its y followed")
taint = TaintAlert()
taint:ShowFrame()
Expect(taint, "TOP>TOP 1280.0,-135.0", "a mixin that appears later must be hooked")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- Bottom-aligned 4000x2560 span with a 2560x1440 game. The guide and both
-- character roots are parentless. Their native units differ from UIParent's.
Client.Reset({ loaded = { Narcissus = true }, width = 2000, height = 1280, rect = {720, 3, 2000, 723} })
Client.uiScale = 0.6
Client.LoadOffhand()
world, sizings = { 1200, 768 }, 0
DefineSizing()
guide = Guide()
local char = Client.Frame("Narci_Character", nil, { scale = 0.8 })
local stats = Client.Frame("Narci_Attribute", nil, { scale = 0.8 })
NarcissusDB = { GlobalScale = 0.8, LetterboxRatio = 2 }
vignette = Layer("Narci_Vignette")
local mask = Client.Frame("Narci_FullScreenMask", vignette)
mask:SetAllPoints(vignette)
for _, edge in ipairs({"TOP", "BOTTOM"}) do
    local bar = Client.Frame(nil, mask)
    bar:SetPoint(edge .. "LEFT", UIParent, edge .. "LEFT", 0, 0)
    bar:SetPoint(edge .. "RIGHT", UIParent, edge .. "RIGHT", 0, 0)
    bar:SetHeight(83)
    mask[edge == "TOP" and "TopMask" or "BottomMask"] = bar
end
Client.Load(PATH)
Client.Tick()
assert(math.abs(guide:GetEffectiveScale() * guide:GetWidth() - 768) < .01, "guide cannot overflow the shorter Mainhand")
assert(guide:GetWidth() == 1200, "Narcissus must retain its animation coordinate system")
Expect(guide, "TOP>TOP 337.5,-522.2 | BOTTOM>BOTTOM 337.5,2.8", "scaled offsets must keep the guide inside the game")
assert(math.abs(char:GetScale() - .45) < .001 and char:GetScale() == stats:GetScale(), "the full-height gear rows must fit")
assert(select(2, mask.TopMask:GetPoint()) == mask and select(2, mask.BottomMask:GetPoint()) == mask, "both bars must follow the game mask")
assert(mask.TopMask:GetHeight() == 23 and mask.BottomMask:GetHeight() == 23, "letterbox uses the game aspect ratio")
assert(NarcissusDB.GlobalScale == 0.8, "keep the player's UI scale")
-- The provider can re-apply its own coordinates and adjust its controls after login.
Narci_GuideLineFrame_OnSizing(guide, -100)
assert(math.abs(guide:GetEffectiveScale() * guide:GetWidth() - 768) < .01, "refit during provider resize")
Narci_GuideLineFrame_OnSizing(guide)
NarcissusDB.LetterboxRatio = 2.35
mask.BottomMask:SetHeight(128)
mask.TopMask:SetHeight(128)
Client.Tick()
assert(mask.TopMask:GetHeight() == 52 and mask.BottomMask:GetHeight() == 52, "refit after changing letterbox ratio")
local writes = 0
hooksecurefunc(guide, "SetScale", function() writes = writes + 1 end)
hooksecurefunc(char, "SetScale", function() writes = writes + 1 end)
hooksecurefunc(mask.TopMask, "SetHeight", function() writes = writes + 1 end)
Client.Tick()
assert(writes == 0, "stable mixed-height layout must not accumulate writes")
stats:SetScale(.7)
Client.combat = true
Client.spanned = false
Client.Tick()
assert(math.abs(guide:GetScale() - .64) < .001, "defer scale changes during combat")
Client.combat = false
Client.Tick()
assert(guide:GetScale() == 1 and char:GetScale() == .8, "unspan restores native scales")
assert(stats:GetScale() == .7, "do not restore over external changes")
assert(select(2, mask.TopMask:GetPoint()) == UIParent and mask.BottomMask:GetHeight() == 128, "unspan restores latest provider bars")
mask.TopMask:ClearAllPoints()
mask.TopMask:SetPoint("TOP", UIParent, "TOP", 10, -5)
Client.spanned = true
Client.Tick()
Expect(mask.TopMask, "TOP>TOP 10.0,-5.0", "leave a separately positioned bar alone")
assert(stats:GetScale() == .7, "do not replace an external scale after re-span")
assert(next(Client.Errors()) == nil, "mixed display fitting must not raise errors")
NarcissusDB = nil

print("PASS: Narcissus bridge (inert loads, spots on both layouts, toolbar y, refit, taint alert, late popup, dragged, unspanned, visual layers, guide strip fit, mixed-height spans, re-entry, absent globals)")
