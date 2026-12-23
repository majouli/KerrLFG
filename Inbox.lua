--[[
  Inbox: the player's whisper conversations - one person per name, newest first, at most MAX, excluding drafts from expiry when the last line
  is older than KEEP (10 min): who
  whispered the player, and whom the player wrote from KerrLFG (Inbox.Mine; whispers written in the chat update
  only people already listed). A person's state: waiting (the player wrote last, no answer yet), replied (they
  answered after the player wrote), else plain; grouped (an invitation met "already in a group") until they write
  again or are invited again. In a chat lockdown
  (instances, encounters) the sender and text arrive secret: such whispers are left out.
  What is known of a person: the class from the whisper's GUID; level, zone and roles from a listing of theirs in
  the last search (Info), else their application to the player's listing, else what an inspect gave.
  Inbox.List() -> { person... } (person: name, short, guid, class, text (the last line, either way), mine (it is
  the player's), at (GetTime), count (their whispers), unread, waiting, replied, intent (Intent.Read of their last
  line), roles (every role their whispers named), lines (the conversation, oldest first, at most LINES:
  { text, mine, system, at, clock ("HH:MM") }; the player's own line sent from KerrLFG and echoed by the client is kept once))
  Inbox.Get(name) -> person | nil
  Inbox.Mine(name, text, guid) -> person (the player wrote them)
  Inbox.Busy(name, text) -> person | nil (only someone listed: grouped, the client's line as a system line)
  Inbox.Info(name) -> { level, class, area, offers } | nil;  Inbox.Unread() -> n;  Inbox.Read(list?) (those, else all)
  Inbox.RoleOf(name) -> the one role they offered ("tank" | "healer" | "dps"; kept after they joined) | nil
  Only whispers of people in the group finder count: listed in the last search (alone or in a group), applying to
  the player's listing, or already in the list (the player wrote them from KerrLFG); other whispers stay chat only.
  Inbox.Listed(name) -> true when such a person. Joining ends the conversation until a fresh request after leaving.
  Inbox.WhisperOnly(name) -> bool; Inbox.Request(name) resumes a former member's recruitment.
  Inbox.UnitName(unit) -> name (realm or surname read from UnitName's second value), alt | nil
  Inbox.Remove(name);  Inbox.Clear();  Inbox.DropGroup() (whoever is in the player's group now leaves the list; run on
  each roster change, again AGAIN s later and when a group member's name loads - a new member's name can still be
  unknown at the roster change)
   Inbox.OnWhisper(fn(person))  (each new whisper, after the list changed)
]]
local _, ns = ...
local Inbox = {}
ns.Inbox = Inbox

local Plain = ns.Plain
local MAX, KEEP, LINES, ECHO, AGAIN = 60, 600, 50, 3, 2
local people, listeners = {}, {}
local joined, closed = {}, {}
local remembered = {}  -- realm key -> the roles they offered, kept when they join the group

local function Draft(p) return p.draft and p.draft:find("%S") end

local function Trim()
    if #people <= MAX then return end
    for i = #people, 2, -1 do
        if not Draft(people[i]) then table.remove(people, i) return end
    end
    table.remove(people)
end
function Inbox.List()
    for i = #people, 1, -1 do
        if not Draft(people[i]) and GetTime() - people[i].at > KEEP then table.remove(people, i) end
    end
    return people
end
function Inbox.OnWhisper(fn) listeners[#listeners + 1] = fn end

function Inbox.Unread()
    local n = 0
    for _, p in ipairs(Inbox.List()) do if p.unread then n = n + 1 end end
    return n
end

function Inbox.Read(list) for _, p in ipairs(list or people) do p.unread = false end end
function Inbox.Clear() people = {} end

local function Short(name) return (name:gsub("%-.*$", "")) end

-- A bare name belongs to the local realm. A full name from another realm stays distinct.
function Inbox.Key(name)
    if name:find("-", 1, true) then return name end
    local realm = GetNormalizedRealmName and Plain(GetNormalizedRealmName(), "string")
    return realm and realm ~= "" and (name .. "-" .. realm) or name
end

-- the realms the client names: the player's own and its connected ones
local function Realms()
    local out = {}
    local own = GetNormalizedRealmName and Plain(GetNormalizedRealmName(), "string")
    if own then out[own] = true end
    local ok, list = pcall(GetAutoCompleteRealms or function() return nil end)
    for _, r in ipairs(ok and type(list) == "table" and list or {}) do
        r = Plain(r, "string")
        if r then out[r] = true end
    end
    return out
end

-- UnitName's second value is a realm only when it names one of the client's realms; else it is the character's
-- surname (names of two words: "Night", "Tharok" -> "Night Tharok", as listings and whispers write them).
-- alt: the other reading ("Night-Tharok" / "Night Tharok") | nil
function Inbox.UnitName(unit)
    local ok, raw, rawSecond = pcall(UnitName, unit)
    local name = ok and Plain(raw, "string")
    local second = ok and Plain(rawSecond, "string")
    if not name then return nil end
    if not second or second == "" then return name end
    local realm, surname = name .. "-" .. second, name .. " " .. second
    if Realms()[second] then return realm, surname end
    return surname, realm
end

function Inbox.Display(name)
    local short = Short(name)
    return Inbox.Key(short) == Inbox.Key(name) and short or name
end

function Inbox.Label(p) return Inbox.Display(p.name) end

local function Find(name)
    for i, p in ipairs(people) do if p.name == name then return i, p end end
    local key = Inbox.Key(name)
    for i, p in ipairs(people) do if Inbox.Key(p.name) == key then return i, p end end
end

function Inbox.Get(name)
    name = Plain(name, "string")
    if not name then return nil end
    local _, p = Find(name)
    return p
end

-- a line of the conversation; the client's echo of a line the player just sent from KerrLFG is not a second one
local function Line(p, text, mine, system)
    p.lines = p.lines or {}
    local last = p.lines[#p.lines]
    if mine and last and last.mine and last.text == text and GetTime() - last.at < ECHO then return end
    local ok, clock = pcall(date, "%H:%M")
    p.lines[#p.lines + 1] = { text = text, mine = mine, system = system, at = GetTime(), clock = ok and clock or "" }
    while #p.lines > LINES do table.remove(p.lines, 1) end
end

function Inbox.Offers(p, info)
    local roles = {}
    for r in pairs(p and p.roles or {}) do roles[r] = true end
    if next(roles) then return roles end
    for r, on in pairs(info and info.offers or {}) do
        if on and not (p and p.withdrawn and p.withdrawn[r]) then roles[r] = true end
    end
    return roles
end

function Inbox.RoleOf(name)
    local roles = remembered[Inbox.Key(name)] or Inbox.Offers(Inbox.Get(name), Inbox.Info(name))
    local one, n = nil, 0
    for r in pairs(roles) do one, n = r, n + 1 end
    return n == 1 and one or nil
end

function Inbox.Remove(name)
    local i = Find(name)
    if i then table.remove(people, i) end
end

local function Applicants()
    local LFG = C_LFGList
    if not (LFG and LFG.GetApplicants and LFG.GetApplicantMemberInfo) then return nil end
    local ok, ids = pcall(LFG.GetApplicants)
    if ok then return Plain(ids, "table") end
end

local function ApplicationIDs()
    local ids = {}
    for _, raw in ipairs(Applicants() or {}) do
        local id = Plain(raw, "number")
        if id then ids[id] = true end
    end
    return ids
end

local function Applicant(name, key, previous)
    local LFG = C_LFGList
    for _, rawID in ipairs(Applicants() or {}) do
        local id = Plain(rawID, "number")
        if id and not (previous and previous[id]) then
            for i = 1, 5 do
                local okM, raw, class, _, level, _, _, tank, healer, dps = pcall(LFG.GetApplicantMemberInfo, id, i)
                local n = okM and Plain(raw, "string") or nil
                if not n then break end
                if n == name or Inbox.Key(n) == key then
                    return { level = Plain(level, "number"), class = Plain(class, "string"),
                             offers = { tank = Plain(tank) == true or nil, healer = Plain(healer) == true or nil,
                                        dps = Plain(dps) == true or nil } }
                end
            end
        end
    end
    return nil
end

local function Listing(name)
    local key = Inbox.Key(name)
    for _, e in ipairs(ns.Search.Entries()) do
        if not e.delisted then
            local leader = Inbox.Key(e.leader) == key
            if leader and e.solo then return e end
            for _, m in ipairs(e.members) do
                if (leader and m.leader) or (m.name and Inbox.Key(m.name) == key) then return m end
            end
            if leader then return { area = e.area } end
        end
    end
    return Applicant(name, key)
end

-- Keep facts for the lifetime of this conversation. Offers belong to the current listing.
local function Facts(p, info)
    if p and info then
        p.level, p.class, p.area = info.level or p.level, info.class or p.class, info.area or p.area
    end
end

function Inbox.Info(name)
    local _, p = Find(name)
    local info = Listing(name)
    Facts(p, info)
    local seen = ns.Inspect and ns.Inspect.Get(name)
    if not (p or info or seen) then return nil end
    return { level = (info and info.level) or (seen and seen.level) or (p and p.level),
             class = (info and info.class) or (p and p.class), area = (info and info.area) or (p and p.area),
             offers = info and info.offers, lastArea = p and p.area and not (info and info.area) }
end

function Inbox.Joined(name) return name and joined[Inbox.Key(name)] == true end
function Inbox.WhisperOnly(name) return name and closed[Inbox.Key(name)] ~= nil end

function Inbox.Request(name)
    local key = Inbox.Key(name)
    if closed[key] and not joined[key] then
        closed[key] = nil
        ns.Redirect.Reset(name)
    end
end

function Inbox.Listed(name)
    name = Plain(name, "string")
    if not name or name == "" then return false end
    local key = Inbox.Key(name)
    if joined[key] then return false end
    if closed[key] then
        if not Applicant(name, key, closed[key]) then return false end
        Inbox.Request(name)
        return true
    end
    Inbox.List()
    return Find(name) ~= nil or Listing(name) ~= nil
end

local function ClassOf(guid)
    guid = Plain(guid, "string")
    if not (guid and GetPlayerInfoByGUID) then return nil end
    local ok, _, class = pcall(GetPlayerInfoByGUID, guid)
    return ok and Plain(class, "string") or nil
end

function Inbox.Add(name, text, guid)
    name = Plain(name, "string")
    if not name or name == "" then return nil end
    local i, p = Find(name)
    if i then table.remove(people, i) end
    p = p or { name = name, short = Short(name), count = 0 }
    if name:find("-", 1, true) then p.name = name end  -- the full name wins over a short one
    p.text, p.mine = Plain(text, "string") or "", false
    p.at, p.count, p.unread = GetTime(), p.count + 1, true
    p.replied, p.waiting, p.grouped = p.replied == true or p.waiting == true, false, nil
    Line(p, p.text, false)
    p.intent = ns.Intent.Read(p.text)
    p.roles = p.roles or {}
    if p.intent.only then wipe(p.roles) end
    p.withdrawn = p.withdrawn or {}
    for r in pairs(p.intent.withdrawn) do p.roles[r], p.withdrawn[r] = nil, true end
    for r in pairs(p.intent.roles) do p.roles[r], p.withdrawn[r] = true, nil end
    p.guid = p.guid or Plain(guid, "string")
    p.class = p.class or ClassOf(guid)
    Facts(p, Listing(name))
    table.insert(people, 1, p)
    Trim()
    for _, fn in ipairs(listeners) do fn(p) end
    return p
end

function Inbox.Mine(name, text, guid)
    name = Plain(name, "string")
    if not name or name == "" then return nil end
    local i, p = Find(name)
    if i then table.remove(people, i) end
    p = p or { name = name, short = Short(name), count = 0 }
    p.text, p.mine = Plain(text, "string") or "", true
    Line(p, p.text, true)
    p.at, p.waiting, p.replied = GetTime(), true, false
    p.guid = p.guid or Plain(guid, "string")
    p.class = p.class or ClassOf(guid)
    Facts(p, Listing(name))
    table.insert(people, 1, p)
    Trim()
    return p
end

function Inbox.Invited(name, mode)
    Inbox.Request(name)
    local p = Inbox.Get(name)
    if not p then
        p = { name = name, short = Short(name), count = 0, text = "", lines = {}, roles = {} }
        Facts(p, Listing(name))
        table.insert(people, 1, p)
        Trim()
    end
    p.invitedRoles = Inbox.Offers(p, Inbox.Info(name))
    p.invitation, p.declined, p.grouped, p.at = mode, nil, nil, GetTime()
    return p
end

function Inbox.Busy(name, text)
    local p = Inbox.Get(name)
    if not p then return nil end
    p.invitation, p.grouped = nil, true
    if text and text ~= "" then Line(p, text, false, true) end
    return p
end

local function GroupNames()
    local guids, names = {}, {}
    local units = {}
    for i = 1, 4 do units[#units + 1] = "party" .. i end
    for i = 1, 40 do units[#units + 1] = "raid" .. i end
    for _, unit in ipairs(units) do
        local ok, g = pcall(UnitGUID, unit)
        g = ok and Plain(g, "string") or nil
        if g then guids[g] = true end
        local n, alt = Inbox.UnitName(unit)
        if n then names[Inbox.Key(n)] = true end
        if alt then names[Inbox.Key(alt)] = true end
    end
    return guids, names
end

function Inbox.DropGroup()
    if not (IsInGroup and IsInGroup()) then wipe(remembered) wipe(joined) return false end
    local guids, names = GroupNames()
    for k in pairs(remembered) do if not names[k] then remembered[k] = nil end end
    local dropped = false
    for i = #people, 1, -1 do
        local p = people[i]
        if (p.guid and guids[p.guid]) or names[Inbox.Key(p.name)] then
            names[Inbox.Key(p.name)] = true
            remembered[Inbox.Key(p.name)] = Inbox.Offers(p, Inbox.Info(p.name))
            table.remove(people, i)
            dropped = true
        end
    end
    -- A cached application can outlive the join. Share one snapshot across this roster update.
    local previous
    for key in pairs(names) do
        if not joined[key] then
            previous = previous or ApplicationIDs()
            closed[key] = previous
        end
    end
    joined = names
    return dropped
end

local events = CreateFrame("Frame")
events:RegisterEvent("CHAT_MSG_WHISPER")
events:RegisterEvent("GROUP_ROSTER_UPDATE")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("CHAT_MSG_WHISPER_INFORM")
events:RegisterEvent("UNIT_NAME_UPDATE")
local function Regroup()
    if Inbox.DropGroup() and ns.Window then ns.Window.Refresh() end
end
events:SetScript("OnEvent", function(_, event, text, sender, ...)
    if event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD" then
        Inbox.DropGroup()
        if ns.Window then ns.Window.Refresh() end
        if C_Timer then C_Timer.After(AGAIN, Regroup) end
        return
    end
    if event == "UNIT_NAME_UPDATE" then
        local unit = Plain(text, "string")
        if unit and (unit:find("^party%d") or unit:find("^raid%d")) then Regroup() end
        return
    end
    local guid = select(10, ...)
    if event == "CHAT_MSG_WHISPER_INFORM" then
        local name = Plain(sender, "string")
        if name and Find(name) and not ns.Redirect.External(name) then
            Inbox.Mine(name, text, guid)
            if ns.Panel then ns.Panel.Refresh() end
        end
        return
    end
    if Inbox.Listed(sender) and not ns.Redirect.External(Plain(sender, "string")) then Inbox.Add(sender, text, guid) end
end)
