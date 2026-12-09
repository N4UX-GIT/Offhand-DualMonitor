-- Social Diary bridge (built into Offhand).
-- Social Diary opens its windows on UIParent's centre or top, which with Offhand is the seam
-- between monitors:
-- - the book SocialDiaryJournalFrame (UI/Journal/Book.lua), the entry sheet SocialDiaryEntryFrame
--   (UI/Windows/Entry.lua) and the picker SocialDiaryPickerFrame (UI/Windows/Picker.lua), all made
--   by Chrome.Panel (UI/Kit/Chrome.lua: CENTER), the quick note SocialDiaryNoteFrame
--   (UI/Paper/NoteSheet.lua: CENTER), the auto-add sheet SocialDiaryAutoAddFrame
--   (UI/Windows/AutoAdd.lua: CENTER) and the suggestion sheet SocialDiarySuggestFrame
--   (UI/Windows/Suggest/Sheet.lua: CENTER); each is centred again when its scale changes
--   (UI/Kit/Scale.lua),
-- - the login parcel SocialDiaryIntroFrame (UI/Windows/Intro/Parcel.lua host:Place, on every Lay
--   and scale change: TOP 40,-40 while wrapped, TOP 0,-40 once torn, from the SCENE constants in
--   UI/Windows/Intro/Scene.lua),
-- - the reunion card SocialDiaryToastFrame (UI/Windows/Reunion/Toast.lua Anchor: TOP 0,-120 in the
--   screen's units, so divided by the card's own scale, until the player places it in toastAt).
-- This file moves each of them to the same spot of the game rectangle while it still sits at the
-- addon's default (or where this file last put it).
-- Left alone: a window the player dragged and a card placed in toastAt; the Dungeon View table
-- SocialDiaryTableSpread (UI/Dungeon/Spread.lua), which fills UIParent on purpose: the dungeon
-- sheet is laid inside it as an offset from its centre, from the book's own screen position, so it
-- must keep filling UIParent; the suggestion picker overlay (UI/Windows/Suggest/Pick.lua) and the
-- key-binding catcher (UI/Kit/Keys.lua), unnamed input catchers; frames that hang off the book or
-- the spread; the minimap button; the Group Finder leaf. Arithmetic on the whole spanned screen is
-- not changed: Scale.Fit lets a window grow to 95% of UIParent's width (UI/Kit/Scale.lua), the
-- dungeon sheet slides against UIParent's size (UI/Dungeon/Spread.lua), and the hint slip and
-- Group Finder leaf flip against UIParent's right edge (UI/Paper/HintSlip.lua,
-- UI/Blizzard/GroupFinder.lua).
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("social_diary") then return end

-- UI/Windows/Intro/Scene.lua SCENE = { left = 145, w = 690, y = -40, middle = { wrapped = 450, torn = 490 } };
-- Parcel.lua host:Place: x = SCENE.w / 2 - (SCENE.middle[state] - SCENE.left), state "wrapped" when unset.
local PARCEL_X = { wrapped = 40, torn = 0 }
local PARCEL_Y = -40

local function parcelDefault(frame)
    local x = PARCEL_X[frame.state or "wrapped"]
    if x == nil then return nil end
    return x, PARCEL_Y
end

-- UI/Windows/Reunion/Toast.lua Anchor: CARD.top = -120, divided by the card's own scale.
local TOAST_TOP = -120

local function toastDefault(frame)
    local scale = frame:GetScale()
    if type(scale) ~= "number" or scale <= 0 then return nil end
    return 0, TOAST_TOP / scale
end

-- frame name -> { point, relativePoint, x, y }: the addon's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    SocialDiaryJournalFrame = { "CENTER", "CENTER", 0, 0 },                    -- UI/Journal/Book.lua (Chrome.Panel)
    SocialDiaryEntryFrame = { "CENTER", "CENTER", 0, 0 },                      -- UI/Windows/Entry.lua (Chrome.Panel)
    SocialDiaryPickerFrame = { "CENTER", "CENTER", 0, 0 },                     -- UI/Windows/Picker.lua (Chrome.Panel)
    SocialDiaryNoteFrame = { "CENTER", "CENTER", 0, 0 },                       -- UI/Paper/NoteSheet.lua BuildQuick
    SocialDiaryAutoAddFrame = { "CENTER", "CENTER", 0, 0 },                    -- UI/Windows/AutoAdd.lua
    SocialDiarySuggestFrame = { "CENTER", "CENTER", 0, 0 },                    -- UI/Windows/Suggest/Sheet.lua
    SocialDiaryIntroFrame = { "TOP", "TOP", 40, -40, default = parcelDefault, refit = true },   -- UI/Windows/Intro/Parcel.lua host:Place
    SocialDiaryToastFrame = { "TOP", "TOP", 0, -120, default = toastDefault, refit = true },    -- UI/Windows/Reunion/Toast.lua Anchor
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("SocialDiaryAnchors", fitter)
end

if Shared.Register("SocialDiary", bridge, fitter, { "social_diary" }) then bridge:Refresh("load") end
