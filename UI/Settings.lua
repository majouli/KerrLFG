--[[
  Settings: the settings window behind the gear - a navigation on the left (an icon and a name per page, the open one
  marked), the open page on the right (SettingsPages: design, refresh, alerts, languages, messages). Every change takes
  effect at once (a theme and the language too: a switch builds the pages anew). A click outside closes it.
  Settings.Toggle(anchor);  Settings.Hide();  Settings.Sync();  Settings.Open(page)
]]
local _, ns = ...
local Settings = {}
ns.Settings = Settings

local Theme, W = ns.Theme, ns.Widgets
local WIDTH, HEIGHT, NAV, PAD = 600, 470, 170, 18
local frame

local function NavButton(parent, item, y)
    local L = ns.L
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(38)
    b:SetPoint("TOPLEFT", 8, y)
    b:SetPoint("RIGHT", -8, 0)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.bar = b:CreateTexture(nil, "ARTWORK")
    b.bar:SetPoint("TOPLEFT", 0, -6)
    b.bar:SetPoint("BOTTOMLEFT", 0, 6)
    b.bar:SetWidth(3)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(22, 22)
    b.icon:SetPoint("LEFT", 12, 0)
    b.icon:SetTexture(item.icon)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.label = Theme.Text(b, 13, "dim")
    b.label:SetPoint("LEFT", b.icon, "RIGHT", 10, 0)
    ns.Text(function() b.label:SetText(L["page_" .. item.key]) end)
    b.key = item.key
    function b:Sync()
        local on = frame.page == self.key
        Theme.Paint(self.bg, on and "accentDim" or "hover", on and 0.55 or (self.hovered and 1 or 0))
        Theme.Paint(self.bar, "accent", on and 1 or 0)
        Theme.Color(self.label, (on or self.hovered) and "text" or "dim")
        self.icon:SetDesaturated(not on and not self.hovered)
        self.icon:SetAlpha((on or self.hovered) and 1 or 0.75)
    end
    b:SetScript("OnClick", function(self) Settings.Open(self.key) end)
    b:SetScript("OnEnter", function(self) self.hovered = true self:Sync() end)
    b:SetScript("OnLeave", function(self) self.hovered = false self:Sync() end)
    return b
end

local function Build()
    local L = ns.L
    frame = Theme.Box(UIParent, "bg", 0.99, "line")
    frame:SetSize(WIDTH, HEIGHT)
    frame:SetFrameStrata("DIALOG")
    frame:EnableMouse(true)
    frame:Hide()
    W.Popover(frame)
    frame.nav = Theme.Box(frame, "surface", 1, false)
    frame.nav:SetPoint("TOPLEFT", 1, -1)
    frame.nav:SetPoint("BOTTOMLEFT", 1, 1)
    frame.nav:SetWidth(NAV)
    local title = Theme.Text(frame.nav, 15, "text")
    title:SetPoint("TOPLEFT", 18, -18)
    ns.Text(function() title:SetText(L.settings) end)
    frame.navButtons = {}
    for i, item in ipairs(ns.SettingsPages.ORDER) do
        frame.navButtons[i] = NavButton(frame.nav, item, -52 - (i - 1) * 42)
    end
    local close = W.Button(frame, "×", "ghost", function() frame:Hide() end, true)
    close:SetSize(28, 26)
    close:SetPoint("TOPRIGHT", -10, -10)
    frame.pages = {}
    frame.page = "design"
end

function Settings.Open(key)
    if not frame then Build() end
    frame.page = key
    local width = WIDTH - NAV - PAD * 2 - 10
    if not frame.pages[key] then
        local p = ns.SettingsPages.Build(key, frame, width)
        p:SetPoint("TOPLEFT", NAV + PAD, -PAD - 4)
        p:SetPoint("BOTTOMRIGHT", -PAD - 10, PAD)
        frame.pages[key] = p
    end
    for k, p in pairs(frame.pages) do p:SetShown(k == key) end
    Settings.Sync()
end

-- a language switch: pages lay out by their texts' heights, so they are built anew (the old ones stay hidden)
ns.OnLocale(function()
    if not frame then return end
    for _, p in pairs(frame.pages) do p:Hide() end
    wipe(frame.pages)
    if frame:IsShown() then Settings.Open(frame.page) end
end)

function Settings.Sync()
    if not frame then return end
    for _, b in ipairs(frame.navButtons) do b:Sync() end
    local p = frame.pages[frame.page]
    if p then p:Sync() end
end

function Settings.Toggle(anchor)
    if not frame then Build() end
    if frame:IsShown() then frame:Hide() return end
    if ns.Picker then ns.Picker.Hide() end
    if ns.FilterMenu then ns.FilterMenu.Hide() end
    frame:ClearAllPoints()
    frame:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -6)
    frame.anchor = anchor
    frame:Show()
    Settings.Open(frame.page)
end

function Settings.Hide() if frame then frame:Hide() end end
function Settings._Frame() return frame end  -- tests

ns.Theme.OnApply(function() Settings.Sync() end)
