local _, addon = ...

-- The options page (Options > AddOns > Forever Dungeon Routes Companion): checkboxes only, so the
-- controller can move through the page.

local SettingsPage = {}
addon.SettingsPage = SettingsPage

function SettingsPage.Register()
	if not (Settings and Settings.RegisterVerticalLayoutCategory and Settings.RegisterAddOnSetting) then return end
	local category = Settings.RegisterVerticalLayoutCategory("Forever Dungeon Routes Companion")
	local setting = Settings.RegisterAddOnSetting(category, "ForeverDungeonRoutesCompanion_estimate", "estimate",
		addon.settings, Settings.VarType.Boolean, "Guess where you are", false)
	Settings.CreateCheckbox(category, setting,
		"Marks on the drawing where you probably are on the step, and counts down the yards on the line "
		.. "you are on while the guess is close.\n\n"
		.. "Inside dungeons the game hides where you stand and which way you face, so the yards you walk "
		.. "are counted as if you walked the route. A boss kill and a named room set the guess right "
		.. "again; /fdrc reset starts the step again from its start.")
	local caveman = Settings.RegisterAddOnSetting(category, "ForeverDungeonRoutesCompanion_caveman", "caveman",
		addon.settings, Settings.VarType.Boolean, "Caveman boss tips", false)
	caveman:SetValueChangedCallback(function() addon.Panel.Refresh() end)
	Settings.CreateCheckbox(category, caveman,
		"At a boss, what to do in its fight in a few short words, the most important first:\n"
		.. "Tank away from lava\nUppercut knocks back\n\n"
		.. "English only. Off, or in another language, the window shows the boss's note from the route.")
	Settings.RegisterAddOnCategory(category)
end
