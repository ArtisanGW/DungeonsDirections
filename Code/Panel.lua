local _, addon = ...

-- The small window with the step to walk: dungeon and step count, the stop, a drawing of the way
-- (Sketch.lua), the numbered lines of the way there (at a boss: what to do in its fight, BossTips.lua),
-- the stop's note, and Previous / Next / Map, and Next boss (what to do in the next boss fight on the way, read
-- ahead in place of the turns). With
-- "Guess where you are" on, also Previous turn / Next turn, and a click on the drawing sets the guess
-- there. Drag to move (on the drawing too); the place is kept. Drawn as a page of the game's quest
-- log: its parchment (in the player's quest text contrast), border, close button and ink colours,
-- laid on the background of the game's collections (CollectionsBackgroundTemplate: a dark tile with
-- ornate corners), which shows as a frame around the page.
-- The dungeon list: a second page on the window's right side, hidden until the arrow by the gear
-- opens it, with every dungeon that has a route, by level; its My level box (kept in the settings)
-- leaves only those of your level. A dungeon picked there is read from its first stop (Guide.Pick),
-- whether you are in a dungeon or not.
-- The gear next to the close button opens the options. On a controller the window has its own focus
-- (ControllerFocus.lua): the D-pad moves between its buttons, A presses, B closes.
-- The options preview: while the options are open, the window shows a sample step (Guide's preview,
-- a boss with its fight tips) beside them, drawn with the options as they are now.

local Panel = {}
addon.Panel = Panel

local WIDTH, PADDING, BUTTON_HEIGHT, BUTTON_GAP, ARROW_SIZE, OPTIONS_SIZE = 300, 14, 20, 4, 28, 18
local COUNT_GAP = 6 -- between the dungeon name and the step count
local SURROUND = 26 -- the collections background shows this far around a page
-- The dungeon list: its size, its rows, the room for a row's levels and for the My level box, and
-- the game's own arrows (the dropdown menus').
local LIST_WIDTH, LIST_HEIGHT, ROW_HEIGHT, LEVELS_WIDTH, MY_LEVEL_SIZE = 240, 340, 18, 40, 24
local LIST_CLOSED, LIST_OPEN = "common-dropdown-icon-next", "common-dropdown-icon-back"
local TEXT_SMALLEST, TEXT_LARGEST = 0.7, 1.5 -- Options' Text size, as shares of the game's own size
local PREVIEW_GAP = 8 -- between the preview and the options window
local PREVIEW_GUESS_YARDS = 6 -- the preview's guess: this far before the boss, with a tight span
local CLICK_MOVE_PIXELS = 4 -- a press that moves farther is a drag of the window, not a click
local KIND_LABELS = { optional = "Optional", rare = "Rare" }
local NO_TIPS = "The route has no tips for this boss."
local MUTED_INK = { 0.38, 0.32, 0.24 }
local WALKED_INK = { 0.45, 0.40, 0.33 }
local PARCHMENT = "QuestDetailsBackgrounds"
local PAGE_LEVEL = 10 -- a page's frame level: room below it for its surround

local frame, focus
local previewing, shownBeforePreview, settingsHooked
-- the dungeon Next boss reads the boss fights of, in place of the turns: it stays on while Previous /
-- Next stop look at other steps, so the run can be read boss by boss before it starts
local readingFor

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

-- Draws the window's texts (frame.texts, from text()) at Options' Text size: each keeps its game
-- font, at its own size times Panel.TextScale(), so a title stays larger than a note.
local function sizeTexts()
	local scale = Panel.TextScale()
	if frame.textScale == scale then return end
	frame.textScale = scale
	for _, sized in ipairs(frame.texts) do
		sized.line:SetFont(sized.file, sized.size * scale, sized.flags)
	end
end

local function text(font, anchor, gap, color)
	local line = frame:CreateFontString(nil, "OVERLAY", font)
	local file, size, flags = line:GetFont()
	frame.texts[#frame.texts + 1] = { line = line, file = file, size = size, flags = flags }
	line:SetTextColor(color[1], color[2], color[3])
	line:SetShadowOffset(0, 0)
	line:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -gap)
	line:SetPoint("RIGHT", frame, "RIGHT", -PADDING, 0)
	line:SetJustifyH("LEFT")
	line:SetWordWrap(true)
	return line
end

