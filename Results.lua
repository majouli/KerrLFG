--[[
  Results: one listing of the last search read into a plain table (secret values left out). A listing whose
  leader's name is secret (restricted moments) is not read at all: nothing could be done with it.
  Results.Read(id) -> entry | nil
    entry = { id, key (party or leader), solo, leader, comment, area (the leader's zone), age (s listed when read), readAt (GetTime),
              activities { ids }, activity (selected dungeon), names { [id] = name }, size, members { { class, level, role, leader } },
              have { tank, healer, dps }, open { tank, healer, dps } (groups: free slots by size),
              offers { tank, healer, dps } (players: roles they offer), level (players: theirs, groups: the members' mean), class (players),
              friend, guild, delisted, self, bosses (defeated count) }
]]
local _, ns = ...
local Results = {}
ns.Results = Results

local Plain = ns.Plain
local LFG = C_LFGList

local ROLE = { TANK = "tank", HEALER = "healer", DAMAGER = "dps" }

local function Member(id, i)
    local p = LFG.GetSearchResultPlayerInfo and LFG.GetSearchResultPlayerInfo(id, i)
    if type(p) ~= "table" then return nil end
    local roles = Plain(p.lfgRoles, "table")
    return {
        name = Plain(p.name, "string"),
        class = Plain(p.classFilename, "string"),
        level = Plain(p.level, "number"),
        role = ROLE[Plain(p.assignedRole, "string") or ""],
        leader = Plain(p.isLeader, "boolean") == true,
        area = Plain(p.areaName, "string"),
        offers = roles and { tank = Plain(roles.tank) == true, healer = Plain(roles.healer) == true,
                             dps = Plain(roles.dps) == true } or nil,
    }
end

local function Count(v) return Plain(v, "number") or 0 end

function Results.ActivityID(ids, picks)
    local first
    for _, raw in ipairs(ids or {}) do
        local id = Plain(raw, "number")
        first = first or id
        if id and picks and picks[id] then return id end
    end
    return first
end

-- Full names in listing order within each set, with the selected matches first.
function Results.DungeonNames(e, picks)
    local names, rest = {}, {}
    for _, id in ipairs(e.activities or {}) do
        local name = e.names and e.names[id]
        if name and name ~= "" then
            local dest = picks and picks[id] and names or rest
            dest[#dest + 1] = name
        end
    end
    local matched = #names
    for _, name in ipairs(rest) do names[#names + 1] = name end
    if #names == 0 and e.activity and e.activity ~= "" then names[1] = e.activity end
    return names, matched
end

function Results.Select(e, picks)
    local id = Results.ActivityID(e.activities, picks)
    if e.open and e.activityID == id then return end
    local a = id and ns.Data.Activity(id)
    e.activityID, e.activity, e.size = id, a and (a.short or a.name) or "", a and a.size or 5
    local slots = ns.Data.Slots(e.size)
    -- free by role, never more than the free places (a full group has none, whatever its make-up)
    local free = math.max(0, e.size - e.numMembers)
    e.open = { tank = math.min(free, math.max(0, slots.tank - e.have.tank)),
               healer = math.min(free, math.max(0, slots.healer - e.have.healer)),
               dps = math.min(free, math.max(0, slots.dps - e.have.dps)) }
end

function Results.Read(id)
    local info = LFG and LFG.GetSearchResultInfo and LFG.GetSearchResultInfo(id)
    if type(info) ~= "table" then return nil end
    local leader = Plain(info.leaderName, "string")
    if not leader then return nil end
    local n = Plain(info.numMembers, "number") or 1
    local e = {
        id = id, leader = leader, solo = n <= 1,
        comment = Plain(info.comment, "string") or "",
        age = Plain(info.age, "number") or 0, readAt = GetTime(),
        activities = Plain(info.activityIDs, "table") or {},
        friend = Count(info.numBNetFriends) + Count(info.numCharFriends) > 0,
        guild = Count(info.numGuildMates) > 0,
        delisted = Plain(info.isDelisted) == true,
        self = Plain(info.hasSelf) == true,
        members = {},
        have = { tank = 0, healer = 0, dps = 0 },
    }
    e.key = Plain(info.partyGUID, "string") or leader
    e.numMembers, e.names = n, {}
    for _, aid in ipairs(e.activities) do
        local a = ns.Data.Activity(aid)
        if a then e.names[aid] = a.name end
    end
    for i = 1, n do
        local m = Member(id, i)
        if m then e.members[#e.members + 1] = m end
    end
    local counts = LFG.GetSearchResultMemberCounts and LFG.GetSearchResultMemberCounts(id)
    if type(counts) == "table" then
        e.have = { tank = Count(counts.TANK), healer = Count(counts.HEALER), dps = Count(counts.DAMAGER) }
    else
        for _, m in ipairs(e.members) do if m.role then e.have[m.role] = e.have[m.role] + 1 end end
    end
    Results.Select(e, ns.db and ns.db.activities)
    local bosses = LFG.GetSearchResultEncounterInfo and Plain(LFG.GetSearchResultEncounterInfo(id), "table")
    e.bosses = bosses and #bosses or 0
    local sum, known = 0, 0
    for _, m in ipairs(e.members) do if m.level then sum, known = sum + m.level, known + 1 end end
    if known > 0 then e.level = math.floor(sum / known + 0.5) end
    for _, m in ipairs(e.members) do if m.leader then e.area = m.area end end
    if e.solo then
        local p = e.members[1]
        e.class, e.level, e.area = p and p.class, p and p.level, p and p.area
        e.offers = p and p.offers or { tank = false, healer = false, dps = false }
    end
    return e
end

-- seconds the listing is up now
function Results.Age(e) return e.age + (GetTime() - e.readAt) end
