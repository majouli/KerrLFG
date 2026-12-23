--[[
  Data: what the client offers to search - categories and their activities (dungeons, raids), which fit the
  player's level, role slots by group size, class colours and names.
  Data.Categories() -> { { id, name } };  Data.Activities(categoryID) -> { { id, name, short, min, max, size, fits } }
    sorted fitting first, then by level;  Data.Activity(id) -> that entry (cached) | nil
  Data.Slots(size) -> { tank, healer, dps }, the size they are for;  Data.ClassColor(file) -> r, g, b;  Data.ClassName(file) -> text
  Data.Suggest(role, n, faction) -> n class files a group usually brings for that role (healer hybrid by faction)
  Data.CLASSES: class files in display order
]]
local _, ns = ...
local Data = {}
ns.Data = Data

local Plain = ns.Plain
local LFG = C_LFGList

Data.CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
Data.DUNGEONS = 2  -- the client's Dungeons category

-- assumption: the usual classic make-up per group size (5: 1/1/3; 10-player dungeons 2/2/6, the player's own
-- rule of thumb; raids roughly 1 tank and 2.5 healers per 10); a size between them takes the next larger one
local SLOTS = {
    [5] = { tank = 1, healer = 1, dps = 3 },
    [10] = { tank = 2, healer = 2, dps = 6 },
    [20] = { tank = 2, healer = 5, dps = 13 },
    [40] = { tank = 4, healer = 10, dps = 26 },
}
function Data.Slots(size)
    size = size or 5
    for _, n in ipairs({ 5, 10, 20, 40 }) do if size <= n then return SLOTS[n], n end end
    return SLOTS[40], 40
end

-- the classes a classic group usually brings per role, in order of need (the healer hybrid is the faction's own)
local SUGGEST = {
    tank = { "WARRIOR", "WARRIOR", "DRUID", "WARRIOR" },
    healer = { "PRIEST", "HYBRID", "DRUID", "PRIEST", "HYBRID" },
    dps = { "MAGE", "ROGUE", "WARLOCK", "HUNTER", "MAGE", "ROGUE", "WARLOCK", "MAGE" },
}
function Data.Suggest(role, n, faction)
    local list, out = SUGGEST[role] or {}, {}
    for i = 1, n do
        local c = list[(i - 1) % #list + 1]
        if c == "HYBRID" then c = faction == "Horde" and "SHAMAN" or "PALADIN" end
        out[i] = c
    end
    return out
end

local cache = {}
function Data.Activity(id)
    if cache[id] then return cache[id] end
    local info = LFG and LFG.GetActivityInfoTable and LFG.GetActivityInfoTable(id)
    if type(info) ~= "table" then return nil end
    local a = {
        id = id,
        name = Plain(info.fullName, "string") or "?",
        short = Plain(info.shortName, "string"),
        min = Plain(info.minLevelSuggestion, "number") or Plain(info.minLevel, "number") or 0,
        max = Plain(info.maxLevelSuggestion, "number") or 0,
        size = Plain(info.maxNumPlayers, "number") or 5,
        category = Plain(info.categoryID, "number"),
    }
    if a.short == "" then a.short = nil end
    cache[id] = a
    return a
end

local function Fits(a, level)
    return (a.min <= 0 or a.min <= level) and (a.max <= 0 or a.max >= level)
end

function Data.Categories()
    local out = {}
    local ids = LFG and LFG.GetAvailableCategories and LFG.GetAvailableCategories() or {}
    for _, id in ipairs(ids) do
        local info = LFG.GetLfgCategoryInfo and LFG.GetLfgCategoryInfo(id)
        out[#out + 1] = { id = id, name = info and Plain(info.name, "string") or tostring(id) }
    end
    return out
end

function Data.Activities(categoryID)
    local out = {}
    local level = UnitLevel("player") or 1
    local ids = LFG and LFG.GetAvailableActivities and LFG.GetAvailableActivities(categoryID) or {}
    for _, id in ipairs(ids) do
        local a = Data.Activity(id)
        if a then
            a.fits = Fits(a, level)
            out[#out + 1] = a
        end
    end
    table.sort(out, function(x, y)
        if x.fits ~= y.fits then return x.fits end
        if x.min ~= y.min then return x.min < y.min end
        return x.name < y.name
    end)
    return out
end

function Data.ClassColor(file)
    local c = file and RAID_CLASS_COLORS and RAID_CLASS_COLORS[file]
    if c then return c.r, c.g, c.b end
    return 0.85, 0.85, 0.85
end

function Data.ClassName(file)
    return file and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[file] or file or "?"
end
