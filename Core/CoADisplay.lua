local _, Offhand = ...

-- Loading screens can charge a timer for several seconds in a single frame.
-- Wait for the native scale write following graphics initialization.
local function settleHUD(addon, layout)
    local deadline = GetTime() + 2
    local function finish()
        if addon._loggingOut or not addon.db.enabled or addon.Viewport.observedWrathTopology ~= layout then return end
        if GetTime() < deadline then
            C_Timer.After(0.25, finish)
            return
        end
        addon:ApplyFullLayout()
    end
    C_Timer.After(2, finish)
end

function Offhand:ApplyCoADisplay(mode, width, height)
    if not self.db or not OffhandDB or self._loggingOut or InCombatLockdown()
        or type(RestartGx) ~= "function" then return end
    local current = GetCVar("gxResolution")
    local w, h = tostring(current):match("^(%d+)[xX](%d+)$")
    w, h = tonumber(w), tonumber(h)
    if not w or not h or w < 1 or h < 1 then return end

    local state = OffhandDB.coaDisplayResolution
    if type(state) ~= "table" then state = nil end
    local target
    if mode == "restored" then
        if not state then return end
        if current ~= state.applied then
            -- Already restored, or the player chose a new resolution.
            OffhandDB.coaDisplayResolution = nil
            return
        end
        target = state.original
    elseif mode == "spanned" then
        if not self.db.enabled then return end
        if math.abs(w / h - width / height) < 0.001 then
            if state and state.applied == current and self.Viewport.observedWrathTopology then
                settleHUD(self, self.Viewport.observedWrathTopology)
            end
            return
        end
        target = string.format("%dx%d", width, height)
    else
        return
    end
    if type(target) ~= "string" or not target:match("^%d+[xX]%d+$") or target == current then return end
    local token = _G.OffhandCoAWindow.token
    if state and state.attempt == token and state.target == target then return end
    if mode == "spanned" then
        if not state or state.applied ~= current then state = {original = current} end
        state.applied = target
        OffhandDB.coaDisplayResolution = state
    end
    state.attempt, state.target = token, target
    -- Do this during ADDON_LOADED. CoA initializes its canvas before login
    -- and Companion follows the replacement game window.
    if pcall(SetCVar, "gxResolution", target) and not pcall(RestartGx) then
        pcall(SetCVar, "gxResolution", current)
    end
end
