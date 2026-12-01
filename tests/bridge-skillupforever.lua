-- Bridges/SkillUpForever/Bridge.lua: the shopping list follows the game rectangle while it is at
-- SkillUp Forever's default, at the addon's window scale; the copy window hanging off it is not
-- touched, a dragged list is left alone, and the bridge is inert when not active.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/SkillUpForever/Bridge.lua"
local ID = "SkillUpForever"
local FOLDER = "SkillUpForever"

local function Registered()
    for _, id in ipairs(Client.addon.Bridges:List()) do
        if id == ID then return true end
    end
    return false
end

local function Inert(options, label)
    Client.Reset(options)
    Client.LoadOffhand()
    Client.Load(PATH)
    local frames, timers, tickers, slashes = Client.Counts()
    assert(frames == 0 and timers == 0 and tickers == 0 and slashes == 0,
        label .. ": the bridge must create no frame, timer, ticker or slash command")
    assert(not Registered(), label .. ": the bridge must not register")
end

local function Expect(frame, want, message)
    local got = Client.Point(frame)
    assert(got == want, string.format("%s: expected %s, got %s", message, want, got))
end

-- UI/ShoppingList.lua Create: 620x500 at the window scale setting (percent), SetPoint("CENTER").
local function List(scale)
    local frame = Client.Frame("SkillUpForeverShoppingList", UIParent, { scale = scale or 1 })
    frame:SetSize(620, 500)
    frame:SetPoint("CENTER")
    return frame
end

-- Copy: the copy window sits beside the list.
local function CopyWindow(list)
    local frame = Client.Frame("SkillUpForeverShoppingCopy", UIParent)
    frame:SetPoint("TOPLEFT", list, "TOPRIGHT", 8, 0)
    return frame
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when SkillUp Forever is not loaded
Inert({}, "SkillUp Forever not loaded")

-- 3. Inert on a non-Forever client
Inert({ loaded = { [FOLDER] = true }, toc = 120107 }, "retail client")

-- 4. Active, game on the left half: CENTER delta -1280,0. The list is created lazily, before or after.
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
local list = List()
Client.Load(PATH)
assert(Registered(), "the bridge must register when SkillUp Forever is loaded on Forever")
Client.Tick()
Expect(list, "CENTER>CENTER -1280.0,0.0", "the shopping list must move to the centre of the game rectangle")

-- 8. The copy window hangs off the list and is not touched
local copy = CopyWindow(list)
Client.Tick()
Expect(copy, "TOPLEFT>TOPRIGHT@SkillUpForeverShoppingList 8.0,0.0", "the copy window must be left alone")

-- 6. Dragged list left alone; unspanned puts a moved list back
list:ClearAllPoints()
list:SetPoint("CENTER", UIParent, "CENTER", 300, -40)
Client.Tick()
Expect(list, "CENTER>CENTER 300.0,-40.0", "a dragged shopping list must be left alone")
list:ClearAllPoints()
list:SetPoint("CENTER")
Client.Tick()
Expect(list, "CENTER>CENTER -1280.0,0.0", "a list back at its default must move again")
Client.spanned = false
Client.Tick()
Expect(list, "CENTER>CENTER 0.0,0.0", "unspanned must put the list back at SkillUp Forever's default")

-- 7. The game on the right half
Client.spanned = true
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(list, "CENTER>CENTER 1280.0,0.0", "the list must follow the game to the right half")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 5. A list created after the bridge loaded, at window scale 125 (k = 1 / 1.25 = 0.8: 1280 * 0.8 = 1024)
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
Client.Load(PATH)
Client.Tick()
list = List(1.25)
Client.Tick()
Expect(list, "CENTER>CENTER -1024.0,0.0", "a scaled list created later must be moved by the next tick")
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(list, "CENTER>CENTER 1024.0,0.0", "the scaled list must follow the game to the right half")

-- 9. Diagnostics and errors
local diag = Client.Diagnostics()
assert(type(diag) == "string" and diag:find("SkillUpForeverAnchors=1/1", 1, true),
    "diagnostics must show SkillUpForeverAnchors, got " .. tostring(diag))
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: SkillUp Forever bridge (inert load, shopping list fit, scale, copy window untouched, dragged list, right half)")
