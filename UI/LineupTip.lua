--[[
  LineupTip: the hover card of the group summary, in the look of GroupTip. The recommended make-up for the target
  (tanks, healers, damage), then per role its seats: a green check for each recommended seat a confirmed member
  fills, "provisional" for a guessed role (no check), "extra" beyond the recommendation, then the open seats - each
  with its suggested class up to 10 players, one "n open seats" row in raids. Members without a role last.
  LineupTip.Sections(t, by) -> { { role, want, filled, rows = { { name, class, check, note = "maybe"|"extra",
      open, count } } } }   (t = Group.Target(), by = Lineup.Count())
  LineupTip.Show(owner, t, by, occupied);  LineupTip.Hide(owner?) (only when shown for that owner);
  LineupTip.Owner() -> the frame it is shown for | nil
]]
local _, ns = ...
local LineupTip = {}
ns.LineupTip = LineupTip

local Theme = ns.Theme
local WIDTH, PAD, ROW, HEAD, ICON = 290, 12, 18, 24, 16
local ROLES = { "tank", "healer", "dps" }
local TONE = { tank = "info", healer = "good", dps = "warn", none = "muted" }
local CHECK = "Interface\\RaidFrame\\ReadyCheck-Ready"

local frame, owner

function LineupTip.Sections(t, by)
    local out = {}
    for _, r in ipairs(ROLES) do
        local want, have = t.slots[r] or 0, by[r] or {}
        local s = { role = r, want = want, filled = 0, rows = {} }
        local maybe = {}
        for _, m in ipairs(have) do
            if m.guessed then
                maybe[#maybe + 1] = m
            else
                local check = s.filled < want
                if check then s.filled = s.filled + 1 end
                s.rows[#s.rows + 1] = { name = m.name, class = m.class, check = check, note = (not check) and "extra" or nil }
            end
        end
        for _, m in ipairs(maybe) do s.rows[#s.rows + 1] = { name = m.name, class = m.class, note = "maybe" } end
        local open = want - #have
        if open > 0 and t.size <= 10 then
            local rec = ns.Lineup.Open(r, want, have)
            for i = 1, open do s.rows[#s.rows + 1] = { open = true, class = rec[i], count = 1 } end
        elseif open > 0 then
            s.rows[#s.rows + 1] = { open = true, count = open }
        end
        if want > 0 or #have > 0 then out[#out + 1] = s end
    end
    if by.none and #by.none > 0 then
        local s = { role = "none", rows = {} }
        for _, m in ipairs(by.none) do s.rows[#s.rows + 1] = { name = m.name, class = m.class } end
        out[#out + 1] = s
    end
    return out
end

local function Build()
    local f = CreateFrame("Frame", nil, UIParent)
    Theme.Skin(f, "bg", 0.97, "line")
    f:SetFrameStrata("TOOLTIP")
    f:SetClampedToScreen(true)
    f:SetWidth(WIDTH)
    f:Hide()
    f.title = Theme.Text(f, 13, "text")
    f.title:SetPoint("TOPLEFT", PAD, -PAD)
    f.size = Theme.Text(f, 12, "muted")
    f.size:SetPoint("TOPRIGHT", -PAD, -PAD)
    f.title:SetPoint("RIGHT", f.size, "LEFT", -8, 0)
    f.rule = Theme.Text(f, 11, "muted")
    f.rule:SetWordWrap(true)
    f.rows = {}
    return f
end

local function Row(i)
    local r = frame.rows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, frame)
    r.mark = r:CreateTexture(nil, "ARTWORK")
    r.mark:SetSize(14, 14)
    r.plus = Theme.Text(r, 14, "muted")
    r.plus:SetText("+")
    r.plus:SetPoint("CENTER", r.mark, "CENTER", 0, 0)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(ICON, ICON)
    r.name = Theme.Text(r, 12, "text")
    r.note = Theme.Text(r, 11, "muted")
    r.note:SetPoint("RIGHT", 0, 0)
    r.note:SetJustifyH("RIGHT")
    r.done = r:CreateTexture(nil, "ARTWORK")
    r.done:SetSize(14, 14)
    r.done:SetTexture(CHECK)
    r.line = r:CreateTexture(nil, "BACKGROUND")
    r.line:SetHeight(1)
    r.line:SetPoint("TOPLEFT")
    r.line:SetPoint("TOPRIGHT")
    Theme.Paint(r.line, "line")
    frame.rows[i] = r
    return r
end

local function Fit(r)
    local room = WIDTH - 2 * PAD - 44 - r.note:GetStringWidth() - (r.done:IsShown() and 18 or 0) - 8
    r.name:SetWidth(math.max(20, math.min(room, r.name:GetStringWidth() + 2)))
end

local function Head(r, s, first)
    local L = ns.L
    r:SetHeight(HEAD)
    r.line:SetShown(not first)
    r.plus:Hide()
    r.mark:Hide()
    r.icon:ClearAllPoints()
    r.icon:SetPoint("LEFT", 0, -2)
    r.icon:SetShown(Theme.ROLE_ATLAS[s.role] ~= nil)
    if Theme.ROLE_ATLAS[s.role] then r.icon:SetAtlas(Theme.ROLE_ATLAS[s.role]) end
    r.icon:SetAlpha(1)
    r.name:ClearAllPoints()
    r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
    r.name:SetText(L["rosterHead_" .. s.role])
    Theme.Color(r.name, TONE[s.role])
    local met = s.want and s.want > 0 and s.filled >= s.want
    r.note:ClearAllPoints()
    r.note:SetPoint("RIGHT", met and -18 or 0, -2)
    r.note:SetText(s.want and (s.filled .. "/" .. s.want) or tostring(#s.rows))
    Theme.Color(r.note, met and "good" or "text")
    r.done:ClearAllPoints()
    r.done:SetPoint("RIGHT", 0, -2)
    r.done:SetShown(met == true)
    Fit(r)
end

local function Seat(r, row)
    local L = ns.L
    r:SetHeight(ROW)
    r.line:Hide()
    r.mark:ClearAllPoints()
    r.mark:SetPoint("LEFT", 6, 0)
    r.mark:SetTexture(CHECK)
    r.mark:SetShown(row.check == true)
    r.plus:SetShown(row.open == true)
    local atlas = row.class and Theme.ClassAtlas(row.class)
    r.icon:ClearAllPoints()
    r.icon:SetPoint("LEFT", 24, 0)
    r.icon:SetShown(atlas ~= nil)
    if atlas then r.icon:SetAtlas(atlas) end
    r.icon:SetAlpha((row.open or row.note == "maybe") and 0.45 or 1)
    r.name:ClearAllPoints()
    r.name:SetPoint("LEFT", 44, 0)
    if row.open then
        r.name:SetText(row.class and ns.Data.ClassName(row.class)
            or (row.count > 1 and L.lineupOpenN:format(row.count) or L.lineupOpen))
        Theme.Color(r.name, "muted")
    else
        r.name:SetText(ns.Inbox.Display(row.name or "?"))
        r.name:SetTextColor(ns.Data.ClassColor(row.class))
    end
    r.note:ClearAllPoints()
    r.note:SetPoint("RIGHT", 0, 0)
    r.note:SetText(row.open and row.class and L.lineupSuggested or row.note == "maybe" and L.lineupMaybe
        or row.note == "extra" and L.lineupExtra or "")
    Theme.Color(r.note, "muted")
    r.done:Hide()
    Fit(r)
end

function LineupTip.Show(on, t, by, occupied)
    if not (on and t and by) then return end
    frame = frame or Build()
    owner = on
    local L = ns.L
    frame.title:SetText(t.name and L.lineupTitleFor:format(t.name) or L.lineupTitle)
    frame.size:SetText(L.groupCount:format(math.max(1, occupied or 0), t.size))
    frame.rule:ClearAllPoints()
    frame.rule:SetPoint("TOPLEFT", PAD, -PAD - frame.title:GetStringHeight() - 4)
    frame.rule:SetPoint("RIGHT", -PAD, 0)
    frame.rule:SetText(L.lineupRule:format(t.slots.tank or 0, t.slots.healer or 0, t.slots.dps or 0))
    local y = -PAD - frame.title:GetStringHeight() - 4 - frame.rule:GetStringHeight() - 6
    local n = 0
    for k, s in ipairs(LineupTip.Sections(t, by)) do
        n = n + 1
        local r = Row(n)
        Head(r, s, k == 1)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", PAD, y)
        r:SetPoint("RIGHT", -PAD, 0)
        r:Show()
        y = y - HEAD
        for _, row in ipairs(s.rows) do
            n = n + 1
            r = Row(n)
            Seat(r, row)
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", PAD, y)
            r:SetPoint("RIGHT", -PAD, 0)
            r:Show()
            y = y - ROW
        end
    end
    for i = n + 1, #frame.rows do frame.rows[i]:Hide() end
    frame:SetHeight(-y + PAD - 2)
    ns.GroupTip.Beside(frame, on)
    frame:Show()
end

function LineupTip.Owner() return frame and frame:IsShown() and owner or nil end

function LineupTip.Hide(on)
    if frame and (on == nil or on == owner) then frame:Hide() owner = nil end
end
