--[[
  GroupTip: the hover card of a listing in the theme - its dungeons and size, zone, bosses down, the note (gold with
  a bar, as on the card; "…" while a search runs), then one row per member: role icons (the assigned role, else every role offered), class
  icon, name in class colour, a crown for the leader, level right. Members sorted tank, healer, dps, no role; the
  leader first within a role; members the client did not give count as "+n".
  GroupTip.Rows(e) -> { { name, class, level, leader, roles = { "tank"... } }... }, missing (n)
  GroupTip.Show(owner, e) (right of owner, else left when the screen ends);  GroupTip.Hide(owner?) (only when
  shown for that owner);  GroupTip.Owner() -> the frame it is shown for | nil
  GroupTip.Beside(f, on): places a card right of on, else left when the screen ends (shared with LineupTip)
]]
local _, ns = ...
local GroupTip = {}
ns.GroupTip = GroupTip

local Theme = ns.Theme
local WIDTH, PAD, ROW, ICON = 290, 12, 20, 16
local ORDER = { "tank", "healer", "dps" }
local RANK = { tank = 1, healer = 2, dps = 3 }
local CROWN = "Interface\\GroupFrame\\UI-Group-LeaderIcon"

local frame, owner

local function RolesOf(m)
    if m.role then return { m.role } end
    local out = {}
    for _, r in ipairs(ORDER) do if m.offers and m.offers[r] then out[#out + 1] = r end end
    return out
end

function GroupTip.Rows(e)
    local rows = {}
    for _, m in ipairs(e.members or {}) do
        rows[#rows + 1] = { name = m.name or "?", class = m.class, level = m.level, leader = m.leader == true,
                            roles = RolesOf(m) }
    end
    if #rows == 0 and e.leader then  -- a solo listing the client gave no member for
        rows[1] = { name = e.leader, class = e.class, level = e.level, leader = true, roles = RolesOf({ offers = e.offers }) }
    end
    local function Rank(row) return RANK[row.roles[1] or ""] or 4 end
    for i, row in ipairs(rows) do row.at = i end
    table.sort(rows, function(a, b)
        if Rank(a) ~= Rank(b) then return Rank(a) < Rank(b) end
        if a.leader ~= b.leader then return a.leader end
        return a.at < b.at
    end)
    return rows, math.max(0, (e.numMembers or #rows) - #rows)
end

local function Build()
    local f = CreateFrame("Frame", nil, UIParent)
    Theme.Skin(f, "bg", 0.97, "line")
    f:SetFrameStrata("TOOLTIP")
    f:SetClampedToScreen(true)
    f:SetWidth(WIDTH)
    f:Hide()
    f.title = Theme.Text(f, 13, "text")
    f.title:SetWordWrap(true)
    f.title:SetPoint("TOPLEFT", PAD, -PAD)
    f.size = Theme.Text(f, 12, "muted")
    f.size:SetPoint("TOPRIGHT", -PAD, -PAD)
    f.title:SetPoint("RIGHT", f.size, "LEFT", -8, 0)
    f.sub = Theme.Text(f, 11, "muted")
    f.bosses = Theme.Text(f, 11, "warn")
    f.noteBar = f:CreateTexture(nil, "ARTWORK")
    f.noteBar:SetWidth(2)
    Theme.Paint(f.noteBar, "listingNote")
    f.note = Theme.Text(f, 12, "listingNote")
    f.note:SetWordWrap(true)
    f.note:SetMaxLines(4)
    f.line = f:CreateTexture(nil, "ARTWORK")
    f.line:SetHeight(1)
    Theme.Paint(f.line, "line")
    f.more = Theme.Text(f, 11, "muted")
    f.rows = {}
    return f
end

local function Row(i)
    local r = frame.rows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, frame)
    r:SetHeight(ROW)
    r.roles = {}
    for k = 1, 3 do
        local t = r:CreateTexture(nil, "ARTWORK")
        t:SetSize(ICON, ICON)
        r.roles[k] = t
    end
    r.class = r:CreateTexture(nil, "ARTWORK")
    r.class:SetSize(ICON, ICON)
    r.name = Theme.Text(r, 12, "text")
    r.crown = r:CreateTexture(nil, "ARTWORK")
    r.crown:SetSize(12, 12)
    r.crown:SetTexture(CROWN)
    r.crown:SetPoint("LEFT", r.name, "RIGHT", 4, 0)
    r.level = Theme.Text(r, 11, "muted")
    r.level:SetPoint("RIGHT", 0, 0)
    r.level:SetJustifyH("RIGHT")
    frame.rows[i] = r
    return r
end

local function Title(e)
    local names = ns.Results.DungeonNames(e, ns.db and ns.db.activities)
    return #names > 0 and table.concat(names, " · ") or (e.leader or "")
end

local function Place(r, row, cols, y)
    local L = ns.L
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", PAD, y)
    r:SetPoint("RIGHT", -PAD, 0)
    for k, t in ipairs(r.roles) do
        local role = row.roles[k]
        t:SetShown(role ~= nil)
        if role then t:SetAtlas(Theme.ROLE_ATLAS[role]) end
        t:ClearAllPoints()
        t:SetPoint("LEFT", (k - 1) * (ICON + 2), 0)
    end
    local x = cols * (ICON + 2) + (cols > 0 and 4 or 0)
    local atlas = Theme.ClassAtlas(row.class)
    r.class:SetShown(atlas ~= nil)
    if atlas then r.class:SetAtlas(atlas) end
    r.class:ClearAllPoints()
    r.class:SetPoint("LEFT", x, 0)
    r.name:ClearAllPoints()
    r.name:SetPoint("LEFT", r.class, "RIGHT", 6, 0)
    r.name:SetText(ns.Inbox.Display(row.name))
    r.name:SetTextColor(ns.Data.ClassColor(row.class))
    r.level:SetText(row.level and L.levelShort:format(row.level) or "")
    local room = WIDTH - 2 * PAD - x - ICON - 6 - r.level:GetStringWidth() - 8 - (row.leader and 16 or 0)
    r.name:SetWidth(math.max(20, math.min(room, r.name:GetStringWidth() + 2)))
    r.crown:SetShown(row.leader)
    r:Show()
end

function GroupTip.Show(on, e)
    if not (on and e) then return end
    frame = frame or Build()
    owner = on
    local L = ns.L
    frame.title:SetText(Title(e))
    frame.size:SetText(e.solo and "" or L.members:format(e.numMembers or #e.members, e.size or 5))
    local y = -PAD - frame.title:GetStringHeight() - 4
    local function Put(fs, shown, text, gap)
        fs:SetShown(shown)
        if not shown then return end
        fs:SetText(text)
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", PAD + (gap or 0), y)
        fs:SetPoint("RIGHT", -PAD, 0)
        y = y - fs:GetStringHeight() - 4
    end
    Put(frame.sub, e.area ~= nil, e.area)
    Put(frame.bosses, (e.bosses or 0) > 0, L.bossesDown:format(e.bosses or 0))
    local noted = e.comment ~= nil and e.comment:find("%S") ~= nil
    frame.noteBar:SetShown(noted)
    if noted then y = y - 2 end
    local top = y
    local searching = ns.Search.State().searching  -- the note is drawn from the dropped result: "unknown"
    Theme.Color(frame.note, searching and "muted" or "listingNote")
    Put(frame.note, noted, searching and "\226\128\166" or e.comment, 9)
    if noted then
        frame.noteBar:ClearAllPoints()
        frame.noteBar:SetPoint("TOPLEFT", PAD, top)
        frame.noteBar:SetHeight(math.max(12, top - y - 4))
    end
    y = y - 4
    frame.line:ClearAllPoints()
    frame.line:SetPoint("TOPLEFT", PAD, y)
    frame.line:SetPoint("RIGHT", -PAD, 0)
    y = y - 7
    local rows, missing = GroupTip.Rows(e)
    local cols = 0
    for _, row in ipairs(rows) do cols = math.max(cols, #row.roles) end
    for i, row in ipairs(rows) do
        Place(Row(i), row, cols, y)
        y = y - ROW
    end
    for i = #rows + 1, #frame.rows do frame.rows[i]:Hide() end
    Put(frame.more, missing > 0, "+" .. missing)
    frame:SetHeight(-y + PAD - 2)
    GroupTip.Beside(frame, on)
    frame:Show()
end

function GroupTip.Beside(f, on)
    local width = f:GetWidth()
    f:ClearAllPoints()
    local right = on:GetRight() or 0
    if right + width + 12 > (UIParent:GetRight() or right + width + 12) then
        f:SetPoint("TOPRIGHT", on, "TOPLEFT", -8, 0)
    else
        f:SetPoint("TOPLEFT", on, "TOPRIGHT", 8, 0)
    end
end

function GroupTip.Owner() return frame and frame:IsShown() and owner or nil end

function GroupTip.Hide(on)
    if frame and (on == nil or on == owner) then frame:Hide() owner = nil end
end
