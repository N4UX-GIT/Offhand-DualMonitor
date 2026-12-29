-- DefaultUI++ v0.8.2 (Forever). OptionsAPI exposes module snapshots and
-- Move Frames events. The suite keeps its layouts, presets and linked anchors.
local _, Offhand = ...
local API = Offhand.API
if not API or API.BRIDGE_CONTRACT ~= 1 or not API.IsForeverClient() then return end

local options, moving, findToolbar
local function ModuleVersion(folder)
    local version = C_AddOns and C_AddOns.GetAddOnMetadata
        and C_AddOns.GetAddOnMetadata(folder, "Version")
    return type(version) == "string" and version:gsub("^v", "") or nil
end
local function HasDeferredLayout(version)
    return version == "0.8.7" or version == "0.8.8"
end
local function ReviewedModule(folder)
    local version = ModuleVersion(folder)
    return (version == "0.8.5" or HasDeferredLayout(version))
        and (folder == "DefaultUIPlusPlus" or version == ModuleVersion("DefaultUIPlusPlus"))
end
local function ReviewedMover()
    return ReviewedModule("DefaultUIPlusPlus")
end
local panels, discover, panelsPending = {}
-- Layout/Mover.lua centres the stock toolbar at a kit-defined distance
-- below the top. Keep that distance, including when UI scale changes.
-- A dragged toolbar or one docked to Edit Mode uses the regular policy.
local function FitFixedPanel(helpers, frame, state, metrics)
    if not state.toolbar and not state.sizeTrial then return end
    local owned = helpers.OwnsOptionsPoint(frame, state)
    local point = owned and state.original or helpers.ReadWindowPoint(frame)
    local anchor = state.sizeTrial and "CENTER" or "TOP"
    if not point or point[1] ~= anchor or point[2] ~= UIParent or point[3] ~= anchor
        or math.abs(point[4]) > .01 then return end
    local scale = UIParent:GetEffectiveScale() / frame:GetEffectiveScale()
    local x = (metrics.gameLeft + metrics.gameRight - UIParent:GetWidth()) * scale / 2
    local dy = state.sizeTrial and (metrics.gameBottom + metrics.gameTop - UIParent:GetHeight()) / 2
        or metrics.gameTop - UIParent:GetHeight()
    local y = point[5] + dy * scale
    if frame:GetWidth() > (metrics.gameRight - metrics.gameLeft) * scale
        or frame:GetHeight() - point[5] > (metrics.gameTop - metrics.gameBottom) * scale then return end
    if owned and math.abs(state.applied[4] - x) < .01 and math.abs(state.applied[5] - y) < .01 then return true end
    if not API.PlaceBridgeWindow("DefaultUIPlusPlus", "options", frame, {anchor, UIParent, anchor, x, y}) then return end
    state.original, state.applied = point, helpers.ReadWindowPoint(frame)
    return true
end

local function FitPanels()
    if discover and not InCombatLockdown() then discover() end
    if not next(panels) then return end
    -- ApplyFullLayout runs before the display transition is cleared. A panel
    -- already open across the resize won't get another OnShow.
    panelsPending = InCombatLockdown() or API.IsGeometryTransitionActive()
    if panelsPending then return end
    local helpers, metrics = API.GetOptionsWindowHelpers(), API.GetOptionsMetrics()
    if not helpers then return end
    for frame, state in pairs(panels) do
        if helpers.CanLayoutAddonOptions(frame) and not state.dragging then
            if metrics and frame:IsShown() then
                if not FitFixedPanel(helpers, frame, state, metrics) then
                    helpers.FitAddonOptions(frame, state, metrics, "DefaultUIPlusPlus")
                end
            elseif not metrics and state.original and helpers.OwnsOptionsPoint(frame, state)
                and API.PlaceBridgeWindow("DefaultUIPlusPlus", "release", frame, state.original) then
                state.original, state.applied = nil, nil
            end
        end
    end
end

-- Both anonymous options panels ask for the dragon's extents before
-- centering. SettingsParts only returns data for DPP's own widgets.
local function BindPanels(api)
    local widgets = api.style and api.style.Widgets
    if not widgets or not widgets.SettingsOutside or not widgets.SettingsParts
        or not hooksecurefunc or not API.GetOptionsWindowHelpers then return end
    local function Guard(fn)
        return function(...)
            API.CallBridgeFeature("DefaultUIPlusPlus", "panels", fn, ...)
        end
    end
    -- Options/Size.lua uses a fixed, dragonless confirmation above both
    -- Setup and Settings. The similarly sized Save dialog follows its
    -- own parent. Only accept the localized size prompt in DPP's registry.
    local function IsSizeTrial(frame, parts)
        if not parts.title or parts.close or parts.search or not ReviewedMover()
            or not ReviewedModule("DefaultUIPlusPlus_Options") or frame:IsMovable()
            or frame:GetFrameStrata() ~= "FULLSCREEN_DIALOG"
            or frame:GetWidth() ~= 420 or frame:GetHeight() ~= 140 then return end
        local locales = LibStub and LibStub.GetLibrary and LibStub:GetLibrary("AceLocale-3.0", true)
        local L = locales and locales:GetLocale("DefaultUIPlusPlus_Options", true)
        return L and L.SIZE_TITLE and parts.title:GetText() == L.SIZE_TITLE
    end
    local function Bind(_, frame, toolbar)
        if not frame or panels[frame] then return end
        local parts = widgets:SettingsParts(frame)
        if (not toolbar and not parts) or frame:IsForbidden() or frame:IsProtected()
            or frame:GetParent() ~= UIParent then return end
        if InCombatLockdown() then return end
        local sizeTrial = not toolbar and not parts.dragon and IsSizeTrial(frame, parts)
        if not toolbar and not parts.dragon and not sizeTrial then return end
        local state = {toolbar=toolbar, sizeTrial=sizeTrial}
        panels[frame] = state
        frame:HookScript("OnShow", Guard(FitPanels))
        if frame:IsMovable() then
            frame:HookScript("OnDragStart", function() state.dragging = true end)
            frame:HookScript("OnDragStop", Guard(function() state.dragging = nil; FitPanels() end))
            frame:HookScript("OnHide", function() state.dragging = nil end)
        elseif parts and parts.dragon and not parts.search then
            frame:SetMovable(true)
            frame:RegisterForDrag("LeftButton")
            frame:HookScript("OnDragStart", Guard(function()
                if not InCombatLockdown() then
                    frame:StartMoving()
                    state.dragging = true
                end
            end))
            local function Stop()
                if not state.dragging then return end
                state.dragging = nil
                frame:StopMovingOrSizing()
                FitPanels()
            end
            frame:HookScript("OnDragStop", Guard(Stop))
            frame:HookScript("OnHide", Guard(Stop))
        end
    end
    -- Mover.Toolbar is anonymous. Require both checkboxes to be registered
    -- by this DPP instance, even if another dialog has the same dimensions.
    if ReviewedMover() and widgets.SettingsCheckWidth and api.style.Kit then
        local function IsToolbar(f, height)
            if f:IsForbidden() or f:IsProtected() or f:GetName() or not f:IsVisible()
                or f:GetFrameStrata() ~= "DIALOG" or not f:IsMovable()
                or math.abs(f:GetHeight() - height) > .1
                or not f:GetScript("OnDragStart") or not f:GetScript("OnDragStop") then return end
            local count = 0
            for _, child in ipairs({f:GetChildren()}) do
                if not child:IsForbidden() and child:GetObjectType() == "CheckButton"
                    and widgets:SettingsCheckWidth(child) > 0 then count = count + 1 end
            end
            return count == 2
        end
        findToolbar = function()
            local kit = api.style:Kit("mover.toolbar")
            local found
            for _, f in ipairs({UIParent:GetChildren()}) do
                local ok, match = pcall(IsToolbar, f, kit.height)
                if ok and match then
                    if found then return end
                    found = f
                end
            end
            if found then
                Bind(widgets, found, true)
                FitPanels()
                return found
            end
        end
    end
    -- Options may already have loaded ahead of Offhand.
    local function Scan()
        discover = nil
        local ok, children = pcall(function() return {UIParent:GetChildren()} end)
        if ok then
            for _, frame in ipairs(children) do Bind(widgets, frame) end
        end
    end
    hooksecurefunc(widgets, "SettingsOutside", Guard(function(_, frame)
        if InCombatLockdown() then discover = Scan else Bind(widgets, frame) end
    end))
    if ReviewedMover() and widgets.SettingsFrame then
        -- Size.lua does not call SettingsOutside. Bind the hidden dialog
        -- once at construction, before its first OnShow.
        hooksecurefunc(widgets, "SettingsFrame", Guard(function(_, parent, opts)
            if parent == UIParent and opts and opts.strata == "FULLSCREEN_DIALOG"
                and opts.height == 140 and opts.width == 420 and opts.movable == false then
                if InCombatLockdown() then discover = Scan else Scan() end
            end
        end))
    end
    discover = Scan
    FitPanels()
