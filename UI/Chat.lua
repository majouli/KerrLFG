--[[
  Chat: one conversation inside the panel - a header (back to the list, class icon, name in class colour, level,
  class and GS; invite; hovering it shows their listing's card while they are in the last search), the lines as bubbles (theirs left, the player's right, a client's system line about them
  centred and muted without a bubble; each with its time; newest at the
  bottom, the wheel scrolls back, sending jumps to the newest) and an input (Enter sends -
  the key press is the whisper's hardware event; the cursor is in it when a conversation opens while the player stands
  still - set again a frame later, the click that opened it may take it; sending or a click elsewhere gives the keyboard
  back to the game).
  Links: a shift-click on an item, spell or quest goes into whichever KerrLFG input has the cursor (a secure hook
  after the client's own insert - it only writes into Blizzard's chat box); links in a bubble show their tooltip,
  a shift-click on one puts it into the input. A click on a bubble makes its text selectable (CopyLine).
  Chat.New(parent) -> view (view:Open(name), view:Refresh(), view.name);  Chat.Linkable(editBox)
]]
local _, ns = ...
local Chat = {}
ns.Chat = Chat

local Theme, W = ns.Theme, ns.Widgets
local HEAD, INPUT, GAP, PADX, PADY, STEP = 78, 34, 6, 10, 6, 40

