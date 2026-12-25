--[[
  InboxView: the whisper conversations as a list (PersonRow) - newest or oldest first, filtered by class and role
  (icon toggles; none on = all; a person whose class or roles are unknown is left out while that filter is on).
  The list scrolls by the wheel and keeps its place: while scrolled down, a new whisper never moves the rows in view
  (the first row in view stays the first). A thin bar on the right shows where the view is.
  InboxView.New(parent) -> view (view:Refresh(); view:Top());  InboxView.Pick(people, filter) -> the people shown
  filter: { order = "new" | "old", classes = { [file] = true }, roles = { [role] = true } }
]]
local _, ns = ...
local InboxView = {}
ns.InboxView = InboxView

local Theme, W = ns.Theme, ns.Widgets
local GAP, ICON = 4, 24

local function Any(set) return set ~= nil and next(set) ~= nil end

local function Matches(p, query)
    if query == "" then return true end
    local lower = strlower or string.lower
    if lower(p.name):find(query, 1, true) then return true end
    for _, line in ipairs(p.lines or {}) do
        if lower(line.text):find(query, 1, true) then return true end
    end
    return false
end

function InboxView.Pick(people, f, text)
    local query = (strlower or string.lower)(strtrim(text or ""))
    local out = {}
    for _, p in ipairs(people) do
        local ok = Matches(p, query)
        if ok and (Any(f.classes) or Any(f.roles)) then
            local k = ns.PersonRow.Known(p)
            if Any(f.classes) and not (k.class and f.classes[k.class]) then ok = false end
            if ok and Any(f.roles) then
                local hit = false
                for r in pairs(f.roles) do if k.roles[r] then hit = true end end
                ok = hit
            end
        end
        if ok then out[#out + 1] = p end
    end
    if f.order == "old" then
        local rev = {}
        for i = #out, 1, -1 do rev[#rev + 1] = out[i] end
        out = rev
    end
    return out
end

local function Filter()
    local db = ns.db
    db.inboxFilter = db.inboxFilter or {}
    local f = db.inboxFilter
    f.order, f.classes, f.roles = f.order or "new", f.classes or {}, f.roles or {}
    return f
end

-- an icon toggle: lit when on, grey when off
local function Toggle(parent, atlas, tip, get, set)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(ICON + 4, ICON + 4)
    Theme.Skin(b, "surface", 1, "line")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(ICON - 4, ICON - 4)
    b.icon:SetPoint("CENTER")
    b.icon:SetAtlas(atlas)
    function b:Sync()
        local on = get()
        Theme.Paint(self.bg, on and "accentDim" or (self.hovered and "hover" or "surface"), 1)
        Theme.Border(self, on and "accent" or "line")
        self.icon:SetDesaturated(not on and not self.hovered)
        self.icon:SetAlpha((on or self.hovered) and 1 or 0.55)
    end
    b:SetScript("OnClick", function(self) set(not get()) self:Sync() end)
    b:SetScript("OnEnter", function(self) self.hovered = true self:Sync() W.Tip(self, type(tip) == "function" and tip() or tip) end)
    b:SetScript("OnLeave", function(self) self.hovered = false self:Sync() GameTooltip:Hide() end)
    b:Sync()
    return b
end

function InboxView.New(parent)
    local L = ns.L
    local v = CreateFrame("Frame", nil, parent)
    v:EnableMouseWheel(true)
    v.offset = 0
    v.toggles = {}
    function v:ResetList()
        self.snapshot = nil
        self:Top()
    end
    local function Changed()
        if not v.list then return end
        v:ResetList()
        v:Refresh()
    end
    v.back = W.Button(v, "", "ghost", Changed, true)
    ns.Text(function() v.back:SetLabel(L.unreadBack) end)
    v.back:SetPoint("TOPLEFT")
    v.back:SetHeight(30)
    v.back.label:ClearAllPoints()
    v.back.label:SetPoint("LEFT", 8, 0)
    v.back.label:SetPoint("RIGHT", -8, 0)
    v.options = CreateFrame("Frame", nil, v)
    v.options:SetPoint("TOPLEFT", 0, -38)
    v.options:SetPoint("TOPRIGHT", 0, -38)
    v.options:SetHeight(108)
    v.options:Hide()
    v.filter = W.Button(v, "", "ghost", function()
        v.options:SetShown(not v.options:IsShown())
        v:Refresh()
    end)
    v.filter:SetHeight(30)
    v.clear = W.Button(v, "", "ghost", function()
        ns.Inbox.Clear()
        GameTooltip:Hide()
        ns.Window.Refresh()
    end, true)
    ns.Text(function()
        v.clear:SetLabel(L.inboxClear)
        v.clear:SetSize(v.clear.label:GetStringWidth() + 16, 30)
    end)
    v.clear:SetPoint("TOPRIGHT")
    v.back:SetPoint("RIGHT", v.clear, "LEFT", -6, 0)
    v.clear:HookScript("OnEnter", function(self) W.Tip(self, L.clearAllChats) end)
    v.clear:HookScript("OnLeave", function() GameTooltip:Hide() end)
    v.filter:SetPoint("RIGHT", v.clear, "LEFT", -6, 0)
    v.search = W.Input(v, "", function(text)
        v.query = text
        Changed()
    end)
    ns.Text(function() v.search:SetHint(L.chatSearch) end)
    v.search:SetPoint("TOPLEFT")
    v.search:SetPoint("RIGHT", v.filter, "LEFT", -6, 0)
    v.order = W.Segments(v.options, { "new", "old" }, function(key) return L["order_" .. key] end, function(key)
        Filter().order = key
        Changed()
    end)
    v.order:SetPoint("TOPLEFT", 0, 0)
    ns.OnLocale(function() v.order:SetLabels() end)
    local function Icons(keys, field, y, step)
        for i, key in ipairs(keys) do
            local role = field == "roles"
            local b = Toggle(v.options, role and Theme.ROLE_ATLAS[key] or Theme.ClassAtlas(key),
                role and function() return L["role_" .. key] end or ns.Data.ClassName(key),
                function() return Filter()[field][key] == true end,
                function(on) Filter()[field][key] = on or nil Changed() end)
            if role then b:SetPoint("TOPRIGHT", -(#keys - i) * step, -1)
            else b:SetPoint("TOPLEFT", (i - 1) * step, y) end
            v.toggles[#v.toggles + 1] = b
        end
    end
    Icons({ "tank", "healer", "dps" }, "roles", 0, 32)
    Icons(ns.Data.CLASSES, "classes", -38, 36)
    local reset = W.Button(v.options, "", "quiet", function()
        local f = Filter()
        wipe(f.roles)
        wipe(f.classes)
        v.search.edit:SetText("")
        Changed()
    end)
    reset:SetPoint("TOPLEFT", 0, -73)
    ns.Text(function()
        reset:SetLabel(L.resetFilters)
        reset:SetWidth(reset.label:GetStringWidth() + 16)
    end)
    v.list = CreateFrame("Frame", nil, v)
    v.list:SetPoint("BOTTOMRIGHT", -8, 0)
    v.bar = v:CreateTexture(nil, "ARTWORK")
    v.bar:SetWidth(3)
    Theme.Paint(v.bar, "accent", 0.6)
    v.empty = Theme.Text(v.list, 12, "muted")
    v.empty:SetPoint("TOPLEFT", 4, -8)
    v.empty:SetPoint("RIGHT", -4, 0)
    v.empty:SetWordWrap(true)
    v.rows = {}
    v:SetScript("OnMouseWheel", function(self, d)
        self.offset = math.max(0, self.offset - d)
        self.anchor = nil
        self:Refresh()
    end)
    v:SetScript("OnSizeChanged", function(self) self:Refresh() end)

    ns.Stable.Watch(v.list, function() v:Refresh() end)
    function v:Top() self.offset, self.anchor, self.list.order = 0, nil, nil end

    function v:Unread()
        self.snapshot = {}
        for _, p in ipairs(ns.Inbox.List()) do if p.unread then self.snapshot[p] = true end end
        self.search.edit:ClearFocus()
        self:Top()
    end
    function v:Matches(name)
        local p = ns.Inbox.Get(name)
        if self.snapshot then return p and self.snapshot[p] end
        if not p then return not Any(Filter().roles) and not Any(Filter().classes) and (self.query or "") == "" end
        return #InboxView.Pick({ p }, Filter(), self.query) == 1
    end

    function v:Refresh()
        local f = Filter()
        self.order:Select(f.order)
        for _, b in ipairs(self.toggles) do b:Sync() end
        local all = ns.Inbox.List()
        self.clear:SetEnabled(#all > 0)
        local people = {}
        if self.snapshot then
            for _, p in ipairs(all) do if self.snapshot[p] then people[#people + 1] = p end end
            if #people == 0 then self.snapshot = nil self:Top() end
        end
        if not self.snapshot then people = InboxView.Pick(all, f, self.query) end
        self.back:SetShown(self.snapshot ~= nil)
        self.search:SetShown(not self.snapshot)
        self.filter:SetShown(not self.snapshot)
        if self.snapshot then self.options:Hide() end
        if #all == 0 then self:Top() end
        people = ns.Stable.Order(self.list, people, function(p) return p end)
        local count = 0
        for _ in pairs(f.classes) do count = count + 1 end
        for _ in pairs(f.roles) do count = count + 1 end
        self.filter:SetLabel(L.filter .. (count > 0 and ("  " .. count) or ""))
        self.filter:SetWidth(self.filter.label:GetStringWidth() + 22)
        self.filter:SetKind(self.options:IsShown() and "primary" or "ghost")
        self.list:SetPoint("TOPLEFT", 0, self.options:IsShown() and -146 or -38)
        self.shown = {}   -- the rows in view: only those count as read
        local H = ns.PersonRow.H
        local n = math.max(1, math.floor(((self.list:GetHeight() or 400) + GAP) / (H + GAP)))
        -- keep the first row in view where it is while scrolled down
        if self.anchor and self.offset > 0 then
            for i, p in ipairs(people) do if p == self.anchor then self.offset = i - 1 break end end
        end
        self.offset = math.min(self.offset, math.max(0, #people - n))
        self.anchor = self.offset > 0 and people[self.offset + 1] or nil
        for i = 1, math.max(n, #self.rows) do
            local p = i <= n and people[self.offset + i]
            if p and not ns.Stable.Current(self.list, p) then p = false end
            local row = self.rows[i]
            if p then
                if not row then
                    row = ns.PersonRow.New(self.list)
                    self.rows[i] = row
                    row:SetPoint("TOPLEFT", 0, -(i - 1) * (H + GAP))
                    row:SetPoint("RIGHT", 0, 0)
                end
                row:Fill(p)
                row:Show()
                self.shown[#self.shown + 1] = p
            elseif row then
                row.person = nil
                row:Hide()
            end
        end
        local h = self.list:GetHeight() or 0
        if #people > n and h > 0 then
            self.bar:ClearAllPoints()
            self.bar:SetPoint("TOPRIGHT", self.list, "TOPRIGHT", 6, -h * self.offset / #people)
            self.bar:SetHeight(math.max(16, h * n / #people))
            self.bar:Show()
        else
            self.bar:Hide()
        end
        self.empty:SetText(#all == 0 and L.inboxEmpty or L.inboxFiltered)
        self.empty:SetShown(#people == 0)
        if self:IsVisible() then
            ns.Inbox.Read(self.shown)
            ns.Window.Badge()
        end
        return #people, #all
    end
    return v
end
