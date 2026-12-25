--[[ Window: search, role filters, lineup and results. The footer roles are the player's offer. ]]
local _, ns = ...
local Window = {}
ns.Window = Window

local Theme, W = ns.Theme, ns.Widgets
local PAD = 16
local frame

function Window.Filters()
    local db = ns.db
    local s = db.filters
    local without = s.without and select(2, UnitClass("player")) or nil
    return { tab = s.tab, roles = s.roles, classes = s.classes, newOnly = s.newOnly, text = s.text, without = without,
             minLevel = s.minLevel, maxLevel = s.maxLevel, sort = s.sort, activities = db.activities,
             distance = function(e) return ns.Geo.Distance(e.area) end }
end

local function Ago(s)
    local L = ns.L
    if s < 60 then return L.agoSecs:format(math.floor(s)) end
    return L.agoMins:format(math.floor(s / 60))
end

local function Status()
    local L, S = ns.L, ns.Search
    local st = S.State()
    if st.searching then return S.Due() and L.stFailed or L.stSearching, "accent" end
    if st.failed then return L.stFailed, "bad" end
    if not st.at then return L.stFirst, "dim" end
    local fresh = frame.fresh and frame.fresh > 0 and ("     " .. Theme.Hex("accentSoft") .. L.stFresh:format(frame.fresh) .. "|r") or ""
    -- one clock: with the auto refresh on only when the next one comes, else how old the list is
    if not S.Auto() then
        return L.stAt:format(Ago(GetTime() - st.at)) .. fresh .. "     " .. Theme.Hex("muted") .. L.stAutoOff .. "|r", "dim"
    end
    if S.Due() then return L.due .. fresh, "dim" end
    return L.stAutoIn:format(math.ceil(S.Left() or 0)) .. fresh, "dim"
end

local function Tick()
    if not (frame and frame:IsShown()) then return end
    local text, role = Status()
    frame.status:SetText(text)
    Theme.Color(frame.status, role)
    local S = ns.Search
    local left, every = S.Left(), S.Every()
    local w = frame.refresh:GetWidth() - 2
    -- the countdown fills the bar; when due the full bar breathes (the button itself stays solid)
    if left and not S.State().searching then
        frame.bar:SetWidth(math.max(1, w * (1 - left / every)))
        frame.bar:Show()
    else
        frame.bar:Hide()
    end
    local pulse = S.Due() and (0.45 + 0.55 * math.abs(math.sin(GetTime() * 3))) or 0.9
    Theme.Paint(frame.bar, "progress", pulse)
    frame.refresh:SetLabel(S.State().searching and not S.Due() and ns.L.searching or ns.L.refresh)
    frame.ageTick = (frame.ageTick or 0) + 1
    if frame.ageTick % 20 == 0 then frame.list:Layout() end  -- the cards' ages, every 5 s
end

local TOOLBAR, TOP = 46, 82
local ABOVE, BELOW, FOOT = 4, 8, 40
local function Place()
    frame.group:Update()
    local fixed = TOP + 4 + frame.group:GetHeight() + ABOVE + BELOW + FOOT
    local h = frame.filters:Refresh(frame:GetHeight() - fixed - 78)
    local groupTop = TOP + h + 4
    local edge = groupTop + frame.group:GetHeight() + ABOVE
    frame.group:ClearAllPoints()
    frame.group:SetPoint("TOPLEFT", PAD, -groupTop)
    frame.group:SetPoint("RIGHT", -PAD, 0)
    frame.controls:SetHeight(edge - 1)
    frame.list:ClearAllPoints()
    frame.list:SetPoint("TOPLEFT", PAD, -edge - BELOW)
    frame.list:SetPoint("BOTTOMRIGHT", -PAD + 4, FOOT)
end

local function Build()
    local L, db = ns.L, ns.db
    frame = Theme.Box(UIParent, "bg", 0.97, "line")
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetMovable(true)
    frame:SetResizable(true)
    frame:SetResizeBounds(680, 440, 1400, 1100)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        db.pos = { x = self:GetLeft(), y = self:GetTop() }
        ns.Panel.Refit()
    end)
    frame:SetScript("OnMouseDown", function() ns.Search.Touch() end)
    frame:SetScript("OnHide", function()  -- Escape hides the frame itself: the popovers go with it
        ns.Picker.Hide()
        ns.Settings.Hide()
        ns.FilterMenu.Hide()
        if frame.filters.sortMenu then frame.filters.sortMenu:Hide() end
        ns.Whisper.Hide()
    end)
    _G["KerrLFGWindow"] = frame
    tinsert(UISpecialFrames, "KerrLFGWindow")

    frame.controls = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
    frame.controls:SetPoint("TOPLEFT", 1, -1)
    frame.controls:SetPoint("TOPRIGHT", -1, -1)
    Theme.Paint(frame.controls, "accentDim", 0.26)
    local separator = frame:CreateTexture(nil, "BORDER")
    separator:SetPoint("BOTTOMLEFT", frame.controls, "BOTTOMLEFT")
    separator:SetPoint("BOTTOMRIGHT", frame.controls, "BOTTOMRIGHT")
    separator:SetHeight(1)
    Theme.Paint(separator, "line")

    -- header
    local logo = frame:CreateTexture(nil, "ARTWORK")
    logo:SetSize(28, 28)
    logo:SetPoint("TOPLEFT", PAD, -PAD + 4)
    logo:SetTexture("Interface\\AddOns\\KerrLFG\\Media\\Icon")
    local brand = Theme.Text(frame, 20, "text")
    frame.brand = brand
    brand:SetPoint("LEFT", logo, "RIGHT", 8, 0)
    brand:SetText("Kerr" .. Theme.Hex("accent") .. "LFG|r")
    frame.count = Theme.Text(frame, 11, "muted")
    frame.count:SetPoint("LEFT", brand, "RIGHT", 12, -1)
    local close = W.Button(frame, "×", "ghost", function() Window.Hide() end, true)
    close:SetSize(30, 28)
    close:SetPoint("TOPRIGHT", -PAD, -12)
    local gear = W.Button(frame, "", "ghost", function(self) ns.Settings.Toggle(self) end)
    frame.gear = gear
    ns.Text(function()
        gear:SetLabel(L.settings)
        gear:SetSize(gear.label:GetStringWidth() + 24, 28)
    end)
    gear:SetPoint("RIGHT", close, "LEFT", -6, 0)
    frame.inbox = W.IconButton(frame, "transmog-icon-chat", 18, function() ns.Panel.OpenUnread() end,
        function() return ns.Panel.InboxTip() end)
    frame.inbox:SetPoint("RIGHT", gear, "LEFT", -6, 0)
    frame.inbox.badge = Theme.Box(frame.inbox, "accent", 1, false)
    frame.inbox.badge:SetSize(16, 14)
    frame.inbox.badge:SetPoint("TOPRIGHT", 3, 3)
    frame.inbox.badge.text = Theme.Text(frame.inbox.badge, 9, "onAccent")
    frame.inbox.badge.text:SetPoint("CENTER", 0, 0)

    -- toolbar
    local pick = W.Button(frame, "", "ghost", function(self) ns.Picker.Toggle(self) end)
    pick:SetSize(240, 32)
    pick:SetPoint("TOPLEFT", PAD, -TOOLBAR)
    pick.label:ClearAllPoints()
    pick.label:SetPoint("LEFT", 12, 0)
    pick.label:SetPoint("RIGHT", -26, 0)
    pick.caret = pick:CreateTexture(nil, "OVERLAY")
    pick.caret:SetSize(12, 12)
    pick.caret:SetPoint("RIGHT", -10, 0)
    pick.caret:SetAtlas("common-dropdown-c-button-hover-arrow")
    frame.pick = pick
    frame.refresh = W.Button(frame, "", "primary", function() ns.Search.Run() end)
    ns.Text(function()  -- wide enough for "refresh"; the label itself follows the search state on every refresh
        frame.refresh:SetLabel(L.refresh)
        frame.refresh:SetSize(math.max(140, frame.refresh.label:GetStringWidth() + 28), 32)
    end)
    frame.refresh:HookScript("OnEnter", function(self)
        local hint = ns.Search.Auto() and L.setAutoDesc or L.stAutoOff
        if ns.Search.Due() then hint = db.anyKey and L.stDueKey or L.stDueClick end
        W.Tip(self, L.refresh, { hint })
    end)
    frame.refresh:HookScript("OnLeave", function() GameTooltip:Hide() end)
    frame.refresh:SetPoint("TOPRIGHT", -PAD, -TOOLBAR)
    frame.bar = frame.refresh:CreateTexture(nil, "OVERLAY")
    frame.bar:SetHeight(3)
    frame.bar:SetPoint("BOTTOMLEFT", 1, 1)
    Theme.Paint(frame.bar, "progress", 0.9)
    local search = W.Input(frame, "", function(text)
        db.filters.text = text
        Window.Refresh()
    end)
    ns.Text(function() search:SetHint(L.filterHint) end)
    search:SetHeight(32)
    search:SetPoint("LEFT", pick, "RIGHT", 8, 0)
    search:SetPoint("RIGHT", frame.refresh, "LEFT", -8, 0)
    frame.search = search

    -- filters
    frame.filters = ns.FilterBar.New(frame)
    frame.filters:SetPoint("TOPLEFT", PAD, -TOP)
    frame.filters:SetPoint("RIGHT", -PAD, 0)

    -- list (placed by Place)
    frame.list = ns.Cards.New(frame)
    frame.pending = W.Button(frame, "", "quiet", function()
        frame.list.order, frame.list.offset = nil, 0
        Window.Refresh()
    end, true)
    frame.pending:SetPoint("LEFT", brand, "RIGHT", 12, 0)
    frame.pending:SetHeight(24)
    frame.reset = W.Button(frame.list, "", "ghost", function()
        ns.FilterMenu.Reset()
        frame.search.edit:SetText("")
        Window.Refresh()
    end)
    ns.Text(function()
        frame.reset:SetLabel(L.resetAll)
        frame.reset:SetSize(frame.reset.label:GetStringWidth() + 32, 30)
    end)
    frame.reset:SetPoint("TOP", frame.list.empty, "BOTTOM", 0, -16)
    frame:SetScript("OnSizeChanged", function() Place() ns.Panel.Refit() end)

    -- footer
    local line = frame:CreateTexture(nil, "BORDER")
    line:SetHeight(1)
    line:SetPoint("BOTTOMLEFT", 1, 32)
    line:SetPoint("BOTTOMRIGHT", -1, 32)
    Theme.Paint(line, "line")
    frame.status = Theme.Text(frame, 11, "dim")
    frame.status:SetPoint("BOTTOMLEFT", PAD, 11)
    frame.group = ns.Lineup.New(frame)
    local right
    local offers = ns.Actions.Offers()
    frame.offers = {}
    for _, role in ipairs({ "dps", "healer", "tank" }) do
        local chip = W.Chip(frame, nil, Theme.ROLE_ATLAS[role], function(on)
            offers[role] = on or nil
            Window.Refresh()
        end, function() return L["role_" .. role] .. "\n" .. L.offerHelp end)
        chip:SetSize(27, 24)
        chip.icon:SetSize(18, 18)
        frame.offers[role] = chip
        chip:SetOn(offers[role])
        if right then chip:SetPoint("RIGHT", right, "LEFT", -4, 0) else chip:SetPoint("BOTTOMRIGHT", -26, 4) end
        right = chip
    end
    local label = Theme.Text(frame, 11, "dim")
    ns.Text(function() label:SetText(L.offerTitle) end)
    frame.offerLabel = label
    label:SetPoint("RIGHT", right, "LEFT", -8, 0)
    frame.status:SetPoint("RIGHT", label, "LEFT", -12, 0)
    local grip = CreateFrame("Button", nil, frame)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -3, 3)
    grip.t = grip:CreateTexture(nil, "OVERLAY")
    grip.t:SetAllPoints()
    grip.t:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    -- own sizing from the cursor's absolute position: the client's StartSizing keeps counting past the size
    -- bounds, so the corner drifts away from the cursor
    grip:SetScript("OnMouseDown", function(self)
        local left, top = frame:GetLeft(), frame:GetTop()
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
        local x, y = GetCursorPosition()
        self.drag = { x = x, y = y, w = frame:GetWidth(), h = frame:GetHeight() }
    end)
    grip:SetScript("OnUpdate", function(self)
        local d = self.drag
        if not d then return end
        if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then self:GetScript("OnMouseUp")(self) return end
        local x, y = GetCursorPosition()
        local scale = frame:GetEffectiveScale()
        local minW, minH, maxW, maxH = frame:GetResizeBounds()
        frame:SetSize(math.max(minW, math.min(maxW, d.w + (x - d.x) / scale)),
                      math.max(minH, math.min(maxH, d.h - (y - d.y) / scale)))
    end)
    grip:SetScript("OnMouseUp", function(self)
        self.drag = nil
        ns.Panel.SizeSaved()
        db.size = { w = frame:GetWidth(), h = frame:GetHeight() }
        db.pos = { x = frame:GetLeft(), y = frame:GetTop() }
    end)

    -- a key press runs a due refresh; the input still reaches the game
    frame.keys = CreateFrame("Frame", nil, frame)
    frame.keys:SetScript("OnKeyDown", function()
        if db.anyKey then ns.Search.Key() end
    end)
    if not InCombatLockdown() then
        frame.keys:EnableKeyboard(true)
        frame.keys:SetPropagateKeyboardInput(true)
    end

    frame.ticker = 0
    frame:SetScript("OnUpdate", function(_, dt)
        frame.ticker = frame.ticker + dt
        if frame.ticker >= 0.25 then
            frame.ticker = 0
            Tick()
        end
    end)
