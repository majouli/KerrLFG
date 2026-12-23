--[[
  Safe: secret-value-safe reads. In restricted moments (instances, encounters) the client hands listing values out
  as secrets: never compared, indexed, concatenated or tested. Plain(v, kind) returns v only when it is plain.
  ns.Plain(v[, kind]) -> v | nil
]]
local _, ns = ...

function ns.Plain(v, kind)
    if v == nil then return nil end
    if issecretvalue and issecretvalue(v) then return nil end
    if canaccessvalue and not canaccessvalue(v) then return nil end
    if kind and type(v) ~= kind then return nil end
    return v
end
