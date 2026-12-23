--[[
  Filter: which entries show, in which order. Pure: no client calls.
  f = { tab = "groups" | "players", roles = { tank, healer, dps } (set: groups that have a free slot for one of
        them / players offering one of them; none set = all), classes = { [file] = true } (players; empty = all),
        activities = { [id] = true } (picked: an entry needs one of them; none = all),
        without (a class file: groups with a member of that class hide - the player's own, for class runs),
        minLevel, maxLevel (players: their level, groups: their members' mean level), text (each word, any order, in leader, any of the dungeons, zone; any case - the note is a protected
        string the client only draws, Lua holds a placeholder, so a note is never found), newOnly }
  Filter.Match(e, f) -> bool;  Filter.List(entries, f) -> the shown entries, sorted;
  Filter.Count(entries, f) -> groups, players (each tab's count under the same filters)
  f.sort: "new" (default: new first, then friends/guild, then the newest listing), "near" (f.distance(e) -> d | nil:
  nearest first, unknown last), "level" (highest first); ties keep the default order.
]]
local _, ns = ...
local Filter = {}
ns.Filter = Filter

local ROLES = { "tank", "healer", "dps" }

local function AnyRole(set)
    for _, r in ipairs(ROLES) do if set and set[r] then return true end end
    return false
end

local function HasText(e, text)
    if not text or text == "" then return true end
    local parts = { e.leader or "", e.comment or "", e.activity or "", e.area or "" }
    for _, name in pairs(e.names or {}) do parts[#parts + 1] = name end
    local hay = table.concat(parts, "\n"):lower()
    for word in text:lower():gmatch("%S+") do
        if not hay:find(word, 1, true) then return false end
    end
    return true
end

function Filter.Match(e, f)
    if e.self or e.delisted then return false end
    if (f.tab == "players") ~= e.solo then return false end
    if f.newOnly and not e.new then return false end
    if not HasText(e, f.text) then return false end
    if f.activities and next(f.activities) then
        local any = false
        for _, id in ipairs(e.activities or {}) do if f.activities[id] then any = true break end end
        if not any then return false end
    end
    if AnyRole(f.roles) then
        local fit = false
        for _, r in ipairs(ROLES) do
            if f.roles[r] and ((e.solo and e.offers and e.offers[r]) or (not e.solo and e.open[r] > 0)) then fit = true end
        end
        if not fit then return false end
    end
    if f.without and not e.solo then
        for _, m in ipairs(e.members or {}) do if m.class == f.without then return false end end
    end
    if e.solo then
        if f.classes and next(f.classes) and not (e.class and f.classes[e.class]) then return false end
    end
    if e.level and ((f.minLevel and e.level < f.minLevel) or (f.maxLevel and e.level > f.maxLevel)) then return false end
    return true
end

local UNKNOWN = math.huge

function Filter.List(entries, f)
    local out, key = {}, {}
    for _, e in ipairs(entries) do if Filter.Match(e, f) then out[#out + 1] = e end end
    if f.sort == "near" and f.distance then
        for _, e in ipairs(out) do key[e] = f.distance(e) or UNKNOWN end
    elseif f.sort == "level" then
        for _, e in ipairs(out) do key[e] = -(e.level or 0) end
    end
    table.sort(out, function(a, b)
        if key[a] and key[a] ~= key[b] then return key[a] < key[b] end
        if (a.new or false) ~= (b.new or false) then return a.new == true end
        local fa, fb = a.friend or a.guild, b.friend or b.guild
        if fa ~= fb then return fa end
        if a.age ~= b.age then return a.age < b.age end
        return a.id < b.id
    end)
    return out
end

function Filter.Count(entries, f)
    local g, p = 0, 0
    local probe = {}
    for k, v in pairs(f or {}) do probe[k] = v end
    for _, e in ipairs(entries) do
        probe.tab = e.solo and "players" or "groups"
        if Filter.Match(e, probe) then
            if e.solo then p = p + 1 else g = g + 1 end
        end
    end
    return g, p
end
