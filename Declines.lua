--[[
  Declines: answers to the player's group invitation from the client's system lines; a secret line (restricted
  moments) is left out.
  Declined (ERR_DECLINE_GROUP_S, "%s declines your group invitation."): counted per name in KerrLFGDB.declines,
  kept KEEP days. Busy (ERR_ALREADY_IN_GROUP_S, "%s is already in a group."): not stored here, only told.
  Declines.Count(name) -> n (0: never);  Declines.Add(name);  Declines.Read(text) -> name | nil;  Declines.Prune()
  Declines.Busy(text) -> name | nil;  Declines.Pattern(format) -> a Lua pattern capturing the name ("%s" or "%1$s")
  Declines.OnChange(fn(name));  Declines.OnBusy(fn(name, text))
]]
local _, ns = ...
local Declines = {}
ns.Declines = Declines

local Plain = ns.Plain
local KEEP = 30 * 86400
local listeners, busyListeners = {}, {}
local patterns = {}

local function Key(name)
    local short = name:gsub("%-.*$", "")
    return ns.Inbox.Key(short) == ns.Inbox.Key(name) and short or name
end
local function Store() return ns.db and ns.db.declines end

function Declines.OnChange(fn) listeners[#listeners + 1] = fn end
function Declines.OnBusy(fn) busyListeners[#busyListeners + 1] = fn end

function Declines.Count(name)
    local d = name and Store()
    local e = d and d[Key(name)]
    return e and e.n or 0
end

function Declines.Add(name)
    local d = Store()
    if not (d and name) then return end
    name = Key(name)
    local e = d[name] or { n = 0 }
    e.n, e.at = e.n + 1, time()
    d[name] = e
    for _, fn in ipairs(listeners) do fn(name) end
end

function Declines.Prune()
    local d, now = Store(), time()
    if not d then return end
    for name, e in pairs(d) do if not e.at or now - e.at > KEEP then d[name] = nil end end
end

function Declines.Pattern(format)
    local s = format:gsub("%%%d?%$?s", "\1")
    s = s:gsub("([%%%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
    return "^" .. s:gsub("\1", "(.+)") .. "$"
end

local function Match(text, global, fallback)
    text = Plain(text, "string")
    if not text then return nil end
    if not patterns[global] then
        local format = _G[global]
        patterns[global] = Declines.Pattern(type(format) == "string" and format or fallback)
    end
    return text:match(patterns[global])
end

function Declines.Read(text) return Match(text, "ERR_DECLINE_GROUP_S", "%s declines your group invitation.") end
function Declines.Busy(text) return Match(text, "ERR_ALREADY_IN_GROUP_S", "%s is already in a group.") end

local events = CreateFrame("Frame")
events:RegisterEvent("CHAT_MSG_SYSTEM")
events:SetScript("OnEvent", function(_, _, text)
    local name = Declines.Read(text)
    if name then Declines.Add(name) return end
    name = Declines.Busy(text)
    if name then for _, fn in ipairs(busyListeners) do fn(name, Plain(text, "string")) end end
end)
