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
		tooltip = "JiberishUI Icons: class icons in several styles, for the Delver.\n\n"
			.. "A separate addon; Dungeons Directions works without it." },
}

SettingsPage.NOTE_LETTERS = 120 -- the longest note the player can write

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

-- The Delver slider's value: the icon's picture, when it has one, and its name. A
-- Jiberish icon that can't be drawn shows the dot it falls back to.
function SettingsPage.DelverLabel(value)
	local icons = addon.Sketch.DELVERS
	local icon = icons[math.floor(value + 0.5)] or icons[1]
	local dot = CreateAtlasMarkup(icons[1].atlas, 16, 16)
	if icon.atlas then return dot .. " " .. icon.name end
	if icon.hero and not addon.Sketch.heroMissing then
		-- the hero's first frame, from its sheet
		local sheet = addon.Figures.HERO
		return ("|T%s:16:22:0:0:%d:%d:0:%d:0:%d|t %s"):format(sheet.file, sheet.sheetWidth, sheet.sheetHeight,
			sheet.cellWidth, sheet.cellHeight, icon.name)
	end
	if not icon.jiberish then return icon.name end
	local file, left, right, top, bottom
	if addon.Sketch.JiberishOn() then file, left, right, top, bottom = addon.Sketch.JiberishTexture(icon) end
	if not file then return dot .. " " .. icon.name end
	return ("|T%s:16:16:0:0:%d:%d:%d:%d:%d:%d|t %s"):format(file, icon.size, icon.size, left * icon.size,
		right * icon.size, top * icon.size, bottom * icon.size, icon.name)
end

-- Keeps the line the player wrote for the note (spaces at its ends cut) and moves Options' Note to
-- Your own. An empty line is not kept. Returns whether it was kept.
function SettingsPage.SaveNote(typed)
	local line = (typed or ""):match("^%s*(.-)%s*$")
	if line == "" then return false end
	addon.settings.fieldNoteText = line
	Settings.SetValue("DungeonsDirections_fieldNoteChoice", addon.FieldNotes.ChoiceCount())
	return true
end

-- The Write your note button: a popup with a line to type the note in, Save and Cancel.
function SettingsPage.WriteNote()
	addon.Popup.Show({
		text = "Your note under the turns:",
		editText = addon.settings.fieldNoteText or "",
		maxLetters = SettingsPage.NOTE_LETTERS,
		buttons = { { text = "Save", onClick = SettingsPage.SaveNote }, { text = "Cancel" } },
	})
end

