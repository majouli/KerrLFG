--[[
  Panel: docked to the right of the window, two views behind tabs - Whispers (InboxView: the conversations as a
  list, sorted and filtered; a conversation opens in it as Chat when KerrLFG's chat is on) and Group (Roster: the
  player's own group in full). A whisper opens the panel when the
  window is open (its view is never reset while it is open), else a toast (Toast.lua) points to it.
  Panel.Show(view?) (view: "inbox" | "group");  Panel.Chat(name) (the conversation; back to the list when they left it);  Panel.Hide();  Panel.Toggle();  Panel.Shown();  Panel.View();
  Panel.Whispered(person);  Panel.Wrote(name) (the player wrote someone: shown, an open chat with someone else
  closes to the list);  Panel.Refresh()
]]
local _, ns = ...
local Panel = {}
ns.Panel = Panel

local Theme, W = ns.Theme, ns.Widgets
local WIDTH, PAD = 340, 12
local frame

local function Build()
    local L = ns.L
    local win = _G["KerrLFGWindow"]
    frame = Theme.Box(win, "bg", 0.97, "line")
    frame:SetWidth(WIDTH)
    frame:SetPoint("TOPLEFT", win, "TOPRIGHT", 8, 0)
    frame:SetPoint("BOTTOMLEFT", win, "BOTTOMRIGHT", 8, 0)
    frame:EnableMouse(true)
    frame:Hide()
    frame.view = "inbox"
    frame.tabs = W.Tabs(frame, { "inbox", "group" }, function(key)
        if key == "inbox" then return L.tabInbox, #ns.Inbox.List() end
        return L.tabGroup, #ns.Group.Members()
    end, function(key) Panel.Show(key) end)
    frame.tabs:SetPoint("TOPLEFT", PAD, -12)
    local close = W.Button(frame, "×", "ghost", function() Panel.Hide() end, true)
    close:SetSize(28, 26)
    close:SetPoint("TOPRIGHT", -PAD, -14)
    local function Body(v)
        v:SetPoint("TOPLEFT", PAD, -54)
        v:SetPoint("BOTTOMRIGHT", -PAD, PAD)
        return v
    end
    frame.inbox = Body(ns.InboxView.New(frame))
    frame.group = Body(ns.Roster.New(frame))
    frame.chat = Body(ns.Chat.New(frame))
    frame:SetScript("OnUpdate", function(self, dt)  -- the ages tick on, old chats leave
        self.tick = (self.tick or 0) + dt
        if self.tick > 15 then self.tick = 0 Panel.Refresh() end
    end)
    local events = CreateFrame("Frame", nil, frame)
    for _, e in ipairs({ "GROUP_ROSTER_UPDATE", "PLAYER_ROLES_ASSIGNED", "UNIT_LEVEL", "PARTY_LEADER_CHANGED", "UNIT_CONNECTION" }) do
        pcall(events.RegisterEvent, events, e)
    end
    events:SetScript("OnEvent", function() Panel.Refresh() end)
end

function Panel.Refresh()
    if not (frame and frame:IsShown()) then return end
    if frame.view == "chat" and (not ns.db.chat or not frame.chat.person or ns.Inbox.Get(frame.chat.name) ~= frame.chat.person) then frame.view = "inbox" end
    local inbox = frame.view == "inbox"
    frame.inbox:SetShown(inbox)
    frame.group:SetShown(frame.view == "group")
    frame.chat:SetShown(frame.view == "chat")
    if frame.view == "chat" then
        frame.chat:Refresh()
    elseif inbox then
        frame.inbox:Refresh()
    else
        frame.group:Refresh()
    end
    frame.tabs:SetLabels()
    frame.tabs:Select(frame.view == "chat" and "inbox" or frame.view)
    if ns.Window then ns.Window.Badge() end
end

local fitting, preferred
local function Fit()
    if fitting then return end
    local win = _G["KerrLFGWindow"]
    local screen = UIParent:GetRight()
    if not (screen and win:GetLeft()) then return end
    fitting = true
    local minW = win:GetResizeBounds()
    local room = math.max(minW, screen - WIDTH - 8)
    if win:GetWidth() > room then
        preferred = preferred or win:GetWidth()
        win:SetWidth(room)
    end
    local left = win:GetLeft()
    local right = left + win:GetWidth()
    frame:ClearAllPoints()
    local over = right + 8 + WIDTH - screen
    if over > 0 then
        local shift = math.min(over, left)
        local p, rel, rp, x, y = win:GetPoint(1)
        if p and shift > 0 then
            win:ClearAllPoints()
            win:SetPoint(p, rel, rp, (x or 0) - shift, y or 0)
        end
        over = over - shift
    end
    local x = 8 - math.max(0, over)   -- still short: the panel lies over the window's right edge, on screen
    frame:SetPoint("TOPLEFT", win, "TOPRIGHT", x, 0)
    frame:SetPoint("BOTTOMLEFT", win, "BOTTOMRIGHT", x, 0)
    fitting = nil
end

function Panel.SizeSaved() preferred = nil end

function Panel.Refit()
    if frame and frame:IsVisible() then Fit() end
end

function Panel.Show(view)
    if not ns.Window.Shown() then ns.Window.Show() end
    if not frame then Build() end
    if not frame:IsShown() then frame.inbox:Top() end
    if view then frame.view = view end
    frame:Show()
    Fit()
    Panel.Refresh()
end

function Panel.Chat(name)
    if frame and frame.inbox.snapshot then frame.inbox:ResetList() end
    if not ns.db.chat or not ns.Inbox.Get(name) then Panel.Show("inbox") return end
    if not ns.Window.Shown() then ns.Window.Show() end
    if not frame then Build() end
    frame.view = "chat"
    frame:Show()
    Fit()
    frame.chat:SetShown(true)
    frame.chat:Open(name)
    Panel.Refresh()
end

function Panel.Wrote(name)
    local key = name and ns.Inbox.Key(name)
    if frame and frame.view == "chat" and ns.Inbox.Key(frame.chat.name or "") ~= key then
        frame.view = "inbox"
    end
    Panel.Show()
end

function Panel.Filtered(name)
    if not frame then return false end
    if frame:IsVisible() and frame.view == "chat" and frame.chat.person and frame.chat.person == ns.Inbox.Get(name) then return false end
    return not frame.inbox:Matches(name)
end

function Panel.InboxTip()
    local n, hidden = 0, 0
    for _, p in ipairs(ns.Inbox.List()) do
        if p.unread then
            n = n + 1
            if Panel.Filtered(p.name) then hidden = hidden + 1 end
        end
    end
    return n > 0 and ns.L.jumpUnread:format(n, hidden) or ns.L.inboxTitle
end

function Panel.OpenUnread()
    if ns.Inbox.Unread() == 0 then Panel.Toggle() return end
    if not frame then Build() end
    frame.inbox:Unread()
    Panel.Show("inbox")
end

function Panel.Hide()
    if not frame then return end
    frame.inbox:ResetList()
    frame:Hide()
    if preferred then
        _G["KerrLFGWindow"]:SetWidth(preferred)
        preferred = nil
    end
end
function Panel.Shown() return frame ~= nil and frame:IsShown() end
function Panel.View() return frame and frame.view or "inbox" end
function Panel.Toggle() if Panel.Shown() then Panel.Hide() else Panel.Show() end end

function Panel.Whispered(person)
    if not ns.Window.Shown() then ns.Toast.Show(person) return end
    if Panel.Shown() then Panel.Refresh() else Panel.Show("inbox") end
end

ns.Inspect.OnChange(function() Panel.Refresh() end)
