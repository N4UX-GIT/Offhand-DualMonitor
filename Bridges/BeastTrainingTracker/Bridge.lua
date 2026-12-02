local _, Offhand = ...
local API = Offhand and Offhand.API
local Shared = API and API.GetBridgeNamespace and API.GetBridgeNamespace("Shared")
if not Shared or not Shared.Available or not Shared.Available("BeastTrainingTracker") then return end

-- Alerts.lua reuses this button for learned ranks, special tames and journal awards.
local fitter = Shared.NewAnchorFitter({
    BeastTrainingTrackerToast = { "TOP", "TOP", 0, -170, onShow = function(frame)
        if Offhand.AddonScanner then
            Offhand.AddonScanner:AlertShown("BeastTrainingTracker", "BeastTrainingTrackerToast", frame)
        end
    end },
}, API.IsPopupRedirectEnabled)

local bridge = { defaultAnchorsOnly = true, placementFiles = {BeastTrainingTrackerToast = "alerts.lua"} }

function bridge:GetDefaultPlacement(name)
    return fitter:Holds(name)
end

function bridge:Refresh()
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("BeastTrainingTrackerAnchors", fitter)
end

if Shared.Register("BeastTrainingTracker", bridge, fitter) then bridge:Refresh() end
