--[[ Quick: editable reply templates. A click appends to this person's draft without sending. ]]
local _, ns = ...
local Quick = {}
ns.Quick = Quick

Quick.keys = { "role", "tank", "healer", "dps", "check", "way", "full" }
local W = ns.Widgets
local function Text(key, p)
    local value = ns.db.quick[key]
    if not value or not value:find("%S") then value = ns.L["draft_" .. key] end
    return (value:gsub("{name}", function() return p.short end))
end

local function Role(offers)
    local one
    for role, on in pairs(offers) do
        if on then
            if one then return "role" end
            one = role
        end
    end
    return one or "role"
end

local function Insert(b)
    local v = b:GetParent()
    if not v.person or v.person ~= ns.Inbox.Get(v.name) then return end
    local text = Text(b.key, v.person)
    local old = v.edit:GetText() or ""
    if old ~= "" then text = old .. (old:match("%s$") and "" or " ") .. text end
    if #text > 255 then W.Tip(b, ns.L.sendError) return end
    v.edit:SetText(text)
    v.edit:SetCursorPosition(#text)
    v.edit:SetFocus()
end

function Quick.New(view, bottom)
    view.quick = {}
    for i = 1, 3 do
        local b = W.Button(view, "", "ghost", Insert, true)
        b:SetSize(102, 24)
        b:SetPoint("BOTTOMLEFT", (i - 1) * 107, bottom)
        b.label:SetWidth(96)
        b.label:SetJustifyH("CENTER")
        ns.Stable.Guard(b, function() return view.person and view.person.name .. "/" .. (b.key or "") end)
        b:HookScript("OnEnter", function(self)
            if self.key and view.person then W.Tip(self, Text(self.key, view.person)) end
        end)
        b:HookScript("OnLeave", function() GameTooltip:Hide() end)
        view.quick[i] = b
    end
end

function Quick.Refresh(view, p, offers)
    local keys = { Role(offers), p.invitation == "invite" and "way" or "check", "full" }
    for i, b in ipairs(view.quick) do
        b.key = keys[i]
        b:SetLabel(ns.L["quick_" .. b.key])
    end
end
