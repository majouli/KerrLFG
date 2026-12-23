--[[ Tags: compact facts and optional quote, constrained to the available row width. ]]
local _, ns = ...
local Tags = {}
ns.Tags = Tags

local Theme = ns.Theme
local H, PADX, GAP = 18, 5, 7
local KIND = {
    dungeon = { bg = "accent", alpha = 0.12, text = "accentSoft" },
    dungeonOther = { bg = "accent", alpha = 0.05, text = "dim" },
    size = { bg = "raised", alpha = 1, text = "text" },
    level = { bg = "surface", alpha = 0, text = "dim" },
    zone = { bg = "surface", alpha = 0, text = "dim" },
    zoneNear = { bg = "surface", alpha = 0, text = "dim" },
    zoneFar = { bg = "surface", alpha = 0, text = "muted" },
    warn = { bg = "warn", alpha = 0.16, text = "warn" },
    good = { bg = "good", alpha = 0.16, text = "good" },
    bad = { bg = "bad", alpha = 0.16, text = "bad" },
    info = { bg = "info", alpha = 0.16, text = "info" },
    plain = { bg = "raised", alpha = 1, text = "dim" },
}

local function Pill(row)
    local p = CreateFrame("Frame", nil, row)
    p:SetHeight(H)
    p.bg = p:CreateTexture(nil, "BACKGROUND")
    p.bg:SetAllPoints()
    p.text = Theme.Text(p, 10, "text")
    return p
end

local function Fill(p, item)
    local k = KIND[item.kind] or KIND.plain
    Theme.Paint(p.bg, k.bg, k.alpha)
    local pad = k.alpha == 0 and 1 or PADX
    p.text:ClearAllPoints()
    p.text:SetPoint("LEFT", pad, 0)
    if item.rgb then p.text:SetTextColor(item.rgb[1], item.rgb[2], item.rgb[3]) else Theme.Color(p.text, k.text) end
    p.text:SetText(item.text)
    p:SetWidth(pad * 2 + p.text:GetStringWidth())
end

local function Fit(row, i, item, room)
    local p = row.pills[i]
    if item and item.text and item.text ~= "" and room > GAP then
        if not p then p = Pill(row) row.pills[i] = p end
        Fill(p, item)
        local width = p:GetWidth() + GAP
        if width <= room then
            p:Show()
            return room - width
        end
    end
    if p then p:Hide() end
    return room
end

-- the zone pill's kind by how far the zone is from the player (Geo)
function Tags.ZoneKind(area)
    local band = ns.Geo.Band(ns.Geo.Distance(area))
    return band == "near" and "zoneNear" or band == "far" and "zoneFar" or "zone"
end

function Tags.New(parent)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(H)
    row.pills = {}
    row.quote = Theme.Text(row, 11, "quote")
    function row:Set(items, quote, note)
        local width = self:GetWidth() or 0
        local room = width > 0 and width + GAP or math.huge
        -- Reserve priority labels first, then position every label in its original order.
        for i, item in ipairs(items) do
            if item.priority then room = Fit(self, i, item, room) end
        end
        local x = 0
        for i = 1, math.max(#items, self.count or 0) do
            local item = items[i]
            if not (item and item.priority) then room = Fit(self, i, item, room) end
            local p = self.pills[i]
            if p and p:IsShown() then
                p:ClearAllPoints()
                p:SetPoint("LEFT", x, 0)
                x = x + p:GetWidth() + GAP
            end
        end
        self.count = #items
        self.quote:ClearAllPoints()
        self.quote:SetPoint("LEFT", x + 3, 0)
        self.quote:SetPoint("RIGHT", 0, 0)
        if quote and quote ~= "" then
            Theme.Color(self.quote, "quote")
            self.quote:SetText("\226\128\156" .. quote .. "\226\128\157")
        else
            Theme.Color(self.quote, "muted")
            self.quote:SetText(note or "")
        end
    end
    return row
end
