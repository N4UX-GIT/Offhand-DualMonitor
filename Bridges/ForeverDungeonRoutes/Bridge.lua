-- Forever Dungeon Routes bridge (built into Offhand).
-- Forever Dungeon Routes places its windows from UIParent's centre, top and
-- top-right corner, which with Offhand is the seam between monitors or the far
-- monitor. Any of them still at the addon's own default spot is moved to the
-- same spot of the game rectangle; a window the player dragged is left alone.
--
-- Inside a dungeon the addon knows, the route window stands in for the world
-- map on the Offhand monitor: when the player enters with the world map open
-- there, the route window opens in the map's rectangle and the map is hidden
-- (a plain Hide, out of combat only); on leaving, the route window closes, gets
-- its own geometry back and the world map opens again. While in such a dungeon
-- the world map key toggles the route window instead, and the route window
-- stays open through Escape while it is on the Offhand monitor, like the map.
-- The addon's tables are only read (DR.currentKey, DR.db.window,
-- DR.db.lockWindow); its saved variables are never written. Setting
-- dungeonRoutesReplaceMap (/offhand dungeonmap on|off) turns the stand-in off.
-- Written against Forever Dungeon Routes 1.6.0; checked against 1.6.2. The boss
-- talk pop-up and the mark bar are from 1.8.0, the design chooser from 1.9.0
-- (read from its source).
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function"
    or not Shared.Available("ForeverDungeonRoutes") then return end

local ID = "ForeverDungeonRoutes"
local SETTING = "dungeonRoutesReplaceMap"
local FRAME = "ForeverDungeonRoutesFrame"
local KEY_BUTTON = "OffhandDungeonRoutesMapKey"
local KEY_CLICK = "CLICK " .. KEY_BUTTON .. ":LeftButton"
local MIN_W, MIN_H, DEFAULT_W, DEFAULT_H = 520, 320, 900, 480   -- Window.lua MIN_W, MIN_H, DEFAULT_W, DEFAULT_H
local SWAP_SECONDS = 8                 -- after entering, how long the world map may still be swapped out
local KEY_DEBOUNCE = 0.2

-- frame name -> { point, relativePoint, x, y }: the addon's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    ForeverDungeonRoutesFrame = { "CENTER", "CENTER", 0, 40 },          -- Window.lua restoreGeometry
    ForeverDungeonRoutesMini = { "TOPRIGHT", "TOPRIGHT", -24, -240 },   -- Window.lua restoreMiniGeometry
    ForeverDungeonRoutesTracker = { "TOPRIGHT", "TOPRIGHT", -40, -260 }, -- Tracker.lua build
    ForeverDungeonRoutesDialog = { "CENTER", "CENTER", 0, 120 },        -- Dialogs.lua build: SetPoint("CENTER", 0, 120) on its parent UIParent
    ForeverDungeonRoutesWeekly = { "TOP", "TOP", 0, -10 },              -- Weekly.lua build
    ForeverDungeonRoutesTalk = { "TOP", "TOP", 0, -150 },               -- BoardTools.lua buildToast (1.8.0): somebody explains a boss
    ForeverDungeonRoutesLooks = { "CENTER", "CENTER", 0, 20 },          -- LookChoice.lua build (1.9.0): choose a design, opens by itself once after login
})

local bridge = {
    data = {
        windows = {
            inventory = {
                ForeverDungeonRoutes = { "ForeverDungeonRoutesFrame", "ForeverDungeonRoutesMini",
                    "ForeverDungeonRoutesTracker", "ForeverDungeonRoutesDialog", "ForeverDungeonRoutesWeekly",
                    -- The mark bar (MarkBar.lua, 1.8.0) is listed, not placed: the addon opens it from the
                    -- route window and puts it under that window, wherever the window is.
                    "ForeverDungeonRoutesTalk", "ForeverDungeonRoutesMarks", "ForeverDungeonRoutesLooks" },
            },
        },
        -- The bridge places the route window itself while it stands in for the world map.
        frameRules = { preservePopup = { FRAME } },
        settings = { [SETTING] = { store = "profile", default = true } },
    },
}

