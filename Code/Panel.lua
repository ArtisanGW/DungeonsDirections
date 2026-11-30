local _, addon = ...

-- The window with the step to walk, built as the game builds its Toy Box (the Collections window):
--   the title bar  the game's portrait frame: a clock in the round portrait (the game's own globe;
--                  the time of day, or after a right click the time in this run), the dungeon in
--                  the title, the close button on the corner;
--   the strip      under it: the step count in a small box ("Step 1/4"), and at the right the gear
--                  that opens the options, then the arrow that opens the dungeon list;
--   the page       a blue background (the game's Communities list column) with a page
--                  of quest parchment laid on it (in the player's quest text contrast, with the quest
--                  log's inks): the stop, the room you are in, a drawing of the way (Sketch.lua),
--                  two lines of room, the numbered lines of the way there (at a boss: what to do in
--                  its fight, BossTips.lua), the stop's note, a short divider and the note of Brann;
--   the bottom band  under the page: Prev. boss / Next boss at its ends, each with its arrow, and
--                  Map in the middle with Forever Dungeon Routes loaded. The stops have key bindings.
-- Prev. boss / Next boss read the boss fights of the route ahead, in place of the turns: Next boss
-- shows the first boss not down from the step shown on, then the one after; Prev. boss goes back,
-- and from the first boss back to the turns.
-- With "Guess where you are" on, a click on the drawing sets the guess there. Drag to move (on the
-- drawing too); the place is kept.
-- The dungeon list: a second window on the right side, hidden until the strip's arrow opens it:
-- "Dungeons" in its title bar, the My level box (kept in the settings) in its strip, and on
-- parchment filling the rest (no blue background there) every dungeon that has a route
-- with its levels, by level; with My
-- level on, only those of your level. A dungeon picked there is read from its first stop
-- (Guide.Pick), whether you are in a dungeon or not.
-- On a controller the window has its own focus (ControllerFocus.lua): the D-pad moves between its
-- buttons, A presses, B closes, and Y on the clock switches it.
-- The options preview: while the options are open, the window shows a sample step (Guide's preview,
-- a boss with its fight tips) beside them, drawn with the options as they are now.

local Panel = {}
addon.Panel = Panel

local WIDTH, PADDING, BUTTON_HEIGHT, BUTTON_GAP, ARROW_SIZE, OPTIONS_SIZE = 316, 22, 20, 4, 16, 18
local BOSS_BUTTON_WIDTH = 112
-- The shell around a page, in pixels: the title bar and strip above the blue background
-- (as the game's own windows have them), the band under it, and the background's edges from the
-- shell's. SURROUND: how far the background shows around the page.
local HEADER, BOTTOM_BAND, BACKGROUND_LEFT, BACKGROUND_RIGHT = 60, 36, 4, 6
-- How far the blue background shows around the page: the gap the player picked in game.
local SURROUND = 47
local BAND_MIDDLE = BACKGROUND_RIGHT + (BOTTOM_BAND - BACKGROUND_RIGHT) / 2 -- the bottom band buttons
-- The background: the blue of the game's Communities list column (CommunitiesList.xml, its Bg), the
-- part of the picture it shows, as left, right, top and bottom shares.
local BLUE_BACKGROUND = "Interface\\Common\\bluemenu-main"
local BLUE_BACKGROUND_PART = { 0.00390625, 0.82421875, 0.18554688, 0.58984375 }
local NOTE_DIVIDER_SHARE = 0.7 -- the divider before the note of Brann, as a share of the one under the stop
local TEXT_GAP, DRAWING_GAP_LINES, LINE_SPACING = 8, 2, 3 -- between two texts; more under the drawing: turn lines
local STRIP_Y = -41 -- the middle of the strip, from the shell's top
local STEP_BOX_LEFT, STEP_BOX_WIDTH, STEP_BOX_HEIGHT = 66, 110, 22
-- The clock in the portrait: the game's own (the Time Manager's globe, its time in large white
-- letters a little left of its middle), and how often it is read.
local GLOBE, CLOCK_TEXT_X, CLOCK_SECONDS = "Interface\\TimeManager\\GlobeIcon", -2, 1
local COMPACT_CLOCK_WIDTH = 64 -- room for "1:23:45" on the compact title line
-- The dungeon list: its page's size, its rows, the room for a row's levels, the My level box, and
-- the game's own arrows (the dropdown menus').
local LIST_WIDTH, LIST_HEIGHT, ROW_HEIGHT, LEVELS_WIDTH, MY_LEVEL_SIZE = 230, 380, 18, 40, 24
local LIST_LEFT = 9 -- its page's left edge, in a shell with no portrait
local LIST_CLOSED, LIST_OPEN = "common-dropdown-icon-next", "common-dropdown-icon-back"
local TEXT_SMALLEST, TEXT_LARGEST = 0.7, 1.5 -- Options' Text size, as shares of the game's own size
-- The boss tips, in pixels at the game's own Text size: the first one larger than the rest.
Panel.TIP_SIZE, Panel.FIRST_TIP_SIZE = 16, 18
Panel.NOTE_SIZE = 11 -- the note of Brann and his signature, at the game's own Text size
-- The fonts Options offers for the boss tips and the note of Brann (both in the same one), the first
-- by default: the font of the game letters.
Panel.TIPS_FONTS = {
	{ name = "Friz Quadrata", file = "Fonts\\FRIZQT__.TTF" },
	{ name = "Morpheus", file = "Fonts\\MORPHEUS.TTF" },
	{ name = "Arial Narrow", file = "Fonts\\ARIALN.TTF" },
	{ name = "Skurri", file = "Fonts\\SKURRI.TTF" },
}
-- Brann's note: the gap before it (after the turns), between it and the signature, and after it
local NOTE_GAP, SIGNATURE_GAP = 16, 9
local NOTE_INK = { 0.33, 0.33, 0.35 } -- the note and the signature: the graphite grey of an HB pencil
local PREVIEW_GAP = 8 -- between the preview and the options window
local PREVIEW_GUESS_YARDS = 6 -- the preview's guess: this far before the boss, with a tight span
local CLICK_MOVE_PIXELS = 4 -- a press that moves farther is a drag of the window, not a click
local KIND_LABELS = { optional = "Optional", rare = "Rare" }
local MUTED_INK = { 0.38, 0.32, 0.24 }
local WALKED_INK = { 0.45, 0.40, 0.33 }
local PARCHMENT = "QuestDetailsBackgrounds"

local frame, focus
local previewing, shownBeforePreview, settingsHooked
-- Prev. boss / Next boss: the boss fight read in place of the turns, its place among the bosses
-- not down from the step shown on (0: the turns), in which dungeon. It stays while Previous / Next
-- stop look at other steps, and starts over in another dungeon.
local reading = { dungeon = nil, boss = 0 }

local function placeSaved()
	local position = addon.settings.position
	frame:ClearAllPoints()
	if position.point then
		frame:SetPoint(position.point, UIParent, position.relativePoint or position.point, position.x or 0, position.y or 0)
	else
		-- left of the middle: the route map's window and small map sit on the right
		frame:SetPoint("LEFT", UIParent, "LEFT", 40, 60)
	end
end

local function stopPreviewing()
	previewing = false
	frame:SetFrameStrata("MEDIUM")
	placeSaved()
end

local function savePosition()
	if previewing then return end -- the preview's place, beside the options, isn't kept
	local point, _, relativePoint, x, y = frame:GetPoint(1)
	local position = addon.settings.position
	position.point, position.relativePoint, position.x, position.y = point, relativePoint, x, y
end

-- Options' Text size, in points: the size of the turns' text (QuestFont). The game's own size by
-- default, from TEXT_SMALLEST to TEXT_LARGEST times it: { default, lowest, highest }.
function Panel.TextSizes()
	local _, size = QuestFont:GetFont()
	local gameSize = math.floor(size + 0.5)
	return { default = gameSize, lowest = math.floor(gameSize * TEXT_SMALLEST + 0.5),
		highest = math.floor(gameSize * TEXT_LARGEST + 0.5) }
end

-- How many times larger than the game's own sizes the window's texts are drawn: 1 until Text size
-- is moved.
function Panel.TextScale()
	local sizes = Panel.TextSizes()
	return (addon.settings.textSize or sizes.default) / sizes.default
end

-- The gap under the drawing, before the turns: the gap between two texts and the room of
-- DRAWING_GAP_LINES turn lines (turnLineHeight each, so it follows Text size).
function Panel.DrawingGap(turnLineHeight)
	return TEXT_GAP + DRAWING_GAP_LINES * turnLineHeight
end

-- The font picked in Options for the boss tips and the note of Brann (its number in TIPS_FONTS).
function Panel.TipsFont()
	return Panel.TIPS_FONTS[addon.settings.tipsFont or 1] or Panel.TIPS_FONTS[1]
end

-- Draws the page's texts (frame.texts, from text()) at Options' Text size: each keeps its font, at
-- its own size times Panel.TextScale(), so a title stays larger than a note. With boss tips shown
-- (tipsShown), the two tip texts take Options' Font and the tips' sizes; the note of Brann and his
-- signature always take that Font.
local function sizeTexts(tipsShown)
	local scale = Panel.TextScale()
	local tipsFont = Panel.TipsFont().file
	for _, sized in ipairs(frame.texts) do
		local file, size = sized.file, sized.size
		if tipsShown and sized.tipSize then file, size = tipsFont, sized.tipSize end
		if sized.inPickedFont then file = tipsFont end
		sized.line:SetFont(file, size * scale, sized.flags)
	end
end

-- A text of the page under anchor, in a game font and an ink; also returns what sizeTexts keeps of it.
local function text(font, anchor, gap, color)
	local line = frame.Page:CreateFontString(nil, "OVERLAY", font)
	local file, size, flags = line:GetFont()
	local sized = { line = line, file = file, size = size, flags = flags }
	frame.texts[#frame.texts + 1] = sized
	line:SetTextColor(color[1], color[2], color[3])
	line:SetShadowOffset(0, 0)
	line:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -gap)
	line:SetPoint("RIGHT", frame.Page, "RIGHT", -PADDING, 0)
	line:SetJustifyH("LEFT")
	line:SetWordWrap(true)
	return line, sized
end

local function button(label, width, onClick)
	local made = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	made:SetSize(width, BUTTON_HEIGHT)
	made:SetText(label)
	made:GetFontString():SetFontObject(GameFontNormalSmall)
	made:SetScript("OnClick", onClick)
	return made
end

-- Prev. boss / Next boss: a button with the spellbook page arrow inside, at the side it goes to
-- ("PrevPage" on the left, "NextPage" on the right); the arrow greys out with the button.
local function bossButton(label, page, onClick)
	local made = button(label, BOSS_BUTTON_WIDTH, onClick)
	local arrowIcon = made:CreateTexture(nil, "OVERLAY")
	arrowIcon:SetSize(ARROW_SIZE, ARROW_SIZE)
	local onLeft = page == "PrevPage"
	arrowIcon:SetPoint(onLeft and "LEFT" or "RIGHT", made, onLeft and "LEFT" or "RIGHT", onLeft and 4 or -4, 0)
	local function showArrow(self)
		arrowIcon:SetTexture("Interface\\Buttons\\UI-SpellbookIcon-" .. page .. (self:IsEnabled() and "-Up" or "-Disabled"))
	end
	made:HookScript("OnEnable", showArrow)
	made:HookScript("OnDisable", showArrow)
	showArrow(made)
	-- the label beside the arrow, in the middle of what is left
	made:GetFontString():ClearAllPoints()
	made:GetFontString():SetPoint("CENTER", made, "CENTER", onLeft and ARROW_SIZE / 2 or -ARROW_SIZE / 2, 0)
	return made
end

-- In a shell (one of the game's windows: title bar, strip), the blue background from
-- under the strip down to "bottomBand" pixels above the bottom, and on it a page of the quest log
-- "width" wide: its parchment (in the player's quest text contrast) and border. The background
-- shows SURROUND pixels around the page. The shell is as wide as that takes; its height follows the
-- page's (sizeShell). Returns the page.
local function makePage(shell, width, bottomBand)
	shell.bottomBand = bottomBand
	shell:SetWidth(BACKGROUND_LEFT + SURROUND + width + SURROUND + BACKGROUND_RIGHT)
	local background = shell:CreateTexture(nil, "BACKGROUND", nil, -5)
	background:SetTexture(BLUE_BACKGROUND)
	background:SetTexCoord(unpack(BLUE_BACKGROUND_PART))
	background:SetPoint("TOPLEFT", BACKGROUND_LEFT, -HEADER)
	background:SetPoint("BOTTOMRIGHT", -BACKGROUND_RIGHT, bottomBand)
	shell.Background = background
	local page = CreateFrame("Frame", nil, shell)
	page:SetPoint("TOPLEFT", BACKGROUND_LEFT + SURROUND, -HEADER - SURROUND)
	page:SetWidth(width)
	local parchment = page:CreateTexture(nil, "BACKGROUND")
	parchment:SetAtlas(QuestTextContrast and QuestTextContrast.GetDefaultDetailsBackgroundAtlas() or PARCHMENT)
	parchment:SetAllPoints()
	CreateFrame("Frame", nil, page, "QuestLogBorderFrameTemplate")
	return page
end

-- A shell as tall as its page of pageHeight takes; in compact mode, just the page.
local function sizeShell(shell, page, pageHeight, compact)
	page:SetHeight(pageHeight)
	if compact then
		shell:SetSize(page:GetWidth(), pageHeight)
	else
		shell:SetSize(BACKGROUND_LEFT + SURROUND + page:GetWidth() + SURROUND + BACKGROUND_RIGHT,
			HEADER + SURROUND + pageHeight + SURROUND + shell.bottomBand)
	end
end

-- A small button of the strip: an icon, a tooltip of one or two lines.
local function stripButton(atlas, onClick, title, explanation)
	local made = CreateFrame("Button", nil, frame)
	made:SetSize(OPTIONS_SIZE, OPTIONS_SIZE)
	made:SetNormalAtlas(atlas)
	made:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
	made:SetScript("OnClick", onClick)
	made:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(title)
		if explanation then GameTooltip:AddLine(explanation, nil, nil, nil, true) end
		GameTooltip:Show()
	end)
	made:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return made
end

-- A row of the dungeon list: the dungeon's levels and its name. A click picks the dungeon.
local function listRow(rows, index)
	local row = CreateFrame("Button", nil, rows)
	row:SetSize(rows:GetWidth(), ROW_HEIGHT)
	row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)
	row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	row.Levels = row:CreateFontString(nil, "ARTWORK", "GameFontBlackSmall")
	row.Levels:SetTextColor(MUTED_INK[1], MUTED_INK[2], MUTED_INK[3])
	row.Levels:SetShadowOffset(0, 0)
	row.Levels:SetPoint("LEFT", 4, 0)
	row.Levels:SetWidth(LEVELS_WIDTH)
	row.Levels:SetJustifyH("LEFT")
	row.Name = row:CreateFontString(nil, "ARTWORK", "GameFontBlackSmall")
	row.Name:SetShadowOffset(0, 0)
	row.Name:SetPoint("LEFT", row.Levels, "RIGHT", 4, 0)
	row.Name:SetPoint("RIGHT", -2, 0)
	row.Name:SetJustifyH("LEFT")
	row.Name:SetWordWrap(false)
	row:SetScript("OnClick", function(self) Panel.PickDungeon(self.key) end)
	return row
end

-- The dungeon list, on the window's right side: one of the game's plain panels, "Dungeons" in its
-- title bar, the My level box in its strip, its rows in a scroll frame on parchment under it.
-- Hidden until the strip's arrow opens it.
local function buildList()
	local list = CreateFrame("Frame", nil, frame, "DefaultPanelTemplate")
	list:SetPoint("TOPLEFT", frame, "TOPRIGHT", -2, 0)
	list:EnableMouse(true)
	list.TitleContainer.TitleText:SetText("Dungeons")
	-- its page: parchment filling the panel under the strip, in one of the game's insets (no
	-- blue background here)
	list:SetSize(LIST_LEFT + LIST_WIDTH + BACKGROUND_RIGHT, HEADER + LIST_HEIGHT + BACKGROUND_RIGHT)
	local page = CreateFrame("Frame", nil, list, "InsetFrameTemplate")
	page:SetPoint("TOPLEFT", LIST_LEFT, -HEADER)
	page:SetPoint("BOTTOMRIGHT", -BACKGROUND_RIGHT, BACKGROUND_RIGHT)
	local parchment = page:CreateTexture(nil, "BACKGROUND", nil, -4)
	parchment:SetAtlas(QuestTextContrast and QuestTextContrast.GetDefaultDetailsBackgroundAtlas() or PARCHMENT)
	parchment:SetPoint("TOPLEFT", 3, -3)
	parchment:SetPoint("BOTTOMRIGHT", -3, 3)
	list.ink, list.titleInk = GetMaterialTextColors("Parchment")
	-- My level: only the dungeons of your level; kept in the settings
	list.MyLevel = CreateFrame("CheckButton", nil, list, "UICheckButtonTemplate")
	list.MyLevel:SetSize(MY_LEVEL_SIZE, MY_LEVEL_SIZE)
	list.MyLevel:SetPoint("LEFT", list, "TOPLEFT", 12, STRIP_Y)
	list.MyLevel.Text:SetText("My level")
	list.MyLevel:SetScript("OnClick", function(self)
		addon.settings.myLevelOnly = not addon.settings.myLevelOnly
		self:SetChecked(addon.settings.myLevelOnly)
		Panel.Refresh()
	end)
	local scroll = CreateFrame("ScrollFrame", nil, page, "ScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", PADDING - 4, -PADDING)
	scroll:SetPoint("BOTTOMRIGHT", -PADDING - 12, PADDING)
	list.Rows = CreateFrame("Frame", nil, scroll)
	list.Rows:SetSize(LIST_WIDTH - 2 * PADDING - 8, 1)
	scroll:SetScrollChild(list.Rows)
	list.rowButtons = {}
	list:Hide()
	return list
