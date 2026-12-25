--[[
  Tour: the guided walk over KerrLFG's window (TourView draws it) - picker, search, refresh, tabs, filters, cards,
  whispers, group, offered roles, settings. Offered once after a fresh install when the window first opens (never in
  combat), again from the settings (Design) or /klfg tour. Texts: ns.L tour_<key>, tour_<key>Text.
  Tour.Offer();  Tour.Start();  Tour.Steps() -> the steps (for the tests);  seen: KerrLFGDB.tourSeen
]]
local _, ns = ...
local Tour = {}
ns.Tour = Tour

local WAIT = 0.6  -- seconds after the window opened: it lays itself out first

local function Win() return _G.KerrLFGWindow end

local PARTS = {
    { "pick", function(w) return w.pick end },
    { "search", function(w) return w.search end },
    { "refresh", function(w) return w.refresh end },
    { "tabs", function(w) return w.filters.tabs end },
    { "filter", function(w) return w.filters.filter end },
    { "cards", function(w) return w.list end },
    { "inbox", function(w) return w.inbox end },
    { "group", function(w) return w.group end },
    { "offers", function(w) return { w.offerLabel, w.offers.dps, w.offers.healer, w.offers.tank } end },
    { "settings", function(w) return w.gear end },
}

function Tour.Steps()
    local list = {}
    for _, p in ipairs(PARTS) do
        local key, part = p[1], p[2]
        list[#list + 1] = {
            target = function() local w = Win() return w and w:IsShown() and part(w) or nil end,
            title = function() return ns.L["tour_" .. key] end,
            text = function() return ns.L["tour_" .. key .. "Text"] end,
        }
    end
    return list
end

function Tour.Start()
    if InCombatLockdown() then return end
    ns.db.tourSeen = true
    if not ns.Window.Shown() then ns.Window.Show() end
    ns.Settings.Hide()
    ns.Picker.Hide()
    ns.FilterMenu.Hide()
    ns.TourView.Run(Tour.Steps())
end

function Tour.Offer()
    if ns.db.tourSeen ~= false then return end
    C_Timer.After(WAIT, function()
        if ns.db.tourSeen == false and ns.Window.Shown() and not InCombatLockdown() then Tour.Start() end
    end)
end
