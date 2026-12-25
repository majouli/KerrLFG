--[[
  Roster: the player's own group in full - how many, how many of each role (of the usual make-up, Group.Target) and
  class, then every member under their
  role (tanks, healers, damage, no role; by class when nobody has a role): leader crown, class icon, name in class
  colour and level, GearScore on the right; the spec on a line of its own under the name (inspected, Inspect.lua; the
  player's own read directly); offline members dimmed. Scrolls by the wheel.
  Roster.Sections(members) -> { { key, label, members }... };  Roster.New(parent) -> view (view:Refresh() -> n members)
]]
local _, ns = ...
local Roster = {}
ns.Roster = Roster

local Theme = ns.Theme
local ROW, HEAD = 40, 24
local ROLES = { "tank", "healer", "dps" }
local LEADER = "Interface\\GroupFrame\\UI-Group-LeaderIcon"

local function ByName(a, b) return a.name < b.name end

function Roster.Sections(members)
    local L, out = ns.L, {}
    local anyRole = false
    for _, m in ipairs(members) do if m.role then anyRole = true end end
    if anyRole then
        local keys = { "tank", "healer", "dps", "none" }
        local by = {}
        for _, k in ipairs(keys) do by[k] = {} end
        for _, m in ipairs(members) do table.insert(by[m.role or "none"], m) end
        for _, k in ipairs(keys) do
            if #by[k] > 0 then
                table.sort(by[k], function(a, b) if a.class ~= b.class then return (a.class or "") < (b.class or "") end return a.name < b.name end)
                out[#out + 1] = { key = k, label = L["rosterHead_" .. k], members = by[k] }
            end
        end
    else
        local by = {}
        for _, m in ipairs(members) do
            local k = m.class or "none"
            by[k] = by[k] or {}
            table.insert(by[k], m)
        end
        for _, class in ipairs(ns.Data.CLASSES) do
            if by[class] then
                table.sort(by[class], ByName)
                out[#out + 1] = { key = class, label = ns.Data.ClassName(class), members = by[class] }
            end
        end
        if by.none then out[#out + 1] = { key = "none", label = L.rosterHead_none, members = by.none } end
    end
    return out
end

local function Row(parent)
    local r = CreateFrame("Frame", nil, parent)
    r:SetHeight(ROW)
    r.bg = r:CreateTexture(nil, "BACKGROUND")
    r.bg:SetAllPoints()
    Theme.Paint(r.bg, "surface", 1)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(20, 20)
    r.icon:SetPoint("LEFT", 8, 0)
    r.crown = r:CreateTexture(nil, "OVERLAY")
    r.crown:SetSize(11, 11)
    r.crown:SetPoint("TOPRIGHT", r.icon, "TOPRIGHT", 4, 4)
    r.crown:SetTexture(LEADER)
    r.role = r:CreateTexture(nil, "ARTWORK")
    r.role:SetSize(14, 14)
    r.role:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
    r.name = Theme.Text(r, 12, "text")
    r.level = Theme.Text(r, 10, "muted")
    r.right = Theme.Text(r, 11, "dim")
    r.right:SetPoint("TOPRIGHT", -8, -7)
    r.right:SetJustifyH("RIGHT")
    r.spec = Theme.Text(r, 10, "dim")
    r.spec:SetJustifyH("LEFT")
    r.spec:SetWordWrap(false)
    r.head = Theme.Text(r, 10, "muted")
    r.head:SetPoint("BOTTOMLEFT", 2, 5)
    function r:Head(label, n)
        self:SetHeight(HEAD)
        self.bg:Hide()
        self.icon:Hide() self.crown:Hide() self.role:Hide() self.name:Hide() self.level:Hide() self.right:Hide()
        self.spec:Hide()
        self.head:SetText(label:upper() .. "  " .. Theme.Hex("muted") .. n .. "|r")
        self.head:Show()
    end
    function r:Member(m)
        local L = ns.L
        self:SetHeight(ROW)
        self.bg:Show()
        self.head:Hide()
        self.icon:SetAtlas(Theme.ClassAtlas(m.class) or "groupfinder-icon-emptyslot")
        self.icon:Show()
        self.crown:SetShown(m.leader == true)
        self.role:SetShown(m.role ~= nil)
        if m.role then self.role:SetAtlas(Theme.ROLE_ATLAS[m.role]) end
        self.level:ClearAllPoints()
        self.level:SetPoint("TOPRIGHT", self.right, "TOPLEFT", -8, 0)
        self.level:SetJustifyH("RIGHT")
        self.name:ClearAllPoints()
        self.name:SetPoint("TOPLEFT", m.role and self.role or self.icon, "TOPRIGHT", 6, 4)
        self.name:SetPoint("RIGHT", self.level, "LEFT", -8, 0)
        self.name:SetJustifyH("LEFT")
        self.name:SetWordWrap(false)
        self.name:SetText(m.name .. (m.guessed and "*" or ""))
        self.name:SetTextColor(ns.Data.ClassColor(m.class))
        self.name:Show()

        self.level:SetText(m.level and L.levelShort:format(m.level) or "")
        self.level:Show()
        local gs = m.me and ns.Inspect.Own() or ns.Inspect.Get(m.name)
        if m.online == false then self.right:SetText(Theme.Hex("muted") .. L.offline .. "|r")
        else self.right:SetText(gs and ("GS " .. ns.GearScore.Hex(gs.score) .. gs.score .. "|r") or (Theme.Hex("muted") .. "GS ?|r")) end
        self.right:Show()
        self.spec:ClearAllPoints()
        self.spec:SetPoint("TOPLEFT", self.name, "BOTTOMLEFT", 0, -3)
        self.spec:SetPoint("RIGHT", -8, 0)
        self.spec:SetText(gs and gs.spec and (Theme.Hex("accentSoft") .. gs.spec.name .. "|r  " .. Theme.Hex("muted") .. gs.spec.split .. "|r") or "")
        self.spec:SetShown(m.online ~= false)
        self:SetAlpha(m.online == false and 0.45 or 1)
    end
    return r
end

function Roster.New(parent)
    local L = ns.L
    local v = CreateFrame("Frame", nil, parent)
    v:EnableMouseWheel(true)
    v.offset = 0
    v.count = Theme.Text(v, 13, "text")
    v.count:SetPoint("TOPLEFT", 2, -4)
    v.roleIcons, v.roleText, v.classIcons = {}, {}, {}
    for i, r in ipairs(ROLES) do
        local t = v:CreateTexture(nil, "ARTWORK")
        t:SetSize(16, 16)
        t:SetAtlas(Theme.ROLE_ATLAS[r])
        v.roleIcons[i] = t
        v.roleText[i] = Theme.Text(v, 12, "dim")
    end
    v.list = CreateFrame("Frame", nil, v)
    v.list:SetPoint("TOPLEFT", 0, -56)
    v.list:SetPoint("BOTTOMRIGHT", 0, 0)
    v.empty = Theme.Text(v, 12, "muted")
    v.empty:SetPoint("TOPLEFT", 4, -8)
    v.empty:SetPoint("RIGHT", -4, 0)
    v.empty:SetWordWrap(true)
    ns.Text(function() v.empty:SetText(L.rosterEmpty) end)
    v.rows = {}
    v:SetScript("OnMouseWheel", function(self, d)
        self.offset = math.max(0, self.offset - d)
        self:Refresh()
    end)
    v:SetScript("OnSizeChanged", function(self) self:Refresh() end)

    function v:Refresh()
        local members = ns.Group.Members()
        local alone = #members == 0
        self.empty:SetShown(alone)
        self.count:SetShown(not alone)
        -- the summary: count, roles, classes
        local have = { tank = 0, healer = 0, dps = 0 }
        local classes = {}
        for _, m in ipairs(members) do
            if m.role then have[m.role] = have[m.role] + 1 end
            if m.class then classes[m.class] = (classes[m.class] or 0) + 1 end
        end
        local target = ns.Group.Target()
        self.count:SetText(L.rosterCount:format(#members))
        local x = self.count:GetStringWidth() + 16
        for i, r in ipairs(ROLES) do
            local t, fs = self.roleIcons[i], self.roleText[i]
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", x, -3)
            fs:ClearAllPoints()
            fs:SetPoint("LEFT", t, "RIGHT", 3, 0)
            fs:SetText(have[r] .. Theme.Hex("muted") .. "/" .. target.slots[r] .. "|r")
            Theme.Color(fs, have[r] >= target.slots[r] and "good" or "dim")
            t:SetShown(not alone)
            fs:SetShown(not alone)
            x = x + 16 + 3 + fs:GetStringWidth() + 12
        end
        local n = 0
        x = 2
        for _, class in ipairs(ns.Data.CLASSES) do
            if classes[class] then
                n = n + 1
                local c = self.classIcons[n]
                if not c then
                    c = { icon = self:CreateTexture(nil, "ARTWORK"), text = Theme.Text(self, 11, "dim") }
                    c.icon:SetSize(18, 18)
                    self.classIcons[n] = c
                end
                c.icon:SetAtlas(Theme.ClassAtlas(class))
                c.icon:ClearAllPoints()
                c.icon:SetPoint("TOPLEFT", x, -28)
                c.text:ClearAllPoints()
                c.text:SetPoint("LEFT", c.icon, "RIGHT", 2, 0)
                c.text:SetText(classes[class])
                c.icon:Show()
                c.text:Show()
                x = x + 18 + 2 + c.text:GetStringWidth() + 9
            end
        end
        for i = n + 1, #self.classIcons do self.classIcons[i].icon:Hide() self.classIcons[i].text:Hide() end
        -- the members under their sections
        local items = {}
        for _, s in ipairs(Roster.Sections(members)) do
            items[#items + 1] = { head = s.label, n = #s.members }
            for _, m in ipairs(s.members) do items[#items + 1] = { member = m } end
        end
        local h = self.list:GetHeight() or 400
        local function Step(item) return item.head and HEAD or (ROW + 2) end
        local maxOffset, used = #items, 0   -- the first item from which the rest fits (heads and rows differ in height)
        for i = #items, 1, -1 do
            used = used + Step(items[i])
            if used > h then break end
            maxOffset = i - 1
        end
        self.offset = math.min(self.offset, maxOffset)
        local y, shown = 0, 0
        for i = self.offset + 1, #items do
            local item = items[i]
            local step = Step(item)
            if y + step > h then break end
            shown = shown + 1
            local r = self.rows[shown] or Row(self.list)
            self.rows[shown] = r
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", 0, -y)
            r:SetPoint("RIGHT", 0, 0)
            if item.head then r:Head(item.head, item.n) else r:Member(item.member) end
            r:Show()
            y = y + step
        end
        for i = shown + 1, #self.rows do self.rows[i]:Hide() end
        return #members
    end
    return v
end
