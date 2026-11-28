local _, addon = ...

-- The options page (Options > AddOns > Forever Dungeon Routes Companion): one checkbox, so the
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
	Settings.RegisterAddOnCategory(category)
end
