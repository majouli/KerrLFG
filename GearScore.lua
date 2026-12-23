--[[
  GearScore: the GearScore formula in its Classic form, so numbers match what Classic players compare:
    item  = floor((ilvl - A) / B * SlotMOD * 1.8618 * QualityScale), >= 0; A, B per quality from row "EPIC_LOW"
            (epic below ilvl 100), table "B" (epic < 168, rare < 148, uncommon < 138 or ilvl <= 120) or table "A";
            legendary = epic * 1.3, poor/common = uncommon * 0.005
    total = sum head..ranged (no shirt / tabard), floored; hunters: melee * 0.3164, ranged * 5.3224;
            two two-handers: both * 0.5;  item level = mean of the scored items
  Colours: Classic brackets of 200 points per quality step, interpolated.
  GearScore.Unit(unit) -> { score, ilvl, count, complete };  GearScore.Total(gear, class) -> the same
  GearScore.Hex(score) -> "|cffrrggbb"
]]
local _, ns = ...
local GS = {}
ns.GearScore = GS

local Plain = ns.Plain
local SCALE, BRACKET = 1.8618, 200
local HUNTER_MELEE, HUNTER_RANGED, TWO_TWO_HANDERS = 0.3164, 5.3224, 0.5

local FORMULA = {
    A = { [4] = { 91.45, 0.65 }, [3] = { 81.375, 0.8125 }, [2] = { 73, 1 } },
    B = { [4] = { 26, 1.2 }, [3] = { 0.75, 1.8 }, [2] = { 8, 2 }, [1] = { 0, 2.25 } },
    EPIC_LOW = { [4] = { 0.25, 1.6275 } },  -- without it an epic below ilvl 100 scores under a rare
}

local function Table(quality, ilvl)
    if quality == 4 and ilvl < 100 then return FORMULA.EPIC_LOW end
    if (quality == 4 and ilvl < 168) or (quality == 3 and ilvl < 148) or (quality == 2 and ilvl < 138)
        or ilvl <= 120 then
        return FORMULA.B
    end
    return FORMULA.A
end

local SLOT_MOD = {
    INVTYPE_RELIC = 0.3164, INVTYPE_TRINKET = 0.5625, INVTYPE_2HWEAPON = 2,
    INVTYPE_WEAPONMAINHAND = 1, INVTYPE_WEAPONOFFHAND = 1, INVTYPE_RANGED = 0.3164,
    INVTYPE_THROWN = 0.3164, INVTYPE_RANGEDRIGHT = 0.3164, INVTYPE_SHIELD = 1,
    INVTYPE_WEAPON = 1, INVTYPE_HOLDABLE = 1, INVTYPE_HEAD = 1, INVTYPE_NECK = 0.5625,
    INVTYPE_SHOULDER = 0.75, INVTYPE_CHEST = 1, INVTYPE_ROBE = 1, INVTYPE_WAIST = 0.75,
    INVTYPE_LEGS = 1, INVTYPE_FEET = 0.75, INVTYPE_WRIST = 0.5625, INVTYPE_HAND = 0.75,
    INVTYPE_FINGER = 0.5625, INVTYPE_CLOAK = 0.5625, INVTYPE_BODY = 0,
}

local SLOTS = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18 }
local MAIN, OFF, RANGED = 16, 17, 18

local function Info(link)
    local ok, _, _, quality, ilvl, _, _, _, _, equipLoc = pcall(C_Item.GetItemInfo, link)
    quality, ilvl, equipLoc = Plain(quality, "number"), Plain(ilvl, "number"), Plain(equipLoc, "string")
    if not ok or not quality or not ilvl then
        if C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, link) end
        return nil
    end
    return quality, ilvl, equipLoc
end

-- score, item level of one item (nil: not loaded yet)
function GS.Item(link)
    local quality, ilvl, equipLoc = Info(link)
    if not quality then return nil end
    local mod = SLOT_MOD[equipLoc]
    if not mod then return 0, ilvl, equipLoc end
    local qualityScale = 1
    if quality == 5 then qualityScale, quality = 1.3, 4
    elseif quality == 0 or quality == 1 then qualityScale, quality = 0.005, 2 end
    if quality < 2 or quality > 4 then return 0, ilvl, equipLoc end
    local row = Table(quality, ilvl)[quality]
    return math.max(0, math.floor((ilvl - row[1]) / row[2] * mod * SCALE * qualityScale)), ilvl, equipLoc
end

function GS.Total(gear, class)
    local hunter = class == "HUNTER"
    local grip = 1
    if gear[MAIN] and gear[OFF] then
        local _, _, a = GS.Item(gear[MAIN])
        local _, _, b = GS.Item(gear[OFF])
        if a == "INVTYPE_2HWEAPON" or b == "INVTYPE_2HWEAPON" then grip = TWO_TWO_HANDERS end
    end
    local total, ilvlSum, count, complete = 0, 0, 0, true
    for _, slot in ipairs(SLOTS) do
        local link = gear[slot]
        if link then
            local score, ilvl = GS.Item(link)
            if score then
                if slot == MAIN or slot == OFF then
                    if hunter then score = score * HUNTER_MELEE end
                    score = score * grip
                elseif slot == RANGED and hunter then
                    score = score * HUNTER_RANGED
                end
                total, ilvlSum, count = total + score, ilvlSum + ilvl, count + 1
            else
                complete = false
            end
        end
    end
    return { score = math.floor(total), ilvl = count > 0 and math.floor(ilvlSum / count) or 0, count = count,
             complete = complete }
end

function GS.Unit(unit)
    local gear, complete = {}, true
    for _, slot in ipairs(SLOTS) do
        local ok, link = pcall(GetInventoryItemLink, unit, slot)
        link = ok and Plain(link, "string") or nil
        if link then gear[slot] = link
        else
            local okId, id = pcall(GetInventoryItemID, unit, slot)
            if okId and id then complete = false end
        end
    end
    local _, class = UnitClass(unit)
    local r = GS.Total(gear, Plain(class, "string"))
    r.complete = r.complete and complete
    return r
end

local STEPS = {
    { 0.55, 0.55, 0.55 }, { 1, 1, 1 }, { 0.12, 1, 0 },
    { 0, 0.5, 1 }, { 0.69, 0.28, 0.97 }, { 0.94, 0.5, 0 },
}

function GS.Hex(score)
    local v = math.max(0, score or 0) / BRACKET
    local i = math.floor(v) + 1
    local r, g, b
    if i >= #STEPS then local top = STEPS[#STEPS] r, g, b = top[1], top[2], top[3]
    else
        local f, a, c = v - (i - 1), STEPS[i], STEPS[i + 1]
        r, g, b = a[1] + (c[1] - a[1]) * f, a[2] + (c[2] - a[2]) * f, a[3] + (c[3] - a[3]) * f
    end
    local function byte(x) return math.floor(x * 255 + 0.5) end
    return ("|cff%02x%02x%02x"):format(byte(r), byte(g), byte(b))
end
