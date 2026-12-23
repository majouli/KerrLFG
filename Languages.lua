--[[
  Languages: which languages a search asks the server for. A result carries no language, so this is no filter on
  the list - the set goes into C_LFGList.Search. The server answers no set with the player's own language only and
  a set with those languages plus the own one; the client's default set (the own language) is always in, never off.
  Languages.Offered() -> { code... } (the client's order);  Languages.Locked(code) -> bool
  Languages.On(code) -> bool;  Languages.Set(code, on);  Languages.Filter() -> { [code] = true } | nil (nothing beyond the default)
  Languages.Name(code) -> the client's own name for it (the code if it has none)
]]
local _, ns = ...
local Languages = {}
ns.Languages = Languages

local Plain = ns.Plain

local function Call(fn)
    local api = C_LFGList and C_LFGList[fn]
    if not api then return nil end
    local ok, r = pcall(api)
    return ok and type(r) == "table" and r or nil
end

function Languages.Offered()
    local out, seen = {}, {}
    for _, code in ipairs(Call("GetAvailableLanguageSearchFilter") or {}) do
        code = Plain(code, "string")
        if code and not seen[code] then seen[code] = true out[#out + 1] = code end
    end
    return out
end

function Languages.Locked(code)
    local d = Call("GetDefaultLanguageSearchFilter")
    return d ~= nil and Plain(d[code]) == true
end

function Languages.On(code)
    return Languages.Locked(code) or (ns.db and ns.db.languages and ns.db.languages[code] == true) or false
end

function Languages.Set(code, on)
    if not ns.db or Languages.Locked(code) then return end
    ns.db.languages = ns.db.languages or {}
    ns.db.languages[code] = on and true or nil
end

function Languages.Filter()
    local set, beyond = {}, false
    for _, code in ipairs(Languages.Offered()) do
        if Languages.Locked(code) then set[code] = true
        elseif Languages.On(code) then set[code], beyond = true, true end
    end
    return beyond and set or nil
end

function Languages.Name(code)
    local up = code:upper()
    for _, key in ipairs({ "LFG_LIST_LANGUAGE_" .. up, "LOCALE_DISPLAY_NAME_" .. up, up }) do
        local s = _G[key]
        if type(s) == "string" and s ~= "" then return s end
    end
    return code
end
