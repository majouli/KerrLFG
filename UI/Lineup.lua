--[[ Lineup: target composition and role filters above the results. The read-only summary counts occupied seats. ]]
local _, ns = ...
local Lineup = {}
ns.Lineup = Lineup

local Theme = ns.Theme
local ICON, GAP = 16, 3
local ROLES = { "tank", "healer", "dps" }
local TONE = { tank = "info", healer = "good", dps = "warn" }

-- the suggested classes still open in a role: the suggestion less the classes already there
function Lineup.Open(role, want, have)
    local okF, faction = pcall(UnitFactionGroup, "player")
    local rec = ns.Data.Suggest(role, want, okF and faction or nil)
    for _, m in ipairs(have) do
        local hit
        for i, c in ipairs(rec) do if c == m.class then hit = i break end end
        if #rec > 0 then table.remove(rec, hit or #rec) end
    end
    return rec
end

function Lineup.Count(members, me)
    local by = { tank = {}, healer = {}, dps = {}, none = {} }
    local includeMe = #members == 0
    for _, m in ipairs(members) do
        if m.me and not m.role and me and me.role then
            includeMe = true
        else
            table.insert(by[m.role or "none"], m)
        end
    end
    if includeMe and me and me.role then
        table.insert(by[me.role], 1, { name = me.name, class = me.class, role = me.role,
                                      me = true, guessed = me.guessed or me.variant })
    end
    return by
end

function Lineup.Confirmed(members)
    local count = 0
    for _, m in ipairs(members) do if not m.guessed then count = count + 1 end end
    return count
end

local function Hex(class)
    local r, g, b = ns.Data.ClassColor(class)
    return ("|cff%02x%02x%02x"):format(math.floor(r * 255), math.floor(g * 255), math.floor(b * 255))
end

