-- LibUIDropDownMenu bridge (built into Offhand).
-- LibUIDropDownMenu-4.0 (LibUIDropDownMenu.lua, embedded by Atlas, Gargul, NovaInstanceTracker,
-- MobInfo2, ForeverAurasOptions and others) ships its own copy of Blizzard's dropdown menus: the
-- lists are global frames L_DropDownList1 .. L_DropDownList<L_UIDROPDOWNMENU_MAXLEVELS>
-- (create_DropDownButtons, lib:UIDropDownMenu_CreateFrames), opened by lib:ToggleDropDownMenu, which
-- anchors the list and shows it in the same call and also serves lib:EasyMenu and every submenu.
-- It picks the side of a list from the whole screen, and UIParent spans every monitor with Offhand,
-- so a menu opened near the game monitor's inner edge spills across the seam or onto the next
-- monitor. Offhand core only knows Blizzard's own DropDownList frames.
-- This file finds the library through LibStub and post-hooks lib:ToggleDropDownMenu. After each
-- toggle every shown list is queued with QueuePopupBounds and spillOnly, so Offhand moves it one
-- frame later only when the pointer is on the game monitor and the list crosses an edge of the
-- game rectangle. Only major version 4.0 was found in the addons read; no copy defines a global
-- toggle function.
-- The library is embedded, so this file registers on every Forever client and looks the library
-- up through LibStub until it is found. A newer copy redefines ToggleDropDownMenu on the same
-- table and raises its minor version, so the hook key carries the minor and a non-tick refresh
-- hooks it again.
-- Nothing is replaced, nothing is moved here and nothing is saved.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.IsForever) ~= "function" or not Shared.IsForever() then return end

local MAJOR = "LibUIDropDownMenu-4.0"
local LIST_PREFIX = "L_DropDownList"   -- LibUIDropDownMenu.lua creatre_DropDownList names

local bridge = {}

local lib, minor                     -- the library once found, and its minor version
local hookedKey                      -- the HookOnce key of the hook in place
local hooks, queued = 0, 0

-- The lists exist from 1 up to L_UIDROPDOWNMENU_MAXLEVELS without a gap; the library adds levels
-- as a menu needs them, so this walks the names until one is missing.
local function queueLists()
    if type(API.QueuePopupBounds) ~= "function" then return end
    local level = 1
    local list = _G[LIST_PREFIX .. level]
    while type(list) == "table" do
        if not (list.IsForbidden and list:IsForbidden()) and type(list.IsShown) == "function" and list:IsShown()
            and API.QueuePopupBounds(list, nil, nil, true) then
            queued = queued + 1
        end
        level = level + 1
        list = _G[LIST_PREFIX .. level]
    end
end

local function hookLibrary()
    local key = "LibUIDropDownMenu:" .. tostring(minor)
    if key == hookedKey then return end
    if Shared.HookOnce(lib, "ToggleDropDownMenu", key, queueLists) then
        hookedKey = key
        hooks = hooks + 1
    end
end

local function lookup(full)
    if lib and not full then return true end
    if type(LibStub) ~= "table" and type(LibStub) ~= "function" then return lib ~= nil end
    local ok, found, version = pcall(LibStub, MAJOR, true)
    if ok and type(found) == "table" then lib, minor = found, version end
    return lib ~= nil
end

function bridge:Refresh(reason)
    local full, first = reason ~= "tick", lib == nil
    if not lookup(full) then return end
    if full or first then pcall(hookLibrary) end
end

function bridge:GetDiagnostics()
    return "LibUIDropDownMenuHooks=" .. tostring(hooks) .. " LibUIDropDownMenuQueued=" .. tostring(queued)
end

if Shared.Register("LibUIDropDownMenu", bridge) then bridge:Refresh("load") end
