--[[
  Widgets: the controls, all drawn by Theme. Every click is also the player's touch for a due auto refresh
  (Search.Touch), so the window refreshes on whatever the player clicks there.
  W.Button(parent, text, kind ("primary" | "ghost" | "danger"), onClick, noTouch) -> button (b:SetLabel(text), b:SetKind(kind))
    noTouch: the click makes a restricted call or hides the button with its window (the client then blocks a search)
  W.IconButton(parent, atlas, size, onClick, tip) -> button
  W.Chip(parent, label, atlas, onToggle(on)) -> chip (c:SetOn(on), c.on, c:SetLabel(text))
  W.Segments(parent, keys, labelFn, onPick(key)) -> frame (s:Select(key), s:SetLabels())
  W.Tabs(parent, keys, labelFn -> text, count?, onPick(key)) -> frame: text tabs, the picked one underlined (what is shown,
    not a filter); a count has room for three digits, so a changing count never moves what follows
  W.Switch(parent, get, set(on)) -> an on/off switch (s:Sync());  W.Check(parent, label, get, set(on), locked) -> a
    check box with its label (locked: always ticked, greyed; c:Sync())
  W.Input(parent, placeholder, onChange(text)) -> edit box (i:SetHint(placeholder))
  W.Range(parent, label, onChange(min, max)) -> a level range "label [from] - [to]" (nil: open end; r:Set(min, max), r:SetLabel(text))
  W.Tip(owner, title, lines)
  W.Popover(frame) -> a click anywhere outside it (and outside frame.anchor, the button that toggles it) hides it
  W.Typing(editBox, area) -> a click anywhere outside area gives the keyboard back to the game (the client itself leaves
    the cursor in an edit box until Escape); not with a modifier held: a shift-click links into the box
  W.MayType() -> the player stands still, so a box may take the keyboard by itself
  W.ClickOutside()  (the handler of GLOBAL_MOUSE_DOWN; for the tests)
]]
local _, ns = ...
local W = {}
ns.Widgets = W

local Theme = ns.Theme

local function Touch() if ns.Search then ns.Search.Touch() end end

