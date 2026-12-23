--[[
  Listing: when the player lists themselves or their group in the game's group finder, or changes the listing's
  dungeons, KerrLFG opens on that listing - its activities picked, the players tab shown, the old list cleared (no
  invite from the old state) - and the game's window closes (out of combat).
  The server answers with LFG_LIST_ACTIVE_ENTRY_UPDATE (`created` for a new listing); an update counts when its
  activities differ from the last known ones (the first answer after login only remembers them). No hook on the
  game's buttons: the list fills from the search the game itself runs for the listing.
  Listing.Created();  Listing.Updated(created)  (the handlers; for the tests)
]]
local _, ns = ...
local Listing = {}
ns.Listing = Listing

local Plain = ns.Plain

function Listing.Created()
    local LFG = C_LFGList
    if not (LFG.HasActiveEntryInfo and LFG.HasActiveEntryInfo()) then return end
    local entry = LFG.GetActiveEntryInfo and LFG.GetActiveEntryInfo()
    local ids = type(entry) == "table" and Plain(entry.activityIDs, "table")
    if ids and ids[1] then
        local first = ns.Data.Activity(ids[1])
        if first and first.category then ns.db.category = first.category end
        ns.db.activities = {}
        for _, id in ipairs(ids) do ns.db.activities[id] = true end
    end
    ns.db.filters.tab = "players"
    ns.Search.Clear()
    ns.Window.Show()
    local parent = _G["LFGParentFrame"]
    if parent and parent:IsShown() and not InCombatLockdown() then HideUIPanel(parent) end
end

local last   -- the active listing's activities ("1,5"), nil: none

local function Key()
    local LFG = C_LFGList
    if not (LFG.HasActiveEntryInfo and LFG.HasActiveEntryInfo()) then return nil end
    local entry = LFG.GetActiveEntryInfo and LFG.GetActiveEntryInfo()
    local ids = type(entry) == "table" and Plain(entry.activityIDs, "table")
    if not ids then return "" end
    local copy = {}
    for i, id in ipairs(ids) do copy[i] = id end
    table.sort(copy)
    return table.concat(copy, ",")
end

function Listing.Updated(created)
    local key, before = Key(), last
    last = key
    if not key then return end
    if Plain(created) == true or (before ~= nil and key ~= before) then Listing.Created() end
end

local events = CreateFrame("Frame")
events:RegisterEvent("LFG_LIST_ACTIVE_ENTRY_UPDATE")
events:SetScript("OnEvent", function(_, _, created) Listing.Updated(created) end)
