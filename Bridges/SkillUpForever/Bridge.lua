-- SkillUp Forever bridge (built into Offhand).
-- SkillUp Forever draws almost everything inside the Professions window (its
-- tabs, pages, details bar and tooltips), which Offhand already places. Its one
-- window of its own, the shopping list (UI/ShoppingList.lua), is created on
-- first open with SetPoint("CENTER") on UIParent. With Offhand spanning
-- UIParent across monitors, that centre is the seam between them. While the
-- list is still at that spot (or where this file last put it) it is moved to
-- the centre of the game rectangle; its scale setting is taken into account.
-- A list the player dragged is left alone, and when not spanned the list goes
-- back to SkillUp Forever's own spot. The copy window hangs off the list and
-- follows it. Nothing SkillUp Forever saves is touched: it saves no window
-- position.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("SkillUpForever") then return end

-- frame name -> { point, relativePoint, x, y }: SkillUp Forever's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    SkillUpForeverShoppingList = { "CENTER", "CENTER", 0, 0 },   -- UI/ShoppingList.lua Create
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("SkillUpForeverAnchors", fitter)
end

if Shared.Register("SkillUpForever", bridge, fitter) then bridge:Refresh("load") end
