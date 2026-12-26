-- Mainhand transient frames, secure bounds, group loot, and temporary overlays.
local _, Offhand = ...
local Transient = {}
Offhand.HUDTransientFrames = Transient
local function IsPlainValue(value)
    return not issecretvalue or not issecretvalue(value)
end

local function OrdinaryNumber(value)
    if not IsPlainValue(value) then return false end
    return type(value) == "number" and value == value and math.abs(value) < math.huge
end

local function CanMoveCombatPopup(frame)
    local function HasFlag(method, expected)
        if not frame[method] then return false end
        local value = frame[method](frame)
        return IsPlainValue(value) and value == expected
    end
    if not HasFlag("IsForbidden", false) or not HasFlag("IsProtected", false)
        or not HasFlag("CanChangeProtectedState", true) or not HasFlag("IsAnchoringRestricted", false)
        or not HasFlag("IsAnchoringSecret", false) or not HasFlag("IsUserPlaced", false) then return false end
    local parent = frame:GetParent()
    return IsPlainValue(parent) and parent == UIParent
end

local function ReadPopupPoint(frame)
    local count = frame:GetNumPoints()
    if not OrdinaryNumber(count) or count ~= 1 then return end
    local point, relative, relativePoint, x, y = frame:GetPoint(1)
    if IsPlainValue(point) and IsPlainValue(relative) and IsPlainValue(relativePoint)
        and OrdinaryNumber(x) and OrdinaryNumber(y) then
        return { point, relative, relativePoint, x, y }
    end
end

