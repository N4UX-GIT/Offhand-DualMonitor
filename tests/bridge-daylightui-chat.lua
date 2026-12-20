-- DaylightUI 3.0.2, Forever 71542. Closing Edit Mode puts ChatFrame1 at
-- UIParent x42 for a frame while Daylight's own chat holder stays on Mainhand.
local setup = assert(loadfile("tests/bridge-daylightui-layout.lua"))("daylight-replay")
local exit
local ns, env = setup({
    gameRect = {left=2560, bottom=0, right=5120, top=1440, isSpanned=true},
    before = {function()
        Offhand.isForever = true
        EventRegistry = {RegisterCallback=function(_, event, callback, owner)
            assert(event == "EditMode.Exit" and not exit)
            exit = function() callback(owner) end
        end}
    end},
})
assert(ns.layout and exit)
local holder = CreateFrame("Frame", "DaylightUIChat", UIParent)
local area = CreateFrame("Frame", nil, holder)
local frame = CreateFrame("Frame", "ChatFrame1", UIParent)
holder.x = 2578
env.addon.Canvas = {IsFrameOnWorkspace=function(f) return f.x < 2560 end}
local calls, replacement = 0, false
local chat = {Holder=function() return holder end}
local mod = {enabled=true, ns={Chat=chat, Box={StoodIn=function() return replacement end}}}
function DaylightUI:GetModule(name) if name == "Chat" then return mod end end
function chat.Hold(force)
    assert(force == nil)
    calls = calls + 1
    frame.x = holder.x
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", area, "TOPLEFT")
    frame:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT")
end
local function revert(parent)
    frame.x = 42
    frame:ClearAllPoints()
    frame:SetPoint("BOTTOMLEFT", parent or UIParent, "BOTTOMLEFT", 42, 174)
end
revert()
local pending = #env.timers
exit()
assert(calls == 1 and frame.x == 2578 and #env.timers == pending, "Chat owner must run before the next update")
exit()
revert(area)
exit()
revert()
env.combat = true; exit(); env.combat = false
env.spanned = false; exit(); env.spanned = true
env.addon.db.enabled = false; exit(); env.addon.db.enabled = true
env.addon._displayGeometryTransitionActive = true; exit(); env.addon._displayGeometryTransitionActive = nil
env.addon.IsGamepadUIEnabled = function() return true end; exit(); env.addon.IsGamepadUIEnabled = nil
mod.enabled = false; exit(); mod.enabled = true
replacement = true; exit(); replacement = false
MOVING_CHATFRAME = frame; exit(); MOVING_CHATFRAME = nil
chat.sizing = true; exit(); chat.sizing = false
holder.x = 100; exit(); holder.x = 2578
frame.x = 2700; exit(); frame.x = 42
issecretvalue = function(n) return n == 1 end; exit(); issecretvalue = nil
assert(calls == 1, "Skipped an ownership, combat or positioning guard")
exit()
assert(calls == 2 and frame.x == 2578, "A later genuine exit still needs the owner")
print("PASS: DaylightUI reattaches the detached primary chat dock synchronously on Edit Mode exit")