-- Options at this page (the window's gear).
function SettingsPage.Open()
	if SettingsPage.category and Settings.OpenToCategory then
		Settings.OpenToCategory(SettingsPage.category:GetID())
	end
end

-- The Delver slider's stops: the Jiberish styles only with Jiberish class icons on
-- (and the addon loaded), else the game's own icons (the first ones in DELVERS).
function SettingsPage.DelverCount()
	local icons = addon.Sketch.DELVERS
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
	local function addGetTheAddonButton(optionalAddon)
		if SettingsPage.IsInstalled(optionalAddon) or not (layout and CreateSettingsButtonInitializer) then return end
		layout:AddInitializer(CreateSettingsButtonInitializer(optionalAddon.title, "Get the addon",
			function() SettingsPage.ShowLink(optionalAddon) end, optionalAddon.tooltip, true))
	end
	if layout and CreateSettingsButtonInitializer then
		layout:AddInitializer(CreateSettingsButtonInitializer("Preview", "Preview", function() addon.Panel.Preview() end,
			"The window beside this page, at a boss, drawn as these options say. Each change shows there.", true))
	end
	local estimate = Settings.RegisterAddOnSetting(category, "DungeonsDirections_estimate", "estimate",
		addon.settings, Settings.VarType.Boolean, "Guess where you are", true)
	estimate:SetValueChangedCallback(showPreview)
	local estimateInitializer = Settings.CreateCheckbox(category, estimate,
		"Marks on the drawing where you probably are on the step, and counts down the yards on the line "
		.. "you are on while the guess is close.\n\n"
		.. "Inside dungeons the game hides where you stand and which way you face, so the yards you walk "
		.. "are counted as if you walked the route. A boss kill and a named room set the guess right "
		.. "again; /ddir reset starts the step again from its start.")
	-- the guess as the player dot on the map of Forever Dungeon Routes (RouteMapMarker.lua)
	local routeMapMarker = Settings.RegisterAddOnSetting(category, "DungeonsDirections_routeMapMarker",
		"routeMapMarker", addon.settings, Settings.VarType.Boolean, "On the route map", true)
	local markerInitializer = Settings.CreateCheckbox(category, routeMapMarker,
		"The guess also shows as your dot on the map of Forever Dungeon Routes, faint while it is wide.\n\n"
		.. "Where the game or that map's own \"My position in dungeons\" knows where you really are, that "
		.. "one shows.\n\n"
		.. "The idea comes from the addon Player Marker for Forever Dungeon Routes.")
	if markerInitializer and markerInitializer.SetParentInitializer and estimateInitializer then
		markerInitializer:SetParentInitializer(estimateInitializer, function() return estimate:GetValue() end)
	end
	local caveman = Settings.RegisterAddOnSetting(category, "DungeonsDirections_caveman", "caveman",
		addon.settings, Settings.VarType.Boolean, "Caveman boss tips", false)
	caveman:SetValueChangedCallback(showPreview)
	Settings.CreateCheckbox(category, caveman,
		"At a boss, what to do in its fight in a few short words, the most important first:\n"
		.. "Tank away from lava\nUppercut knocks back\n\n"
		.. "With it on, each tip is a line of a list.\n\n"
		.. "English only. Off, or in another language, the window shows the boss note from the route.")
	-- compact mode, and under it whether it shows the turns
	local compact = Settings.RegisterAddOnSetting(category, "DungeonsDirections_compact", "compact",
		addon.settings, Settings.VarType.Boolean, "Compact", false)
	compact:SetValueChangedCallback(showPreview)
	local compactInitializer = Settings.CreateCheckbox(category, compact,
		"A small window: the drawing and the turns, with the stop, the clock and Options on one line.")
	local compactTurns = Settings.RegisterAddOnSetting(category, "DungeonsDirections_compactTurns", "compactTurns",
		addon.settings, Settings.VarType.Boolean, "Turns", true)
	compactTurns:SetValueChangedCallback(showPreview)
	local turnsInitializer = Settings.CreateCheckbox(category, compactTurns,
		"In compact mode: the turns under the drawing.")
	if turnsInitializer and turnsInitializer.SetParentInitializer and compactInitializer then
		turnsInitializer:SetParentInitializer(compactInitializer, function() return compact:GetValue() end)
	end
	-- the font of the boss tips and the note of Brann
	local tipsFonts = addon.Panel.TIPS_FONTS
	local tipsFont = Settings.RegisterAddOnSetting(category, "DungeonsDirections_tipsFont", "tipsFont", addon.settings,
		Settings.VarType.Number, "Font", 1)
	tipsFont:SetValueChangedCallback(showPreview)
	local tipsFontOptions = Settings.CreateSliderOptions(1, #tipsFonts, 1)
	tipsFontOptions:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(value)
		return (tipsFonts[math.floor(value + 0.5)] or tipsFonts[1]).name
	end)
	Settings.CreateSlider(category, tipsFont, tipsFontOptions, "The font of the boss tips and of the note from Brann.")

	-- Brann's note under the turns: on or off, which line, and a line of the player's own
	local fieldNote = Settings.RegisterAddOnSetting(category, "DungeonsDirections_fieldNote", "fieldNote",
		addon.settings, Settings.VarType.Boolean, "Brann's note", true)
	fieldNote:SetValueChangedCallback(showPreview)
	Settings.CreateCheckbox(category, fieldNote,
		"A line under the turns from the explorer who drew the map, signed With love, Brann.")
	local fieldNoteChoice = Settings.RegisterAddOnSetting(category, "DungeonsDirections_fieldNoteChoice",
		"fieldNoteChoice", addon.settings, Settings.VarType.Number, "Note", 1)
	fieldNoteChoice:SetValueChangedCallback(showPreview)
	local noteOptions = Settings.CreateSliderOptions(1, addon.FieldNotes.ChoiceCount(), 1)
	noteOptions:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(value)
		return addon.FieldNotes.ChoiceLabel(math.floor(value + 0.5))
	end)
	Settings.CreateSlider(category, fieldNoteChoice, noteOptions,
		"What the note says:\n"
		.. "• Dungeon lore: a line about the dungeon, or a warning for a jump\n"
		.. "• One of the lines of Brann, the same on every step\n"
		.. "• Your own: the line you wrote with Write your note")
	if layout and CreateSettingsButtonInitializer then
		layout:AddInitializer(CreateSettingsButtonInitializer("Your own note", "Write your note",
			SettingsPage.WriteNote, "Write the line the note says. Brann signs it too.", true))
	end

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
	local function addColorSwatch(key, label, tooltip)
		local colorSetting = Settings.RegisterAddOnSetting(category, "DungeonsDirections_" .. key, key, addon.settings,
			Settings.VarType.String, label, addon.Sketch.COLOR_DEFAULTS[key])
		colorSetting:SetValueChangedCallback(showPreview)
		Settings.CreateColorSwatch(category, colorSetting, tooltip)
	end
	if Settings.CreateColorSwatch then
		addColorSwatch("routeColor", "Route color", "The color of the way on the drawing.")
		addColorSwatch("startColor", "Start color", "The ring where the step starts.")
		addColorSwatch("guessColor", "You are here color",
			"Where you probably are, with Guess where you are on: the mark on the drawing and the line you are on.")
	end
	local bossIcons = addon.Sketch.BOSS_ICONS
	local bossIcon = Settings.RegisterAddOnSetting(category, "DungeonsDirections_bossIcon", "bossIcon", addon.settings,
		Settings.VarType.Number, "Boss icon", 1)
	bossIcon:SetValueChangedCallback(showPreview)
	local iconOptions = Settings.CreateSliderOptions(1, #bossIcons, 1)
	iconOptions:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(value)
		local icon = bossIcons[math.floor(value + 0.5)] or bossIcons[1]
		local picture = icon.atlas and CreateAtlasMarkup(icon.atlas, 16, 16) or ("|T%s:16:16|t"):format(icon.file)
		return picture .. " " .. icon.name
	end)
	Settings.CreateSlider(category, bossIcon, iconOptions, "The mark of a boss on the drawing.")
	-- an icon's size in pixels, right under its icon slider
	local function addSizeSlider(key, label, tooltip)
		local sizes = addon.Sketch.ICON_SIZE
		local sizeSetting = Settings.RegisterAddOnSetting(category, "DungeonsDirections_" .. key, key, addon.settings,
			Settings.VarType.Number, label, sizes.defaults[key])
		sizeSetting:SetValueChangedCallback(showPreview)
		local sizeOptions = Settings.CreateSliderOptions(sizes.lowest, sizes.highest, sizes.step)
		sizeOptions:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right)
		Settings.CreateSlider(category, sizeSetting, sizeOptions, tooltip)
	end
	addSizeSlider("bossIconSize", "Boss icon size", "How large the boss icon is on the drawing, in pixels.")

	local delver = Settings.RegisterAddOnSetting(category, "DungeonsDirections_delver", "delver", addon.settings,
		Settings.VarType.Number, "Delver", 1)
	delver:SetValueChangedCallback(showPreview)
	local delverRow, delverRowCount -- the Delver slider's row, and how many stops it was made with
	local function makeDelverSlider()
		delverRowCount = SettingsPage.DelverCount()
		local delverOptions = Settings.CreateSliderOptions(1, delverRowCount, 1)
		delverOptions:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, SettingsPage.DelverLabel)
		delverRow = Settings.CreateSliderInitializer(delver, delverOptions,
			"The mark where you probably are on the drawing, with Guess where you are on.\n\n"
			.. "Running stick figure and Hero run along the way as you walk, swing a sword while you fight "
			.. "and drink while you drink or eat.\n\n"
			.. "With Jiberish class icons on, also your class icons from the JiberishUI Icons addon.")
		return delverRow
	end
	layout:AddInitializer(makeDelverSlider())
	-- The game draws a page's rows when it opens and can't take rows away while it's on screen
	-- (taint, and its sort errors): the slider gets its Jiberish stops, or loses them, when the page
	-- is drawn next, just before the game draws it.
	if SettingsPanel and hooksecurefunc then
		hooksecurefunc(SettingsPanel, "SetCurrentLayout", function(_, shownLayout)
			if shownLayout ~= layout or SettingsPage.DelverCount() == delverRowCount then return end
			local initializers = layout:GetInitializers()
			for position, row in ipairs(initializers) do
				if row == delverRow then
					initializers[position] = makeDelverSlider()
					break
				end
			end
		end)
	end
	addSizeSlider("delverSize", "Delver size",
		"How tall the Delver is on the drawing, in pixels.")
	local jiberish = Settings.RegisterAddOnSetting(category, "DungeonsDirections_jiberish", "jiberish", addon.settings,
		Settings.VarType.Boolean, "Jiberish class icons", false)
	jiberish:SetValueChangedCallback(showPreview)
	Settings.CreateCheckbox(category, jiberish,
		"With the JiberishUI Icons addon, Delver also offers your class icons from it, in its "
		.. "Fabled styles, the next time this page opens.\n\n"
		.. "Off, or without JiberishUI Icons, the game icons only.")
	addGetTheAddonButton(SettingsPage.OPTIONAL_ADDONS.jiberish)
	addGetTheAddonButton(SettingsPage.OPTIONAL_ADDONS.routes)
	Settings.RegisterAddOnCategory(category)
end