-- ---------------------------------------------------------------------
-- State
-- ---------------------------------------------------------------------

local placed          -- { x, y, w, h } the route window was given in the map's rectangle
local adopted = false -- the route window was adopted (placed at most once) since it last showed
local hidingByBridge = false
local lastKey, swapUntil
local listening = false
local hooked = setmetatable({}, { __mode = "k" })
local keyButton, lastPress
local bound = {}      -- keys bound to the key button

local function Now()
    return type(GetTime) == "function" and GetTime() or 0
end

local function Combat()
    return InCombatLockdown and InCombatLockdown() and true or false
end

local function Ask(name)
    local fn = API[name]
    return type(fn) == "function" and fn() == true
end

-- The addon table and its window, or nil when this build lacks what the stand-in needs.
local function Vendor()
    local DR = _G.ForeverDungeonRoutes
    if type(DR) ~= "table" or type(DR.On) ~= "function" then return nil end
    local window = DR.Window
    if type(window) ~= "table" then return nil end
    for _, name in ipairs({ "Open", "GetFrame", "IsMini", "CloseMini" }) do
        if type(window[name]) ~= "function" then return nil end
    end
    return DR, window
end

local function InDungeon()
    local DR = Vendor()
    return DR ~= nil and DR.currentKey ~= nil
end

local function ReplacesMap()
    return type(API.GetBridgeSetting) == "function" and API.GetBridgeSetting(ID, SETTING) == true
end

local function Active()
    return Ask("IsEnabled") and Shared.IsSpanned() and ReplacesMap()
        and not Ask("IsControllerOwned") and not Ask("IsNativeGamepadInterface")
        and not Ask("IsGeometryTransitionActive") and not Ask("IsLoggingOut")
end

-- Per character: rect (the world map's last rectangle on the Offhand monitor, in
-- UIParent units) and open (the route window stands in for the world map, which
-- is owed back on leaving).
local function Store()
    local name = type(UnitName) == "function" and UnitName("player")
    local realm = type(GetRealmName) == "function" and GetRealmName()
    local key = (type(name) == "string" and type(realm) == "string") and (name .. "-" .. realm) or "-"
    local all = API.GetBridgeStorage(ID)
    if type(all[key]) ~= "table" then all[key] = {} end
    return all[key]
end

-- ---------------------------------------------------------------------
-- The world map
-- ---------------------------------------------------------------------

local function MapOnWorkspace()
    local map = _G.WorldMapFrame
    return type(map) == "table" and map:IsVisible() and API.IsFrameOnWorkspace(map) == true
end

-- The map's rectangle in UIParent units, and UIParent's effective scale.
local function MapRect()
    local map = _G.WorldMapFrame
    local left, bottom, width, height = map:GetRect()
    local base = UIParent:GetEffectiveScale()
    if type(left) ~= "number" or type(bottom) ~= "number" or type(width) ~= "number"
        or type(height) ~= "number" or type(base) ~= "number" or base <= 0 then return nil end
    local k = map:GetEffectiveScale() / base
    return left * k, bottom * k, width * k, height * k, base
end

local function RememberRect()
    if not MapOnWorkspace() then return end
    local map = _G.WorldMapFrame
    if map.IsMaximized and map:IsMaximized() then return end
    local left, bottom, width, height, scale = MapRect()
    if not left then return end
    local store = Store()
    local r = store.rect
    if type(r) == "table" and Shared.Near(r.left, left) and Shared.Near(r.bottom, bottom)
        and Shared.Near(r.width, width) and Shared.Near(r.height, height)
        and type(r.scale) == "number" and math.abs(r.scale - scale) <= 0.001 then return end
    store.rect = { left = left, bottom = bottom, width = width, height = height, scale = scale }
end

