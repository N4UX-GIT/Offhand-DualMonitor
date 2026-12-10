-- Bridges/DandersMover/Bridge.lua: inert loads; the session strip (computed default from PAD and
-- the dodge, scaled chrome, refitted on every legendApply), its collapsed tab, the settings window
-- and the DandersUI popup moved onto the game rectangle on the left and right layouts; the
-- Proxy:ShowLegend post-hook fitting a strip built after load at once; the full-screen canvases
-- left alone; a dragged window; the addon table absent; unspanned and diagnostics.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/DandersMover/Bridge.lua"
local ID = "DandersMover"
local LOADED = { loaded = { DandersMover = true } }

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

local CHROME = 0.8                                   -- NS:ChromeScale()

-- Proxy.lua: the unlock canvas fills UIParent; the strip and tab are its children, anchored to
-- UIParent's TOP. legendApply(f, t): TOP 0, -PAD + t * (height + PAD + 4).
local function Addon()
    local NS = { UI = { Space = { section = 10 } }, Proxy = {} }
    local P = NS.Proxy
    function P:GetUnlockFrame()
        if self.unlockFrame then return self.unlockFrame end
        local f = Client.Frame("DandersMoverUnlockFrame", UIParent)
        f:SetAllPoints(UIParent)
        self.unlockFrame = f
        return f
    end
    function P.Apply(f, t)
        f:ClearAllPoints()
        f:SetPoint("TOP", UIParent, "TOP", 0, -10 + t * ((f:GetHeight() or 0) + 10 + 4))
    end
    function P:ShowLegend()
        if not self.legend then
            local f = Client.Frame("DandersMoverLegend", self:GetUnlockFrame(), { shown = false })
            f:SetHeight(30)
            f:SetPoint("TOP", UIParent, "TOP", 0, -10)
            self.legend = f
        end
        if not self.stripTab then
            local t = Client.Frame("DandersMoverLegendTab", self:GetUnlockFrame(), { kind = "Button", shown = false })
            t:SetPoint("TOP", UIParent, "TOP", 0, 0)
            self.stripTab = t
        end
        self.legend:SetScale(CHROME)
        self.stripTab:SetScale(CHROME)
        self.stripTab:Hide()
        local f = self.legend
        f.dodgeT = 0
        P.Apply(f, 0)                                -- ResetLegendDodge
        f:Show()
    end
    DandersMover = NS
    return NS
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when DandersMover is not loaded
Inert(nil, "without DandersMover")

