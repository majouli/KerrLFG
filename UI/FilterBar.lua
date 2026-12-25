--[[
  FilterBar: result tabs, role reset, sorting and wrapped filter pills. Refresh returns the height used.
  On the groups tab the first pill is a switch "Without <own class>" (filters.without; lit when on, one click each
  way) - for class runs; the menu's filters that are on follow, each with × to clear.
]]
local _, ns = ...
local FilterBar = {}
ns.FilterBar = FilterBar

local Theme, W = ns.Theme, ns.Widgets
local ROW, PILLS = 36, 28
local SORTS = { "new", "near", "level" }

local function Refresh() ns.Window.Refresh() end

-- the sort menu: one row per order, the current one lit
local function SortMenu(bar)
    local L, s = ns.L, ns.db.filters
    local m = Theme.Box(UIParent, "bg", 0.98, "line")
    m:SetFrameStrata("DIALOG")
    m:EnableMouse(true)
    m:Hide()
    W.Popover(m)
    m.rows = {}
    for i, key in ipairs(SORTS) do
        local b = W.Button(m, "", "ghost", function()
            s.sort = key
            m:Hide()
            Refresh()
        end)
        b:SetSize(160, 28)
        b:SetPoint("TOPLEFT", 6, -6 - (i - 1) * 30)
        b.label:ClearAllPoints()
        b.label:SetPoint("LEFT", 12, 0)
        b.key = key
        if key == "near" then
            b:HookScript("OnEnter", function(self) W.Tip(self, L.sort_near, { L.nearHelp }) end)
            b:HookScript("OnLeave", function() GameTooltip:Hide() end)
        end
        m.rows[i] = b
    end
    m:SetSize(172, 12 + #SORTS * 30 - 2)
    function m:Sync()
        for _, b in ipairs(self.rows) do
            b:SetLabel(L["sort_" .. b.key])
            Theme.Color(b.label, (s.sort or "new") == b.key and "accentSoft" or "dim")
        end
    end
    function m:Toggle(anchor)
        if self:IsShown() then self:Hide() return end
        self:ClearAllPoints()
        self:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -6)
        self.anchor = anchor
        self:Sync()
        self:Show()
    end
    bar.sortMenu = m
    return m
end

local function Pill(parent)
    local p = W.Button(parent, "", "ghost", nil)
    p:SetHeight(22)
    p:HookScript("OnEnter", function(self) if self.tip then W.Tip(self, self.tip) end end)
    p:HookScript("OnLeave", function() GameTooltip:Hide() end)
    p:SetScript("OnClick", function(self)
        if self.clear then self.clear() end
        Refresh()
    end)
    return p
end