-- The remembered rectangle while it is from this UI scale and centred on an
-- Offhand monitor, else nil.
local function RectUsable()
    local r = Store().rect
    if type(r) ~= "table" or type(r.left) ~= "number" or type(r.bottom) ~= "number"
        or type(r.width) ~= "number" or type(r.height) ~= "number" or type(r.scale) ~= "number" then return nil end
    if math.abs(r.scale - UIParent:GetEffectiveScale()) > 0.001 or r.width <= 0 or r.height <= 0 then return nil end
    local cx, cy = r.left + r.width / 2, r.bottom + r.height / 2
    for _, w in ipairs(API.GetWorkspaceRects()) do
        if cx >= w.left and cx <= w.right and cy >= w.bottom and cy <= w.top then return r end
    end
    return nil
end

local function HideWorldMap()
    if Combat() or not MapOnWorkspace() then return end   -- in combat the tick tries again
    RememberRect()
    local map = _G.WorldMapFrame
    -- Never HideUIPanel: from addon code it taints the panel manager, and the
    -- game's next ShowUIPanel (the map itself) then has protected calls blocked.
    pcall(map.Hide, map)
end

-- ---------------------------------------------------------------------
-- The route window
-- ---------------------------------------------------------------------

-- The addon's window is HIGH and toplevel, so bags could never sit over it.
-- While this bridge holds it, it takes the world map's layer instead.
local layer
local function BorrowLayer(frame)
    local map = _G.WorldMapFrame
    if layer or not map or type(frame.SetFrameStrata) ~= "function" or type(map.GetFrameStrata) ~= "function" then return end
    local strata = map:GetFrameStrata()
    if type(strata) ~= "string" or strata == "" then return end
    layer = { frame:GetFrameStrata(), type(frame.IsToplevel) == "function" and frame:IsToplevel() }
    frame:SetFrameStrata(strata)
    if type(frame.SetToplevel) == "function" and type(map.IsToplevel) == "function" then
        frame:SetToplevel(map:IsToplevel() and true or false)
    end
end

local function ReturnLayer(frame)
    if not layer then return end
    local strata, toplevel = layer[1], layer[2]
    layer = nil
    if type(strata) == "string" and strata ~= "" then frame:SetFrameStrata(strata) end
    if type(frame.SetToplevel) == "function" and toplevel ~= nil then frame:SetToplevel(toplevel and true or false) end
end

local function Place(frame)
    local r = RectUsable()
    if not r then return end
    local x, y = r.left, r.bottom + r.height
    local w, h = math.max(MIN_W, r.width), math.max(MIN_H, r.height)
    if not API.PlaceBridgeWindow(ID, "routes", frame, {"TOPLEFT", UIParent, "BOTTOMLEFT", x, y}) then return end
    pcall(BorrowLayer, frame)
    frame:SetSize(w, h)
    placed = { x, y, w, h }
    -- The map view lays itself out again from the size change; the window's texts follow.
    local _, window = Vendor()
    if window and type(window.Refresh) == "function" then API.CallBridgeFeature(ID, "windowRefresh", window.Refresh, window) end
    return true
end

-- True while the route window still has the rectangle Place gave it.
local function Holds(frame)
    if not placed or frame:GetNumPoints() ~= 1 then return false end
    local point, rel, relPoint, x, y = frame:GetPoint(1)
    return point == "TOPLEFT" and relPoint == "BOTTOMLEFT" and (rel == nil or rel == UIParent)
        and Shared.Near(x, placed[1]) and Shared.Near(y, placed[2])
        and Shared.Near(frame:GetWidth(), placed[3]) and Shared.Near(frame:GetHeight(), placed[4])
end

-- Puts the addon's own geometry back (Window.lua restoreGeometry) on a window
-- this bridge still holds; one the player dragged or resized is left alone.
local function Release(frame)
    if Holds(frame) then
        local DR = Vendor()
        local g = DR and type(DR.db) == "table" and type(DR.db.window) == "table" and DR.db.window or {}
        local target = g.point and {g.point, UIParent, g.relativePoint or g.point, g.x or 0, g.y or 0}
            or {"CENTER", UIParent, "CENTER", 0, 40}
        if not API.PlaceBridgeWindow(ID, "restore", frame, target) then
            pcall(ReturnLayer, frame)
            return
        end
        frame:SetSize(math.max(MIN_W, g.width or DEFAULT_W), math.max(MIN_H, g.height or DEFAULT_H))
    end
    placed = nil
    pcall(ReturnLayer, frame)
