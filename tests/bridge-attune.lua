-- Bridges/Attune/Bridge.lua: inert loads, Attune's next-steps window and sync
-- box moved from their default spots onto the game rectangle, the saved spot
-- kept at Attune's default while the bridge holds the window, and the
-- next-steps tooltip side corrected on the game monitor.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/Attune/Bridge.lua"
local ID = "Attune"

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

-- Attune.lua's next-steps window: the saved spot, else TOPRIGHT -40,-220.
local function NextFrame()
    local f = Client.Frame("Attune_NextFrame", UIParent)
    local pos = Attune_DB and Attune_DB.nextFrame
    f:ClearAllPoints()
    if type(pos) == "table" then
        f:SetPoint(pos.point, UIParent, pos.rel or pos.point, pos.x, pos.y)
    else
        f:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -40, -220)
    end
    f:SetSize(250, 180)
    f.placed = true
    AttuneNextFrame = f
    return f
end

-- Attune.lua's sync progress box: SetPoint("BOTTOM", UIParent, 0, 150).
local function SyncBox()
    local f = Client.Frame("Attune_SyncProgress_Frame", UIParent)
    f:SetPoint("BOTTOM", UIParent, 0, 150)
    return f
end

-- Attune.lua's global functions, as the addon writes them.
local function AttuneGlobals()
    Attune_DB = {}
    function Attune_NextFrameSave(frame)
        if frame == nil or not frame.placed or Attune_DB == nil then return end
        local point, _, rel, x, y = frame:GetPoint(1)
        if point == nil or x == nil or y == nil then return end
        Attune_DB.nextFrame = { point = point, rel = rel or point, x = x, y = y, width = 250, height = 180 }
    end
    function Attune_NextFrameTip(row)
        local anchor = "ANCHOR_RIGHT"
        local cx = AttuneNextFrame and AttuneNextFrame:GetCenter()
        local width = UIParent and UIParent:GetWidth()
        if cx and width and cx > width / 2 then anchor = "ANCHOR_LEFT" end
        GameTooltip:SetOwner(row, anchor)
    end
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Attune is not loaded
Inert(nil, "without Attune")

