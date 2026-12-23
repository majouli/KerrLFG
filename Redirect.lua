--[[
  Redirect: whispers with people in KerrLFG's list stay out of the chat frames while KerrLFG's own chat is on
  (KerrLFGDB.chat) and the redirect is on (KerrLFGDB.redirect) - through the chat's message filter, the public way to
  hide a line (no hook on Blizzard's chat). Incoming: the people Inbox counts (Inbox.Listed); outgoing: people
  already in the list. A secret sender (chat lockdown) is never hidden. When in doubt a whisper stays visible: an
  incoming one is hidden only while KerrLFG shows it itself (Notify.WhisperCounts: the window open, or a toast).
  The way the player last wrote someone decides: a whisper sent from KerrLFG (Redirect.Sent, before it goes out)
  keeps the conversation local (its echo: the same text, or within ECHO s the same text around its links - the
  server may change those); one the player sent another way (/w, a chat addon's messenger) is their explicit
  whisper - from then on nothing of that person is hidden, until the player writes them from KerrLFG again.
  Redirect.On() -> both switches on;  Redirect.Hides(event, author, text) -> true when the line stays out of the chat
  Redirect.Reset(name) clears the previous conversation's routing on a new request.
  Redirect.Sent(name, text);  Redirect.Explicit(name) (the player whispers them in the game chat from KerrLFG's
  menu);  Redirect.External(name) -> the player whispers them outside KerrLFG
  Redirect.Report() -> lines for /klfg chat: registered, lines seen, lines hidden (by lineID - the filter runs once per
  chat frame), the people in the game chat
]]
local _, ns = ...
local Redirect = {}
ns.Redirect = Redirect

local Plain = ns.Plain

function Redirect.On()
    local db = ns.db
    return db ~= nil and db.chat ~= false and db.redirect ~= false
end

local ECHO = 5
local sent, external = {}, {}
local Key = ns.Inbox.Key

-- a line without its links (the server may change or strip those): what is left must match for an echo
local function Bare(text)
    if not text then return nil end
    local t = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h.-|h", ""):gsub("%[.-%]", "")
    return (t:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end

function Redirect.Reset(name)
    local key = Key(name)
    sent[key], external[key] = nil, nil
end

function Redirect.Sent(name, text)
    if not name then return end
    sent[Key(name)] = { text = text, at = GetTime() }
    external[Key(name)] = nil
end

function Redirect.Explicit(name)
    if not name then return end
    sent[Key(name)] = nil
    external[Key(name)] = true
end

function Redirect.External(name) return name ~= nil and external[Key(name)] == true end

function Redirect.Hides(event, author, text)
    if not Redirect.On() then return false end
    local name = Plain(author, "string")
    if not name or name == "" then return false end
    local key = Key(name)
    if event == "CHAT_MSG_WHISPER_INFORM" then
        local mine = sent[key]
        local body = Plain(text, "string")
        local echo = mine and GetTime() - mine.at < ECHO and (body == mine.text
            or ((mine.text or ""):find("|H", 1, true) and Bare(body) == Bare(mine.text)))
        if not echo then
            external[key] = true   -- the player wrote them another way
            return false
        end
        return ns.Inbox.Get(name) ~= nil
    end
    return ns.Inbox.Listed(name) and not external[key] and ns.Notify.WhisperCounts() and not ns.Panel.Filtered(name)
end

local registered, seen, hidden = false, 0, 0
local lines, order = {}, {}   -- lineID -> hidden: one answer per line for every chat frame that asks

local function Filter(_, event, text, author, ...)
    local id = Plain(select(9, ...), "number")  -- arg11, the line ID
    if id and lines[id] ~= nil then return lines[id] end
    local hide = Redirect.Hides(event, author, text)
    seen = seen + 1
    if hide then hidden = hidden + 1 end
    if id then
        lines[id] = hide
        order[#order + 1] = id
        if #order > 50 then lines[table.remove(order, 1)] = nil end
    end
    return hide
end

function Redirect.Report()
    return { "redirect " .. (Redirect.On() and "on" or "off") .. ", filter " .. (registered and "registered" or "NOT registered"),
             seen .. " whisper lines seen, " .. hidden .. " hidden",
             "in the game chat: " .. (next(external) and table.concat((function()
                 local t = {} for n in pairs(external) do t[#t + 1] = n end table.sort(t) return t end)(), ", ") or "nobody") }
end

local util = _G["ChatFrameUtil"]
local add = _G["ChatFrame_AddMessageEventFilter"] or (util and util.AddMessageEventFilter)
if add then
    registered = pcall(add, "CHAT_MSG_WHISPER", Filter) and pcall(add, "CHAT_MSG_WHISPER_INFORM", Filter)
end
