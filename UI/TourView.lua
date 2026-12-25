--[[
  TourView: shows a tour - the screen dims around the part shown (four shades leave it clear), an accent frame glides
  there (GLIDE s, eased) and a soft ring pulses round it, a bubble beside it gives the step's title and text, dots for
  the steps, Next / Done and Skip. Escape, Skip or combat ends it. Moves by position and alpha only.
  A step: { target = fn() -> frame | { frames } | nil, title = fn() -> text, text = fn() -> text }; a step whose
  target is missing or hidden is left out (several frames: the box round all shown ones).
  TourView.Run(steps, onEnd);  TourView.Stop();  TourView.Running() -> bool;  TourView.Step() -> index | nil
]]
local _, ns = ...
local Theme, W = ns.Theme, ns.Widgets
local TourView = {}
ns.TourView = TourView

local GLIDE, PAD, BUBBLE_W, SHADE = 0.3, 6, 300, 0.72
local FOOT = 74  -- below the text: a gap, the dots row, the buttons row (dots never share it: long labels), the margin
local view, steps, at, onEnd

local function Smooth(p) return p * p * (3 - 2 * p) end

local function Shown(f) return f and f.IsVisible and f:IsVisible() end

-- the box round a step's shown frames (UIParent units: left, right, top, bottom)
local function BoxOf(step)
    local ok, t = pcall(step.target)
    if not ok or not t then return nil end
    local list = type(t) == "table" and not t.GetRect and t or { t }
    local root = UIParent:GetEffectiveScale()
    local l, r, top, b
    for _, f in ipairs(list) do
        if Shown(f) then
            local x, y, w, h = f:GetRect()
            if x and w and h then  -- not laid out yet: no rect
                local s = f:GetEffectiveScale() / root
                l, r = math.min(l or x * s, x * s), math.max(r or (x + w) * s, (x + w) * s)
                b, top = math.min(b or y * s, y * s), math.max(top or (y + h) * s, (y + h) * s)
            end
        end
    end
    if not l then return nil end
    return { l - PAD, r + PAD, top + PAD, b - PAD }
end

local function Build()
    view = CreateFrame("Frame", nil, UIParent)
    view:SetAllPoints(UIParent)
    view:SetFrameStrata("FULLSCREEN_DIALOG")
    view:EnableMouse(true)  -- the tour holds the screen while it runs
    view:EnableKeyboard(true)
    view:SetPropagateKeyboardInput(true)
    view:SetScript("OnKeyDown", function(self, key)
        if key == "ESCAPE" and not InCombatLockdown() then self:SetPropagateKeyboardInput(false) TourView.Stop() end
    end)
    view:RegisterEvent("PLAYER_REGEN_DISABLED")
    view:SetScript("OnEvent", function() TourView.Stop() end)
    view:Hide()
    view.shades = {}
    for i = 1, 4 do
        local s = view:CreateTexture(nil, "BACKGROUND")
        Theme.Paint(s, "bg", SHADE)
        view.shades[i] = s
    end

    view.hole = Theme.Box(view, "bg", 0, "accent")  -- the part shown (gliding); only its frame is drawn
    view.ring = Theme.Box(view, "bg", 0, "accent")
    Theme.Border(view.ring, "accent", 0.45)
    view.ring:SetPoint("TOPLEFT", view.hole, -5, 5)
    view.ring:SetPoint("BOTTOMRIGHT", view.hole, 5, -5)
    local pulse = view.ring:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local a = pulse:CreateAnimation("Alpha")
    a:SetFromAlpha(1)
    a:SetToAlpha(0.15)
    a:SetDuration(0.7)
    a:SetSmoothing("IN_OUT")
    view.pulse = pulse

    local b = Theme.Box(view, "bg", 0.98, "accent")
    b:SetWidth(BUBBLE_W)
    -- fixed widths: the wrapped height is known right after SetText
    b.title = Theme.Text(b, 14, "accentSoft")
    b.title:SetPoint("TOPLEFT", 14, -12)
    b.title:SetWidth(BUBBLE_W - 28)
    b.title:SetWordWrap(true)
    b.title:SetJustifyH("LEFT")
    b.text = Theme.Text(b, 12, "text")
    b.text:SetPoint("TOPLEFT", b.title, "BOTTOMLEFT", 0, -6)
    b.text:SetWidth(BUBBLE_W - 28)
    b.text:SetWordWrap(true)
    b.text:SetJustifyH("LEFT")
    b.text:SetSpacing(2)
    b.next = W.Button(b, "", "primary", function() TourView.Next() end, true)
    b.next:SetPoint("BOTTOMRIGHT", -10, 10)
    b.skip = W.Button(b, "", "ghost", function() TourView.Stop() end, true)
    b.skip:SetPoint("RIGHT", b.next, "LEFT", -6, 0)
    b.dots = {}
    local fade = b:CreateAnimationGroup()
    local f = fade:CreateAnimation("Alpha")
    f:SetFromAlpha(0)
    f:SetToAlpha(1)
    f:SetDuration(0.2)
    b.fade = fade
    view.bubble = b
