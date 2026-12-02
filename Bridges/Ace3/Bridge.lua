-- Ace3 bridge (built into Offhand).
-- AceGUI-3.0 is a library embedded in many addons. Its two top-level containers, "Frame"
-- (AceGUIContainer-Frame.lua) and "Window" (AceGUIContainer-Window.lua), build an unnamed frame on
-- UIParent and, while no dragged position is stored, centre it with one anchor: ApplyStatus does
-- SetPoint("CENTER") (Frame) or SetPoint("CENTER", UIParent, "CENTER") (Window). With Offhand,
-- UIParent spans every monitor, so every options window AceConfigDialog-3.0 opens, and every window
-- an addon builds from these containers, opens on the seam between monitors.
-- This file post-hooks AceGUI:RegisterAsContainer (AceGUI-3.0.lua), which each container's
-- Constructor calls, and gives every new Frame or Window a CENTER 0,0 spot on the shared fitter:
-- while the window is still at that centre (or where the fitter last put it) it is moved to the
-- centre of the game rectangle, also as it shows. Widgets are pooled and re-centred on reuse; the
-- spot stays. Windows built before the hook are known only through AceConfigDialog's OpenFrames.
-- AceConfigDialog's confirm popup (AceConfigDialog-3.0.lua: .popup, CENTER on UIParent) gets the
-- same CENTER 0,0 spot.
-- A window the player dragged or resized has two anchors (TOP and LEFT, from its status table) and
-- is left alone, and so is every other container type (groups, tabs, scroll frames).
-- The library is embedded, so this file registers on every Forever client and looks AceGUI up
-- through LibStub until it is found. A newer copy that loads later redefines RegisterAsContainer
-- on the same table, so a non-tick refresh hooks it again when the function changed.
-- Nothing is replaced and nothing is saved.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.IsForever) ~= "function" or not Shared.IsForever() then return end

local fitter = Shared.NewAnchorFitter({})
local bridge = {}

local WINDOW_TYPES = { Frame = true, Window = true }

local known = setmetatable({}, { __mode = "k" })
local count = 0
local gui, guiMinor, hooked

-- ---------------------------------------------------------------------
-- Spots for AceGUI windows
-- ---------------------------------------------------------------------

-- Gives a Frame or Window container's frame one CENTER 0,0 spot (watched and fitted at once);
-- returns its label, or nil.
local function adopt(widget)
    if type(widget) ~= "table" then return nil end
    local kind, frame = widget.type, widget.frame
    if not WINDOW_TYPES[kind] or type(frame) ~= "table" or type(frame.GetPoint) ~= "function" then return nil end
    if known[frame] then return nil end
    known[frame] = true
    count = count + 1
    local label = "AceGUI " .. kind .. " " .. count
    fitter:Add(label, { "CENTER", "CENTER", 0, 0, get = function() return frame end })   -- AceGUIContainer-Frame.lua, AceGUIContainer-Window.lua
    return label
end

-- The Constructor calls RegisterAsContainer before OnAcquire places and shows the frame, so
-- adding the spot only hooks OnShow; a Window built already shown is fitted on the next frame.
local function onContainer(_, widget)
    pcall(function()
        local label = adopt(widget)
        if not label then return end
        if C_Timer and C_Timer.After then C_Timer.After(0, function() fitter:Fit(label) end) end
    end)
end

-- AceConfigDialog-3.0.lua keeps the Frame it opened per app in OpenFrames ([appName] = widget), and
-- its confirm popup in .popup (built once, hidden, at CENTER on UIParent, never re-anchored).
local function readDialog()
    local ok, dialog = pcall(LibStub, "AceConfigDialog-3.0", true)
    if not ok or type(dialog) ~= "table" then return end
    if type(dialog.OpenFrames) == "table" then
        for _, widget in pairs(dialog.OpenFrames) do adopt(widget) end
    end
    local popup = dialog.popup
    if type(popup) == "table" and type(popup.GetPoint) == "function" and not known[popup] then
        known[popup] = true
        -- A newer popup takes the spot over, so it is set here rather than added.
        fitter.spots["AceConfigDialog popup"] = { "CENTER", "CENTER", 0, 0, get = function() return popup end }   -- AceConfigDialog-3.0.lua
    end
end

-- ---------------------------------------------------------------------
-- The library
-- ---------------------------------------------------------------------

local function findLibrary()
    if type(LibStub) ~= "table" and type(LibStub) ~= "function" then return end
    local ok, lib, minor = pcall(LibStub, "AceGUI-3.0", true)
    if not ok or type(lib) ~= "table" then return end
    gui, guiMinor = lib, minor
    -- hooksecurefunc swaps the field for its wrapper: a different value means a newer copy replaced it.
    if type(lib.RegisterAsContainer) ~= "function" or lib.RegisterAsContainer == hooked then return end
    hooksecurefunc(lib, "RegisterAsContainer", onContainer)
    hooked = lib.RegisterAsContainer
end

-- ---------------------------------------------------------------------
-- Bridge
-- ---------------------------------------------------------------------

function bridge:Refresh(reason)
    if not gui or reason ~= "tick" then pcall(findLibrary) end
    if gui and reason ~= "tick" then pcall(readDialog) end
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    local minor = type(guiMinor) == "number" and tostring(guiMinor) or "-"
    return Shared.Describe("Ace3Anchors", fitter) .. " Ace3Lib=" .. minor
end

if Shared.Register("Ace3", bridge, fitter) then bridge:Refresh("load") end