function FilterBar.New(win)
    local L, db = ns.L, ns.db
    local bar = CreateFrame("Frame", nil, win)
    bar:SetHeight(ROW)
    bar.tabs = W.Tabs(bar, { "groups", "players" }, function(key)
        local g, p = ns.Filter.Count(ns.Search.Entries(), ns.Window.Filters())
        local n = key == "groups" and g or p
        return key == "groups" and L.tabGroups or L.tabPlayers, n
    end, function(key)
        db.filters.tab = key
        Refresh()
    end)
    bar.tabs:SetPoint("LEFT", 0, 0)
    bar.all = W.Button(bar, "", "ghost", function()
        wipe(db.filters.roles)
        Refresh()
    end)
    ns.Text(function()
        bar.all:SetLabel(L.allRoles)
        bar.all:SetSize(bar.all.label:GetStringWidth() + 20, 26)
    end)
    bar.all:SetPoint("LEFT", bar.tabs, "RIGHT", 12, 0)
    bar.sort = W.Button(bar, "", "ghost", function(self) (bar.sortMenu or SortMenu(bar)):Toggle(self) end)
    bar.sort:HookScript("OnEnter", function(self)
        if db.filters.sort == "near" then W.Tip(self, L.sort_near, { L.nearHelp }) end
    end)
    bar.sort:HookScript("OnLeave", function() GameTooltip:Hide() end)
    bar.sort:SetHeight(30)
    bar.sort:SetPoint("RIGHT", 0, 0)
    bar.filter = W.Button(bar, "", "ghost", function(self) ns.FilterMenu.Toggle(self) end)
    bar.filter:SetHeight(30)
    bar.filter:SetPoint("RIGHT", bar.sort, "LEFT", -8, 0)

    bar.pills = CreateFrame("Frame", nil, win)
    bar.pills:SetHeight(22)
    bar.pills:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -4)
    bar.pills:SetPoint("RIGHT", bar, "RIGHT", 0, 0)
    bar.pills.items = {}
    bar.reset = W.Button(bar.pills, "", "ghost", function()
        ns.FilterMenu.Reset()
        if win.search then win.search.edit:SetText("") end
        Refresh()
    end)
    bar.reset:SetHeight(22)
    ns.Text(function() bar.reset:SetLabel(L.resetAll) end)  -- its width: on every refresh
    bar.reset:SetPoint("RIGHT", 0, 0)

    function bar:Refresh(maxHeight)
        local s = db.filters
        self.tabs:SetLabels()
        self.tabs:Select(s.tab)
        local order = L["sort_" .. (s.sort or "new")]
        self.sort:SetLabel(L.sortBy:format(order))
        self.sort:SetWidth(self.sort.label:GetStringWidth() + 24)
        local n = ns.FilterMenu.Count()
        self.filter:SetLabel(n > 0 and (L.filter .. "  " .. Theme.Hex("accentSoft") .. n .. "|r") or L.filter)
        self.filter:SetWidth(self.filter.label:GetStringWidth() + 28)
        local room = win:GetWidth() - 32 - self.tabs:GetWidth() - self.filter:GetWidth() - 8
        if self.sort:GetWidth() + 12 > room then
            self.sort:SetLabel(order)
            self.sort:SetWidth(self.sort.label:GetStringWidth() + 24)
        end
        self.all:SetShown(next(s.roles) ~= nil and self.sort:GetWidth() + self.all:GetWidth() + 24 <= room)
        if self.sortMenu and self.sortMenu:IsShown() then self.sortMenu:Sync() end
        ns.FilterMenu.Sync()
        -- the menu's filters that are on, each a pill with x
        local items = {}
        local _, mine = UnitClass("player")
        if s.tab == "groups" and mine then
            local atlas = Theme.ClassAtlas(mine)
            items[#items + 1] = { text = "|A:" .. atlas .. ":14:14|a " .. L.without:format(ns.Data.ClassName(mine)),
                                  switch = true, on = s.without == true,
                                  clear = function() s.without = not s.without or nil end }
        end
        for _, file in ipairs(ns.Data.CLASSES) do
            if s.classes[file] then
                items[#items + 1] = { text = ns.Data.ClassName(file), rgb = { ns.Data.ClassColor(file) },
                                      clear = function() s.classes[file] = nil end }
            end
        end
        if s.minLevel or s.maxLevel then
            items[#items + 1] = { text = L.levelRange .. " " .. (s.minLevel or 1) .. "-" .. (s.maxLevel or 60),
                                  clear = function() s.minLevel, s.maxLevel = nil, nil end }
        end
        if s.newOnly then items[#items + 1] = { text = L.newOnly, clear = function() s.newOnly = false end } end
        self.reset:SetWidth(self.reset.label:GetStringWidth() + 20)
        room = win:GetWidth() - 32 - self.reset:GetWidth() - 10
        local x, y = 0, 0
        for i = 1, math.max(#items, #self.pills.items) do
            local item, p = items[i], self.pills.items[i]
            if item then
                p = p or Pill(self.pills)
                self.pills.items[i] = p
                p:SetLabel(item.switch and item.text or (item.text .. "   " .. Theme.Hex("muted") .. "×|r"))
                p:SetKind(item.switch and item.on and "primary" or "ghost")
                p.tip = item.switch and L.withoutTip:format(ns.Data.ClassName(mine)) or nil
                if item.rgb then p.label:SetTextColor(item.rgb[1], item.rgb[2], item.rgb[3])
                elseif item.switch then p:Restyle()  -- the style's own text colour (lit or not)
                else Theme.Color(p.label, "dim") end
                p:SetWidth(p.label:GetStringWidth() + 20)
                p.clear = item.clear
                p:ClearAllPoints()
                if x > 0 and x + p:GetWidth() > room then x, y = 0, y + PILLS end
                p:SetPoint("TOPLEFT", x, -y)
                p:Show()
                x = x + p:GetWidth() + 6
            elseif p then
                p:Hide()
            end
        end
        if maxHeight and ROW + PILLS + y > maxHeight then
            self.pills:Hide()
            return ROW
        end
        self.pills:SetHeight(y + 22)
        self.pills:SetShown(#items > 0)
        return #items > 0 and (ROW + PILLS + y) or ROW
    end
    return bar
end
