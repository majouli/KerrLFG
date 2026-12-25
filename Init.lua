--[[
  Init: saved settings (KerrLFGDB, defaults filled in; locale = the picked language, nil = the client's), the ways
  in (/klfg, /kerr, /klfg tour; the addon compartment, key bindings: toggle and refresh), and the alerts (Notify): new
  entries that match the filters, whispers. tourSeen: false only after a fresh install (Tour offers itself once).
  Globals the client needs: KerrLFG_Toggle, KerrLFG_Refresh (bindings, compartment), BINDING_* texts.
]]
local addonName, ns = ...

local DEFAULTS = {
    auto = true, every = 30, anyKey = true, template = "", askSend = true, chat = true, redirect = true, playerTemplate = "", quick = {}, theme = "dusk",
    notify = { new = { sound = true, flash = true }, whisper = { sound = true, flash = true } },
    category = 2, activities = {}, declines = {}, languages = {},
    filters = { tab = "groups", roles = {}, classes = {}, newOnly = false, text = "", sort = "new" },
}

local function Fill(t, d)
    for k, v in pairs(d) do
        if t[k] == nil then
            if type(v) == "table" then t[k] = {} Fill(t[k], v) else t[k] = v end
        elseif type(v) == "table" and type(t[k]) == "table" then
            Fill(t[k], v)
        end
    end
end

function KerrLFG_Toggle() ns.Window.Toggle() end
function KerrLFG_Refresh()
    if not ns.Window.Shown() then ns.Window.Show() end
    ns.Search.Run()
end

local L = ns.L
BINDING_HEADER_KERRLFG = "KerrLFG"
ns.Text(function()
    BINDING_NAME_KERRLFG_TOGGLE = L.bindToggle
    BINDING_NAME_KERRLFG_REFRESH = L.bindRefresh
end)

SLASH_KERRLFG1, SLASH_KERRLFG2 = "/klfg", "/kerr"
SlashCmdList.KERRLFG = function(msg)
    if (msg or ""):lower():match("^%s*chat") then  -- diagnostics: does the game chat ask KerrLFG's whisper filter
        for _, l in ipairs(ns.Redirect.Report()) do print("|cff8b7affKerrLFG|r " .. l) end
        return
    end
    if (msg or ""):lower():match("^%s*tour") then ns.Tour.Start() return end
    if (msg or ""):lower():match("^%s*gs") then  -- diagnostics: each group member's GearScore or why it is missing
        local lines = ns.Inspect.Report()
        if #lines == 0 then lines = { "not in a group" } end
        for _, l in ipairs(lines) do print("|cff8b7affKerrLFG|r " .. l) end
        return
    end
    ns.Window.Toggle()
end

-- new entries of the last answer that pass the filters
local function Alert(fresh)
    if not (fresh and fresh > 0) then return end
    for _, e in ipairs(ns.Search.Entries()) do
        if e.new and ns.Filter.Match(e, ns.Window.Filters()) then ns.Notify.Fire("new") return end
    end
end

local function Whispered(person)
    if not ns.Notify.WhisperCounts() then ns.Inspect.Try() return end
    ns.Notify.Fire("whisper")
    ns.Panel.Whispered(person)
    ns.Window.Refresh()
    ns.Inspect.Try()
end

-- 0.1: one switch for sound and flash of new entries
local function Migrate(db)
    if db.sound == false then db.notify.new.sound, db.notify.new.flash = false, false end
    db.sound = nil
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(self, _, name)
    if name ~= addonName then return end
    local fresh = type(KerrLFGDB) ~= "table"
    KerrLFGDB = fresh and {} or KerrLFGDB
    if KerrLFGDB.tourSeen == nil then KerrLFGDB.tourSeen = not fresh end  -- the tour comes by itself after a fresh install
    Fill(KerrLFGDB, DEFAULTS)
    Migrate(KerrLFGDB)
    local roles = KerrLFGDB.filters.roles
    if roles.tank and roles.healer and roles.dps then wipe(roles) end
    ns.db = KerrLFGDB
    ns.UseLocale(KerrLFGDB.locale)
    ns.Theme.Apply(KerrLFGDB.theme)
    ns.Declines.Prune()
    ns.Declines.OnChange(function(name)
        local p = ns.Inbox.Get(name)
        if p then p.invitation, p.declined = nil, true end
        ns.Window.Refresh()
    end)
    ns.Declines.OnBusy(function(name, text)
        if ns.Inbox.Busy(name, text) then ns.Window.Refresh() end
    end)
    ns.Search.OnChange(function(fresh)
        ns.Geo.Reset()
        ns.Window.Refresh()
        Alert(fresh)
    end)
    ns.Inbox.OnWhisper(Whispered)
    self:UnregisterEvent("ADDON_LOADED")
end)
