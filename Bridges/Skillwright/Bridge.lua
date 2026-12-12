-- Skillwright bridge (built into Offhand).
-- Skillwright opens its guide and the YippYapp settings window of its embedded LibForever-1.0
-- on UIParent's centre, which with Offhand is the seam between monitors:
-- - the guide SkillwrightFrame (UI/Window.lua Build: CENTER 260,40; SW.Anchor puts it back
--   there on every SW.ShowWindow and while it is shown, unless it is attached or saved),
-- - the settings window LibForeverWelcome (Libs/LibForever-1.0/Welcome.lua: CENTER 0,40, no
--   saved spot, so it opens there every session).
-- This file moves each of them to the same spot of the game rectangle while it still sits at
-- the addon's default (or where this file last put it).
-- Left alone: a guide the player dragged (UI/Window.lua SW.Anchor restores SkillwrightDB.pos as
-- TOPLEFT on UIParent's BOTTOMLEFT, saved only by the drag in Libs/LibForever-1.0/Windows.lua);
-- a guide attached beside ProfessionsFrame (UI/Window.lua AttachBeside anchors it to that
-- frame, which core places); the side-by-side and cascade spot LibForever gives a window shown
-- first while another of its windows is open (Libs/LibForever-1.0/Windows.lua Place, worked
-- out against the whole span); everything parented to ProfessionsFrame, AuctionHouseFrame or
-- the Settings canvas. The guide's left or right choice beside the profession window tests
-- UIParent:GetWidth() (UI/Window.lua AttachBeside), so at the game monitor's right edge it
-- attaches on the next monitor instead of flipping left.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("Skillwright") then return end

-- frame name -> { point, relativePoint, x, y }: the addon's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    SkillwrightFrame = { "CENTER", "CENTER", 260, 40, refit = true },  -- UI/Window.lua Build, SW.Anchor
    LibForeverWelcome = { "CENTER", "CENTER", 0, 40 },                 -- Libs/LibForever-1.0/Welcome.lua Build
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("SkillwrightAnchors", fitter)
end

if Shared.Register("Skillwright", bridge, fitter) then bridge:Refresh("load") end