local function Column(bar, r)
    local b = CreateFrame("Button", nil, bar)
    Theme.Skin(b, "surface", 1, false)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(24, 24)
    b.icon:SetPoint("LEFT", 10, 0)
    b.icon:SetAtlas(Theme.ROLE_ATLAS[r])
    b.label = Theme.Text(b, 12, TONE[r])
    b.label:SetPoint("TOPLEFT", 40, -7)
    ns.Text(function() b.label:SetText(ns.L["role_" .. r]) end)
    b.count = Theme.Text(b, 12, "text")
    b.count:SetPoint("TOPRIGHT", -10, -7)
    b.label:SetPoint("RIGHT", b.count, "LEFT", -3, 0)
    b.detail = Theme.Text(b, 10, "dim")
    b.detail:SetPoint("BOTTOMLEFT", 40, 6)
    b.detail:SetPoint("RIGHT", -5, 0)
    b.slots = {}
    b.line = b:CreateTexture(nil, "ARTWORK")
    b.line:SetPoint("BOTTOMLEFT")
    b.line:SetPoint("BOTTOMRIGHT")
    b.line:SetHeight(2)
    Theme.Paint(b.line, "accent")
    function b:Paint()
        local picked = ns.db.filters.roles[r]
        Theme.Paint(self.bg, picked and "accentDim" or (self.hovered and "hover" or "surface"))
        Theme.Color(self.label, picked and "text" or TONE[r])
        self.line:SetShown(picked == true)
    end
    b:SetScript("OnEnter", function(self)
        self.hovered = true
        self:Paint()
        local L, f = ns.L, ns.db.filters
        local tip = L[(f.tab == "players" and "tipOffers_" or "tipNeeds_") .. r]
        local lines = { L.lineupGuessed }
        for _, m in ipairs(self.members or {}) do
            lines[#lines + 1] = Hex(m.class) .. m.name .. "|r" .. (m.guessed and "*" or "")
        end
        ns.Widgets.Tip(self, tip, lines)
    end)
    b:SetScript("OnLeave", function(self) self.hovered = nil self:Paint() GameTooltip:Hide() end)
    b:SetScript("OnClick", function()
        local roles = ns.db.filters.roles
        roles[r] = not roles[r] or nil
        if roles.tank and roles.healer and roles.dps then wipe(roles) end
        local win = bar:GetParent()
        win.list.offset, win.list.order = 0, nil
        ns.Window.Refresh()
        ns.Search.Touch()
    end)
    function b:Fill(have, want, room, plan)
        self.detail:SetShown(plan ~= nil)
        if plan then self.detail:SetText(ns.L.candidateCount:format(plan.listed[r], plan.chats[r])) end
        self.members = have
        self:Paint()
        local confirmed = Lineup.Confirmed(have)
        self.count:SetText(confirmed .. "/" .. want .. (#have > confirmed and (" +" .. (#have - confirmed) .. "*") or ""))
        Theme.Color(self.count, confirmed >= want and "good" or "text")
        local n = math.max(#have, want)
        local compact = n * (ICON + GAP) > room
        local size = compact and math.max(1, math.floor(room / n) - 1) or ICON
        for i = 1, math.max(n, #self.slots) do
            local slot = self.slots[i]
            if i <= n then
                local m = have[i]
                if not slot then
                    slot = { icon = self:CreateTexture(nil, "ARTWORK"), plus = Theme.Text(self, 15, TONE[r]) }
                    slot.plus:SetPoint("CENTER", slot.icon, "CENTER", 0, 0)
                    slot.plus:SetText("+")
                    self.slots[i] = slot
                end
                local icon = slot.icon
                local atlas = m and Theme.ClassAtlas(m.class)
                icon:ClearAllPoints()
                icon:SetPoint("LEFT", 40 + (i - 1) * (size + (compact and 1 or GAP)), plan and -1 or -9)
                icon:SetSize(size, compact and 5 or ICON)
                if compact or not atlas then
                    local c = Theme.C[TONE[r]]
                    icon:SetColorTexture(c[1], c[2], c[3], 1)
                else
                    icon:SetAtlas(atlas)
                end
                icon:SetAlpha(m and (m.online == false and 0.4 or m.guessed and 0.6 or 1) or (compact and 0.28 or 0.15))
                icon:Show()
                slot.plus:SetShown(not compact and not m)
                Theme.Color(slot.plus, ns.db.filters.roles[r] and "text" or TONE[r])
            elseif slot then
                slot.icon:Hide()
                slot.plus:Hide()
            end
        end
    end
    return b
end

local function Summary(bar)
    local header = CreateFrame("Frame", nil, bar)
    header:SetPoint("TOPLEFT")
    header.bg = header:CreateTexture(nil, "BACKGROUND")
    header.bg:SetAllPoints()
    Theme.Paint(header.bg, "surface", 0.55)
    header.title = Theme.Text(header, 12, "text")
    header.title:SetPoint("TOPLEFT", 12, -7)
    header.count = Theme.Text(header, 12, "accentSoft")
    header.count:SetPoint("TOPRIGHT", -12, -7)
    header.detail = Theme.Text(header, 10, "dim")
    header.detail:SetPoint("BOTTOMLEFT", 12, 6)
    header.unknown = Theme.Text(header, 10, "warn")
    header.unknown:SetPoint("BOTTOMRIGHT", -12, 6)
    header.track = header:CreateTexture(nil, "BORDER")
    header.track:SetPoint("LEFT", 12, 0)
    header.track:SetPoint("RIGHT", -12, 0)
    header.track:SetHeight(3)
    Theme.Paint(header.track, "line")
    header.fill = header:CreateTexture(nil, "ARTWORK")
    header.fill:SetPoint("LEFT", header.track, "LEFT")
    header.fill:SetHeight(3)
    header:SetScript("OnEnter", function(self)
        local members = ns.Group.Members()
        ns.LineupTip.Show(self, ns.Group.Target(), Lineup.Count(members, bar.me), #members)
    end)
    header:SetScript("OnLeave", function(self) ns.LineupTip.Hide(self) end)
    header:SetScript("OnHide", function(self) ns.LineupTip.Hide(self) end)
    header:SetMouseMotionEnabled(true)
    header:SetMouseClickEnabled(false)

    function header:Update(n, size, unknown)
        local L = ns.L
        local occupied = math.max(1, n)
        local free = size - occupied
        local tone = free < 0 and "warn" or free == 0 and "good" or "accent"
        self.title:SetText(n == 0 and L.lineupSolo or L.tabGroup)
        self.count:SetText(L.groupCount:format(occupied, size))
        Theme.Color(self.count, free > 0 and "accentSoft" or tone)
        self.fill:SetWidth((self:GetWidth() - 24) * math.min(1, occupied / math.max(1, size)))
        Theme.Paint(self.fill, tone)
        self.detail:SetText(free < 0 and L.lineupOver or free == 0 and L.lineupFull
            or free == 1 and L.lineupLast or L.lineupFree:format(free))
        self.unknown:SetText(unknown > 0 and ("? " .. unknown) or "")
    end
    return header
end

function Lineup.New(parent)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetHeight(48)
    bar.header = Summary(bar)
    bar.roles = {}
    for _, r in ipairs(ROLES) do bar.roles[r] = Column(bar, r) end
    function bar:Update()
        local t, members = ns.Group.Target(), ns.Group.Members()
        local by = Lineup.Count(members, self.me)
        local plan = parent.plan
        local height = plan and 64 or 48
        self:SetHeight(height)
        local width = math.max(648, parent:GetWidth() - 32)
        local lead = math.min(200, math.max(170, math.floor(width * 0.24)))
        self.header:SetSize(lead - 4, height)
        self.header:Update(#members, t.size, #by.none)
        local w = math.floor((width - lead) / 3)
        for i, r in ipairs(ROLES) do
            local b = self.roles[r]
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", lead + (i - 1) * w, 0)
            b:SetSize(w - 4, height)
            b:Fill(by[r], t.slots[r], w - 54, plan)
        end
    end
    local events = CreateFrame("Frame", nil, bar)
    for _, event in ipairs({ "PLAYER_ROLES_ASSIGNED", "UNIT_CONNECTION",
                              "PARTY_LEADER_CHANGED", "LFG_LIST_ACTIVE_ENTRY_UPDATE", "LFG_LIST_ROLE_UPDATE" }) do
        pcall(events.RegisterEvent, events, event)
    end
    events:SetScript("OnEvent", function()
        if parent:IsShown() then ns.Window.Refresh() end
    end)
    return bar
end
