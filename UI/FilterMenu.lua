--[[
  FilterMenu: the popover behind the filter row's "Filter" button - what is filtered less often: classes (players;
  a grid with names, none ticked = all), the level range, new only; and "reset" for every filter.
  FilterMenu.Toggle(anchor);  FilterMenu.Hide();  FilterMenu.Count() -> how many of these filters are on
  FilterMenu.Reset() -> every filter of the list off (roles, classes, levels, new only, text)
]]
local _, ns = ...
local FilterMenu = {}
ns.FilterMenu = FilterMenu

local Theme, W = ns.Theme, ns.Widgets
local COLS, CHIP_W, GAP, PAD = 3, 118, 6, 12
local WIDTH = PAD * 2 + COLS * CHIP_W + (COLS - 1) * GAP
local frame

function FilterMenu.Count()
    local s = ns.db.filters
    local n = 0
    for _ in pairs(s.classes or {}) do n = n + 1 end
    if s.minLevel or s.maxLevel then n = n + 1 end
    if s.newOnly then n = n + 1 end
    return n
end

function FilterMenu.Reset()
    local s = ns.db.filters
    wipe(s.roles)
    wipe(s.classes)
    s.minLevel, s.maxLevel, s.newOnly, s.text, s.without = nil, nil, false, "", nil
end

local function Build()
    local L, s = ns.L, ns.db.filters
    frame = Theme.Box(UIParent, "bg", 0.98, "line")
    frame:SetWidth(WIDTH)
    frame:SetFrameStrata("DIALOG")
    frame:EnableMouse(true)
    frame:Hide()
    W.Popover(frame)
    local y = -PAD
    local function Head(key)
        local h = Theme.Text(frame, 10, "muted")
        h:SetPoint("TOPLEFT", PAD, y)
        ns.Text(function() h:SetText(L[key]:upper()) end)
        y = y - 20
    end
    Head("fmClasses")
    frame.classes = {}
    for i, file in ipairs(ns.Data.CLASSES) do
        local c = W.Chip(frame, ns.Data.ClassName(file), Theme.ClassAtlas(file), function(on)
            s.classes[file] = on or nil
            ns.Window.Refresh()
        end)
        c:SetWidth(CHIP_W)
        local col, row = (i - 1) % COLS, math.floor((i - 1) / COLS)
        c:SetPoint("TOPLEFT", PAD + col * (CHIP_W + GAP), y - row * (30 + GAP))
        c.file = file
        frame.classes[i] = c
    end
    y = y - math.ceil(#ns.Data.CLASSES / COLS) * (30 + GAP) - 4
    local note = Theme.Text(frame, 10, "muted")
    note:SetPoint("TOPLEFT", PAD, y)
    ns.Text(function() note:SetText(L.fmClassesNote) end)
    y = y - 24
    Head("fmMore")
    frame.levels = W.Range(frame, "", function(min, max)
        s.minLevel, s.maxLevel = min, max
        ns.Window.Refresh()
    end)
    frame.levels:SetPoint("TOPLEFT", PAD, y)
    frame.newOnly = W.Chip(frame, "", nil, function(on) s.newOnly = on ns.Window.Refresh() end)
    frame.newOnly:SetHeight(36)
    frame.newOnly:SetPoint("LEFT", frame.levels, "RIGHT", 8, 0)
    y = y - 36 - 14
    local reset = W.Button(frame, "", "ghost", function()
        FilterMenu.Reset()
        _G.KerrLFGWindow.search.edit:SetText("")
        ns.Window.Refresh()
    end)
    ns.Text(function()
        frame.levels:SetLabel(L.levelRange)
        frame.newOnly:SetLabel(L.newOnly)
        reset:SetLabel(L.resetFilters)
        reset:SetSize(reset.label:GetStringWidth() + 24, 26)
    end)
    reset:SetPoint("TOPRIGHT", -PAD, y)
    frame:SetHeight(-y + 26 + PAD)
end

function FilterMenu.Sync()
    if not (frame and frame:IsShown()) then return end
    local s = ns.db.filters
    for _, c in ipairs(frame.classes) do c:SetOn(s.classes[c.file] == true) end
    frame.levels:Set(s.minLevel, s.maxLevel)
    frame.newOnly:SetOn(s.newOnly)
end

function FilterMenu.Toggle(anchor)
    if not frame then Build() end
    if frame:IsShown() then frame:Hide() return end
    if ns.Picker then ns.Picker.Hide() end
    if ns.Settings then ns.Settings.Hide() end
    frame:ClearAllPoints()
    frame:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -6)
    frame.anchor = anchor
    frame:Show()
    FilterMenu.Sync()
end

function FilterMenu.Hide() if frame then frame:Hide() end end
