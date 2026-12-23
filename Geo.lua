--[[
  Geo: how far a zone (by its name, as listings give it) is from the player, from the client's own maps (C_Map):
  every zone and city of both continents with its centre on the continent map, the player's position on it. Inside
  an instance (no position) the zone the instance lies in stands in. Another continent counts as far.
  Distances are in continent map widths (0..~1.4); FAR (2) for another continent; nil: the zone is not known.
  Geo.Distance(zoneName) -> d | nil;  Geo.Band(d) -> "near" | "mid" | "far" | nil;  Geo.Reset() (the player moved)
]]
local _, ns = ...
local Geo = {}
ns.Geo = Geo

local Plain = ns.Plain
local CONTINENTS = { 1414, 1415 }   -- Kalimdor, Eastern Kingdoms
local CONTINENT_TYPE, ZONE_TYPE = 2, 3   -- Enum.UIMapType (cities are zones too)
local FAR, NEAR, MID = 2, 0.12, 0.45
local zones          -- name -> { continent, x, y }
local here           -- { continent, x, y } | false

local function Call(fn, ...)
    if not fn then return nil end
    local ok, a, b, c, d = pcall(fn, ...)
    if not ok then return nil end
    return a, b, c, d
end

local function Center(mapID, continent)
    local minX, maxX, minY, maxY = Call(C_Map.GetMapRectOnMap, mapID, continent)
    minX, maxX, minY, maxY = Plain(minX, "number"), Plain(maxX, "number"), Plain(minY, "number"), Plain(maxY, "number")
    if not (minX and maxX and minY and maxY) then return nil end
    return (minX + maxX) / 2, (minY + maxY) / 2, minX, maxX, minY, maxY
end

local function Build()
    zones = {}
    if not (C_Map and C_Map.GetMapChildrenInfo) then return end
    for _, continent in ipairs(CONTINENTS) do
        local list = Call(C_Map.GetMapChildrenInfo, continent, nil, true)
        for _, info in ipairs(type(list) == "table" and list or {}) do
            local name, id, kind = Plain(info.name, "string"), Plain(info.mapID, "number"), Plain(info.mapType, "number")
            if name and id and kind == ZONE_TYPE and not zones[name] then
                local x, y = Center(id, continent)
                if x then zones[name] = { continent = continent, x = x, y = y } end
            end
        end
    end
end

-- the map's continent, and the zone above it (an instance's map hangs below its zone)
local function Up(mapID)
    local zone
    for _ = 1, 8 do
        local info = mapID and Call(C_Map.GetMapInfo, mapID)
        if type(info) ~= "table" then return nil end
        local kind = Plain(info.mapType, "number")
        if kind == CONTINENT_TYPE then return mapID, zone end
        if not zone and kind == ZONE_TYPE then zone = mapID end
        mapID = Plain(info.parentMapID, "number")
    end
end

local function Here()
    if here ~= nil then return here end
    here = false
    if not (C_Map and C_Map.GetBestMapForUnit) then return here end
    local map = Plain((Call(C_Map.GetBestMapForUnit, "player")), "number")
    local continent, zone = Up(map)
    if not continent then return here end
    local pos = Call(C_Map.GetPlayerMapPosition, map, "player")
    local px, py
    if pos and pos.GetXY then px, py = Call(pos.GetXY, pos) end
    px, py = Plain(px, "number"), Plain(py, "number")
    local _, _, minX, maxX, minY, maxY = Center(map, continent)
    if px and py and minX then
        here = { continent = continent, x = minX + px * (maxX - minX), y = minY + py * (maxY - minY) }
    elseif zone then
        local x, y = Center(zone, continent)
        if x then here = { continent = continent, x = x, y = y } end
    end
    return here
end

function Geo.Reset() here = nil end

function Geo.Distance(name)
    if not name then return nil end
    if not zones or next(zones) == nil then Build() end  -- an empty build (maps not there yet) is tried again
    local z, h = zones[name], Here()
    if not (z and h) then return nil end
    if z.continent ~= h.continent then return FAR end
    return math.sqrt((z.x - h.x) ^ 2 + (z.y - h.y) ^ 2)
end

function Geo.Band(d)
    if not d then return nil end
    if d <= NEAR then return "near" end
    if d <= MID then return "mid" end
    return "far"
end

local events = CreateFrame("Frame")
for _, e in ipairs({ "ZONE_CHANGED", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED_INDOORS", "PLAYER_ENTERING_WORLD" }) do
    pcall(events.RegisterEvent, events, e)
end
events:SetScript("OnEvent", Geo.Reset)
