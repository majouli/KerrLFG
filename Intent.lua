--[[
  Intent: what a whisper means, from a catalogue of words and phrases (en/de/fr/es/ru, chat slang included):
    join     - wants in / says yes ("inv", "invite pls", "lad ein", "bin dabei", "+1", "x here", "omw")
    decline  - says no / no longer ("no thanks", "nein", "full", "voll", "sorry", "found one", "später")
    question - asks something (a "?" or a question word first: "what", "wie", "welche", "gs?")
  and the roles it names (tank / healer / dps: "heal", "heiler", "resto", "dd", "mdps"...).
  Order: a question asks (a "no" word in it is about the group: "seid ihr voll?" is a question) unless it asks to
  join ("inv?"); otherwise a firm no beats a join ("full, no inv"), a join beats a soft no ("sorry for late, inv?");
  phrases that only look negative ("no problem", "np", "kein problem") are taken out first.
  A role is theirs only when they offer it: not in a question that does not ask to join ("habt ihr schon einen
  tank?"), not negated by the word before it or before its article ("ich bin kein tank", "not a healer"). Words are matched whole, any case (Latin letters; Cyrillic as written).
  Intent.Read(text) -> { kind = "join" | "decline" | "question" | nil, roles = { tank?, healer?, dps? } }
]]
local _, ns = ...
local Intent = {}
ns.Intent = Intent

local HARMLESS = { "no problem", "no prob", "no worries", "np", "kein problem", "kein ding", "nicht schlimm",
    "pas de problème", "pas de souci", "no hay problema", "sin problema", "без проблем", "не вопрос" }

local DECLINE = {
    "no", "nope", "nah", "no thanks", "no thx", "no ty", "not anymore", "not now", "maybe later", "later", "full", "group full", "we are full", "found", "found one", "found someone", "already found", "already full",
    "already have", "got one", "pass", "nvm", "never mind", "cant", "can't", "cannot", "not interested", "no time",
    "afk", "leaving", "gtg", "g2g",
    "nein", "nö", "nee", "danke nein", "nein danke", "voll", "sind voll", "schon voll", "gefunden",
    "schon gefunden", "haben schon", "leider nicht", "später", "keine zeit", "nicht mehr",
    "doch nicht", "muss weg", "bin weg",
    "non", "non merci", "complet", "deja pris", "déjà pris", "plus besoin", "plus tard",
    "no gracias", "lleno", "completo", "ya tenemos", "ya no", "más tarde",
    "нет", "фулл", "полный", "полная", "уже нашли", "позже", "не надо",
}

local SOFT = { "sorry", "sry", "leider", "désolé", "lo siento", "извини", "сорри" }

local JOIN = {
    "inv", "invite", "inv pls", "inv plz", "inv me", "invite me", "invite pls", "pls inv", "plz inv", "can i join",
    "can join", "i can join", "join", "im in", "i'm in", "count me in", "i'm down", "im down", "sure", "yes",
    "yep", "yeah", "ya", "ok", "okay", "kk", "+1", "omw", "on my way", "coming", "ready",
    "lad ein", "lad mich ein", "einladen", "einladung", "inv bitte", "bitte inv", "bin dabei", "dabei", "komme",
    "ich komme", "kann mit", "kann ich mit", "will mit", "ja", "jo", "jap", "klar", "gerne", "gern", "bin bereit",
    "invite moi", "inv svp", "je viens", "je peux venir", "partant", "oui", "ok pour moi",
    "invita", "invítame", "me apunto", "voy", "sí", "si", "puedo ir",
    "инв", "инвайт", "пригласи", "го", "иду", "можно к вам", "да", "давай", "готов",
}

local QUESTION_FIRST = {
    "what", "which", "where", "when", "how", "who", "why", "gs",
    "was", "wie", "welche", "welcher", "welches", "wo", "wann", "wer", "warum", "wieso", "habt", "hast", "seid",
    "quoi", "quel", "quelle", "où", "quand", "comment", "qui", "pourquoi",
    "qué", "cuál", "dónde", "cuándo", "cómo", "quién",
    "что", "какой", "какая", "где", "когда", "как", "кто", "почему", "сколько",
}

local ROLES = {
    tank = { "tank", "tanke", "tanken", "tanks", "prot", "protection", "bear", "bär", "bärchen", "танк" },
    healer = { "heal", "heals", "healer", "heiler", "heile", "heilen", "resto", "holy", "disc", "hpal", "hpriest",
               "rdruid", "rsham", "soigneur", "heal moi", "sanador", "curandero", "хил", "хилер", "лекарь" },
    dps = { "dps", "dd", "damage", "schaden", "mdps", "rdps", "melee", "caster", "nahkampf", "fernkampf", "дд", "дпс" },
}

-- lower case, punctuation to spaces ("+" and "?" kept), padded so every word is " word "
local function Clean(text)
    local t = " " .. text:lower():gsub("[%.,!;:%(%)%[%]\"/\\]", " "):gsub("%?", " ? "):gsub("%s+", " ") .. " "
    for _, h in ipairs(HARMLESS) do t = t:gsub(" " .. h:gsub("%p", "%%%0") .. " ", " ") end
    return t
end

local ARTICLE = { a = true, an = true, ein = true, eine = true, einen = true, un = true, une = true, uno = true, una = true }
local NEGATE = { "kein", "keine", "keinen", "nicht", "not", "no", "non", "pas", "ni", "не", "нет", "never", "nie" }

local SEEK = { "lf", "lfm", "need", "looking", "seeking", "suche", "suchen", "sucht", "brauche", "brauchen",
    "braucht", "brauchst", "cherche", "cherchons", "besoin", "busco", "buscamos", "necesito", "ищу", "ищем", "нужен" }
local seek, neg = {}, {}
for _, w in ipairs(SEEK) do seek[w] = true end
for _, w in ipairs(NEGATE) do neg[w] = true end

local function ReadRoles(t, out, asks, join)
    local before, two, seeking, offering = "", "", false, false
    for w in t:gmatch("%S+") do
        if seek[w] then
            seeking, offering = true, false
        elseif w == "can" and before == "i" or w == "kann" and before == "ich" then
            seeking, offering = false, true
        end
        for role, words in pairs(ROLES) do
            for _, r in ipairs(words) do
                if w == r and not seeking and (not asks or join or offering) then
                    if neg[before] or (ARTICLE[before] and neg[two]) then
                        out.roles[role], out.withdrawn[role] = nil, true
                    else
                        out.roles[role], out.withdrawn[role] = true, nil
                    end
                end
            end
        end
        two, before = before, w
    end
end

local function Has(t, list)
    for _, w in ipairs(list) do
        if t:find(" " .. w .. " ", 1, true) then return true end
    end
    return false
end

function Intent.Read(text)
    local out = { roles = {}, withdrawn = {} }
    if type(text) ~= "string" or text == "" then return out end
    local t = Clean(text)
    local first = t:match("^ (%S+) ")
    local asks = t:find(" ? ", 1, true) ~= nil
    for _, w in ipairs(QUESTION_FIRST) do if first == w then asks = true break end end
    local join = Has(t, JOIN) or t:match("^ %S+ here ") or t:match("^ h[ie]y? %S+ here ") or t:match("^ %S+ hier ")
    ReadRoles(t, out, asks, join)
    out.only = next(out.roles) ~= nil and Has(t, { "only", "nur", "uniquement", "solo", "только" })
    if asks and not join then out.kind = "question"
    elseif Has(t, DECLINE) then out.kind = "decline"
    elseif join then out.kind = "join"
    elseif Has(t, SOFT) then out.kind = "decline" end
    return out
end
