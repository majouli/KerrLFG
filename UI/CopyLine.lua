--[[
  CopyLine: a chat bubble's text made selectable in place. The client gives addons no clipboard, so an edit box takes
  the text's place, all of it marked, for Ctrl+C; parts can be marked with the mouse. Typing changes nothing.
  Escape, Enter, a click elsewhere or the bubble leaving the view ends it (the first two return to the input).
  CopyLine.New(list, onClose(back)) -> c:  c:Open(bubble, line);  c.line -> the line open | nil;
  c:Attach(bubble) (bubbles are reused: the one that shows c.line now);  c:Hide()
]]
local _, ns = ...
local CopyLine = {}
ns.CopyLine = CopyLine

local Theme, W = ns.Theme, ns.Widgets

function CopyLine.New(list, onClose)
    local c = CreateFrame("EditBox", nil, list)
    c:SetFrameLevel(list:GetFrameLevel() + 3)
    c:SetMultiLine(true)
    c:SetAutoFocus(false)
    ns.Fonts.Set(c, 12)
    Theme.Color(c, "text")
    c:Hide()
    W.Popover(c)
    local full

    function c:Attach(bubble)
        self.bubble = bubble
        self:ClearAllPoints()
        self:SetPoint("TOPLEFT", bubble.text, "TOPLEFT", 0, 0)
        self:SetWidth(bubble.text:GetWidth() + 4)  -- an exact width wraps the last word
    end

    function c:Open(bubble, line)
        if self.line == line then return end
        self:Hide()
        self.line, full = line, ns.Links.Plain(line.text)
        self:Attach(bubble)
        bubble.text:Hide()
        self:SetText(full)
        self:Show()
        self:SetFocus()
        self:HighlightText()
        W.Tip(bubble, ns.L.copyHint)
    end

    local function Back() c.back = true c:Hide() end
    c:SetScript("OnTextChanged", function(self, user)
        if not user or not full then return end
        self:SetText(full)
        self:HighlightText()
    end)
    c:SetScript("OnEscapePressed", Back)
    c:SetScript("OnEnterPressed", Back)
    c:SetScript("OnEditFocusLost", function(self) self:Hide() end)
    c:SetScript("OnHide", function(self)
        if not self.line then return end
        local back = self.back
        self.bubble.text:Show()
        self.line, self.back, self.bubble, full = nil, nil, nil, nil
        GameTooltip:Hide()
        self:Hide()  -- hidden with its window only: it does not come back with it
        self:ClearFocus()
        onClose(back)
    end)
    return c
end
