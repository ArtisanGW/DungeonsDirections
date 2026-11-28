local _, addon = ...

-- The options page (Options > AddOns > Dungeons Directions): checkboxes, colour swatches, sliders
-- and buttons only, so the controller can move through the page. Its Preview button, and any change,
-- show the window's preview beside the page (Panel.Preview): a boss step, drawn as the options say.

local SettingsPage = {}
addon.SettingsPage = SettingsPage

-- The addons Dungeons Directions works with but doesn't need: named here only to check they are
-- installed and to give their CurseForge page, with a "Get the addon" button while they aren't.
SettingsPage.OPTIONAL_ADDONS = {
	routes = { name = "ForeverDungeonRoutes", title = "Forever Dungeon Routes",
		link = "https://www.curseforge.com/wow/addons/forever-dungeon-routes",
		tooltip = "Forever Dungeon Routes: full dungeon maps, and routes you can edit and share.\n\n"
			.. "A separate addon; Dungeons Directions works without it." },
	jiberish = { name = "JiberishIcons", title = "JiberishUI Icons",
		link = "https://www.curseforge.com/wow/addons/jiberish-fabled-icons",
		tooltip = "JiberishUI Icons: class icons in several styles, for the You are here icon.\n\n"
			.. "A separate addon; Dungeons Directions works without it." },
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

-- The "You are here icon" slider's value: the icon's picture, when it has one (the adventurer: the
-- face of your race), and its name. An icon that can't be drawn shows the picture of what it falls
-- back to: the hero the adventurer, the others the dot.
function SettingsPage.HereIconLabel(value)
	local icons = addon.Sketch.HERE_ICONS
	local icon = icons[math.floor(value + 0.5)] or icons[1]
	local dot = CreateAtlasMarkup(icons[1].atlas, 16, 16)
	if icon.atlas then return dot .. " " .. icon.name end
	if icon.hero and not addon.Sketch.heroMissing then
		-- the hero's first frame, from its sheet
		local sheet = addon.Figures.HERO
		return ("|T%s:16:22:0:0:%d:%d:0:%d:0:%d|t %s"):format(sheet.file, sheet.sheetWidth, sheet.sheetHeight,
			sheet.cellWidth, sheet.cellHeight, icon.name)
	end
	if icon.adventurer or icon.hero then
		local headAtlas = addon.Sketch.RaceHeadAtlas()
		return (headAtlas and CreateAtlasMarkup(headAtlas, 16, 16) or dot) .. " " .. icon.name
	end
	if not icon.jiberish then return icon.name end
	local file, left, right, top, bottom
	if addon.Sketch.JiberishOn() then file, left, right, top, bottom = addon.Sketch.JiberishTexture(icon) end
	if not file then return dot .. " " .. icon.name end
	return ("|T%s:16:16:0:0:%d:%d:%d:%d:%d:%d|t %s"):format(file, icon.size, icon.size, left * icon.size,
		right * icon.size, top * icon.size, bottom * icon.size, icon.name)
end

-- Options at this page (the window's gear).
function SettingsPage.Open()
	if SettingsPage.category and Settings.OpenToCategory then
		Settings.OpenToCategory(SettingsPage.category:GetID())
	end
end

-- The "You are here icon" slider's stops: the Jiberish styles only with Jiberish class icons on
-- (and the addon loaded), else the game's own icons (the first ones in HERE_ICONS).
function SettingsPage.HereIconCount()
	local icons = addon.Sketch.HERE_ICONS
	if addon.Sketch.JiberishOn() then return #icons end
	local count = 0
	for _, icon in ipairs(icons) do
		if not icon.jiberish then count = count + 1 end
	end
	return count
end

function SettingsPage.Register()
	if not (Settings and Settings.RegisterVerticalLayoutCategory and Settings.RegisterAddOnSetting) then return end
	local category, layout = Settings.RegisterVerticalLayoutCategory("Dungeons Directions")
	SettingsPage.category = category
	local function showPreview() addon.Panel.Preview() end
	local function getAddonButton(optionalAddon)
		if SettingsPage.IsInstalled(optionalAddon) or not (layout and CreateSettingsButtonInitializer) then return end
		layout:AddInitializer(CreateSettingsButtonInitializer(optionalAddon.title, "Get the addon",
			function() SettingsPage.ShowLink(optionalAddon) end, optionalAddon.tooltip, true))
	end
	if layout and CreateSettingsButtonInitializer then
		layout:AddInitializer(CreateSettingsButtonInitializer("Preview", "Preview", function() addon.Panel.Preview() end,
			"The window beside this page, at a boss, drawn as these options say. Each change shows there.", true))
	end
	local setting = Settings.RegisterAddOnSetting(category, "DungeonsDirections_estimate", "estimate",
		addon.settings, Settings.VarType.Boolean, "Guess where you are", false)
	setting:SetValueChangedCallback(showPreview)
	Settings.CreateCheckbox(category, setting,
		"Marks on the drawing where you probably are on the step, and counts down the yards on the line "
		.. "you are on while the guess is close.\n\n"
		.. "Inside dungeons the game hides where you stand and which way you face, so the yards you walk "
		.. "are counted as if you walked the route. A boss kill and a named room set the guess right "
		.. "again; /ddir reset starts the step again from its start.")
	local caveman = Settings.RegisterAddOnSetting(category, "DungeonsDirections_caveman", "caveman",
		addon.settings, Settings.VarType.Boolean, "Caveman boss tips", false)
	caveman:SetValueChangedCallback(showPreview)
	Settings.CreateCheckbox(category, caveman,
		"At a boss, what to do in its fight in a few short words, the most important first:\n"
		.. "Tank away from lava\nUppercut knocks back\n\n"
		.. "English only. Off, or in another language, the window shows the boss note from the route.")

	-- the window's texts, in points: the game's own size until the slider is moved
	local textSizes = addon.Panel.TextSizes()
	local textSize = Settings.RegisterAddOnSetting(category, "DungeonsDirections_textSize", "textSize", addon.settings,
		Settings.VarType.Number, "Text size", textSizes.default)
	textSize:SetValueChangedCallback(showPreview)
	local textOptions = Settings.CreateSliderOptions(textSizes.lowest, textSizes.highest, 1)
	textOptions:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right)
	Settings.CreateSlider(category, textSize, textOptions,
		"How large the texts of the window are, in points: the size of the turns. "
		.. "The title, the stop and the notes grow and shrink with it.")

	-- the drawing: its colours (the game's swatches keep them as "AARRGGBB") and its icons
	local function swatch(key, label, tooltip)
		local colorSetting = Settings.RegisterAddOnSetting(category, "DungeonsDirections_" .. key, key, addon.settings,
			Settings.VarType.String, label, addon.Sketch.COLOR_DEFAULTS[key])
		colorSetting:SetValueChangedCallback(showPreview)
		Settings.CreateColorSwatch(category, colorSetting, tooltip)
	end
	if Settings.CreateColorSwatch then
		swatch("routeColor", "Route color", "The color of the way on the drawing.")
		swatch("startColor", "Start color", "The ring where the step starts.")
		swatch("guessColor", "You are here color",
			"Where you probably are, with Guess where you are on: the mark on the drawing and the line you are on.")
	end
	local icons = addon.Sketch.BOSS_ICONS
	local bossIcon = Settings.RegisterAddOnSetting(category, "DungeonsDirections_bossIcon", "bossIcon", addon.settings,
		Settings.VarType.Number, "Boss icon", 1)
	bossIcon:SetValueChangedCallback(showPreview)
	local iconOptions = Settings.CreateSliderOptions(1, #icons, 1)
	iconOptions:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(value)
		local icon = icons[math.floor(value + 0.5)] or icons[1]
		local picture = icon.atlas and CreateAtlasMarkup(icon.atlas, 16, 16) or ("|T%s:16:16|t"):format(icon.file)
		return picture .. " " .. icon.name
	end)
	Settings.CreateSlider(category, bossIcon, iconOptions, "The mark of a boss on the drawing.")
	-- an icon's size in pixels, right under its icon slider
	local function sizeSlider(key, label, tooltip)
		local sizes = addon.Sketch.ICON_SIZE
		local sizeSetting = Settings.RegisterAddOnSetting(category, "DungeonsDirections_" .. key, key, addon.settings,
			Settings.VarType.Number, label, sizes.defaults[key])
		sizeSetting:SetValueChangedCallback(showPreview)
		local sizeOptions = Settings.CreateSliderOptions(sizes.lowest, sizes.highest, sizes.step)
		sizeOptions:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right)
		Settings.CreateSlider(category, sizeSetting, sizeOptions, tooltip)
	end
	sizeSlider("bossIconSize", "Boss icon size", "How large the boss icon is on the drawing, in pixels.")

	local hereIcon = Settings.RegisterAddOnSetting(category, "DungeonsDirections_hereIcon", "hereIcon", addon.settings,
		Settings.VarType.Number, "You are here icon", 1)
	hereIcon:SetValueChangedCallback(showPreview)
	local hereRow, hereRowCount
	local function hereSlider()
		hereRowCount = SettingsPage.HereIconCount()
		local hereOptions = Settings.CreateSliderOptions(1, hereRowCount, 1)
		hereOptions:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, SettingsPage.HereIconLabel)
		hereRow = Settings.CreateSliderInitializer(hereIcon, hereOptions,
			"The mark where you probably are on the drawing, with Guess where you are on.\n\n"
			.. "Running stick figure and Hero run along the way as you walk, swing a sword while you fight "
			.. "and drink while you drink or eat.\n\n"
			.. "With Jiberish class icons on, also your class icons from the JiberishUI Icons addon.")
		return hereRow
	end
	layout:AddInitializer(hereSlider())
	-- The game draws a page's rows when it opens and can't take rows away while it's on screen
	-- (taint, and its sort errors): the slider gets its Jiberish stops, or loses them, when the page
	-- is drawn next, just before the game draws it.
	if SettingsPanel and hooksecurefunc then
		hooksecurefunc(SettingsPanel, "SetCurrentLayout", function(_, shownLayout)
			if shownLayout ~= layout or SettingsPage.HereIconCount() == hereRowCount then return end
			local initializers = layout:GetInitializers()
			for position, row in ipairs(initializers) do
				if row == hereRow then initializers[position] = hereSlider() break end
			end
		end)
	end
	sizeSlider("hereIconSize", "You are here size",
		"How tall the You are here icon is on the drawing, in pixels.")
	local jiberish = Settings.RegisterAddOnSetting(category, "DungeonsDirections_jiberish", "jiberish", addon.settings,
		Settings.VarType.Boolean, "Jiberish class icons", false)
	jiberish:SetValueChangedCallback(showPreview)
	Settings.CreateCheckbox(category, jiberish,
		"With the JiberishUI Icons addon, You are here icon also offers your class icons from it, in its "
		.. "Fabled styles, the next time this page opens.\n\n"
		.. "Off, or without JiberishUI Icons, the game icons only.")
	getAddonButton(SettingsPage.OPTIONAL_ADDONS.jiberish)
	getAddonButton(SettingsPage.OPTIONAL_ADDONS.routes)
	Settings.RegisterAddOnCategory(category)
end
