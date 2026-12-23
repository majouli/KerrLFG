--[[ Stable: hold list order during mouse interaction.
  Guard(button, target) wraps the final click handler. Order(list, items, key) returns the visible rows.
  Watch(list, changed) requests a refresh when queued changes can appear. Current(list, key) rejects stale rows.
]]
local _, ns = ...
local Stable = {}
ns.Stable = Stable

local function Held()
    return IsMouseButtonDown and (IsMouseButtonDown("LeftButton") or IsMouseButtonDown("RightButton"))
end

function Stable.Guard(button, target)
    local click = button:GetScript("OnClick")
    local down, pressed
    button:HookScript("OnMouseDown", function()
        down, pressed = {}, target()
    end)
    local function Release()
        if not down then return end
        local token = down
        -- The client may deliver OnMouseUp before OnClick in the same frame.
        C_Timer.After(0, function()
            if token == down then down, pressed = nil, nil end
        end)
    end
    button:HookScript("OnMouseUp", Release)
    button:HookScript("OnHide", function()
        if not Held() then Release() end
    end)
    button:SetScript("OnClick", function(self, ...)
        local now = target()
        local valid = now and (not down or now == pressed)
        down, pressed = nil, nil
        if valid then click(self, ...) end
    end)
end

function Stable.Key(e)
    if e then return e.key .. "/" .. e.leader .. "/" .. (e.solo and "p" or "g") .. "/" .. (e.activityID or "") end
end

function Stable.Watch(list, changed)
    local elapsed, idle = 0, 0
    local x, y
    list:HookScript("OnUpdate", function(self, dt)
        if not self.queued then elapsed, idle = 0, 0 return end
        elapsed = elapsed + dt
        if elapsed < 0.08 then return end
        local cx, cy = GetCursorPosition()
        if Held() or cx ~= x or cy ~= y then idle = 0 else idle = idle + elapsed end
        x, y, elapsed = cx, cy, 0
        if not self:IsMouseOver() or idle >= 1.5 then
            self.order, idle = nil, 0
            changed()
        end
    end)
end

function Stable.Order(list, items, key)
    local old = list.order
    list.queued, list.live = nil, nil
    if old and #old > 0 and list:IsVisible() and list:IsMouseOver() then
        local live, changed, added = {}, #old ~= #items, 0
        for i, item in ipairs(items) do
            local k = key(item)
            live[k] = true
            if not old[i] or key(old[i]) ~= k then changed = true end
        end
        if changed then
            local had = {}
            for _, item in ipairs(old) do had[key(item)] = true end
            for k in pairs(live) do if not had[k] then added = added + 1 end end
            list.queued, list.live = added, live
            return old
        end
    end
    list.order = items
    return items
end

function Stable.Current(list, k)
    return k and (not list.live or list.live[k]) and k or nil
end