end

local GetFrame

local function Adopt()
    if not (Active() and InDungeon()) then return end
    local frame = GetFrame()
    if not frame or not frame:IsShown() then return end
    Store().open = true
    if not adopted and not Holds(frame) and not Place(frame) then return end
    adopted = true
    HideWorldMap()
end

local function Hook(frame)
    if hooked[frame] or type(frame.HookScript) ~= "function" then return end
    hooked[frame] = true
    frame:HookScript("OnShow", function()
        adopted = false
        if C_Timer and C_Timer.After then
            C_Timer.After(0, function() pcall(Adopt) end)
        else
            pcall(Adopt)
        end
    end)
    frame:HookScript("OnHide", function(self)
        if self:IsShown() then return end   -- hidden along with the whole UI
        pcall(function()
            Release(self)
            if not hidingByBridge and InDungeon() then Store().open = false end   -- the player closed it
        end)
    end)
end

-- The route window (the addon builds it on first use), hooked once.
GetFrame = function()
    local _, window = Vendor()
    if not window then return nil end
    local ok, frame = pcall(window.GetFrame, window)
    if not ok or type(frame) ~= "table" then return nil end
    Hook(frame)
    return frame
end

local function OpenRouteWindow()
    local DR, window = Vendor()
    if not DR then return end
    -- Closed first, so closing the window later does not bring the small map back.
    local ok, mini = pcall(window.IsMini, window)
    if ok and mini then pcall(window.CloseMini, window) end
    pcall(window.Open, window, DR.currentKey)
    GetFrame()
    Adopt()
end

-- ---------------------------------------------------------------------
-- Escape
-- ---------------------------------------------------------------------

-- The addon keeps the route window in UISpecialFrames unless its own lock is
-- on (Window.lua applyLock). It leaves while the window is open on an Offhand
-- monitor and Offhand keeps workspace panels open through Escape.
local function UpdateEscape()
    local DR = Vendor()
    local list = _G.UISpecialFrames
    local frame = DR and GetFrame()
    if not frame or type(list) ~= "table" then return end
    local locked = type(DR.db) == "table" and DR.db.lockWindow == true
    local absent = locked or (Ask("IsEnabled") and Shared.IsSpanned() and Ask("KeepsWorkspacePanelsOpen")
        and frame:IsShown() and API.IsFrameOnWorkspace(frame) == true)
    local at
    for i, name in ipairs(list) do
        if name == FRAME then at = i; break end
    end
    if absent and at then
        table.remove(list, at)
    elseif not absent and not at then
        table.insert(list, FRAME)
    end
end

-- ---------------------------------------------------------------------
-- The world map key
-- ---------------------------------------------------------------------

local function OnMapKey()
    if not (Active() and InDungeon()) then pcall(ToggleWorldMap) return end   -- a binding left over from combat
    local frame = GetFrame()
    if frame and frame:IsShown() then
        frame:Hide()   -- the player's close: OnHide clears the open flag
    else
        OpenRouteWindow()
    end
end

local function KeyButton()
    if keyButton then return keyButton end
    keyButton = CreateFrame("Button", KEY_BUTTON, UIParent)
    keyButton:RegisterForClicks("AnyDown")
    keyButton:SetScript("OnClick", function()
        local now = Now()
        if lastPress and now - lastPress < KEY_DEBOUNCE then return end
        lastPress = now
        pcall(OnMapKey)
    end)
    return keyButton
end