end

-- The optional cast/vehicle controls can have no live frame at all while
-- editing. Read only DPP's own labelled outlines, never a chat window or
-- another addon's anonymous frame. This data is for one redraw only.
local extras = {
    ["cast.player"]="CENTER", ["cast.pet"]="CENTER", ["cast.target"]="CENTER",
    ["cast.focus"]="CENTER", ["aura.defensives"]="TOP", ["bar.exit"]="BOTTOM",
    ["bar.totem"]="BOTTOM", ["unit.totems"]="CENTER", ["spellalerts.auras"]="CENTER",
    ["spellalerts.icons"]="CENTER",
    ["hud.talkinghead"]="BOTTOM", ["hud.extraabilities"]="BOTTOM",
    ["hud.lossofcontrol"]="CENTER", ["hud.lootframe"]="TOPLEFT",
    ["hud.encounterbar"]="BOTTOM", ["hud.raidwarning"]="TOP",
    ["hud.durability"]="RIGHT", ["hud.timers"]="TOP", ["hud.vehicleseat"]="RIGHT",
    ["hud.archaeology"]="BOTTOM", ["loot.rolls"]="BOTTOM",
}
local function ReadOutlines(root, labels)
    if root:IsForbidden() or root:GetName() or not root:IsVisible()
        or root:GetFrameStrata() ~= "HIGH" or not root:GetScript("OnKeyDown") then return end
    local items = {}
    for _, f in ipairs({root:GetChildren()}) do
        if not f:IsForbidden() and f:GetNumPoints() == 1 then
            local point, relative = f:GetPoint()
            if point == "BOTTOMLEFT" and relative == UIParent then
                for _, box in ipairs({f:GetChildren()}) do
                    if not box:IsForbidden() then
                        for _, region in ipairs({box:GetRegions()}) do
                            if region:GetObjectType() == "FontString" then
                                local text = region:GetText()
                                local key = (not issecretvalue or not issecretvalue(text))
                                    and (not canaccessvalue or canaccessvalue(text)) and labels[text]
                                if key and (extras[key] or key == "unit.player" or key == "bar.main"
                                    or key == "hud.cooldownbars") then
                                    -- A different role may leave an old hidden outline in
                                    -- the pool. Reject ambiguity per key, not the entire HUD.
                                    local old = items[key]
                                    if old == nil or old == f then items[key] = f
                                    elseif old and old:IsVisible() ~= f:IsVisible() then
                                        if f:IsVisible() then items[key] = f end
                                    else items[key] = false end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    if items["unit.player"] and items["bar.main"] then return items end
end
local function GetMoverExtras(api, rect, saved, slots, classic)
    local tracked = classic and not rect.isSpanned and not saved["hud.cooldownbars"]
    if not moving or (not rect.isSpanned and not slots and not tracked) or not api.Elements or InCombatLockdown() then return end
    local labels, handles = {}
    -- DPP carries several Blizzard systems itself, under the unlisted
    -- "core" owner. These include RaidWarningFrame and the loot window.
    local owners = {core=true}
    for _, module in ipairs(api:Modules()) do owners[module.key] = true end
    for owner in pairs(owners) do
        for _, e in ipairs(api:Elements(owner) or {}) do
            if e.label and e.key then
                labels[e.label] = labels[e.label] == nil and e.key or false
            end
        end
    end
    for _, root in ipairs({UIParent:GetChildren()}) do
        local ok, items = pcall(ReadOutlines, root, labels)
        if ok and items then
            if handles then return end
            handles = items
        end
    end
    if not handles then return end
    local HUD, result = API.GetBridgeNamespace("HUD"), {}
    if tracked then
        -- 0.8.5 Classic computes a 230-unit Tracked Bars slot but the
        -- viewer can be wider. Blizzard clamps the viewer independently.
        -- Align just a clipped hit box with that measured visible edge.
        local b = handles["hud.cooldownbars"] and HUD.Bounds(handles["hud.cooldownbars"], true)
        local v = b and _G.BuffBarCooldownViewer and HUD.Bounds(_G.BuffBarCooldownViewer, true)
        if v and b.left < rect.left-1 and math.abs(v.left-rect.left) < 1
            and math.abs(b.width-v.width) < 1 and math.abs(b.bottom-v.bottom) < 1
            and b.width <= rect.width and b.bottom >= rect.bottom and b.bottom+b.height <= rect.top then
            result["hud.cooldownbars"] = {zone="Screen",point="BOTTOMLEFT",relPoint="BOTTOMLEFT",
                x=rect.left, y=b.bottom}
        end
        return result
    end
    for key, anchor in pairs(extras) do
        local at = slots and slots[key]
        local b = (rect.isSpanned or at) and not saved[key] and HUD.Bounds(handles[key])
        if b and b.width <= rect.width and b.height <= rect.height then
            local dx, dy = API.GetGameAnchorDelta(anchor, b)
            if at then dx, dy = at.left - b.left, at.bottom - b.bottom end
            result[key] = {zone="Screen", point="BOTTOMLEFT", relPoint="BOTTOMLEFT",
                x=math.max(rect.left, math.min(rect.right - b.width, b.left + dx)),
                y=math.max(rect.bottom, math.min(rect.top - b.height, b.bottom + dy))}
        end
    end
    return result
end
local pending, queued, settling, profileTimer, lastRefresh
local startupTicks = 0
local function RefreshPreset(displaySettled)
    if settling or InCombatLockdown() or API.IsGeometryTransitionActive() then pending = true; return end
    -- A fit can itself raise LAYOUT_ELEMENTS_CHANGED. Consume only the
    -- request we are servicing so a new one survives this pass.
    pending = false
    local namespace = API.GetBridgeNamespace("DefaultUIPlusPlus")
    if moving and findToolbar and not namespace.MoverToolbar then
        local ok, frame = API.CallBridgeFeature("DefaultUIPlusPlus", "panels", findToolbar)
        if ok then namespace.MoverToolbar = frame end
    end
    local provider = namespace.Transfer
    if provider and provider.RefreshPreset and not provider:RefreshPreset(moving, displaySettled) then pending = true end
    if not pending and GetTime then lastRefresh = GetTime() end