function Transient.Install(HUD, services)
    -- Forever 71346 initializes each pooled line against WorldFrame, reads
    -- its absolute top/bottom for stacking, then uses that number as a local
    -- WorldFrame offset. Never write textLocations. AddMessage reads those
    -- fields immediately before comparing potentially secret measurements.
    local combatTextActive, hookedCombatText
    local heightFactors = setmetatable({}, {__mode = "k"})

    local function AfterCombatTextHeight(line)
        local factor = heightFactors[line]
        if not factor or not combatTextActive then return end
        local scale = line:GetTextScale()
        if OrdinaryNumber(scale) and scale > 0 then line:SetTextScale(scale * factor) end
    end

    local function SeedCombatText(frame, line)
        if line and heightFactors[line] then heightFactors[line] = false end
        if not combatTextActive or frame ~= _G.CombatText or not line or (line.IsForbidden and line:IsForbidden())
            or frame:IsForbidden() or frame:IsProtected() or line:GetParent() ~= frame then return end
        if (line.IsProtected and line:IsProtected())
            or (line.CanChangeProtectedState and not line:CanChangeProtectedState())
            or (line.IsAnchoringRestricted and line:IsAnchoringRestricted())
            or (line.IsAnchoringSecret and line:IsAnchoringSecret()) then return end
        local point, relative, rp, x, y = line:GetPoint(1)
        if not IsPlainValue(relative) or not IsPlainValue(point) or not IsPlainValue(rp)
            or point ~= "TOP" or relative ~= WorldFrame or rp ~= "BOTTOM" then return end
        local locations = frame.textLocations
        local ws, fs, bottom = WorldFrame:GetEffectiveScale(), line:GetEffectiveScale(), WorldFrame:GetBottom()
        if not OrdinaryNumber(ws) or ws <= 0 or not OrdinaryNumber(fs) or fs <= 0
            or not OrdinaryNumber(bottom) or type(locations) ~= "table"
            or not OrdinaryNumber(locations.startX) or not OrdinaryNumber(locations.startY)
            or not OrdinaryNumber(locations.endY) or not OrdinaryNumber(x) or not OrdinaryNumber(y)
            or x ~= 0 or x ~= locations.startX or math.abs(y - locations.startY) > 0.01
            or not OrdinaryNumber(frame.textScaleY) or locations.startY ~= 384 * frame.textScaleY
            or (locations.endY ~= 159 * frame.textScaleY and locations.endY ~= 609 * frame.textScaleY) then return end

        -- Normally only the seed needs conversion. Leave native font sizing
        -- alone, including the critical-hit animation.
        local ratio = ws / fs
        local down = locations.endY < locations.startY
        if (down and ratio > 1) or (not down and ratio < 1) then
            -- In the opposite direction Blizzard clamps a converted midpoint
            -- back toward the window edge. Use world units for this line.
            -- SetTextHeight replaces the text scale after initialization.
            if not line.GetScale or not line.SetScale or not line.GetTextScale
                or not line.SetTextScale or not line.SetTextHeight then return end
            local scale = line:GetScale()
            if not OrdinaryNumber(scale) or scale <= 0 then return end
            if heightFactors[line] == nil then
                hooksecurefunc(line, "SetTextHeight", AfterCombatTextHeight)
            end
            heightFactors[line] = 1 / ratio
            line:SetScale(scale * ratio)
            ratio = 1
        end
        line:SetPoint("TOP", WorldFrame, "BOTTOM", x, (locations.startY - bottom) * ratio)
    end

    function HUD:SetForeverCombatTextSpan(active)
        if not Offhand.isForever then return end
        combatTextActive = active and Offhand.db and Offhand.db.seamRedirect
        if not combatTextActive then return end
        local frame = _G.CombatText
        if frame and frame ~= hookedCombatText and type(frame.InitializeFontString) == "function"
            and type(frame.EnumerateActiveFontStrings) == "function" and hooksecurefunc then
            hooksecurefunc(frame, "InitializeFontString", SeedCombatText)
            hookedCombatText = frame
        end
    end
    local Points = assert(services.Points, "Missing transient HUD anchor writer")
    local Anchor = assert(services.Anchor, "Missing transient HUD anchor placement")
    local Prepare = assert(services.Prepare, "Missing transient HUD frame preparation")
    local UsesForeverEditMode = Offhand.HUDCompatibility.UsesForeverEditMode
    local Policy = Offhand.HUDTransientPolicy
    local mainhandTransientFrames = Policy.GetSpecs()
    local ResolveMainhandTransient = Policy.Resolve
    local CanPositionMainhandTransient = Policy.CanPosition
    local NormalizeMainhandTransientScale = Policy.NormalizeScale

    -- Blizzard owns the visibility and interaction lifecycle of these transient
    -- frames, but their stock anchors are relative to the complete spanned
    -- UIParent. Keep only their presentation anchor relative to Mainhand. In
    -- particular, do not register them as workspace panels, remember visibility,
    -- or add Escape-key protection.
    local transientHooks = {}
    local specialPopupPoints = setmetatable({}, { __mode = "k" })
    local specialPopupHooks = {}
    local specialPopupNames = Policy.GetRetailSpecialPopupNames()
    if Offhand.isForever then
        specialPopupNames = Policy.GetForeverSpecialPopupNames()
    end

    local function SamePopupPoint(a, b)
        return a and b and a[1] == b[1] and a[2] == b[2] and a[3] == b[3]
            and math.abs((a[4] or 0) - (b[4] or 0)) < 0.001
            and math.abs((a[5] or 0) - (b[5] or 0)) < 0.001
    end

    local function MainhandPopupPoint(frame, original, m, mainhandInset)
        local scale, parentScale = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
        if not OrdinaryNumber(scale) or not OrdinaryNumber(parentScale) or scale <= 0 or parentScale <= 0 then return end
        local left, right, top = m.gameLeft, m.gameRight, m.gameTop
        if not OrdinaryNumber(left) or not OrdinaryNumber(right) or not OrdinaryNumber(top) then return end
        local factor = parentScale / scale
        return { "TOP", UIParent, "BOTTOMLEFT",
            (left + right) / 2 * factor + (original[4] or 0), top * factor + (mainhandInset or original[5] or 0) }
    end

    local function IsPooledPopup(frame)
        if not frame then return false end
        for index = 1, 4 do
            if frame == _G["StaticPopup" .. index] then return true end
        end
        return false
    end

    -- Some addons show a pooled Forever StaticPopup, then re-anchor it to the
    -- centre of the spanned UIParent. Keep their offsets from the game centre.
    local function IsCenteredAddonPopup(frame, original)
        return (original[2] == UIParent or original[2] == nil)
            and original[1] == "CENTER" and original[3] == "CENTER"
            and (original[4] or 0) == 0 and IsPooledPopup(frame)
    end

    local function CenteredAddonPopupPoint(frame, original, m)
        local scale, parentScale = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
        if not OrdinaryNumber(scale) or not OrdinaryNumber(parentScale) or scale <= 0 or parentScale <= 0 then return end
        local left, right, bottom, top = m.gameLeft, m.gameRight, m.gameBottom, m.gameTop
        if not OrdinaryNumber(left) or not OrdinaryNumber(right)
            or not OrdinaryNumber(bottom) or not OrdinaryNumber(top) then return end
        local factor = parentScale / scale
        return { "CENTER", UIParent, "BOTTOMLEFT",
            (left + right) / 2 * factor + (original[4] or 0), (bottom + top) / 2 * factor + (original[5] or 0) }
    end

    -- Place these pooled dialogs on Show even outside combat. The leave
    -- confirmation is separate from the special battleground queue dialog.
    local immediatePopupKinds = {
        PARTY_INVITE = true, CONFIRM_LEAVE_BATTLEFIELD = true,
    }
    local combatPopupKinds = {
        GROUP_INVITE_CONFIRMATION = true, LOOT_BIND = true, CONFIRM_LOOT_ROLL = true,
    }
    local failedCombatRoots
    local function PositionStockPopup(dialog)
        local shown = dialog:IsShown()
        if not IsPlainValue(shown) or not shown then return end
        local root = dialog
        for depth = 1, 5 do
            if not IsPooledPopup(root) and not (depth == 1 and
                (root == _G.LFGInvitePopup or root == _G.PVPReadyDialog)) then return end
            if not CanMoveCombatPopup(root) then return end
            local original = ReadPopupPoint(root)
            if not original or original[1] ~= "TOP" then return end
            if original[2] == UIParent then
                -- A rejected root can become a child on the next reflow.
                -- Suppress retries only on the frame we would write.
                if failedCombatRoots and failedCombatRoots[root] then return end
                if original[3] ~= "TOP" or original[4] ~= 0 or original[5] ~= -135 then return end
                local m = Offhand.Viewport and Offhand.Viewport:GetMetrics()
                if not m or not m.isSpanned then return end
                local desired = MainhandPopupPoint(root, original, m)
                if not desired then return end
                local function Apply(point)
                    root:ClearAllPoints()
                    root:SetPoint(unpack(point))
                end
                local wrote = pcall(Apply, desired)
                local read, actual = pcall(ReadPopupPoint, root)
                if wrote and read and SamePopupPoint(actual, desired) then
                    specialPopupPoints[root] = { original = original, applied = desired }
                else
                    if InCombatLockdown() then
                        failedCombatRoots = failedCombatRoots or {}
                        failedCombatRoots[root] = true
                    end
                    if not read or not SamePopupPoint(actual, original) then pcall(Apply, original) end
                end
                return
            end
            if original[3] ~= "BOTTOM" or original[4] ~= 0 or original[5] ~= 0 then return end
            root = original[2]
        end
    end

    local function DialogShown(frame)
        if not frame or not frame.IsShown then return false end
        local ok, shown = pcall(frame.IsShown, frame)
        return ok and IsPlainValue(shown) and shown == true
    end

    -- Use known frame identities, never invite text, sender names or popup data.
    local function DescribeInvite(frame)
        local function Label(frame)
            if frame == UIParent then return "UIParent" end
            if frame then
                for _, name in ipairs(specialPopupNames) do
                    if frame == _G[name] then return name end
                end
            end
            return "other"
        end
        local forbidden = frame:IsForbidden()
        if not IsPlainValue(forbidden) or forbidden or not DialogShown(frame) then return end
        if not frame.IsAnchoringRestricted or not frame.IsAnchoringSecret then return "anchor=unavailable" end
        local restricted, secret = frame:IsAnchoringRestricted(), frame:IsAnchoringSecret()
        if not IsPlainValue(restricted) or restricted or not IsPlainValue(secret) or secret then
            return "anchor=restricted"
        end
        local p, scale, parent = ReadPopupPoint(frame), frame:GetEffectiveScale(), frame:GetParent()
        if not p or not OrdinaryNumber(scale) or not IsPlainValue(parent) then return "anchor=unavailable" end
        local gate = frame == _G.GuildInviteFrame and "deferred" or (CanMoveCombatPopup(frame) and "pass" or "blocked")
        if failedCombatRoots and failedCombatRoots[frame] then gate = "rejected" end
        return string.format("parent=%s scale=%.3f anchor=%s/%s/%s(%.1f,%.1f) combatChecks=%s",
            Label(parent), scale, p[1], Label(p[2]), p[3], p[4], p[5], gate)
    end

    -- Recheck the stock anchor once after the normal next-frame pass. Keep a
    -- session-only reading so the player can answer before running diagnostics.
    local lastBattlegroundPlacement, battlegroundCheckPending
    local function CheckBattlegroundPrompt()
        if battlegroundCheckPending or not C_Timer or not C_Timer.After then return end
        lastBattlegroundPlacement, battlegroundCheckPending = nil, true
        C_Timer.After(0.25, function()
            battlegroundCheckPending = nil
            local ready = _G.PVPReadyDialog
            if Offhand._loggingOut or not Offhand.db or not Offhand.db.enabled
                or not Offhand.db.seamRedirect or not DialogShown(ready) then return end
            pcall(PositionStockPopup, ready)
            local ok, detail = pcall(DescribeInvite, ready)
            if ok and detail then
                lastBattlegroundPlacement = "last PVPReadyDialog combat=" .. (InCombatLockdown() and "yes" or "no")
                    .. " " .. detail
            end
        end)
    end

    function HUD:GetForeverInviteDiagnostics()
        if not Offhand.isForever then return end
        local reports = {}
        local function Add(kind, frame)
            if not IsPlainValue(frame) or not frame then return end
            local ok, info = pcall(DescribeInvite, frame)
            if ok and info then reports[#reports+1] = kind .. " " .. info end
        end
        if StaticPopup_FindVisible then
            for _, kind in ipairs({"PARTY_INVITE", "GROUP_INVITE_CONFIRMATION"}) do
                local ok, frame = pcall(StaticPopup_FindVisible, kind)
                if ok then Add(kind, frame) end
            end
        end
        Add("LFGInvitePopup", _G.LFGInvitePopup)
        Add("PVPReadyDialog", _G.PVPReadyDialog)
        Add("GuildInviteFrame", _G.GuildInviteFrame)
        if lastBattlegroundPlacement and not DialogShown(_G.PVPReadyDialog) then
            reports[#reports+1] = lastBattlegroundPlacement
        end
        if #reports > 0 then
            return "redirect=" .. (Offhand.db and Offhand.db.seamRedirect and "on" or "off")
                .. " | " .. table.concat(reports, " | ")
        end
    end

    -- The return value signals that Blizzard has this prompt in its stack.
    -- It may still be hidden until StaticPopup_Show finishes.
    local function PositionVisiblePrompt(which)
        if not StaticPopup_FindVisible then return end
        local ok, dialog = pcall(StaticPopup_FindVisible, which)
        if not ok or not IsPlainValue(dialog) or not dialog then return end
        pcall(PositionStockPopup, dialog)
        return true
    end

    local function PositionPriorityPrompts()
        local recheck
        for which in pairs(immediatePopupKinds) do
            if PositionVisiblePrompt(which) then recheck = true end
        end
        -- PVPReadyDialog_Display uses StaticPopupSpecial_Show. It has no
        -- StaticPopup_FindVisible key, and the port can expire during combat.
        local ready = _G.PVPReadyDialog
        if DialogShown(ready) then
            pcall(PositionStockPopup, ready)
            return true
        end
        return recheck
    end

    local function PositionImmediatePopups()
        if Offhand._loggingOut or not Offhand.db or not Offhand.db.enabled or not Offhand.db.seamRedirect then return end
        -- Combat can start between Show and the first timer. Use the same
        -- strict stock-root checks on both sides of that boundary.
        local recheck = PositionPriorityPrompts()
        if not InCombatLockdown() then return recheck end
        -- SetUpPosition can replace the root under an already visible
        -- prompt. Preserve every native link and leave button handling alone.
        for which in pairs(combatPopupKinds) do PositionVisiblePrompt(which) end
        if _G.LFGInvitePopup then pcall(PositionStockPopup, _G.LFGInvitePopup) end
        return recheck
    end

    function HUD:PositionPremadeGroupDialogs(m, preparing)
        if Offhand._loggingOut or not (Offhand.isRetail or Offhand.isForever)
            or (InCombatLockdown and InCombatLockdown()) then return end
        m = m or (Offhand.Viewport and Offhand.Viewport:GetMetrics())
        local active = Offhand.db and Offhand.db.enabled and Offhand.db.seamRedirect
            and m and m.isSpanned
        local needed = {}
        local known = {}
        for _, name in ipairs(specialPopupNames) do
            if _G[name] then known[_G[name]] = true end
        end
        -- Native collapse removes hidden dialogs from its list without
        -- necessarily rebuilding the remaining anchor chain. A visible dialog
        -- can still depend on a hidden root; keep that root in place until the
        -- visible chain ends. Never change native visibility to maintain it.
        for _, name in ipairs(specialPopupNames) do
            local frame = _G[name]
            if CanPositionMainhandTransient(frame) and (frame == preparing or (frame.IsShown and frame:IsShown())) then
                for _ = 1, #specialPopupNames do
                    if not CanPositionMainhandTransient(frame) or needed[frame] then break end
                    needed[frame] = true
                    if not frame.GetNumPoints or not frame.GetPoint or frame:GetNumPoints() ~= 1 then break end
                    local _, relative = frame:GetPoint(1)
                    if not known[relative] then break end
                    frame = relative
                end
            end
        end
        for _, name in ipairs(specialPopupNames) do
            local frame = _G[name]
            if CanPositionMainhandTransient(frame) and frame.GetNumPoints and frame.GetPoint then
                local state = specialPopupPoints[frame]
                local current = frame:GetNumPoints() == 1 and { frame:GetPoint(1) } or nil
                local userPlaced = frame.IsUserPlaced and frame:IsUserPlaced()
                local owned = state and not userPlaced and SamePopupPoint(current, state.applied)
                if not active or not needed[frame] then
                    if owned then Points(frame, state.original) end
                    specialPopupPoints[frame] = nil
                else
                    local original = owned and state.original or current
                    -- Keep Blizzard's dialog-to-dialog stack graph intact. Only
                    -- its top root is relative to the full-screen parent.
                    if original and not userPlaced
                        and original[2] == UIParent
                        and original[1] == "TOP" and original[3] == "TOP"
                        and (not Offhand.isForever or (original[4] or 0) == 0)
                        and frame.GetEffectiveScale then
                        local mainhandInset = owned and state.mainhandInset or nil
                        if not owned and Offhand.isForever and frame == _G.ChatConfigFrame
                            and Offhand.CanvasPanelPlacement then
                            mainhandInset = Offhand.CanvasPanelPlacement.GetCenterPanelMainhandInset(frame, original[5])
                        end
                        local desired = MainhandPopupPoint(frame, original, m, mainhandInset)
                        if desired then
                            specialPopupPoints[frame] = { original = original, applied = desired, mainhandInset = mainhandInset }
                            Points(frame, desired)
                        end
                    elseif original and not userPlaced and Offhand.isForever and frame.GetEffectiveScale
                        and IsCenteredAddonPopup(frame, original) then
                        local desired = CenteredAddonPopupPoint(frame, original, m)
                        if desired then
                            specialPopupPoints[frame] = { original = original, applied = desired }
                            Points(frame, desired)
                        end
                    else
                        specialPopupPoints[frame] = nil
                    end
                end
            end
        end
    end

    -- A few Forever windows outside the popup stack own a fixed point at the
    -- horizontal centre of UIParent. Translate only that single anchor onto
    -- the game display; never script, hook or show the native frames.
    local centeredRootNames = Policy.GetForeverCenteredRootNames()
    local centeredRootPoints = setmetatable({}, { __mode = "k" })
    local function WriteCenteredRootPoint(frame, p)
        frame:ClearAllPoints()
        frame:SetPoint(p[1], p[2], p[3], p[4], p[5])
    end

    local function ReplaceCenteredRootPoint(frame, previous, desired)
        if SamePopupPoint(previous, desired) then return true end
        local ok = pcall(WriteCenteredRootPoint, frame, desired)
        if ok and SamePopupPoint(ReadPopupPoint(frame), desired) then return true end
        WriteCenteredRootPoint(frame, previous)
        return false
    end

    -- Before the player accepts recovery, Modern is still anchored to the
    -- whole window. Translate only unmodified, unprotected preset points.
    -- Only a provider-confirmed single-screen copy may opt in as well.
    local function ModernPendingPoint(frame, point, allowModernPreview)
        local manager, presets = _G.EditModeManagerFrame, _G.EditModePresetLayoutManager
        if not point or frame:GetParent() ~= UIParent or not manager or not presets then return false end
        -- Only the stock Modern reconciliation can translate a preview.
        -- Leave provider copies and ordinary transient passes out of Edit Mode.
        if manager:IsShown() and not (allowModernPreview and manager:IsActiveLayoutPreset()) then return false end
        local map = presets:GetModernSystemMap()
        local row, expected
        if frame == _G.ExternalDefensivesFrame then
            local auras = map[Enum.EditModeSystem.AuraFrame]
            row, expected = auras and auras[Enum.EditModeAuraFrameSystemIndices.ExternalDefensivesFrame], "TOP"
        else
            row, expected = map[Enum.EditModeSystem.PersonalResourceDisplay], "BOTTOM"
        end
        local anchor = row and row.anchorInfo
        if not anchor or anchor.relativeTo ~= "UIParent" or anchor.point ~= expected
            or not SamePopupPoint(point, {anchor.point, UIParent, anchor.relativePoint, anchor.offsetX, anchor.offsetY})
            then return false end
        if manager:IsActiveLayoutPreset() then
            local layout = manager:GetActiveLayoutInfo()
            return layout and layout.layoutIndex == Enum.EditModePresetLayouts.Modern
        end
        local bridges = Offhand.Bridges
        return bridges and bridges.HasRole and bridges:HasRole("hud.singleResource")
    end

    function HUD:PositionForeverCenteredRoots(m, names, allowModernPreview)
        if Offhand._loggingOut or not Offhand.isForever or InCombatLockdown() then return end
        m = m or (Offhand.Viewport and Offhand.Viewport:GetMetrics())
        local active = Offhand.db and Offhand.db.enabled and Offhand.db.seamRedirect
            and m and m.isSpanned
        for _, name in ipairs(names or centeredRootNames) do
            local frame = _G[name]
            if CanPositionMainhandTransient(frame) and frame.GetNumPoints and frame.GetPoint
                and frame.GetEffectiveScale then
                pcall(function()
                    local state = centeredRootPoints[frame]
                    local current = ReadPopupPoint(frame)
                    local userPlaced = frame.IsUserPlaced and frame:IsUserPlaced()
                    local owned = state and not userPlaced and SamePopupPoint(current, state.applied)
                    local original = owned and state.original or current
                    local preset = name == "PersonalResourceDisplayFrame" or name == "ExternalDefensivesFrame"
                    local viewer = name == "EssentialCooldownViewer" and "hud.singleCooldown"
                        or name == "BuffIconCooldownViewer" and "hud.singleBuffIcons"
                    if viewer and active then
                        -- Clamp insets alone leave this independent viewer on
                        -- the seam. Require the provider's exact native point
                        -- for acquisition, then track only our own translation.
                        local bridges = Offhand.Bridges
                        if not bridges or not bridges.HasRole or not bridges:HasRole(
                            owned and "hud.singleResource" or viewer) then
                            if owned and ReplaceCenteredRootPoint(frame, current, state.original) then
                                centeredRootPoints[frame] = nil
                            elseif not owned then centeredRootPoints[frame] = nil end
                            return
                        end
                        if EditModeManagerFrame and EditModeManagerFrame:IsShown() then return end
                    end
                    if preset and active and not ModernPendingPoint(frame, original, allowModernPreview) then
                        if not owned then centeredRootPoints[frame] = nil end
                        return
                    end
                    if not active then
                        if owned and not ReplaceCenteredRootPoint(frame, current, state.original) then return end
                        centeredRootPoints[frame] = nil
                        return
                    end
                    if not owned then centeredRootPoints[frame] = nil end
                    -- Preserve reachable native centers on Mainhand. A larger
                    -- workspace can contain the entire window center, and an
                    -- old offset can fit the wrong display after a side swap.
                    if not owned and (frame == _G.CooldownViewerLayoutDialog
                        or frame == _G.CooldownViewerImportLayoutDialog)
                        and self:CooldownDialogFitsMainhand(frame, m) then return end
                    -- Only take the native, unshifted proc anchor. Camera
                    -- addons can intentionally move the art vertically.
                    if name == "SpellActivationOverlayFrame" and (not original
                        or original[1] ~= "CENTER" or original[5] ~= 0
                        or frame:GetParent() ~= UIParent) then return end
                    if not original or userPlaced or (original[2] ~= UIParent and original[2] ~= nil)
                        or original[1] ~= original[3] or (not preset and not viewer and original[4] ~= 0)
                        or (original[1] ~= "TOP" and original[1] ~= "BOTTOM" and original[1] ~= "CENTER") then
                        return
                    end
                    local scale, parentScale = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
                    if not OrdinaryNumber(scale) or not OrdinaryNumber(parentScale)
                        or scale <= 0 or parentScale <= 0 then return end
                    local left, right, bottom, top = m.gameLeft, m.gameRight, m.gameBottom, m.gameTop
                    if not OrdinaryNumber(left) or not OrdinaryNumber(right)
                        or not OrdinaryNumber(bottom) or not OrdinaryNumber(top) then return end
                    local factor = parentScale / scale
                    local edge = (original[1] == "TOP" and top) or (original[1] == "BOTTOM" and bottom)
                        or (bottom + top) / 2
                    local desired = { original[1], UIParent, "BOTTOMLEFT",
                        (left + right) / 2 * factor + original[4], edge * factor + original[5] }
                    if (preset or viewer) and frame.GetWidth then
                        local half = frame:GetWidth() / 2
                        if desired[4] - half < left * factor or desired[4] + half > right * factor then return end
                    end
                    if ReplaceCenteredRootPoint(frame, current, desired) then
                        centeredRootPoints[frame] = { original = original, applied = desired }
                    end
                end)
            end
        end
    end

    local foreverDialogPlacementPending, foreverDialogCombatPending
    local foreverPopupPending, foreverTradePending
    local function SettleForeverDialogs()
        if Offhand._loggingOut then return end
        if InCombatLockdown() then
            if not foreverDialogCombatPending and Offhand.RunOrQueueCombat then
                foreverDialogCombatPending = true
                Offhand:RunOrQueueCombat(function()
                    foreverDialogCombatPending = false
                    SettleForeverDialogs()
                end)
            end
            return
        end
        failedCombatRoots = nil
        local popupPending, tradePending = foreverPopupPending, foreverTradePending
        foreverPopupPending, foreverTradePending = nil, nil
        if tradePending and Offhand.MenuPlacement then Offhand.MenuPlacement:RecoverForeverTrade() end
        if popupPending then HUD:PositionPremadeGroupDialogs() end
    end

    local priorityCheckPending
    local function QueueDialogCheck(priority)
        if Offhand._loggingOut or not C_Timer or not C_Timer.After then return end
        if priority then priorityCheckPending = true end
        if foreverDialogPlacementPending or (foreverDialogCombatPending and not priorityCheckPending) then return end
        foreverDialogPlacementPending = true
        C_Timer.After(0, function()
            foreverDialogPlacementPending = false
            -- A later writer may restore Blizzard's stock point after Show.
            -- Re-resolve the prompts once, even if another popup is waiting
            -- for combat to end. Never retain a pooled frame across ticks.
            local recheck = priorityCheckPending
            priorityCheckPending = nil
            if recheck and not Offhand._loggingOut and InCombatLockdown()
                and Offhand.db and Offhand.db.enabled and Offhand.db.seamRedirect then
                PositionPriorityPrompts()
            end
            SettleForeverDialogs()
        end)
    end

    local function HookPremadeGroupPlacement()
        if not (Offhand.isRetail or Offhand.isForever) or not hooksecurefunc then return end
        if Offhand.isForever and type(StaticPopup_Show) == "function" and not specialPopupHooks.StaticPopup_Show then
            specialPopupHooks.StaticPopup_Show = true
            hooksecurefunc("StaticPopup_Show", function(which)
                if not IsPlainValue(which) then return end
                if immediatePopupKinds[which] or combatPopupKinds[which] then
                    PositionImmediatePopups()
                    if immediatePopupKinds[which] and not Offhand._loggingOut then
                        foreverPopupPending = true
                        QueueDialogCheck(true)
                    end
                elseif type(which) == "string" and which:match("^OFFHAND_")
                    and StaticPopupDialogs and StaticPopupDialogs[which]
                    and StaticPopupDialogs[which].offhandPlaceOnShow then
                    -- Our prompts do not re-anchor after Show. Blizzard has
                    -- already sized the stack, so place it before the first
                    -- update. Keep the deferred check for later native writes.
                    HUD:PositionPremadeGroupDialogs()
                end
            end)
        end
        for _, name in ipairs({ "StaticPopup_SetUpPosition", "StaticPopupSpecial_Show",
            "StaticPopupSpecial_Hide", "StaticPopup_Hide", "ShowUIPanel", "HideUIPanel", "UpdateUIPanelPositions" }) do
            local updatesPanels = name == "UpdateUIPanelPositions"
            local togglesPanel = name == "ShowUIPanel" or name == "HideUIPanel"
            if (Offhand.isForever or not (updatesPanels or togglesPanel))
                and type(_G[name]) == "function" and not specialPopupHooks[name] then
                specialPopupHooks[name] = true
                hooksecurefunc(name, function(dialog)
                    if Offhand.isForever then
                        local priority
                        if name == "StaticPopup_SetUpPosition" or (name == "StaticPopupSpecial_Show"
                            and IsPlainValue(dialog) and dialog
                            and (dialog == _G.LFGInvitePopup or dialog == _G.PVPReadyDialog)) then
                            priority = PositionImmediatePopups()
                            if priority and name == "StaticPopupSpecial_Show" and dialog == _G.PVPReadyDialog then
                                CheckBattlegroundPrompt()
                            end
                        end
                        if Offhand._loggingOut or not C_Timer or not C_Timer.After then return end
                        local trade = _G.TradeFrame
                        if updatesPanels or togglesPanel then
                            if DialogShown(trade) or (togglesPanel and trade and dialog == trade) then
                                foreverTradePending = true
                            end
                        end
                        if not updatesPanels or DialogShown(_G.ChatConfigFrame) then
                            foreverPopupPending = true
                        elseif not foreverTradePending then
                            return
                        end
                        -- Native popup focus and UIPanel writes finish before recovery.
                        QueueDialogCheck(priority)
                        return
                    end
                    -- SetUpPosition runs before Show; include that pending root.
                    HUD:PositionPremadeGroupDialogs(nil, name == "StaticPopup_SetUpPosition" and dialog or nil)
                end)
            end
        end
    end

    local notificationSpecs = Policy.GetRetailNotificationSpecs()
    local notificationState = setmetatable({}, { __mode = "k" })
    local notificationHooks = setmetatable({}, { __mode = "k" })
    local notificationCombatPending = setmetatable({}, { __mode = "k" })
    local notificationCaptureFrame
    local captureRootNames = { "ChallengeModeCompleteBanner", "EventToastManagerFrame",
        "EventToastManagerSideDisplay", "BossBanner", "AlertFrame", "ScenarioObjectiveTracker" }
    local function CaptureFrameName(frame)
        if not frame then return "nil" end
        if frame.IsForbidden and frame:IsForbidden() then return "forbidden" end
        if frame == UIParent then return "UIParent" end
        return (frame.GetName and frame:GetName()) or "unnamed"
    end
    local function DescribeCapturedFrame(frame)
        if not frame then return "absent" end
        if frame.IsForbidden and frame:IsForbidden() then return "forbidden" end
        local shown = frame.IsShown and frame:IsShown()
        local detail = (shown and "shown" or "hidden") .. ",parent="
            .. CaptureFrameName(frame.GetParent and frame:GetParent())
            .. ",protected=" .. tostring(frame.IsProtected and frame:IsProtected() or false)
            .. ",managed=" .. tostring(frame.isManagedFrame == true)
            .. ",user=" .. tostring(frame.IsUserPlaced and frame:IsUserPlaced() or false)
        if shown and frame.GetEffectiveAlpha then
            detail = detail .. string.format(",alpha=%.2f", frame:GetEffectiveAlpha())
        end
        if frame.GetNumPoints and frame.GetPoint then
            local count = frame:GetNumPoints()
            detail = detail .. ",points=" .. tostring(count)
            for i = 1, math.min(count, 2) do
                local point, relative, relativePoint, x, y = frame:GetPoint(i)
                detail = detail .. string.format(",p%d=%s/%s/%s/%.1f/%.1f", i,
                    tostring(point), CaptureFrameName(relative), tostring(relativePoint), x or 0, y or 0)
            end
        end
        if shown and frame.GetLeft and frame.GetBottom and frame.GetWidth
            and frame.GetHeight and frame.GetEffectiveScale then
            local left, bottom = frame:GetLeft(), frame:GetBottom()
            if left and bottom then
                local factor = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
                detail = detail .. string.format(",uiRect=%.0f/%.0f/%.0f/%.0f",
                    left * factor, bottom * factor, frame:GetWidth() * factor, frame:GetHeight() * factor)
            end
        end
        return detail
    end

    function HUD:RecordNotificationCapture(phase)
        local capture = self.notificationCapture
        if not capture or not capture.active then return end
        local function Add(name, detail)
            if capture.last[name] == detail then return end
            capture.last[name] = detail
            if #capture.lines >= 64 then table.remove(capture.lines, 1); capture.trimmed = capture.trimmed + 1 end
            capture.lines[#capture.lines + 1] = string.format("+%.2fs %s %s=%s",
                (GetTime and GetTime() or 0) - capture.started, phase, name, detail)
        end
        if InCombatLockdown and InCombatLockdown() then Add("capture", "deferred:combat"); return end
        for _, name in ipairs(captureRootNames) do
            local ok, detail = pcall(DescribeCapturedFrame, _G[name])
            Add(name, ok and detail or "unavailable")
        end
        -- This native pooled toast can disappear before the tester opens /fstack.
        -- Read its structure only; never record titles, party members or chat.
        local ok, detail = pcall(function()
            local manager = _G.EventToastManagerFrame
            if not manager then return "absent" end
            if manager.IsForbidden and manager:IsForbidden() then return "forbidden" end
            local toast = manager.currentDisplayingToast
            if not toast then return "absent" end
            if toast.IsForbidden and toast:IsForbidden() then return "forbidden" end
            return DescribeCapturedFrame(toast) .. ",displayType="
                .. tostring(toast.toastInfo and toast.toastInfo.displayType or "unknown")
        end)
        Add("active-event-toast", ok and detail or "unavailable")
        ok, detail = pcall(function()
            local banner = _G.TopBannerMgr and _G.TopBannerMgr.currentBanner
            local frame = banner and banner.frame
            if not frame then return "absent" end
            return "name=" .. CaptureFrameName(frame) .. "," .. DescribeCapturedFrame(frame)
        end)
        Add("active-top-banner", ok and detail or "unavailable")
    end

    function HUD:StopNotificationCapture()
        local capture = self.notificationCapture
        if not capture then return end
        capture.active = false
        if notificationCaptureFrame and notificationCaptureFrame.UnregisterAllEvents then
            notificationCaptureFrame:UnregisterAllEvents()
        end
    end

    function HUD:ArmNotificationCapture()
        if not Offhand.isRetail or (InCombatLockdown and InCombatLockdown())
            or not CreateFrame or not C_Timer or not C_Timer.After then return false end
        self:StopNotificationCapture()
        local capture = { active = true, last = {}, lines = {}, trimmed = 0,
            started = GetTime and GetTime() or 0 }
        self.notificationCapture = capture
        if not notificationCaptureFrame then notificationCaptureFrame = CreateFrame("Frame") end
        notificationCaptureFrame:SetScript("OnEvent", function(_, event)
            if HUD.notificationCapture ~= capture or not capture.active then return end
            HUD:RecordNotificationCapture(event)
            if capture.queued then return end
            capture.queued = true
            for _, delay in ipairs({0, 0.15, 0.6, 1.5, 4}) do
                C_Timer.After(delay, function()
                    if HUD.notificationCapture ~= capture or not capture.active then return end
                    HUD:RecordNotificationCapture(event .. ":settled")
                    if delay == 4 then capture.queued = false end
                end)
            end
        end)
        for _, event in ipairs({ "DISPLAY_EVENT_TOASTS", "CHALLENGE_MODE_COMPLETED",
            "CHALLENGE_MODE_COMPLETED_REWARDS", "SCENARIO_COMPLETED" }) do
            pcall(notificationCaptureFrame.RegisterEvent, notificationCaptureFrame, event)
        end
        C_Timer.After(3600, function()
            if HUD.notificationCapture == capture then HUD:StopNotificationCapture() end
        end)
        self:RecordNotificationCapture("armed")
        return true
    end

    function HUD:GetNotificationCaptureReports()
        local capture = self.notificationCapture
        if not capture then return nil end
        local reports = { string.format("%s,records=%d,trimmed=%d,rect-units=UIParent",
            capture.active and "armed" or "stopped", #capture.lines, capture.trimmed) }
        for _, line in ipairs(capture.lines) do reports[#reports + 1] = line end
        return reports
    end
    local function CaptureNotificationPoints(frame)
        if not frame.GetNumPoints or not frame.GetPoint then return nil end
        local count = frame:GetNumPoints()
        if count < 1 or count > 2 then return nil end
        local points = {}
        for i = 1, count do points[i] = { frame:GetPoint(i) } end
        return points
    end
    local function SameNotificationPoints(a, b)
        if not a or not b or #a ~= #b then return false end
        for i = 1, #a do if not SamePopupPoint(a[i], b[i]) then return false end end
        return true
    end
    local function TranslateNotificationPoints(points, frame, m)
        local scale, parentScale = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
        if not scale or scale <= 0 or not parentScale or parentScale <= 0 then return nil end
        local factor, result = parentScale / scale, {}
        for _, point in ipairs(points) do
            local relativePoint = point[3] or point[1]
            if point[2] ~= UIParent or type(relativePoint) ~= "string" then return nil end
            local x = relativePoint:find("LEFT") and m.gameLeft
                or relativePoint:find("RIGHT") and m.gameRight or (m.gameLeft + m.gameRight) / 2
            local y = relativePoint:find("TOP") and m.gameTop
                or relativePoint:find("BOTTOM") and m.gameBottom or (m.gameBottom + m.gameTop) / 2
            result[#result + 1] = { point[1], UIParent, "BOTTOMLEFT",
                x * factor + (point[4] or 0), y * factor + (point[5] or 0) }
        end
        return result
    end

    function HUD:PositionRetailNotifications(m, nativeRefresh)
        if not Offhand.isRetail then return end
        if InCombatLockdown and InCombatLockdown() then
            -- Retain the request, never native geometry, across combat. Do not
            -- adopt an expired toast or an external placement when replaying it.
            if nativeRefresh and not notificationCombatPending[nativeRefresh] and Offhand.RunOrQueueCombat then
                notificationCombatPending[nativeRefresh] = true
                Offhand:RunOrQueueCombat(function()
                    notificationCombatPending[nativeRefresh] = nil
                    if InCombatLockdown and InCombatLockdown() then return end
                    for _, spec in ipairs(notificationSpecs) do
                        if _G[spec.name] == nativeRefresh and spec.nativeOffsets
                            and CanPositionMainhandTransient(nativeRefresh)
                            and nativeRefresh.IsShown and nativeRefresh:IsShown() then
                            local current = CaptureNotificationPoints(nativeRefresh)
                            local point = current and #current == 1 and current[1]
                            if point and (SamePopupPoint(point,
                                { spec.point, UIParent, spec.relativePoint, spec.x, spec.y })
                                or SamePopupPoint(point, { "TOP", UIParent, "TOP", 0, 0 })) then
                                HUD:PositionRetailNotifications(nil, nativeRefresh)
                            end
                        end
                    end
                end)
            end
            return
        end
        m = m or (Offhand.Viewport and Offhand.Viewport:GetMetrics())
        local active = Offhand.db and Offhand.db.enabled and Offhand.db.seamRedirect and m and m.isSpanned
        for _, spec in ipairs(notificationSpecs) do
            local frame = _G[spec.name]
            if CanPositionMainhandTransient(frame) and frame.GetEffectiveScale then
                local current = CaptureNotificationPoints(frame)
                local state = notificationState[frame]
                local owned = state and SameNotificationPoints(current, state.applied)
                if not active or not (frame == nativeRefresh or (frame.IsShown and frame:IsShown())) then
                    if owned then Points(frame, unpack(state.original)) end
                    notificationState[frame] = nil
                elseif (frame.GetParent and frame:GetParent() ~= UIParent)
                    or (frame.IsUserPlaced and frame:IsUserPlaced()) or frame.isManagedFrame then
                    notificationState[frame] = nil
                else
                    local original = owned and state.original or current
                    local stock = original and #original == 1 and SamePopupPoint(original[1],
                        { spec.point, UIParent, spec.relativePoint, spec.x, spec.y })
                    -- Native toast setup may supply two anchors and texture-kit
                    -- offsets. Trust that completed transaction only; a later
                    -- external/custom placement must cause periodic recovery to yield.
                    if owned or stock or (spec.nativeOffsets and frame == nativeRefresh) then
                        local desired = original and TranslateNotificationPoints(original, frame, m)
                        if desired then
                            notificationState[frame] = { original = original, applied = desired }
                            Points(frame, unpack(desired))
                        end
                    else
                        notificationState[frame] = nil
                    end
                end
            end
        end
    end

    function HUD:HookRetailNotifications()
        if not Offhand.isRetail or not hooksecurefunc then return end
        for _, spec in ipairs(notificationSpecs) do
            local frame = _G[spec.name]
            if CanPositionMainhandTransient(frame) then
                local installed = notificationHooks[frame] or {}
                notificationHooks[frame] = installed
                for _, method in ipairs({ spec.method, spec.finalMethod }) do
                    if type(frame[method]) == "function" and not installed[method] then
                        installed[method] = true
                        hooksecurefunc(frame, method, function()
                            local capturing = HUD.notificationCapture and HUD.notificationCapture.active
                            if capturing then HUD:RecordNotificationCapture("native:" .. spec.name .. ":" .. method) end
                            local refresh = spec.nativeOffsets and frame or nil
                            if method == spec.finalMethod and frame.IsShown and not frame:IsShown() then refresh = nil end
                            HUD:PositionRetailNotifications(nil, refresh)
                            if capturing then HUD:RecordNotificationCapture("placed:" .. spec.name) end
                        end)
                    end
                end
            end
        end
    end
    local secureTransientOwned = setmetatable({}, { __mode = "k" })
    local secureTransientPoints = setmetatable({}, { __mode = "k" })
    local secureTransientPositioner
    local groupLootPreloadAttempted = false
    local petBattlePreloadAttempted = false
    local petBattleConflict
    local groupLootRowsOwned = setmetatable({}, { __mode = "k" })
    local groupLootRowMover = {
        active = false,
        hooked = false,
        container = nil,
        physicalX = nil,
        physicalY = nil,
        rowsMoved = 0,
        conflict = nil,
    }
    -- The original 3.3.5a client has four static UIParent rows, no container.
    -- Keep this presenter and its reversible ownership separate from modern UI.
    local legacyLoot = { hooked = false, active = false, rowsMoved = 0,
        owned = setmetatable({}, { __mode = "k" }) }
    function legacyLoot:IsSelected()
        return Offhand.isLegacyWrath == true and not _G.GroupLootContainer
    end

    local groupLootMoverFrame
    local groupLootMoverRequested = false
    local groupLootMoverDragging = false

    local function LootVisibility(frame)
        local ok, visibility = pcall(function()
            if frame.IsForbidden and frame:IsForbidden() then return "forbidden" end
            local shown = frame:IsShown()
            if not IsPlainValue(shown) then return "unavailable" end
            if legacyLoot:IsSelected() and (shown == nil or shown == 1) then shown = shown == 1 end
            if type(shown) ~= "boolean" then return "unavailable" end
            if not shown then return "hidden" end
            if not frame.IsVisible then return "shown" end
            local visible = frame:IsVisible()
            if not IsPlainValue(visible) then return "unavailable" end
            if legacyLoot:IsSelected() and (visible == nil or visible == 1) then visible = visible == 1 end
            if type(visible) ~= "boolean" then return "unavailable" end
            return visible and "visible" or "parent-hidden"
        end)
        return ok and visibility or "unavailable"
    end

    local function LootRowBounds(row, metrics)
        local ok, rect = pcall(function()
            local x, y, width, height = row:GetRect()
            local scale, parentScale = row:GetEffectiveScale(), UIParent:GetEffectiveScale()
            if not OrdinaryNumber(x) or not OrdinaryNumber(y) or not OrdinaryNumber(width)
                or not OrdinaryNumber(height) or not OrdinaryNumber(scale) or not OrdinaryNumber(parentScale)
                or scale <= 0 or parentScale <= 0 or width <= 0 or height <= 0 then return end
            local factor = scale / parentScale
            x, y, width, height = x * factor, y * factor, width * factor, height * factor
            local contained = x >= metrics.gameLeft and y >= metrics.gameBottom
                and x + width <= metrics.gameRight and y + height <= metrics.gameTop
            return string.format("%.1f/%.1f/%.1f/%.1f %s", x, y, width, height,
                contained and "mainhand" or "outside-mainhand")
        end)
        return ok and rect or "unavailable"
    end

    -- Counts and frame geometry help distinguish a pending roll with no native
    -- row, a hidden row and a row clipped by display geometry. Read no roll IDs.
    function HUD:GetGroupLootDiagnostics(metrics)
        local container = _G.GroupLootContainer
        local triggerCount = 0
        for index = 1, 4 do
            if _G["GroupLootFrame" .. index] then triggerCount = triggerCount + 1 end
        end
        local legacy = legacyLoot:IsSelected() and triggerCount > 0
        local mover = legacy and legacyLoot or groupLootRowMover
        local report = {
            presenter = container and "container" or legacy and "legacy-rows" or "absent",
            loaded = container ~= nil or legacy,
            preloadAttempted = groupLootPreloadAttempted,
            anchorPrepared = container and secureTransientOwned[container] == true or false,
            rowMoverPrepared = mover.hooked,
            rowMoverActive = mover.active,
            rowsMoved = mover.rowsMoved or 0,
            conflict = mover.conflict,
            customPosition = Offhand.db and type(Offhand.db.groupLootPosition) == "table"
                and tonumber(Offhand.db.groupLootPosition.x) ~= nil
                and tonumber(Offhand.db.groupLootPosition.y) ~= nil or false,
            moverShown = groupLootMoverFrame and groupLootMoverFrame.IsShown
                and groupLootMoverFrame:IsShown() or false,
            moverDragging = groupLootMoverDragging,
            stackDirection = Offhand.db and Offhand.db.groupLootStackDirection == "DOWN"
                and "DOWN" or "UP",
            triggerCount = triggerCount,
            inCombat = InCombatLockdown and InCombatLockdown() or false,
        }
        if metrics then
            local ok, active = pcall(function()
                local ids = GetActiveLootRollIDs and GetActiveLootRollIDs()
                if issecretvalue and issecretvalue(ids) then return end
                if type(ids) == "table" and OrdinaryNumber(#ids) then return #ids end
            end)
            report.activeRolls = ok and active or "unavailable"
            report.containerVisibility = container and LootVisibility(container) or "absent"
            report.slots = {}
            local read, rows = pcall(function()
                if legacy then
                    return {_G.GroupLootFrame1, _G.GroupLootFrame2, _G.GroupLootFrame3, _G.GroupLootFrame4}
                end
                if container and report.containerVisibility ~= "forbidden" then return container.rollFrames end
            end)
            if read and not (issecretvalue and issecretvalue(rows)) and type(rows) == "table" then
                for index = 1, 4 do
                    local row = rows[index]
                    if issecretvalue and issecretvalue(row) then
                        report.slots[#report.slots + 1] = index .. "=unavailable"
                    elseif row then
                        local state = LootVisibility(row)
                        local bounds = (state == "visible" or state == "shown") and LootRowBounds(row, metrics)
                        report.slots[#report.slots + 1] = index .. "=" .. state .. (bounds and (",rectUI=" .. bounds) or "")
                    end
                end
            end
        end
        return report
    end

    function HUD:GetPetBattleDiagnostics()
        local frame = _G.PetBattleFrame
        return {
            loaded = frame ~= nil,
            preloadAttempted = petBattlePreloadAttempted,
            boundsPrepared = frame and secureTransientOwned[frame] == true or false,
            conflict = petBattleConflict,
            inCombat = InCombatLockdown and InCombatLockdown() or false,
        }
    end

    local function PreloadGroupLootForSecurePositioning()
        if legacyLoot:IsSelected() or groupLootPreloadAttempted or _G.GroupLootContainer or InCombatLockdown()
            or not Offhand.db or not Offhand.db.enabled then return end
        local metrics = Offhand.Viewport and Offhand.Viewport.GetMetrics
            and Offhand.Viewport:GetMetrics() or nil
        if not metrics or not metrics.isSpanned then return end
        local load = C_AddOns and C_AddOns.LoadAddOn or _G.LoadAddOn
        if type(load) ~= "function" then return end
        groupLootPreloadAttempted = true
        -- Load Blizzard's own LoD module while the player is safe so both the
        -- container fallback anchor and the native roll-update hook exist before
        -- the first in-combat roll of the session.
        pcall(load, "Blizzard_GroupLoot")
    end

    local function PreloadPetBattleForSecurePositioning()
        if petBattlePreloadAttempted or _G.PetBattleFrame or InCombatLockdown()
            or not Offhand.db or not Offhand.db.enabled or not Offhand.db.seamRedirect then return end
        local metrics = Offhand.Viewport and Offhand.Viewport.GetMetrics
            and Offhand.Viewport:GetMetrics() or nil
        if not metrics or not metrics.isSpanned then return end
        local load = C_AddOns and C_AddOns.LoadAddOn or _G.LoadAddOn
        if type(load) ~= "function" then return end
        petBattlePreloadAttempted = true
        -- Wild pet battles enter combat lockdown. Load Blizzard's LoD module and
        -- establish its root bounds beforehand so no protected anchor write is
        -- needed when the battle starts.
        pcall(load, "Blizzard_PetBattleUI")
    end

    local function EnsureSecureTransientPositioner()
        if secureTransientPositioner then return secureTransientPositioner end
        if not CreateFrame or not UIParent or InCombatLockdown() then return nil end
        local ok, positioner = pcall(CreateFrame, "Frame", nil, UIParent, "SecureHandlerBaseTemplate")
        if not ok or not positioner or not positioner.SetFrameRef
            or not positioner.SetAttribute or not positioner.Execute then return nil end
        secureTransientPositioner = positioner
        return positioner
    end

    local function CaptureSecurePoints(frame)
        local points = {}
        for index = 1, frame:GetNumPoints() do points[index] = { frame:GetPoint(index) } end
        return points
    end

    local function SameSecurePoints(frame, points)
        if not points or frame:GetNumPoints() ~= #points then return false end
        for index, point in ipairs(points) do
            if not SamePopupPoint({ frame:GetPoint(index) }, point) then return false end
        end
        return true
    end

    local function RecordSecurePoints(frame, original)
        local state = secureTransientPoints[frame]
        secureTransientPoints[frame] = {
            original = state and state.original or original,
            applied = CaptureSecurePoints(frame),
        }
        secureTransientOwned[frame] = true
    end

    local function IsStockSecureTransientAnchor(frame, spec)
        local state = secureTransientPoints[frame]
        local userPlaced = frame.IsUserPlaced and frame:IsUserPlaced()
        if spec.groupLootRows and not userPlaced then
            local manager = _G.BottomManagedFrameContainer
            -- Blizzard's modern bottom column reparents this container and
            -- changes its TOP offset as other HUD elements enter the column.
            -- This is a native reflow, not an external loot-mover takeover.
            if manager and frame == _G.GroupLootContainer and frame.GetParent
                and frame:GetParent() == manager and frame.layoutParent == manager
                and frame:GetNumPoints() == 1 then
                local point, relative, relativePoint, x, y = frame:GetPoint(1)
                if point == "TOP" and relative == manager and relativePoint == "TOP"
                    and OrdinaryNumber(x) and math.abs(x) <= 0.5 and OrdinaryNumber(y) then
                    return true
                end
            end
        end
        if state and not userPlaced and SameSecurePoints(frame, state.applied) then return true end
        if state then
            secureTransientOwned[frame] = nil
            -- Only the recorded native placement or the reviewed stock point
            -- may reset an adopted frame. A later mover owns every other change.
            if not SameSecurePoints(frame, state.original) then
                local point = frame:GetNumPoints() == 1 and { frame:GetPoint(1) }
                local stock = { spec.stockPoint, UIParent, spec.stockRelativePoint, spec.stockX, spec.stockY }
                local nativeReset = SamePopupPoint(point, stock)
                if spec.groupLootRows then
                    -- Blizzard's managed container also resets to the bottom
                    -- edge before the alert layout adds its reserved offset.
                    nativeReset = nativeReset or SamePopupPoint(point,
                        { spec.stockPoint, UIParent, spec.stockRelativePoint, spec.stockX, 0 })
                end
                if not nativeReset then
                    return false
                end
            end
        end
        if frame.IsUserPlaced and frame:IsUserPlaced() then return false end
        if not frame.GetNumPoints or not frame.GetPoint then return false end
        local numPoints = frame:GetNumPoints()
        -- GroupLootContainer is declared hidden without an XML anchor. Its first
        -- BottomManagedFrameContainer anchor is created only when a roll shows it,
        -- which can happen after combat begins. Preloading is useful only if that
        -- pristine zero-point state is eligible for the secure setup.
        if numPoints == 0 then return spec.allowUnanchored == true end
        if numPoints ~= 1 then return false end
        local point, relativeTo, relativePoint, x, y = frame:GetPoint(1)
        if relativeTo ~= nil and relativeTo ~= UIParent then return false end
        -- GroupLootContainer's stock vertical offset varies between client builds.
        -- A single UIParent-relative, non-user-placed anchor is still native stock;
        -- addon/user placements relative to another frame remain untouched.
        if spec.allowAnyUIParentAnchor then return true end
        local tolerance = 0.5
        return point == spec.stockPoint
            and (relativePoint or point) == spec.stockRelativePoint
            and math.abs((tonumber(x) or 0) - spec.stockX) <= tolerance
            and math.abs((tonumber(y) or 0) - spec.stockY) <= tolerance
    end

    local function SecureScreenPoint(frame, point, x, y, relativePoint)
        if InCombatLockdown() then return false end
        local positioner = EnsureSecureTransientPositioner()
        if not positioner then return false end
        local ok = pcall(function()
            positioner:SetFrameRef("offhandTransient", frame)
            positioner:SetAttribute("offhandPoint", point)
            positioner:SetAttribute("offhandRelativePoint", relativePoint or "BOTTOMLEFT")
            positioner:SetAttribute("offhandX", x)
            positioner:SetAttribute("offhandY", y)
            positioner:SetAttribute("offhandBounds", false)
            positioner:Execute([[
                local frame = self:GetFrameRef("offhandTransient")
                if frame then
                    frame:ClearAllPoints()
                    frame:SetPoint(
                        self:GetAttribute("offhandPoint"),
                        self:GetParent(), self:GetAttribute("offhandRelativePoint"),
                        self:GetAttribute("offhandX"), self:GetAttribute("offhandY"))
                end
            ]])
        end)
        return ok
    end

    local mainhandPoints = {
        TOPLEFT = true, TOP = true, TOPRIGHT = true, LEFT = true, CENTER = true,
        RIGHT = true, BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true,
    }
    Offhand.API = Offhand.API or {}
    -- Offsets use UIParent units. The caller owns the frame and any later re-anchoring.
    function Offhand.API.SecureAnchorToMainhand(frame, point, x, y)
        if InCombatLockdown() then return false, "combat" end
        if not frame or not frame.GetEffectiveScale or not frame.SetPoint or not frame.ClearAllPoints then return false, "frame" end
        if frame.IsForbidden and frame:IsForbidden() then return false, "forbidden" end
        point, x, y = point or "CENTER", x or 0, y or 0
        if not IsPlainValue(point) or not mainhandPoints[point] then return false, "point" end
        if not OrdinaryNumber(x) or not OrdinaryNumber(y) then return false, "offset" end
        local metrics = Offhand.Viewport and Offhand.Viewport:GetMetrics()
        if not metrics or not metrics.isSpanned then return false, "span" end
        local scale, parentScale = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
        if not OrdinaryNumber(scale) or scale <= 0 or not OrdinaryNumber(parentScale) or parentScale <= 0 then return false, "scale" end
        local px = point:find("LEFT") and metrics.gameLeft or point:find("RIGHT") and metrics.gameRight
            or (metrics.gameLeft + metrics.gameRight) / 2
        local py = point:find("TOP") and metrics.gameTop or point:find("BOTTOM") and metrics.gameBottom
            or (metrics.gameBottom + metrics.gameTop) / 2
        local factor = parentScale / scale
        if SecureScreenPoint(frame, point, (px + x) * factor, (py + y) * factor) then return true end
        return false, "secure"
    end

    local menuPoints = setmetatable({}, {__mode = "k"})
    local moverMenu
    local function IsExternallyMovable(frame)
        return Offhand.Bridges ~= nil and Offhand.Bridges.HasExternalMoverMark(frame)
    end
    local function IsExternallyMoving(frame)
        return Offhand.Bridges ~= nil and Offhand.Bridges.IsExternallyMoving(frame)
    end

    -- Forever initially anchors the Escape menu to the full spanned UIParent, whose
    -- center can be the upper-left corner of Mainhand in a mixed-height topology.
    -- An external controller addon can make the stock menu protected.
    -- Only repair the native center in that case, using the existing secure writer.
    local function PositionForeverGameMenu(releaseOnly)
        if not UsesForeverEditMode() or InCombatLockdown()
            or not Offhand.db or not Offhand.db.enabled or not Offhand.db.seamRedirect then return false end
        local frame = _G.GameMenuFrame
        local m = Offhand.Viewport and Offhand.Viewport.GetMetrics
            and Offhand.Viewport:GetMetrics() or nil
        if not frame or not m or not frame.ClearAllPoints
            or not frame.SetPoint or (frame.IsForbidden and frame:IsForbidden()) then return false end
        if releaseOnly and m.isSpanned then return false end
        if not m.isSpanned and not IsExternallyMovable(frame) then
            -- ShowUIPanel can reuse our absolute Mainhand point after a graphics
            -- reset. Release it even while hidden, but yield to a later mover.
            local last = menuPoints[frame]
            if not last then return false end
            local ok, current = pcall(ReadPopupPoint, frame)
            if not ok then return false end
            if not SamePopupPoint(current, last) then
                menuPoints[frame] = nil
                return false
            end
        end
        if IsExternallyMoving(frame) then return false end

        local relativeTo, x, y = "CENTER", 0, 0
        if m.isSpanned then
            local factor = UIParent:GetEffectiveScale() / frame:GetEffectiveScale()
            relativeTo = "BOTTOMLEFT"
            x = (m.gameLeft + m.gameRight) * factor / 2
            y = (m.gameBottom + m.gameTop) * factor / 2
        end
        -- An external window mover can restore its TOPLEFT anchor on show,
        -- again next frame, and after panel layout. Finish that specific
        -- write before rendering.
        if IsExternallyMovable(frame) and frame ~= moverMenu and hooksecurefunc
            and frame.IsProtected and not frame:IsProtected() then
            moverMenu = frame
            hooksecurefunc(frame, "SetPoint", function(self, point, relative, relativePoint)
                if point == "TOPLEFT" and relative == UIParent and relativePoint == "BOTTOMLEFT"
                    and self:IsShown() and not IsExternallyMoving(self) and not InCombatLockdown() then
                    PositionForeverGameMenu()
                end
            end)
        end
        local desired = {"CENTER", UIParent, relativeTo, x, y}
        local inspected, correct = pcall(function()
            if not frame.GetNumPoints or not frame.GetPoint or frame:GetNumPoints() ~= 1 then return false end
            local point, relative, relativePoint, x, y = frame:GetPoint(1)
            return SamePopupPoint({point, relative, relativePoint, x, y}, desired)
        end)
        if inspected and correct then return true end
        if frame.IsProtected then
            local ok, protected = pcall(frame.IsProtected, frame)
            if not ok then return false end
            if protected then
                local native, eligible = pcall(function()
                    if not (Offhand.Bridges and Offhand.Bridges:HasRole("hud.controller"))
                        or frame:GetParent() ~= UIParent
                        or (frame.IsUserPlaced and frame:IsUserPlaced())
                        or frame:GetNumPoints() ~= 1 then return false end
                    local current = { frame:GetPoint(1) }
                    return SamePopupPoint(current, {"CENTER", UIParent, "CENTER", 0, 0})
                        or SamePopupPoint(current, menuPoints[frame])
                end)
                if not native or not eligible then return false end
                if not SecureScreenPoint(frame, "CENTER", x, y, relativeTo) then return false end
                menuPoints[frame] = m.isSpanned and desired or nil
                return true
            end
        end
        local ok = pcall(function()
            frame:ClearAllPoints()
            frame:SetPoint("CENTER", UIParent, relativeTo, x, y)
        end)
        if ok then menuPoints[frame] = m.isSpanned and desired or nil end
        return ok
    end

    function HUD:ReleaseForeverGameMenu()
        if menuPoints[_G.GameMenuFrame] then PositionForeverGameMenu(true) end
    end

    local overridePoints = setmetatable({}, { __mode = "k" })
    local overrideCombatPending = false
    function HUD:PositionRetailOverrideBar(m)
        if not Offhand.isRetail then return end
        local frame = _G.OverrideActionBar
        if not frame then self.retailOverrideStatus = "absent"; return end
        if InCombatLockdown() then
            self.retailOverrideStatus = "deferred:combat"
            if not overrideCombatPending and Offhand.RunOrQueueCombat then
                overrideCombatPending = true
                Offhand:RunOrQueueCombat(function()
                    overrideCombatPending = false
                    HUD:PositionRetailOverrideBar()
                end)
            end
            return
        end
        if (frame.IsForbidden and frame:IsForbidden()) or not frame.GetNumPoints
            or not frame.GetPoint or not frame.GetEffectiveScale then
            self.retailOverrideStatus = "unavailable"; return
        end
        if not frame.GetParent or frame:GetParent() ~= UIParent then
            overridePoints[frame] = nil
            self.retailOverrideStatus = "yield:parent"; return
        end
        local state = overridePoints[frame]
        local current = frame:GetNumPoints() == 1 and { frame:GetPoint(1) } or nil
        local owned = state and SamePopupPoint(current, state.applied)
        m = m or (Offhand.Viewport and Offhand.Viewport:GetMetrics())
        local compatibility = Offhand.HUDCompatibility
        local external = compatibility.HasCustomActionBarAddon and compatibility.HasCustomActionBarAddon()
        local controller = compatibility.UsesControllerInterface and compatibility.UsesControllerInterface()
        local active = Offhand.db and Offhand.db.enabled and Offhand.db.seamRedirect
            and m and m.isSpanned and not external and not controller
        if not active then
            if owned then
                if not SecureScreenPoint(frame, state.original[1], state.original[4] or 0,
                    state.original[5] or 0, state.original[3]) then
                    self.retailOverrideStatus = "restore-pending"; return
                end
            end
            overridePoints[frame] = nil
            self.retailOverrideStatus = external and "yield:external-actionbars"
                or controller and "yield:controller" or owned and "restored" or "inactive"
            return
        end
        if not owned then
            overridePoints[frame] = nil
            -- Adopt only the reviewed stock XML root. Never rewrite user or
            -- replacement-addon placement, Edit Mode systems or native children.
            if (frame.IsUserPlaced and frame:IsUserPlaced()) or frame.isManagedFrame
                or not SamePopupPoint(current, { "BOTTOM", UIParent, "BOTTOM", 0, 0 }) then
                self.retailOverrideStatus = "yield:custom-anchor"; return
            end
            state = { original = current }
        end
        local scale, parentScale = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
        if not scale or scale <= 0 or not parentScale or parentScale <= 0 then return end
        local factor = parentScale / scale
        -- Native skin/art/width and slide animations remain untouched.
        local desired = { "BOTTOM", UIParent, "BOTTOMLEFT",
            (m.gameLeft + m.gameRight) / 2 * factor, m.gameBottom * factor }
        if not SamePopupPoint(current, desired) then
            if not SecureScreenPoint(frame, desired[1], desired[4], desired[5]) then
                self.retailOverrideStatus = "placement-pending"; return
            end
        end
        state.applied = desired
        overridePoints[frame] = state
        self.retailOverrideStatus = "mainhand"
    end

    local function PointMatches(point, relativeTo, relativePoint, x, y,
            expectedPoint, expectedRelativePoint, expectedX, expectedY)
        local tolerance = 0.5
        return point == expectedPoint
            and (relativeTo == nil or relativeTo == UIParent)
            and (relativePoint or point) == expectedRelativePoint
            and math.abs((tonumber(x) or 0) - expectedX) <= tolerance
            and math.abs((tonumber(y) or 0) - expectedY) <= tolerance
    end

    local function IsNativePetBattleBounds(frame, metrics, mainhandOnly)
        if frame.IsUserPlaced and frame:IsUserPlaced() then return false end
        if not frame.GetNumPoints or not frame.GetPoint or frame:GetNumPoints() ~= 2 then return false end

        local factor = UIParent:GetEffectiveScale() / frame:GetEffectiveScale()
        local expected = {
            stockTopLeft = { "TOPLEFT", "TOPLEFT", 0, 0 },
            stockBottomRight = { "BOTTOMRIGHT", "BOTTOMRIGHT", 0, 0 },
            mainBottomLeft = {
                "BOTTOMLEFT", "BOTTOMLEFT", metrics.gameLeft * factor, metrics.gameBottom * factor,
            },
            mainTopRight = {
                "TOPRIGHT", "BOTTOMLEFT", metrics.gameRight * factor, metrics.gameTop * factor,
            },
        }
        local matches = {}
        for index = 1, 2 do
            local point, relativeTo, relativePoint, x, y = frame:GetPoint(index)
            for key, value in pairs(expected) do
                if PointMatches(point, relativeTo, relativePoint, x, y,
                        value[1], value[2], value[3], value[4]) then
                    matches[key] = true
                end
            end
        end
        return (not mainhandOnly and matches.stockTopLeft and matches.stockBottomRight)
            or (matches.mainBottomLeft and matches.mainTopRight)
    end

    local function SecureScreenBounds(frame, metrics)
        if InCombatLockdown() then return false end
        local positioner = EnsureSecureTransientPositioner()
        if not positioner then return false end
        local factor = UIParent:GetEffectiveScale() / frame:GetEffectiveScale()
        local ok = pcall(function()
            positioner:SetFrameRef("offhandTransient", frame)
            positioner:SetAttribute("offhandLeft", metrics.gameLeft * factor)
            positioner:SetAttribute("offhandBottom", metrics.gameBottom * factor)
            positioner:SetAttribute("offhandRight", metrics.gameRight * factor)
            positioner:SetAttribute("offhandTop", metrics.gameTop * factor)
            positioner:SetAttribute("offhandBounds", true)
            positioner:Execute([[
                local frame = self:GetFrameRef("offhandTransient")
                if frame then
                    frame:ClearAllPoints()
                    frame:SetPoint("BOTTOMLEFT", self:GetParent(), "BOTTOMLEFT",
                        self:GetAttribute("offhandLeft"), self:GetAttribute("offhandBottom"))
                    frame:SetPoint("TOPRIGHT", self:GetParent(), "BOTTOMLEFT",
                        self:GetAttribute("offhandRight"), self:GetAttribute("offhandTop"))
                end
            ]])
        end)
        return ok
    end

    -- Even empty roots can carry absolute span offsets into the next
    -- window. Restore only our last placement, including native edge
    -- anchors that must follow the size of UIParent again.
    local function ReleaseSecureTransient(spec)
        local frame = ResolveMainhandTransient(spec)
        local state = frame and secureTransientPoints[frame]
        if not state then return end
        if spec.groupLootRows then groupLootRowMover.active = false end
        if secureTransientOwned[frame] and CanPositionMainhandTransient(frame, spec)
            and not (frame.IsUserPlaced and frame:IsUserPlaced())
            and SameSecurePoints(frame, state.applied)
            and not SameSecurePoints(frame, state.original) then
            -- Loot is preloaded without an anchor. Wait until Blizzard
            -- hides the container before returning it to that state.
            if #state.original == 0 and LootVisibility(frame) ~= "hidden" then return end
            local positioner = EnsureSecureTransientPositioner()
            if not positioner then return end
            local ok = pcall(function()
                positioner:SetFrameRef("offhandRestore", frame)
                positioner:SetAttribute("offhandRestoreCount", #state.original)
                for index, point in ipairs(state.original) do
                    positioner:SetFrameRef("offhandRestoreRelative" .. index, point[2] or UIParent)
                    positioner:SetAttribute("offhandRestorePoint" .. index, point[1])
                    positioner:SetAttribute("offhandRestoreRelativePoint" .. index, point[3] or point[1])
                    positioner:SetAttribute("offhandRestoreX" .. index, point[4] or 0)
                    positioner:SetAttribute("offhandRestoreY" .. index, point[5] or 0)
                end
                positioner:Execute([[
                    local frame = self:GetFrameRef("offhandRestore")
                    frame:ClearAllPoints()
                    for index = 1, self:GetAttribute("offhandRestoreCount") do
                        frame:SetPoint(self:GetAttribute("offhandRestorePoint" .. index),
                            self:GetFrameRef("offhandRestoreRelative" .. index),
                            self:GetAttribute("offhandRestoreRelativePoint" .. index),
                            self:GetAttribute("offhandRestoreX" .. index),
                            self:GetAttribute("offhandRestoreY" .. index))
                    end
                ]])
            end)
            if not ok then return end
        end
        secureTransientPoints[frame], secureTransientOwned[frame] = nil, nil
        if spec.petBattleBounds then petBattleConflict = nil end
    end

    local function IsRetailChatSettlementActive(frame)
        return Offhand.Canvas and Offhand.Canvas.IsRetailEditModeChatSettlementActive
            and Offhand.Canvas:IsRetailEditModeChatSettlementActive(frame) or false
    end

    -- Blizzard deliberately owns GroupLootContainer through its alert-layout
    -- system. Moving that managed container is only a fallback: combat and other
    -- alert updates can place it back at the full-canvas center. The roll rows are
    -- ordinary, non-protected frames, however, and Blizzard already rebuilds their
    -- anchors in GroupLootContainer_Update. Follow Blizzard's native update first,
    -- then preserve its ordering and spacing while
    -- anchoring the visible rows directly inside Mainhand. A container relocation
    -- can no longer carry those rows back to the monitor seam.
    local function IsNativeGroupLootRowAnchor(row, container)
        if not row.GetNumPoints or not row.GetPoint then return false end
        local numPoints = row:GetNumPoints()
        if numPoints == 0 then return true end
        if numPoints ~= 1 then return false end
        local _, relativeTo = row:GetPoint(1)
        if relativeTo == container then return true end
        -- UIParent is accepted only after Offhand has adopted this row. A fresh
        -- UIParent-relative point may belong to another mover and must be preserved.
        return relativeTo == UIParent and groupLootRowsOwned[row] == true
    end

    local function GetSavedGroupLootCenter(metrics)
        local position = Offhand.db and Offhand.db.groupLootPosition
        local xRatio = type(position) == "table" and tonumber(position.x) or nil
        local yRatio = type(position) == "table" and tonumber(position.y) or nil
        if not xRatio or not yRatio or xRatio < 0 or xRatio > 1 or yRatio < 0 or yRatio > 1 then
            return nil, nil
        end
        return metrics.gameLeft + (metrics.gameRight - metrics.gameLeft) * xRatio,
            metrics.gameBottom + (metrics.gameTop - metrics.gameBottom) * yRatio
    end

    local function GetDefaultGroupLootCenter(metrics, container)
        local row
        for index = 1, tonumber(container and container.maxIndex) or 0 do
            row = container.rollFrames and container.rollFrames[index]
            if row then break end
        end
        if not row and legacyLoot:IsSelected() then row = _G.GroupLootFrame1 end
        local rowScale, parentScale, reservedSize
        if legacyLoot:IsSelected() then
            local _, height, scale = legacyLoot:Dimensions(row)
            rowScale, parentScale, reservedSize = scale or 1, 1, height or 84
        else
            rowScale = row and row.GetEffectiveScale and row:GetEffectiveScale() or 1
            parentScale = UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1
            reservedSize = tonumber(container and container.reservedSize) or 100
        end
        local factor = parentScale / math.max(tonumber(rowScale) or 1, 0.0001)
        return (metrics.gameLeft + metrics.gameRight) / 2,
            metrics.gameBottom + 190 * metrics.hudScale + (reservedSize * 0.5 / factor)
    end

    local function GetGroupLootCenter(metrics, container)
        local x, y = GetSavedGroupLootCenter(metrics)
        if x and y then return x, y, true end
        x, y = GetDefaultGroupLootCenter(metrics, container)
        return x, y, false
    end

    local function GetGroupLootStackDirection()
        return Offhand.db and Offhand.db.groupLootStackDirection == "DOWN"
            and "DOWN" or "UP"
    end

    local function PositionGroupLootRows(container)
        if not groupLootRowMover.active or container ~= groupLootRowMover.container
            or not Offhand.db or not Offhand.db.enabled or not Offhand.db.seamRedirect then return false end
        local metrics = Offhand.Viewport and Offhand.Viewport.GetMetrics
            and Offhand.Viewport:GetMetrics() or nil
        if not metrics or not metrics.isSpanned then return false end

        local rows = container and container.rollFrames
        if type(rows) ~= "table" then return false end
        local maxIndex = tonumber(container.maxIndex) or 0
        local reservedSize = tonumber(container.reservedSize) or 100
        local centerX, centerY = GetGroupLootCenter(metrics, container)
        local direction = GetGroupLootStackDirection() == "DOWN" and -1 or 1

        -- Validate the complete native set before moving anything. This makes an
        -- addon-owned mover (a row relative to its own anchor) an explicit conflict
        -- instead of creating a last-writer contest.
        local margin = 12 * (metrics.hudScale or 1)
        local minX, maxX = metrics.gameLeft + margin, metrics.gameRight - margin
        local minY, maxY = metrics.gameBottom + margin, metrics.gameTop - margin
        local placements = {}
        local offset, previousHalfSlot = 0, nil
        for index = 1, maxIndex do
            local row = rows[index]
            if row then
                if (row.IsForbidden and row:IsForbidden())
                    or (row.IsProtected and row:IsProtected())
                    or not IsNativeGroupLootRowAnchor(row, container) then
                    local name = row.GetName and row:GetName() or tostring(index)
                    groupLootRowMover.active = false
                    groupLootRowMover.conflict = "custom-or-protected-row:" .. tostring(name)
                    return false
                end
                local rowScale = row.GetEffectiveScale and row:GetEffectiveScale() or 1
                local parentScale = UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1
                local width = row.GetWidth and row:GetWidth() or 0
                local height = row.GetHeight and row:GetHeight() or 0
                if not OrdinaryNumber(rowScale) or not OrdinaryNumber(parentScale)
                    or not OrdinaryNumber(width) or not OrdinaryNumber(height)
                    or rowScale <= 0 or parentScale <= 0 then return false end
                local toUI = rowScale / parentScale
                local halfWidth = width * toUI / 2
                local halfHeight = height * toUI / 2
                -- Reserve space between adjacent centers in the same units.
                -- Multiplying a slot index by each row's scale can put a
                -- later, smaller row on top of an earlier one.
                local halfSlot = math.max(halfHeight, reservedSize * toUI / 2)
                if previousHalfSlot then offset = offset + direction * (previousHalfSlot + halfSlot) end
                previousHalfSlot = halfSlot
                minX = math.max(minX, metrics.gameLeft + margin + halfWidth)
                maxX = math.min(maxX, metrics.gameRight - margin - halfWidth)
                minY = math.max(minY, metrics.gameBottom + margin + halfHeight - offset)
                maxY = math.min(maxY, metrics.gameTop - margin - halfHeight - offset)
                placements[#placements + 1] = {row = row, offset = offset, fromUI = parentScale / rowScale}
            end
        end

        -- Fit the whole active stack without changing the saved preview anchor
        -- or native row sizes. A sparse native array must not leave empty slots.
        if minX <= maxX then centerX = math.max(minX, math.min(maxX, centerX)) end
        if minY <= maxY then centerY = math.max(minY, math.min(maxY, centerY)) end

        local moved = 0
        for _, placement in ipairs(placements) do
            local row, factor = placement.row, placement.fromUI
            if row.ClearAllPoints and row.SetPoint then
                local desired = {"CENTER", UIParent, "BOTTOMLEFT",
                    centerX * factor, (centerY + placement.offset) * factor}
                if not SameSecurePoints(row, {desired}) then
                    row:ClearAllPoints()
                    row:SetPoint(unpack(desired))
                end
                groupLootRowsOwned[row] = true
                moved = moved + 1
            end
        end
        groupLootRowMover.rowsMoved = moved
        groupLootRowMover.conflict = nil
        return true
    end

    local function ConfigureGroupLootRowMover(container, physicalX, physicalY)
        if InCombatLockdown() or not container then return false end
        groupLootRowMover.container = container
        groupLootRowMover.physicalX = physicalX
        groupLootRowMover.physicalY = physicalY
        groupLootRowMover.active = true
        groupLootRowMover.conflict = nil

        if not groupLootRowMover.hooked and type(_G.GroupLootContainer_Update) == "function"
            and type(hooksecurefunc) == "function" then
            hooksecurefunc("GroupLootContainer_Update", function(updatedContainer)
                PositionGroupLootRows(updatedContainer or _G.GroupLootContainer)
            end)
            groupLootRowMover.hooked = true
        end
        PositionGroupLootRows(container)
        return groupLootRowMover.hooked
    end

    -- Stock 3.3.5a LootFrame.xml: four 253x84 rows, first BOTTOM to
    -- UIParent BOTTOM (0,60), later BOTTOM to the preceding row TOP (0,15).
    -- LootFrame.lua calls AlertFrame_FixAnchors on show and hide. That routine
    -- repositions dependent alerts, not the rolls themselves. Follow it with
    -- layout-only writes; never replace the native scripts or inspect roll IDs.
    function legacyLoot:CanMove(row)
        return row and not (row.IsForbidden and row:IsForbidden())
            and row.IsProtected and not row:IsProtected()
            and row.GetParent and row:GetParent() == UIParent
            and row.GetNumPoints and row.GetPoint and row.ClearAllPoints and row.SetPoint
            and row.IsShown and row.GetWidth and row.GetHeight and row.GetEffectiveScale
            and not (row.IsUserPlaced and row:IsUserPlaced())
            and not (row.CanChangeProtectedState and not row:CanChangeProtectedState())
            and not (row.IsAnchoringRestricted and row:IsAnchoringRestricted())
            and not (row.IsAnchoringSecret and row:IsAnchoringSecret())
    end

    -- Return dimensions and scale in the UIParent coordinate system.
    function legacyLoot:Dimensions(row)
        if not self:CanMove(row) then return end
        local scale, parentScale = row:GetEffectiveScale(), UIParent:GetEffectiveScale()
        local width, height = row:GetWidth(), row:GetHeight()
        if not OrdinaryNumber(scale) or scale <= 0
            or not OrdinaryNumber(parentScale) or parentScale <= 0
            or not OrdinaryNumber(width) or width <= 0
            or not OrdinaryNumber(height) or height <= 0 then return end
        return width, height, scale / parentScale
    end

    function legacyLoot:Read(row)
        local point = ReadPopupPoint(row)
        if point and point[2] == nil then point[2] = UIParent end
        return point
    end

    function legacyLoot:IsStock(point, index)
        local previous = index == 1 and UIParent or _G["GroupLootFrame" .. (index - 1)]
        return point and point[1] == "BOTTOM" and point[2] == previous
            and point[3] == (index == 1 and "BOTTOM" or "TOP")
            and math.abs(point[4]) <= 0.001
            and math.abs(point[5] - (index == 1 and 60 or 15)) <= 0.001
    end

    -- Verify the write. If ClearAllPoints succeeded but SetPoint was refused,
    -- restore the previous point only while no competing placement is present.
    function legacyLoot:Write(row, desired, before)
        if SamePopupPoint(before, desired) then return true end
        local ok, applied = pcall(function()
            row:ClearAllPoints()
            row:SetPoint(unpack(desired))
            return SamePopupPoint(self:Read(row), desired)
        end)
        if ok and applied then return true end
        pcall(function()
            if row:GetNumPoints() == 0 and before then row:SetPoint(unpack(before)) end
        end)
        return false
    end

    function legacyLoot:ReleaseAnchor(row)
        local state = self.owned[row]
        if not state then return end
        -- A protected row is retried later, never written during lockdown.
        if not self:CanMove(row) then return end
        local actual = self:Read(row)
        if not SamePopupPoint(actual, state.applied)
            or self:Write(row, state.original, actual) then self.owned[row] = nil end
    end

    function legacyLoot:Release()
        self.active, self.rowsMoved = false, 0
        for row in pairs(self.owned) do
            -- Keep failed cleanup retryable, without touching other rows.
            pcall(self.ReleaseAnchor, self, row)
        end
    end

    function legacyLoot:PositionAlert(frame, topRoll, nativeRoll)
        if not frame then return end
        if not topRoll then self:ReleaseAnchor(frame); return end
        if not self:CanMove(frame) then return end

        local actual = self:Read(frame)
        local state = self.owned[frame]
        local owned = state and SamePopupPoint(actual, state.applied)
        if not owned then self.owned[frame] = nil end

        local native = {"BOTTOM", nativeRoll, "TOP", 0, 10}
        if not owned and not SamePopupPoint(actual, native) then return end
        local desired = {"BOTTOM", topRoll, "TOP", 0, 10}
        if self:Write(frame, desired, actual) then
            self.owned[frame] = {original = native, applied = desired}
        end
    end

    function legacyLoot:PositionAlerts(topRoll, nativeRoll)
        local achievement = _G.AchievementAlertFrame1
        local dungeon = _G.DungeonCompletionAlertFrame1
        -- A later achievement can remain visible while its root is hidden.
        -- The dungeon alert follows the last visible achievement in that case.
        local function Shown(frame)
            local visibility = frame and LootVisibility(frame)
            return visibility == "visible" or visibility == "shown" or visibility == "parent-hidden"
        end
        local achievementShown = Shown(achievement) or Shown(_G.AchievementAlertFrame2)
        pcall(self.PositionAlert, self, achievement, achievementShown and topRoll, nativeRoll)
        pcall(self.PositionAlert, self, dungeon, Shown(dungeon) and not achievementShown and topRoll, nativeRoll)
    end

    function legacyLoot:Position(metrics)
        if not self:IsSelected() or not Offhand.db or not Offhand.db.enabled
            or not Offhand.db.seamRedirect then self:Release(); return false end
        metrics = metrics or (Offhand.Viewport and Offhand.Viewport.GetMetrics
            and Offhand.Viewport:GetMetrics())
        if not metrics or not metrics.isSpanned then self:Release(); return false end
        if not self.hooked then self:Release(); return false end
        local parentScale = UIParent:GetEffectiveScale()
        if not OrdinaryNumber(parentScale) or parentScale <= 0 then
            self:Release(); self.conflict = "legacy-parent-geometry"; return false
        end

        local centerX, centerY = GetGroupLootCenter(metrics)
        local direction = GetGroupLootStackDirection() == "DOWN" and -1 or 1
        local margin = 12 * (metrics.hudScale or 1)
        local minX, maxX = metrics.gameLeft + margin, metrics.gameRight - margin
        local minY, maxY = metrics.gameBottom + margin, metrics.gameTop - margin
        local placements, hidden = {}, {}
        local offset, previousHalfSlot = 0, nil
        -- Validate the entire static native chain, including hidden slots. An
        -- external mover may own a hidden first row that the others depend on.
        for index = 1, 4 do
            local row = _G["GroupLootFrame" .. index]
            local actual = self:CanMove(row) and self:Read(row)
            local state = row and self.owned[row]
            local owned = state and SamePopupPoint(actual, state.applied)
            if not actual or not (owned or self:IsStock(actual, index)) then
                self:Release()
                self.conflict = "legacy-custom-or-protected-row:" .. index
                return false
            end
            if state and not owned then self.owned[row] = nil end
            if row:IsShown() then
                local width, height, toUI = self:Dimensions(row)
                if not width then
                    self:Release()
                    self.conflict = "legacy-row-geometry:" .. index
                    return false
                end
                local halfWidth, halfHeight = width * toUI / 2, height * toUI / 2
                local halfSlot = halfHeight + 7.5 * toUI
                if previousHalfSlot then offset = offset + direction * (previousHalfSlot + halfSlot) end
                previousHalfSlot = halfSlot
                minX, maxX = math.max(minX, metrics.gameLeft + margin + halfWidth),
                    math.min(maxX, metrics.gameRight - margin - halfWidth)
                minY, maxY = math.max(minY, metrics.gameBottom + margin + halfHeight - offset),
                    math.min(maxY, metrics.gameTop - margin - halfHeight - offset)
                placements[#placements + 1] = {row = row, actual = actual,
                    offset = offset, fromUI = 1 / toUI, halfHeight = halfHeight}
            else
                hidden[#hidden + 1] = row
            end
        end
        -- Keep a too-small target's first roll reachable when the entire native
        -- stack cannot fit. No scaling or hiding of live roll frames.
        if minX <= maxX then centerX = math.max(minX, math.min(maxX, centerX)) end
        if minY <= maxY then
            centerY = math.max(minY, math.min(maxY, centerY))
        elseif #placements > 0 then
            local first = placements[1]
            local halfHeight = first.halfHeight
            centerY = math.max(metrics.gameBottom + halfHeight,
                math.min(metrics.gameTop - halfHeight, centerY))
        end
        for _, row in ipairs(hidden) do self:ReleaseAnchor(row) end
        local moved = 0
        for _, placement in ipairs(placements) do
            local row, factor = placement.row, placement.fromUI
            local desired = {"CENTER", UIParent, "BOTTOMLEFT",
                centerX * factor, (centerY + placement.offset) * factor}
            if not self:Write(row, desired, placement.actual) then
                self:Release()
                self.conflict = "legacy-anchor-rejected"
                return false
            end
            local original = self.owned[row] and self.owned[row].original or placement.actual
            self.owned[row] = {original = original, applied = desired}
            moved = moved + 1
        end
        -- Native Wrath picks the highest numbered roll as its alert anchor.
        -- In a downward stack the first placed roll is physically highest.
        local top = direction < 0 and moved > 1 and placements[1].row
        self:PositionAlerts(top, top and placements[moved].row)
        self.active, self.rowsMoved, self.conflict = true, moved, nil
        return true
    end

    function legacyLoot:Refresh(metrics)
        if self.positioning then return self.active end
        self.positioning = true
        local ok, placed = pcall(self.Position, self, metrics)
        self.positioning = false
        if not ok then self:Release(); self.conflict = "legacy-placement-error"; return false end
        return placed
    end

    function legacyLoot:Prepare()
        if not self:IsSelected() or not _G.GroupLootFrame1
            or type(_G.AlertFrame_FixAnchors) ~= "function" then
            self:Release(); self.hooked, self.conflict = false, nil; return false
        end
        if self.hooked and self.hookTarget == _G.AlertFrame_FixAnchors then return true end
        self.hooked = false
        if InCombatLockdown() or type(hooksecurefunc) ~= "function" then self:Release(); return false end
        local ok = pcall(hooksecurefunc, "AlertFrame_FixAnchors", function()
            -- The native rows are pre-created and unprotected on 3.3.5a.
            -- Recheck ownership and protection for every write, including combat.
            if self:IsSelected() then self:Refresh() end
        end)
        if ok then
            self.hooked = true
            self.hookTarget = _G.AlertFrame_FixAnchors
        else
            self:Release()
        end
        return self.hooked
    end

    local function PositionGroupLootMoverFrame(metrics)
        -- Layout, scale and native-alert refreshes may run repeatedly while the
        -- mouse is held. Re-anchoring here would fight StartMoving and make the
        -- preview jump back to its last saved point until mouse release.
        if not groupLootMoverFrame or groupLootMoverDragging then return false end
        metrics = metrics or (Offhand.Viewport and Offhand.Viewport.GetMetrics
            and Offhand.Viewport:GetMetrics() or nil)
        if not metrics or not metrics.isSpanned then return false end
        local x, y = GetGroupLootCenter(metrics, groupLootRowMover.container or _G.GroupLootContainer)
        if legacyLoot:IsSelected() then
            local width, height, scale = legacyLoot:Dimensions(_G.GroupLootFrame1)
            width, height = (width or 253) * (scale or 1), (height or 84) * (scale or 1)
            groupLootMoverFrame:SetSize(width, height)
            local margin = 12 * (metrics.hudScale or 1)
            local halfW, halfH = width / 2 + margin, height / 2 + margin
            if metrics.gameRight - metrics.gameLeft >= 2 * halfW then
                x = math.max(metrics.gameLeft + halfW, math.min(metrics.gameRight - halfW, x))
            end
            if metrics.gameTop - metrics.gameBottom >= 2 * halfH then
                y = math.max(metrics.gameBottom + halfH, math.min(metrics.gameTop - halfH, y))
            end
        end
        groupLootMoverFrame:ClearAllPoints()
        groupLootMoverFrame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
        return true
    end

    local function SaveGroupLootMoverPosition(frame)
        local metrics = Offhand.Viewport and Offhand.Viewport.GetMetrics
            and Offhand.Viewport:GetMetrics() or nil
        if not metrics or not metrics.isSpanned or not frame.GetCenter then return false end
        local centerX, centerY = frame:GetCenter()
        if not centerX or not centerY then return false end

        local halfWidth = ((frame.GetWidth and frame:GetWidth()) or 277) * 0.5
        local halfHeight = ((frame.GetHeight and frame:GetHeight()) or 67) * 0.5
        centerX = math.max(metrics.gameLeft + halfWidth,
            math.min(metrics.gameRight - halfWidth, centerX))
        centerY = math.max(metrics.gameBottom + halfHeight,
            math.min(metrics.gameTop - halfHeight, centerY))

        local width = math.max(metrics.gameRight - metrics.gameLeft, 1)
        local height = math.max(metrics.gameTop - metrics.gameBottom, 1)
        Offhand.db.groupLootPosition = {
            x = math.max(0, math.min(1, (centerX - metrics.gameLeft) / width)),
            y = math.max(0, math.min(1, (centerY - metrics.gameBottom) / height)),
        }
        PositionGroupLootMoverFrame(metrics)
        HUD:PositionMainhandTransientFrames(metrics)
        return true
    end

    local function EnsureGroupLootMoverFrame()
        if groupLootMoverFrame then return groupLootMoverFrame end
        if not CreateFrame or not UIParent or InCombatLockdown() then return nil end
        local template = not Offhand.isLegacyWrath and "BackdropTemplate" or nil
        groupLootMoverFrame = CreateFrame("Frame", "OffhandGroupLootMover", UIParent, template)
        if legacyLoot:IsSelected() then
            groupLootMoverFrame:SetSize(253, 84)
        else
            groupLootMoverFrame:SetSize(277, 67)
        end
        groupLootMoverFrame:SetFrameStrata("DIALOG")
        if groupLootMoverFrame.SetFrameLevel then groupLootMoverFrame:SetFrameLevel(900) end
        groupLootMoverFrame:SetMovable(true)
        groupLootMoverFrame:EnableMouse(true)
        groupLootMoverFrame:RegisterForDrag("LeftButton")
        if groupLootMoverFrame.SetBackdrop then
            groupLootMoverFrame:SetBackdrop({
                bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
                edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                tile = true, tileSize = 16, edgeSize = 12,
                insets = { left = 3, right = 3, top = 3, bottom = 3 },
            })
            groupLootMoverFrame:SetBackdropColor(0.05, 0.05, 0.05, 0.92)
            groupLootMoverFrame:SetBackdropBorderColor(1, 0.82, 0, 1)
        end

        local title = groupLootMoverFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("CENTER", groupLootMoverFrame, "CENTER", 0, 8)
        title:SetText((Offhand.L and Offhand.L["GROUP_LOOT_MOVER_TITLE"]) or "Group Loot Rolls")
        local instruction = groupLootMoverFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        instruction:SetPoint("TOP", title, "BOTTOM", 0, -3)
        instruction:SetText((Offhand.L and Offhand.L["GROUP_LOOT_MOVER_DRAG"]) or "Drag to move")

        groupLootMoverFrame:SetScript("OnDragStart", function(self)
            if InCombatLockdown() or not groupLootMoverRequested then return end
            groupLootMoverDragging = true
            self:StartMoving()
        end)
        groupLootMoverFrame:SetScript("OnDragStop", function(self)
            self:StopMovingOrSizing()
            groupLootMoverDragging = false
            if InCombatLockdown() then return end
            SaveGroupLootMoverPosition(self)
        end)
        if groupLootMoverFrame.RegisterEvent then
            groupLootMoverFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
            groupLootMoverFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
            groupLootMoverFrame:SetScript("OnEvent", function(self, event)
                if event == "PLAYER_REGEN_DISABLED" then
                    if groupLootMoverDragging then self:StopMovingOrSizing() end
                    groupLootMoverDragging = false
                    self:Hide()
                elseif groupLootMoverRequested then
                    PositionGroupLootMoverFrame()
                    self:Show()
                end
            end)
        end
        groupLootMoverFrame:Hide()
        return groupLootMoverFrame
    end

    function HUD:SetGroupLootMoverShown(shown)
        shown = shown == true
        if shown and InCombatLockdown() then return false, "combat" end
        if shown then
            PreloadGroupLootForSecurePositioning()
            self:PositionMainhandTransientFrames()
            local metrics = Offhand.Viewport and Offhand.Viewport.GetMetrics
                and Offhand.Viewport:GetMetrics() or nil
            if not metrics or not metrics.isSpanned then return false, "span" end
            local moverState = legacyLoot:IsSelected() and legacyLoot or groupLootRowMover
            if moverState.conflict then return false, "conflict" end
            if not moverState.hooked or not moverState.active then return false, "unavailable" end
            local mover = EnsureGroupLootMoverFrame()
            if not mover then return false, "unavailable" end
            groupLootMoverRequested = true
            PositionGroupLootMoverFrame(metrics)
            mover:Show()
            return true, "shown"
        end
        groupLootMoverRequested = false
        if groupLootMoverFrame then
            if groupLootMoverDragging then groupLootMoverFrame:StopMovingOrSizing() end
            groupLootMoverDragging = false
            groupLootMoverFrame:Hide()
        end
        return true, "hidden"
    end

    function HUD:ToggleGroupLootMover()
        return self:SetGroupLootMoverShown(not groupLootMoverRequested)
    end

    function HUD:ResetGroupLootPosition()
        if not Offhand.db or InCombatLockdown() then return false, "combat" end
        Offhand.db.groupLootPosition = {}
        local metrics = Offhand.Viewport and Offhand.Viewport.GetMetrics
            and Offhand.Viewport:GetMetrics() or nil
        if metrics and metrics.isSpanned then
            PreloadGroupLootForSecurePositioning()
            PositionGroupLootMoverFrame(metrics)
            self:PositionMainhandTransientFrames(metrics)
            local moverState = legacyLoot:IsSelected() and legacyLoot or groupLootRowMover
            if moverState.conflict then return false, "conflict" end
            if not moverState.hooked or not moverState.active then return false, "unavailable" end
        end
        return true
    end

    function HUD:SetGroupLootStackDirection(direction)
        if not Offhand.db then return false end
        Offhand.db.groupLootStackDirection = direction == "DOWN" and "DOWN" or "UP"
        if legacyLoot:IsSelected() then
            if legacyLoot:Prepare() then legacyLoot:Refresh() end
        elseif groupLootRowMover.active and groupLootRowMover.container then
            PositionGroupLootRows(groupLootRowMover.container)
        end
        return true
    end

    local function PositionSecureMainhandTransient(frame, spec, m)
        if spec.petBattleBounds then
            local state = secureTransientPoints[frame]
            local owned = state and not (frame.IsUserPlaced and frame:IsUserPlaced())
                and SameSecurePoints(frame, state.applied)
            if not owned and not IsNativePetBattleBounds(frame, m) then
                secureTransientOwned[frame] = nil
                petBattleConflict = "custom-anchor"
                return false
            end
            local original = CaptureSecurePoints(frame)
            -- Keep the two-point rectangle stable on the maintenance ticker.
            -- Clearing a size-derived root needlessly invalidates all children.
            if IsNativePetBattleBounds(frame, m, true) then
                RecordSecurePoints(frame, original)
                petBattleConflict = nil
                return true
            end
            if SecureScreenBounds(frame, m) then
                RecordSecurePoints(frame, original)
                petBattleConflict = nil
                return true
            end
            return false
        end
        if not IsStockSecureTransientAnchor(frame, spec) then
            if spec.groupLootRows then
                groupLootRowMover.active = false
                groupLootRowMover.conflict = "custom-anchor"
            end
            return false
        end
        local original = CaptureSecurePoints(frame)
        local px = spec.point:find("LEFT") and m.gameLeft or spec.point:find("RIGHT") and m.gameRight
            or (m.gameLeft + m.gameRight) / 2
        local py = spec.point:find("TOP") and m.gameTop or spec.point:find("BOTTOM") and m.gameBottom
            or (m.gameBottom + m.gameTop) / 2
        local physicalX = px + (spec.x or 0) * m.hudScale
        local physicalY = py + (spec.y or 0) * m.hudScale
        local factor = UIParent:GetEffectiveScale() / frame:GetEffectiveScale()
        local x = physicalX * factor
        local y = physicalY * factor
        if spec.groupLootRows then
            ConfigureGroupLootRowMover(frame, physicalX, physicalY)
            if groupLootMoverRequested then PositionGroupLootMoverFrame(m) end
        end
        if SameSecurePoints(frame, {{spec.point, UIParent, "BOTTOMLEFT", x, y}})
            or SecureScreenPoint(frame, spec.point, x, y) then
            RecordSecurePoints(frame, original)
            return true
        end
        return false
    end

    local actionStatusUpdating = false
    local actionStatusMethodHooks = setmetatable({}, { __mode = "k" })
    local temporaryPoints = setmetatable({}, { __mode = "k" })
    local timerBounds = setmetatable({}, { __mode = "k" })

    local function RestoreActionStatus(frame)
        if not frame or not frame._OffhandMainhandActionStatus
            or not CanPositionMainhandTransient(frame, { normalizeScale = true }) then
            return
        end
        local parent = (frame.GetParent and frame:GetParent()) or UIParent
        actionStatusUpdating = true
        pcall(function()
            frame:ClearAllPoints()
            if frame.SetAllPoints and parent then
                frame:SetAllPoints(parent)
            end
        end)
        actionStatusUpdating = false
        frame._OffhandMainhandActionStatus = nil
    end

    local function PositionActionStatus(frame, m)
        if actionStatusUpdating then return end
        local parent = frame.GetParent and frame:GetParent()
        if (parent and parent ~= UIParent) or frame.alternateParentFrame ~= nil then
            RestoreActionStatus(frame)
            return
        end
        local scale = frame.GetEffectiveScale and frame:GetEffectiveScale()
        local parentScale = UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()
        if not OrdinaryNumber(scale) or not OrdinaryNumber(parentScale)
            or scale <= 0 or parentScale <= 0 then
            return
        end
        local factor = parentScale / scale
        actionStatusUpdating = true
        local ok = pcall(Points, frame,
            {"BOTTOMLEFT", UIParent, "BOTTOMLEFT", m.gameLeft * factor, m.gameBottom * factor},
            {"TOPRIGHT", UIParent, "BOTTOMLEFT", m.gameRight * factor, m.gameTop * factor})
        actionStatusUpdating = false
        if ok then
            frame._OffhandMainhandActionStatus = true
        end
    end

    -- Only the reviewed Forever roots with native UIParent anchors. An
    -- empty alert stack still determines where the next alert appears.
    local foreverPointRoots = {
        ZoneTextFrame = true, SubZoneTextFrame = true, BossBanner = true,
        EventToastManagerFrame = true, AlertFrame = true, ReadyCheckFrame = true,
        RolePollPopup = true, LFGDungeonReadyPopup = true,
        CombatText = true, HousingControlsFrame = true,
    }

    local function UsesTemporaryPoint(spec)
        return spec.uiParentCenterOnly or (Offhand.isForever and foreverPointRoots[spec.name])
    end

    local function CanMoveTemporary(frame)
        return not (frame.IsUserPlaced and frame:IsUserPlaced())
            and not (frame.IsAnchoringRestricted and frame:IsAnchoringRestricted())
            and not (frame.IsAnchoringSecret and frame:IsAnchoringSecret())
    end

    local function IsNativePoint(current, spec)
        if not current or (current[2] and current[2] ~= UIParent) then return false end
        if spec.uiParentCenterOnly then
            return current[1] == "CENTER" and (not current[3] or current[3] == "CENTER")
        end
        -- StaticPopupSpecial_Show supplies the first popup's point. Leave
        -- any later member attached to its predecessor in the native stack.
        if spec.retailSpecialPopup then
            return SamePopupPoint(current, {"TOP", UIParent, "TOP", 0, -135})
        end
        return SamePopupPoint(current, {spec.point, UIParent, spec.point, spec.x, spec.y})
    end

    local function RestoreTemporaryPoint(spec)
        local frame = ResolveMainhandTransient(spec)
        local state = frame and temporaryPoints[frame]
        if not state then return end
        temporaryPoints[frame] = nil
        if CanPositionMainhandTransient(frame, spec) and CanMoveTemporary(frame)
            and SamePopupPoint(ReadPopupPoint(frame), state.applied) then
            Points(frame, state.original)
        end
    end

    local function PositionTemporaryPoint(frame, spec, m)
        if not frame.GetNumPoints or not frame.GetPoint or not frame.GetEffectiveScale then return end
        local state = temporaryPoints[frame]
        if not CanMoveTemporary(frame) then temporaryPoints[frame] = nil; return end
        local current = ReadPopupPoint(frame)
        local owned = state and SamePopupPoint(current, state.applied)
        if not owned and not IsNativePoint(current, spec) then
            temporaryPoints[frame] = nil
            return
        end
        local original = owned and state.original or current
        if spec.normalizeScale then NormalizeMainhandTransientScale(frame) end
        local scale, parentScale = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
        if not OrdinaryNumber(scale) or not OrdinaryNumber(parentScale)
            or scale <= 0 or parentScale <= 0 then
            return
        end
        local factor = parentScale / scale
        local px = (m.gameLeft + m.gameRight) / 2 + (spec.x or 0) * (m.hudScale or 1)
        local py = spec.point == "TOP" and m.gameTop or spec.point == "BOTTOM" and m.gameBottom
            or (m.gameBottom + m.gameTop) / 2
        py = py + (spec.y or 0) * (m.hudScale or 1)
        local desired = { spec.point, UIParent, "BOTTOMLEFT", px * factor, py * factor }
        Prepare(frame, m)
        Points(frame, desired)
        temporaryPoints[frame] = { original = original, applied = desired }
    end

    -- Forever can enumerate TOPRIGHT first even when written last. Compare
    -- both named corners without changing their native enumeration order.
    local function SameTimerBounds(actual, expected)
        if not expected or #actual ~= 2 then return false end
        local first, second = actual[1], actual[2]
        if first[1] ~= expected[1][1] then first, second = second, first end
        return SamePopupPoint(first, expected[1]) and SamePopupPoint(second, expected[2])
    end

    -- Forever's Timer.xml anchors the completion texture to UIParent, not
    -- its timer. The native glow follows the texture. Leave other movers'
    -- anchors alone, including a pre-existing anchor to TimerTracker itself.
    local nativeGoPoint = { "CENTER", UIParent, "CENTER", 0, 0 }
    local goOwners = setmetatable({}, { __mode = "k" })
    local function UpdateTimerTextures(frame, active)
        if type(frame.timerList) ~= "table" then return end
        local center = { "CENTER", frame, "CENTER", 0, 0 }
        for _, timer in pairs(frame.timerList) do
            local go = timer and timer.GoTexture
            if CanPositionMainhandTransient(go) and CanMoveTemporary(go) then
                local current = ReadPopupPoint(go)
                if not Offhand.isForever then
                    if active and not SamePopupPoint(current, center) then WriteCenteredRootPoint(go, center) end
                elseif active and SamePopupPoint(current, nativeGoPoint) then
                    if ReplaceCenteredRootPoint(go, current, center) then goOwners[go] = frame end
                elseif goOwners[go] == frame then
                    if not SamePopupPoint(current, center) then
                        goOwners[go] = nil
                    elseif not active and ReplaceCenteredRootPoint(go, current, nativeGoPoint) then
                        goOwners[go] = nil
                    end
                end
            end
        end
    end

    local function ReleaseTimerTracker(frame)
        local applied = frame and timerBounds[frame]
        if not applied then return end
        timerBounds[frame] = nil
        if not CanPositionMainhandTransient(frame) then return end
        if CanMoveTemporary(frame) and frame.SetAllPoints and SameTimerBounds(CaptureSecurePoints(frame), applied) then
            frame:ClearAllPoints()
            frame:SetAllPoints(frame.GetParent and frame:GetParent() or UIParent)
        end
        frame._OffhandMainhandTimerTracker = nil
        UpdateTimerTextures(frame, false)
    end

    -- TimerTracker is declared with setAllPoints="true". Require that
    -- fill or the rectangle we last applied before changing its bounds.
    local nativeTimerFill = {
        {"TOPLEFT", UIParent, "TOPLEFT", 0, 0},
        {"BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", 0, 0},
    }

    local function PositionTimerTracker(frame, m)
        local parent = frame.GetParent and frame:GetParent()
        if parent and parent ~= UIParent then
            -- Commentator mode reparents TimerTracker to WorldFrame. Restore native
            -- fill behavior if Offhand previously bounded it, then yield ownership.
            ReleaseTimerTracker(frame)
            return
        end

        if not CanMoveTemporary(frame) then ReleaseTimerTracker(frame); return end
        local actual = CaptureSecurePoints(frame)
        if Offhand.isForever and not SameTimerBounds(actual, timerBounds[frame])
            and not SameTimerBounds(actual, nativeTimerFill) then
            ReleaseTimerTracker(frame)
            return
        end
        Prepare(frame, m)
        NormalizeMainhandTransientScale(frame)
        local factor = UIParent:GetEffectiveScale() / frame:GetEffectiveScale()
        local desired = {
            {"BOTTOMLEFT", UIParent, "BOTTOMLEFT", m.gameLeft * factor, m.gameBottom * factor},
            {"TOPRIGHT", UIParent, "BOTTOMLEFT", m.gameRight * factor, m.gameTop * factor},
        }
        if not SameTimerBounds(actual, desired) then
            Points(frame, unpack(desired))
            actual = CaptureSecurePoints(frame)
            if not SameTimerBounds(actual, desired) then timerBounds[frame] = nil; return end
        end
        timerBounds[frame] = actual
        frame._OffhandMainhandTimerTracker = true

        UpdateTimerTextures(frame, true)
    end

    function HUD:PositionMainhandTransientFrames(m)
        if Offhand.Bridges and Offhand.Bridges.RefreshTransientFrames then
            Offhand.Bridges:RefreshTransientFrames("position")
        end
        self:PositionRetailOverrideBar(m)
        self:PositionPremadeGroupDialogs(m)
        self:PositionForeverCenteredRoots(m)
        self:PositionRetailNotifications(m)
        if InCombatLockdown() then
            if not self.mainhandTransientCombatPending and Offhand.RunOrQueueCombat then
                self.mainhandTransientCombatPending = true
                Offhand:RunOrQueueCombat(function()
                    HUD.mainhandTransientCombatPending = false
                    HUD:PositionMainhandTransientFrames()
                end)
            end
            return
        end
        m = m or Offhand.Viewport:GetMetrics()
        if not Offhand.db or not Offhand.db.enabled or not Offhand.db.seamRedirect
            or not m or not m.isSpanned then
            legacyLoot:Release()
            if groupLootMoverRequested then self:SetGroupLootMoverShown(false) end
            for _, spec in ipairs(mainhandTransientFrames) do
                if spec.secure then pcall(ReleaseSecureTransient, spec)
                elseif UsesTemporaryPoint(spec) then pcall(RestoreTemporaryPoint, spec) end
            end
            pcall(ReleaseTimerTracker, _G.TimerTracker)
            RestoreActionStatus(_G.ActionStatus)
            return
        end

        if legacyLoot:IsSelected() then
            local placed = legacyLoot:Prepare() and legacyLoot:Refresh(m)
            if groupLootMoverRequested then
                if placed then PositionGroupLootMoverFrame(m)
                else self:SetGroupLootMoverShown(false) end
            end
        elseif next(legacyLoot.owned) then
            legacyLoot:Release()
        end

        for _, spec in ipairs(mainhandTransientFrames) do
            local frame = ResolveMainhandTransient(spec)
            if not spec.specialPopup
                and not (Offhand.isRetail and (spec.retailSpecialPopup or spec.retailNotification))
                and CanPositionMainhandTransient(frame, spec) then
                pcall(function()
                    if spec.secure then
                        PositionSecureMainhandTransient(frame, spec, m)
                    elseif UsesTemporaryPoint(spec) then
                        PositionTemporaryPoint(frame, spec, m)
                    elseif spec.bounds then
                        PositionTimerTracker(frame, m)
                    else
                        Prepare(frame, m)
                        if spec.normalizeScale then NormalizeMainhandTransientScale(frame) end
                        if spec.actionStatusBounds then
                            PositionActionStatus(frame, m)
                        else
                            Anchor(frame, spec.point, m, spec.x, spec.y, true)
                        end
                    end
                end)
            end
        end

        -- Static popups are pooled and Blizzard may restore their stock CENTER
        -- point after OnShow. Reapplying the same desired point is a no-op, while a
        -- later native reset is repaired on the next layout/ticker pass.
        for i = 1, (Offhand.isRetail or Offhand.isForever) and 0 or 4 do
            local frame = _G["StaticPopup" .. i]
            if CanPositionMainhandTransient(frame) then
                pcall(function()
                    Prepare(frame, m)
                    NormalizeMainhandTransientScale(frame)
                    Anchor(frame, "CENTER", m, 0, (i - 1) * 120, true)
                end)
            end
        end
    end

    function HUD:HookMainhandTransientFrames()
        if combatTextActive then self:SetForeverCombatTextSpan(true) end
        if Offhand.Bridges and Offhand.Bridges.RefreshTransientFrames then
            Offhand.Bridges:RefreshTransientFrames("hook")
        end
        HookPremadeGroupPlacement()
        self:HookRetailNotifications()
        PreloadGroupLootForSecurePositioning()
        if Offhand.db and Offhand.db.enabled and Offhand.db.seamRedirect then legacyLoot:Prepare() end
        PreloadPetBattleForSecurePositioning()
        -- Housing controls and the full-screen House Editor are load-on-demand.
        -- Install the hook as soon as Blizzard creates either module so an already
        -- shown child (notably HouseEditorFrame.ModeBar) is positioned before the
        -- periodic recovery pass. ModeBar does not receive its own OnShow when its
        -- hidden top-level parent becomes visible, so waiting for that script alone
        -- leaves it centered on the complete spanned UIParent.
        if not self.mainhandTransientLoader and CreateFrame then
            local loader = CreateFrame("Frame")
            if loader and loader.RegisterEvent and loader.SetScript then
                self.mainhandTransientLoader = loader
                loader:RegisterEvent("ADDON_LOADED")
                if Offhand.isRetail then
                    for _, event in ipairs({ "UPDATE_OVERRIDE_ACTIONBAR", "UPDATE_VEHICLE_ACTIONBAR",
                        "UNIT_ENTERED_VEHICLE", "UNIT_EXITED_VEHICLE" }) do loader:RegisterEvent(event) end
                end
                loader:SetScript("OnEvent", function(_, event, addonName)
                    if (event == "UNIT_ENTERED_VEHICLE" or event == "UNIT_EXITED_VEHICLE")
                        and addonName ~= "player" then return end
                    if event == "ADDON_LOADED" and addonName ~= "Blizzard_HousingControls"
                        and addonName ~= "Blizzard_HouseEditor"
                        and addonName ~= "Blizzard_UIWidgets"
                        and addonName ~= "Blizzard_PVPMatch"
                        and addonName ~= "Blizzard_GroupLoot"
                        and addonName ~= "Blizzard_LootUI"
                        and addonName ~= "Blizzard_CombatText"
                        and addonName ~= "Blizzard_PetBattleUI"
                        and addonName ~= "Blizzard_GroupFinder"
                        and addonName ~= "Blizzard_StaticPopup"
                        and addonName ~= "Blizzard_OverrideActionBar"
                        and addonName ~= "Blizzard_ChallengesUI"
                        and addonName ~= "Blizzard_StaticPopup_Game"
                        and addonName ~= "Blizzard_ActionStatus" then return end
                    HUD:HookMainhandTransientFrames()
                    HUD:PositionMainhandTransientFrames()
                    if C_Timer and C_Timer.After then
                        C_Timer.After(0, function()
                            HUD:HookMainhandTransientFrames()
                            HUD:PositionMainhandTransientFrames()
                        end)
                    end
                end)
            end
        end

        for _, spec in ipairs(mainhandTransientFrames) do
            local frame = ResolveMainhandTransient(spec)
            -- Do not attach addon scripts to secret-sensitive widget/score trees.
            -- Their stock anchors are adopted before combat and repaired by the
            -- existing layout/ticker pass after combat.
            if not spec.secure and not spec.specialPopup
                and not (Offhand.isRetail and (spec.retailSpecialPopup or spec.retailNotification))
                and CanPositionMainhandTransient(frame, spec) then
                if not transientHooks[frame] and frame.HookScript then
                    transientHooks[frame] = true
                    frame:HookScript("OnShow", function()
                        HUD:PositionMainhandTransientFrames()
                        if C_Timer and C_Timer.After then
                            for _, delay in ipairs({0, 0.05, 0.2}) do
                                C_Timer.After(delay, function() HUD:PositionMainhandTransientFrames() end)
                            end
                        end
                    end)
                    if spec.hookEvent then
                        frame:HookScript("OnEvent", function()
                            HUD:PositionMainhandTransientFrames()
                            if C_Timer and C_Timer.After then
                                C_Timer.After(0, function() HUD:PositionMainhandTransientFrames() end)
                            end
                        end)
                    end
                end
                if spec.actionStatusBounds and hooksecurefunc then
                    local hooked = actionStatusMethodHooks[frame] or {}
                    actionStatusMethodHooks[frame] = hooked
                    for _, methodName in ipairs({"UpdateParent", "DisplayMessage"}) do
                        if type(frame[methodName]) == "function" and not hooked[methodName] then
                            hooked[methodName] = true
                            hooksecurefunc(frame, methodName, function()
                                if not actionStatusUpdating then
                                    HUD:PositionMainhandTransientFrames()
                                end
                            end)
                        end
                    end
                end
            end
        end
    end

    return {
        PositionForeverGameMenu = PositionForeverGameMenu,
        IsRetailChatSettlementActive = IsRetailChatSettlementActive,
    }
end

