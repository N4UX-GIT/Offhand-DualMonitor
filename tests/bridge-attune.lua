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

print("PASS: Attune bridge")