end

local function Shade(l, r, t, btm)
    local s, w, h = view.shades, UIParent:GetWidth(), UIParent:GetHeight()
    for _, x in ipairs(s) do x:ClearAllPoints() end
    s[1]:SetPoint("TOPLEFT") s[1]:SetPoint("BOTTOMLEFT") s[1]:SetWidth(math.max(0.01, l))
    s[2]:SetPoint("TOPRIGHT") s[2]:SetPoint("BOTTOMRIGHT") s[2]:SetWidth(math.max(0.01, w - r))
    s[3]:SetPoint("TOPLEFT", l, 0) s[3]:SetPoint("TOPRIGHT", -(w - r), 0) s[3]:SetHeight(math.max(0.01, h - t))
    s[4]:SetPoint("BOTTOMLEFT", l, 0) s[4]:SetPoint("BOTTOMRIGHT", -(w - r), 0) s[4]:SetHeight(math.max(0.01, btm))
end

local function Place(box)
    view.hole:ClearAllPoints()
    view.hole:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", box[1], box[4])
    view.hole:SetSize(math.max(1, box[2] - box[1]), math.max(1, box[3] - box[4]))
    Shade(box[1], box[2], box[3], box[4])
end

-- the bubble beside the part: right of it when it fits, else left, else under it, else above it
local function Bubble(box, step, i, n)
    local b, L = view.bubble, ns.L
    b.title:SetText(step.title())
    b.text:SetText(step.text())
    b.next:SetLabel(i == n and L.tourDone or L.tourNext)
    b.next:SetWidth(b.next.label:GetStringWidth() + 28)
    b.skip:SetLabel(L.tourSkip)
    b.skip:SetWidth(b.skip.label:GetStringWidth() + 24)
    b.skip:SetShown(i < n)
    for d = 1, math.max(n, #b.dots) do
        local dot = b.dots[d] or W.Dot(b)
        b.dots[d] = dot
        dot:ClearAllPoints()
        dot:SetPoint("BOTTOMLEFT", 14 + (d - 1) * 12, 48)
        dot:SetShown(d <= n)
        Theme.Paint(dot, d == i and "accent" or "line")
    end
    b:SetHeight(12 + (b.title:GetStringHeight() or 14) + 6 + (b.text:GetStringHeight() or 14) + FOOT)
    b:ClearAllPoints()
    local w, h = UIParent:GetWidth(), b:GetHeight()
    local mid = (box[3] + box[4]) / 2
    if box[2] + 16 + BUBBLE_W < w then b:SetPoint("LEFT", UIParent, "BOTTOMLEFT", box[2] + 16, mid)
    elseif box[1] - 16 - BUBBLE_W > 0 then b:SetPoint("RIGHT", UIParent, "BOTTOMLEFT", box[1] - 16, mid)
    elseif box[4] - 16 - h > 0 then b:SetPoint("TOP", UIParent, "BOTTOMLEFT", (box[1] + box[2]) / 2, box[4] - 16)
    else b:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", (box[1] + box[2]) / 2, box[3] + 16) end
    b:SetClampedToScreen(true)
    b.fade:Play()
end

local function Show(i)
    local step = steps[i]
    local to = step and BoxOf(step)
    if not to then  -- gone meanwhile: the next one
        if step and i < #steps then return Show(i + 1) end
        return TourView.Stop()
    end
    at = i
    local from = view.box
    view.box = to
    if from then
        local t = 0
        view:SetScript("OnUpdate", function(self, dt)
            t = math.min(1, t + dt / GLIDE)
            local p, box = Smooth(t), {}
            for k = 1, 4 do box[k] = from[k] + (to[k] - from[k]) * p end
            Place(box)
            if t >= 1 then self:SetScript("OnUpdate", nil) end
        end)
    else
        Place(to)
    end
    Bubble(to, step, i, #steps)
end

function TourView.Run(list, done)
    if InCombatLockdown() then return end
    if not view then Build() end
    steps, onEnd, view.box, at = list, done, nil, nil
    view:SetPropagateKeyboardInput(true)
    view:Show()
    view.pulse:Play()
    Show(1)
end

function TourView.Next()
    if not at then return end
    if at >= #steps then return TourView.Stop() end
    Show(at + 1)
end

function TourView.Stop()
    if not (view and view:IsShown()) then return end
    view:SetScript("OnUpdate", nil)
    view.pulse:Stop()
    view:Hide()
    steps, at = nil, nil
    local fn = onEnd
    onEnd = nil
    if fn then fn() end
end

function TourView.Running() return view ~= nil and view:IsShown() end
function TourView.Step() return at end
