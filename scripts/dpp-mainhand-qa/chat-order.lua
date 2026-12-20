-- stock.py stages reviewed DPP 0.8.7 sources. Simulate two event orders
-- against Offhand's real chat listener. The chat rectangle, clamp, queue
-- and optional Systems.OnPlaced notification are synthetic.
local root, projected, offhandEvent, settle = ...
local width, height, pixels = 5120, 1440, 1.2
local native, shifted = 1, 1 + width / pixels / 2

local function replay(providerFirst, reread)
    local update, placed, refresh, layout, firstRead
    local calls, measuring = 0, false
    local function configure(ns)
        layout = ns.Layout
        ns.Combat.WhenCalm = function(_, owner, key, fn) return fn() end
        ns.Compat.EditMode.IsReady = function() return measuring end
        ns.Compat.Systems.OnPlaced = function(fn) placed = fn end
        ns.Events.RegisterEvent = function(_, owner, event, fn)
            if event == "UPDATE_CHAT_WINDOWS" then update = fn end
        end
        ns.Scheduler.Debounce = function(_, owner, key, delay, fn)
            if key == "layout.size" then refresh = fn end
        end
        ns.Compat.Frames = {Union = function(key)
            if key ~= "chat" then return end
            local x = projected() and shifted or native
            firstRead = firstRead or x
            return {left=x, bottom=35, width=447, height=325,
                screenWidth=width/pixels, screenHeight=height/pixels}
        end}
        local solve = ns.Pure.LayoutMath.Solve
        ns.Pure.LayoutMath.Solve = function(...)
            calls = calls + 1
            return solve(...)
        end
    end

    -- Each order gets a fresh provider cache and identical Centered layout.
    local stock = assert(loadfile("scripts/dpp-mainhand-qa/stock.lua"))(root, configure)
    stock("centered", width, height, pixels)
    calls, refresh, measuring = 0, nil, true
    assert(projected())
    if providerFirst then update() end
    offhandEvent()
    if not providerFirst then update() end
    assert(not projected() and firstRead == (providerFirst and shifted or native))
    if reread then placed("chatframe") end
    local x = layout:Blizzard().chat.left
    assert(refresh, "chat read did not queue a layout refresh")()
    assert(calls > 0)
    settle()
    return {x=x, calls=calls, tight=layout.Zones:Get().tight}
end

local baseline = replay(false, false)
local control = replay(true, false)
local corrected = replay(true, true)
-- Report the uncorrected control as a diagnostic. The regression check
-- concerns the input and work after a native read, independent of timing.
print(string.format("DPP 0.8.7 simulated UPDATE_CHAT_WINDOWS, cached chat x / solver calls: " ..
    "Offhand first %.2f / %d, DPP first %.2f / %d, DPP first with reread %.2f / %d",
    baseline.x, baseline.calls, control.x, control.calls, corrected.x, corrected.calls))
assert(baseline.x == native and not baseline.tight)
assert(corrected.x == native and not corrected.tight and corrected.calls == baseline.calls,
    "a native chat reread before the deferred solve must recover the Offhand-first baseline")
