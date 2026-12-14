-- ForeverAuras bridge (built into Offhand).
-- ForeverAuras (a WeakAuras fork) parents and anchors every display set to
-- "Screen" to one full-screen frame, WeakAurasFrame, which it fills UIParent
-- with (ForeverAuras.lua). With Offhand spanning UIParent across monitors, a
-- display placed at the screen centre lands on the seam between them and one
-- placed at a screen corner lands on a far monitor. While Offhand is spanned
-- this file anchors WeakAurasFrame to the game rectangle instead, so every
-- such display keeps its offsets but measures them from the game monitor; when
-- not spanned it gets ForeverAuras' own SetAllPoints(UIParent) back. The
-- client-saving notice (ClientSaveWarning.lua) fills UIParent the same way and
-- is handled the same way, so its centred panel shows on the game monitor.
-- Both go through the shared rect fitter. Neither is touched while something
-- else has re-anchored it, nor in combat while a protected frame hangs off it.
--
-- The options window opens at a spot ForeverAuras works out from the screen
-- width (TOP at half of GetScreenWidth(), OptionsFrame.lua), the seam. While it
-- is still exactly there (or where this file put it) it is moved to the top
-- centre of the game rectangle (a spot with a computed default and the TOP shift). The profiling window and report
-- (Profiling.xml, Profiling.lua) default to UIParent's centre and are fitted
-- the usual way. Displays anchored to UIParent itself ("UIParent" anchor), the
-- mouse and personal resource anchors, the minimap tooltip side and the
-- mover's centre lines are left alone. Dragged windows are left alone.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("ForeverAuras") then return end

-- frame name -> { point, relativePoint, x, y }: ForeverAuras' own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    WeakAurasProfilingFrame = { "CENTER", "CENTER", 0, 0 },    -- Profiling.xml (and its title bar's OnShow)
    WeakAurasProfilingReport = { "CENTER", "CENTER", 0, 0 },   -- Profiling.lua, while the profiling window is closed
})

-- The options window, TOP -> UIParent BOTTOMLEFT at half the screen width, is the top centre.
-- Its own fitter keeps its moves apart for the diagnostics.
local OPTIONS_DROP = 665 / 2   -- OptionsFrame.lua: yOffset = GetScreenHeight() - defaultHeight / 2
local options = Shared.NewAnchorFitter({
    ForeverAurasOptions = { "TOP", "BOTTOMLEFT", delta = "TOP", default = function()
        return UIParent:GetWidth() / 2, UIParent:GetHeight() - OPTIONS_DROP
    end },
})

-- The display parent and the client-saving notice: ForeverAuras.lua, ClientSaveWarning.lua.
local rect = Shared.NewRectFitter({ Region = "WeakAurasFrame", Notice = "ForeverAurasClientSaveNotice" }, "ForeverAuras")
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
    rect:Refresh()
    options:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("ForeverAurasAnchors", fitter) .. " " .. rect:Describe("ForeverAuras")
        .. " ForeverAurasOptions=" .. (options:Count() > 0 and "game" or "-") .. "/" .. tostring(options.moves)
end

if Shared.Register("ForeverAuras", bridge, fitter) then bridge:Refresh("load") end
