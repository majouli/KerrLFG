--[[
  Search: the listings of the picked category and activities, refreshed by the player. The client runs a search
  only from a click or key press (a timer's search is blocked), so auto refresh works like this: every `every` s
  the refresh falls due, and the next key press (Search.Key, while the window is open) or click in the window
  (Search.Touch) or the bound key runs it. Listings already shown update live in between.
  Search.Run() -> sent (from a click or key only; asked while one runs it is due on the next click or key - the
  answer event itself is no hardware event);  Search.Touch() / Key() -> runs it when due
  Search.Due() -> bool;  Search.Left() -> s until due (nil: auto off or nothing searched yet)
  Search.State() -> { searching, failed, at (GetTime of the last answer), count, fresh (new entries of the last answer) }
  Search.Forget() -> the next answer marks nothing new (a different search, e.g. a new listing)
  Search.Clear() -> Forget, and the list emptied until the next answer (nothing of the old search stays clickable)
  Search.Of(name) -> the listing they lead or are a member of (not delisted) | nil
  Search.Entries() -> entries (Results.Read);  Search.OnChange(fn(fresh));  Search.Auto() / SetAuto(on) / Every() / SetEvery(s)
  A listing is new when its key was not in the answer before (the first answer marks none).
]]
local _, ns = ...
local Search = {}
ns.Search = Search

local LFG = C_LFGList
local TIMEOUT = 10
Search.EVERY = { 15, 30, 60, 120, 300 }

local state = { searching = false, failed = false, at = nil, count = 0, fresh = 0 }
local entries, byId, listeners = {}, {}, {}
local seen = nil     -- keys of the answer before (nil: none yet)
local sentAt = nil

local function Changed(fresh) for _, fn in ipairs(listeners) do fn(fresh) end end
function Search.OnChange(fn) listeners[#listeners + 1] = fn end
function Search.State() return state end
function Search.Entries() return entries end

function Search.Of(name)
    if not name then return nil end
    local Key = ns.Inbox.Key
    local key = Key(name)
    for _, e in ipairs(entries) do
        if not e.delisted then
            if Key(e.leader) == key then return e end
            for _, m in ipairs(e.members) do if m.name and Key(m.name) == key then return e end end
        end
    end
    return nil
end

function Search.Auto() return ns.db ~= nil and ns.db.auto == true end
function Search.SetAuto(on)
    if ns.db then ns.db.auto = on and true or false end
    Changed()
end
function Search.Every() return ns.db and ns.db.every or 30 end
function Search.SetEvery(s)
    if ns.db then ns.db.every = s end
    Changed()
end

-- stale: a search was asked for while one ran (the picks changed) - due on the next click or key, auto or not
local stale = false

function Search.Due()
    if state.searching then return sentAt ~= nil and GetTime() - sentAt >= TIMEOUT end
    if stale then return true end
    return Search.Auto() and state.at ~= nil and GetTime() - state.at >= Search.Every()
end

function Search.Left()
    if not (Search.Auto() and state.at) then return nil end
    return math.max(0, Search.Every() - (GetTime() - state.at))
end

function Search.Run()
    if state.searching and sentAt and GetTime() - sentAt < TIMEOUT then stale = true return false end
    stale = false
    if not (LFG and LFG.Search) then return false end
    local db = ns.db or {}
    local category = db.category or ns.Data.DUNGEONS
    local activities = {}
    for id in pairs(db.activities or {}) do activities[#activities + 1] = id end
    if #activities == 0 then
        for _, a in ipairs(ns.Data.Activities(category)) do activities[#activities + 1] = a.id end
    end
    table.sort(activities)
    state.searching, state.failed, sentAt = true, false, GetTime()
    LFG.Search(category, 0, 0, ns.Languages.Filter(), false, nil, activities)
    Changed()
    return true
end

function Search.Forget() seen = nil end

function Search.Clear()
    seen, entries, byId = nil, {}, {}
    state.count, state.fresh = 0, 0
    Changed()
end

function Search.Touch()
    if Search.Due() then return Search.Run() end
    return false
end
Search.Key = Search.Touch

local function Answer()
    local ids = {}
    if LFG.GetFilteredSearchResults then
        local _, list = LFG.GetFilteredSearchResults()
        ids = type(list) == "table" and list or {}
    end
    local before, now = seen, {}
    entries, byId = {}, {}
    local fresh = 0
    for _, id in ipairs(ids) do
        local e = ns.Results.Read(id)
        if e then
            e.new = before ~= nil and not before[e.key]
            if e.new then fresh = fresh + 1 end
            now[e.key] = true
            entries[#entries + 1] = e
            byId[id] = e
        end
    end
    seen = now
    state.searching, state.at, state.count, state.fresh = false, GetTime(), #entries, fresh
    Changed(fresh)
end

local function Updated(id)
    local old = byId[id]
    if not old then return end
    local e = ns.Results.Read(id)
    if not e then
        for i, x in ipairs(entries) do if x == old then table.remove(entries, i) break end end
        byId[id], state.count = nil, #entries
        if old.new then state.fresh = math.max(0, state.fresh - 1) end
        Changed()
        return
    end
    e.new = old.new
    for i, x in ipairs(entries) do if x == old then entries[i] = e break end end
    byId[id] = e
    Changed()
end

local events = CreateFrame("Frame")
for _, e in ipairs({ "LFG_LIST_SEARCH_RESULTS_RECEIVED", "LFG_LIST_SEARCH_RESULT_UPDATED", "LFG_LIST_SEARCH_FAILED" }) do
    pcall(events.RegisterEvent, events, e)
end
events:SetScript("OnEvent", function(_, event, id)
    if event == "LFG_LIST_SEARCH_RESULTS_RECEIVED" then
        Answer()
    elseif event == "LFG_LIST_SEARCH_RESULT_UPDATED" then
        Updated(id)
    else
        state.searching, state.failed, state.at = false, true, GetTime()
        Changed()
    end
end)
