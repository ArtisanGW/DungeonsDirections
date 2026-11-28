local _, addon = ...

-- The options page (Options > AddOns > Dungeon Directions): checkboxes, colour swatches and a
-- slider only, so the controller can move through the page.

local SettingsPage = {}
addon.SettingsPage = SettingsPage

function SettingsPage.Register()
	if not (Settings and Settings.RegisterVerticalLayoutCategory and Settings.RegisterAddOnSetting) then return end
	local category = Settings.RegisterVerticalLayoutCategory("Dungeon Directions")
	local setting = Settings.RegisterAddOnSetting(category, "DungeonDirections_estimate", "estimate",
		addon.settings, Settings.VarType.Boolean, "Guess where you are", false)
	Settings.CreateCheckbox(category, setting,
		"Marks on the drawing where you probably are on the step, and counts down the yards on the line "
		.. "you are on while the guess is close.\n\n"
		.. "Inside dungeons the game hides where you stand and which way you face, so the yards you walk "
		.. "are counted as if you walked the route. A boss kill and a named room set the guess right "
		.. "again; /ddir reset starts the step again from its start.")
	local caveman = Settings.RegisterAddOnSetting(category, "DungeonDirections_caveman", "caveman",
		addon.settings, Settings.VarType.Boolean, "Caveman boss tips", false)
	caveman:SetValueChangedCallback(function() addon.Panel.Refresh() end)
	Settings.CreateCheckbox(category, caveman,
		"At a boss, what to do in its fight in a few short words, the most important first:\n"
		.. "Tank away from lava\nUppercut knocks back\n\n"
		.. "English only. Off, or in another language, the window shows the boss's note from the route.")

	-- the drawing: its colours (the game's swatches keep them as "AARRGGBB") and the boss icon
	local function swatch(key, label, tooltip)
		local colorSetting = Settings.RegisterAddOnSetting(category, "DungeonDirections_" .. key, key, addon.settings,
			Settings.VarType.String, label, addon.Sketch.COLOR_DEFAULTS[key])
		colorSetting:SetValueChangedCallback(function() addon.Panel.Refresh() end)
		Settings.CreateColorSwatch(category, colorSetting, tooltip)
	end
	if Settings.CreateColorSwatch then
		swatch("routeColor", "Route color", "The color of the way on the drawing.")
		swatch("startColor", "Start color", "The ring where the step starts.")
		swatch("guessColor", "You are here color",
			"Where you probably are, with Guess where you are on: the mark on the drawing and the line you are on.")
	end
	local icons = addon.Sketch.BOSS_ICONS
	local bossIcon = Settings.RegisterAddOnSetting(category, "DungeonDirections_bossIcon", "bossIcon", addon.settings,
		Settings.VarType.Number, "Boss icon", 1)
	bossIcon:SetValueChangedCallback(function() addon.Panel.Refresh() end)
	local iconOptions = Settings.CreateSliderOptions(1, #icons, 1)
	iconOptions:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(value)
		local icon = icons[math.floor(value + 0.5)] or icons[1]
		local picture = icon.atlas and CreateAtlasMarkup(icon.atlas, 16, 16) or ("|T%s:16:16|t"):format(icon.file)
		return picture .. " " .. icon.name
	end)
	Settings.CreateSlider(category, bossIcon, iconOptions, "The mark of a boss on the drawing.")
	Settings.RegisterAddOnCategory(category)
end