end
local function Schedule(coalesce)
    pending = true
    if queued or settling or not C_Timer or not C_Timer.After or InCombatLockdown() then return end
    queued = true
    -- Registration and size changes during a stock solve can arrive on
    -- consecutive frames. Keep the first response immediate, then share
    -- one trailing read. A continuing burst cannot extend this deadline.
    local delay = 0
    if coalesce == true and not moving and lastRefresh and GetTime then
        delay = math.max(0, .1 - (GetTime() - lastRefresh))
    end
    C_Timer.After(delay, function()
        queued = false
        if pending then RefreshPreset() end
    end)
end

-- 0.8.5 Compat/Systems samples the holder on both SetPoint and SetSize.
-- The Chat module also runs Frame.Apply the frame after LAYOUT_CHANGED,
-- resizing *before* it clears its anchor. This can trigger yet another
-- solve. Wait for quiet and two distinct frames before projecting chat
-- alone. The player, bars and other rows need not wait for these reads.
local chatHolder, chatEvents, chatTimer, chatWanted, chatReady
local chatTicket = 0
local watchedChat = setmetatable({}, {__mode = "k"})
-- Move Frames can stay open through unrelated refreshes. ResumeChat
-- also checks the original anchor, so an actual edit keeps its new point.
local function ChatDragActive()
    return moving and (not IsMouseButtonDown or IsMouseButtonDown("LeftButton"))
end
local function BeforeChatRead(ready)
    if not chatHolder or InCombatLockdown() then return end
    local provider = API.GetBridgeNamespace("DefaultUIPlusPlus").Transfer
    if not provider or not provider.SuspendChat then return end
    local ok, released = API.CallBridgeFeature("DefaultUIPlusPlus", "chat", provider.SuspendChat, provider, chatHolder)
    if not ok then return end
    chatWanted = chatWanted or released
    chatTicket = chatTicket + 1
    local ticket = chatTicket
    -- First discovery already requires a stable game rectangle. Applying
    -- a Blizzard layout can also leave the holder at the same size and
    -- point. Wait for both deferred reads in these cases, adding the
    -- longer quiet period only if another change intervenes.
    if ready == false or ChatDragActive() or profileTimer or API.IsGeometryTransitionActive() then
        chatReady = nil
    elseif ready == true and not chatTimer then
        chatReady = true
    end
    if chatTimer then chatTimer:Cancel() end
    local function WaitForReads()
        if ticket ~= chatTicket then return end
        chatTimer = C_Timer.NewTimer(0, function()
            if ticket ~= chatTicket then return end
            chatTimer = C_Timer.NewTimer(0, function()
                if ticket ~= chatTicket then return end
                chatTimer, chatReady = nil, nil
                if chatWanted then chatWanted = nil; Schedule() end
            end)
        end)
    end
    if chatReady then WaitForReads() else chatTimer = C_Timer.NewTimer(.4, WaitForReads) end
    return released and ticket
end

local function FinishChatRead(ticket)
    if not ticket or ticket ~= chatTicket or not chatTimer then return end
    local provider = API.GetBridgeNamespace("DefaultUIPlusPlus").Transfer
    if not provider then return end
    local ok, restored = API.CallBridgeFeature("DefaultUIPlusPlus", "chat", provider.ResumeChat, provider, chatHolder)
    if not ok or not restored then return end
    chatTimer:Cancel()
    chatTimer, chatWanted, chatReady = nil, nil, nil
    return true
end
local function Soon(key, callback)
    return API.CallBridgeFeature("DefaultUIPlusPlus", "chat", options.Soon, options, key, 0, callback)
end

-- 0.8.5 PlaceAll clears the holder before SetPoint samples it and
-- LAYOUT_CHANGED queues Chat's Frame.Apply. Queue the next suspension
-- here, before Frame.Apply, and its finish from the listener registered
-- after Chat has attached the window. Without a matching pair, keep
-- the normal delay. A size or geometry change invalidates the ticket.
local chatPair, afterChat, exitRead, warmChat
local function ChatPointCleared(self)
    if self ~= chatHolder then return end
    -- DPP 0.8.7 can run a queued PlaceAll and a screen refit in one
    -- scheduler tick. Only the latter announces LAYOUT_CHANGED. Keep
    -- the first suspension until that event instead of losing its pair.
    local now = GetTime and GetTime()
    if now and chatPair and chatPair.time == now and chatPair.ticket == chatTicket
        and chatTimer and chatWanted and not ChatDragActive() and not profileTimer
        and not API.IsGeometryTransitionActive() then return end
    -- A refit can run inside the second Edit Mode exit read. In that
    -- case the holder is already released. Let the matching layout
    -- notification finish the new ticket before render. A size change
    -- invalidates exitRead and an unmatched clear keeps the full delay.
    local paired = chatReady or exitRead == chatTicket
    local eligible = afterChat and not ChatDragActive() and not profileTimer and not API.IsGeometryTransitionActive()
        and (not chatTimer or paired)
    local before = chatTicket
    local released = BeforeChatRead()
    if not eligible or not (released or (paired and chatWanted)) then return end
    local pair = {ticket = chatTicket, before = before, time = now}
    if Soon("Offhand.chat.apply", function()
        if chatPair == pair then chatPair = nil end
        if pair.restored and pair.ticket == chatTicket and not chatTimer then
            -- A second PlaceAll can run during this same Frame.Apply.
            -- Let its new ticket take over unless size or geometry changed.
            pair.reading = BeforeChatRead(true)
        end
    end) then chatPair = pair end
end
local function AfterChatLayout()
    local pair = chatPair
    chatPair = nil
    if not pair or pair.ticket ~= chatTicket or ChatDragActive() or profileTimer then return end
    if Soon("Offhand.chat.applied", function()
        -- Frame.Apply can call Layout:SetDefault and place just chat
        -- without another LAYOUT_CHANGED. Only carry that one clear
        -- through this same read. An intervening resize, edit or other
        -- invalidation still requires a new layout review.
        local ticket = pair.reading
        if ticket and chatReady and chatPair and chatPair.before == ticket
            and not moving and not profileTimer then ticket = chatPair.ticket end
        FinishChatRead(ticket)
    end) then
        local function finish()
            if pair.ticket ~= chatTicket or ChatDragActive() or profileTimer
                or InCombatLockdown() or API.IsGeometryTransitionActive() then return end
            pair.restored = FinishChatRead(pair.ticket)
            -- A stock Centered solve has no MovedRects delay. Consume its
            -- queued fit before paint, respecting Schedule's 100 ms budget.
            if pair.restored and pending and not settling and not moving and GetTime and lastRefresh
                and GetTime() - lastRefresh >= .1 then
                local provider = API.GetBridgeNamespace("DefaultUIPlusPlus").Transfer
                if provider and provider.centeredDefaults then RefreshPreset() end
            end
        end
        if warmChat and warmChat.ticket == pair.before then warmChat.finish = finish
        else finish() end
    end
end

