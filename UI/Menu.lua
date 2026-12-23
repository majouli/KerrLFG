--[[
  Menu: the right-click menus, in the game's own menu style (MenuUtil). What they offer depends on the player:
  a player's listing can be invited (alone, leader or assistant) or suggested to the leader (a plain member).
  Menu.Entry(owner, entry) - a listing: ask to join (groups), invite / suggest (players), write in KerrLFG, whisper in
  the game chat (an explicit whisper: it and the answers stay in the game chat)
  Menu.Person(owner, name) - a whisperer: reply in KerrLFG, whisper in the game chat, invite / suggest, who, remove
  Menu.Items(entry | nil, name) -> { { text, fn, disabled? }... }  (what the menus show; for the tests)
]]
local _, ns = ...
local Menu = {}
ns.Menu = Menu

local function InviteText()
    return ns.Actions.InviteMode() == "suggest" and ns.L.suggestInvite or ns.L.invite
end

local function Refresh() if ns.Window then ns.Window.Refresh() end end

function Menu.Items(entry, name)
    local L, A = ns.L, ns.Actions
    local items = {}
    local function Add(text, fn, disabled) items[#items + 1] = { text = text, fn = fn, disabled = disabled } end
    if entry then
        if not ns.Inbox.Joined(entry.leader) then
            if entry.solo then
                Add(InviteText(), function() A.Invite(entry) Refresh() end, entry.self or A.Blocked(entry.leader))
            else
                Add(L.ask, function() A.Ask(entry) Refresh() end, entry.self or A.Asked(entry))
            end
        end
        if not ns.Inbox.WhisperOnly(entry.leader) then
            Add(entry.solo and L.whisperLocal or L.whisperLeader, function() ns.Whisper.Open(entry.leader) end)
        end
        Add(L.whisperGame, function() ns.Whisper.Open(entry.leader, nil, nil, true) end)
    else
        Add(L.reply, function()
            if ns.db.chat ~= false then ns.Panel.Chat(name) else ns.Whisper.Open(name) end
        end)
        Add(L.whisperGame, function() ns.Whisper.Open(name, nil, nil, true) end)
        Add(InviteText(), function() A.InviteName(name) end, A.Blocked(name))
        Add(L.remove, function() ns.Inbox.Remove(name) ns.Window.Refresh() end)
    end
    return items
end

local function Open(owner, title, items)
    if not (MenuUtil and MenuUtil.CreateContextMenu) then return false end
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle(title)
        for _, it in ipairs(items) do
            local b = root:CreateButton(it.text, it.fn)
            if it.disabled then b:SetEnabled(false) end
        end
    end)
    return true
end

function Menu.Entry(owner, entry)
    if not Open(owner, entry.leader, Menu.Items(entry)) then ns.Whisper.Open(entry.leader) end
end

function Menu.Person(owner, name)
    if not Open(owner, name, Menu.Items(nil, name)) then ns.Whisper.Open(name) end
end
