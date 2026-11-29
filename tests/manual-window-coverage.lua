-- Physical monitor coverage is evidence about a manual layout, not a geometry provider.
local now = 1890000000
function time() return now end
local preference, method = "MANUAL", "MANUAL"
local addon = {
    ManualCanvas = {GetGeometryPreference = function() return preference end},
    GetOnboardingSetupMethod = function() return method end,
}
assert(loadfile("Locales/enUS.lua"))("Offhand", addon)
local function Rect(x, y, width, height)
    return {x = x, y = y, width = width, height = height}
end
local function Load(width, height, displays, age)
    OffhandCompanionWindowCoverage = displays and {
        schema = 1, width = width, height = height, displays = displays, observedAt = now - (age or 0)
    }
    assert(loadfile("Core/WindowCoverage.lua"))("Offhand", addon)
end
local function Metrics(width, height, game, workspace)
    local m = {physicalWidth = width, physicalHeight = height}
    if game then
        m.isSpanned, m.manualCanvas = true, true
        m.gamePixelLeft, m.gamePixelBottom = game.x, game.y
        m.gamePixelWidth, m.gamePixelHeight = game.width, game.height
        m.workspacePixelLeft, m.workspacePixelBottom = workspace.x, workspace.y
        m.workspacePixelWidth, m.workspacePixelHeight = workspace.width, workspace.height
    end
    return m
end
local function Wizard(m) return addon.WindowCoverage:GetMessage(m) end
local function Diag(m) return addon.WindowCoverage:GetMessage(m, true) end
local function Contains(message, text)
    assert(message and message:find(text, 1, true), tostring(message) .. " missing " .. text)
end

-- Real mixed-height scenario, with signed monitor coordinates and a borderless client
-- positioned partly below and partly above the right-hand display.
local left, right = Rect(-210, -18, 1650, 2560), Rect(1440, 370, 2560, 1440)
local m = Metrics(2880, 1900, Rect(0, 0, 1440, 1900), Rect(1440, 0, 1440, 1900))
Load(2880, 1900, {left, right})
Contains(Wizard(m), "Workspace extends beyond the displays (Bottom 370 px, Top 90 px).")
Contains(Diag(m), "WoW window extends beyond the displays (Bottom 370 px, Top 90 px).")
m.workspacePixelBottom, m.workspacePixelHeight = 371, 1438
Contains(Wizard(m), "The layout is fully on-screen.")
Contains(Wizard(m), "WoW window extends beyond the displays (Bottom 370 px, Top 90 px).")
assert(not Wizard(m):find("Workspace extends", 1, true))
-- A second load after moving at identical dimensions changes both indications.
Load(2880, 1900, {left, Rect(1440, 150, 2560, 1920)})
m.workspacePixelBottom, m.workspacePixelHeight = 0, 1900
Contains(Wizard(m), "Workspace extends beyond the displays (Bottom 150 px).")
Load(2880, 1900, {left, Rect(1440, -740, 2560, 2560)})
Contains(Wizard(m), "Workspace extends beyond the displays (Top 80 px).")
Load(2880, 1900, {left, Rect(1440, -600, 2560, 2560)})
Contains(Wizard(m), "The layout is fully on-screen.")
assert(not Diag(m):find("extends beyond", 1, true))

-- Adjacent, overlapping and mirrored displays jointly cover a region; the
-- seam may be inside Mainhand and a second monitor may only cover its corner.
Load(1000, 600, {Rect(0, 0, 550, 900), Rect(550, 190, 450, 460), Rect(550, -60, 450, 250)})
m = Metrics(1000, 600, Rect(0, 0, 700, 600), Rect(700, 0, 300, 600))
Contains(Diag(m), "fully on-screen")
Load(1000, 600, {Rect(-25, -25, 800, 700), Rect(700, 0, 300, 600), Rect(700, 0, 300, 600)})
Contains(Wizard(m), "fully on-screen")
-- Uncalibrated ordinary window uses the actual surface alone, including two clipped edges and all-outside.
m = Metrics(1000, 600)
Load(1000, 600, {Rect(42, -400, 1400, 950)})
Contains(Wizard(m), "WoW window extends beyond the displays (Left 42 px, Top 50 px).")
Load(1000, 600, {Rect(-300, -400, 270, 950)})
Contains(Diag(m), "WoW window is entirely outside the displays.")
-- Stacked, narrower top screen leaves left/right edges of the upper workspace clipped.
Load(1000, 600, {Rect(0, -300, 1000, 600), Rect(35, 300, 900, 600)})
m = Metrics(1000, 600, Rect(0, 0, 1000, 300), Rect(0, 300, 1000, 300))
Contains(Wizard(m), "Workspace extends beyond the displays (Left 35 px, Right 65 px).")
-- A hole in the monitor union is not a left/right edge overhang.
Load(1000, 600, {Rect(0, 0, 400, 600), Rect(460, 0, 540, 600)})
m = Metrics(1000, 600)
Contains(Wizard(m), "WoW window crosses a gap between displays.")
assert(not Wizard(m):find("extends beyond", 1, true))

-- Evidence is fresh at UI load; time passing alone does not make it live.
Load(1000, 600, {Rect(0, 0, 1000, 600)}, 45)
now = now + 900
Contains(Wizard(m), "last UI load")
m.physicalHeight = 601
Contains(Wizard(m), "needs a new measurement")
m.physicalHeight = 600
Load(1000, 600, {Rect(0, 0, 1000, 600)}, 46)
Contains(Diag(m), "needs a new measurement")
Load(1000, 600, {Rect(0, 0, 1000, 600)}, -6)
Contains(Diag(m), "needs a new measurement")
Load(1000, 600, {Rect(0, math.huge, 1000, 600)})
Contains(Wizard(m), "needs a new measurement")
Load(1000, 600, {})
Contains(Wizard(m), "needs a new measurement")
Load()
assert(not Wizard(m))
Contains(Diag(m), "did not supply")
Load(1000, 600, {Rect(0, 0, 1000, 600)})
m.companionTopology = true
assert(not Wizard(m) and not Diag(m))
m = Metrics(1000, 600, Rect(0, 0, 500, 600), Rect(500, 108, 500, 492))
m.companionTopology, m.manualCanvas = true, false
preference, method = "EXACT", "COMPANION"
Load(1000, 600, {Rect(-800, -200, 1300, 1100), Rect(500, 100, 850, 800)})
assert(not Wizard(m) and not Diag(m)) -- the intentional void below the workspace is empty
Load(1000, 600, {Rect(-800, -157, 1300, 1100), Rect(500, 143, 850, 800)})
Contains(Wizard(m), "Workspace extends beyond the displays (Bottom 35 px).")
Contains(Diag(m), "Workspace extends beyond the displays (Bottom 35 px).")
m.companionTopology = false
preference, method = "AUTO", "COMPANION"
assert(not Wizard(m))
preference = "EXACT"
assert(not Diag(m))
preference = "MANUAL"
Contains(Wizard(m), "WoW window extends beyond the displays (Bottom 143 px).")
print("Manual window coverage passed")
