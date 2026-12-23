--[[
  Talents: the spec of an inspected player - the talent tree with the most points. Forever keeps talents in C_Traits:
  one trait tree per class whose three node groups are the classic trees (their names are the client's own, in the
  player's language). Points: the group's spent currency, else the summed node ranks. The inspected player's config
  is the inspect config (-1) after INSPECT_READY. Everything pcall'd and secret-checked.
  Talents.Inspected() -> { name, points, split ("31/20/0"), index (1-3: the tree's place) } | nil (nothing readable
    or no points spent)
  Talents.Own() -> the same for the player (their active config)
]]
local _, ns = ...
local Talents = {}
ns.Talents = Talents

local Plain = ns.Plain

local function Call(fn, ...)
    if not fn then return nil end
    local ok, v = pcall(fn, ...)
    return ok and Plain(v) or nil
end
local function Number(v) return Plain(v, "number") or 0 end

local function ConfigID()
    local c = Constants and Constants.TraitConsts and Constants.TraitConsts.INSPECT_TRAIT_CONFIG_ID
    return c or -1
end

local function Groups(treeID)
    local list = Call(C_Traits.GetGroupDisplayInfoByTreeID, treeID)
    if type(list) ~= "table" then return nil end
    local groups = {}
    for _, g in ipairs(list) do
        local id = type(g) == "table" and Plain(g.groupID, "number")
        if id then groups[#groups + 1] = { id = id, name = Plain(g.displayName, "string"), order = Number(g.orderIndex), points = 0 } end
    end
    table.sort(groups, function(a, b) return a.order < b.order end)
    return #groups > 0 and groups or nil
end

local function ByCurrency(configID, groups)
    local ids, byID = {}, {}
    for _, g in ipairs(groups) do ids[#ids + 1] = g.id byID[g.id] = g end
    local infos = Call(C_Traits.GetGroupCurrencyInfo, configID, ids)
    local total = 0
    for _, info in ipairs(type(infos) == "table" and infos or {}) do
        local g = byID[Plain(info.traitNodeGroupID, "number")]
        local c = type(info.currencyInfos) == "table" and info.currencyInfos[1]
        if g and type(c) == "table" then
            g.points = Number(c.spent)
            total = total + g.points
        end
    end
    return total
end

local function ByNodes(configID, treeID, groups)
    local nodes = Call(C_Traits.GetTreeNodes, treeID)
    if type(nodes) ~= "table" then return end
    local byID = {}
    for _, g in ipairs(groups) do byID[g.id] = g end
    for _, nodeID in ipairs(nodes) do
        local info = Call(C_Traits.GetNodeInfo, configID, nodeID)
        if type(info) == "table" and type(info.groupIDs) == "table" then
            local rank = math.max(Number(info.ranksPurchased), Number(info.activeRank))
            for _, gid in ipairs(info.groupIDs) do
                local g = byID[Plain(gid, "number")]
                if g then g.points = g.points + rank end
            end
        end
    end
end

local function Spec(configID)
    if not (C_Traits and configID) then return nil end
    local config = Call(C_Traits.GetConfigInfo, configID)
    local treeID = type(config) == "table" and type(config.treeIDs) == "table" and Plain(config.treeIDs[1], "number")
    local groups = treeID and Groups(treeID)
    if not groups then return nil end
    if ByCurrency(configID, groups) == 0 then ByNodes(configID, treeID, groups) end
    local best, index, split = nil, nil, {}
    for i, g in ipairs(groups) do
        split[i] = g.points
        if g.points > 0 and g.name and (not best or g.points > best.points) then best, index = g, i end
    end
    if not best then return nil end
    return { name = best.name, points = best.points, split = table.concat(split, "/"), index = index }
end

function Talents.Inspected() return Spec(ConfigID()) end

function Talents.Own()
    local api = C_ClassTalents
    return Spec(api and Call(api.GetActiveConfigID))
end
