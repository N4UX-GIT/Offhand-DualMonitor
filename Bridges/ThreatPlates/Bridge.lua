-- Threat Plates bridge (built into Offhand).
-- Threat Plates draws on Blizzard's nameplate frames, so its plates follow the game world. The one
-- frame of its own that sits at a fixed spot of UIParent is the warning it shows at startup when
-- another nameplate addon (Plater, Platynator, KuiNameplates, ...) is enabled as well (Addon.lua
-- ShowIncompatibleAddonDialog): a 320 wide dialog anchored TOP -> UIParent TOP 0,-135. With Offhand,
-- UIParent spans every monitor, so that top centre is the seam between monitors and the warning is
-- split in half.
-- The dialog has no global name and Threat Plates keeps it in a local, so this file looks for it
-- once among UIParent's children (an unnamed DIALOG frame 320 wide whose text is the Threat Plates
-- warning) when the bridge loads and at the next refresh that is not a tick, never from a tick.
-- Threat Plates creates it while it initializes, before Offhand's bridges load. Once found, it is
-- moved to the top centre of the game rectangle while it is still at Threat Plates' own anchor.
-- Threat Plates' options (AceConfigDialog), its profile import/export window (AceGUI Frame,
-- Options.lua) and its script editor (AceGUI Window, Options.lua) are library windows and are not
-- handled here; its StaticPopups are handled by Offhand core.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("TidyPlates_ThreatPlates") then return end

local WIDE = 320                     -- Addon.lua: dialog:SetWidth(320)
local WARNING = "Threat Plates Warning"
local SEARCHES = 2                   -- the load refresh and the next refresh that is not a tick

local dialog
local searched = 0

local fitter = Shared.NewAnchorFitter({
    ["Incompatible addon warning"] = { "TOP", "TOP", 0, -135, get = function()   -- Addon.lua ShowIncompatibleAddonDialog
        return dialog
    end },
})
local bridge = {}

-- The anchor is not checked: the fitter checks it, and a moved dialog no longer matches.
local function isDialog(f)
    if type(f) ~= "table" or type(f.IsForbidden) ~= "function" or f:IsForbidden() then return false end
    if f:GetObjectType() ~= "Frame" or f:GetName() ~= nil then return false end
    if f:GetFrameStrata() ~= "DIALOG" then return false end
    local w = f:GetWidth()
    if type(w) ~= "number" or math.abs(w - WIDE) > 1 then return false end
    local text = f.Text
    if type(text) ~= "table" or type(text.GetText) ~= "function" then return false end
    local value = text:GetText()
    return type(value) == "string" and value:find(WARNING, 1, true) ~= nil
end

local function find()
    local ok, kids = pcall(function() return { UIParent:GetChildren() } end)
    if not ok or type(kids) ~= "table" then return end
    for i = #kids, 1, -1 do
        local good, yes = pcall(isDialog, kids[i])
        if good and yes then
            dialog = kids[i]
            return
        end
    end
end

function bridge:Refresh(reason)
    -- Never search from a tick: the search walks every UIParent child.
    if not dialog and reason ~= "tick" and searched < SEARCHES then
        searched = searched + 1
        pcall(find)
    end
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("ThreatPlatesAnchors", fitter) .. " ThreatPlatesWarning=" .. (dialog and "found" or "-")
end

if Shared.Register("ThreatPlates", bridge, fitter, { "TidyPlates_ThreatPlates" }) then bridge:Refresh("load") end
