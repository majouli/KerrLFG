--[[
  BlizzardTab: KerrLFG's side tab on the game's group finder (the large side tabs on its right edge, below the
  game's own and below another group finder addon's tab if there is one). A click opens KerrLFG and closes the
  game's window (not in combat: the game refuses addons to hide its panels then).
]]
local _, ns = ...

local ICON = "Interface\\AddOns\\KerrLFG\\Media\\Icon"

local function Build()
    local parent = _G["LFGParentFrame"]
    if not parent or _G["KerrLFGBlizzardTab"] then return end
    local ok, tab = pcall(CreateFrame, "Frame", "KerrLFGBlizzardTab", parent, "LargeSideTabButtonTemplate")
    if not ok or not tab then return end
    tab.Icon:SetTexture(ICON)
    tab.Icon:SetSize(32, 32)
    if tab.SetFillToInterior then tab:SetFillToInterior(true) end
    local above = _G["LFGForeverBlizzardTab"] or parent.WhoListingTab
    if above then
        tab:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -2)
    else
        tab:SetPoint("TOPLEFT", parent, "TOPRIGHT", 0, -160)
    end
    if tab.SetChecked then tab:SetChecked(false) end
    tab.tooltipText = "KerrLFG"
    tab:SetCustomOnMouseUpHandler(function(_, button, upInside)
        if button ~= "LeftButton" or not upInside then return end
        ns.Window.Show()
        if not InCombatLockdown() then HideUIPanel(parent) end
    end)
end

if EventUtil and EventUtil.ContinueOnAddOnLoaded then
    EventUtil.ContinueOnAddOnLoaded("Blizzard_GroupFinder_VanillaStyle", Build)
end