local linkable = {}
function Chat.Linkable(e) linkable[#linkable + 1] = e end

local function Insert(link)
    if type(link) ~= "string" then return end
    for _, e in ipairs(linkable) do
        if e:IsVisible() and e:HasFocus() then e:Insert(link) return end
    end
end
for _, name in ipairs({ "ChatEdit_InsertLink" }) do
    if type(_G[name]) == "function" then hooksecurefunc(name, Insert) end
end
local util = _G["ChatFrameUtil"]
if type(util) == "table" and type(util.InsertLink) == "function" then hooksecurefunc(util, "InsertLink", Insert) end

local function Bubble(v)
    local b = CreateFrame("Frame", nil, v.list)
    local function Copy() if b.line then v.copy:Open(b, b.line) end end
    b:EnableMouse(true)
    b:SetScript("OnMouseUp", function(_, button)
        if button == "LeftButton" and not IsModifiedClick("CHATLINK") then Copy() end
    end)
    if b.SetHyperlinksEnabled then
        b:SetHyperlinksEnabled(true)
        b:SetScript("OnHyperlinkEnter", function(self, link)
            GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
            if not pcall(GameTooltip.SetHyperlink, GameTooltip, link) then GameTooltip:Hide() return end
            GameTooltip:Show()
        end)
        b:SetScript("OnHyperlinkLeave", function() GameTooltip:Hide() end)
        b:SetScript("OnHyperlinkClick", function(_, _, text, button)
            if button ~= "LeftButton" then return end
            if not IsModifiedClick("CHATLINK") then Copy() return end
            v.edit:SetFocus()
            v.edit:Insert(text)
        end)
    end
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.text = Theme.Text(b, 12, "text")
    b.text:SetJustifyH("LEFT")
    b.text:SetWordWrap(true)
    b.text:SetPoint("TOPLEFT", PADX, -PADY)
    b.clock = Theme.Text(b, 9, "muted")
    b.clock:SetPoint("BOTTOMRIGHT", -PADX, 4)
    return b
end

function Chat.New(parent)
    local L = ns.L
    local v = CreateFrame("Frame", nil, parent)
    v.bubbles, v.offset = {}, 0

    -- header
    v.back = W.Button(v, "", "quiet", function() ns.Panel.Show("inbox") end, true)
    ns.Text(function()
        v.back:SetLabel("‹  " .. L.chatBack)
        v.back:SetSize(v.back.label:GetStringWidth() + 28, 28)
    end)
    v.back:SetPoint("TOPLEFT", 0, 0)
    v.icon = v:CreateTexture(nil, "ARTWORK")
    v.icon:SetSize(26, 26)
    v.icon:SetPoint("TOPLEFT", 2, -40)
    v.invite = W.Button(v, L.invite, "ghost", function()
        if v.name then ns.Actions.InviteName(v.name) end
    end, true)
    ns.Stable.Guard(v.invite, function() return v.person end)
    v.invite:SetHeight(24)
    v.invite:SetPoint("TOPRIGHT", 0, 0)
    v.trash = ns.PersonRow.RemoveButton(v)
    v.trash:SetPoint("TOPRIGHT", -2, -40)
    v.title = Theme.Text(v, 13, "text")
    v.title:SetPoint("TOPLEFT", v.icon, "TOPRIGHT", 8, 1)
    v.title:SetPoint("RIGHT", v.trash, "LEFT", -4, 0)
    v.title:SetJustifyH("LEFT")
    v.title:SetWordWrap(false)
    v.sub = Theme.Text(v, 10, "dim")
    v.sub:SetPoint("TOPLEFT", v.title, "BOTTOMLEFT", 0, -2)
    v.sub:SetPoint("RIGHT", v.trash, "LEFT", -4, 0)
    v.sub:SetJustifyH("LEFT")
    v.sub:SetWordWrap(false)
    -- hovering who it is: their listing's hover card while they are in the last search
    v.who = CreateFrame("Frame", nil, v)
    v.who:SetPoint("TOPLEFT", v.icon, "TOPLEFT", 0, 0)
    v.who:SetPoint("BOTTOMRIGHT", v.sub, "BOTTOMRIGHT", 0, 0)
    v.who:EnableMouse(true)
    v.who:SetScript("OnEnter", function(self)
        local e = v.name and ns.Search.Of(v.name)
        if e then ns.GroupTip.Show(self, e) end
    end)
    v.who:SetScript("OnLeave", function(self) ns.GroupTip.Hide(self) end)
    v.who:SetScript("OnHide", function(self) ns.GroupTip.Hide(self) end)
    local line = v:CreateTexture(nil, "ARTWORK")
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", 0, -HEAD + 6)
    line:SetPoint("TOPRIGHT", 0, -HEAD + 6)
    Theme.Paint(line, "line")

    -- the lines
    v.list = CreateFrame("Frame", nil, v)
    v.list:SetPoint("TOPLEFT", 0, -HEAD)
    v.list:SetPoint("BOTTOMRIGHT", 0, INPUT + 38)
    if v.list.SetClipsChildren then v.list:SetClipsChildren(true) end
    v.list:EnableMouseWheel(true)
    v.list:SetScript("OnMouseWheel", function(_, delta)
        v.offset = math.max(0, math.min(v.maxOffset or 0, v.offset + delta * STEP))
        v:Refresh()
        ns.Window.Badge()
    end)
    v.copy = ns.CopyLine.New(v.list)
    v.empty = Theme.Text(v.list, 11, "muted")
    v.empty:SetPoint("CENTER")

    -- the input
    local latest = W.Button(v, "", "primary", function()
        v.offset = 0
        v:Refresh()
        ns.Window.Badge()
    end, true)
    v.latest = latest
    latest:SetFrameLevel(v.list:GetFrameLevel() + 4)
    ns.Text(function()
        latest:SetLabel("↓  " .. L.latest)
        latest:SetSize(latest.label:GetStringWidth() + 24, 24)
    end)
    latest:SetPoint("BOTTOM", 0, INPUT + 42)
    latest:Hide()
    local send = W.Button(v, "", "primary", function() v:Send() end, true)
    ns.Stable.Guard(send, function() return v.person end)
    ns.Text(function()
        send:SetLabel(L.send)
        send:SetSize(send.label:GetStringWidth() + 20, INPUT)
    end)
    send:SetPoint("BOTTOMRIGHT")
    local box = Theme.Box(v, "surface", 1, "line")
    box:SetHeight(INPUT)
    box:SetPoint("BOTTOMLEFT", 0, 0)
    box:SetPoint("RIGHT", send, "LEFT", -5, 0)
    local e = CreateFrame("EditBox", nil, box)
    e:SetPoint("TOPLEFT", 0, 0)
    e:SetPoint("BOTTOMRIGHT", 0, 0)
    e:SetTextInsets(10, 10, 0, 0)
    ns.Fonts.Set(e, 12)
    Theme.Color(e, "text")
    e:SetAutoFocus(false)
    e:SetMaxLetters(255)
    v.edit = e
    ns.Quick.New(v, INPUT + 7)
    Chat.Linkable(e)
    W.Typing(e, box)
    v.hint = Theme.Text(box, 12, "muted")
    v.hint:SetPoint("LEFT", 10, 0)
    v.hint:SetPoint("RIGHT", -10, 0)
    v.hint:SetJustifyH("LEFT")
    local function Hint() v.hint:SetShown((e:GetText() or "") == "" and not e:HasFocus()) end
    e:SetScript("OnTextChanged", function()
        Hint()
        if v.person then v.person.draft = e:GetText() end
        if v.failed then v.failed = nil GameTooltip:Hide() Theme.Border(box, "accent") end
    end)
    e:SetScript("OnEditFocusGained", function() Theme.Border(box, "accent") Hint() end)
    e:SetScript("OnEditFocusLost", function() Theme.Border(box, "line") Hint() end)
    e:SetScript("OnEscapePressed", function(self) v.escaped = true self:ClearFocus() end)
    function v:Send()
        local text = e:GetText() or ""
        if not self.person or ns.Inbox.Get(self.name) ~= self.person or not text:find("%S") then return end
        if not ns.Actions.Send(self.name, text) then
            self.failed = true
            Theme.Border(box, "bad")
            W.Tip(box, L.sendError)
            return
        end
        e:SetText("")
        self.person.draft = nil
        self.offset = 0
        self:Refresh()
        ns.Window.Badge()
        e:ClearFocus()
    end
    e:SetScript("OnEnterPressed", function() v:Send() end)
    v:SetScript("OnHide", function()
        e:ClearFocus()
        if v.failed then v.failed = nil GameTooltip:Hide() end
    end)
    box:EnableMouse(true)
    box:SetScript("OnMouseDown", function() e:SetFocus() end)

    -- bubbles from the bottom up, as far as the offset and the height reach
    function v:Layout()
        local p = self.name and ns.Inbox.Get(self.name)
        local lines = p and p.lines or {}
        local width = self.list:GetWidth() or 0
        if width <= 0 then width = 300 end
        local maxW = math.floor(width * 0.78)
        local height = self.list:GetHeight() or 0
        if height <= 0 then height = 400 end  -- not laid out yet
        local total, added, n = 0, 0, 0
        local anchor = self.offset > 0 and self.newest
        for i = #lines, 1, -1 do
            local l = lines[i]
            n = n + 1
            local b = self.bubbles[n] or Bubble(self)
            self.bubbles[n] = b
            b.line = l
            b.text:SetWidth(maxW - 2 * PADX)
            b.text:SetText(l.text)
            b.clock:SetText(l.clock or "")
            local tw = b.text.GetUnboundedStringWidth and b.text:GetUnboundedStringWidth() or b.text:GetStringWidth()
            local w = math.min(maxW, math.max(tw, b.clock:GetStringWidth() + 8) + 2 * PADX)
            b.text:SetWidth(w - 2 * PADX)
            local h = (b.text:GetStringHeight() or 12) + 2 * PADY + 12
            b:SetSize(w, h)
            Theme.Paint(b.bg, l.mine and "accentDim" or "raised", l.system and 0 or 1)
            Theme.Color(b.text, l.system and "muted" or "text")
            if anchor and l == anchor then added = total end
            b.side = l.mine and "BOTTOMRIGHT" or l.system and "BOTTOM" or "BOTTOMLEFT"
            total = total + h + GAP
        end
        self.newest = lines[#lines]
        self.maxOffset = math.max(0, total - GAP - height)
        self.offset = math.min(self.maxOffset, self.offset + added)
        local y, copied = -self.offset, false
        for i = 1, n do
            local b = self.bubbles[i]
            b:ClearAllPoints()
            b:SetPoint(b.side, 0, y)
            b:SetShown(y < height and y + b:GetHeight() > 0)
            y = y + b:GetHeight() + GAP
            local copy = self.copy.line == b.line
            b.text:SetShown(not copy)
            if copy and b:IsShown() then copied = true self.copy:Attach(b) end
        end
        if not copied then self.copy:Hide() end
        for i = n + 1, #self.bubbles do self.bubbles[i]:Hide() end
        self.latest:SetShown(self.offset > 0 and p and p.unread == true)
        self.empty:SetShown(n == 0)
    end

    function v:Refresh()
        local p = self.name and ns.Inbox.Get(self.name)
        if not p then return false end
        local k = ns.PersonRow.Known(p)
        local atlas = Theme.ClassAtlas(k.class)
        if atlas then self.icon:SetAtlas(atlas) else self.icon:SetAtlas("transmog-icon-chat") end
        self.title:SetText(ns.Inbox.Label(p))
        self.title:SetTextColor(ns.Data.ClassColor(k.class))
        local parts = {}
        local status, kind = ns.Actions.Status(p.name)
        if status and not ns.Actions.Blocked(p.name) then parts[1] = Theme.Hex(kind) .. status .. "|r" end
        if k.level then parts[#parts + 1] = L.levelShort:format(k.level) end
        if k.class then parts[#parts + 1] = ns.Data.ClassName(k.class) end
        if k.spec then parts[#parts + 1] = k.spec.name end
        if k.gs then parts[#parts + 1] = "GS " .. ns.GearScore.Hex(k.gs.score) .. k.gs.score .. "|r" end
        self.sub:SetText(table.concat(parts, "  ·  "))
        self.invite:SetLabel(ns.Actions.InviteLabel(p.name))
        self.invite:SetEnabled(not ns.Actions.Blocked(p.name))
        self.invite:SetWidth(self.invite.label:GetStringWidth() + 20)
        ns.Quick.Refresh(self, p, k.roles)
        self.hint:SetText(L.chatHint:format(ns.Inbox.Label(p)))
        self.empty:SetText(L.chatEmpty)
        self:Layout()
        if self:IsVisible() and self.offset == 0 then p.unread = false end
        return true
    end

    function v:Open(name)
        self.person = ns.Inbox.Get(name)
        self.name, self.offset, self.newest = name, 0, nil
        if not self.person then return false end
        self.edit:SetText(self.person.draft or "")
        local ok = self:Refresh()
        self.escaped = false
        if not W.MayType() then self.edit:ClearFocus() return ok end
        self.edit:SetFocus()
        C_Timer.After(0, function()   -- again, unless the player left it (Esc) or another box took the keys
            local other = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
            if self.name == name and self:IsVisible() and not self.escaped and (other == nil or other == self.edit) then self.edit:SetFocus() end
        end)
        return ok
    end
    v.list:SetScript("OnSizeChanged", function()
        if v:IsVisible() and v.name then v:Refresh() end
    end)
    return v
end
