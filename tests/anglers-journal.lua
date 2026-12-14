-- Settings from AnglersJournal 1.5.0 and 1.5.1, UI/Sections/Journal.lua
-- and UI/Components.lua. Exercise the real popup fitting and bridge registry.
local metrics, combat, opens, writes = nil, false, 0, 0
UIParent = {GetEffectiveScale = function() return 0.8 end, GetHeight = function() return 1500 end}
InCombatLockdown = function() return combat end
local callbacks = {}
CreateFrame = function()
    return {RegisterEvent = function(_, e) assert(e == "PLAYER_REGEN_ENABLED") end,
        SetScript = function(_, script, fn) assert(script == "OnEvent"); callbacks.afterCombat = fn end}
end
local addon = {modules = {}, db = {enabled = true}, Viewport = {GetMetrics = function() return metrics end}}
assert(loadfile("Core/AddonResilience.lua"))("Offhand", addon)
assert(loadfile("Core/Bridges.lua"))("Offhand", addon)
assert(loadfile("Core/PopupBounds.lua"))("Offhand", addon)
addon.API.RegisterGeometryCallback = function(_, fn) callbacks.geometry = fn end
addon.API.RegisterWorkspaceGeometryCallback = function(_, fn) callbacks.workspace = fn end
local frame = {point = {"TOPLEFT", UIParent, "TOPLEFT", 16, -104}, scale = 1, shown = false}
function frame:GetEffectiveScale() return self.scale * UIParent:GetEffectiveScale() end
function frame:GetWidth() return 670 end
function frame:GetHeight() return 508 end
function frame:GetLeft() return self.point[4] end
function frame:GetTop()
    return (self.point[3] == "TOPLEFT" and UIParent:GetHeight() / self.scale or 0) + self.point[5]
end
function frame:GetRight() return self:GetLeft() + self:GetWidth() end
function frame:GetBottom() return self:GetTop() - self:GetHeight() end
function frame:GetPoint() return unpack(self.point) end
function frame:GetNumPoints() return self.point and 1 or 0 end
function frame:GetParent() return UIParent end
function frame:IsForbidden() return false end
function frame:IsProtected() return false end
function frame:IsMovable() return false end
function frame:IsShown() return self.shown end
function frame:ClearAllPoints() assert(not combat); self.point = nil end
function frame:SetPoint(...) assert(not combat); self.point = {...}; writes = writes + 1 end
UISpecialFrames = {"AnglersJournalFrame"}
AnglersJournal = {UI = {Open = function()
    opens = opens + 1
    AnglersJournalFrame = frame
    frame.shown = true
end}}
hooksecurefunc = function(owner, key, callback)
    assert(not combat and owner == AnglersJournal.UI and key == "Open")
    local original = owner[key]
    owner[key] = function(...) original(...); callback(...) end
end
local function Topology(game, workspace)
    metrics = {isSpanned = true, gameLeft = game[1], gameRight = game[2], gameBottom = game[3], gameTop = game[4],
        workspaceLeft = workspace[1], workspaceRight = workspace[2], workspaceBottom = workspace[3], workspaceTop = workspace[4]}
end
local function Inside(bounds)
    local h = addon.API.GetOptionsWindowHelpers()
    local l, r, t, b = h.FrameBounds(frame)
    return h.Fits(l, r, t, b, unpack(bounds))
end
Topology({0, 1700, 0, 900}, {1700, 2500, 0, 1500})
assert(loadfile("Bridges/AnglersJournal/Bridge.lua"))("Offhand", addon)
assert(writes == 0 and not AnglersJournalFrame, "a closed uncreated book must be left alone")
assert(addon.Bridges:GetInventoryWindows("AnglersJournal").AnglersJournalFrame)
assert(addon.Bridges:MatchFrame("preservePopup", frame, "AnglersJournalFrame"))
AnglersJournal.UI:Open("journal")
assert(opens == 1 and writes == 1 and Inside({0,1700,900,0}), "first open above short Mainhand must recover the book")
callbacks.geometry()
assert(writes == 1, "an unchanged recovery must not repeat writes")
Topology({0, 1700, 0, 800}, {0, 900, 800, 1500})
callbacks.workspace()
assert(writes == 2 and frame.point[3] == "TOPLEFT" and Inside({0,900,1500,800}),
    "when the original becomes fully visible on the upper workspace, restore it")
