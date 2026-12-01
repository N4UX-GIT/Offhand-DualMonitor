-- Bridges/HandyNotes/Bridge.lua: inert loads, HandyNotes' note window moved from its
-- default spot onto the game rectangle, under UIParent or the world map, dragged windows.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/HandyNotes/Bridge.lua"
local ID = "HandyNotes"

local function Expect(frame, want, message)
    local got = Client.Point(frame)
    assert(got == want, string.format("%s: expected %s, got %s", message, want, got))
end

local function Listed()
    for _, id in ipairs(Client.addon.Bridges:List()) do
        if id == ID then return true end
    end
    return false
end

local function Inert(options, message)
    Client.Reset(options)
    Client.LoadOffhand()
    Client.Load(PATH)
    local frames, timers, tickers, slashes = Client.Counts()
    assert(frames == 0 and timers == 0 and tickers == 0 and slashes == 0,
        message .. ": the bridge must create no frame, timer, ticker or slash command")
    assert(not Listed(), message .. ": the bridge must not register")
end

local function Diag(token, message)
    local text = Client.Diagnostics() or ""
    assert(string.find(text, token, 1, true), string.format("%s: expected %s in %s", message, token, text))
end

-- HNEditFrame as HandyNotes_EditFrame.lua makes it: hidden, BOTTOM 0,90, and an OnShow
-- that puts it under the world map while the map is open.
local function EditFrame(map)
    local f = Client.Frame("HNEditFrame", UIParent, { shown = false })
    f:SetPoint("BOTTOM", 0, 90)
    f:SetScript("OnShow", function(self)
        if map and map:IsShown() then self:SetParent(map) else self:SetParent(UIParent) end
    end)
    return f
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when HandyNotes is not loaded
Inert(nil, "without HandyNotes")

-- 3. Inert on a non-Forever client
Inert({ loaded = { HandyNotes = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active: the note window moves from its default spot to the game rectangle (left half)
Client.Reset({ loaded = { HandyNotes = true } })
Client.LoadOffhand()
local map = Client.Frame("WorldMapFrame", UIParent, { scale = 0.8, shown = false })
local edit = EditFrame(map)
Client.Load(PATH)
assert(Listed(), "the bridge must register when HandyNotes is loaded on Forever")
Client.Tick()
Expect(edit, "BOTTOM>BOTTOM -1280.0,90.0", "the note window must move to the game monitor")
Diag("HandyNotesAnchors=1/1", "diagnostics must count the moved window")

-- 8. Opened over the world map: reparented to the 0.8-scale map, the offset follows its scale
map:Show()
edit:Show()
Expect(edit, "BOTTOM>BOTTOM -1600.0,90.0", "under the world map the offset must be in the window's own units")
edit:Hide()
map:Hide()
edit:Show()
Expect(edit, "BOTTOM>BOTTOM -1280.0,90.0", "back under UIParent the offset must follow")

-- 7. The game on the right half
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(edit, "BOTTOM>BOTTOM 1280.0,90.0", "the note window must follow the game to the right half")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()

-- 6. Unspanned puts it back; a dragged window is left alone
Client.spanned = false
Client.Tick()
Expect(edit, "BOTTOM>BOTTOM 0.0,90.0", "unspanned, the note window must go back to its default")
Client.spanned = true
edit:ClearAllPoints()
edit:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 300, 700)
Client.Tick()
Expect(edit, "TOPLEFT>BOTTOMLEFT 300.0,700.0", "a dragged window must be left alone")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 5. A window created after the bridge loaded is picked up by the next tick
Client.Reset({ loaded = { HandyNotes = true }, rect = { 2560, 0, 5120, 1440 } })
Client.LoadOffhand()
Client.Load(PATH)
local late = EditFrame(nil)
Client.Tick()
Expect(late, "BOTTOM>BOTTOM 1280.0,90.0", "a window created later must be moved by the next tick")

-- 9. Diagnostics and errors
Diag("HandyNotesAnchors=1/1", "diagnostics must count the moved window")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: HandyNotes bridge")
