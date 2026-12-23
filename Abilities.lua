--[[
  Abilities: what each class brings against a fight's flagged spells, and from which level - the spell IDs and their
  levels from the client's own SpellLevels table (build 1.60.1.71427). Pets (a felhunter's Spell Lock / Devour Magic)
  are not counted: whether one is out is unknown before the pull.
    interrupt  Shield Bash 72 (12), Kick 1766 (12), Earth Shock 8042 (4), Counterspell 2139 (24)
    magic      Dispel Magic 527 (18), Cleanse 4987 (42)
    curse      Remove Lesser Curse 475 (18), Remove Curse 2782 (24)
    poison     Cure Poison 8946 (14) / 526 (16), Purify 1152 (8)
    disease    Cure Disease 528 (14) / 2870 (22), Purify 1152 (8)
  Abilities.Spell(class, level, need) -> the spell ID that answers need at that level | nil (an unknown level: the
  class can)
  Abilities.Covers(member, need) -> spell ID | nil  member = { class, level, me }: the player's own spell known or not
  Abilities.NEEDS: the needs in the order they are weighed when equal
]]
local _, ns = ...
local Abilities = {}
ns.Abilities = Abilities

Abilities.NEEDS = { "interrupt", "magic", "curse", "poison", "disease" }

local BY = {
    interrupt = { WARRIOR = { 72, 12 }, ROGUE = { 1766, 12 }, SHAMAN = { 8042, 4 }, MAGE = { 2139, 24 } },
    magic = { PRIEST = { 527, 18 }, PALADIN = { 4987, 42 } },
    curse = { MAGE = { 475, 18 }, DRUID = { 2782, 24 } },
    poison = { DRUID = { 8946, 14 }, SHAMAN = { 526, 16 }, PALADIN = { 1152, 8 } },
    disease = { PRIEST = { 528, 14 }, SHAMAN = { 2870, 22 }, PALADIN = { 1152, 8 } },
}

function Abilities.Spell(class, level, need)
    local s = BY[need] and class and BY[need][class]
    if not s then return nil end
    if type(level) == "number" and level < s[2] then return nil end
    return s[1]
end

function Abilities.Covers(m, need)
    local spell = m and Abilities.Spell(m.class, m.level, need)
    local book = C_SpellBook
    if spell and m.me and book and book.IsSpellKnown then
        local ok, known = pcall(book.IsSpellKnown, spell)
        if ok and ns.Plain(known) == false then return nil end
    end
    return spell
end
