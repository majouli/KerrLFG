--[[
  Actions: what a click on an entry does - ask a group's leader to join (one whisper from the template), write a
  player (one whisper from the player template) - with db.askSend off both open the whisper box with the text, to
  edit -, invite a player, whisper anyone (Whisper.lua's box sends through Actions.Send). Only from the player's clicks.
  Actions.Ask(e) -> sent;  Actions.Write(e) -> sent;  Actions.Wrote(e) -> bool;  Actions.Invite(e) -> done;  Actions.Send(name, text, explicit?, onRequest?) -> sent;  Actions.Asked(e) -> bool
  Actions.InviteMode() -> "invite" (solo, leader or assistant) | "suggest" (a plain member: the server turns the
  invite into a suggestion to the leader);  Actions.InviteName(name) -> done
  Actions.Message(e, kind?) -> the template (kind "player": the player template) filled: {role} the roles explicitly offered
  by this character (else none), {class}, {level} (the player's), {dungeon} (the entry's activity), {name} (theirs).
  The defaults are short English lines (Actions.ASK / Actions.PLAYER) with English role and class words; a template
  the player wrote gets them in the client's language.
]]
local _, ns = ...
local Actions = {}
ns.Actions = Actions

local asked, wrote = {}, {}
Actions.ASK = "hi, {level} {class} {role}, inv?"
Actions.PLAYER = "hi, want to join our group?"
local ROLE_EN = { tank = "tank", healer = "heal", dps = "dps" }
local MAX = 255

function Actions.Pending(name)
    local p = ns.Inbox.Get(name)
    return p and p.invitation
end

function Actions.Blocked(name)
    return ns.Inbox.Joined(name) or Actions.Pending(name) ~= nil
end

function Actions.Asked(e)
    if e.solo then return Actions.Blocked(e.leader) end
    return ns.Inbox.Joined(e.leader) or (asked[e.key] == true and not ns.Inbox.WhisperOnly(e.leader))
end

function Actions.Status(name)
    local L = ns.L
    if ns.Inbox.Joined(name) then return L.inParty, "good" end
    local p = ns.Inbox.Get(name)
    if not p then return nil end
    if p.grouped then return L.busy, "warn" end
    if p.invitation then return p.invitation == "suggest" and L.suggested or L.invited, "info" end
    if p.declined then return L.inviteDeclined, "bad" end
    if p.waiting then return L.contacted, "warn" end
    if p.replied then return L.answered, "good" end
    return nil
end

function Actions.InviteLabel(name)
    if Actions.Blocked(name) then return Actions.Status(name) end
    return Actions.InviteMode() == "suggest" and ns.L.suggest or ns.L.invite
end

local function Locked()
    return C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() == true
end

-- explicit: the player's whisper in the game chat - it and the answers are not kept in KerrLFG's chat
function Actions.Send(name, text, explicit, onRequest)
    text = text and ns.Links.Sendable(text)
    if not (name and text) or text == "" or #text > MAX or Locked() then return false end
    if not (C_ChatInfo and C_ChatInfo.SendChatMessage) then return false end
    if onRequest then ns.Inbox.Request(name) end
    explicit = explicit or ns.Inbox.WhisperOnly(name)
    if explicit then ns.Redirect.Explicit(name) else ns.Redirect.Sent(name, text) end
    C_ChatInfo.SendChatMessage(text, "WHISPER", nil, name)
    if explicit then return true end
    if onRequest then onRequest() end
    ns.Inbox.Mine(name, text)
    if ns.Panel and ns.Window and ns.Window.Shown() then ns.Panel.Wrote(name) ns.Window.Refresh() end
    return true
end

function Actions.Offers()
    if type(_G["KerrLFGOffers"]) ~= "table" then _G["KerrLFGOffers"] = {} end
    return _G["KerrLFGOffers"]
end

local function Roles(english)
    local L, offers = ns.L, Actions.Offers()
    local out = {}
    for _, r in ipairs({ "tank", "healer", "dps" }) do
        if offers[r] then out[#out + 1] = english and ROLE_EN[r] or L["role_" .. r] end
    end
    return table.concat(out, "/")
end

function Actions.Message(e, kind)
    local player = kind == "player"
    local tpl = ns.db and (player and ns.db.playerTemplate or ns.db.template)
    local english = not tpl or tpl == ""
    if english then tpl = player and Actions.PLAYER or Actions.ASK end
    local _, class = UnitClass("player")
    local className = english and class and class:lower() or ns.Data.ClassName(class)
    local fill = { role = Roles(english), class = className, level = tostring(UnitLevel("player") or ""),
                   dungeon = e.activity or "", name = (e.leader or ""):gsub("%-.*$", "") }
    local text = tpl:gsub("{(%a+)}", function(k) return fill[k] end)
    return (text:gsub("%s%s+", " "):gsub("^%s+", ""):gsub("%s+([%?!%.,])", "%1"):gsub(",,", ","))
end

local function Request(e, history, kind)
    local text = Actions.Message(e, kind)
    local function Sent() history[e.key] = true end
    if ns.db and ns.db.askSend == false then
        ns.Whisper.Open(e.leader, text, Sent)
        return false
    end
    return Actions.Send(e.leader, text, false, Sent)
end

function Actions.Ask(e)
    if not e or e.solo or Actions.Asked(e) then return false end
    return Request(e, asked)
end

function Actions.Wrote(e) return wrote[e.key] == true and not ns.Inbox.WhisperOnly(e.leader) end

function Actions.Write(e)
    if not e or not e.solo or ns.Inbox.Joined(e.leader) then return false end
    return Request(e, wrote, "player")
end

function Actions.InviteMode()
    if IsInGroup and IsInGroup() and not (UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")) then
        return "suggest"
    end
    return "invite"
end

function Actions.InviteName(name)
    if not name or Actions.Blocked(name) or not (C_PartyInfo and C_PartyInfo.InviteUnit) then return false end
    local mode = Actions.InviteMode()
    local ok, sent = pcall(C_PartyInfo.InviteUnit, name)
    if not ok or sent == false then return false end
    ns.Inbox.Invited(name, mode)
    ns.Window.Refresh()
    return true
end

function Actions.Invite(e)
    return e and e.solo and Actions.InviteName(e.leader) or false
end

function Actions.Suggested(e) return Actions.Pending(e.leader) == "suggest" end