local popovers, typing = {}, {}
function W.Popover(frame) popovers[#popovers + 1] = frame end
function W.Typing(e, area) typing[#typing + 1] = { e, area or e } end
function W.MayType()
    local moving = IsPlayerMoving and ns.Plain(IsPlayerMoving(), "boolean")
    return moving ~= true
end
function W.ClickOutside()
    for _, t in ipairs(typing) do
        if t[1]:HasFocus() and not t[2]:IsMouseOver() and not IsModifierKeyDown() then t[1]:ClearFocus() end
    end
    for _, f in ipairs(popovers) do
        if f:IsShown() and not f:IsMouseOver() and not (f.anchor and f.anchor:IsMouseOver()) then f:Hide() end
    end
end
local watcher = CreateFrame("Frame")
pcall(watcher.RegisterEvent, watcher, "GLOBAL_MOUSE_DOWN")
watcher:SetScript("OnEvent", W.ClickOutside)

function W.Tip(owner, title, lines)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetText(title, 1, 1, 1)
    for _, l in ipairs(lines or {}) do
        if type(l) == "table" then GameTooltip:AddLine(l[1], l[2], l[3], l[4], true)
        else GameTooltip:AddLine(l, 0.8, 0.82, 0.9, true) end
    end
    GameTooltip:Show()
end

local function Hover(b, tip)
    b:SetScript("OnEnter", function(self)
        self.hovered = true
        if self.Restyle then self:Restyle() end
        if tip then W.Tip(self, type(tip) == "function" and tip() or tip) end
    end)
    b:SetScript("OnLeave", function(self)
        self.hovered = false
        if self.Restyle then self:Restyle() end
        GameTooltip:Hide()
    end)
end

local STYLE = {
    quiet = { bg = "surface", hover = "hover", text = "dim", hoverText = "accentSoft", alpha = 0, hoverAlpha = 1,
              border = "line", flat = true },
    primary = { bg = "accent", hover = "accent", text = "onAccent", hoverText = "onAccent", alpha = 1, hoverAlpha = 1,
                border = "accent" },
    ghost = { bg = "raised", hover = "hover", text = "dim", alpha = 1, hoverAlpha = 1, border = "line" },
    danger = { bg = "remove", hover = "removeHover", text = "onRemove", hoverText = "onRemove",
               alpha = 1, hoverAlpha = 1, border = "bad" },
}

function W.Button(parent, text, kind, onClick, noTouch)
    local s = STYLE[kind or "ghost"]
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(90, 28)
    Theme.Skin(b, s.bg, s.alpha, s.border)
    b.box = b
    b.label = Theme.Text(b, 12, s.text)
    b.label:SetPoint("CENTER")
    b.label:SetText(text or "")
    function b:SetLabel(t) self.label:SetText(t) end
    function b:SetKind(k)
        if STYLE[k] == s then return end
        s = STYLE[k]
        self:Restyle()
    end
    function b:Restyle()
        Theme.ButtonPaint(self, s, self.hovered, self:IsEnabled())
        Theme.Border(self, s.border, s.flat and 0 or 1)
    end
    b:SetScript("OnClick", function(self, button)
        if onClick then onClick(self, button) end
        if not noTouch then Touch() end
    end)
    b:SetScript("OnEnable", b.Restyle)
    b:SetScript("OnDisable", b.Restyle)
    Hover(b)
    b:Restyle()
    return b
end

function W.IconButton(parent, atlas, size, onClick, tip)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size + 10, size + 10)
    b.hl = b:CreateTexture(nil, "BACKGROUND")
    b.hl:SetAllPoints()
    Theme.Paint(b.hl, "hover", 0)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(size, size)
    b.icon:SetPoint("CENTER")
    b.icon:SetAtlas(atlas)
    function b:Restyle()
        Theme.Paint(self.hl, "hover", self.hovered and 1 or 0)
        self.icon:SetAlpha(self.hovered and 1 or 0.8)
    end
    b:SetScript("OnClick", function(self, button)
        if onClick then onClick(self, button) end
        Touch()
    end)
    Hover(b, tip)
    b:Restyle()
    return b
end

function W.Chip(parent, label, atlas, onToggle, tip)
    local c = CreateFrame("Button", nil, parent)
    c:SetHeight(30)
    Theme.Skin(c, "raised", 1, "line")
    c.box = c
    local x = 10
    if atlas then
        c.icon = c:CreateTexture(nil, "ARTWORK")
        c.icon:SetAtlas(atlas)
        if label and label ~= "" then
            c.icon:SetSize(18, 18)
            c.icon:SetPoint("LEFT", 7, 0)
            x = 30
        else
            c.icon:SetSize(24, 24)
            c.icon:SetPoint("CENTER")
        end
    end
    c.label = Theme.Text(c, 11, "dim")
    c.label:SetPoint("LEFT", x, 0)
    function c:SetLabel(t)  -- the width follows the text
        self.label:SetText(t or "")
        self:SetWidth(t and t ~= "" and (x + self.label:GetStringWidth() + 12) or 34)
    end
    c:SetLabel(label)
    function c:Restyle()
        Theme.Paint(self.box.bg, self.on and "accentDim" or (self.hovered and "hover" or "raised"), 1)
        Theme.Border(self.box, self.on and "accent" or "line")
        Theme.Color(self.label, self.on and "text" or "dim")
        if self.icon then self.icon:SetAlpha((self.on or self.hovered) and 1 or 0.75) end
    end
    function c:SetOn(on) self.on = on and true or false self:Restyle() end
    c:SetScript("OnClick", function(self)
        self:SetOn(not self.on)
        if onToggle then onToggle(self.on) end
        Touch()
    end)
    Hover(c, tip)
    c:SetOn(false)
    return c
end

function W.Segments(parent, keys, labelFn, onPick)
    local f = Theme.Box(parent, "surface", 1, "line")
    f:SetHeight(30)
    f.buttons = {}
    local x = 3
    for _, key in ipairs(keys) do
        local b = CreateFrame("Button", nil, f)
        b:SetHeight(24)
        b:SetPoint("LEFT", x, 0)
        b.bg = b:CreateTexture(nil, "BACKGROUND", nil, 1)
        b.bg:SetAllPoints()
        b.label = Theme.Text(b, 12, "dim")
        b.label:SetPoint("CENTER")
        b.key = key
        b:SetScript("OnClick", function()
            f:Select(key)
            if onPick then onPick(key) end
            Touch()
        end)
        Hover(b)
        function b:Restyle()
            local on = f.selected == self.key
            Theme.Paint(self.bg, on and "pick" or "hover", on and 1 or (self.hovered and 1 or 0))
            Theme.Color(self.label, on and "onPick" or (self.hovered and "text" or "dim"))
        end
        f.buttons[#f.buttons + 1] = b
        x = x + 1
    end
    function f:SetLabels()
        local x2 = 3
        for _, b in ipairs(self.buttons) do
            b.label:SetText(labelFn(b.key))
            b:SetWidth(b.label:GetStringWidth() + 28)
            b:ClearAllPoints()
            b:SetPoint("LEFT", x2, 0)
            x2 = x2 + b:GetWidth() + 2
        end
        self:SetWidth(x2 + 1)
    end
    function f:Select(key)
        self.selected = key
        for _, b in ipairs(self.buttons) do b:Restyle() end
    end
    f:SetLabels()
    return f
end

function W.Tabs(parent, keys, labelFn, onPick)
    local f = CreateFrame("Frame", nil, parent)
    f:SetHeight(32)
    f.buttons = {}
    for _, key in ipairs(keys) do
        local b = CreateFrame("Button", nil, f)
        b:SetHeight(32)
        b.label = Theme.Text(b, 14, "dim")
        b.label:SetPoint("LEFT", 10, 2)
        b.count = Theme.Text(b, 14, "muted")
        b.count:SetPoint("LEFT", b.label, "RIGHT", 6, 0)
        b.count:SetJustifyH("LEFT")
        b.line = b:CreateTexture(nil, "ARTWORK")
        b.line:SetHeight(2)
        b.line:SetPoint("BOTTOMLEFT", 2, 0)
        b.line:SetPoint("BOTTOMRIGHT", -2, 0)
        b.key = key
        b:SetScript("OnClick", function()
            f:Select(key)
            if onPick then onPick(key) end
            Touch()
        end)
        Hover(b)
        function b:Restyle()
            local on = f.selected == self.key
            Theme.Color(self.label, (on or self.hovered) and "text" or "dim")
            Theme.Color(self.count, on and "accentSoft" or "muted")
            Theme.Paint(self.line, "accent", on and 1 or (self.hovered and 0.4 or 0))
        end
        f.buttons[#f.buttons + 1] = b
    end
    function f:SetLabels()
        local x = 0
        for _, b in ipairs(self.buttons) do
            local text, count = labelFn(b.key)
            b.label:SetText(text)
            local w = b.label:GetStringWidth() + 20
            if count then
                b.count:SetText("000")
                w = w + 6 + b.count:GetStringWidth()
                b.count:SetText(tostring(count))
            end
            b.count:SetShown(count ~= nil)
            b:SetWidth(math.ceil(w))
            b:ClearAllPoints()
            b:SetPoint("LEFT", x, 0)
            x = x + b:GetWidth() + 8
        end
        self:SetWidth(math.max(1, x - 8))
    end
    function f:Select(key)
        self.selected = key
        for _, b in ipairs(self.buttons) do b:Restyle() end
    end
    f:SetLabels()
    return f
end

-- a round mask on a texture (pill caps, the knob); without masks the texture stays square
local ROUND = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local function Round(owner, tex)
    if not (owner.CreateMaskTexture and tex.AddMaskTexture) then return end
    local m = owner:CreateMaskTexture()
    m:SetTexture(ROUND, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    m:SetAllPoints(tex)
    tex:AddMaskTexture(m)
end

function W.Dot(parent)
    local dot = parent:CreateTexture(nil, "ARTWORK")
    dot:SetSize(7, 7)
    Theme.Paint(dot, "accent")
    Round(parent, dot)
    return dot
end

-- an on/off pill: green when on (every theme), the knob slides to the side
function W.Switch(parent, get, set)
    local H = 20
    local s = CreateFrame("Button", nil, parent)
    s:SetSize(38, H)
    local left = s:CreateTexture(nil, "BACKGROUND")
    left:SetSize(H, H)
    left:SetPoint("LEFT")
    Round(s, left)
    local right = s:CreateTexture(nil, "BACKGROUND")
    right:SetSize(H, H)
    right:SetPoint("RIGHT")
    Round(s, right)
    s.track = s:CreateTexture(nil, "BACKGROUND")
    s.track:SetPoint("TOPLEFT", H / 2, 0)
    s.track:SetPoint("BOTTOMRIGHT", -H / 2, 0)
    s.parts = { left, s.track, right }
    s.knob = s:CreateTexture(nil, "ARTWORK")
    s.knob:SetSize(H - 6, H - 6)
    Round(s, s.knob)
    function s:Sync()
        local on = get()
        for _, t in ipairs(self.parts) do
            Theme.Paint(t, on and "good" or "line", on and (self.hovered and 1 or 0.85) or (self.hovered and 1 or 0.7))
        end
        Theme.Paint(self.knob, on and "text" or "dim", 1)
        self.knob:ClearAllPoints()
        self.knob:SetPoint(on and "RIGHT" or "LEFT", on and -3 or 3, 0)
    end
    s:SetScript("OnClick", function(self)
        set(not get())
        self:Sync()
        Touch()
    end)
    s:SetScript("OnEnter", function(self) self.hovered = true self:Sync() end)
    s:SetScript("OnLeave", function(self) self.hovered = false self:Sync() end)
    s:Sync()
    return s
end

function W.Check(parent, label, get, set, locked)
    local c = CreateFrame("Button", nil, parent)
    c:SetHeight(20)
    c.box = Theme.Box(c, "surface", 1, "line")
    c.box:SetSize(16, 16)
    c.box:SetPoint("LEFT", 0, 0)
    c.mark = c.box:CreateTexture(nil, "OVERLAY")
    c.mark:SetSize(20, 20)
    c.mark:SetPoint("CENTER", 1, 0)
    c.mark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    c.label = Theme.Text(c, 12, "dim")
    c.label:SetPoint("LEFT", c.box, "RIGHT", 8, 0)
    c.label:SetText(label)
    c:SetWidth(16 + 8 + c.label:GetStringWidth() + 4)
    function c:Sync()
        local on = locked or get()
        self.mark:SetShown(on)
        self.mark:SetDesaturated(locked == true)
        self.mark:SetAlpha(locked and 0.5 or 1)
        Theme.Border(self.box, (self.hovered and not locked) and "accent" or "line")
        Theme.Color(self.label, locked and "muted" or ((on or self.hovered) and "text" or "dim"))
    end
    c:SetScript("OnClick", function(self)
        if not locked then set(not get()) end
        self:Sync()
        Touch()
    end)
    c:SetScript("OnEnter", function(self) self.hovered = true self:Sync() end)
    c:SetScript("OnLeave", function(self) self.hovered = false self:Sync() end)
    c:Sync()
    return c
end

local function Number(box, hint, onChange)
    local e = CreateFrame("EditBox", nil, box)
    e:SetSize(34, 26)
    ns.Fonts.Set(e, 13)
    e:SetJustifyH("CENTER")
    Theme.Color(e, "text")
    e:SetAutoFocus(false)
    e:SetNumeric(true)
    e:SetMaxLetters(2)
    local bg = e:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    Theme.Paint(bg, "surface", 1)
    e.hint = Theme.Text(e, 13, "muted")
    e.hint:SetPoint("CENTER")
    e.hint:SetText(hint)
    local function Sync() e.hint:SetShown((e:GetText() or "") == "" and not e:HasFocus()) end
    e:SetScript("OnTextChanged", function() Sync() onChange() end)
    e:SetScript("OnEditFocusGained", function() Theme.Border(box, "accent") Sync() end)
    e:SetScript("OnEditFocusLost", function() Theme.Border(box, "line") Sync() end)
    e:SetScript("OnEscapePressed", e.ClearFocus)
    e:SetScript("OnEnterPressed", e.ClearFocus)
    e:SetScript("OnTabPressed", function(self) if self.nextBox then self.nextBox:SetFocus() end end)
    e.Sync = Sync
    W.Typing(e)
    return e
end

function W.Range(parent, label, onChange)
    local r = Theme.Box(parent, "raised", 1, "line")
    r:SetHeight(36)
    r:EnableMouse(true)
    r.label = Theme.Text(r, 12, "dim")
    r.label:SetPoint("LEFT", 12, 0)
    local busy = false
    local function Value(e) local n = tonumber(e:GetText() or "") return n and n > 0 and n or nil end
    local function Changed() if not busy and onChange then onChange(Value(r.from), Value(r.to)) end end
    r.from = Number(r, "1", Changed)
    r.from:SetPoint("LEFT", r.label, "RIGHT", 10, 0)
    local dash = Theme.Text(r, 12, "muted")
    dash:SetPoint("LEFT", r.from, "RIGHT", 4, 0)
    dash:SetText("–")
    r.to = Number(r, "60", Changed)
    r.to:SetPoint("LEFT", dash, "RIGHT", 4, 0)
    r.from.nextBox, r.to.nextBox = r.to, r.from
    function r:SetLabel(t)  -- the width follows the text
        self.label:SetText(t)
        self:SetWidth(12 + self.label:GetStringWidth() + 10 + 34 + 4 + 10 + 4 + 34 + 8)
    end
    r:SetLabel(label)
    function r:Set(min, max)
        busy = true
        if not self.from:HasFocus() then self.from:SetText(min and tostring(min) or "") end
        if not self.to:HasFocus() then self.to:SetText(max and tostring(max) or "") end
        self.from.Sync()
        self.to.Sync()
        busy = false
    end
    return r
end

function W.Input(parent, placeholder, onChange, plain)
    local box = Theme.Box(parent, "surface", 1, "line")
    box:SetHeight(30)
    local e = CreateFrame("EditBox", nil, box)
    e:SetPoint("TOPLEFT", plain and 10 or 28, 0)
    e:SetPoint("BOTTOMRIGHT", -24, 0)
    ns.Fonts.Set(e, 12)
    Theme.Color(e, "text")
    e:SetAutoFocus(false)
    e:SetMaxLetters(80)
    box.edit = e
    local icon = box:CreateTexture(nil, "ARTWORK")
    icon:SetSize(14, 14)
    icon:SetPoint("LEFT", 8, 0)
    icon:SetAtlas("common-search-magnifyingglass")
    icon:SetAlpha(0.6)
    icon:SetShown(not plain)
    local hint = Theme.Text(box, 12, "muted")  -- held inside the box: cut with "..." when it is narrow
    hint:SetPoint("LEFT", e, "LEFT", 0, 0)
    hint:SetPoint("RIGHT", e, "RIGHT", 0, 0)
    hint:SetText(placeholder or "")
    function box:SetHint(t) hint:SetText(t or "") end
    local clear = CreateFrame("Button", nil, box)
    clear:SetSize(18, 18)
    clear:SetPoint("RIGHT", -4, 0)
    clear.t = Theme.Text(clear, 13, "muted")
    clear.t:SetPoint("CENTER")
    clear.t:SetText("×")
    clear:SetScript("OnClick", function() e:SetText("") e:ClearFocus() Touch() end)
    local function Sync()
        local t = e:GetText() or ""
        hint:SetShown(t == "" and not e:HasFocus())
        clear:SetShown(t ~= "")
    end
    e:SetScript("OnTextChanged", function(self, user)
        Sync()
        if onChange then onChange(self:GetText() or "") end
    end)
    e:SetScript("OnEditFocusGained", function() Theme.Border(box, "accent") Sync() end)
    e:SetScript("OnEditFocusLost", function() Theme.Border(box, "line") Sync() end)
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    box:EnableMouse(true)
    box:SetScript("OnMouseDown", function() e:SetFocus() Touch() end)
    W.Typing(e, box)
    Sync()
    return box
end