end

-- Fills the dungeon list: the dungeons with a route by level (Guide.Dungeons), with My level on
-- only those of your level; the one the window shows in the title ink, the others in the text ink.
local function fillList(shownKey)
	local list = frame.List
	local myLevelOnly = addon.settings.myLevelOnly == true
	list.MyLevel:SetChecked(myLevelOnly)
	local dungeons = addon.Guide.Dungeons(myLevelOnly)
	for index, dungeon in ipairs(dungeons) do
		local row = list.rowButtons[index]
		if not row then
			row = listRow(list.Rows, index)
			list.rowButtons[index] = row
		end
		row.key = dungeon.key
		row.Levels:SetText(dungeon.low and (dungeon.low == dungeon.high and tostring(dungeon.low)
			or (dungeon.low .. "-" .. dungeon.high)) or "")
		row.Name:SetText(dungeon.name)
		local nameInk = dungeon.key == shownKey and list.titleInk or list.ink
		row.Name:SetTextColor(nameInk[1], nameInk[2], nameInk[3])
		row:Show()
	end
	for index = #dungeons + 1, #list.rowButtons do list.rowButtons[index]:Hide() end
	list.Rows:SetHeight(math.max(1, #dungeons * ROW_HEIGHT))
end

-- Whether the clock shows the time in this run (Options keep it; the time of day by default, and
-- always in the options preview).
local function clockShowsRun()
	return addon.settings.clockRun == true and not previewing
end

-- Reads the clock: the time of day as the game's own clock shows it (its 24 hours and local time
-- settings), or the time in this run (Guide.RunTimeText).
local function readClock()
	local shown
	if clockShowsRun() then
		local started, finished = addon.Guide.RunTimes()
		shown = addon.Guide.RunTimeText(started, finished, time())
	else
		shown = GameTime_GetTime(false)
	end
	frame.Clock.Time:SetText(shown)
	frame.CompactClock.Time:SetText(shown) -- the clock of compact mode, on the page title line
end

-- The clock's tooltip: what it shows, the best run of the dungeon (saved runs), and what a right
-- click shows instead.
local function showClockTooltip(self)
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetText(clockShowsRun() and "Time in this run" or "Time of day")
	local best = addon.Guide.CurrentKey() and addon.RunRecords.Best(addon.Guide.CurrentKey())
	if best then GameTooltip:AddLine("Best: " .. addon.Guide.RunTimeText(0, best, 0), 1, 1, 1) end
	GameTooltip:AddLine(clockShowsRun() and "Right-click: time of day" or "Right-click: time in this run",
		nil, nil, nil, true)
	GameTooltip:Show()
end

local function build()
	frame = CreateFrame("Frame", "DungeonsDirectionsPanel", UIParent, "PortraitFrameTemplate")
	frame:SetPortraitTextureRaw(GLOBE)
	frame.Page = makePage(frame, WIDTH, BOTTOM_BAND)
	frame.texts = {} -- the texts Options' Text size sizes
	frame:SetFrameStrata("MEDIUM")
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	local function startMoving() frame:StartMoving() end
	local function stopMoving()
		frame:StopMovingOrSizing()
		savePosition()
	end
	frame:SetScript("OnDragStart", startMoving)
	frame:SetScript("OnDragStop", stopMoving)
	placeSaved()
	-- the clock, over the portrait: a right click switches what it shows; a drag moves the window
	frame.Clock = CreateFrame("Button", nil, frame.PortraitContainer)
	frame.Clock:SetAllPoints(frame.PortraitContainer.portrait)
	-- above the portrait's ring: a long time (1:57:10) is wider than the globe and shows over it
	frame.Clock:SetFrameLevel(frame.TitleContainer:GetFrameLevel() + 10)
	frame.Clock.Time = frame.Clock:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
	frame.Clock.Time:SetPoint("CENTER", CLOCK_TEXT_X, 0)
	frame.Clock:RegisterForClicks("RightButtonUp")
	frame.Clock.secondPressLabel = "Switch" -- on a controller: Y on the clock (ControllerFocus.lua)
	frame.Clock:SetScript("OnClick", Panel.SwitchClock)
	frame.Clock:RegisterForDrag("LeftButton")
	frame.Clock:SetScript("OnDragStart", startMoving)
	frame.Clock:SetScript("OnDragStop", stopMoving)
	frame.Clock:SetScript("OnEnter", showClockTooltip)
	frame.Clock:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- the same clock on the page title line in compact mode, where the portrait is hidden
	frame.CompactClock = CreateFrame("Button", nil, frame.Page)
	frame.CompactClock:SetSize(COMPACT_CLOCK_WIDTH, OPTIONS_SIZE)
	frame.CompactClock:Hide()
	frame.CompactClock.Time = frame.CompactClock:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	frame.CompactClock.Time:SetPoint("RIGHT")
	frame.CompactClock:RegisterForClicks("RightButtonUp")
	frame.CompactClock.secondPressLabel = "Switch"
	frame.CompactClock:SetScript("OnClick", Panel.SwitchClock)
	frame.CompactClock:SetScript("OnEnter", showClockTooltip)
	frame.CompactClock:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- read on the window, not the portrait: compact mode hides the portrait
	local sinceRead = 0
	frame:SetScript("OnUpdate", function(_, elapsed)
		sinceRead = sinceRead + elapsed
		if sinceRead < CLOCK_SECONDS then return end
		sinceRead = 0
		readClock()
	end)
	frame:HookScript("OnHide", function()
		if previewing then stopPreviewing() end
	end)

	local ink, titleInk = GetMaterialTextColors("Parchment")
	frame.titleInk = titleInk
	-- the strip: the step count in a box, as the game's collections count theirs
	local stepBox = CreateFrame("Frame", nil, frame, "InsetFrameTemplate")
	frame.StepBox = stepBox
	stepBox:SetSize(STEP_BOX_WIDTH, STEP_BOX_HEIGHT)
	stepBox:SetPoint("LEFT", frame, "TOPLEFT", STEP_BOX_LEFT, STRIP_Y)
	local stepLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	stepLabel:SetPoint("LEFT", stepBox, "LEFT", 8, 0)
	stepLabel:SetText("Step")
	frame.StepLabel = stepLabel
	frame.Count = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	frame.Count:SetPoint("RIGHT", stepBox, "RIGHT", -8, 0)
	-- at its right: the dungeon list's arrow, on the side the list opens, and left of it the gear
	frame.List = buildList()
	frame.ListToggle = stripButton(LIST_CLOSED, Panel.ToggleList, "Dungeons", "Every dungeon with a route, by level.")
	frame.ListToggle:SetPoint("RIGHT", frame, "TOPRIGHT", -12, STRIP_Y)
	frame.Options = stripButton("optionsicon-brown", Panel.OpenOptions, OPTIONS or "Options")
	frame.Options:SetPoint("RIGHT", frame.ListToggle, "LEFT", -6, 0)

	-- the page: the stop first
	frame.Stop = text("QuestTitleFont", frame.Page, 0, titleInk)
	frame.Stop:ClearAllPoints()
	frame.Stop:SetPoint("TOPLEFT", PADDING, -PADDING)
	frame.Stop:SetPoint("RIGHT", frame.Page, "RIGHT", -PADDING, 0)
	frame.Divider = frame.Page:CreateTexture(nil, "ARTWORK")
	frame.Divider:SetAtlas("Options_HorizontalDivider", true)
	frame.Divider:SetVertexColor(titleInk[1], titleInk[2], titleInk[3])
	frame.Divider:SetPoint("TOPLEFT", frame.Stop, "BOTTOMLEFT", 0, -3)
	frame.Divider:SetPoint("RIGHT", frame.Page, "RIGHT", -PADDING, 0)
	frame.Room = text("GameFontBlackSmall", frame.Divider, 4, MUTED_INK)
	frame.Sketch = addon.Sketch.Create(frame.Page, WIDTH - 2 * PADDING)
	frame.Sketch:SetPoint("TOPLEFT", frame.Room, "BOTTOMLEFT", 0, -8)
	-- a click on the drawing: you are there (the mouse is on only while there is a guess)
	local sketch = frame.Sketch
	sketch:RegisterForDrag("LeftButton")
	sketch:SetScript("OnDragStart", startMoving)
	sketch:SetScript("OnDragStop", stopMoving)
	sketch:SetScript("OnMouseDown", function(_, mouseButton)
		if mouseButton == "LeftButton" then sketch.pressedX, sketch.pressedY = GetCursorPosition() end
	end)
	sketch:SetScript("OnMouseUp", function(_, mouseButton)
		if mouseButton ~= "LeftButton" or not sketch.pressedX then return end
		local cursorX, cursorY = GetCursorPosition()
		local moved = math.abs(cursorX - sketch.pressedX) + math.abs(cursorY - sketch.pressedY)
		sketch.pressedX = nil
		if moved <= CLICK_MOVE_PIXELS * sketch:GetEffectiveScale() then Panel.GuessAtCursor() end
	end)
	-- the boss fight's first point and the lines: in Options' Tips font while they hold boss tips
	local tipSized, linesSized
	frame.Tip, tipSized = text("GameFontBlackMedium", frame.Sketch, 8, titleInk)
	frame.Lines, linesSized = text("QuestFont", frame.Sketch, 8, ink)
	tipSized.tipSize, linesSized.tipSize = Panel.FIRST_TIP_SIZE, Panel.TIP_SIZE
	frame.Lines:SetSpacing(LINE_SPACING)
	frame.turnsSized = linesSized -- for the height of a turn line (the gap under the drawing)
	frame.Note = text("GameFontBlackSmall", frame.Lines, 8, MUTED_INK)
	-- before Brann's note, the same divider as under the stop, shorter and in the middle, sets it
	-- apart from the turns (in a row as wide as the texts; Refresh puts it under the last of them)
	frame.NoteDivider = CreateFrame("Frame", nil, frame.Page)
	frame.NoteDivider:SetSize(WIDTH - 2 * PADDING, frame.Divider:GetHeight())
	local noteDivider = frame.NoteDivider:CreateTexture(nil, "ARTWORK")
	noteDivider:SetAtlas("Options_HorizontalDivider", true)
	noteDivider:SetVertexColor(titleInk[1], titleInk[2], titleInk[3])
	noteDivider:SetWidth((WIDTH - 2 * PADDING) * NOTE_DIVIDER_SHARE)
	noteDivider:SetPoint("CENTER")
	-- Brann's note under the turns and his signature, both at the right, in the font of the boss
	-- tips (Options: Font)
	local noteSized, signatureSized
	frame.FieldNote, noteSized = text("QuestFont", frame.Lines, NOTE_GAP, NOTE_INK)
	frame.Signature, signatureSized = text("QuestFont", frame.FieldNote, SIGNATURE_GAP, NOTE_INK)
	noteSized.inPickedFont, signatureSized.inPickedFont = true, true
	noteSized.size, signatureSized.size = Panel.NOTE_SIZE, Panel.NOTE_SIZE -- small: there for flavour
	frame.FieldNote:SetJustifyH("RIGHT") -- both flush right, each line of a note that wraps too
	frame.Signature:SetJustifyH("RIGHT")
	frame.Signature:SetText(addon.FieldNotes.SIGNATURE)

	-- the bottom band: Prev. boss / Next boss at its ends, Here in the middle, Map right of it
	frame.PreviousBoss = bossButton("Prev. boss", "PrevPage", function() Panel.PageBoss(-1) end)
	frame.PreviousBoss:SetPoint("LEFT", frame, "BOTTOMLEFT", 8, BAND_MIDDLE)
	frame.NextBoss = bossButton("Next boss", "NextPage", function() Panel.PageBoss(1) end)
	frame.NextBoss:SetPoint("RIGHT", frame, "BOTTOMRIGHT", -10, BAND_MIDDLE)
	frame.Here = button("Here", 64, function() Panel.Here() end)
	frame.Map = button("Map", 64, function() addon.Guide.OpenMap() end)
	frame.Map:SetPoint("LEFT", frame, "BOTTOM", BUTTON_GAP / 2, BAND_MIDDLE)

	-- the window parts compact mode hides (applyCompact)
	frame.shellParts = {}
	local function hiddenWhenCompact(...)
		for i = 1, select("#", ...) do
			local part = select(i, ...)
			if part then frame.shellParts[#frame.shellParts + 1] = part end -- a part the template may lack
		end
	end
	hiddenWhenCompact(frame.NineSlice, frame.Bg, frame.TitleContainer, frame.PortraitContainer, frame.CloseButton,
		frame.TopTileStreaks, frame.Background, frame.StepBox, frame.StepLabel, frame.Count, frame.ListToggle,
		frame.PreviousBoss, frame.NextBoss, frame.Here, frame.Map)
	frame.compact = false

	-- the drawing is an area the D-pad stays out of: a click there sets the guess under the mouse
	focus = addon.ControllerFocus.New(frame, { areas = { frame.Sketch } })
end

-- The line of the step you are probably on (estimate from Progress.lua), with the yards left on it.
-- At a turn you are on the line after it; at the stop, on the last line.
local function currentLine(step, estimate)
	local starts = addon.Directions.LineStarts(step.lineYards, step.shape.length)
	if not starts then return nil end
	local last
	for index, yards in ipairs(step.lineYards) do
		local lineEnd = starts[index + 1] or step.shape.length
		if yards > 0 then
			if lineEnd > estimate.yards then return index, lineEnd - estimate.yards end
			last = index
		end
	end
	return last, 0
end

-- The preview's guess, as Progress.Estimate gives it: just before the boss, with Guess where you are on.
local function previewEstimate(step)
	if not (addon.settings.estimate and step.shape) then return nil end
	local yards = math.max(0, step.shape.length - PREVIEW_GUESS_YARDS)
	return { yards = yards, low = math.max(0, yards - 4), high = math.min(step.shape.length, yards + 4), tight = true }
end

-- Compact mode (Options): the page alone on its parchment, a slim title line (the stop, the clock,
-- the gear) over the drawing and the turns; the rest of the window hidden. Off: as built.
function Panel.IsCompact()
	return addon.settings.compact == true
end

local function applyCompact(compact)
	if frame.compact == compact then return end
	frame.compact = compact
	for _, part in ipairs(frame.shellParts) do part:SetShown(not compact) end
	if compact then frame.List:Hide() end
	frame.CompactClock:SetShown(compact)
	frame.Page:ClearAllPoints()
	frame.Options:ClearAllPoints()
	frame.Stop:ClearAllPoints()
	frame.Stop:SetPoint("TOPLEFT", PADDING, -PADDING)
	frame.Sketch:ClearAllPoints()
	if compact then
		frame.Page:SetPoint("TOPLEFT")
		frame.Options:SetPoint("TOPRIGHT", frame.Page, "TOPRIGHT", -PADDING, -PADDING)
		frame.CompactClock:SetPoint("RIGHT", frame.Options, "LEFT", -6, 0)
		frame.Stop:SetPoint("RIGHT", frame.CompactClock, "LEFT", -6, 0)
		frame.Sketch:SetPoint("TOPLEFT", frame.Divider, "BOTTOMLEFT", 0, -8)
	else
		frame.Page:SetPoint("TOPLEFT", BACKGROUND_LEFT + SURROUND, -HEADER - SURROUND)
		frame.Options:SetPoint("RIGHT", frame.ListToggle, "LEFT", -6, 0)
		frame.Stop:SetPoint("RIGHT", frame.Page, "RIGHT", -PADDING, 0)
		frame.Sketch:SetPoint("TOPLEFT", frame.Room, "BOTTOMLEFT", 0, -8)
	end
end

-- The page's texts for step: its stop, its turns (or tips in their place: a boss fight) and the note
-- of Brann; estimate colours the turns walked and the one you are on. Returns the page height they take.
local function fillPage(step, tips, estimate)
	local compact = Panel.IsCompact()
	local stopText = step.stop
	if KIND_LABELS[step.kind] then stopText = stopText .. " (" .. KIND_LABELS[step.kind] .. ")" end
	if step.done then stopText = stopText .. " - done" end
	if step.runBack then stopText = stopText .. " (run back)" end
	frame.Stop:SetText(stopText)
	-- the stop in its kind's colour, as on the drawing
	local color = (step.done and WALKED_INK) or addon.Sketch.KIND_COLORS[step.kind] or frame.titleInk
	frame.Stop:SetTextColor(color[1], color[2], color[3])
	frame.Room:SetText(step.room and ("You are in " .. step.room) or "")
	frame.Room:SetShown(not compact)
	local above = step.shape and frame.Sketch or (compact and frame.Divider) or frame.Room
	sizeTexts(tips ~= nil)
	-- a boss with no tips: the page stays blank under the drawing
	local hasTips = tips ~= nil and #tips > 0
	frame.Tip:SetShown(hasTips)
	-- under the drawing, the room of two turn lines more than between two texts
	local turnLineHeight = frame.turnsSized.size * Panel.TextScale() + LINE_SPACING
	local gapAbove = step.shape and not compact and Panel.DrawingGap(turnLineHeight) or TEXT_GAP
	frame.Tip:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -gapAbove)
	frame.Tip:SetText(tips and tips[1] or "")
	frame.Lines:SetPoint("TOPLEFT", tips and frame.Tip or above, "BOTTOMLEFT", 0, tips and -TEXT_GAP or -gapAbove)
	local current, yardsLeft
	if estimate then current, yardsLeft = currentLine(step, estimate) end
	-- the lines walked for sure (they end before the guess's low end) are faded, as on the drawing
	local starts = estimate and addon.Directions.LineStarts(step.lineYards, step.shape.length)
	local walkedColor = WALKED_INK
	local numbered = {}
	for index, line in ipairs(step.lines) do
		numbered[index] = index .. ". " .. line
		local lineEnd = starts and (starts[index + 1] or step.shape.length)
		if index == current then
			-- the line you are probably on, in the guess's colour; the yards left on it once the guess is close
			local guessColor = addon.Sketch.Color("guessColor")
			local left = estimate.tight and (", %d yd left"):format(math.max(5, math.floor(yardsLeft / 5 + 0.5) * 5)) or ""
			numbered[index] = ("|cff%02x%02x%02x%s%s|r"):format(guessColor[1] * 255, guessColor[2] * 255,
				guessColor[3] * 255, numbered[index], left)
		elseif lineEnd and lineEnd <= estimate.low then
			numbered[index] = ("|cff%02x%02x%02x%s|r"):format(walkedColor[1] * 255, walkedColor[2] * 255,
				walkedColor[3] * 255, numbered[index])
		end
	end
	if tips then
		numbered = {}
		for index = 2, #tips do numbered[#numbered + 1] = tips[index] end
	end
	frame.Lines:SetText(table.concat(numbered, "\n"))
	-- compact mode: no route note and no note of Brann; the turns only with its Turns box on (boss
	-- tips still show at the boss: they are the fight)
	local note = not tips and not compact and step.note or nil -- the tips are the note
	-- a dungeon with two entrances: which door the directions start at (Entrances.lua), on the first page, also
	-- in compact mode
	if not tips and step.entrance then note = note and (step.entrance .. "\n\n" .. note) or step.entrance end
	frame.Note:SetText(note or "")
	-- Brann's note under the turns or the boss tips, then his signature
	local fieldNote = not compact and addon.FieldNotes.For(step, step.key, addon.settings) or nil
	local signed = not compact and addon.settings.fieldNote ~= false and (fieldNote ~= nil or tips ~= nil)
	local linesShown
	if tips then linesShown = #tips > 1 else linesShown = not compact or addon.settings.compactTurns ~= false end
	frame.Lines:SetShown(linesShown)
	frame.FieldNote:SetShown(fieldNote ~= nil)
	frame.FieldNote:SetText(fieldNote or "")
	-- the note at the bottom of the page, built up from it: the signature, the note, then the divider
	-- (none with the note off). The page is as tall as the longest of the dungeon, so on a shorter
	-- page the room is between the turns and the divider.
	frame.NoteDivider:SetShown(signed)
	frame.Signature:SetShown(signed)
	frame.Signature:ClearAllPoints()
	frame.Signature:SetPoint("BOTTOMLEFT", frame.Page, "BOTTOMLEFT", PADDING, PADDING + NOTE_GAP)
	frame.Signature:SetPoint("RIGHT", frame.Page, "RIGHT", -PADDING, 0)
	frame.FieldNote:ClearAllPoints()
	frame.FieldNote:SetPoint("BOTTOMLEFT", frame.Signature, "TOPLEFT", 0, SIGNATURE_GAP)
	frame.FieldNote:SetPoint("RIGHT", frame.Page, "RIGHT", -PADDING, 0)
	frame.NoteDivider:ClearAllPoints()
	frame.NoteDivider:SetPoint("BOTTOMLEFT", fieldNote and frame.FieldNote or frame.Signature, "TOPLEFT", 0, TEXT_GAP)
	-- the page as tall as what it holds
	local pageHeight = PADDING + frame.Stop:GetStringHeight()
		+ 3 + frame.Divider:GetHeight() + (compact and 0 or (4 + frame.Room:GetStringHeight()))
		+ (step.shape and (8 + frame.Sketch:GetHeight() + ((hasTips or linesShown) and gapAbove - TEXT_GAP or 0)) or 0)
		+ (hasTips and (8 + frame.Tip:GetStringHeight()) or 0)
		+ (linesShown and (8 + frame.Lines:GetStringHeight()) or 0)
		+ (note and (8 + frame.Note:GetStringHeight()) or 0)
		+ (signed and (Panel.DrawingGap(turnLineHeight) + frame.NoteDivider:GetHeight()) or 0)
		+ (fieldNote and (TEXT_GAP + frame.FieldNote:GetStringHeight()) or 0)
		+ (signed and ((fieldNote and SIGNATURE_GAP or TEXT_GAP) + frame.Signature:GetStringHeight() + NOTE_GAP) or 0)
		+ PADDING
	return pageHeight
end

-- The tips in place of the turns: a boss read ahead (its fight, blank with none), else at the boss
-- (BossTips.For), else nil.
local function tipsFor(step, bossRead, estimate)
	if bossRead then
		local points = addon.BossTips.Of(bossRead.encounters, bossRead.note)
		return points and addon.BossTips.Bulleted(points) or {}
	end
	local tips = addon.BossTips.For(step, estimate)
	return tips and addon.BossTips.Bulleted(tips)
end

-- The parchment keeps one height for a whole dungeon: that of its longest page (each step's turns
-- and each boss fight), worked out once for the dungeon and the options that size texts. A page
-- found taller later (a run back, a long room name) makes it taller from then on.
local pageHeights = {}
local function dungeonPageHeight(step)
	local stamp = table.concat({ step.dungeon, tostring(addon.settings.textSize), tostring(addon.settings.caveman),
		tostring(addon.settings.tipsFont), tostring(addon.settings.fieldNote), tostring(addon.settings.fieldNoteChoice),
		tostring(addon.settings.fieldNoteText) }, "|")
	if pageHeights[stamp] then return stamp end
	local tallest = 0
	for index = 1, step.steps do
		local page = addon.Guide.DescribeStep(index)
		if page then
			tallest = math.max(tallest, fillPage(page, nil, nil))
			if page.kind == "boss" then tallest = math.max(tallest, fillPage(page, tipsFor(page, page, nil), nil)) end
		end
	end
	pageHeights[stamp] = tallest
	return stamp
end

function Panel.Refresh()
	if not frame or not frame:IsShown() then return end
	local step
	if previewing then step = addon.Guide.DescribePreview() else step = addon.Guide.Describe() end
	if not step then
		frame:Hide()
		return
	end
	local compact = Panel.IsCompact()
	applyCompact(compact)
	readClock()
	-- Prev. boss / Next boss: a boss fight of the route read ahead, its walk and its fight tips in
	-- place of the step you are on
	local bosses = not step.preview and addon.Guide.Bosses() or {}
	if reading.dungeon ~= step.dungeon then reading.dungeon, reading.boss = step.dungeon, 0 end
	reading.boss = math.min(reading.boss, #bosses)
	local bossRead = bosses[reading.boss]
	if bossRead then step = addon.Guide.DescribeStep(bossRead.step) or step end
	-- the title bar: the dungeon; the strip: the step count
	frame:SetTitle(step.dungeon)
	frame.StepLabel:SetShown(not step.preview and not compact)
	frame.Count:SetText(step.preview and "Preview" or (step.step .. "/" .. step.steps))
	-- the drawing of the way, between the room and the lines; the lines move up when there is none
	frame.Sketch:SetShown(step.shape ~= nil)
	local estimate
	-- the guess counts only in the dungeon you are in, not in one picked in the list
	if step.preview then
		estimate = previewEstimate(step)
	elseif step.shape and not addon.Guide.Reading() and not bossRead then
		estimate = addon.Progress.Estimate()
	end
	if step.shape then
		addon.Sketch.Draw(frame.Sketch, step.shape, step.kind, estimate)
		addon.Sketch.Mark(frame.Sketch, step.shape, estimate)
	end
	-- at the boss: what to do in the fight in place of the turns, its first point larger (the boss
	-- name is the page title already)
	local tips = tipsFor(step, bossRead, estimate)
	local stamp = not step.preview and not compact and dungeonPageHeight(step)
	local pageHeight = fillPage(step, tips, estimate)
	-- the preview shows the buttons, but they don't act on its sample step
	local acting = not step.preview
	-- the bottom band: none in compact mode (the key bindings still page the bosses)
	frame.Map:SetShown(not compact and addon.Guide.RouteMap().ToggleWindow ~= nil) -- the map is Forever Dungeon Routes'
	frame.Map:SetEnabled(acting)
	-- Here: in the middle, or left of Map when Map shows
	frame.Here:SetShown(not compact and acting and not addon.Guide.Reading())
	frame.Here:ClearAllPoints()
	if frame.Map:IsShown() then
		frame.Here:SetPoint("RIGHT", frame, "BOTTOM", -BUTTON_GAP / 2, BAND_MIDDLE)
	else
		frame.Here:SetPoint("CENTER", frame, "BOTTOM", 0, BAND_MIDDLE)
	end
	frame.Options:SetShown(acting)
	-- the dungeon list: not with the preview
	frame.ListToggle:SetShown(acting and not compact)
	if not acting then frame.List:Hide() end
	frame.ListToggle:SetNormalAtlas(frame.List:IsShown() and LIST_OPEN or LIST_CLOSED)
	if frame.List:IsShown() then fillList(addon.Guide.CurrentKey()) end
	frame.Sketch:EnableMouse(estimate ~= nil and acting)
	-- the boss buttons: only on a route with a boss still to come
	frame.PreviousBoss:SetShown(not compact and #bosses > 0)
	frame.NextBoss:SetShown(not compact and #bosses > 0)
	frame.PreviousBoss:SetEnabled(reading.boss > 0)
	frame.NextBoss:SetEnabled(reading.boss < #bosses)

	-- the window as tall as its page takes: the tallest page of the dungeon
	if stamp then
		pageHeights[stamp] = math.max(pageHeights[stamp], pageHeight)
		pageHeight = pageHeights[stamp]
	end
	sizeShell(frame, frame.Page, pageHeight, compact)
end

-- The boss read after a press of Prev. boss (direction -1) or Next boss (1), from the one read now
-- (0: the turns) among bossCount bosses: no further back than the turns, no further on than the
-- last boss.
function Panel.BossPage(bossRead, bossCount, direction)
	return math.max(0, math.min(bossCount, bossRead + direction))
end

-- Prev. boss / Next boss: the boss fight before or after the one read, in place of the turns; from
-- the first boss back to the turns.
function Panel.PageBoss(direction)
	local step = addon.Guide.Describe()
	if not step then return end
	if reading.dungeon ~= step.dungeon then reading.dungeon, reading.boss = step.dungeon, 0 end
	reading.boss = Panel.BossPage(reading.boss, #addon.Guide.Bosses(), direction)
	Panel.Refresh()
end

-- Here: on a boss read ahead, that boss is the one you walk to now (from the stop before it); on
-- the turns, you are at the start of the step shown. Either way the guess starts again from there.
function Panel.Here()
	local bossRead = addon.Guide.Bosses()[reading.boss]
	if bossRead then
		addon.Guide.Choose(bossRead.step)
	elseif not addon.Guide.RunningBack() then
		addon.Guide.Choose(addon.Guide.Step())
	end
	reading.boss = 0
	addon.Progress.Reset()
	Panel.Refresh()
end

-- A right click on the clock: the time in this run in place of the time of day, or back. Kept in
-- the settings.
function Panel.SwitchClock()
	addon.settings.clockRun = not addon.settings.clockRun
	readClock()
	if GameTooltip:IsOwned(frame.Clock) then showClockTooltip(frame.Clock) end
	if GameTooltip:IsOwned(frame.CompactClock) then showClockTooltip(frame.CompactClock) end
end

-- The strip's arrow: the dungeon list opens or closes.
function Panel.ToggleList()
	frame.List:SetShown(not frame.List:IsShown())
	Panel.Refresh()
end

-- A dungeon picked in the list: the window reads its route from its first stop, turns first.
function Panel.PickDungeon(key)
	addon.Guide.Pick(key)
	reading.boss = 0
	Panel.Refresh()
end

-- A click on the drawing: the guess goes to the spot of the way under the cursor.
function Panel.GuessAtCursor()
	local step = addon.Guide.Describe()
	local estimate = addon.Progress.Estimate()
	if not (step and step.shape and estimate) then return end
	local sketch = frame.Sketch
	local scale = sketch:GetEffectiveScale()
	local cursorX, cursorY = GetCursorPosition()
	local yards = addon.Sketch.YardsAt(sketch, step.shape, cursorX / scale - sketch:GetLeft(),
		cursorY / scale - sketch:GetBottom(), estimate.yards)
	if not yards then return end
	addon.Progress.SetYards(yards)
	Panel.Refresh()
end

function Panel.Move(offset)
	addon.Guide.Move(offset)
	Panel.Refresh()
end

-- Opens the panel; false when there is no dungeon route to show. withoutFocus (entering a dungeon):
-- the controller stays on the game, else the player's next button press (B) acts on the window;
-- Select still gives the window the focus.
function Panel.Show(withoutFocus)
	if not addon.Guide.Describe() then return false end
	if not frame then build() end
	local wasShown = frame:IsShown()
	frame:Show()
	-- ControllerFocus focuses the window a frame after it opens
	if withoutFocus and not wasShown then C_Timer.After(0, function() focus.SetFocused(false) end) end
	Panel.Refresh()
	-- a new window's texts wrap only once the game has laid it out: measure the height again then
	C_Timer.After(0, Panel.Refresh)
	return true
end

-- The gear: the options, with the preview beside them; the controller goes to the options.
function Panel.OpenOptions()
	if focus then focus.SetFocused(false) end
	addon.SettingsPage.Open()
end

-- The options preview: the sample step beside the options window, above it, until they close.
-- Nothing while the options window isn't shown.
function Panel.Preview()
	-- only beside the options window: it ends when that window closes, so a setting changed from
	-- elsewhere (another addon, a tool) starts no preview; the window already open draws it
	local settingsPanel = SettingsPanel
	if not (settingsPanel and settingsPanel:IsShown()) then
		if frame and frame:IsShown() then Panel.Refresh() end
		return
	end
	if not addon.Guide.DescribePreview() then return end
	if not frame then build() end
	if not previewing then shownBeforePreview = frame:IsShown() end
	previewing = true
	frame:SetFrameStrata("DIALOG")
	frame:ClearAllPoints()
	frame:SetPoint("TOPRIGHT", settingsPanel, "TOPLEFT", -PREVIEW_GAP, 0)
	if not settingsHooked then
		settingsHooked = true
		settingsPanel:HookScript("OnHide", Panel.EndPreview)
	end
	local wasShown = frame:IsShown()
	frame:Show()
	Panel.Refresh()
	C_Timer.After(0, Panel.Refresh)
	-- ControllerFocus focuses the window a frame after it opens: the controller stays on the options
	if not wasShown then C_Timer.After(0, function() focus.SetFocused(false) end) end
end

-- The options closed: the window as it was before the preview.
function Panel.EndPreview()
	if not previewing then return end
	frame:Hide()
	if shownBeforePreview then Panel.Show() end
end

-- Closes the panel (leaving a dungeon); /ddir and the AddOns menu open it again.
function Panel.Hide()
	if frame then frame:Hide() end
end

function Panel.Toggle()
	if frame and frame:IsShown() then
		frame:Hide()
		return true
	end
	return Panel.Show()
end