-- Binds the world map keys to the key button while wanted. Core's own mask
-- (Core/WorkspaceToggleKeys.lua) only claims a key whose current action is
-- TOGGLEWORLDMAP or its own click, so it stands aside while this one is set.
local function UpdateBindings(want)
    if Combat() then return end   -- the tick tries again
    if type(GetBindingKey) ~= "function" or type(GetBindingAction) ~= "function"
        or type(SetOverrideBindingClick) ~= "function" or type(ClearOverrideBindings) ~= "function" then return end
    if not want then
        if next(bound) then
            ClearOverrideBindings(KeyButton())
            bound = {}
        end
        return
    end
    local keys = {}
    for _, key in ipairs({ GetBindingKey("TOGGLEWORLDMAP") }) do
        if type(key) == "string" and key ~= "ESCAPE" and not key:match("PAD[%w]+$") then keys[key] = true end
    end
    local same = true
    for key in pairs(bound) do
        if not keys[key] then same = false end
    end
    for key in pairs(keys) do
        if not bound[key] or GetBindingAction(key, true) ~= KEY_CLICK then same = false end
    end
    if same then return end
    local button = KeyButton()
    ClearOverrideBindings(button)
    bound = {}
    for key in pairs(keys) do
        SetOverrideBindingClick(button, true, key, KEY_BUTTON, "LeftButton")
        bound[key] = true
    end
end

local function BoundCount()
    local n = 0
    for _ in pairs(bound) do n = n + 1 end
    return n
end

-- ---------------------------------------------------------------------
-- Refresh
-- ---------------------------------------------------------------------

local Evaluate

local function Listen(DR)
    if listening then return end
    listening = true
    local function changed() pcall(Evaluate) end
    pcall(DR.On, DR, "DUNGEON_CHANGED", changed)
    pcall(DR.On, DR, "SETTINGS_CHANGED", changed)
end

Evaluate = function()
    local DR = Vendor()
    if not DR then
        UpdateBindings(false)
        return
    end
    Listen(DR)
    UpdateEscape()
    local frame = GetFrame()
    if not Active() then
        UpdateBindings(false)
        if frame then Release(frame) end
        return
    end
    local key = DR.currentKey
    if key ~= lastKey then
        lastKey = key
        if key then swapUntil = Now() + SWAP_SECONDS end
    end
    local store = Store()
    if key then
        UpdateBindings(true)
        local shown = frame and frame:IsShown()
        if not Combat() and swapUntil and Now() <= swapUntil then
            if shown then
                HideWorldMap()
            elseif MapOnWorkspace() then
                RememberRect()
                OpenRouteWindow()
                swapUntil = nil
            elseif store.open then
                OpenRouteWindow()   -- a reload or login inside the dungeon
                swapUntil = nil
            end
        elseif swapUntil and Now() > swapUntil then
            swapUntil = nil
        end
    else
        UpdateBindings(false)
        if store.open and not Combat() then
            store.open = false
            if frame and frame:IsShown() then
                hidingByBridge = true
                pcall(frame.Hide, frame)
                hidingByBridge = false
            end
            if frame then Release(frame) end
            local map = _G.WorldMapFrame
            if map and not map:IsShown() and C_Map and C_Map.OpenWorldMap then pcall(C_Map.OpenWorldMap) end
        elseif not store.open then
            if frame and placed and not frame:IsShown() then Release(frame) end
            RememberRect()
        end
    end
end

function bridge:Refresh(reason)
    fitter:Refresh()
    Evaluate()
end

function bridge:BeginSession()
    Evaluate()
end

bridge.slashCommands = {
    dungeonmap = function(arg)
        local choice = string.lower(string.match(arg or "", "^%s*(.-)%s*$"))
        if choice == "on" or choice == "off" then
            API.SetBridgeSetting(ID, SETTING, choice == "on")
            pcall(Evaluate)
        end
        API.Print("Dungeon route window in place of the world map: %s", ReplacesMap() and "on" or "off")
    end,
}

function bridge:GetDiagnostics()
    local state
    if not Vendor() then
        state = "inert"
    elseif not Active() then
        state = "off"
    elseif not InDungeon() then
        state = "idle"
    else
        local frame = GetFrame()
        state = frame and frame:IsShown() and "shown" or "dungeon"
    end
    return Shared.Describe("ForeverDungeonRoutesAnchors", fitter) .. " DungeonRoutesMap=" .. state
        .. " Key=" .. BoundCount()
end

-- Nothing here may stop the file at load; core calls every later refresh in pcall.
Shared.Start(ID, bridge, fitter)