AnglersJournal.UI:Open("journal")
assert(writes == 2, "a fully visible stock journal on the workspace must remain there")
Topology({0, 1600, 0, 1500}, {1600, 2300, 0, 900})
callbacks.geometry()
assert(writes == 2 and Inside({0,1600,1500,0}), "a fully visible stock journal on Mainhand must remain there")
Topology({500, 2200, 0, 1200}, {0, 500, 0, 1500})
combat = true
AnglersJournal.UI:Open("journal")
assert(writes == 2, "opening during combat must not change anchors")
combat, frame.scale = false, 1.15
callbacks.afterCombat()
assert(writes == 3 and Inside({500,2200,1200,0}) and frame.scale == 1.15,
    "a narrow workspace must recover the complete book on Mainhand at vendor scale")
metrics = nil
callbacks.geometry()
assert(writes == 4 and frame.point[3] == "TOPLEFT" and frame.point[4] == 16 and frame.point[5] == -104,
    "unspanning must return the original vendor anchor")
Topology({500, 1100, 0, 510}, {0, 500, 0, 1500})
callbacks.geometry()
assert(writes == 4, "a smaller Mainhand cannot take an oversize book")
-- The 600-unit Mainhand cannot hold the 670-unit book. Its native top-left
-- extends above the shorter, 950-unit-wide workspace, which can hold it.
frame.scale = 1
Topology({950, 1550, 0, 1500}, {0, 950, 0, 950})
callbacks.geometry()
assert(Inside({0,950,950,0}) and frame.scale == 1, "recover onto a workspace when Mainhand is too narrow")
local workspaceWrites = writes
callbacks.geometry()
assert(writes == workspaceWrites, "rechecking an already usable alternate screen should not write")
metrics = nil
callbacks.geometry()
assert(frame.point[3] == "TOPLEFT" and frame.point[4] == 16 and frame.point[5] == -104,
    "workspace fallback must restore the stock anchor on unspan")

Topology({0, 490, 0, 700}, {490, 900, 0, 950})
metrics.workspaceRegions = {
    {id="small", x=490, y=0, width=410, height=950},
    {id="third", x=900, y=610, width=670, height=508},
}
metrics.primaryWorkspaceRegion = "small"
callbacks.workspace()
assert(Inside({900,1570,1118,610}), "the third monitor must fit the whole book even with no room for padding")
-- Losing the only viable monitor must release the previously owned position.
metrics.workspaceRegions[2] = nil
callbacks.workspace()
assert(frame.point[3] == "TOPLEFT" and frame.point[4] == 16 and frame.point[5] == -104,
    "when no display can fit the book, release a stale alternate-display recovery")
local noFitWrites = writes
callbacks.workspace()
assert(writes == noFitWrites, "no-fit topology must not churn or change vendor scale")
-- Prefer the designated primary workspace over an earlier fitting secondary
-- when both could recover a stock book. Later priorities must not cause churn.
metrics.workspaceRegions = {
    {id="earlier", x=490, y=0, width=890, height=1050},
    {id="primary", x=1380, y=100, width=900, height=1150},
}
metrics.primaryWorkspaceRegion = "primary"
callbacks.workspace()
assert(Inside({1380,2280,1250,100}), "the designated primary workspace should win when multiple alternates fit")
metrics.primaryWorkspaceRegion = "earlier"
callbacks.geometry()
assert(Inside({1380,2280,1250,100}), "keep a recovered book visible instead of moving it on a priority change")
frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 80, -85)
local customWrites = writes
callbacks.geometry()
metrics = nil
callbacks.geometry()
assert(writes == customWrites and frame.point[4] == 80,
    "an external anchor must survive refresh and unspan")
assert(UISpecialFrames[1] == "AnglersJournalFrame" and not frame:IsMovable() and not next(addon.Bridges.errors))
print("PASS: Angler's Journal first open, mixed/stacked containment, combat, custom anchors and restoration")
