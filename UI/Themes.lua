--[[
  Themes: the looks to pick in the settings - each a palette (the roles Theme paints with) and a style: "flat"
  (surfaces and hairlines), "blizzard" (the client's dialog frame, tooltip border and panel buttons) or "retro"
  (grey bevelled boxes, black text).
  Themes.ORDER -> keys in the settings' order;  Themes.Get(key) -> { style, C } (unknown key: the default);  Themes.Has(key)
  Palette roles: bg, surface, raised, hover, line, text, dim, muted, accent, accentDim, accentSoft, onAccent (text on
  accent), progress (the refresh countdown on the accent button), pick / onPick (a selected segment and its text), info, quote, good, warn, bad,
  listingNote (listing text and rule), remove / removeHover / onRemove (dismiss buttons).
  Contrast (WCAG, tested): text and dim >= 4.5 on bg and surface, muted >= 3.5, onAccent >= 4.5 on accent, onPick >= 4.5 on pick.
]]
local _, ns = ...
local Themes = {}
ns.Themes = Themes

Themes.DEFAULT = "dusk"
Themes.ORDER = { "night", "dusk", "slate", "blizzard", "retro" }

local LIST = {
    night = { style = "flat", C = {
        bg = { 0.022, 0.023, 0.028 }, surface = { 0.052, 0.055, 0.064 }, raised = { 0.085, 0.089, 0.104 },
        hover = { 0.125, 0.13, 0.15 }, line = { 0.19, 0.20, 0.235 },
        text = { 0.93, 0.94, 0.96 }, dim = { 0.78, 0.80, 0.85 }, muted = { 0.58, 0.60, 0.67 },
        accent = { 0.19, 0.44, 0.89 }, accentDim = { 0.09, 0.17, 0.33 }, accentSoft = { 0.66, 0.80, 1.0 },
        onAccent = { 1.0, 1.0, 1.0 }, progress = { 1.0, 1.0, 1.0 }, pick = { 0.19, 0.44, 0.89 }, onPick = { 1.0, 1.0, 1.0 }, info = { 0.50, 0.72, 1.0 }, quote = { 0.90, 0.88, 0.82 },
        good = { 0.42, 0.86, 0.62 }, warn = { 0.98, 0.76, 0.36 }, bad = { 1.0, 0.46, 0.46 } } },
    dusk = { style = "flat", C = {
        bg = { 0.055, 0.06, 0.08 }, surface = { 0.09, 0.10, 0.13 }, raised = { 0.125, 0.135, 0.175 },
        hover = { 0.16, 0.17, 0.22 }, line = { 0.20, 0.21, 0.28 },
        text = { 0.95, 0.96, 0.98 }, dim = { 0.78, 0.80, 0.87 }, muted = { 0.58, 0.61, 0.70 },
        accent = { 0.43, 0.34, 0.93 }, accentDim = { 0.30, 0.26, 0.58 }, accentSoft = { 0.78, 0.74, 1.0 },
        onAccent = { 0.98, 0.98, 1.0 }, progress = { 1.0, 1.0, 1.0 }, pick = { 0.43, 0.34, 0.93 }, onPick = { 0.98, 0.98, 1.0 }, info = { 0.45, 0.72, 1.0 }, quote = { 0.93, 0.89, 0.78 },
        good = { 0.36, 0.86, 0.62 }, warn = { 1.0, 0.76, 0.32 }, bad = { 1.0, 0.44, 0.44 } } },
    slate = { style = "flat", C = {
        bg = { 0.07, 0.08, 0.09 }, surface = { 0.10, 0.115, 0.125 }, raised = { 0.135, 0.15, 0.165 },
        hover = { 0.17, 0.19, 0.205 }, line = { 0.22, 0.245, 0.26 },
        text = { 0.94, 0.96, 0.96 }, dim = { 0.76, 0.81, 0.82 }, muted = { 0.56, 0.61, 0.63 },
        accent = { 0.16, 0.72, 0.66 }, accentDim = { 0.08, 0.30, 0.28 }, accentSoft = { 0.55, 0.90, 0.85 },
        onAccent = { 0.02, 0.08, 0.08 }, progress = { 0.02, 0.08, 0.08 }, pick = { 0.16, 0.72, 0.66 }, onPick = { 0.02, 0.08, 0.08 }, info = { 0.45, 0.72, 1.0 }, quote = { 0.92, 0.90, 0.80 },
        good = { 0.40, 0.86, 0.56 }, warn = { 1.0, 0.76, 0.32 }, bad = { 1.0, 0.46, 0.44 } } },
    blizzard = { style = "blizzard", C = {
        bg = { 0.04, 0.035, 0.03 }, surface = { 0.09, 0.075, 0.055 }, raised = { 0.14, 0.115, 0.08 },
        hover = { 0.20, 0.16, 0.10 }, line = { 0.32, 0.26, 0.15 },
        text = { 1.0, 1.0, 1.0 }, dim = { 1.0, 0.82, 0.0 }, muted = { 0.62, 0.56, 0.44 },
        accent = { 1.0, 0.78, 0.10 }, accentDim = { 0.28, 0.20, 0.05 }, accentSoft = { 1.0, 0.90, 0.50 },
        onAccent = { 0.12, 0.08, 0.0 }, progress = { 1.0, 0.82, 0.0 }, pick = { 0.30, 0.22, 0.06 }, onPick = { 1.0, 0.82, 0.0 }, info = { 0.40, 0.75, 1.0 }, quote = { 0.92, 0.88, 0.74 },
        good = { 0.40, 0.86, 0.36 }, warn = { 1.0, 0.62, 0.10 }, bad = { 1.0, 0.32, 0.28 } } },
    retro = { style = "retro", C = {
        bg = { 0.75, 0.75, 0.75 }, surface = { 0.75, 0.75, 0.75 }, raised = { 0.78, 0.78, 0.78 },
        hover = { 0.84, 0.84, 0.84 }, line = { 0.50, 0.50, 0.50 },
        text = { 0.0, 0.0, 0.0 }, dim = { 0.12, 0.12, 0.12 }, muted = { 0.36, 0.36, 0.36 },
        accent = { 0.0, 0.0, 0.50 }, accentDim = { 0.66, 0.68, 0.86 }, accentSoft = { 0.0, 0.0, 0.55 },
        onAccent = { 1.0, 1.0, 1.0 }, progress = { 1.0, 1.0, 1.0 }, pick = { 0.0, 0.0, 0.50 }, onPick = { 1.0, 1.0, 1.0 }, info = { 0.0, 0.0, 0.70 }, quote = { 0.20, 0.20, 0.20 },
        good = { 0.0, 0.30, 0.0 }, warn = { 0.38, 0.23, 0.0 }, bad = { 0.60, 0.0, 0.0 } } },
}

Themes.NOTE_GOLD = { 1, 0.82, 0.34 }
for _, theme in pairs(LIST) do
    theme.C.listingNote = theme.style == "retro" and { 0.27, 0.14, 0 } or Themes.NOTE_GOLD
    theme.C.remove = { 0.56, 0.12, 0.17 }
    theme.C.removeHover = { 0.76, 0.14, 0.18 }
    theme.C.onRemove = { 1, 1, 1 }
end

function Themes.Get(key) return LIST[key] or LIST[Themes.DEFAULT] end
function Themes.Has(key) return key ~= nil and LIST[key] ~= nil end
