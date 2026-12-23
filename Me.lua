--[[ Me.Read() returns the player's identity, role or variants for the plan. Solo listing roles take
  priority over local offers. Without either, the primary talent tree or sole class role is a guess. ]]
local _, ns = ...
local Me = {}
ns.Me = Me

local ALL = { tank = true, healer = true, dps = true }
Me.CAN = {
    WARRIOR = { tank = true, dps = true }, PALADIN = ALL, DRUID = ALL,
    PRIEST = { healer = true, dps = true }, SHAMAN = { healer = true, dps = true },
}
local TREE = {
    WARRIOR = { "dps", "dps", "tank" }, PALADIN = { "healer", "tank", "dps" }, DRUID = { "dps", nil, "healer" },
    PRIEST = { "healer", "healer", "dps" }, SHAMAN = { "dps", "dps", "healer" },
}
local ORDER = { "tank", "healer", "dps" }

function Me.Can(class) return Me.CAN[class] or { dps = true } end

-- GetRoles also returns the last solo choices outside a listing.
local function ListedRoles()
    local api = _G["C_LFGListRoles"]
    if not (api and api.GetRoles and C_LFGList and C_LFGList.HasActiveEntryInfo) then return end
    if IsInGroup and IsInGroup() then return end
    if not ns.Plain(C_LFGList.HasActiveEntryInfo(), "boolean") then return end
    local roles = ns.Plain(api.GetRoles(), "table")
    if not roles then return end
    local picked = {}
    for _, r in ipairs(ORDER) do
        if ns.Plain(roles[r], "boolean") then picked[#picked + 1] = r end
    end
    if #picked > 0 then return picked end
end

function Me.Read()
    local Plain = ns.Plain
    local okN, name = pcall(UnitName, "player")
    name = okN and Plain(name, "string") or "?"
    local _, class = UnitClass("player")
    class = Plain(class, "string")
    local okL, level = pcall(UnitLevel, "player")
    local me = { key = ns.Inbox.Key(name), name = name, class = class, level = okL and Plain(level, "number") or nil,
                 me = true, variants = {} }
    local can = Me.Can(class)
    local ok, listed = pcall(ListedRoles)
    if ok and listed then
        me.variants = listed
    else
        local offers = ns.Actions.Offers()
        for _, r in ipairs(ORDER) do
            if offers[r] and can[r] then me.variants[#me.variants + 1] = r end
        end
    end
    if #me.variants == 1 then
        me.role, me.variants = me.variants[1], {}
    elseif #me.variants == 0 then
        local spec = ns.Talents.Own()
        local tree = spec and spec.index and TREE[class] and TREE[class][spec.index]
        if tree then
            me.role, me.guessed = tree, true
        else
            local only
            for r in pairs(can) do only = only == nil and r or false end
            if only then me.role, me.guessed = only, true end
        end
    end
    return me
end
