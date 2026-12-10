-- Auctioneer bridge (built into Offhand).
-- The Auctioneer suite (folders !Swatter, Stubby, Auc-Advanced or Auctioneer, Enchantrix, Informant) opens a few
-- windows on UIParent's centre or top, which with Offhand is the seam between monitors:
-- - Swatter's error window SwatterErrorFrame (!Swatter/Swatter.lua: CENTER 0,0, movable, never
--   saved; with autoshow on it opens by itself on the first error),
-- - Configator's help window ConfigatorHelpFrame (Libs/Configator/Configator.lua, one copy in
--   each of Auctioneer, Enchantrix and Informant, the first loaded wins: CENTER 0,0, never saved),
-- - the Enchantrix auto-disenchant prompt (Enchantrix/EnxAutoDisenchant.lua initUI: an unnamed
--   frame, TOP 0,-100, movable, never saved), reached through its named item button
--   AutoDisenchantPromptItem,
-- - the two file-version warnings, Enchantrix_Manifest.messageFrame (Enchantrix/EnxManifest.lua)
--   and Informant.Manifest.messageFrame (Informant/InfManifest.lua), unnamed, CENTER 0,150.
-- This file moves each of them to the same spot of the game rectangle while it still sits at
-- the addon's default (or where this file last put it). The prompt holds a secure button, so
-- the shared fitter never moves it in combat.
-- Installed Auc-Advanced depends on Stubby, Informant and Enchantrix. Enchantrix
-- can load on demand. Look up each frame on refresh so late-created windows are included.
-- Left alone: the Configator settings windows ConfigatorDialog_<n> (Configator.lua lib:Create)
-- and the Informant window InformantFrame (Informant/InfMain.lua onQuit). Both save their
-- current spot at every logout, dragged or not, as absolute coordinates under another anchor
-- (configator.left/top for TOPLEFT on BOTTOMLEFT; InformantConfig.position from GetCenter for
-- CENTER on BOTTOMLEFT), and their default is no saved value at all, so a moved window would be
-- saved as the player's choice and the shared fitter's saved option cannot undo it. They stay
-- where the addon puts them. Also left alone: the SlideBar dock (SlideBar/SlideMain.lua
-- lib.ApplyLayout re-anchors it to an edge of the whole span with offsets that change with its
-- state); the scan progress bar and the DealFinder and Appraiser panels (children of
-- AuctionHouseFrame); tooltips, the select-box menu and the Enchantrix minimap button.
-- Read from github.com/NoobyGains/Auctioneer-Forever, an unofficial Forever port; the bridge
-- only acts on frames with exactly these names, table paths and default anchors.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" then return end
local swatter = Shared.Available("!Swatter")
local stubby = Shared.Available("Stubby")
if not (swatter or stubby) then return end

local function frameOrNil(frame)
    if type(frame) == "table" and frame ~= UIParent and type(frame.GetPoint) == "function" then return frame end
    return nil
end

-- Enchantrix_Manifest.messageFrame: made on the first manifest.ShowMessage (EnxManifest.lua).
local function enchantrixMessage()
    local manifest = _G.Enchantrix_Manifest
    return type(manifest) == "table" and frameOrNil(manifest.messageFrame) or nil
end

-- Informant.Manifest.messageFrame: made on the first manifest.ShowMessage (InfManifest.lua).
local function informantMessage()
    local informant = _G.Informant
    local manifest = type(informant) == "table" and informant.Manifest
    return type(manifest) == "table" and frameOrNil(manifest.messageFrame) or nil
end

-- The prompt has no name; its item button AutoDisenchantPromptItem does and is its direct child.
local function disenchantPrompt()
    if InCombatLockdown() then return nil end  -- the prompt owns AutoDEPromptYes, a secure action button
    local item = _G.AutoDisenchantPromptItem
    if type(item) ~= "table" or type(item.GetParent) ~= "function" then return nil end
    return frameOrNil(item:GetParent())
end

-- frame name -> { point, relativePoint, x, y }: the addon's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    SwatterErrorFrame = { "CENTER", "CENTER", 0, 0 },                                      -- !Swatter/Swatter.lua
    ConfigatorHelpFrame = { "CENTER", "CENTER", 0, 0 },                                    -- Libs/Configator/Configator.lua lib.help
    EnchantrixAutoDisenchantPrompt = { "TOP", "TOP", 0, -100, get = disenchantPrompt },    -- Enchantrix/EnxAutoDisenchant.lua initUI
    EnchantrixManifestMessage = { "CENTER", "CENTER", 0, 150, get = enchantrixMessage },   -- Enchantrix/EnxManifest.lua manifest.ShowMessage
    InformantManifestMessage = { "CENTER", "CENTER", 0, 150, get = informantMessage },     -- Informant/InfManifest.lua manifest.ShowMessage
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("AuctioneerAnchors", fitter)
end

if Shared.Register("Auctioneer", bridge, fitter, { "!Swatter", "Stubby", "Auc-Advanced", "Enchantrix", "Informant" }) then
    bridge:Refresh("load")
end
