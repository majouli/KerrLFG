--[[
  Fonts: one font family per size covering every alphabet (a font file covers one: a deDE client's roman font has
  no Cyrillic, so Russian names would show as boxes). Roman = the game's own font, the other alphabets from the
  game's font object's family; without CreateFontFamily the plain file. Cached per size and flags.
  Fonts.Set(obj, size, flags?) - font strings and edit boxes
]]
local _, ns = ...
local Fonts = {}
ns.Fonts = Fonts

local ALPHABETS = { "roman", "korean", "simplifiedchinese", "traditionalchinese", "russian" }
local FALLBACK = { russian = "Fonts\\FRIZQT___CYR.TTF" }
local families, count = {}, 0

local function GameFile()
    local file = GameFontNormal and GameFontNormal:GetFont()
    return file or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
end

local function AlphabetFile(alphabet)
    local base = GameFontNormal
    if not (base and base.GetFontObjectForAlphabet) then return FALLBACK[alphabet] end
    local ok, obj = pcall(base.GetFontObjectForAlphabet, base, alphabet)
    local file = ok and type(obj) == "table" and obj.GetFont and obj:GetFont()
    return file or FALLBACK[alphabet]
end

local function Family(size, flags)
    local key = size .. "|" .. flags
    if families[key] ~= nil then return families[key] end
    local create = _G["CreateFontFamily"]
    local family = false ---@type Font|false
    if create then
        local members = {}
        for _, alphabet in ipairs(ALPHABETS) do
            local file = alphabet == "roman" and GameFile() or AlphabetFile(alphabet)
            if file then members[#members + 1] = { alphabet = alphabet, file = file, height = size, flags = flags } end
        end
        count = count + 1
        local ok, obj = pcall(create, "KerrLFGFont" .. count, members)
        family = ok and obj or false
    end
    families[key] = family
    return family
end

function Fonts.Set(obj, size, flags)
    flags = flags or ""
    local family = Family(size, flags)
    if family then obj:SetFontObject(family) else obj:SetFont(GameFile(), size, flags) end
end
