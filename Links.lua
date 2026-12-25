--[[
  Links: chat text with links in it.
  Links.Plain(text) -> what the reader sees: links as "[Name]", no colour codes, icons or textures (for copying)
  Links.Sendable(text) -> the text with the bracket part of spell links left out ("[Frostbolt (Rank 4)]" ->
  "[Frostbolt]"): the server turns a spell link that has one into plain text
]]
local _, ns = ...
local Links = {}
ns.Links = Links

function Links.Plain(text)
    return (text:gsub("|H.-|h(.-)|h", "%1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:|]*:", ""):gsub("|r", "")
        :gsub("|T.-|t", ""):gsub("|A.-|a", ""))
end

function Links.Sendable(text)
    return (text:gsub("(|Hspell:[^|]*|h%[[^%]|]-)%s*%b()(%]|h)", "%1%2"))
end
