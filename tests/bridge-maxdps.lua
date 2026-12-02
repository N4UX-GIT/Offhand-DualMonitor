-- Bridges/MaxDps/Bridge.lua: the spell frame, the custom rotations window and the profiler window
-- follow the game rectangle while they are at MaxDps's defaults, the spell frame is fitted right
-- after each MaxDps:UpdateSpellFrame, dragged frames are left alone, and the bridge is inert when
-- not active.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/MaxDps/Bridge.lua"
local ID = "MaxDps"
local LOADED = { loaded = { MaxDps = true } }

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

local function Diag(want, message)
    local diag = Client.Diagnostics() or ""
    assert(diag:find(want, 1, true), message .. ", got " .. diag)
end

-- The mock AceAddon: LibStub("AceAddon-3.0", true):GetAddon("MaxDps", true) is the addon, whose
-- GetModule(name, true) returns its modules. UpdateSpellFrame re-anchors the spell frame to
-- CENTER spellFrame.pos as SpellFrame.lua does.
local function NewAddon()
    local maxdps = { modules = {}, pos = { x = 0, y = 0 } }
    function maxdps:GetModule(name)
        return self.modules[name]
    end
    function maxdps:UpdateSpellFrame(spellID)
        local frame = _G.MaxDpsSpellFrame
        if not frame or not spellID then return end
        frame:Show()
        if not frame.isMoving then
            frame:ClearAllPoints()
            frame:SetPoint("CENTER", UIParent, "CENTER", self.pos.x, self.pos.y)
        end
    end
    local lib = {}
    function lib:GetAddon(name)
        if name == "MaxDps" then return maxdps end
    end
    LibStub = setmetatable({}, { __call = function(_, major)
        if major == "AceAddon-3.0" then return lib end
    end })
    return maxdps
end

local function SpellFrame()
    local frame = Client.Frame("MaxDpsSpellFrame", UIParent)
    frame:SetSize(48, 48)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    return frame
end

-- StdUi:Window(nil or UIParent, ...) parents to UIParent; MaxDps then calls SetPoint('CENTER').
local function Window(width, height)
    local frame = Client.Frame(nil, UIParent)
    frame:SetSize(width, height)
    frame:SetPoint("CENTER")
    return frame
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when MaxDps is not loaded
Inert({}, "MaxDps not loaded")

-- 3. Inert on a non-Forever client
Inert({ loaded = { MaxDps = true }, toc = 120107 }, "retail client")

-- 4. Active, game on the left half: CENTER delta -1280,0.
Client.Reset(LOADED)
Client.LoadOffhand()
local maxdps = NewAddon()
local spell = SpellFrame()
maxdps.modules.Window = { window = Window(800, 750) }
maxdps.modules.Profiler = {}
Client.Load(PATH)
assert(Registered(), "the bridge must register when MaxDps is loaded on Forever")
Client.Tick()
Expect(spell, "CENTER>CENTER -1280.0,0.0", "the spell frame must move to the centre of the game rectangle")
Expect(maxdps.modules.Window.window, "CENTER>CENTER -1280.0,0.0", "the rotations window must move")
Diag("MaxDpsAnchors=2/3 MaxDpsUpdateHook=on", "diagnostics must count the moved frames and the hook")

-- 8a. UpdateSpellFrame puts the spell frame back at its default; the hook fits it at once.
maxdps:UpdateSpellFrame(116)
Expect(spell, "CENTER>CENTER -1280.0,0.0", "the spell frame must be fitted right after UpdateSpellFrame")
for _ = 1, 3 do Client.Tick() end
maxdps:UpdateSpellFrame(116)
Expect(spell, "CENTER>CENTER -1280.0,0.0", "the hook must be installed once only and still work")

-- 8b. A spell frame the player dragged (pos saved as offsets from UIParent's centre) is left alone,
-- also through UpdateSpellFrame, and so is one being dragged.
maxdps.pos = { x = 300, y = -150 }
maxdps:UpdateSpellFrame(116)
Expect(spell, "CENTER>CENTER 300.0,-150.0", "a dragged spell frame must be left alone")
maxdps.pos = { x = 0, y = 0 }
spell.isMoving = true
spell:ClearAllPoints()
spell:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 900, -500)
maxdps:UpdateSpellFrame(116)
Expect(spell, "TOPLEFT>TOPLEFT 900.0,-500.0", "a spell frame being dragged must not be touched")
spell.isMoving = false
maxdps:UpdateSpellFrame(116)
Expect(spell, "CENTER>CENTER -1280.0,0.0", "the default spell frame must move again")

-- 5. The profiler window made after the bridge loaded is picked up by the next tick.
local profiler = Window(500, 600)
maxdps.modules.Profiler.frame = profiler
Client.Tick()
Expect(profiler, "CENTER>CENTER -1280.0,0.0", "a profiler window made later must be moved by the next tick")
Diag("MaxDpsAnchors=3/3", "all three frames must be counted")

-- 6. A dragged window is left alone; unspanned puts the moved frames back.
local window = maxdps.modules.Window.window
window:ClearAllPoints()
window:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 100, 900)
Client.Tick()
Expect(window, "TOPLEFT>BOTTOMLEFT 100.0,900.0", "a window the player dragged must be left alone")
Client.spanned = false
Client.Tick()
Expect(spell, "CENTER>CENTER 0.0,0.0", "unspanned must put the spell frame back")
Expect(profiler, "CENTER>CENTER 0.0,0.0", "unspanned must put the profiler window back")
Expect(window, "TOPLEFT>BOTTOMLEFT 100.0,900.0", "unspanned must leave the dragged window alone")
maxdps:UpdateSpellFrame(116)
Expect(spell, "CENTER>CENTER 0.0,0.0", "unspanned, UpdateSpellFrame must leave the default spot")

-- 7. The game on the right half: CENTER delta 1280,0.
Client.spanned = true
Client.rect = { 2560, 0, 5120, 1440 }
Client.Geometry()
Expect(spell, "CENTER>CENTER 1280.0,0.0", "the spell frame must follow the game to the right half")
Expect(profiler, "CENTER>CENTER 1280.0,0.0", "the profiler window must follow the game to the right half")
maxdps:UpdateSpellFrame(116)
Expect(spell, "CENTER>CENTER 1280.0,0.0", "UpdateSpellFrame on the right half must keep the frame there")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 8c. Without AceAddon yet, the hook is installed once MaxDps can be found.
Client.Reset(LOADED)
Client.LoadOffhand()
spell = SpellFrame()
Client.Load(PATH)
Client.Tick()
Diag("MaxDpsAnchors=1/3 MaxDpsUpdateHook=off", "no hook before AceAddon exists")
maxdps = NewAddon()
Client.Tick()
Diag("MaxDpsUpdateHook=on", "the hook must be installed once AceAddon exists")
maxdps:UpdateSpellFrame(116)
Expect(spell, "CENTER>CENTER -1280.0,0.0", "the late hook must fit the spell frame")

-- 9. Diagnostics and errors
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: MaxDps bridge (inert load, spell frame and windows fit, update hook, dragged frames, unspanned, right half, late hook)")