local function button(label, width, onClick)
	local made = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	made:SetSize(width, BUTTON_HEIGHT)
	made:SetText(label)
	made:GetFontString():SetFontObject(GameFontNormalSmall)
	made:SetScript("OnClick", onClick)
	return made
end

-- Previous / Next stop: the spellbook's page arrows.
local function arrow(page, onClick)
	local made = CreateFrame("Button", nil, frame)
	made:SetSize(ARROW_SIZE, ARROW_SIZE)
	made:SetNormalTexture("Interface\\Buttons\\UI-SpellbookIcon-" .. page .. "-Up")
	made:SetPushedTexture("Interface\\Buttons\\UI-SpellbookIcon-" .. page .. "-Down")
	made:SetDisabledTexture("Interface\\Buttons\\UI-SpellbookIcon-" .. page .. "-Disabled")
	made:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
	made:SetScript("OnClick", onClick)
	return made
end

-- Makes a frame a page of the quest log: its parchment (in the player's quest text contrast) and
-- border, on the background of the game's collections, which shows SURROUND pixels around it.
-- startMoving, stopMoving: a drag of the surround moves the window. Returns the border.
local function makePage(page, startMoving, stopMoving)
	-- the surround, a level below the page so the page covers its middle
	page:SetFrameLevel(PAGE_LEVEL)
	local surround = CreateFrame("Frame", nil, page)
	surround:SetFrameLevel(PAGE_LEVEL - 1)
	surround:SetPoint("TOPLEFT", -SURROUND, SURROUND)
	surround:SetPoint("BOTTOMRIGHT", SURROUND, -SURROUND)
	surround:EnableMouse(true)
	surround:RegisterForDrag("LeftButton")
	surround:SetScript("OnDragStart", startMoving)
	surround:SetScript("OnDragStop", stopMoving)
	local collections = CreateFrame("Frame", nil, surround, "CollectionsBackgroundTemplate")
	collections:ClearAllPoints()
	collections:SetAllPoints()
	local parchment = page:CreateTexture(nil, "BACKGROUND")
	parchment:SetAtlas(QuestTextContrast and QuestTextContrast.GetDefaultDetailsBackgroundAtlas() or PARCHMENT)
	parchment:SetAllPoints()
	return CreateFrame("Frame", nil, page, "QuestLogBorderFrameTemplate")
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

-- The dungeon list, on the window's right side: a page as the window's, its title, the My level box
-- and its rows in a scroll frame. Hidden until the arrow by the gear opens it.
local function buildList(startMoving, stopMoving)
	local list = CreateFrame("Frame", nil, frame)
	list:SetSize(LIST_WIDTH, LIST_HEIGHT)
	list:SetPoint("TOPLEFT", frame, "TOPRIGHT", SURROUND, 0)
	list:EnableMouse(true)
	makePage(list, startMoving, stopMoving)
	local ink, titleInk = GetMaterialTextColors("Parchment")
	list.ink, list.titleInk = ink, titleInk
	local title = list:CreateFontString(nil, "OVERLAY", "GameFontBlack")
	title:SetTextColor(titleInk[1], titleInk[2], titleInk[3])
	title:SetShadowOffset(0, 0)
	title:SetPoint("TOPLEFT", PADDING, -PADDING)
	title:SetText("Dungeons")
	-- My level: only the dungeons of your level; kept in the settings
	list.MyLevel = CreateFrame("CheckButton", nil, list, "UICheckButtonTemplate")
	list.MyLevel:SetSize(MY_LEVEL_SIZE, MY_LEVEL_SIZE)
	list.MyLevel:SetPoint("TOPLEFT", title, "BOTTOMLEFT", -4, -4)
	list.MyLevel.Text:SetFontObject(GameFontBlackSmall)
	list.MyLevel.Text:SetTextColor(ink[1], ink[2], ink[3])
	list.MyLevel.Text:SetShadowOffset(0, 0)
	list.MyLevel.Text:SetText("My level")
	list.MyLevel:SetScript("OnClick", function(self)
		addon.settings.myLevelOnly = not addon.settings.myLevelOnly
		self:SetChecked(addon.settings.myLevelOnly)
		Panel.Refresh()
	end)
	local scroll = CreateFrame("ScrollFrame", nil, list, "ScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", list.MyLevel, "BOTTOMLEFT", 4, -4)
	scroll:SetPoint("BOTTOMRIGHT", -PADDING - 14, PADDING)
	list.Rows = CreateFrame("Frame", nil, scroll)
	list.Rows:SetSize(LIST_WIDTH - 2 * PADDING - 14, 1)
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

local function build()
	frame = CreateFrame("Frame", "DungeonsDirectionsPanel", UIParent)
	frame:SetWidth(WIDTH)
	frame.texts = {} -- the texts Options' Text size sizes
	frame.textScale = 1
	frame:SetFrameStrata("MEDIUM")
	frame:SetClampedToScreen(true)
	frame:SetClampRectInsets(-SURROUND, SURROUND, SURROUND, -SURROUND) -- the surround stays on screen too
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
	local border = makePage(frame, startMoving, stopMoving)
	placeSaved()
	frame:HookScript("OnHide", function()
		if previewing then stopPreviewing() end
	end)

	local ink, titleInk = GetMaterialTextColors("Parchment")
	frame.titleInk = titleInk
	local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
	close:SetFrameLevel(border:GetFrameLevel() + 1) -- the border sits at a fixed high level
	close:SetPoint("TOPRIGHT", 2, 3)
	frame.Options = CreateFrame("Button", nil, frame)
	frame.Options:SetSize(OPTIONS_SIZE, OPTIONS_SIZE)
	frame.Options:SetFrameLevel(border:GetFrameLevel() + 1)
	frame.Options:SetPoint("RIGHT", close, "LEFT", -4, 0) -- a gap from the close button
	frame.Options:SetNormalAtlas("optionsicon-brown")
	frame.Options:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
	frame.Options:SetScript("OnClick", Panel.OpenOptions)
	frame.Options:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(OPTIONS or "Options")
		GameTooltip:Show()
	end)
	frame.Options:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- the dungeon list and its arrow, left of the gear
	frame.List = buildList(startMoving, stopMoving)
	frame.ListToggle = CreateFrame("Button", nil, frame)
	frame.ListToggle:SetSize(OPTIONS_SIZE, OPTIONS_SIZE)
	frame.ListToggle:SetFrameLevel(border:GetFrameLevel() + 1)
	frame.ListToggle:SetPoint("RIGHT", frame.Options, "LEFT", -2, 0)
	frame.ListToggle:SetNormalAtlas(LIST_CLOSED)
	frame.ListToggle:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
	frame.ListToggle:SetScript("OnClick", Panel.ToggleList)
	frame.ListToggle:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Dungeons")
		GameTooltip:AddLine("Every dungeon with a route, by level.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	frame.ListToggle:SetScript("OnLeave", function() GameTooltip:Hide() end)

	frame.Title = text("GameFontBlack", frame, 0, titleInk)
	frame.Title:ClearAllPoints()
	frame.Title:SetPoint("TOPLEFT", PADDING, -PADDING)
	frame.Title:SetJustifyH("LEFT")
	frame.Title:SetWordWrap(false)
	-- The step count, right after the dungeon name, as large and dark as it.
	frame.Count = text("GameFontBlack", frame, 0, titleInk)
	frame.Count:ClearAllPoints()
	frame.Count:SetPoint("LEFT", frame.Title, "RIGHT", COUNT_GAP, 0)
	-- The room for the name and the count, left of the gear.
	frame.titleRoom = WIDTH - PADDING - (close:GetWidth() - 2) - 4 - 2 * OPTIONS_SIZE - 2 - COUNT_GAP

	frame.Stop = text("QuestTitleFont", frame.Title, 8, titleInk) -- coloured by the stop's kind
	frame.Divider = frame:CreateTexture(nil, "ARTWORK")
	frame.Divider:SetAtlas("Options_HorizontalDivider", true)
	frame.Divider:SetVertexColor(titleInk[1], titleInk[2], titleInk[3])
	frame.Divider:SetPoint("TOPLEFT", frame.Stop, "BOTTOMLEFT", 0, -3)
	frame.Divider:SetPoint("RIGHT", frame, "RIGHT", -PADDING, 0)
	frame.Room = text("GameFontBlackSmall", frame.Divider, 4, MUTED_INK)
	frame.Sketch = addon.Sketch.Create(frame, WIDTH - 2 * PADDING)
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
	frame.Tip = text("GameFontBlackMedium", frame.Sketch, 8, titleInk) -- the boss fight's first point
	frame.Lines = text("QuestFont", frame.Sketch, 8, ink)
	frame.Lines:SetSpacing(3)
	frame.Note = text("GameFontBlackSmall", frame.Lines, 8, MUTED_INK)

	frame.Previous = arrow("PrevPage", function() Panel.Move(-1) end)
	frame.Previous:SetPoint("BOTTOMLEFT", PADDING - 4, PADDING - 4)
	frame.Next = arrow("NextPage", function() Panel.Move(1) end)
	frame.Next:SetPoint("BOTTOMRIGHT", -PADDING + 4, PADDING - 4)
	frame.Map = button("Map", 80, function() addon.Guide.OpenMap() end)
	frame.Map:SetPoint("CENTER", frame, "BOTTOM", 0, PADDING - 4 + ARROW_SIZE / 2)
	frame.PreviousTurn = button("Previous turn", 88, function() Panel.Turn(-1) end)
	frame.PreviousTurn:SetPoint("BOTTOMLEFT", PADDING, PADDING + ARROW_SIZE)
	frame.NextTurn = button("Next turn", 88, function() Panel.Turn(1) end)
	frame.NextTurn:SetPoint("BOTTOMRIGHT", -PADDING, PADDING + ARROW_SIZE)
	frame.NextBoss = button("Next boss", 88, function() Panel.ReadNextBoss() end)
	frame.NextBoss:SetPoint("BOTTOM", 0, PADDING + ARROW_SIZE)
	-- greyed out when the route has no tips for the boss: the tooltip says so
	frame.NextBoss:SetMotionScriptsWhileDisabled(true)
	frame.NextBoss:SetScript("OnEnter", function(self)
		if self:IsEnabled() or not self.bossName then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(self.bossName, 1, 1, 1)
		GameTooltip:AddLine(NO_TIPS, nil, nil, nil, true)
		GameTooltip:Show()
	end)
	frame.NextBoss:SetScript("OnLeave", function() GameTooltip:Hide() end)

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

function Panel.Refresh()
	if not frame or not frame:IsShown() then return end
	local step
	if previewing then step = addon.Guide.DescribePreview() else step = addon.Guide.Describe() end
	if not step then
		frame:Hide()
		return
	end
	sizeTexts()
	frame.Title:SetText(step.dungeon)
	frame.Count:SetText(step.preview and "Preview" or (step.step .. "/" .. step.steps))
	-- The name keeps its own width, so the count follows it; a long name is cut to leave the count room.
	frame.Title:SetWidth(0)
	local nameRoom = frame.titleRoom - frame.Count:GetStringWidth() - COUNT_GAP
	frame.Title:SetWidth(math.min(frame.Title:GetStringWidth(), nameRoom))
	local stopText = step.stop
	if KIND_LABELS[step.kind] then stopText = stopText .. " (" .. KIND_LABELS[step.kind] .. ")" end
	if step.done then stopText = stopText .. " - done" end
	frame.Stop:SetText(stopText)
	-- the stop in its kind's colour, as on the drawing
	local color = (step.done and WALKED_INK) or addon.Sketch.KIND_COLORS[step.kind] or frame.titleInk
	frame.Stop:SetTextColor(color[1], color[2], color[3])
	frame.Room:SetText(step.room and ("You are in " .. step.room) or "")
	-- the drawing of the way, between the room and the lines; the lines move up when there is none
	frame.Sketch:SetShown(step.shape ~= nil)
	local estimate
	-- the guess counts only in the dungeon you are in, not in one picked in the list
	if step.preview then
		estimate = previewEstimate(step)
	elseif step.shape and not addon.Guide.Reading() then
		estimate = addon.Progress.Estimate()
	end
	if step.shape then
		addon.Sketch.Draw(frame.Sketch, step.shape, step.kind, estimate)
		addon.Sketch.Mark(frame.Sketch, step.shape, estimate)
	end
	local above = step.shape and frame.Sketch or frame.Room
	-- at the boss: what to do in the fight in place of the turns, its first point larger
	local tips = addon.BossTips.For(step, estimate)
	-- Next boss: what to do in the next boss fight on the way, read ahead (not over the tips shown)
	local nextBoss = not step.preview and not tips and addon.Guide.NextBoss()
	local nextTips = nextBoss and addon.BossTips.Of(nextBoss.encounters, nextBoss.note)
	if readingFor ~= step.dungeon then readingFor = nil end
	if readingFor and nextBoss then
		tips = { nextBoss.name }
		for _, point in ipairs(nextTips or { NO_TIPS }) do tips[#tips + 1] = point end
	end
	frame.Tip:SetShown(tips ~= nil)
	frame.Tip:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -8)
	frame.Tip:SetText(tips and tips[1] or "")
	frame.Lines:SetPoint("TOPLEFT", tips and frame.Tip or above, "BOTTOMLEFT", 0, -8)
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
	local note = not tips and step.note -- the tips are the note
	frame.Note:SetText(note or "")
	-- the preview shows the buttons, but they don't act on its sample step
	local acting = not step.preview
	frame.Previous:SetEnabled(acting and step.step > 1)
	frame.Next:SetEnabled(acting and step.step < step.steps)
	frame.Map:SetShown(addon.Guide.RouteMap().ToggleWindow ~= nil) -- the map is Forever Dungeon Routes'
	frame.Map:SetEnabled(acting)
	frame.Options:SetShown(acting)
	-- the dungeon list: not with the preview
	frame.ListToggle:SetShown(acting)
	if not acting then frame.List:Hide() end
	frame.ListToggle:SetNormalAtlas(frame.List:IsShown() and LIST_OPEN or LIST_CLOSED)
	if frame.List:IsShown() then fillList(addon.Guide.CurrentKey()) end
	local guessing = estimate ~= nil
	frame.PreviousTurn:SetShown(guessing)
	frame.NextTurn:SetShown(guessing)
	frame.PreviousTurn:SetEnabled(acting)
	frame.NextTurn:SetEnabled(acting)
	frame.Sketch:EnableMouse(guessing and acting)
	frame.NextBoss:SetShown(nextBoss ~= nil and nextBoss ~= false)
	frame.NextBoss:SetEnabled(nextTips ~= nil or readingFor ~= nil) -- Turns always takes you back
	frame.NextBoss.bossName = nextBoss and nextBoss.name
	frame.NextBoss:SetText(readingFor and "Turns" or "Next boss")
	local buttonRow = guessing or frame.NextBoss:IsShown()

	local height = PADDING + frame.Title:GetStringHeight() + 8 + frame.Stop:GetStringHeight()
		+ 3 + frame.Divider:GetHeight() + 4 + frame.Room:GetStringHeight()
		+ (step.shape and (8 + frame.Sketch:GetHeight()) or 0)
		+ (tips and (8 + frame.Tip:GetStringHeight()) or 0)
		+ ((not tips or #tips > 1) and (8 + frame.Lines:GetStringHeight()) or 0)
		+ (note and (8 + frame.Note:GetStringHeight()) or 0) + 8 + ARROW_SIZE + PADDING - 4
		+ (buttonRow and (BUTTON_HEIGHT + BUTTON_GAP) or 0)
	frame:SetHeight(height)
end

-- Next turn (direction 1) or Previous turn (-1): the guess to the next or previous line of the way.
function Panel.Turn(direction)
	local step = addon.Guide.Describe()
	local starts = step and step.shape and addon.Progress.Estimate()
		and addon.Directions.LineStarts(step.lineYards, step.shape.length)
	if not starts then return end
	addon.Progress.Nudge(starts, direction)
	Panel.Refresh()
end

-- Next boss: the next boss fight on the way in place of the turns, or the turns again.
function Panel.ReadNextBoss()
	local step = addon.Guide.Describe()
	if not step then return end
	readingFor = not readingFor and step.dungeon or nil
	Panel.Refresh()
end

-- The arrow by the gear: the dungeon list opens or closes.
function Panel.ToggleList()
	frame.List:SetShown(not frame.List:IsShown())
	Panel.Refresh()
end

-- A dungeon picked in the list: the window reads its route from its first stop, turns first.
function Panel.PickDungeon(key)
	addon.Guide.Pick(key)
	readingFor = nil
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

-- Opens the panel; false when there is no dungeon route to show.
function Panel.Show()
	if not addon.Guide.Describe() then return false end
	if not frame then build() end
	frame:Show()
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
	-- elsewhere (another addon, a tool) starts no preview
	local settingsPanel = SettingsPanel
	if not (settingsPanel and settingsPanel:IsShown()) then return end
	if not addon.Guide.DescribePreview() then return end
	if not frame then build() end
	if not previewing then shownBeforePreview = frame:IsShown() end
	previewing = true
	frame:SetFrameStrata("DIALOG")
	frame:ClearAllPoints()
	frame:SetPoint("TOPRIGHT", settingsPanel, "TOPLEFT", -PREVIEW_GAP - SURROUND, 0)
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