end

ns.Theme.OnApply(function()
    if not frame then return end
    frame.brand:SetText("Kerr" .. Theme.Hex("accent") .. "LFG|r")
    Window.Refresh()
end)

ns.OnLocale(function() Window.Refresh() end)

function Window.Refresh()
    if not (frame and frame:IsShown()) then return end
    local L = ns.L
    local f = Window.Filters()
    local entries = ns.Search.Entries()
    for _, e in ipairs(entries) do ns.Results.Select(e, f.activities) end
    local shown = ns.Filter.List(entries, f)
    local me = ns.Me.Read()
    local players = f.tab == "players"
    local plan = (players or #me.variants > 1) and ns.Recruit.Build(entries, f, me)
    frame.plan = players and plan or nil
    frame.group.me = plan and plan.me or me
    frame.fresh = 0
    for _, entry in ipairs(shown) do if entry.new then frame.fresh = frame.fresh + 1 end end
    frame.list:SetEntries(shown)
    local st = ns.Search.State()
    frame.list.empty:SetText(not st.at and L.emptyFirst or (#entries == 0 and L.emptyNone or Window.EmptyCause(entries, f)))
    frame.reset:SetShown(#shown == 0 and #entries > 0)
    frame.pick:SetLabel(ns.Picker.Label())
    local pending = frame.list.queued
    frame.pending:SetShown(pending ~= nil)
    frame.count:SetShown(pending == nil)
    if pending then
        frame.pending:SetLabel("↑  " .. (pending > 0 and L.stFresh:format(pending) or L.refresh))
        frame.pending:SetWidth(frame.pending.label:GetStringWidth() + 16)
    end
    frame.count:SetText(st.at and L.countLine:format(#shown, #entries) or "")
    Place()
    Tick()
    Window.Badge()
    ns.Panel.Refresh()
end

-- why nothing shows: the other tab has entries, the text filter, else the filters
function Window.EmptyCause(entries, f)
    local L = ns.L
    local g, p = ns.Filter.Count(entries, f)
    local other = f.tab == "players" and g or p
    if other > 0 then
        return L.emptyOtherTab:format(f.tab == "players" and L.tabGroups or L.tabPlayers, other)
    end
    if f.text and f.text ~= "" then return L.emptyText:format(f.text) end
    return L.emptyFiltered
end

-- the unread whispers on the header's chat button
function Window.Badge()
    if not frame then return end
    local n = ns.Inbox.Unread()
    frame.inbox.badge:SetShown(n > 0)
    frame.inbox.badge.text:SetText(n > 9 and "9+" or tostring(n))
end

function Window.Show()
    if not frame then Build() end
    local db = ns.db
    frame:ClearAllPoints()
    if db.pos and db.pos.x then
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", db.pos.x, db.pos.y)
    else
        frame:SetPoint("CENTER")
    end
    frame:SetSize(db.size and db.size.w or 900, db.size and db.size.h or 620)
    frame.search.edit:SetText(db.filters.text or "")
    frame:Show()
    ns.Panel.Refit()
    Window.Refresh()
    if ns.Inbox.Unread() > 0 then ns.Panel.Show() end
    ns.Tour.Offer()
end

function Window.Hide() if frame then frame:Hide() end end

function Window.Shown() return frame ~= nil and frame:IsShown() end
function Window.Toggle() if Window.Shown() then Window.Hide() else Window.Show() end end
