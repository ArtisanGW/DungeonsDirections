local _, addon = ...

-- The small window with the step to walk: dungeon and step count, the stop, a drawing of the way
-- (Sketch.lua), the numbered lines of the way there (at a boss: what to do in its fight, BossTips.lua),
-- the stop's note, and Previous / Next / Map. With
-- "Guess where you are" on, also Turn back / Next turn, and a click on the drawing sets the guess
-- there. Drag to move (on the drawing too); the place is kept. Drawn as a page of the game's quest
-- log: its parchment (in the player's quest text contrast), border, close button and ink colours.

local Panel = {}
addon.Panel = Panel

local WIDTH, PADDING, BUTTON_HEIGHT, BUTTON_GAP, ARROW_SIZE = 300, 14, 20, 4, 28
local CLICK_MOVE_PIXELS = 4 -- a press that moves farther is a drag of the window, not a click
local KIND_LABELS = { optional = "Optional", rare = "Rare" }
local MUTED_INK = { 0.38, 0.32, 0.24 }
local WALKED_INK = { 0.45, 0.40, 0.33 }
local PARCHMENT = "QuestDetailsBackgrounds"

local frame

local function savePosition()
	local point, _, relativePoint, x, y = frame:GetPoint(1)
	local position = addon.settings.position
	position.point, position.relativePoint, position.x, position.y = point, relativePoint, x, y
end

local function text(font, anchor, gap, color)
	local line = frame:CreateFontString(nil, "OVERLAY", font)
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

local function build()
	frame = CreateFrame("Frame", "DungeonDirectionsPanel", UIParent)
	local parchment = frame:CreateTexture(nil, "BACKGROUND")
	parchment:SetAtlas(QuestTextContrast and QuestTextContrast.GetDefaultDetailsBackgroundAtlas() or PARCHMENT)
	parchment:SetAllPoints()
	local border = CreateFrame("Frame", nil, frame, "QuestLogBorderFrameTemplate")
	frame:SetWidth(WIDTH)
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
	local position = addon.settings.position
	if position.point then
		frame:SetPoint(position.point, UIParent, position.relativePoint or position.point, position.x or 0, position.y or 0)
	else
		-- left of the middle: the route map's window and small map sit on the right
		frame:SetPoint("LEFT", UIParent, "LEFT", 40, 60)
	end

	local ink, titleInk = GetMaterialTextColors("Parchment")
	frame.titleInk = titleInk
	local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
	close:SetFrameLevel(border:GetFrameLevel() + 1) -- the border sits at a fixed high level
	close:SetPoint("TOPRIGHT", 2, 3)

	frame.Title = text("GameFontBlack", frame, 0, titleInk)
	frame.Title:ClearAllPoints()
	frame.Title:SetPoint("TOPLEFT", PADDING, -PADDING)
	frame.Title:SetPoint("RIGHT", close, "LEFT", -48, 0)
	frame.Title:SetJustifyH("LEFT")
	frame.Title:SetWordWrap(false)
	frame.Count = text("GameFontBlackSmall", frame, 0, MUTED_INK)
	frame.Count:ClearAllPoints()
	frame.Count:SetPoint("RIGHT", close, "LEFT", -2, 0)
	frame.Count:SetPoint("TOP", frame.Title, "TOP", 0, 0)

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
	frame.TurnBack = button("Turn back", 80, function() Panel.Turn(-1) end)
	frame.TurnBack:SetPoint("BOTTOMLEFT", PADDING, PADDING + ARROW_SIZE)
	frame.NextTurn = button("Next turn", 80, function() Panel.Turn(1) end)
	frame.NextTurn:SetPoint("BOTTOMRIGHT", -PADDING, PADDING + ARROW_SIZE)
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

function Panel.Refresh()
	if not frame or not frame:IsShown() then return end
	local step = addon.Guide.Describe()
	if not step then
		frame:Hide()
		return
	end
	frame.Title:SetText(step.dungeon)
	frame.Count:SetText(step.step .. "/" .. step.steps)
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
	local estimate = step.shape and addon.Progress.Estimate()
	if step.shape then
		addon.Sketch.Draw(frame.Sketch, step.shape, step.kind, estimate)
		addon.Sketch.Mark(frame.Sketch, step.shape, estimate)
	end
	local above = step.shape and frame.Sketch or frame.Room
	-- at the boss: what to do in the fight in place of the turns, its first point larger
	local tips = addon.BossTips.For(step, estimate)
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
	frame.Previous:SetEnabled(step.step > 1)
	frame.Next:SetEnabled(step.step < step.steps)
	frame.Map:SetShown(addon.Guide.RouteMap().ToggleWindow ~= nil) -- the map is Forever Dungeon Routes'
	local guessing = estimate ~= nil
	frame.TurnBack:SetShown(guessing)
	frame.NextTurn:SetShown(guessing)
	frame.Sketch:EnableMouse(guessing)

	local height = PADDING + frame.Title:GetStringHeight() + 8 + frame.Stop:GetStringHeight()
		+ 3 + frame.Divider:GetHeight() + 4 + frame.Room:GetStringHeight() + (step.shape and (8 + frame.Sketch:GetHeight()) or 0)
		+ (tips and (8 + frame.Tip:GetStringHeight()) or 0)
		+ ((not tips or #tips > 1) and (8 + frame.Lines:GetStringHeight()) or 0)
		+ (note and (8 + frame.Note:GetStringHeight()) or 0) + 8 + ARROW_SIZE + PADDING - 4
		+ (guessing and (BUTTON_HEIGHT + BUTTON_GAP) or 0)
	frame:SetHeight(height)
end

-- Next turn (direction 1) or Turn back (-1): the guess to the next or previous line of the way.
function Panel.Turn(direction)
	local step = addon.Guide.Describe()
	local starts = step and step.shape and addon.Progress.Estimate()
		and addon.Directions.LineStarts(step.lineYards, step.shape.length)
	if not starts then return end
	addon.Progress.Nudge(starts, direction)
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

function Panel.Toggle()
	if frame and frame:IsShown() then
		frame:Hide()
		return true
	end
	return Panel.Show()
end
