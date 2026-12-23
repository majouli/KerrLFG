--[[
  Plan: what a group still lacks for an activity beyond its places - the needs of its fights (Mechanics: real runs of
  the last 30 days, the client's boss spell flags) - and who among equally fitting people would answer one. With at
  least PROVEN real runs a need weighs by the share of runs that used it (under RARE: not a need); with fewer, by the
  bosses the client flags, below every proven one.
  Only a tie-break: a free place always goes to whoever can fill it; an unknown class or level counts as no answer.
  Plan.Needs(activityID) -> { { need, bosses, npc, spell, runs, used, share | nil }, ... } weightiest first | {} (no
    data: places only);  share: used / runs when runs >= PROVEN
  Plan.Covered(members) -> { [need] = true } what the members answer already
  Plan.Gain(person, needs, covered) -> the first need (most bosses) the person answers and nobody does yet | nil
  Plan.Order(list, needs, covered) the list sorted by gain (bosses), the given order kept among equals (in place)
]]
local _, ns = ...
local Plan = {}
ns.Plan = Plan

local PROVEN = 5   -- real runs before their share counts
local RARE = 0.2   -- a share below this: the groups did without it

function Plan.Needs(activityID)
    local out = {}
    for need, d in pairs(activityID and ns.MechanicsData and ns.MechanicsData[activityID] or {}) do
        local n = { need = need, bosses = d[1], npc = d[2], spell = d[3], runs = d[4] or 0, used = d[5] or 0 }
        if n.runs >= PROVEN then n.share = n.used / n.runs end
        if not (n.share and n.share < RARE) then out[#out + 1] = n end
    end
    local rank = {}
    for i, n in ipairs(ns.Abilities.NEEDS) do rank[n] = i end
    table.sort(out, function(a, b)
        if (a.share or -1) ~= (b.share or -1) then return (a.share or -1) > (b.share or -1) end
        if a.bosses ~= b.bosses then return a.bosses > b.bosses end
        return rank[a.need] < rank[b.need]
    end)
    return out
end

function Plan.Covered(members)
    local covered = {}
    for _, m in ipairs(members) do
        for _, need in ipairs(ns.Abilities.NEEDS) do
            if ns.Abilities.Covers(m, need) then covered[need] = true end
        end
    end
    return covered
end

function Plan.Gain(person, needs, covered)
    if not (person and person.class) then return nil end
    for _, n in ipairs(needs) do
        if not covered[n.need] and ns.Abilities.Covers(person, n.need) then return n end
    end
end

function Plan.Order(list, needs, covered)
    local at, gain = {}, {}
    for i, p in ipairs(list) do
        at[p] = i
        local g = Plan.Gain(p, needs, covered)
        gain[p] = g and ((g.share and 1000 + g.share * 1000 or 0) + g.bosses) or 0
    end
    table.sort(list, function(a, b)
        if gain[a] ~= gain[b] then return gain[a] > gain[b] end
        return at[a] < at[b]
    end)
end
