--[[
  Theme: the look - the picked theme's palette and style (Themes.lua), the client's own font for the player's
  language. Everything drawn goes through these roles, and each painted texture, coloured text, border, skinned
  frame and button is remembered (weak), so Theme.Apply repaints the whole UI at once - no reload.
  Theme.Apply(key);  Theme.key (the theme in use);  Theme.Style() -> "flat" | "blizzard" | "retro";  Theme.C[role]
  Theme.OnApply(fn) (after a repaint: texts with colour codes are set again)
  Theme.Paint(tex, role, alpha?);  Theme.Hex(role) -> "|cffrrggbb";  Theme.Box(parent, role, alpha?, border?) -> frame;
  Theme.Skin(frame, role, alpha?, border?) -> frame (the same on an existing frame, e.g. a button); Theme.Border(f, role)
  Theme.ButtonPaint(button, style, hovered, enabled) - a button's face (blizzard: the client's panel button)
  Theme.Text(parent, size, role, flags?) -> font string;  Theme.Color(fs, role)
  Theme.ROLE_ATLAS[role], Theme.ClassAtlas(file)
  Styles: flat - surfaces with hairlines; blizzard - windows in the client's dialog background and tooltip border,
  the main action the client's red panel button with gold text, other buttons dark with gold text; retro - every box bevelled (light top-left, dark bottom-right).
]]
local _, ns = ...
local Theme = {}
ns.Theme = Theme

local style = "flat"
Theme.C = ns.Themes.Get(nil).C
Theme.key = ns.Themes.DEFAULT

local WEAK = { __mode = "k" }
local painted, colored, bordered, skinned, buttons = setmetatable({}, WEAK), setmetatable({}, WEAK),
    setmetatable({}, WEAK), setmetatable({}, WEAK), setmetatable({}, WEAK)
local listeners = {}

Theme.ROLE_ATLAS = { tank = "groupfinder-icon-role-large-tank", healer = "groupfinder-icon-role-large-heal",
                     dps = "groupfinder-icon-role-large-dps" }
function Theme.ClassAtlas(file) return file and ("groupfinder-icon-class-" .. file:lower()) or nil end

local WHITE = "Interface\\Buttons\\WHITE8x8"
local PANEL = "Interface\\Buttons\\UI-Panel-Button-"
local LIGHT, DARK = { 1, 1, 1 }, { 0.25, 0.25, 0.25 }

function Theme.Style() return style end
function Theme.OnApply(fn) listeners[#listeners + 1] = fn end

function Theme.Paint(tex, role, alpha)
    painted[tex] = { role, alpha }
    local c = Theme.C[role] or Theme.C.text
    tex:SetColorTexture(c[1], c[2], c[3], alpha or 1)
end

function Theme.Hex(role)
    local c = Theme.C[role] or Theme.C.text
    return ("|cff%02x%02x%02x"):format(math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255))
end

local function Edge(f, point1, point2, w, h)
    local t = f:CreateTexture(nil, "BORDER")
    t:SetTexture(WHITE)
    t:SetPoint(point1)
    t:SetPoint(point2)
    if w then t:SetWidth(w) else t:SetHeight(h) end
    return t
end

-- blizzard: a window in the client's tooltip border over the solid palette background (the client's dialog
-- background lets the world show through); off again for the other styles
local function Dialog(f, on)
    if not (BackdropTemplateMixin and Mixin) then return false end
    return pcall(function()
        if not f.SetBackdrop then
            Mixin(f, BackdropTemplateMixin)
            f:HookScript("OnSizeChanged", function(self) if self.OnBackdropSizeChanged then self:OnBackdropSizeChanged() end end)
        end
        if on then
            f:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", tile = true, tileSize = 32, edgeSize = 16,
                            insets = { left = 4, right = 4, top = 4, bottom = 4 } })
            f:SetBackdropBorderColor(0.75, 0.62, 0.32, 1)
        else
            f:SetBackdrop(nil)
        end
    end)
end

local function Dress(f)
    local s = skinned[f]
    local dialog = style == "blizzard" and s.role == "bg"
    local ok = (dialog or f.dialog) and Dialog(f, dialog)
    f.dialog = dialog and ok or nil
    f.bg:ClearAllPoints()
    if f.dialog then  -- the solid background inside the border
        f.bg:SetPoint("TOPLEFT", 4, -4)
        f.bg:SetPoint("BOTTOMRIGHT", -4, 4)
    else
        f.bg:SetAllPoints()
    end
    local edges = not f.dialog and (s.border ~= false or style == "retro")
    for _, t in ipairs(f.edges) do t:SetShown(edges) end
