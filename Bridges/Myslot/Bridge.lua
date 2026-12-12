-- Myslot bridge (built into Offhand).
-- Myslot opens its import/export window on UIParent's centre, which with Offhand is the seam
-- between monitors. The window has no global name; Myslot keeps it in its private addon table
-- and publishes it as LibStub("Myslot-5.0").MainFrame once the addon has loaded (gui.lua,
-- anchored CENTER 0,0 once at file load, movable, position not saved).
-- This file moves it to the centre of the game rectangle while it still sits at Myslot's default
-- (or where this file last put it).
-- Left alone: a window the player dragged. Also left alone, because no global or LibStub path
-- reaches them: Myslot's own confirmation and input dialog (gui.lua, TOP 0,-135, used instead of
-- StaticPopup), the import progress bar (gui.lua, CENTER) and the Gamepad UI options window
-- (options.lua, CENTER); they still open on the seam. The options page in the Settings panel,
-- the drop-down menu and the minimap button need nothing.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("Myslot") then return end

-- The main window, nil until Myslot registers Myslot-5.0 (its ADDON_LOADED handler, gui.lua).
local function mainFrame()
    local stub = _G.LibStub
    if type(stub) ~= "table" then return nil end
    local ok, lib = pcall(stub, "Myslot-5.0", true)
    if not ok then return nil end
    local frame = type(lib) == "table" and lib.MainFrame
    if type(frame) ~= "table" or type(frame.GetPoint) ~= "function" then return nil end
    return frame
end

-- frame label -> { point, relativePoint, x, y, get }: Myslot's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    MyslotMainFrame = { "CENTER", "CENTER", 0, 0, get = mainFrame },   -- gui.lua (MySlot.MainFrame, LibStub("Myslot-5.0").MainFrame)
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("MyslotAnchors", fitter)
end

if Shared.Register("Myslot", bridge, fitter) then bridge:Refresh("load") end