-- 3. Inert on a non-Forever client
Inert({ loaded = { DandersMover = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active, game on the left half (TOP and CENTER delta -1280,0). The strip is built by the first
-- session after the bridge loaded: the ShowLegend post-hook fits it at once, in its own units.
Client.Reset(LOADED)
Client.LoadOffhand()
local NS = Addon()
local settings = Client.Frame("DandersMoverSettings", UIParent, { scale = CHROME })
settings:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
Client.Load(PATH)
assert(Listed(), "the bridge must register when DandersMover is loaded on Forever")
Expect(settings, "CENTER>CENTER -1600.0,0.0", "the settings window must move in its own units")
NS.Proxy:ShowLegend()
local legend, tab = NS.Proxy.legend, NS.Proxy.stripTab
Expect(legend, "TOP>TOP -1600.0,-10.0", "the strip must be fitted as the session shows it")
Expect(tab, "TOP>TOP -1600.0,0.0", "the hidden tab must be fitted too")
Expect(NS.Proxy.unlockFrame, "TOPLEFT>TOPLEFT 0.0,0.0 | BOTTOMRIGHT>BOTTOMRIGHT 0.0,0.0",
    "the full-screen unlock canvas must be left alone")
Diag("DandersMoverAnchors=3/4", "diagnostics must count the three moved frames")

-- 5. The dodge re-anchors the strip on every frame (t from 0 to 1): each is refitted at once.
legend.dodgeT = 0.5
NS.Proxy.Apply(legend, 0.5)
Expect(legend, "TOP>TOP -1600.0,12.0", "the dodging strip must stay on the game rectangle")
legend.dodgeT = 0
NS.Proxy.Apply(legend, 0)
Expect(legend, "TOP>TOP -1600.0,-10.0", "the strip back home must stay on the game rectangle")

-- 6. The DandersUI popup, re-centred on every show.
local popup = Client.Frame("DFPopupFrame", UIParent, { shown = false })
popup:SetPoint("CENTER")
Client.Tick()
popup:ClearAllPoints()
popup:SetPoint("CENTER")
popup:Show()
Expect(popup, "CENTER>CENTER -1280.0,0.0", "the save prompt must be refitted as it is re-centred")

-- 7. The game on the right half
Client.rect = { 2560, 0, 5120, 1440 }
Client.Geometry()
Expect(legend, "TOP>TOP 1600.0,-10.0", "the strip must follow the game to the right half")
Expect(settings, "CENTER>CENTER 1600.0,0.0", "the settings window must follow the game to the right half")
Expect(popup, "CENTER>CENTER 1280.0,0.0", "the popup must follow the game to the right half")
NS.Proxy:ShowLegend()
Expect(legend, "TOP>TOP 1600.0,-10.0", "a new session keeps the strip on the right half")

-- 8. A dragged settings window is left alone; unspanned puts the rest back.
settings:ClearAllPoints()
settings:SetPoint("CENTER", UIParent, "CENTER", 200, 100)
Client.Tick()
Expect(settings, "CENTER>CENTER 200.0,100.0", "a dragged settings window must be left alone")
Client.spanned = false
Client.Tick()
Expect(legend, "TOP>TOP 0.0,-10.0", "unspanned, the strip must go back")
Expect(tab, "TOP>TOP 0.0,0.0", "unspanned, the tab must go back")
Expect(popup, "CENTER>CENTER 0.0,0.0", "unspanned, the popup must go back")
Expect(settings, "CENTER>CENTER 200.0,100.0", "unspanned, the dragged settings window stays")
Diag("DandersMoverAnchors=0/4", "nothing is held moved when not spanned")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 9. The addon table absent: the strip falls back to PAD 10, nothing is hooked, nothing errors.
Client.Reset(LOADED)
Client.LoadOffhand()
DandersMover = nil
legend = Client.Frame("DandersMoverLegend", UIParent)
legend:SetHeight(30)
legend:SetPoint("TOP", UIParent, "TOP", 0, -10)
Client.Load(PATH)
Client.Tick()
Expect(legend, "TOP>TOP -1280.0,-10.0", "without the addon table the strip still moves with PAD 10")
DandersMover = { UI = 5, Proxy = 5 }
Client.Tick()
Expect(legend, "TOP>TOP -1280.0,-10.0", "with a malformed addon table the strip is still held")
assert(next(Client.Errors()) == nil, "the bridge must raise no error without the addon table")
DandersMover = nil

-- In the combined install the popup has exactly one owner, regardless of bridge load order.
for _, moverFirst in ipairs({ false, true }) do
    Client.Reset({ loaded = { DandersFrames = true, DandersMover = true } })
    Client.LoadOffhand()
    local popup = Client.Frame("DFPopupFrame", UIParent)
    popup:SetPoint("CENTER")
    local framesPath = "Bridges/DandersFrames/Bridge.lua"
    Client.Load(moverFirst and PATH or framesPath)
    Client.Load(moverFirst and framesPath or PATH)
    Client.Tick()
    Diag("DandersMoverAnchors=0/3", "the mover must yield the shared popup")
    Diag("DandersFramesAnchors=1/18", "the Frames bridge must own the popup")
    assert(#popup.hooks.OnShow == 1, "the shared popup must have a single show hook")
    Client.spanned = false
    Client.Tick()
    Expect(popup, "CENTER>CENTER 0.0,0.0", "the owner restores the popup when unspanned")
end

print("PASS: DandersMover bridge (inert loads, strip with dodge and ShowLegend hook, tab, settings, popup, canvases left alone, right half, absent table, unspanned)")
