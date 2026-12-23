--[[
  Inspect: the GearScore of people who whispered the player and of the player's group. The client shows a player's
  gear only by inspecting a unit in reach (target, mouseover, focus, group), so a whisperer is inspected as soon as
  they are one - after the whisper, on target or mouseover change, when the group changes - and group members (always
  a unit) whenever they are in reach, asked again every RETRY s. One at a time; never in combat or while the inspect
  window is open; a known score is read again after REFRESH s; our inspect is cleared.
  Every inspect is read READS times (the client fills the gear in over a few seconds); a read counts when complete
  (every equipped slot's item loaded) and plausible (from level 50 at least MIN_ITEMS items - fewer means the
  inspect was cleared or not filled in yet); a later read with more items replaces it, one with fewer never does.
  An inspect someone else asked for (another addon, the player's own) is read too when it is of a whisperer or a
  group member. The client holds one inspect at a time: who it is is followed through secure hooks on NotifyInspect
  and ClearInspectPlayer, a read stops once the inspect is someone else's, and no new inspect is asked while a
  read runs. Someone whose inspect never answers (TIMEOUT) is left for BACKOFF s and the others come first: each
  round asks whoever was asked longest ago. Inspect.Why(name) -> why there is no score (for /klfg gs).
  Inspect.Get(name) -> { score, ilvl, level, spec (Talents.Inspected: name, points, split) } | nil;  Inspect.Own() -> the player's;  Inspect.Try();  Inspect.OnChange(fn(name))
]]
local _, ns = ...
local Inspect = {}
ns.Inspect = Inspect

local Plain = ns.Plain
local THROTTLE, TIMEOUT, REFRESH, CLEAR_AFTER, RETRY, MIN_ITEMS, BACKOFF = 1.5, 4, 300, 1.5, 5, 10, 30
local askedAt, silent = {}, {}   -- name -> when last asked; name -> when their inspect went unanswered
local READS = { 0.4, 0.6, 1, 1.5, 2.5 }
local scores, listeners = {}, {}
local pending, lastAsk = nil, -math.huge
local current, reading = nil, nil   -- whose inspect the client holds; the read running (guid)
local why = {}
function Inspect.Why(name) return name and why[ns.Inbox.Key(name)] end

local own, ownAt = nil, -math.huge
-- the player's own score and spec, read from their own gear (no inspect), at most every 5 s
function Inspect.Own()
    if GetTime() - ownAt > 5 then
        ownAt = GetTime()
        local r = ns.GearScore.Unit("player")
        own = r.count > 0 and { score = r.score, ilvl = r.ilvl, count = r.count, spec = ns.Talents.Own() } or nil
    end
    return own
end

function Inspect.Get(name) return name and scores[ns.Inbox.Key(name)] end
function Inspect.OnChange(fn) listeners[#listeners + 1] = fn end

local function GUID(unit)
    local ok, g = pcall(UnitGUID, unit)
    return ok and Plain(g, "string") or nil
end

local function Window() local f = _G["InspectFrame"] return f ~= nil and f:IsShown() end

local function Units()
    local u = { "target", "mouseover", "focus" }
    for i = 1, 4 do u[#u + 1] = "party" .. i end
    for i = 1, 40 do u[#u + 1] = "raid" .. i end
    return u
end

local function UnitOf(guid)
    for _, unit in ipairs(Units()) do if GUID(unit) == guid then return unit end end
end

local function Plausible(count, level) return count >= ((level or 0) >= 50 and MIN_ITEMS or 1) end

-- one read of the inspect; stored when complete, plausible and not worse than what is known; read again READS times
local function Read(name, guid, step)
    name = ns.Inbox.Key(name)
    local unit = UnitOf(guid)
    if not unit then why[name] = "no unit" reading = nil return end
    if current and current ~= guid then why[name] = "inspect taken by another" reading = nil return end
    reading = guid
    local r = ns.GearScore.Unit(unit)
    local ok, raw = pcall(UnitLevel, unit)
    local level = ok and Plain(raw, "number") or nil
    local old = scores[name]
    local fresh = old and old.guid == guid and GetTime() - old.at < (READS[1] + READS[2] + READS[3] + 1)
    if not r.complete then why[name] = "items loading (" .. r.count .. ")"
    elseif not Plausible(r.count, level) then why[name] = "too few items (" .. r.count .. ")" end
    if r.complete and Plausible(r.count, level) and not (fresh and r.count < old.count) then
        why[name] = nil
        if not (fresh and r.count == old.count and r.score == old.score) then
            scores[name] = { score = r.score, ilvl = r.ilvl, count = r.count, at = GetTime(), guid = guid,
                             level = level, spec = ns.Talents.Inspected() or (old and old.spec) }
            for _, fn in ipairs(listeners) do fn(name) end
        end
    end
    if READS[step] then
        C_Timer.After(READS[step], function() Read(name, guid, step + 1) end)
    else
        reading = nil
    end
end

local function Ask(p, unit)
    if InCombatLockdown() or Window() then return false end
    local key = ns.Inbox.Key(p.name)
    local known = scores[key]
    if known and GetTime() - known.at < REFRESH then return false end
    if pending and GetTime() - pending.at < TIMEOUT then return false end
    if pending then  -- the last one never answered
        silent[pending.name] = GetTime()
        why[pending.name] = "no answer to the inspect"
        pending = nil
    end
    if silent[key] and GetTime() - silent[key] < BACKOFF then return false end
    if reading then return false end
    if GetTime() - lastAsk < THROTTLE then return false end
    local ok, can = pcall(CanInspect, unit)
    if not (ok and Plain(can) == true) then why[key] = "out of reach" return false end
    why[key] = "asked"
    lastAsk = GetTime()
    askedAt[key] = GetTime()
    pending = { name = key, guid = p.guid, at = GetTime() }
    pcall(NotifyInspect, unit)
    return true
end

local function Members()
    local out = {}
    if not (IsInGroup and IsInGroup()) then return out end
    local raid = IsInRaid and IsInRaid()
    for i = 1, raid and 40 or 4 do
        local unit = (raid and "raid" or "party") .. i
        local name, guid = ns.Inbox.UnitName(unit), GUID(unit)
        if name and guid and not (UnitIsUnit and UnitIsUnit(unit, "player")) then
            out[#out + 1] = { p = { name = ns.Inbox.Key(name), guid = guid }, unit = unit, label = name }
        end
    end
    return out
end

-- whose inspect this is, when it is someone we score (a whisperer or a group member)
local function Wanted(guid)
    for _, p in ipairs(ns.Inbox.List()) do if p.guid == guid then return p.name end end
    for _, m in ipairs(Members()) do if m.p.guid == guid then return m.p.name end end
end

-- inspect the first whisperer, then the first group member, in reach who has no fresh score
function Inspect.Try()
    for _, p in ipairs(ns.Inbox.List()) do
        local unit = p.guid and UnitOf(p.guid)
        if unit and Ask(p, unit) then return true end
    end
    local members = Members()
    table.sort(members, function(a, b) return (askedAt[a.p.name] or 0) < (askedAt[b.p.name] or 0) end)
    for _, m in ipairs(members) do
        if Ask(m.p, m.unit) then return true end
    end
    return false
end

if type(NotifyInspect) == "function" then
    hooksecurefunc("NotifyInspect", function(unit) current = GUID(unit) end)
end
if type(ClearInspectPlayer) == "function" then
    hooksecurefunc("ClearInspectPlayer", function() current = nil end)
end

-- /klfg gs: each group member's score or why there is none
function Inspect.Report()
    local out = {}
    for _, m in ipairs(Members()) do
        local s = scores[m.p.name]
        out[#out + 1] = m.label .. ": " .. (s and ("GS " .. s.score .. " (" .. s.count .. " items)") or (why[m.p.name] or "not asked yet"))
    end
    return out
end

local events = CreateFrame("Frame")
for _, e in ipairs({ "INSPECT_READY", "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "GROUP_ROSTER_UPDATE" }) do
    pcall(events.RegisterEvent, events, e)
end
C_Timer.NewTicker(RETRY, function() if IsInGroup and IsInGroup() then Inspect.Try() end end)
events:SetScript("OnEvent", function(_, event, guid)
    if event ~= "INSPECT_READY" then Inspect.Try() return end
    guid = Plain(guid, "string")
    if not (pending and guid == pending.guid) then  -- someone else's inspect: read along when it is one of ours
        local name = guid and Wanted(guid)
        if name then Read(name, guid, 1) end
        return
    end
    local asked = pending
    pending = nil
    Read(asked.name, asked.guid, 1)
    local reads = 0
    for _, d in ipairs(READS) do reads = reads + d end
    C_Timer.After(reads + CLEAR_AFTER, function()
        if not pending and not Window() then pcall(ClearInspectPlayer) end
    end)
end)
