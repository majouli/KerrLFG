--[[
  Picker: the popover to choose what to search - the category (Dungeons, Raids, ...) and its activities, those that
  fit the player's level first; the category chips wrap onto more lines. Nothing ticked = the whole category. Every pick searches at once (it is a click).
  Picker.Toggle(anchor);  Picker.Hide();  Picker.Label() -> the toolbar button's text for the pick
]]
local _, ns = ...
local Picker = {}
ns.Picker = Picker

local Theme, W = ns.Theme, ns.Widgets
local WIDTH, ROW, CHIP = 340, 24, 30
local frame

local function Db() return ns.db end

function Picker.Label()
    local L, db = ns.L, Db()
    local picked = {}
    for id in pairs(db.activities or {}) do picked[#picked + 1] = id end
    if #picked == 0 then
        for _, c in ipairs(ns.Data.Categories()) do if c.id == db.category then return L.pickAll:format(c.name) end end
        return L.pickAllShort
    end
    table.sort(picked)
    local a = ns.Data.Activity(picked[1])
    local name = a and (a.short or a.name) or "?"
    return #picked > 1 and L.pickMore:format(name, #picked - 1) or name
end

local function Changed()
    ns.Search.Run()
    if ns.Window then ns.Window.Refresh() end
    Picker.Fill()
end

local function Row(parent)
    local r = CreateFrame("Button", nil, parent)
    r:SetSize(WIDTH - 20, ROW)
    r.hl = r:CreateTexture(nil, "BACKGROUND")
    r.hl:SetAllPoints()
    Theme.Paint(r.hl, "hover", 0)
    r.box = Theme.Box(r, "raised", 1, "line")
    r.box:SetSize(14, 14)
    r.box:SetPoint("LEFT", 6, 0)
    r.check = r.box:CreateTexture(nil, "OVERLAY")
    r.check:SetPoint("TOPLEFT", 3, -3)
    r.check:SetPoint("BOTTOMRIGHT", -3, 3)
    Theme.Paint(r.check, "accent")
    r.name = Theme.Text(r, 12, "text")
    r.name:SetPoint("LEFT", r.box, "RIGHT", 8, 0)
    r.level = Theme.Text(r, 11, "muted")
    r.level:SetPoint("RIGHT", -6, 0)
    r:SetScript("OnEnter", function(self) Theme.Paint(self.hl, "hover", 1) end)
    r:SetScript("OnLeave", function(self) Theme.Paint(self.hl, "hover", 0) end)
    r:SetScript("OnClick", function(self)
        local db = Db()
        db.activities = db.activities or {}
        db.activities[self.id] = not db.activities[self.id] or nil
        Changed()
    end)
    return r
end

local function Header(parent, text)
    local h = Theme.Text(parent, 10, "muted")
    h:SetText(text:upper())
    return h
end

local function Build()
    frame = Theme.Box(UIParent, "bg", 0.98, "line")
    frame:SetSize(WIDTH, 420)
    frame:SetFrameStrata("DIALOG")
    frame:EnableMouse(true)
    frame:Hide()
    W.Popover(frame)
    frame.cats = CreateFrame("Frame", nil, frame)
    frame.cats:SetPoint("TOPLEFT", 10, -10)
    frame.cats:SetPoint("TOPRIGHT", -10, -10)
    frame.cats:SetHeight(CHIP)
    frame.chips = {}
    local scroll = CreateFrame("ScrollFrame", nil, frame)
    scroll:SetPoint("TOPLEFT", 10, -46)
    scroll:SetPoint("BOTTOMRIGHT", -10, 46)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(WIDTH - 20, 10)
    scroll:SetScrollChild(content)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, d)
        local max = math.max(0, content:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.min(max, math.max(0, self:GetVerticalScroll() - d * ROW * 2)))
    end)
    frame.scroll, frame.content, frame.rows, frame.heads = scroll, content, {}, {}
    local L = ns.L
    frame.fit = W.Button(frame, "", "ghost", function()
        local db = Db()
        db.activities = {}
        for _, a in ipairs(ns.Data.Activities(db.category)) do if a.fits then db.activities[a.id] = true end end
        Changed()
    end)
    frame.fit:SetPoint("BOTTOMLEFT", 10, 10)
    frame.fit:SetWidth((WIDTH - 26) / 2)
    frame.all = W.Button(frame, "", "ghost", function()
        Db().activities = {}
        Changed()
    end)
    frame.all:SetPoint("BOTTOMRIGHT", -10, 10)
    frame.all:SetWidth((WIDTH - 26) / 2)
    ns.Text(function()
        frame.fit:SetLabel(L.pickFitting)
        frame.all:SetLabel(L.pickReset)
    end)
end

function Picker.Fill()
    if not (frame and frame:IsShown()) then return end
    local db, L = Db(), ns.L
    for _, c in ipairs(frame.chips) do c:Hide() end
    local x, y0 = 0, 0
    local room = WIDTH - 20
    for i, cat in ipairs(ns.Data.Categories()) do
        local chip = frame.chips[i]
        if not chip then
            chip = W.Chip(frame.cats, cat.name, nil, nil)
            frame.chips[i] = chip
        end
        chip.label:SetText(cat.name)
        chip:SetWidth(chip.label:GetStringWidth() + 18)
        chip:SetScript("OnClick", function()
            db.category, db.activities = cat.id, {}
            Changed()
        end)
        if x > 0 and x + chip:GetWidth() > room then x, y0 = 0, y0 + CHIP + 6 end
        chip:ClearAllPoints()
        chip:SetPoint("TOPLEFT", x, -y0)
        chip:SetOn(cat.id == db.category)
        chip:Show()
        x = x + chip:GetWidth() + 6
    end
    frame.cats:SetHeight(y0 + CHIP)
    frame.scroll:ClearAllPoints()
    frame.scroll:SetPoint("TOPLEFT", 10, -(10 + y0 + CHIP + 10))
    frame.scroll:SetPoint("BOTTOMRIGHT", -10, 46)
    frame:SetHeight(420 + y0)
    for _, r in ipairs(frame.rows) do r:Hide() end
    for _, h in ipairs(frame.heads) do h:Hide() end
    local y, n, heads = 0, 0, 0
    local section
    for _, a in ipairs(ns.Data.Activities(db.category)) do
        local s = a.fits and "fit" or "other"
        if s ~= section then
            section = s
            heads = heads + 1
            local h = frame.heads[heads] or Header(frame.content, "")
            frame.heads[heads] = h
            h:SetText((s == "fit" and L.pickFitHead:format(UnitLevel("player") or 1) or L.pickOtherHead):upper())
            h:ClearAllPoints()
            h:SetPoint("TOPLEFT", 6, -y - 6)
            h:Show()
            y = y + 22
        end
        n = n + 1
        local r = frame.rows[n] or Row(frame.content)
        frame.rows[n] = r
        r.id = a.id
        r.name:SetText(a.name)
        Theme.Color(r.name, a.fits and "text" or "dim")
        r.level:SetText(a.max > 0 and L.levels:format(a.min, a.max) or "")
        r.check:SetShown(db.activities and db.activities[a.id] == true)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 0, -y)
        r:Show()
        y = y + ROW
    end
    frame.content:SetHeight(math.max(10, y))
end

function Picker.Toggle(anchor)
    if not frame then Build() end
    if frame:IsShown() then frame:Hide() return end
    if ns.Settings then ns.Settings.Hide() end
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -6)
    frame.anchor = anchor
    frame:Show()
    Picker.Fill()
end

function Picker.Hide() if frame then frame:Hide() end end
function Picker.Shown() return frame ~= nil and frame:IsShown() end