-- Closing Blizzard Edit Mode alone doesn't move the holder. DPP 0.8.5
-- reads it twice, in Layout's EDIT_MODE_CHANGED listener and in Systems'
-- placeAll on the next scheduler tick. Release the clamp only inside
-- those ticks, restoring it before render. A real layout change takes
-- a new ticket and still gets the full settling window above.
local function WatchChatExit(events)
    if not options or type(options.Soon) ~= "function" then
        EventRegistry:RegisterCallback("EditMode.Exit", BeforeChatRead, events)
        return
    end
    local function Finish()
        local ticket = exitRead
        exitRead = nil
        return FinishChatRead(ticket)
    end
    -- CallbackRegistry dispatches callbacks with bound arguments before
    -- plain functions (DPP's Compat/EditMode.lua). Soon uses the same
    -- ordered queue as DPP's notify and placeAll jobs.
    EventRegistry:RegisterCallback("EditMode.Exit", function(_, key)
        if InCombatLockdown() then return end
        if chatTimer then return BeforeChatRead() end
        local current = chatTicket
        if not Soon(key, function()
            if current ~= chatTicket then return end
            exitRead = BeforeChatRead()
            local first = exitRead
            if first then
                Soon(key, function()
                    if first == chatTicket and not chatTimer then exitRead = BeforeChatRead() end
                end)
            end
        end) then BeforeChatRead() end
    end, events, "Offhand.chat.read")
    options:On("EDIT_MODE_CHANGED", function(active)
        if not active and Finish() then Soon("Offhand.chat.finish", Finish) end
    end)
end
-- Offhand knows about its own restore click before EditMode:OnLayouts
-- queues DPP's reads. Leave chat in place for the click frame, then
-- suspend inside that next scheduler tick, before Systems and Layout.
local pendingRestore
local function BeforeLayoutRestore()
    if not afterChat or not chatHolder or chatTimer or moving or profileTimer
        or InCombatLockdown() or API.IsGeometryTransitionActive() then return end
    local restore = {ticket = chatTicket}
    if Soon("Offhand.chat.restore", function()
        if pendingRestore ~= restore then return end
        pendingRestore = nil
        if restore.notified and restore.ticket == chatTicket then restore.reading = BeforeChatRead(true) end
    end) then
        pendingRestore = restore
        -- Queue after SetActiveLayout returns, so DPP has enqueued its
        -- own read regardless of the native event subscription order.
        return function()
            if restore.notified then
                Soon("Offhand.chat.restored", function() FinishChatRead(restore.reading) end)
            end
        end
    end
end

-- Core/Scheduler processes already queued jobs in order. On first contact
-- the latest Frame.Apply may already be queued, so follow it on that tick.
-- A new read, resize or profile switch invalidates the ticket and keeps
-- the normal timer fallback. Never reuse geometry from the initial fit.
local function FirstChatRead()
    if not afterChat or not chatReady or moving then return end
    local ticket = chatTicket
    Soon("Offhand.chat.first", function()
        if ticket ~= chatTicket or not chatReady or not chatTimer or not chatWanted
            or not afterChat or moving or profileTimer or settling or InCombatLockdown()
            or API.IsLoggingOut() or API.IsGeometryTransitionActive() then return end
        chatTimer:Cancel()
        chatTicket = chatTicket + 1
        chatTimer, chatReady, chatWanted = nil, nil, nil
        RefreshPreset()
    end)
end

-- DPP samples SetSize, not SetWidth. Only ignore the matching synchronous
-- OnSizeChanged from our one width adjustment on a new stock holder.
local widthHolder, fittingWidth
local function SetChatWidth(holder, width)
    widthHolder, fittingWidth = holder, width
    local ok, err = pcall(holder.SetWidth, holder, width)
    widthHolder, fittingWidth = nil, nil
    if not ok then error(err) end
end

local function WatchChat(holder, unchanged)
    if not holder then
        warmChat = nil
        if chatTimer then chatTimer:Cancel() end
        chatTicket = chatTicket + 1
        chatHolder, chatTimer, chatReady, chatWanted, chatPair = nil, nil, nil, nil, nil
        return
    end
    if not holder.ClearAllPoints or not hooksecurefunc or not CreateFrame
        or not C_Timer or not C_Timer.After or not C_Timer.NewTimer then return end
    if not chatEvents then
        local events = CreateFrame("Frame")
        for _, event in ipairs({"DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED", "EDIT_MODE_LAYOUTS_UPDATED",
            "UPDATE_CHAT_WINDOWS"}) do events:RegisterEvent(event) end
        events:RegisterUnitEvent("PLAYER_SPECIALIZATION_CHANGED", "player")
        events:SetScript("OnEvent", function(_, event)
            if event == "EDIT_MODE_LAYOUTS_UPDATED" and pendingRestore and pendingRestore.ticket == chatTicket then
                pendingRestore.notified = true
                return
            end
            BeforeChatRead(event == "EDIT_MODE_LAYOUTS_UPDATED")
        end)
        if EventRegistry and EventRegistry.RegisterCallback then
            WatchChatExit(events)
        end
        if options and type(options.Soon) == "function" then
            afterChat = API.CallBridgeFeature("DefaultUIPlusPlus", "chat", options.On, options,
                "LAYOUT_CHANGED", AfterChatLayout)
        end
        chatEvents = events
    end
    if not watchedChat[holder] then
        hooksecurefunc(holder, "ClearAllPoints", ChatPointCleared)
        if holder.HookScript then
            holder:HookScript("OnSizeChanged", function(self, width)
                if self == widthHolder and width == fittingWidth then return end
                if self == chatHolder then BeforeChatRead(false) end
            end)
        end
        watchedChat[holder] = true
    end
    if chatHolder ~= holder then
        local first = not chatHolder
        chatHolder = holder
        -- A settled resize from a known single-screen holder requires
        -- no width write. DPP has already sampled UPDATE_CHAT_WINDOWS
        -- synchronously. Its next PlaceAll clears this holder before
        -- sampling, so the paired hooks above cover the pending solve.
        if first and unchanged and afterChat and not chatTimer and not settling and not profileTimer
            and not moving and not InCombatLockdown() and not API.IsGeometryTransitionActive()
            and not API.IsLoggingOut() then
            -- In 0.8.7 Scale.announce sends LAYOUT_CHANGED then SCALE_CHANGED
            -- in one job. Chat calls SetSize in the latter even at unchanged
            -- size. Let it sample native chat before restoring the clamp.
            -- Queue now, ahead of the following tick's Frame.Apply. If the
            -- scale job never places chat, the initial fit stays untouched.
            if HasDeferredLayout(ModuleVersion("DefaultUIPlusPlus")) then
                local warm = {ticket = chatTicket}
                if Soon("Offhand.chat.warm", function()
                    if warmChat ~= warm then return end
                    warmChat = nil
                    if warm.finish then warm.finish() end
                end) then warmChat = warm end
            end
            return true
        end
        BeforeChatRead(first)
        if first then FirstChatRead() end
    end
    if chatTimer then chatWanted = true; return end
    return true
end
local function RefreshCooldowns()
    if moving or profileTimer then return end
    local provider = API.GetBridgeNamespace("DefaultUIPlusPlus").Transfer
    if provider and provider.RefreshCooldowns then
        API.CallBridgeFeature("DefaultUIPlusPlus", "cooldowns", provider.RefreshCooldowns, provider)
    end
end
-- On a spanned reload DPP registers the pieces in Cooldowns.laySoon,
-- after its first layout notification. Use the same ordered queue to
-- look up the newly attached viewers once. Never cache a geometry here.
local function AfterCooldownRegistration()
    if not moving and not profileTimer and options and type(options.Soon) == "function"
        and HasDeferredLayout(ModuleVersion("DefaultUIPlusPlus")) then
        API.CallBridgeFeature("DefaultUIPlusPlus", "cooldowns", options.Soon, options,
            "Offhand.cooldowns.registered", 0, RefreshCooldowns)
    end
end
-- Layout.watchSize queues a single place(key) in DPP's own next
-- OnUpdate. That placement clears and rewrites the piece without a
-- LAYOUT_CHANGED. A full PlaceAll in the resize frame can make an
-- identical write before the queued placement runs. Keep the watch
-- through that frame. Offhand's offset-only writes never clear points.
local watchedCooldowns = setmetatable({}, {__mode="k"})
local function WatchCooldown(holder)
    if watchedCooldowns[holder] or not holder.HookScript or not hooksecurefunc then return end
    local resizedAt, cleared
    holder:HookScript("OnSizeChanged", function() resizedAt = GetTime() end)
    hooksecurefunc(holder, "ClearAllPoints", function()
        cleared = resizedAt
    end)
    hooksecurefunc(holder, "SetPoint", function()
        if not cleared then return end
        if cleared == resizedAt and GetTime() ~= resizedAt then resizedAt = nil end
        cleared = nil
        RefreshCooldowns()
    end)
    watchedCooldowns[holder] = true
end
-- A second PlaceAll can run after DisplaySettled but before the first
-- render. Repair a lost projection in the same LAYOUT_CHANGED callback.
-- Do not start a second fit if the first one raises another notification.
local fittingDefaults
local function FitUnstored(provider, replay)
    if fittingDefaults or moving or profileTimer or InCombatLockdown() or not provider or not provider.RefreshPreset
        or API.IsGeometryTransitionActive() or API.IsLoggingOut() or not ReviewedMover() then return end
    if replay and (not provider.LostProjection or not provider:LostProjection()) then return end
    fittingDefaults = true
    API.CallBridgeFeature("DefaultUIPlusPlus", "stockFit", provider.RefreshPreset, provider, false, true, true)
    fittingDefaults = nil
end

-- ActionBars registers its own listeners after the early preset observer.
-- Its syncBars registers the band again, overwriting PlaceAll's result.
-- Subscribe once after module startup so this runs after both writes.
local watchedLayout
local function AfterModules()
    FitUnstored(API.GetBridgeNamespace("DefaultUIPlusPlus").Transfer, true)
end
-- The 0.8.7 scheduler batches the silent watchSize and bars.collection
-- writes. A Soon job can run before the last of those writes. Check the
-- existing anchors after the scheduler for four updates, then detach.
local verifier, remaining
local function VerifyPlacement(self)
    remaining = remaining - 1
    if remaining <= 0 then self:SetScript("OnUpdate", nil) end
    AfterModules()
end
local function VerifyNextFrames()
    if moving or not CreateFrame or InCombatLockdown() or not HasDeferredLayout(ModuleVersion("DefaultUIPlusPlus"))
        or API.IsLoggingOut() then return end
    if not verifier then verifier = CreateFrame("Frame") end
    remaining = 4
    verifier:SetScript("OnUpdate", VerifyPlacement)
end
local function AfterLayout()
    AfterModules()
    VerifyNextFrames()
end
local watchedBands = setmetatable({}, {__mode="k"})
local function WatchBand(band)
    if watchedBands[band] or not band.HookScript then return end
    band:HookScript("OnSizeChanged", VerifyNextFrames)
    watchedBands[band] = true
end
local function WatchLayout()
    if watchedLayout == options or not ReviewedMover() then return end
    watchedLayout = options
    for _, event in ipairs({"LAYOUT_CHANGED", "SCALE_CHANGED"}) do
        API.CallBridgeFeature("DefaultUIPlusPlus", "stockFit", options.On, options, event, AfterLayout)
    end
end

-- Layout:PlaceAll defers its MovedRects comparison to the next frame.
-- Projecting stored forms or pet bars before that read can trigger a new
-- solve and another LAYOUT_CHANGED for every projection. Wait for the last
-- solve before touching those anchors, including queued callbacks.
local function PresetChanged(switching)
    if not chatPair or chatPair.ticket ~= chatTicket then BeforeChatRead() end
    if not C_Timer or not C_Timer.NewTimer or InCombatLockdown() then return Schedule() end
    if settling then settling:Cancel() end
    if not switching then
        RefreshCooldowns()
        if not lastRefresh or API.IsGeometryTransitionActive() then AfterCooldownRegistration() end
    end
    local provider = API.GetBridgeNamespace("DefaultUIPlusPlus").Transfer
    if not moving and provider and provider.centeredDefaults then
        -- Neither small bar is stored. The pack has no MovedRects to
        -- compare and a full debounce would flash the player at the seam.
        settling = nil
        return Schedule(true)
    end
    settling = C_Timer.NewTimer(.2, function()
        -- A slow render can consume the entire debounce within one frame.
        -- DPP schedules its zero-delay MovedRects read *after* notifying
        -- listeners. Keep the guard until that frame has completed.
        settling = C_Timer.NewTimer(0, function()
            settling = nil
            RefreshPreset()
        end)
    end)
end
-- Modules:ProfileChanged dispatches PROFILE_CHANGED before applying the
-- remaining modules one per frame. Recheck the final profile independently
-- of the shorter hover debounce. A newer switch replaces the previous one.
local function ProfileChanged()
    chatReady, chatPair = nil, nil
    local provider = API.GetBridgeNamespace("DefaultUIPlusPlus").Transfer
    if provider then provider.centeredDefaults = nil end
    PresetChanged(true)
    if not C_Timer or not C_Timer.NewTimer then return end
    if profileTimer then profileTimer:Cancel() end
    profileTimer = C_Timer.NewTimer(1, function()
        profileTimer = nil
        RefreshPreset()
    end)
end
-- 0.8.5 can leave the Blizzard systems in use while their module runs.
-- Snapshot the Forever cards at enable, when OnEnable has made its claims.
-- A later profile, trial or saved setting cannot return a protected system
-- until reload. Chat/Frame.lua and Windows/Tracker.lua keep positioning
-- their frames even with the Forever appearance.
local running, native, folders = {}, {}, {}
local function HasReplacement(api, key)
    local elements = api:Elements(key)
    if type(elements) ~= "table" then return true end
    for _, element in ipairs(elements) do
        local id = element.key
        if type(id) ~= "string" then return true end
        if key == "actionbars" and id:match("^bar%.") and id ~= "bar.micro" and id ~= "bar.bags"
            or key == "unitframes" and id:match("^unit%.") and id ~= "unit.totems"
            or key == "groupframes" and (id == "group.raid" or id == "group.party")
            or key == "minimap" and id == "minimap"
            or key == "statusbars" and (id == "status.loose" or id == "status.xp") then return true end
    end
    return false
end
local function UsesNative(api, key)
    local folder = folders[key]
    if not ReviewedMover() or not ReviewedModule(folder)
        or not API.HasBridgeMethods("DefaultUIPlusPlus", "ownership", api,
            "Values", "Elements", "Trying", "Unsaved", "ReloadWanted")
        or api:Trying() or api:Unsaved() or api:ReloadWanted() then return false end
    local v = api:Values(key)
    if type(v) ~= "table" then return false end
    -- Mixed unit families stay with the suite. A disabled party or raid
    -- switch can itself claim the Blizzard frame (GroupFrames/Pure/Versions).
    local handedBack = key == "actionbars" and v.foreverBars == true
        or key == "unitframes" and type(v.frames) == "table" and not next(v.frames)
        or key == "groupframes" and v.partyFrames == "forever" and v.raidFrames == "forever"
            and v.showParty == true and v.showGrid == true
        or (key == "minimap" or key == "statusbars") and v.forever == true
    return handedBack and not HasReplacement(api, key)
end
local function StateChanged(key, state, api)
    -- Re-enabling Chat can put its listener after ours for this session.
    if key == "chat" and state ~= "enabled" then afterChat, chatPair = nil, nil end
    -- A pending profile switch can mean either enabling or disabling at
    -- reload. Keep the last observed running state until it resolves.
    if state == "pendingReload" then return end
    if state ~= "enabled" then
        running[key], native[key] = false, nil
    elseif not running[key] then
        running[key] = true
        if not folders[key] or key == "chat" or key == "windows" then return end
        local ok, released = API.CallBridgeFeature("DefaultUIPlusPlus", "ownership", UsesNative, api, key)
        if ok and released then native[key] = true end
    end
end

-- Core/Blizzard.lua fires this when a claim takes effect, including when
-- a group is intentionally hidden without a replacement element. Units
-- and groups can be taken over live but only returned after reload.
local function ClaimChanged(system)
    if system == "party" or system == "raid" then native.groupframes = nil
    elseif system == "player" or system == "target" or system == "focus"
        or system == "pet" or system == "boss" then native.unitframes = nil end
end

local function Connect()
    local suite = _G.DefaultUIPlusPlus
    if type(suite) ~= "table" or type(suite.OptionsAPI) ~= "function" then return end
    if options then return options end
    local api = suite:OptionsAPI()
    if not api or type(api.Modules) ~= "function" or type(api.On) ~= "function" then return end
    local modules = api:Modules()
    if type(modules) ~= "table" then return end
    for _, row in ipairs(modules) do StateChanged(row.key, row.state, api) end
    api:On("MODULE_STATE_CHANGED", function(key, state) StateChanged(key, state, api) end)
    api:On("MOVER_TOGGLED", function(active)
        moving = active == true
        if not moving then API.GetBridgeNamespace("DefaultUIPlusPlus").MoverToolbar = nil end
        Schedule()
    end)
    if ReviewedMover() then
        API.GetBridgeNamespace("DefaultUIPlusPlus").GetMoverExtras = GetMoverExtras
        API.GetBridgeNamespace("DefaultUIPlusPlus").WatchChat = WatchChat
        API.GetBridgeNamespace("DefaultUIPlusPlus").WatchCooldown = WatchCooldown
        API.GetBridgeNamespace("DefaultUIPlusPlus").WatchBand = WatchBand
        API.GetBridgeNamespace("DefaultUIPlusPlus").SetChatWidth = SetChatWidth
        api:On("CLAIM_CHANGED", ClaimChanged)
        api:On("LAYOUT_ELEMENTS_CHANGED", function() Schedule(true) end)
        api:On("SCALE_CHANGED", function() Schedule() end)
    end
    api:On("LAYOUT_CHANGED", function() PresetChanged(false) end)
    api:On("LAYOUT_STORED", function(key)
        local provider = API.GetBridgeNamespace("DefaultUIPlusPlus").Transfer
        if provider then provider.centeredDefaults = nil end
        if provider and provider.StoredPosition then provider:StoredPosition(key) end
        Schedule()
    end)
    api:On("PROFILE_CHANGED", ProfileChanged)
    options = api
    BindPanels(api)
    Schedule()
    return api
end

-- Minimap/SmallMap.lua builds this anonymous window lazily. Require the
-- canvas inset and the high chrome layer as well as the root's identity.
local small = {}
local function SmallCanvas(root)
    if root:IsForbidden() or root:GetName() or root:GetFrameStrata() ~= "LOW"
        or root:GetFrameLevel() ~= 1000 or root:GetParent() ~= UIParent or root:IsProtected()
        or not root:IsMovable() or not root:IsClampedToScreen() then return end
    local canvas, chrome
    for _, child in ipairs({root:GetChildren()}) do
        if not child:IsForbidden() and not child:IsProtected() then
            if child:GetFrameLevel() == 9500 then chrome = true end
            if child.GetMapID and child.ScrollContainer and child:GetNumPoints() == 2 then
                for i, corner in ipairs({"TOPLEFT", "BOTTOMRIGHT"}) do
                    local p, owner, rel, x, y = child:GetPoint(i)
                    local inset = i == 1 and 5 or -5
                    if p ~= corner or owner ~= root or rel ~= corner
                        or math.abs(x - inset) > .01 or math.abs(y + inset) > .01 then return end
                end
                canvas = child
            end
        end
    end
    if chrome then return canvas end
end

-- A late layout pass can invalidate the pixel offsets even after the
-- root has settled. Verify the existing canvas on the bridge tick. Limit
-- consecutive writes that don't stick, not reads or skipped animations.
local function RepairSmallScroll(helpers, canvas)
    local scroll = canvas.ScrollContainer
    if scroll:IsForbidden() or scroll:IsProtected() or scroll:GetParent() ~= canvas
        or not scroll:IsVisible() or not scroll.Child or scroll.Child:IsForbidden()
        or scroll.Child:IsProtected() or scroll.Child:GetParent() ~= scroll
        or not API.HasBridgeMethods("DefaultUIPlusPlus", "smallMapPan", scroll,
            "GetCurrentScrollX", "GetCurrentScrollY", "SetNormalizedHorizontalScroll",
            "GetNormalizedHorizontalScroll", "GetNormalizedVerticalScroll",
            "SetNormalizedVerticalScroll", "IsPanning", "IsZoomingIn", "IsZoomingOut")
        or scroll:IsPanning() or scroll:IsZoomingIn() or scroll:IsZoomingOut() then return end
    local x, y = scroll:GetCurrentScrollX(), scroll:GetCurrentScrollY()
    if not helpers.PublicNumber(x) or not helpers.PublicNumber(y)
        or x < 0 or x > 1 or y < 0 or y > 1 then return end
    local l, r, t, b = helpers.FrameBounds(scroll)
    local left, right, top, bottom = helpers.FrameBounds(scroll.Child)
    if not l or not left or r <= l or t <= b or right <= left or top <= bottom then return end
    -- Forever can still draw the child at the correct point while the
    -- scroll frame retains a different offset for its next layout.
    local nx, ny = scroll:GetNormalizedHorizontalScroll(), scroll:GetNormalizedVerticalScroll()
    if not helpers.PublicNumber(nx) or not helpers.PublicNumber(ny) then return end
    local dx = math.max(math.abs(left + (right - left) * x - (l + r) / 2), math.abs(nx - x) * (right - left))
    local dy = math.max(math.abs(top - (top - bottom) * y - (t + b) / 2), math.abs(ny - y) * (top - bottom))
    if dx <= 1 and dy <= 1 then
        small.attempts = nil
        return
    end
    if (small.attempts or 0) >= 3 then return end
    small.attempts = (small.attempts or 0) + 1
    if dx > 1 then scroll:SetNormalizedHorizontalScroll(x) end
    if dy > 1 then scroll:SetNormalizedVerticalScroll(y) end
end

local function FitSmallMap(releaseOnly)
    if releaseOnly and not (small.root and small.original and small.applied) then return end
    local h = UIParent:GetHeight()
    if h ~= small.height then small.priorHeight, small.height = small.height, h end
    if InCombatLockdown() or (not releaseOnly and API.IsGeometryTransitionActive()) or API.IsLoggingOut()
        or API.IsNativeGamepadInterface() or not options.ProfileName
        or (IsMouseButtonDown and IsMouseButtonDown("LeftButton")) then return end
    local enabled = API.IsEnabled()
    if not enabled and not small.applied then return end
    local helpers = API.GetOptionsWindowHelpers()
    local sv = _G.DefaultUIPlusPlusDB
    local profiles = type(sv) == "table" and rawget(sv, "profiles")
    local profile = type(profiles) == "table" and rawget(profiles, options:ProfileName())
    local modules = type(profile) == "table" and rawget(profile, "modules")
    local minimap = type(modules) == "table" and rawget(modules, "minimap")
    local place = type(minimap) == "table" and rawget(minimap, "mapPlace")
    -- DPP defers even constructing its small map while the world map
    -- is open. Only search on a real opening, with one late-load retry.
    if not helpers or type(place) ~= "table" or rawget(place, "shown") ~= true
        or (WorldMapFrame and WorldMapFrame:IsShown()) then
        small.searches, small.attempts = nil, nil
        return
    end
    if not ReviewedMover() or not ReviewedModule("DefaultUIPlusPlus_Minimap") then return end
    if not small.root then
        if (small.searches or 0) >= 2 then return end
        small.searches = (small.searches or 0) + 1
        local found
        for _, f in ipairs({UIParent:GetChildren()}) do
            local ok, canvas = pcall(SmallCanvas, f)
            if ok and canvas then
                if found then return end
                found = f
            end
        end
        small.root = found
    end
    local root = small.root
    if not root or not helpers.CanLayoutAddonOptions(root) or not root:IsVisible() then return end
    local canvas = SmallCanvas(root)
    if not canvas then return end
    local w, scale = UIParent:GetWidth(), UIParent:GetEffectiveScale()
    if small.w ~= w or small.h ~= h or small.scale ~= scale then
        small.w, small.h, small.scale = w, h, scale
        small.attempts = nil
    end
    if enabled and not releaseOnly then RepairSmallScroll(helpers, canvas) end
    -- Only keep() after a drag or grip resize records these fields.
    if rawget(place, "left") or rawget(place, "top") or rawget(place, "width") then
        small.applied, small.original = nil, nil
        return
    end
    local metrics = API.GetOptionsMetrics()
    local owned = helpers.OwnsOptionsPoint(root, small)
    if releaseOnly and metrics then return end
    if not metrics then
        if not owned or not small.original or h <= 0 then return end
        -- DPP's unsaved settle() point is relative to the canvas height.
        -- A portrait span's original top can be above the restored window.
        local original = small.original
        if math.abs(original[5] - h * .7) > 1 then
            original = {"TOPLEFT", UIParent, "BOTTOMLEFT", original[4], h * .7}
        end
        if API.UpdateBridgePoint("DefaultUIPlusPlus", "smallMap", root, original) then
            small.original, small.applied = nil, nil
        end
        return
    end
    local point = owned and small.original or helpers.ReadWindowPoint(root)
    -- settle() snaps to the pixel grid. The map may have been built
    -- before the display changed, then remained hidden across the resize.
    local gameHeight = metrics.gameTop - metrics.gameBottom
    if not point or point[1] ~= "TOPLEFT" or point[2] ~= UIParent or point[3] ~= "BOTTOMLEFT"
        or root:GetEffectiveScale() ~= scale or math.abs(root:GetWidth() - 430) > 1
        or math.abs(root:GetHeight() - 290) > 1 or math.abs(point[4] - 28) > 1
        or (not owned and math.abs(point[5] - h * .7) > 1
            and math.abs(point[5] - gameHeight * .7) > 1
            and math.abs(point[5] - (small.priorHeight or h) * .7) > 1) then return end
    local x = metrics.gameLeft + point[4]
    local y = metrics.gameBottom + gameHeight * .7
    local current = owned and small.applied or point
    if x + root:GetWidth() > metrics.gameRight or y - root:GetHeight() < metrics.gameBottom
        or (math.abs(current[4] - x) < .01 and math.abs(current[5] - y) < .01) then return end
    if API.UpdateBridgePoint("DefaultUIPlusPlus", "smallMap", root, {"TOPLEFT", UIParent, "BOTTOMLEFT", x, y}) then
        small.original, small.applied = point, helpers.ReadWindowPoint(root)
    end
end

-- A restored window clamps the old Mainhand anchor against its far edge
-- until the display timer fires. Release just our unchanged default point
-- here. Leave canvas scrolling and all discovery to the settled pass.
if API.RegisterGeometryCallback then
    API.RegisterGeometryCallback(small, function(rect, reason)
        if (reason ~= "DISPLAY_SIZE_CHANGED" and reason ~= "UI_SCALE_CHANGED")
            or rect.isSpanned or not small.applied or not options or not running.minimap then return end
        API.CallBridgeFeature("DefaultUIPlusPlus", "smallMap", function()
            local m = API.GetViewportMetrics()
            if not m or m.isSpanned then return end
            -- Window borders leave the client slightly smaller than the
            -- monitor. Forever reports MISMATCH even after a good restore.
            -- Only release early if the old anchor no longer fits at all.
            if m.topologyStatus ~= "RESTORED" and (m.topologyStatus ~= "MISMATCH"
                or small.applied[4] + small.root:GetWidth() <= rect.width) then return end
            local pw, ph = GetPhysicalScreenSize()
            if pw ~= m.physicalWidth or ph ~= m.physicalHeight or ph <= 0 or rect.height <= 0
                or math.abs(rect.width / rect.height - pw / ph) > .001 then return end
            FitSmallMap(true)
        end)
    end)
end

local editor = {name = "DefaultUI++"}
function editor.Available()
    local api = Connect()
    return api and type(api.OpenMover) == "function" and type(api.CanOpenMover) == "function"
        and api:CanOpenMover()
end
function editor.Open()
    if not editor.Available() or (options.Trying and options:Trying())
        or (options.Unsaved and options:Unsaved()) then return false end
    return options:OpenMover()
end
function editor.IsActive()
    return moving == true
end

-- DPP 0.8.5 computes mover hit boxes from its saved placements and the
-- full UIParent. Moving only the artwork would detach it from those boxes.
-- Use the measured Fit preview wherever profile review is supported.
local function AlignmentActions()
    local provider = API.GetBridgeNamespace("DefaultUIPlusPlus").Transfer
    if not provider or not provider:IsAvailable() then return API.HUDEditorActions(editor) end
    local label = string.format(API.GetText("HUD_EDITOR_OPEN"), editor.name)
    local help = API.GetText("HUD_PROFILE_HELP")
    return {{id = editor.name, title = label, primaryLabel = label, status = help,
        primaryTooltip = help, preview = provider,
        onPrimary = function() provider:PreviewFromCommand() end}}
end

local ownership = {}
local function Module(key, folder, roles, report)
    local detect = {global = "DefaultUIPlusPlus", active = function()
        return Connect() and running[key] == true and not native[key]
    end}
    local name = "DefaultUIPlusPlus_" .. folder
    folders[key] = name
    ownership[#ownership + 1] = {role = "hud.layoutSignature", name = name,
        -- Permit review of an active character layout when this suite
        -- takes over. Limit the match to each registered module name.
        suitePattern = "^" .. name .. "$", order = 150 + #ownership, detect = detect, statusOwner = key == "statusbars"}
    for _, role in ipairs(roles) do
        ownership[#ownership + 1] = {role = "hud." .. role, name = name, order = 150, detect = detect,
            beforeLayoutRestore = role == "chat" and BeforeLayoutRestore or nil}
    end
    if report then
        ownership[#ownership + 1] = {role = "report." .. report, name = name, order = 150, detect = detect}
    end
end
Module("actionbars", "ActionBars", {"actionBars"}, "actionBars")
-- Bags dresses Blizzard's windows. Compat/Bags.First treats an anchor
-- to the bag's parent as stock even when Offhand supplied the offsets.
-- The Forever card unregisters the stand without disabling the module.
ownership[#ownership + 1] = {role = "bags.nativeWindowAnchor", name = "DefaultUIPlusPlus_Bags",
    detect = {global = "DefaultUIPlusPlus", active = function()
        if not ReviewedMover() or not ReviewedModule("DefaultUIPlusPlus_Bags") then return false end
        local api = Connect()
        if not api or not running.bags or not API.HasBridgeMethods("DefaultUIPlusPlus", "bags", api, "Elements") then
            return false
        end
        for _, row in ipairs(api:Elements("bags") or {}) do
            if row.key == "bags.window" then return true end
        end
        return false
    end}}
-- 0.8.5 Layout/Cooldowns.lua keeps the four viewers on DPP holders only
-- while Blizzard's default flag is intact and DPP supplies the action bars.
-- Writing a fitted BuffBar offset would hand it back to Edit Mode.
-- The native bottom stack, including SwingTimer, can still be visible
-- before the player activates the matching spanned Edit Mode layout.
local reviewedBars = {global = "DefaultUIPlusPlus", active = function()
    return ReviewedMover() and ReviewedModule(folders.actionbars)
        and Connect() and running.actionbars == true and not native.actionbars
end}

-- ActionBars dresses LibActionButton labels with stock font objects, but
-- their direct heights and outlines still come from button.config.text.
-- Recover only the measured resize drift. UpdateConfig would also rewrite
-- secure attributes, anchors, visibility and colors.
local function RepairButtonLabel(button, label, config, object, ratio)
    local font = config and config.font
    if not font or not label or not object or not label.SetFontHeight or label:IsForbidden()
        or label:GetFontObject() ~= object then return end
    -- On Forever 71542 the macro name belongs to the button, while
    -- ActionButtonTemplate puts HotKey and Count on its text overlay.
    local parent = label:GetParent()
    if parent ~= button and (not parent or parent ~= button.TextOverlayContainer
        or parent:IsForbidden() or parent:GetParent() ~= button) then return end
    local file, height, flags = label:GetFont()
    local family = object:GetFont()
    local size = font.size
    if issecretvalue and (issecretvalue(file) or issecretvalue(height) or issecretvalue(flags)
        or issecretvalue(family) or issecretvalue(size) or issecretvalue(font.font)
        or issecretvalue(font.flags)) then return end
    if not font.font and file and file == family and flags == font.flags
        and type(size) == "number" and size > 0 and type(height) == "number"
        and math.abs(height / size - ratio) < .001 then
        label:SetFontHeight(size)
    end
end

local function RepairBarFonts(ratio)
    if not API.IsEnabled() or not reviewedBars.active()
        or not API.HasBridgeMethods("DefaultUIPlusPlus", "barFonts", options, "Elements") then return end
    for _, element in ipairs(options:Elements("actionbars") or {}) do
        local id = type(element.key) == "string" and element.key:match("^bar%.([a-z][a-z0-9]*)$")
        if id and id ~= "pet" and id ~= "stance" and id ~= "micro" and id ~= "bags" and id ~= "exit" then
            local prefix = "DefaultUIPlusPlusBar" .. id:sub(1, 1):upper() .. id:sub(2) .. "Button"
            for index = 1, 12 do
                local button = _G[prefix .. index]
                if button and not button:IsForbidden() and button:GetName() == prefix .. index then
                    local text = button.config and button.config.text
                    if text then
                        RepairButtonLabel(button, button.HotKey, text.hotkey, NumberFontNormalSmallGray, ratio)
                        RepairButtonLabel(button, button.Name, text.macro, GameFontHighlightSmallOutline, ratio)
                        RepairButtonLabel(button, button.Count, text.count, NumberFontNormal, ratio)
                    end
                end
            end
        end
    end
end

for _, role in ipairs({"hud.defaultCooldownViewer", "hud.modernRoots"}) do
    ownership[#ownership + 1] = {role = role, name = "DefaultUIPlusPlus_ActionBars", detect = reviewedBars}
end
Module("statusbars", "StatusBars", {"statusBars"})
Module("unitframes", "UnitFrames", {"unitFrames"}, "unitFrames")
Module("groupframes", "GroupFrames", {"groupFrames", "partyFrames"})
Module("minimap", "Minimap", {"minimap"}, "minimap")
Module("chat", "Chat", {"chat"})
Module("windows", "Windows", {"objectiveTracker"})

-- The replacement Character window owns separate equipment click targets.
ownership[#ownership + 1] = {role = "character.blocksZones", name = "DefaultUIPlusPlus_Windows",
    detect = {loaded = "DefaultUIPlusPlus_Windows", forever = true}}

-- 0.8.5 Compat/Panels.resizeOne multiplies any new base scale on
-- WorldMapFrame by the Forever quest log size at the next panel update.
-- A size we saw before spanning can already include this multiplier.
ownership[#ownership + 1] = {role = "map.nativeScaleMultiplier", name = "DefaultUIPlusPlus_Windows",
    detect = {global = "DefaultUIPlusPlus", active = function()
        return ReviewedMover() and ReviewedModule(folders.windows) and Connect() and running.windows == true
    end},
    matches = function(scale)
        if not options or type(options.Values) ~= "function" then return false end
        local row = options:Values("windows", "questlog")
        return type(row) == "table" and row.version == "forever" and type(row.size) == "number"
            and row.size > 0 and row.size ~= 100 and math.abs(scale - row.size / 100) < .001
    end}

API.RegisterBridge("DefaultUIPlusPlus", {
    contract = 1,
    data = {
        ownership = ownership,
        catalogs = {DefaultUIPlusPlus = {
            suitePrefix = "defaultuiplusplus", hud = {position = "addon", close = "native"},
        }},
    },
    DisplaySettled = function(_, fontRatio)
        if not options or InCombatLockdown() or API.IsLoggingOut() or API.IsGeometryTransitionActive() then return end
        if fontRatio then API.CallBridgeFeature("DefaultUIPlusPlus", "barFonts", RepairBarFonts, fontRatio) end
        WatchLayout()
        if watchedLayout then VerifyNextFrames() end
        -- ApplyFullLayout queued this fit while the canvas was guarded.
        -- Start the two native chat reads now, without waiting another
        -- render to discover the holder. Stored bars still wait for
        -- MovedRects and a profile switch still owns its own deadline.
        if settling then
            -- A stock fit can land before the first visible frame. Keep the
            -- trailing solve for modules still registering their holders.
            FitUnstored(API.GetBridgeNamespace("DefaultUIPlusPlus").Transfer)
            RefreshCooldowns()
            AfterCooldownRegistration()
        elseif pending and not moving and not profileTimer and ReviewedMover() then
            RefreshPreset(true)
        end
        if panelsPending then FitPanels() end
        if running.minimap then API.CallBridgeFeature("DefaultUIPlusPlus", "smallMap", FitSmallMap) end
    end,
    Refresh = function(_, reason)
        if not options then Connect() end
        if reason ~= "tick" or discover or panelsPending then FitPanels() end
        if options and running.minimap then
            API.CallBridgeFeature("DefaultUIPlusPlus", "smallMap", FitSmallMap)
        end
        -- On cold login InfoBar can register after the initial layout
        -- and settle later than the action bars. Recheck twice during
        -- startup using the existing half-second Forever ticker.
        if options and reason == "tick" and startupTicks < 10 then
            startupTicks = startupTicks + 1
            if startupTicks == 4 or startupTicks == 10 then Schedule() end
        end
        if options and reason == "tick" and not pending and not settling and not moving and not InCombatLockdown() then
            local provider = API.GetBridgeNamespace("DefaultUIPlusPlus").Transfer
            if provider and provider.LostProjection and provider:LostProjection() then Schedule() end
        end
        if options and (pending or reason == "geometry" or reason == "layout") then Schedule() end
    end,
    RefreshAddonOptions = FitPanels,
    IsEditModeActive = editor.IsActive,
    GetHUDLayoutActions = AlignmentActions,
    slashCommands = {dpp = function(arg)
        local provider = API.GetBridgeNamespace("DefaultUIPlusPlus").Transfer
        if provider and ((arg or ""):match("^%s*preview%s*$") or provider:IsAvailable()) then
            provider:PreviewFromCommand()
        else
            API.OpenHUDEditor(editor)
        end
    end},
})
