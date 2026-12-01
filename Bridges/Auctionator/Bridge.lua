-- Auctionator bridge (built into Offhand).
-- Auctionator's own dialogs (the edit box, the two confirm dialogs and the
-- money dialog of Source/Components/Dialogs.lua: "new shopping list", "delete
-- list", "post anyway" and the like) are named AuctionatorDialog1 to
-- AuctionatorDialog4 in the order they are first used, and each is anchored
-- once to the top-centre of UIParent, 135 down. With Offhand spanning UIParent
-- across monitors, that centre is the seam between them, so the dialog is
-- split in half. Any of them still at that spot is moved to the top-centre of
-- the game rectangle; all four share the same default, so the order they were
-- made in does not matter.
--
-- Everything else Auctionator shows is parented to Blizzard frames and follows
-- them: its tabs, buy, scan and status frames hang off AuctionFrame
-- (Source_LegacyAH/Core/Mixin.lua), its crafting buttons off TradeSkillFrame
-- and CraftFrame (Source_Classic, Source_Vanilla), its options pages off the
-- Settings panel (Source/Config/InitializeFrames.lua). Its StaticPopups are
-- Blizzard's, which Offhand core already handles. AuctionatorBagCacheFrame is
-- an invisible event frame. None of those are touched here.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("Auctionator") then return end

-- frame name -> { point, relativePoint, x, y }: Auctionator's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    AuctionatorDialog1 = { "TOP", "TOP", 0, -135 },   -- Source/Components/Dialogs.lua GenerateDialog
    AuctionatorDialog2 = { "TOP", "TOP", 0, -135 },   -- Source/Components/Dialogs.lua GenerateDialog
    AuctionatorDialog3 = { "TOP", "TOP", 0, -135 },   -- Source/Components/Dialogs.lua GenerateDialog
    AuctionatorDialog4 = { "TOP", "TOP", 0, -135 },   -- Source/Components/Dialogs.lua GenerateDialog
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("AuctionatorAnchors", fitter)
end

if Shared.Register("Auctionator", bridge, fitter) then bridge:Refresh("load") end
