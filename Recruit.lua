--[[ Recruit.Build returns role counts for listings and chats, plus the player's own place.
  For several offered roles, Assign matches each offer to at most one seat to compare the possible totals.
]]
local _, ns = ...
local Recruit = {}
ns.Recruit = Recruit

local ROLES = { "tank", "healer", "dps" }
local function Counts() return { tank = 0, healer = 0, dps = 0 } end

function Recruit.Assign(candidates, places, limit, selected)
    local slots, owner, picks = {}, {}, {}
    for _, priority in ipairs({ true, false }) do
        for _, role in ipairs(ROLES) do
            if (selected and selected[role] == true or false) == priority then
                for i = 1, places[role] do slots[#slots + 1] = role end
            end
        end
    end
    local function Place(c, visited)
        for i, role in ipairs(slots) do
            if c.offers[role] and not owner[i] then
                owner[i], picks[c.key] = c, role
                return true
            end
        end
        for i, role in ipairs(slots) do
            if c.offers[role] and not visited[i] then
                visited[i] = true
                if Place(owner[i], visited) then
                    owner[i], picks[c.key] = c, role
                    return true
                end
            end
        end
    end
    for _, c in ipairs(candidates) do
        if limit <= 0 then break end
        if not picks[c.key] and Place(c, {}) then limit = limit - 1 end
    end
    return picks
end

local function Count(t, offers)
    for _, r in ipairs(ROLES) do if offers[r] then t[r] = t[r] + 1 end end
end

function Recruit.Build(entries, filters, me)
    local target, members = ns.Group.Target(), ns.Group.Members()
    local available = math.max(0, target.size - math.max(1, #members))
    local places, present, team = {}, {}, {}
    for _, r in ipairs(ROLES) do places[r] = target.slots[r] end
    me = me or ns.Me.Read()
    local mine
    present[me.key] = true
    for _, m in ipairs(members) do
        present[ns.Inbox.Key(m.name)] = true
        team[#team + 1] = m
        if m.me then mine = m end
        if m.role and not m.guessed then places[m.role] = math.max(0, places[m.role] - 1) end
    end
    if #members == 0 then team[1] = me end
    -- in a group the player is one of its members: planned only while the game assigned them no role
    local planSelf = #members == 0 or (mine ~= nil and not mine.role)
    local compare = planSelf and not me.role and #me.variants > 1
    local f = {}
    for k, v in pairs(filters) do f[k] = v end
    f.roles, f.tab = {}, "players"
    local plan = { listed = Counts(), chats = Counts(), variants = {} }
    plan.me = { me = true, name = me.name, class = me.class, role = planSelf and me.role or (mine and mine.role),
                guessed = planSelf and me.guessed }
    local all, allowed, waiting, candidates, seen = {}, {}, {}, {}, {}
    for _, e in ipairs(entries) do
        if e.solo and not e.delisted then all[ns.Inbox.Key(e.leader)] = e end
    end
    local matched = ns.Filter.List(entries, f)
    for _, e in ipairs(matched) do
        local key = ns.Inbox.Key(e.leader)
        if not allowed[key] and not present[key] then
            allowed[key] = e
            Count(plan.listed, e.offers)
        end
    end
    for _, p in ipairs(ns.Inbox.List()) do
        local key = ns.Inbox.Key(p.name)
        local e = all[key]
        local roles = ns.Inbox.Offers(p, e or ns.Inbox.Info(p.name))
        if p.invitation and not next(roles) then
            roles = ns.Inbox.Offers(p, { offers = p.invitedRoles })
        end
        if not present[key] then
            local eligible = not e or allowed[key] or p.invitation
            if eligible then Count(plan.chats, roles) end
            if compare then
                seen[key] = true
                if p.invitation == "invite" then
                    waiting[#waiting + 1] = { key = key, offers = roles }
                elseif eligible and not p.invitation and not p.declined and not p.grouped and not (p.intent and p.intent.kind == "decline") then
                    local known = e or ns.Inbox.Info(p.name) or {}
                    candidates[#candidates + 1] = { key = key, offers = roles, class = known.class, level = known.level }
                end
            end
        end
    end
    if not compare then return plan end
    for _, e in ipairs(matched) do
        local key = ns.Inbox.Key(e.leader)
        if not seen[key] and allowed[key] then
            candidates[#candidates + 1] = { key = key, offers = e.offers, class = e.class, level = e.level }
            seen[key] = true
        end
    end
    local needs = ns.Plan.Needs(target.activity)
    local covered = ns.Plan.Covered(team)
    ns.Plan.Order(candidates, needs, covered)
    local queue = {}
    for _, c in ipairs(waiting) do queue[#queue + 1] = c end
    for _, priority in ipairs({ true, false }) do
        for _, c in ipairs(candidates) do
            local selected = false
            for role in pairs(filters.roles) do if c.offers[role] then selected = true break end end
            if selected == priority then queue[#queue + 1] = c end
        end
    end
    local function Fill(open)
        local reserved = Recruit.Assign(waiting, open, available)
        local limit = math.max(0, available - #waiting)
        for _ in pairs(reserved) do limit = limit + 1 end
        local picks, n = Recruit.Assign(queue, open, limit, filters.roles), 0
        for _ in pairs(picks) do n = n + 1 end
        return n
    end
    local best
    for _, r in ipairs(me.variants) do
        local open = {}
        for _, x in ipairs(ROLES) do open[x] = places[x] end
        open[r] = math.max(0, open[r] - 1)
        local variant = { role = r, filled = Fill(open) }
        plan.variants[#plan.variants + 1] = variant
        if places[r] > 0 and (not best or variant.filled > best.filled) then best = variant end
    end
    if best then plan.me.role, plan.me.variant = best.role, true end
    return plan
end