-- 3. Inert on a non-Forever client
Inert({ loaded = { Attune = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active: both frames move to the game monitor (left half)
Client.Reset({ loaded = { Attune = true } })
Client.LoadOffhand()
AttuneGlobals()
local nextFrame, sync = NextFrame(), SyncBox()
Client.Load(PATH)
assert(Listed(), "the bridge must register when Attune is loaded on Forever")
Client.Tick()
Expect(nextFrame, "TOPRIGHT>TOPRIGHT -2600.0,-220.0", "the next-steps window must move to the game monitor's top right")
Expect(sync, "BOTTOM>BOTTOM -1280.0,150.0", "the sync box must move to the game monitor's bottom")
Diag("AttuneAnchors=2/2", "diagnostics must count two moved frames")

-- 8. The saved spot: Attune's default while the bridge holds the window
Attune_NextFrameSave(nextFrame)
assert(Attune_DB.nextFrame.x == -40 and Attune_DB.nextFrame.y == -220,
    "a save while the bridge holds the window must keep Attune's default offsets")
Expect(nextFrame, "TOPRIGHT>TOPRIGHT -2600.0,-220.0", "saving must not move the window")
Diag("AttuneSaves=1", "diagnostics must count the kept save")

-- 8. The next-steps tooltip: Attune would anchor it right; on the game monitor it goes left
nextFrame.left, nextFrame.right = 2270, 2520
local row = Client.Frame(nil, nextFrame)
Attune_NextFrameTip(row)
assert(GameTooltip.anchor == "ANCHOR_LEFT", "a window right of the game monitor's middle must get a left tooltip")
nextFrame.left, nextFrame.right = 100, 350
Attune_NextFrameTip(row)
assert(GameTooltip.anchor == "ANCHOR_RIGHT", "a window left of the game monitor's middle keeps a right tooltip")
nextFrame.left, nextFrame.right = 4000, 4250
Attune_NextFrameTip(row)
assert(GameTooltip.anchor == "ANCHOR_LEFT", "a window on another monitor keeps Attune's choice")
Diag("AttuneTooltips=1", "diagnostics must count one corrected tooltip")

-- 7. The game on the right half: the window's default is already there, the box follows
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(nextFrame, "TOPRIGHT>TOPRIGHT -40.0,-220.0", "right half: the window must go back to Attune's own spot")
Expect(sync, "BOTTOM>BOTTOM 1280.0,150.0", "right half: the sync box must follow the game")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()
Expect(nextFrame, "TOPRIGHT>TOPRIGHT -2600.0,-220.0", "left half again: the window must follow the game")

-- 6. A dragged window is left alone and its save stands; unspanned puts moved frames back
nextFrame:ClearAllPoints()
nextFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 400, 1000)
Client.Tick()
Expect(nextFrame, "TOPLEFT>BOTTOMLEFT 400.0,1000.0", "a dragged window must be left alone")
Attune_NextFrameSave(nextFrame)
assert(Attune_DB.nextFrame.point == "TOPLEFT" and Attune_DB.nextFrame.x == 400,
    "a dragged window's save must be Attune's own")
Client.spanned = false
Client.Tick()
Expect(sync, "BOTTOM>BOTTOM 0.0,150.0", "unspanned, the sync box must go back to its default")
Expect(nextFrame, "TOPLEFT>BOTTOMLEFT 400.0,1000.0", "unspanned, a dragged window must stay where the player put it")
nextFrame.left, nextFrame.right = 2270, 2520
Attune_NextFrameTip(row)
assert(GameTooltip.anchor == "ANCHOR_RIGHT", "unspanned, Attune's tooltip side must stand")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 5. Frames created after the bridge loaded are picked up by the next tick,
-- and a default saved at the last logout is moved again at the next login
Attune_DB, Attune_NextFrameSave, Attune_NextFrameTip, AttuneNextFrame = nil, nil, nil, nil
Client.Reset({ loaded = { Attune = true } })
Client.LoadOffhand()
Client.Load(PATH)
Client.Tick()
AttuneGlobals()
Attune_DB.nextFrame = { point = "TOPRIGHT", rel = "TOPRIGHT", x = -40, y = -220 }
local late, lateSync = NextFrame(), SyncBox()
Client.Tick()
Expect(late, "TOPRIGHT>TOPRIGHT -2600.0,-220.0", "a window restored at the saved default must be moved by the next tick")
Expect(lateSync, "BOTTOM>BOTTOM -1280.0,150.0", "a sync box created later must be moved by the next tick")
Attune_NextFrameSave(late)
assert(Attune_DB.nextFrame.x == -40, "hooks installed from a tick must keep the default on save")

-- 7. The game on the right half from the start
Client.Reset({ loaded = { Attune = true }, rect = { 2560, 0, 5120, 1440 } })
Client.LoadOffhand()
AttuneGlobals()
local rightNext, rightSync = NextFrame(), SyncBox()
Client.Load(PATH)
Client.Tick()
Expect(rightNext, "TOPRIGHT>TOPRIGHT -40.0,-220.0", "right half: the window's default is already on the game monitor")
Expect(rightSync, "BOTTOM>BOTTOM 1280.0,150.0", "right half: the sync box must move to the game monitor")

-- 9. Diagnostics and errors
Diag("AttuneAnchors=1/2", "diagnostics must count one moved frame")
Diag("AttuneSaves=0", "diagnostics must count no kept save")
Diag("AttuneTooltips=0", "diagnostics must count no corrected tooltip")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 4K Mainhand with a bottom-aligned 1080p workspace. The top-right
-- portion of the WoW window has no physical monitor behind it.
Client.Reset({ loaded = { Attune = true }, rect = { 0, 0, 3840, 2160 } })
UIParent:SetSize(5760, 2160)
local addon = Client.LoadOffhand()
addon.db = { enabled = true }
local metrics = { isSpanned = true, workspaceRegions = {} }
addon.Viewport = { GetMetrics = function() return metrics end }
AttuneGlobals()
function Attune_NextFrameRefresh() AttuneNextFrame:Show() end
local saved = { point = "TOPLEFT", rel = "BOTTOMLEFT", x = 4100, y = 1800 }
Attune_DB.nextFrame = saved
local tracker = NextFrame()
local function bounds(x, y)
    tracker.left, tracker.bottom, tracker.right, tracker.top = x, y, x + 250, y + 180
end
bounds(4100, 1620)
Client.Load(PATH)
assert(Attune_DB.nextFrame == saved, "missing workspace geometry must defer recovery")
metrics.workspaceRegions[1] = { x = 3840, y = 0, width = 1920, height = 1080 }
local function visible(x, y, scale)
    tracker:SetScale(scale or 1)
    saved.x, saved.y = x, y + 180
    tracker:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", saved.x, saved.y)
    bounds(x, y)
    Client.Tick()
    assert(Attune_DB.nextFrame == saved and tracker:GetPoint() == "TOPLEFT", "visible placement changed")
end
visible(300, 1300)
visible(4100, 600)
visible(4100, 1079)
visible(8200, 1200, 0.5)
metrics.workspaceRegions[2] = { x = 3840, y = 1080, width = 1920, height = 1080 }
visible(4100, 1620)
metrics.workspaceRegions[2] = nil
tracker:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 4101, 1800)
Client.Tick()
Expect(tracker, "TOPLEFT>BOTTOMLEFT 4101.0,1800.0", "unsaved movement must stand")
tracker:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 4100, 1800)
Client.combat = true
Client.Tick()
Client.combat = false
tracker:Hide()
Client.Tick()
assert(not tracker:IsShown() and Attune_DB.nextFrame == saved, "combat and hidden trackers must defer recovery")
Attune_NextFrameRefresh()
Expect(tracker, "TOPRIGHT>TOPRIGHT -1960.0,-220.0", "recover into the Mainhand top right on reopen")
assert(Attune_DB.nextFrame.point == "TOPRIGHT" and Attune_DB.nextFrame.x == -40
    and Attune_DB.nextFrame.y == -220, "persist the normal Attune default")
