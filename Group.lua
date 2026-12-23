--[[
  Group: the player's own group as data - its members and the make-up it should have.
  Group.Members() -> { member... } (empty while alone);  member: name, class, level, role ("tank" | "healer" |
    "dps" | nil), guessed (the role is the one they offered, Inbox.RoleOf - not one assigned), leader, online
  Group.Target() -> { size, slots = { tank, healer, dps }, name?, activity? (its ID) } - the size of the player's listing (else of the one
    dungeon picked, else 5 in a party, the next raid size in a raid) and the usual make-up for it (Data.Slots)
]]
local _, ns = ...
local Group = {}
ns.Group = Group

local Plain = ns.Plain
local ROLE = { TANK = "tank", HEALER = "healer", DAMAGER = "dps" }

local function Read(unit)
    local name, alt = ns.Inbox.UnitName(unit)
    if not name then return nil end
    local _, class = UnitClass(unit)
    local okL, level = pcall(UnitLevel, unit)
    local okR, role = pcall(UnitGroupRolesAssigned or function() return nil end, unit)
    local okLead, leader = pcall(UnitIsGroupLeader, unit)
    local okOn, online = pcall(UnitIsConnected or function() return true end, unit)
    local m = { online = not (okOn and Plain(online) == false), name = name, class = Plain(class, "string"),
                level = okL and Plain(level, "number") or nil, role = okR and ROLE[Plain(role, "string") or ""] or nil,
                leader = okLead and Plain(leader) == true, me = (unit == "player" or (UnitIsUnit and UnitIsUnit(unit, "player"))) and true or nil }
    if not m.role and not m.me then
        m.role = ns.Inbox.RoleOf(name) or (alt and ns.Inbox.RoleOf(alt))
        m.guessed = m.role ~= nil
    end
    return m
end

function Group.Members()
    local out = {}
    if not (IsInGroup and IsInGroup()) then return out end
    if IsInRaid and IsInRaid() then
        for i = 1, 40 do
            local m = Read("raid" .. i)
            if m then out[#out + 1] = m end
        end
    else
        out[1] = Read("player")
        for i = 1, 4 do
            local m = Read("party" .. i)
            if m then out[#out + 1] = m end
        end
    end
    return out
end

local function Listed()
    local LFG = C_LFGList
    if not (LFG and LFG.HasActiveEntryInfo and LFG.GetActiveEntryInfo) then return nil end
    local ok, has = pcall(LFG.HasActiveEntryInfo)
    if not (ok and Plain(has) == true) then return nil end
    local okE, e = pcall(LFG.GetActiveEntryInfo)
    local ids = okE and type(e) == "table" and Plain(e.activityIDs, "table") or nil
    local id = ns.Results.ActivityID(ids, ns.db and ns.db.activities)
    return id and ns.Data.Activity(id) or nil
end

local function Picked()
    local only
    for id in pairs(ns.db and ns.db.activities or {}) do
        if only then return nil end
        only = id
    end
    return only and ns.Data.Activity(only) or nil
end

function Group.Target()
    local a = Listed() or Picked()
    local size = a and a.size
    if not size then size = (IsInRaid and IsInRaid()) and math.max(#Group.Members(), 10) or 5 end
    return { size = size, slots = ns.Data.Slots(size), name = a and (a.short or a.name), activity = a and a.id }
end
