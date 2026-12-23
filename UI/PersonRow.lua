--[[
  PersonRow: one conversation preview. Click to reply, right-click for actions; hover: their listing's hover card
  (GroupTip) while they are in the last search, else the details.
]]
local _, ns = ...
local PersonRow = {}
ns.PersonRow = PersonRow

local Theme, W = ns.Theme, ns.Widgets
local ROLES = { "tank", "healer", "dps" }
PersonRow.H = 76

local function Ago(at)
    local s, L = GetTime() - at, ns.L
    if s < 60 then return L.ageNow end
    if s < 3600 then return L.ageMin:format(math.floor(s / 60)) end
    return L.ageHour:format(math.floor(s / 3600))
end

function PersonRow.Known(p)
    local L = ns.L
    local info = ns.Inbox.Info(p.name)
    local seen = ns.Inspect.Get(p.name)
    local class = (info and info.class) or p.class
    local roles = ns.Inbox.Offers(p, info)
    local tags = {}
    local intent = p.intent and p.intent.kind
    if p.waiting then tags[#tags + 1] = { text = L.stateWaiting, kind = "warn" }
    elseif intent == "join" then tags[#tags + 1] = { text = L.intentJoin, kind = "good" }
    elseif intent == "decline" then tags[#tags + 1] = { text = L.intentDecline, kind = "bad" }
    elseif intent == "question" then tags[#tags + 1] = { text = L.intentQuestion, kind = "info" }
    elseif p.replied then tags[#tags + 1] = { text = L.stateReplied, kind = "good" } end
    if p.grouped then tags[#tags + 1] = { text = L.badgeBusy, kind = "warn" } end
    local declined = ns.Declines.Count(p.name)
    if declined > 0 then tags[#tags + 1] = { text = L.badgeDeclined:format(declined), kind = "bad" } end
    if info and info.area then tags[#tags + 1] = { text = info.lastArea and L.lastArea:format(info.area) or info.area, kind = "plain" } end
    return { class = class, level = (info and info.level) or (seen and seen.level), roles = roles,
             spec = seen and seen.spec, gs = seen, tags = tags }
end

local function Details(k)
    local L = ns.L
    local parts = {}
    if k.level then parts[#parts + 1] = L.levelShort:format(k.level) end
    if k.class then parts[#parts + 1] = ns.Data.ClassName(k.class) end
    if k.gs then parts[#parts + 1] = "GS " .. k.gs.score end
    return table.concat(parts, " · ")
end

local function Tip(row)
    local p, L = row.person, ns.L
    if not p then return end
    local listing = ns.Search.Of(p.name)
    if listing then ns.GroupTip.Show(row, listing) return end
    local lines = { { (p.mine and (L.you .. " ") or "") .. (p.text ~= "" and p.text or "..."), 0.93, 0.89, 0.78 } }
    local k = PersonRow.Known(p)
    local details = Details(k)
    if details ~= "" then lines[#lines + 1] = { details, 0.85, 0.86, 0.92 } end
    if k.spec then lines[#lines + 1] = k.spec.name .. "  " .. k.spec.split end
    for _, tag in ipairs(k.tags) do lines[#lines + 1] = tag.text end
    lines[#lines + 1] = { L.rowHint, 0.5, 0.53, 0.62 }
    W.Tip(row, p.name, lines)
end

function PersonRow.RemoveButton(parent, list)
    local b = W.Button(parent, "×", "danger", function()
        local p = parent.person
        if not p or ns.Inbox.Get(p.name) ~= p then return end
        ns.Inbox.Remove(p.name)
        if list then list.order = nil end
        GameTooltip:Hide()
        ns.Window.Refresh()
    end, true)
    b:SetSize(26, 26)
    ns.Fonts.Set(b.label, 19)
    b:HookScript("OnEnter", function(self)
        if parent.person then W.Tip(self, ns.L.remove, { parent.person.name }) end
    end)
    b:HookScript("OnLeave", function() GameTooltip:Hide() end)
    ns.Stable.Guard(b, function() return parent.person end)
    return b
end

function PersonRow.New(parent)
    local L = ns.L
    local c = CreateFrame("Button", nil, parent)
    c:SetHeight(PersonRow.H)
    Theme.Skin(c, "surface", 1, false)
    c.dot = W.Dot(c)
    c.dot:SetPoint("TOPLEFT", 4, -5)
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetSize(30, 30)
    c.icon:SetPoint("TOPLEFT", 10, -10)
    c.age = Theme.Text(c, 10, "muted")
    c.age:SetPoint("TOPRIGHT", -10, -10)
    c.name = Theme.Text(c, 13, "text")
    c.name:SetPoint("TOPLEFT", 48, -9)
    c.name:SetPoint("RIGHT", c.age, "LEFT", -6, 0)
    c.invite = W.Button(c, L.invite, "quiet", function(self)
        local p = self:GetParent().person
        if p then ns.Actions.InviteName(p.name) end
    end, true)
    c.invite:SetHeight(22)
    c.trash = PersonRow.RemoveButton(c, parent)
    c.trash:SetPoint("TOPRIGHT", -8, -23)
    c.invite:SetPoint("RIGHT", c.trash, "LEFT", -6, 0)
    c.roleIcons = {}
    for i, role in ipairs(ROLES) do
        local t = c:CreateTexture(nil, "ARTWORK")
        t:SetSize(13, 13)
        t:SetAtlas(Theme.ROLE_ATLAS[role])
        c.roleIcons[i] = t
    end
    c.who = Theme.Text(c, 11, "dim")
    c.msg = Theme.Text(c, 12, "quote")
    c.msg:SetPoint("TOPLEFT", 10, -51)
    c.msg:SetPoint("RIGHT", -10, 0)
    c:RegisterForClicks("AnyUp")
    c:SetScript("OnClick", function(self, button)
        if not self.person then return end
        if button == "RightButton" then ns.Menu.Person(self, self.person.name)
        elseif ns.db.chat ~= false then ns.Panel.Chat(self.person.name)
        else ns.Whisper.Open(self.person.name) end
    end)
    c:SetScript("OnEnter", function(self) Theme.Paint(self.bg, "raised", 1) Tip(self) end)
    c:SetScript("OnLeave", function(self) Theme.Paint(self.bg, "surface", 1) GameTooltip:Hide() ns.GroupTip.Hide(self) end)
    c:HookScript("OnHide", function(self) ns.GroupTip.Hide(self) end)

    local function Target()
        return c.person and ns.Inbox.Get(c.person.name) == c.person and c.person
    end
    ns.Stable.Guard(c, Target)
    ns.Stable.Guard(c.invite, Target)
    function c:Fill(p)
        self.person = p
        local k = PersonRow.Known(p)
        local atlas = Theme.ClassAtlas(k.class)
        if atlas then self.icon:SetAtlas(atlas) else self.icon:SetAtlas("transmog-icon-chat") end
        self.name:SetText(ns.Inbox.Label(p))
        self.name:SetTextColor(ns.Data.ClassColor(k.class))
        self.invite:SetLabel(ns.Actions.InviteLabel(p.name))
        self.invite:SetEnabled(not ns.Actions.Blocked(p.name))
        self.invite:SetWidth(self.invite.label:GetStringWidth() + 20)
        local x = 0
        for i, r in ipairs(ROLES) do
            local t = self.roleIcons[i]
            t:ClearAllPoints()
            if k.roles[r] then
                t:SetPoint("TOPLEFT", self.icon, "TOPRIGHT", 8 + x, -19)
                t:Show()
                x = x + 15
            else
                t:Hide()
            end
        end
        self.who:ClearAllPoints()
        self.who:SetPoint("TOPLEFT", 48 + x, -30)
        self.who:SetPoint("RIGHT", self.invite, "LEFT", -3, 0)
        self.who:SetText(Details(k))
        self.age:SetText(Ago(p.at))
        local status, kind = ns.Actions.Status(p.name)
        local prefix = status and not ns.Actions.Blocked(p.name) and (Theme.Hex(kind) .. status .. "|r  ") or ""
        self.msg:SetText(prefix .. (p.mine and (L.you .. " ") or "") .. (p.text ~= "" and p.text or L.chatEmpty))
        Theme.Color(self.msg, p.mine and "dim" or "quote")
        self.dot:SetShown(p.unread == true)
    end
    return c
end
