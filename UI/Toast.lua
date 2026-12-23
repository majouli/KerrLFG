--[[
  Toast: a short note at the top of the screen when someone whispers while the window is closed - class icon, who,
  the message. A click opens the window with the whispers; it fades out after SHOW s.
  Toast.Show(person);  Toast.Hide()
]]
local _, ns = ...
local Toast = {}
ns.Toast = Toast

local Theme = ns.Theme
local SHOW, FADE = 8, 0.6
local frame

local function Build()
    frame = CreateFrame("Button", nil, UIParent)
    Theme.Skin(frame, "bg", 0.97, "accentDim")
    frame:SetSize(340, 62)
    frame:SetPoint("TOP", 0, -120)
    frame:SetFrameStrata("DIALOG")
    frame:Hide()
    local stripe = frame:CreateTexture(nil, "ARTWORK")
    stripe:SetPoint("TOPLEFT", 1, -1)
    stripe:SetPoint("BOTTOMLEFT", 1, 1)
    stripe:SetWidth(3)
    Theme.Paint(stripe, "accent")
    frame.icon = frame:CreateTexture(nil, "ARTWORK")
    frame.icon:SetSize(34, 34)
    frame.icon:SetPoint("LEFT", 14, 0)
    frame.title = Theme.Text(frame, 13, "text")
    frame.title:SetPoint("TOPLEFT", frame.icon, "TOPRIGHT", 10, -1)
    frame.title:SetPoint("RIGHT", -12, 0)
    frame.text = Theme.Text(frame, 12, "dim")
    frame.text:SetPoint("BOTTOMLEFT", frame.icon, "BOTTOMRIGHT", 10, 1)
    frame.text:SetPoint("RIGHT", -12, 0)
    frame:SetScript("OnClick", function()  -- shows that message: its conversation (or the whisper list)
        frame:Hide()
        local p = frame.person
        if p and ns.db.chat ~= false then ns.Panel.Chat(p.name) else ns.Panel.Show("inbox") end
    end)
    ns.Stable.Guard(frame, function() return frame.person end)
    frame:SetScript("OnUpdate", function(self, dt)
        self.left = self.left - dt
        if self:IsMouseOver() then self.left = math.max(self.left, FADE + 1) end
        if self.left <= 0 then self:Hide() return end
        self:SetAlpha(math.min(1, self.left / FADE))
    end)
end

function Toast.Show(person)
    if not person then return end
    if not frame then Build() end
    frame.person = person
    local atlas = Theme.ClassAtlas(person.class)
    if atlas then frame.icon:SetAtlas(atlas) else frame.icon:SetAtlas("transmog-icon-chat") end
    local r, g, b = ns.Data.ClassColor(person.class)
    frame.title:SetText(ns.L.toastWhisper:format(("|cff%02x%02x%02x%s|r"):format(math.floor(r * 255), math.floor(g * 255), math.floor(b * 255), ns.Inbox.Label(person))))
    frame.text:SetText(person.text ~= "" and person.text or "...")
    frame.left = SHOW
    frame:SetAlpha(1)
    frame:Show()
end

function Toast.Hide() if frame then frame:Hide() end end
