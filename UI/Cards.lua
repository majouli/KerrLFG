--[[
  Cards: pooled listing rows with separate comments, role counts and direct actions.
  A note is a protected string tied to the client's search result: once a new search runs, the client has dropped
  the old results and a note set anew draws as "unknown" - so while a search runs a card keeps the note it already
  drew for the same entry and shows a muted "…" for any other until the answer comes.
]]
local _, ns = ...
local Cards = {}
ns.Cards = Cards

local Theme, W = ns.Theme, ns.Widgets
local H, GAP = 56, 4
local ROLES = { "tank", "healer", "dps" }

local function Age(s)
    local L = ns.L
    if s < 60 then return L.ageNow end
    if s < 3600 then return L.ageMin:format(math.floor(s / 60)) end
    return L.ageHour:format(math.floor(s / 3600))
end

local function HasNote(e)
    return e.comment ~= nil and e.comment:find("%S") ~= nil
end

local function Height(e)
    return H + (HasNote(e) and 18 or 0)
end

local function RoleBlock(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(150, 24)
    f.parts = {}
    for i, r in ipairs(ROLES) do
        local icon = f:CreateTexture(nil, "ARTWORK")
        icon:SetSize(18, 18)
        icon:SetPoint("LEFT", (i - 1) * 50, 0)
        icon:SetAtlas(Theme.ROLE_ATLAS[r])
        local t = Theme.Text(f, 11, "dim")
        t:SetPoint("LEFT", icon, "RIGHT", 3, 0)
        f.parts[r] = { icon = icon, text = t }
    end
    return f
end

local function Card(parent)
    local c = CreateFrame("Button", nil, parent)
    c.box = Theme.Skin(c, "surface", 1, false)
    c.dot = W.Dot(c)
    c.dot:SetPoint("TOPLEFT", 5, -6)
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetSize(38, 38)
    c.icon:SetPoint("TOPLEFT", 14, -9)
    c.name = Theme.Text(c, 14, "text")
    c.name:SetPoint("TOPLEFT", c.icon, "TOPRIGHT", 12, 0)
    c.sub = ns.Tags.New(c)
    c.sub:SetPoint("TOPLEFT", 64, -29)
    c.noteBar = c:CreateTexture(nil, "ARTWORK")
    c.noteBar:SetSize(2, 16)
    c.noteBar:SetPoint("TOPLEFT", 64, -51)
    Theme.Paint(c.noteBar, "listingNote")
    c.comment = Theme.Text(c, 13, "listingNote")
    c.comment:SetPoint("TOPLEFT", c.noteBar, "TOPRIGHT", 7, 1)
    c.comment:SetPoint("BOTTOMRIGHT", -12, 6)
    c.comment:SetJustifyV("MIDDLE")
    c.action = W.Button(c, "", "ghost", function(self)
        local e = self:GetParent().entry
        if not e then return end
        if e.solo then ns.Actions.Invite(e) else ns.Actions.Ask(e) end
        if not e.solo then ns.Window.Refresh() end
    end, true)
    c.action:SetHeight(28)
    c.action:SetPoint("TOPRIGHT", -12, -14)
    c.write = W.Button(c, "", "quiet", function(self)
        local e = self:GetParent().entry
        if not e then return end
        local p = ns.Inbox.Get(e.leader)
        if p then
            if ns.db.chat then ns.Panel.Chat(p.name) else ns.Whisper.Open(p.name) end
        elseif e.solo and not ns.Inbox.Joined(e.leader) and not ns.Actions.Wrote(e) then
            ns.Actions.Write(e)
        else
            ns.Whisper.Open(e.leader)
        end
        ns.Window.Refresh()
    end, true)
    c.write:SetHeight(28)
    c.write:SetPoint("RIGHT", c.action, "LEFT", -5, 0)
    local function Preview(self)
        local e = c.entry
        if not e then return end
        local template = not ns.Inbox.Joined(e.leader) and (self == c.action and not e.solo
            or self == c.write and e.solo and not ns.Actions.Wrote(e) and not ns.Inbox.Get(e.leader))
        W.Tip(self, e.leader, template and { ns.Actions.Message(e, e.solo and "player" or nil) } or nil)
    end
    for _, button in ipairs({ c.action, c.write }) do
        button:HookScript("OnEnter", Preview)
        button:HookScript("OnLeave", function() GameTooltip:Hide() end)
    end
    c.age = Theme.Text(c, 11, "muted")
    c.age:SetPoint("RIGHT", c.write, "LEFT", -8, 0)
    c.roles = RoleBlock(c)
    c.sub:SetPoint("RIGHT", c.age, "LEFT", -10, 0)
    c:SetScript("OnEnter", function(self)
        Theme.Paint(self.box.bg, "raised", 1)
        Theme.Border(self.box, "accentDim")
        ns.GroupTip.Show(self, self.entry)
    end)
    c:SetScript("OnLeave", function(self)
        Theme.Paint(self.box.bg, "surface", 1)
        Theme.Border(self.box, "line")
        ns.GroupTip.Hide(self)
    end)
    c:HookScript("OnHide", function(self) ns.GroupTip.Hide(self) end)
    c:RegisterForClicks("AnyUp")
    c:SetScript("OnClick", function(self, button)
        if self.entry and button == "RightButton" then ns.Menu.Entry(self, self.entry) end
        ns.Search.Touch()
    end)
    local function Target() return ns.Stable.Current(parent, ns.Stable.Key(c.entry)) end
    for _, button in ipairs({ c, c.action, c.write }) do ns.Stable.Guard(button, Target) end
    return c
end

local function Fill(c, e)
    local L = ns.L
    c.entry = e
    local class = e.solo and e.class or (e.members[1] and e.members[1].class)
    for _, m in ipairs(e.members) do if m.leader then class = m.class end end
    local atlas = Theme.ClassAtlas(class)
    if atlas then c.icon:SetAtlas(atlas) else c.icon:SetAtlas("groupfinder-icon-role-large-dps") end
    c.name:SetText(ns.Inbox.Display(e.leader))
    c.name:SetTextColor(ns.Data.ClassColor(class))
    c:SetHeight(Height(e))
    c.dot:SetShown(e.new == true)
    local noted = HasNote(e)
    c.noteBar:SetShown(noted)
    if noted and ns.Search.State().searching then
        if c.noteFor ~= e then
            c.comment:SetText("\226\128\166")
            Theme.Color(c.comment, "muted")
            c.noteFor = nil
        end
    else
        c.comment:SetText(noted and e.comment or "")
        Theme.Color(c.comment, "listingNote")
        c.noteFor = noted and e or nil
    end
    c.comment:SetShown(noted)
    local tags = {}
    local status, kind = ns.Actions.Status(e.leader)
    if status and not (e.solo and ns.Actions.Blocked(e.leader)) then
        tags[#tags + 1] = { text = status, kind = kind }
    end
    local declined = ns.Declines.Count(e.leader)
    if declined > 0 then tags[#tags + 1] = { text = L.badgeDeclined:format(declined), kind = "bad" } end
    if e.friend or e.guild then tags[#tags + 1] = { text = e.friend and L.badgeFriend or L.badgeGuild, kind = "good" } end
    if e.solo then
        local facts = {}
        if class then facts[#facts + 1] = ns.Data.ClassName(class) end
        if e.level then facts[#facts + 1] = L.levelShort:format(e.level) end
        tags[#tags + 1] = { text = table.concat(facts, " · "), kind = "level" }
        local gs = ns.Inspect.Get(e.leader)
        if gs then tags[#tags + 1] = { text = "GS " .. ns.GearScore.Hex(gs.score) .. gs.score .. "|r", kind = "plain" } end
    else
        tags[#tags + 1] = { text = L.members:format(e.numMembers or #e.members, e.size), kind = "size" }
        tags[#tags + 1] = { text = e.level and L.levelMean:format(e.level), kind = "level" }
    end
    local names, matched = ns.Results.DungeonNames(e, ns.db.activities)
    for i, name in ipairs(names) do
        tags[#tags + 1] = {
            text = name, kind = (matched == 0 or i <= matched) and "dungeon" or "dungeonOther",
            priority = i == 1 or i <= matched,
        }
    end
    tags[#tags + 1] = { text = e.area, kind = ns.Tags.ZoneKind(e.area) }
    if e.bosses > 0 then tags[#tags + 1] = { text = L.bossesDown:format(e.bosses), kind = "warn" } end
    for _, r in ipairs(ROLES) do
        local p = c.roles.parts[r]
        if e.solo then  -- only the roles offered, side by side
            p.icon:SetAlpha(1)
            p.icon:SetDesaturated(false)
            p.text:SetText("")
        else
            local slots = ns.Data.Slots(e.size)[r]
            local open = e.open[r] > 0
            p.icon:SetAlpha(open and 1 or 0.35)
            p.icon:SetDesaturated(not open)
            p.text:SetText(e.have[r] .. "/" .. slots)
            Theme.Color(p.text, open and "text" or "muted")
        end
    end
    local x = 0
    for i, r in ipairs(ROLES) do
        local p = c.roles.parts[r]
        local show = not e.solo or (e.offers and e.offers[r])
        p.icon:SetShown(show and true or false)
        p.text:SetShown(show and true or false)
        p.icon:ClearAllPoints()
        p.icon:SetPoint("LEFT", x, 0)
        if show then x = x + (e.solo and 22 or 30 + p.text:GetStringWidth()) end
    end
    c.roles:SetWidth(math.max(1, x - 4))
    c.age:SetText(Age(ns.Results.Age(e)))
    local done = ns.Actions.Asked(e)
    local joined = ns.Inbox.Joined(e.leader)
    local label = e.solo and ns.Actions.InviteLabel(e.leader) or (done and L.asked or L.ask)
    c.action:SetLabel(joined and L.inParty or label)
    c.action:SetKind(not done and not e.solo and "primary" or "ghost")
    c.action:SetEnabled(not done)
    c.action:SetWidth(math.max(82, c.action.label:GetStringWidth() + 24))
    local ongoing = ns.Inbox.Get(e.leader) or ns.Actions.Wrote(e)
    c.write:SetLabel(ongoing and L.replyShort or (e.solo and not joined and L.write or L.whisper))
    c.write:SetWidth(c.write.label:GetStringWidth() + 16)
    local width = c:GetWidth() - 64 - c.roles:GetWidth() - 24 - c.write:GetWidth()
        - c.action:GetWidth() - c.age:GetStringWidth() - 24
    c.name:SetWidth(0)
    c.name:SetWidth(math.max(1, math.min(c.name:GetStringWidth() + 2, width)))
    c.roles:ClearAllPoints()
    c.roles:SetPoint("LEFT", c.name, "RIGHT", 8, 0)
    c.sub:Set(tags)
end

function Cards.New(parent)
    local list = CreateFrame("Frame", nil, parent)
    list.cards, list.entries, list.offset = {}, {}, 0
    list:EnableMouseWheel(true)
    list.track = list:CreateTexture(nil, "BACKGROUND")
    list.track:SetPoint("TOPRIGHT")
    list.track:SetPoint("BOTTOMRIGHT")
    list.track:SetWidth(3)
    Theme.Paint(list.track, "surface")
    list.thumb = list:CreateTexture(nil, "ARTWORK")
    list.thumb:SetWidth(3)
    Theme.Paint(list.thumb, "accent", 0.8)
    list.empty = Theme.Text(list, 13, "muted")
    list.empty:SetPoint("CENTER", 0, 20)
    list.empty:SetJustifyH("CENTER")
    list.empty:SetWordWrap(true)
    list.empty:SetWidth(360)

    function list:Layout()
        local h = math.max(H + 18, self:GetHeight())
        local maxOffset, used = #self.entries, -GAP
        for i = #self.entries, 1, -1 do
            used = used + Height(self.entries[i]) + GAP
            if used > h then break end
            maxOffset = i - 1
        end
        self.offset = math.min(self.offset, maxOffset)
        local y, n = 0, 0
        for i = self.offset + 1, #self.entries do
            local height = Height(self.entries[i])
            if y + height > h then break end
            y, n = y + height + GAP, n + 1
        end
        y = 0
        for i = 1, math.max(n, #self.cards) do
            local c = self.cards[i]
            local e = i <= n and self.entries[self.offset + i]
            if e then
                if not c then
                    c = Card(self)
                    self.cards[i] = c
                end
                c:ClearAllPoints()
                c:SetPoint("TOPLEFT", 0, -y)
                c:SetPoint("RIGHT", -8, 0)
                Fill(c, e)
                local live = ns.Stable.Current(self, ns.Stable.Key(e))
                c:SetAlpha(live and 1 or 0.4)
                c.write:SetEnabled(live ~= nil)
                if not live then c.action:Disable() end
                y = y + Height(e) + GAP
                c:Show()
            elseif c then
                c.entry = nil
                c:Hide()
            end
        end
        self.track:SetShown(maxOffset > 0)
        self.thumb:SetShown(maxOffset > 0)
        if maxOffset > 0 then
            local size = math.max(24, h * n / #self.entries)
            self.thumb:SetHeight(size)
            self.thumb:ClearAllPoints()
            self.thumb:SetPoint("TOPRIGHT", 0, -(h - size) * self.offset / maxOffset)
        end
        self.empty:SetShown(#self.entries == 0)
    end

    ns.Stable.Watch(list, function() ns.Window.Refresh() end)
    function list:SetEntries(entries)
        self.entries = ns.Stable.Order(self, entries, ns.Stable.Key)
        self:Layout()
    end

    list:SetScript("OnMouseWheel", function(self, d)
        self.offset = math.max(0, self.offset - d * 2)
        self:Layout()
    end)
    list:SetScript("OnSizeChanged", function(self) self:Layout() end)
    return list
end
