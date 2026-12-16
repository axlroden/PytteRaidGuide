-- Pytte Raid Guide: the minimap button, and the entry in the game's Options > AddOns.
local ADDON, ns = ...

local ICON = "Interface\\AddOns\\" .. ADDON .. "\\Media\\minimap.png"   -- PNG files need their ending, or the button stays black
local Icon = LibStub("LibDBIcon-1.0")
local launcher = LibStub("LibDataBroker-1.1"):NewDataObject(ADDON, {
	type = "launcher",
	label = "Pytte Raid Guide",
	icon = ICON,
	OnClick = function(_, button)
		if button == "RightButton" then ns.Post(ns.Boss()) else ns.Toggle() end
	end,
	OnTooltipShow = function(tooltip)
		tooltip:AddLine("Pytte Raid Guide")
		tooltip:AddLine("Click: open the guide", 1, 1, 1)
		tooltip:AddLine("Right-click: post " .. ns.Boss().name .. "'s plan to your group", 1, 1, 1)
	end,
})

function ns.SetupMinimap() Icon:Register(ADDON, launcher, ns.db.minimap) end

function ns.ShowMinimap(on)
	ns.db.minimap.hide = not on
	if on then Icon:Show(ADDON) else Icon:Hide(ADDON) end
end

-------------------------------------------------------------------------------
--  Options > AddOns: a page with a button that opens the guide.
-------------------------------------------------------------------------------
if not (Settings and Settings.RegisterCanvasLayoutCategory) then return end

local page = CreateFrame("Frame")
page:Hide()
local title = page:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
title:SetPoint("TOPLEFT", 16, -16)
title:SetText("Pytte Raid Guide")
local about = page:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
about:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
about:SetText("One-minute guides for Hyjal Summit, Barrow Deeps and Onyxia's Lair: diagrams, tactics and loot.")
local open = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
open:SetSize(160, 26)
open:SetPoint("TOPLEFT", about, "BOTTOMLEFT", 0, -16)
open:SetText("Open the guide")
open:SetScript("OnClick", function()
	-- The game doesn't let addons close its windows during a fight.
	if SettingsPanel and not InCombatLockdown() then HideUIPanel(SettingsPanel) end
	if not ns.Shown() then ns.Show() end
end)
local hint = page:CreateFontString(nil, "ARTWORK", "GameFontDisable")
hint:SetPoint("TOPLEFT", open, "BOTTOMLEFT", 0, -10)
hint:SetText("Or type /prg (or /raidguide), or click the minimap button.\nThe guides are also on " .. ns.SITE .. ".")
local gear = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
gear:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", -4, -14)
local gearText = gear:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
gearText:SetPoint("LEFT", gear, "RIGHT", 4, 0)
gearText:SetText("Gear check: a popup when gear in your bags suits the area (Snowy, Haunted...) or the boss you target (Undead...)")
gear:SetScript("OnShow", function(self) self:SetChecked(ns.db and ns.db.gear) end)
gear:SetScript("OnClick", function(self) ns.SetGearCheck(self:GetChecked()) end)

Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(page, "Pytte Raid Guide"))
