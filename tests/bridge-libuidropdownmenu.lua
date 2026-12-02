-- Bridges/LibUIDropDownMenu/Bridge.lua: after each LibUIDropDownMenu-4.0 toggle every shown list is
-- queued for Offhand's spill-only popup bounds, the library is found late and hooked once, re-hooked
-- after an upgrade, and the file is inert off Forever and creates nothing without the library.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/LibUIDropDownMenu/Bridge.lua"
local ID = "LibUIDropDownMenu"
local MAJOR = "LibUIDropDownMenu-4.0"

local calls = {}

local function Registered()
    for _, id in ipairs(Client.addon.Bridges:List()) do
        if id == ID then return true end
    end
    return false
end

local function Diag(token, message)
    local diag = Client.Diagnostics() or ""
    assert(diag:find(token, 1, true), message .. ": expected " .. token .. ", got " .. diag)
end

local function NoCounts(message)
    local frames, timers, tickers, slashes = Client.Counts()
    assert(frames == 0 and timers == 0 and tickers == 0 and slashes == 0,
        message .. ": the bridge must create no frame, timer, ticker or slash command")
end

-- Core's QueuePopupBounds replaced by a recorder: which frame, and the spill-only flag.
local function Recorder()
    calls = {}
    Client.addon.API.QueuePopupBounds = function(frame, getAttachedFrame, fitScale, spillOnly)
        calls[#calls + 1] = { frame = frame, attached = getAttachedFrame, spillOnly = spillOnly }
        return true
    end
end

-- The queue calls since the last Take, as list names in call order; every one must be spill-only.
local function Take()
    local names = {}
    for _, call in ipairs(calls) do
        assert(call.attached == nil and call.spillOnly == true, "every call must be (list, nil, true)")
        names[#names + 1] = call.frame:GetName()
    end
    calls = {}
    return table.concat(names, ",")
end

local function Queued(want, message)
    local got = Take()
    assert(got == want, string.format("%s: expected queued [%s], got [%s]", message, want, got))
end

-- The library's global lists (LibUIDropDownMenu.lua create_DropDownButtons): hidden at creation.
local function Lists(from, to)
    for level = from, to do Client.Frame("L_DropDownList" .. level, UIParent, { shown = false }) end
end

-- A mock LibUIDropDownMenu-4.0 written like the real one (LibUIDropDownMenu.lua
-- lib:ToggleDropDownMenu): a second toggle of the open menu at that level hides its list,
-- otherwise the list is hidden, anchored and shown in the same call. Defining it again on the same
-- table is an upgrade: a new function value.
local function DefineDropDown(lib)
    function lib:ToggleDropDownMenu(level, value, dropDownFrame, anchorName, xOffset, yOffset)
        level = level or 1
        local list = _G["L_DropDownList" .. level]
        self.open = self.open or {}
        if list:IsShown() and self.open[level] == dropDownFrame then
            list:Hide()
            return false
        end
        list:Hide()
        list:ClearAllPoints()
        list:SetPoint("TOPLEFT", anchorName or UIParent, "BOTTOMLEFT", xOffset or 0, yOffset or 0)
        list:Show()
        self.open[level] = dropDownFrame
        return true
    end
    return lib
end

local function DefineLibStub(lib, minor)
    LibStub = setmetatable({ libs = { [MAJOR] = lib }, minors = { [MAJOR] = minor } },
        { __call = function(self, major) return self.libs[major], self.minors[major] end })
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Off Forever the file is inert, with or without the library.
Client.Reset({ toc = 120107 })
Client.LoadOffhand()
local lib = DefineDropDown({})
DefineLibStub(lib, 90146)
Lists(1, 3)
local plain = lib.ToggleDropDownMenu
local before = Client.Counts()
Client.Load(PATH)
Client.Tick("layout")
assert(Client.Counts() == before, "off Forever the bridge must create nothing")
assert(not Registered(), "off Forever the bridge must not register")
assert(lib.ToggleDropDownMenu == plain, "off Forever the bridge must not hook the library")
Client.Reset({ toc = 120107 })
Client.LoadOffhand()
Client.Load(PATH)
NoCounts("off Forever without the library")
assert(not Registered(), "off Forever without the library the bridge must not register")

-- 3. Forever without the library: registered, nothing created, nothing hooked.
Client.Reset()
Client.LoadOffhand()
Recorder()
Client.Load(PATH)
assert(Registered(), "on Forever the bridge must register before the library exists")
Client.Tick()
Client.Tick("layout")
NoCounts("Forever without the library")
Diag("LibUIDropDownMenuHooks=0 LibUIDropDownMenuQueued=0", "nothing hooked without the library")
LibStub = setmetatable({}, { __call = function() return nil end })
Client.Tick()
Client.Tick("layout")
NoCounts("Forever with LibStub but without LibUIDropDownMenu")
Diag("LibUIDropDownMenuHooks=0", "LibStub without LibUIDropDownMenu hooks nothing")
assert(next(Client.Errors()) == nil, "the absent library must raise no error")

-- 4. The library found late, on a tick: hooked at once; each toggle queues every shown list.
lib = DefineDropDown({})
DefineLibStub(lib, 90146)
Lists(1, 3)
Client.Tick()
Diag("LibUIDropDownMenuHooks=1 LibUIDropDownMenuQueued=0", "the late library must be hooked on the next refresh")
local menu, sub = Client.Frame("SomeAddonMenu", UIParent), Client.Frame("SomeAddonSubmenu", UIParent)
lib:ToggleDropDownMenu(1, nil, menu, "cursor")
Queued("L_DropDownList1", "the opened menu's list must be queued")
lib:ToggleDropDownMenu(2, "value", sub)
Queued("L_DropDownList1,L_DropDownList2", "a submenu toggle queues every shown list")
L_DropDownList2:Hide()
lib:ToggleDropDownMenu(1, nil, menu)
Queued("", "closing the menu leaves no shown list to queue")
Diag("LibUIDropDownMenuQueued=3", "three lists queued")

-- 5. The hook is installed once across many refreshes of every kind.
local hooked = lib.ToggleDropDownMenu
for _ = 1, 5 do
    Client.Tick()
    Client.Tick("layout")
    Client.Tick("map")
end
assert(lib.ToggleDropDownMenu == hooked, "refreshes must not hook ToggleDropDownMenu again")
Diag("LibUIDropDownMenuHooks=1", "one hook after many refreshes")
lib:ToggleDropDownMenu(1, nil, menu)
Queued("L_DropDownList1", "one toggle after many refreshes queues the list once")

-- 6. A level the library adds later (lib:UIDropDownMenu_CreateFrames) is queued too.
Lists(4, 4)
L_DropDownList1:Hide()
lib:ToggleDropDownMenu(4, "deep", sub)
Queued("L_DropDownList4", "a list added later must be queued")

-- 7. A library upgrade replaces ToggleDropDownMenu (and drops the hook): a tick does not hook
-- again; the next non-tick refresh reads the new minor and hooks once.
L_DropDownList4:Hide()
DefineDropDown(lib)
LibStub.minors[MAJOR] = 90147
Client.Tick()
lib:ToggleDropDownMenu(1, nil, menu)
Queued("", "the upgraded, unhooked toggle must not queue")
L_DropDownList1:Hide()
Client.Tick("layout")
Diag("LibUIDropDownMenuHooks=2", "the upgraded library must be hooked again")
local rehooked = lib.ToggleDropDownMenu
Client.Tick("layout")
Client.Tick()
assert(lib.ToggleDropDownMenu == rehooked, "the upgraded toggle must be hooked only once")
lib:ToggleDropDownMenu(1, nil, menu)
Queued("L_DropDownList1", "the re-hooked toggle must queue the list once")

-- 8. Without core's QueuePopupBounds nothing is queued and nothing fails.
Client.addon.API.QueuePopupBounds = nil
lib:ToggleDropDownMenu(2, "value", sub)
Recorder()
lib:ToggleDropDownMenu(3, "value", sub)
Queued("L_DropDownList1,L_DropDownList2,L_DropDownList3", "with the service back every shown list is queued")

-- 9. Diagnostics and errors
Diag("LibUIDropDownMenuHooks=2 LibUIDropDownMenuQueued=9", "diagnostics must show the hooks and queued lists")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: LibUIDropDownMenu bridge (inert off Forever, nothing without the library, late library, shown lists queued with spillOnly, later levels, hook once, upgrade re-hook)")