end

-- a surface on a frame itself (its background and border are the frame's own textures)
function Theme.Skin(f, role, alpha, border)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    Theme.Paint(f.bg, role or "surface", alpha)
    f.edges = { Edge(f, "TOPLEFT", "TOPRIGHT", nil, 1), Edge(f, "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1),
                Edge(f, "TOPLEFT", "BOTTOMLEFT", 1), Edge(f, "TOPRIGHT", "BOTTOMRIGHT", 1) }
    skinned[f] = { role = role, border = border }
    Theme.Border(f, border or "line")
    Dress(f)
    return f
end

function Theme.Box(parent, role, alpha, border)
    return Theme.Skin(CreateFrame("Frame", nil, parent), role, alpha, border)
end

function Theme.Border(f, role, alpha)
    local e = f.edges
    if not e then return end
    bordered[f] = { role, alpha }
    if style == "retro" and role ~= "accent" then  -- bevel: top and left lit, bottom and right in shadow
        for i, t in ipairs(e) do
            local c = (i == 1 or i == 3) and LIGHT or DARK
            t:SetColorTexture(c[1], c[2], c[3], 1)
        end
        return
    end
    for _, t in ipairs(e) do
        local c = Theme.C[role] or Theme.C.line
        t:SetColorTexture(c[1], c[2], c[3], alpha or 1)
    end
end

local function Panel(b, on)
    if on == (b.panel == true) then return end
    b.panel = on
    if on then
        b.bg:SetTexture(PANEL .. "Up")
        b.bg:SetTexCoord(0, 0.625, 0, 0.6875)
        b:SetHighlightTexture(PANEL .. "Highlight", "ADD")
        local hl = b:GetHighlightTexture()
        if hl then hl:SetTexCoord(0, 0.625, 0, 0.6875) hl:SetAlpha(1) end
    else
        b.bg:SetTexCoord(0, 1, 0, 1)
        local hl = b:GetHighlightTexture()
        if hl then hl:SetAlpha(0) end
    end
    for _, t in ipairs(b.edges or {}) do t:SetShown(not on) end
end

function Theme.ButtonPaint(b, s, hovered, enabled)
    buttons[b] = true
    if not b.pressHooked then
        b.pressHooked = true
        b:HookScript("OnMouseDown", function(self) if self.panel and self:IsEnabled() then self.bg:SetTexture(PANEL .. "Down") end end)
        b:HookScript("OnMouseUp", function(self) if self.panel then self.bg:SetTexture(PANEL .. "Up") end end)
    end
    -- only the main action (the accent button) is the client's red panel button; a window full of them is noise
    Panel(b, style == "blizzard" and s.bg == "accent")
    if b.panel then
        b.bg:SetDesaturated(not enabled)
        if enabled then b.label:SetTextColor(1, 0.82, 0) else b.label:SetTextColor(0.5, 0.5, 0.5) end
        return
    end
    b.bg:SetDesaturated(false)
    local on = hovered and enabled
    Theme.Paint(b.bg, on and s.hover or s.bg, on and s.hoverAlpha or s.alpha)
    Theme.Color(b.label, enabled and (on and (s.hoverText or "text") or s.text) or "muted")
end

function Theme.Text(parent, size, role, flags)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    ns.Fonts.Set(fs, size or 12, flags)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    Theme.Color(fs, role or "text")
    return fs
end

function Theme.Color(fs, role)
    colored[fs] = role
    local c = Theme.C[role] or Theme.C.text
    fs:SetTextColor(c[1], c[2], c[3])
end

-- the picked theme, everything already drawn repainted in it
function Theme.Apply(key)
    local t = ns.Themes.Get(key)
    Theme.C, style = t.C, t.style
    Theme.key = ns.Themes.Has(key) and key or ns.Themes.DEFAULT
    for tex, p in pairs(painted) do
        if not (tex.GetParent and tex:GetParent() and tex:GetParent().panel and tex == tex:GetParent().bg) then
            local c = Theme.C[p[1]] or Theme.C.text
            tex:SetColorTexture(c[1], c[2], c[3], p[2] or 1)
        end
    end
    for fs, role in pairs(colored) do Theme.Color(fs, role) end
    for f in pairs(skinned) do Dress(f) end
    for f, b in pairs(bordered) do Theme.Border(f, b[1], b[2]) end
    for b in pairs(buttons) do if b.Restyle then b:Restyle() end end
    for _, fn in ipairs(listeners) do fn() end
end
