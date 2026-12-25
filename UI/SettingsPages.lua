--[[
  SettingsPages: the pages of the settings window, one builder each - design (a card per theme with its colours,
  a click applies it at once; the interface language, switched at once too; the tour), refresh, alerts, languages (the
  search's), messages. A page lays itself out top-down in its frame and registers what must follow the saved
  values (page.sync).
  SettingsPages.ORDER -> { { key, icon }... };  SettingsPages.Build(key, frame, width) -> page (page:Sync())
  SettingsPages.NextLocale(pick | nil) -> the next pick (the click when the client has no menus)
]]
local _, ns = ...
local Pages = {}
ns.SettingsPages = Pages

local Theme, W = ns.Theme, ns.Widgets

Pages.ORDER = {
    { key = "design", icon = "Interface\\Icons\\INV_Misc_Gem_Ruby_01" },
    { key = "refresh", icon = "Interface\\Icons\\INV_Misc_PocketWatch_01" },
    { key = "alerts", icon = "Interface\\Icons\\Ability_Warrior_BattleShout" },
    { key = "languages", icon = "Interface\\Icons\\INV_Misc_Book_09" },
    { key = "messages", icon = "Interface\\Icons\\INV_Scroll_03" },
    { key = "quick", icon = "Interface\\Icons\\INV_Letter_15" },
    { key = "chat", icon = "Interface\\Icons\\INV_Misc_Note_01" },
}

-- a layout helper: rows top-down, each a name, a line on what it does, the control on the right
-- (below = true: a wide control under the name, e.g. segments)
local function Layout(page, width)
    local y = 0
    local L = {}
    function L.Title(text, desc)
        local t = Theme.Text(page, 16, "text")
        t:SetPoint("TOPLEFT", 0, y)
        t:SetText(text)
        y = y - 24
        if desc then
            local d = Theme.Text(page, 11, "muted")
            d:SetPoint("TOPLEFT", 0, y)
            d:SetWidth(width)
            d:SetWordWrap(true)
            d:SetJustifyH("LEFT")
            d:SetText(desc)
            y = y - math.max(14, d:GetStringHeight() or 14) - 8
        end
        y = y - 6
    end
    function L.Row(name, desc, control, controlW, below)
        local box = Theme.Box(page, "surface", 1, "line")
        box:SetPoint("TOPLEFT", 0, y)
        box:SetPoint("RIGHT", page, "RIGHT", 0, 0)
        local n = Theme.Text(box, 12, "text")
        n:SetPoint("TOPLEFT", 12, -10)
        n:SetText(name)
        local h = 36
        if desc then
            local d = Theme.Text(box, 10, "muted")
            d:SetPoint("TOPLEFT", 12, -27)
            d:SetWidth(width - 24 - (controlW or 44) - 12)
            d:SetWordWrap(true)
            d:SetJustifyH("LEFT")
            d:SetText(desc)
            h = 36 + math.max(12, d:GetStringHeight() or 12)
        end
        if control and below then
            h = h + control:GetHeight() + 4
            box:SetHeight(h)
            control:SetParent(box)
            control:ClearAllPoints()
            control:SetPoint("BOTTOMLEFT", 12, 10)
            y = y - h - 6
            return box
        end
        box:SetHeight(h)
        if control then
            control:SetParent(box)
            control:ClearAllPoints()
            control:SetPoint("RIGHT", -12, 0)
        end
        y = y - h - 6
        return box
    end
    function L.Place(f, h)
        f:SetPoint("TOPLEFT", 0, y)
        f:SetPoint("RIGHT", page, "RIGHT", 0, 0)
        y = y - h
    end
    function L.Gap(h) y = y - h end
    function L.Y() return y end
    return L
end

local B = {}

function B.design(page, width, L)
    local lay = Layout(page, width)
    lay.Title(L.setDesign, L.setDesignDesc)
    local cols, gap = 2, 8
    local cw = math.floor((width - gap) / cols)
    page.cards = {}
    for i, key in ipairs(ns.Themes.ORDER) do
        local t = ns.Themes.Get(key)
        local c = CreateFrame("Button", nil, page)
        c:SetSize(cw, 64)
        local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
        c:SetPoint("TOPLEFT", col * (cw + gap), lay.Y() - row * (64 + gap))
        -- the theme's own colours, fixed: a preview never follows the theme in use
        local function Fill(tex, rgb, a) tex:SetColorTexture(rgb[1], rgb[2], rgb[3], a or 1) end
        c.bg = c:CreateTexture(nil, "BACKGROUND")
        c.bg:SetAllPoints()
        Fill(c.bg, t.C.bg)
        c.card = c:CreateTexture(nil, "BORDER")
        c.card:SetPoint("TOPLEFT", 8, -8)
        c.card:SetPoint("BOTTOMRIGHT", c, "BOTTOMLEFT", 52, 8)
        Fill(c.card, t.C.raised)
        c.bar = c:CreateTexture(nil, "ARTWORK")
        c.bar:SetPoint("BOTTOMLEFT", c.card, "BOTTOMLEFT", 5, 6)
        c.bar:SetSize(34, 8)
        Fill(c.bar, t.C.accent)
        c.dot = c:CreateTexture(nil, "ARTWORK")
        c.dot:SetPoint("TOPLEFT", c.card, "TOPLEFT", 5, -6)
        c.dot:SetSize(18, 5)
        Fill(c.dot, t.C.text)
        c.name = c:CreateFontString(nil, "OVERLAY")
        ns.Fonts.Set(c.name, 13)
        c.name:SetPoint("TOPLEFT", c.card, "TOPRIGHT", 10, -2)
        c.name:SetText(L["theme_" .. key])
        c.name:SetTextColor(t.C.text[1], t.C.text[2], t.C.text[3])
        c.sub = c:CreateFontString(nil, "OVERLAY")
        ns.Fonts.Set(c.sub, 10)
        c.sub:SetPoint("TOPLEFT", c.name, "BOTTOMLEFT", 0, -4)
        c.sub:SetPoint("RIGHT", -8, 0)
        c.sub:SetJustifyH("LEFT")
        c.sub:SetText(L["themeDesc_" .. key])
        c.sub:SetTextColor(t.C.muted[1], t.C.muted[2], t.C.muted[3])
        c.edges = {}
        for _, p in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 2 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 2 },
                             { "TOPLEFT", "BOTTOMLEFT", 2 }, { "TOPRIGHT", "BOTTOMRIGHT", 2 } }) do
            local e = c:CreateTexture(nil, "OVERLAY")
            e:SetPoint(p[1]) e:SetPoint(p[2])
            if p[3] then e:SetWidth(p[3]) else e:SetHeight(p[4]) end
            c.edges[#c.edges + 1] = e
        end
        c.key = key
        function c:Sync()
            local on = ns.Theme.key == self.key
            for _, e in ipairs(self.edges) do
                local rgb = on and t.C.accent or t.C.line
                e:SetColorTexture(rgb[1], rgb[2], rgb[3], on and 1 or (self.hovered and 1 or 0.7))
            end
        end
        c:SetScript("OnClick", function(self)
            ns.db.theme = self.key
            ns.Theme.Apply(self.key)
        end)
        c:SetScript("OnEnter", function(self) self.hovered = true self:Sync() end)
        c:SetScript("OnLeave", function(self) self.hovered = false self:Sync() end)
        page.cards[i] = c
        page.sync[#page.sync + 1] = c
    end
    lay.Gap(math.ceil(#ns.Themes.ORDER / cols) * (64 + gap))

    -- interface language: a pick switches at once (Settings builds this page anew)
    local function Label(pick)
        return pick and ns.LOCALE_NAMES[pick] or L.localeGame:format(ns.LOCALE_NAMES[ns.LocaleFor(nil)])
    end
    local lang
    local function Pick(pick)
        ns.db.locale = pick
        ns.UseLocale(pick)
        lang:Sync()
    end
    lang = W.Button(page, "", "ghost", function(self)
        if not (MenuUtil and MenuUtil.CreateContextMenu) then Pick(Pages.NextLocale(ns.db.locale)) return end
        MenuUtil.CreateContextMenu(self, function(_, root)
            for i = 0, #ns.LOCALE_ORDER do
                local pick = ns.LOCALE_ORDER[i]  -- [0] = nil: the game's language
                local function on() return ns.db.locale == pick end
                if root.CreateRadio then root:CreateRadio(Label(pick), on, function() Pick(pick) end)
                else root:CreateButton(Label(pick), function() Pick(pick) end) end
            end
        end)
    end)
    lang:SetWidth(150)
    lay.Row(L.setLocale, L.setLocaleDesc, lang, 150)
    function lang:Sync() self:SetLabel(Label(ns.db.locale)) end
    page.sync[#page.sync + 1] = lang

    local tour = W.Button(page, L.tourStart, "primary", function() ns.Tour.Start() end)
    tour:SetWidth(tour.label:GetStringWidth() + 28)
    lay.Row(L.setTour, L.setTourDesc, tour, tour:GetWidth())
end

-- the language pick after `pick` in the settings' order: game, English, ..., back to game
function Pages.NextLocale(pick)
    if pick == nil then return ns.LOCALE_ORDER[1] end
    for i, code in ipairs(ns.LOCALE_ORDER) do
        if code == pick then return ns.LOCALE_ORDER[i + 1] end
    end
    return nil
end

function B.refresh(page, width, L)
    local lay, db = Layout(page, width), ns.db
    lay.Title(L.setAuto, L.setAutoDesc)
    local auto = W.Switch(page, ns.Search.Auto, function(on) ns.Search.SetAuto(on) end)
    page.sync[#page.sync + 1] = auto
    lay.Row(L.setAutoOn, nil, auto)
    local every = W.Segments(page, ns.Search.EVERY, function(s)
        return s < 60 and L.secs:format(s) or L.mins:format(s / 60)
    end, function(s) ns.Search.SetEvery(s) end)
    every.Sync = function(self) self:Select(ns.Search.Every()) end
    page.sync[#page.sync + 1] = every
    lay.Row(L.setInterval, nil, every, nil, true)
    local key = W.Switch(page, function() return db.anyKey end, function(on) db.anyKey = on end)
    page.sync[#page.sync + 1] = key
    lay.Row(L.setAnyKey, L.setAnyKeyDesc, key)
end

function B.alerts(page, width, L)
    local lay = Layout(page, width)
    lay.Title(L.setNotify, L.setNotifyDesc)
    for _, kind in ipairs({ "new", "whisper" }) do
        local box = CreateFrame("Frame", nil, page)
        local flash = W.Check(box, L.set_flash, function() return ns.Notify.Get(kind, "flash") end,
            function(on) ns.Notify.Set(kind, "flash", on) end)
        local sound = W.Check(box, L.set_sound, function() return ns.Notify.Get(kind, "sound") end,
            function(on) ns.Notify.Set(kind, "sound", on) end)
        flash:SetPoint("RIGHT", 0, 0)
        sound:SetPoint("RIGHT", flash, "LEFT", -14, 0)
        box:SetSize(sound:GetWidth() + 14 + flash:GetWidth(), 20)
        page.sync[#page.sync + 1] = flash
        page.sync[#page.sync + 1] = sound
        lay.Row(L["setNotify_" .. kind], L["setNotifyDesc_" .. kind], box, box:GetWidth())
    end
end

function B.languages(page, width, L)
    local lay = Layout(page, width)
    lay.Title(L.setLanguages, L.setLanguagesHint)
    local offered = ns.Languages.Offered()
    local colW = math.floor(width / 2)
    local y0 = lay.Y()
    for i, code in ipairs(offered) do
        local c = W.Check(page, ns.Languages.Name(code), function() return ns.Languages.On(code) end, function(on)
            ns.Languages.Set(code, on)
            ns.Search.Run()
        end, ns.Languages.Locked(code))
        local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
        c:SetPoint("TOPLEFT", col * colW + 4, y0 - row * 28)
        page.sync[#page.sync + 1] = c
    end
    if #offered == 0 then
        local none = Theme.Text(page, 11, "muted")
        none:SetPoint("TOPLEFT", 0, y0)
        none:SetText(L.setLanguagesNone)
    end
end

function B.messages(page, width, L)
    local lay, db = Layout(page, width), ns.db
    lay.Title(L.setMessages, L.setTokensDesc)
    local send = W.Switch(page, function() return db.askSend ~= false end, function(on) db.askSend = on end)
    page.sync[#page.sync + 1] = send
    lay.Row(L.setAskSend, L.setAskSendDesc, send)
    lay.Gap(4)
    for _, m in ipairs({ { L.setMessage, "template", ns.Actions.ASK }, { L.setPlayerMessage, "playerTemplate", ns.Actions.PLAYER } }) do
        local label = Theme.Text(page, 12, "text")
        label:SetPoint("TOPLEFT", 0, lay.Y())
        label:SetText(m[1])
        lay.Gap(20)
        local input = W.Input(page, m[3], function(text) db[m[2]] = text end)
        input.edit:SetMaxLetters(200)
        input.Sync = function(self) if not self.edit:HasFocus() then self.edit:SetText(db[m[2]] or "") end end
        lay.Place(input, 34)
        lay.Gap(10)
        page.sync[#page.sync + 1] = input
    end
    local hint = Theme.Text(page, 10, "muted")
    hint:SetPoint("TOPLEFT", 0, lay.Y())
    hint:SetText(L.setTokens)
end

function B.quick(page, width, L)
    local lay, db = Layout(page, width), ns.db.quick
    lay.Title(L.page_quick, L.quickHint)
    for _, key in ipairs(ns.Quick.keys) do
        local input = W.Input(page, L["draft_" .. key], function(text) db[key] = text end, true)
        input:SetSize(width - 124, 26)
        input.edit:SetMaxLetters(200)
        input.Sync = function(self) if not self.edit:HasFocus() then self.edit:SetText(db[key] or "") end end
        page.sync[#page.sync + 1] = input
        lay.Row(L["quick_" .. key], nil, input)
    end
end

function B.chat(page, width, L)
    local lay, db = Layout(page, width), ns.db
    lay.Title(L.page_chat, L.setChatDesc)
    local on = W.Switch(page, function() return db.chat ~= false end, function(v)
        db.chat = v
        if not v and ns.Panel.Shown() and ns.Panel.View() == "chat" then ns.Panel.Show("inbox") end
    end)
    page.sync[#page.sync + 1] = on
    lay.Row(L.setChatOn, L.setChatOnDesc, on)
    local redirect = W.Switch(page, function() return db.redirect ~= false end, function(v) db.redirect = v end)
    page.sync[#page.sync + 1] = redirect
    lay.Row(L.setRedirect, L.setRedirectDesc, redirect)
end

function Pages.Build(key, frame, width)
    local page = CreateFrame("Frame", nil, frame)
    page.sync = {}
    B[key](page, width, ns.L)
    function page:Sync() for _, c in ipairs(self.sync) do c:Sync() end end
    return page
end
