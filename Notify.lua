--[[
  Notify: sound and taskbar flash, each on or off per kind (KerrLFGDB.notify[kind].sound / .flash).
  Kinds: "new" (new listings that match the filters), "whisper" (someone whispered the player - only while the
  window is open or the player has a listing, so everyday whispers stay quiet).
  Notify.Fire(kind) -> fired;  Notify.Get(kind, what) -> bool;  Notify.Set(kind, what, on)
  Notify.WhisperCounts() -> bool (window open or listed)
]]
local _, ns = ...
local Notify = {}
ns.Notify = Notify

local SOUND = { new = 3081, whisper = 3081 }

function Notify.Get(kind, what)
    local n = ns.db and ns.db.notify and ns.db.notify[kind]
    return n ~= nil and n[what] == true
end

function Notify.Set(kind, what, on)
    if ns.db and ns.db.notify and ns.db.notify[kind] then ns.db.notify[kind][what] = on and true or false end
end

function Notify.Fire(kind)
    local sound, flash = Notify.Get(kind, "sound"), Notify.Get(kind, "flash")
    if sound then PlaySound(SOUNDKIT and SOUNDKIT.TELL_MESSAGE or SOUND[kind]) end
    if flash and FlashClientIcon then FlashClientIcon() end
    return sound or flash
end

function Notify.WhisperCounts()
    if ns.Window and ns.Window.Shown() then return true end
    return C_LFGList and C_LFGList.HasActiveEntryInfo and C_LFGList.HasActiveEntryInfo() == true
end
