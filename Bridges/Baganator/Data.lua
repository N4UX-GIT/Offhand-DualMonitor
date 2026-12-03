-- Baganator data bridge (built into Offhand). Facts only: no frame, hook or timer.
-- Baganator owns its backpack anchor and also clears IsUserPlaced on drag, so automatic popup
-- recovery leaves its backpack roots alone (frame rule preservePopup). Baganator derives the
-- names of every child region from the backpack root, so a prefix match alone also catches
-- title text, textures and buttons; its actual backpack roots are direct UIParent children.
-- Those root name patterns are shared in the Baganator bridge namespace (backpackRoots) with
-- the bag persistence provider in Bags.lua beside this file.
-- Addon window catalog: its backpack, under Offhand's dedicated bag position, close and
-- reload handling.
-- Bag facts: it replaces the bags while the Baganator or Baginator global exists (hud.bags,
-- order 30), is a bag owner in the compatibility report when loaded or present (report.bags,
-- order 30, part of the bags-conflict id), and restores its own roots, so the generic reload
-- bag reopen stands aside while its global exists (bags.selfRestoring). Its root and child
-- names (also the Baginator and BGR spellings) join the bag namespace scans of the reload
-- reopen (bagNamespace.openScan), the logout open-state capture (bagNamespace.logoutScan,
-- without BGR) and the single-screen recovery anchor (bagNamespace.recoveryAnchor,
-- unanchored); its backpack roots, Baginator and BGR are reload bag roots (bagRestorable),
-- and its backpack roots keep their open state in the custom bag workspace record
-- (customBagRoot). That record keeps its stored key baganatorWorkspacePanels (setting
-- customBagWorkspacePanels), which the EllesmereUI bag shares.
-- Registered on every client, like the check it replaces.
-- A Baganator global is not always Baganator: while Baganator is off, DaylightUI_Bags puts a
-- stand-in table there (marked DaylightUI = true) so Baganator plugins draw on its own bags.
-- Every global test here and in Bags.lua skips that stand-in (IsVendorGlobal, shared in the
-- bridge namespace), so DaylightUI's bags are not reported as Baganator.

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or API.BRIDGE_CONTRACT ~= 1 or type(API.RegisterAddonData) ~= "function" then return end

local BACKPACK_ROOTS = { "^Baganator_SingleViewBackpackViewFrame", "^Baganator_CategoryViewBackpackViewFrame" }

-- True while the Baganator global is Baganator's own, not another addon's stand-in for its
-- plugin API. Returns exactly true or false (a detector's active test).
local function IsVendorGlobal()
    local vendor = _G.Baganator
    if vendor == nil then return false end
    return not (type(vendor) == "table" and rawget(vendor, "DaylightUI") == true)
end

if type(API.GetBridgeNamespace) == "function" then
    local namespace = API.GetBridgeNamespace("Baganator")
    namespace.backpackRoots = BACKPACK_ROOTS
    namespace.IsVendorGlobal = IsVendorGlobal
end

-- A loaded Baganator always counts; its global alone counts unless it is a stand-in.
local function IsPresent()
    local query = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    if type(query) == "function" and query("Baganator") then return true end
    return IsVendorGlobal()
end

API.RegisterAddonData("Baganator", {
    ownership = {
        { role = "hud.bags", name = "Baganator", order = 30,
            detect = { anyOf = { { global = "Baganator", active = IsVendorGlobal }, { global = "Baginator" } } } },
        { role = "report.bags", name = "Baganator", order = 30,
            detect = { present = "Baganator", active = IsPresent } },
        { role = "bags.selfRestoring", name = "Baganator",
            detect = { global = "Baganator", active = IsVendorGlobal } },
    },
    frameRules = {
        preservePopup = {
            { patterns = BACKPACK_ROOTS, parent = "UIParent" },
        },
        ["bagNamespace.openScan"] = { { patterns = { "^Baganator", "^Baginator", "^BGR" } } },
        ["bagNamespace.logoutScan"] = { { patterns = { "^Baganator", "^Baginator" } } },
        ["bagNamespace.recoveryAnchor"] = { { patterns = { "Baganator", "Baginator" } } },
        bagRestorable = {
            { patterns = { "^Baganator_SingleViewBackpackViewFrame", "^Baganator_CategoryViewBackpackViewFrame",
                "^Baginator", "^BGR" } },
        },
        customBagRoot = { { patterns = { "^Baganator_.*BackpackViewFrame" } } },
    },
    settings = {
        customBagWorkspacePanels = { store = "profile", legacyKey = "baganatorWorkspacePanels" },
    },
    catalogs = {
        Baganator = {
            backpack = {position = "adapter", close = "bag-adapter", restoreOpen = "adapter"},
        },
    },
})
