local _, addon = ...

-- The options page (Options > AddOns > Dungeon Directions): checkboxes, colour swatches, sliders
-- and buttons only, so the controller can move through the page.

local SettingsPage = {}
addon.SettingsPage = SettingsPage

-- The addons Dungeon Directions works with but doesn't need: named here only to check they are
-- installed and to give their CurseForge page, with a "Get the addon" button while they aren't.
SettingsPage.OPTIONAL_ADDONS = {
	routes = { name = "ForeverDungeonRoutes", title = "Forever Dungeon Routes",
		link = "https://www.curseforge.com/wow/addons/forever-dungeon-routes",
		tooltip = "Forever Dungeon Routes: full dungeon maps, and routes you can edit and share.\n\n"
			.. "A separate addon; Dungeon Directions works without it." },
	jiberish = { name = "JiberishIcons", title = "JiberishUI Icons",
		link = "https://www.curseforge.com/wow/addons/jiberish-fabled-icons",
		tooltip = "JiberishUI Icons: class icons in several styles, for the You are here icon.\n\n"
			.. "A separate addon; Dungeon Directions works without it." },
}

function SettingsPage.IsInstalled(optionalAddon)
	return C_AddOns.DoesAddOnExist(optionalAddon.name) == true
end

-- The addon's link to copy, and a Reload for once it is installed (Popup.lua).
function SettingsPage.ShowLink(optionalAddon)
	addon.Popup.Show({
		text = "To get " .. optionalAddon.title .. ":\n"
			.. "• Copy the link (Ctrl+C)\n"
			.. "• Install it\n"
			.. "• Reload",
		copyText = optionalAddon.link,
		buttons = { { text = "Reload", reload = true }, { text = "Close" } },
	})
end

-- The "You are here icon" slider's value: the icon's picture, when it has one, and its name. A
-- Jiberish icon that can't be drawn shows the dot it falls back to.
function SettingsPage.HereIconLabel(value)
	local icons = addon.Sketch.HERE_ICONS
	local icon = icons[math.floor(value + 0.5)] or icons[1]
	local dot = CreateAtlasMarkup(icons[1].atlas, 16, 16)
	if icon.atlas then return dot .. " " .. icon.name end
	if not icon.jiberish then return icon.name end
	local file, left, right, top, bottom
	if addon.Sketch.JiberishOn() then file, left, right, top, bottom = addon.Sketch.JiberishTexture(icon) end
	if not file then return dot .. " " .. icon.name end
	return ("|T%s:16:16:0:0:%d:%d:%d:%d:%d:%d|t %s"):format(file, icon.size, icon.size, left * icon.size,
		right * icon.size, top * icon.size, bottom * icon.size, icon.name)
end

function SettingsPage.Register()
	if not (Settings and Settings.RegisterVerticalLayoutCategory and Settings.RegisterAddOnSetting) then return end
	local category, layout = Settings.RegisterVerticalLayoutCategory("Dungeon Directions")
	local function refreshPanel() addon.Panel.Refresh() end
	local function getAddonButton(optionalAddon)
		if SettingsPage.IsInstalled(optionalAddon) or not (layout and CreateSettingsButtonInitializer) then return end
		layout:AddInitializer(CreateSettingsButtonInitializer(optionalAddon.title, "Get the addon",
			function() SettingsPage.ShowLink(optionalAddon) end, optionalAddon.tooltip, true))
	end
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
	caveman:SetValueChangedCallback(refreshPanel)
	Settings.CreateCheckbox(category, caveman,
		"At a boss, what to do in its fight in a few short words, the most important first:\n"
		.. "Tank away from lava\nUppercut knocks back\n\n"
		.. "English only. Off, or in another language, the window shows the boss's note from the route.")

	-- the drawing: its colours (the game's swatches keep them as "AARRGGBB") and its icons
	local function swatch(key, label, tooltip)
		local colorSetting = Settings.RegisterAddOnSetting(category, "DungeonDirections_" .. key, key, addon.settings,
			Settings.VarType.String, label, addon.Sketch.COLOR_DEFAULTS[key])
		colorSetting:SetValueChangedCallback(refreshPanel)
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
	bossIcon:SetValueChangedCallback(refreshPanel)
	local iconOptions = Settings.CreateSliderOptions(1, #icons, 1)
	iconOptions:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(value)
		local icon = icons[math.floor(value + 0.5)] or icons[1]
		local picture = icon.atlas and CreateAtlasMarkup(icon.atlas, 16, 16) or ("|T%s:16:16|t"):format(icon.file)
		return picture .. " " .. icon.name
	end)
	Settings.CreateSlider(category, bossIcon, iconOptions, "The mark of a boss on the drawing.")

	local hereIcon = Settings.RegisterAddOnSetting(category, "DungeonDirections_hereIcon", "hereIcon", addon.settings,
		Settings.VarType.Number, "You are here icon", 1)
	hereIcon:SetValueChangedCallback(refreshPanel)
	local hereOptions = Settings.CreateSliderOptions(1, #addon.Sketch.HERE_ICONS, 1)
	hereOptions:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, SettingsPage.HereIconLabel)
	Settings.CreateSlider(category, hereIcon, hereOptions,
		"The mark where you probably are on the drawing, with Guess where you are on.\n\n"
		.. "The Fabled icons are your class's, from the JiberishUI Icons addon: they need Jiberish class icons on.")
	local jiberish = Settings.RegisterAddOnSetting(category, "DungeonDirections_jiberish", "jiberish", addon.settings,
		Settings.VarType.Boolean, "Jiberish class icons", false)
	jiberish:SetValueChangedCallback(refreshPanel)
	Settings.CreateCheckbox(category, jiberish,
		"With the JiberishUI Icons addon, the Fabled choices of You are here icon draw your class's icon from it.\n\n"
		.. "Off, or without JiberishUI Icons, they draw the dot.")
	getAddonButton(SettingsPage.OPTIONAL_ADDONS.jiberish)
	getAddonButton(SettingsPage.OPTIONAL_ADDONS.routes)
	Settings.RegisterAddOnCategory(category)
end