Client.Tick()
Diag("AttuneRescues=1", "only the lost tracker should be recovered")
Client.rect = { 1920, 0, 5760, 2160 }
metrics.workspaceRegions[1].x = 0
Attune_DB.nextFrame = saved
tracker = NextFrame()
visible(400, 500)
tracker:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 400, 1800)
saved.y = 1800
bounds(400, 1620)
Client.spanned = false
Client.Tick()
Expect(tracker, "TOPLEFT>BOTTOMLEFT 400.0,1800.0", "do not repair while unspanned")
Client.spanned = true
Client.Geometry()
Expect(tracker, "TOPRIGHT>TOPRIGHT -40.0,-220.0", "recover onto right-hand Mainhand after spanning")
assert(Attune_DB.nextFrame.x == -40 and Attune_DB.nextFrame.point == "TOPRIGHT")
Diag("AttuneRescues=2", "recover once after the mirrored span settles")
assert(next(Client.Errors()) == nil, "recovery must raise no error")

-- A provider can accept the stock anchor but reject the Mainhand adjustment.
Client.Reset({ loaded = { Attune = true } })
addon = Client.LoadOffhand()
addon.db = { enabled = true }
addon.Viewport = { GetMetrics = function() return { isSpanned = true,
    workspaceRegions = {{ x = 2560, y = 0, width = 2560, height = 720 }} } end }
AttuneGlobals()
saved = { point = "TOPLEFT", rel = "BOTTOMLEFT", x = 3000, y = 1200 }
Attune_DB.nextFrame = saved
tracker = NextFrame()
bounds(3000, 1020)
local setPoint = tracker.SetPoint
local rejected = false
function tracker:SetPoint(point, parent, rel, x, y)
    if x == -2600 then rejected = true; return end
    setPoint(self, point, parent, rel, x, y)
end
Client.Load(PATH)
assert(rejected and Attune_DB.nextFrame == saved, "a rejected move must preserve the saved anchor")
Expect(tracker, "TOPLEFT>BOTTOMLEFT 3000.0,1200.0", "failed Mainhand fit must roll back")
Diag("AttuneRescues=0", "failed placement must not count as recovery")

print("PASS: Attune bridge")
