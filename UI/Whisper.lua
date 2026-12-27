--[[
  Whisper: the box to write to a leader or player without touching the chat frame (an addon opening the chat's own
  box taints it). Header with class icon and the name in class colour, their last line as context, a roomy input
  that has the cursor at once (focus set again a frame later: the click that opened it may take it), letters left.
  Enter sends, Escape closes. It sits over the KerrLFG window when that is open.
  Whisper.Open(name, text?, onSent?, explicit?) (text: written in already, to edit; onSent(): a recruitment request's completion;
  explicit: a whisper in the game chat - labelled so, sent past KerrLFG's chat);  Whisper.Hide()
]]
local _, ns = ...
local Whisper = {}
ns.Whisper = Whisper

local Theme, W = ns.Theme, ns.Widgets
local WIDTH, MAX = 440, 255
local frame

local function ClassOf(name)
    for _, p in ipairs(ns.Inbox.List()) do if ns.Inbox.Key(p.name) == ns.Inbox.Key(name) then return p.class, p end end
    for _, e in ipairs(ns.Search.Entries()) do
        if e.leader == name then
            local class = e.solo and e.class or nil
            for _, m in ipairs(e.members) do if m.leader then class = m.class end end
            return class
        end
    end
end

local function Send()
    local text = frame.edit:GetText() or ""
    if ns.Actions.Send(frame.target, text, frame.explicit, frame.onSent) then
        frame.onSent = nil
        frame:Hide()
    end
end

local function Build()
    local L = ns.L
    frame = CreateFrame("Frame", nil, UIParent)
    Theme.Skin(frame, "bg", 0.98, "accentDim")
    frame:SetSize(WIDTH, 168)
    frame:SetFrameStrata("DIALOG")
    frame:EnableMouse(true)
    frame:Hide()
    frame.icon = frame:CreateTexture(nil, "ARTWORK")
    frame.icon:SetSize(30, 30)
    frame.icon:SetPoint("TOPLEFT", 16, -14)
    frame.name = Theme.Text(frame, 15, "text")
    frame.name:SetPoint("TOPLEFT", frame.icon, "TOPRIGHT", 10, 1)
    frame.name:SetPoint("RIGHT", -16, 0)
    local sub = Theme.Text(frame, 10, "muted")
    sub:SetPoint("BOTTOMLEFT", frame.icon, "BOTTOMRIGHT", 10, 0)
    frame.sub = sub
    local close = W.Button(frame, "×", "ghost", function() frame:Hide() end, true)
    close:SetSize(28, 26)
    close:SetPoint("TOPRIGHT", -12, -12)
    frame.last = Theme.Text(frame, 11, "quote")
    frame.last:SetPoint("TOPLEFT", frame.icon, "BOTTOMLEFT", 0, -10)
    frame.last:SetPoint("RIGHT", -16, 0)

    local box = Theme.Box(frame, "surface", 1, "accent")
    box:SetHeight(38)
    box:SetPoint("TOPLEFT", 16, -82)
    box:SetPoint("RIGHT", -16, 0)
    local e = CreateFrame("EditBox", nil, box)
    e:SetPoint("TOPLEFT", 0, 0)
    e:SetPoint("BOTTOMRIGHT", 0, 0)
    e:SetTextInsets(12, 12, 0, 0)
    ns.Fonts.Set(e, 13)
    Theme.Color(e, "text")
    e:SetAutoFocus(false)
    e:SetMaxLetters(MAX)
    frame.edit = e
    ns.Chat.Linkable(e)
    W.Typing(e, box)
    frame.hint = Theme.Text(box, 12, "muted")
    frame.hint:SetPoint("LEFT", 12, 0)
    frame.hint:SetPoint("RIGHT", -12, 0)
    local left = Theme.Text(frame, 10, "muted")
    left:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -8)   -- left: the buttons sit on the right
    e:SetScript("OnTextChanged", function(self)
        local n = #(self:GetText() or "")
        frame.hint:SetShown(n == 0)
        left:SetText(n .. " / " .. MAX)
    end)
    e:SetScript("OnEnterPressed", Send)
    e:SetScript("OnEscapePressed", function() frame:Hide() end)

    local send = W.Button(frame, "", "primary", Send, true)  -- the whisper takes the click's hardware event
    ns.Stable.Guard(send, function() return frame.target end)
    send:SetSize(96, 28)
    send:SetPoint("BOTTOMRIGHT", -16, 14)
    local cancel = W.Button(frame, "", "ghost", function() frame:Hide() end, true)
    ns.Text(function()
        send:SetLabel(L.send)
        cancel:SetLabel(L.cancel)
    end)
    cancel:SetSize(96, 28)
    cancel:SetPoint("RIGHT", send, "LEFT", -8, 0)
end

function Whisper.Open(name, text, onSent, explicit)
    if not name then return end
    if not frame then Build() end
    frame.onSent = onSent
    explicit = explicit or (not onSent and ns.Inbox.WhisperOnly(name))
    frame.explicit = explicit and true or nil
    frame.sub:SetText(explicit and ns.L.whisperGameSub or ns.L.whisper:upper())
    Theme.Color(frame.sub, explicit and "warn" or "muted")
    local L = ns.L
    frame.target = name
    local class, person = ClassOf(name)
    local atlas = Theme.ClassAtlas(class)
    if atlas then frame.icon:SetAtlas(atlas) else frame.icon:SetAtlas("transmog-icon-chat") end
    local display = ns.Inbox.Display(name)
    frame.name:SetText(display)
    frame.name:SetTextColor(ns.Data.ClassColor(class))
    local last = person and not person.mine and person.text ~= "" and person.text or nil
    frame.last:SetText(last and ("\226\128\156" .. last .. "\226\128\157") or "")
    frame.hint:SetText(L.whisperHintTo:format(display))
    frame:ClearAllPoints()
    local win = _G["KerrLFGWindow"]
    if win and win:IsShown() then frame:SetPoint("CENTER", win, "CENTER", 0, 40)
    else frame:SetPoint("CENTER", 0, 120) end
    frame.edit:SetText(text or "")
    frame:Show()
    if not W.MayType() then return end
    frame.edit:SetFocus()
    C_Timer.After(0, function() if frame:IsShown() then frame.edit:SetFocus() end end)
end

function Whisper.Hide() if frame then frame:Hide() end end
