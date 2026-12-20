-- Bridges/LibQTip/Bridge.lua: LibQTip-1.0 tooltips are queued for Offhand's spill-only popup bounds
-- as they show, recycled tooltips keep their one hook, the library is found late and hooked once,
-- re-hooked after an upgrade, and the file is inert off Forever and creates nothing without it.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/LibQTip/Bridge.lua"
local ID = "LibQTip"
local MAJOR = "LibQTip-1.0"

local calls = {}

local function Registered()
    for _, id in ipairs(Client.addon.Bridges:List()) do
        if id == ID then return true end
    end
    return false
end

local function Diag(token, message)
    local diag = Client.Diagnostics() or ""
    assert(diag:find(token, 1, true), message .. ": expected " .. token .. ", got " .. diag)
end

local function NoCounts(message)
    local frames, timers, tickers, slashes = Client.Counts()
    assert(frames == 0 and timers == 0 and tickers == 0 and slashes == 0,
        message .. ": the bridge must create no frame, timer, ticker or slash command")
end

-- Core's QueuePopupBounds replaced by a recorder: which frame, and the spill-only flag.
local function Recorder()
    calls = {}
    Client.addon.API.QueuePopupBounds = function(frame, getAttachedFrame, fitScale, spillOnly)
        calls[#calls + 1] = { frame = frame, attached = getAttachedFrame, spillOnly = spillOnly }
        return true
    end
end

local function Calls(want, message)
    assert(#calls == want, string.format("%s: expected %d queue calls, got %d", message, want, #calls))
end

local function LastCall(frame, message)
    local call = calls[#calls]
    assert(call and call.frame == frame, message .. ": the tooltip must be queued")
    assert(call.attached == nil and call.spillOnly == true, message .. ": the call must be (tooltip, nil, true)")
end

-- A mock LibQTip-1.0 written like the real one (LibQTip-1.0.lua): Acquire keeps the tooltip in
-- activeTooltips[key] and takes a released frame back from tooltipHeap before creating one (a new
-- frame is shown from creation); Release hides the frame, clears its anchors and puts it on the
-- heap. Defining it again on the same table is an upgrade: new functions, the tables kept.
local function DefineQTip(lib)
    lib.activeTooltips = lib.activeTooltips or {}
    lib.tooltipHeap = lib.tooltipHeap or {}
    function lib:Acquire(key)
        local tip = self.activeTooltips[key]
        if not tip then
            tip = table.remove(self.tooltipHeap) or Client.Frame(nil, UIParent)
            self.activeTooltips[key] = tip
        end
        tip.key = key
        return tip
    end
    function lib:Release(tip)
        local key = tip and tip.key
        if not key or self.activeTooltips[key] ~= tip then return end
        tip:Hide()
        tip:ClearAllPoints()
        tip.key = nil
        self.activeTooltips[key] = nil
        table.insert(self.tooltipHeap, tip)
    end
    return lib
end

local function DefineLibStub(lib, minor)
    LibStub = setmetatable({ libs = { [MAJOR] = lib }, minors = { [MAJOR] = minor } },
        { __call = function(self, major) return self.libs[major], self.minors[major] end })
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Off Forever the file is inert, with or without the library.
Client.Reset({ toc = 120107 })
Client.LoadOffhand()
local lib = DefineQTip({})
DefineLibStub(lib, 48)
lib:Acquire("Off")
local before = Client.Counts()
Client.Load(PATH)
assert(Client.Counts() == before, "off Forever the bridge must create nothing")
assert(not Registered(), "off Forever the bridge must not register")
Client.Reset({ toc = 120107 })
Client.LoadOffhand()
Client.Load(PATH)
NoCounts("off Forever without the library")
assert(not Registered(), "off Forever without the library the bridge must not register")

-- 3. Forever without the library: registered, nothing created, the library shown as absent.
Client.Reset()
Client.LoadOffhand()
Recorder()
Client.Load(PATH)
assert(Registered(), "on Forever the bridge must register before the library exists")
Client.Tick()
Client.Tick("layout")
NoCounts("Forever without the library")
Diag("LibQTipLib=- LibQTipTooltips=0 LibQTipQueued=0", "the library must show as absent")
LibStub = setmetatable({}, { __call = function() return nil end })
Client.Tick()
Client.Tick("layout")
NoCounts("Forever with LibStub but without LibQTip")
Diag("LibQTipLib=-", "LibStub without LibQTip must show the library as absent")
Calls(0, "nothing is queued without the library")
assert(next(Client.Errors()) == nil, "the absent library must raise no error")

-- 4. The library found late, on a tick: a tooltip acquired before is found by the sweep and, being
-- shown, queued once; a hidden one is hooked and queued when it shows.
lib = DefineQTip({})
DefineLibStub(lib, 48)
local early = lib:Acquire("Early")
local hidden = lib:Acquire("Hidden")
hidden:Hide()
Client.Tick()
Diag("LibQTipLib=48 LibQTipTooltips=2 LibQTipQueued=1", "the late library and its tooltips must be found")
Calls(1, "the shown tooltip found by the sweep is queued once")
LastCall(early, "the shown tooltip found by the sweep")
hidden:Show()
Calls(2, "a hidden tooltip is queued as it shows")
LastCall(hidden, "the hidden tooltip shown")

-- 5. Tooltips acquired through the hook: a new frame (shown from creation) is queued once at once;
-- acquiring it again while shown queues nothing more; hiding and showing queues it again.
local tip = lib:Acquire("Tip")
Calls(3, "a newly acquired, shown tooltip is queued once")
LastCall(tip, "the new tooltip")
assert(lib:Acquire("Tip") == tip, "the same key gives the same tooltip")
tip:Show()
Calls(3, "acquiring and showing an already shown tooltip queues nothing more")
tip:Hide()
tip:Show()
Calls(4, "a tooltip shown again is queued again")
LastCall(tip, "the tooltip shown again")
Diag("LibQTipTooltips=3 LibQTipQueued=4", "three frames hooked, four shows queued")

-- 6. A released tooltip comes back as the same frame: still one hook, one queue per show.
lib:Release(tip)
Calls(4, "a release queues nothing")
local again = lib:Acquire("Again")
assert(again == tip, "the mock must recycle the released frame")
Calls(4, "a recycled, hidden tooltip is not queued before it shows")
again:Show()
Calls(5, "a recycled tooltip is queued once as it shows")
LastCall(again, "the recycled tooltip")
Diag("LibQTipTooltips=3", "a recycled frame must not be hooked twice")

-- 7. The hook is installed once across many refreshes of every kind.
local hookedAcquire = lib.Acquire
for _ = 1, 5 do
    Client.Tick()
    Client.Tick("layout")
    Client.Tick("map")
end
assert(lib.Acquire == hookedAcquire, "refreshes must not hook Acquire again")
local single = lib:Acquire("Single")
Calls(6, "one acquire after many refreshes is queued once")
LastCall(single, "the tooltip after many refreshes")

-- 8. A library upgrade replaces Acquire (and drops the hook): a tick does not hook again; the next
-- non-tick refresh reads the new minor, hooks once and sweeps the tooltip acquired in between.
DefineQTip(lib)
LibStub.minors[MAJOR] = 49
Client.Tick()
local between = lib:Acquire("Between")
Calls(6, "the upgraded, unhooked Acquire must not queue")
Client.Tick("layout")
Diag("LibQTipLib=49", "the upgraded minor must show")
Calls(7, "the sweep must find and queue the tooltip acquired between")
LastCall(between, "the tooltip acquired between")
local rehooked = lib.Acquire
assert(rehooked ~= hookedAcquire, "the upgraded Acquire must be hooked again")
Client.Tick("layout")
Client.Tick()
assert(lib.Acquire == rehooked, "the upgraded Acquire must be hooked only once")
local upgraded = lib:Acquire("Upgraded")
Calls(8, "the re-hooked Acquire must queue a new tooltip once")
LastCall(upgraded, "the tooltip after the upgrade")

-- 9. Without core's QueuePopupBounds nothing is queued and nothing fails.
Client.addon.API.QueuePopupBounds = nil
upgraded:Hide()
upgraded:Show()
lib:Acquire("NoCore")
Client.Tick("layout")
Recorder()
upgraded:Hide()
upgraded:Show()
Calls(1, "with the service back the tooltip is queued again")

-- 10. Diagnostics and errors
Diag("LibQTipLib=49 LibQTipTooltips=7 LibQTipQueued=9", "diagnostics must show the library, frames and queued shows")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 11. Decursive 2.9.0-RC5-forever, LibQTip-1.0 minor 49. AcquireTooltip creates
-- a persistent scrollFrame child. InitializeTooltip hides the root. HookScript
-- calls geterrorhandler() directly and returns normally, even inside pcall.
Client.Reset()
Client.LoadOffhand()
Recorder()
lib = DefineQTip({})
DefineLibStub(lib, 49)
Client.Load(PATH)
Client.Tick()
local reported, ownerShows = 0, 0
local restricted = Client.Frame(nil, UIParent, { shown = false })
function restricted:HookScript() reported = reported + 1 end
table.insert(lib.tooltipHeap, restricted)
local decursive = lib:Acquire("DecursiveDebuffFrameHelp")
assert(reported == 0, "Acquire must never call the LibQTip HookScript override")
Diag("LibQTipTooltips=0", "a missing native observer must not mark the tooltip watched")
local scroll = Client.Frame(nil, decursive, { kind = "ScrollFrame", shown = false })
decursive.scrollFrame = scroll
-- The mock does not propagate visibility changes to children automatically.
local function ownerShow()
    ownerShows = ownerShows + 1
    scroll:Show()
end
decursive:SetScript("OnShow", ownerShow)
decursive:SetScript("OnHide", function() scroll:Hide() end)
Client.Tick("layout")
Calls(0, "a hidden tooltip must wait for its owner to show it")
decursive:Show()
Calls(1, "the scroll frame becoming visible queues the tooltip once")
LastCall(decursive, "Decursive corner hover")
lib:Release(decursive)
local reused = lib:Acquire("DecursiveGenInfo")
assert(reused == decursive, "the scroll frame must remain on the pooled tooltip")
Client.Tick("layout")
reused:Show()
Calls(2, "one queue on the next hover after release")
LastCall(reused, "reused Decursive tooltip")
assert(ownerShows == 2 and reused:GetScript("OnShow") == ownerShow, "owner script must remain intact")
assert(reported == 0, "recycling and sweeps must never call the LibQTip HookScript override")
Diag("LibQTipTooltips=1 LibQTipQueued=2", "one native observer across two tooltip uses")
assert(next(Client.Errors()) == nil, "restricted tooltips must raise no bridge errors")

print("PASS: LibQTip bridge (inert off Forever, nothing without the library, late library, sweep, OnShow queue with spillOnly, recycled frames, hook once, upgrade re-hook, Decursive)")
