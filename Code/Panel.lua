local _, addon = ...

-- The small window with the step to walk: dungeon and step count, the stop, a drawing of the way
-- (Sketch.lua), the numbered lines of the way there (at a boss: what to do in its fight, BossTips.lua),
-- the stop's note, and Previous / Next / Map. With
-- "Guess where you are" on, also Turn back / Next turn, and a click on the drawing sets the guess
-- there. Drag to move (on the drawing too); the place is kept. Drawn in the route map's window style
-- (its StyleBox, ThemeText and StyleButton), which also restyles it when the player picks another
-- style there.

local Panel = {}
addon.Panel = Panel

local WIDTH, PADDING, BUTTON_HEIGHT, BUTTON_GAP = 300, 12, 20, 4
local CLICK_MOVE_PIXELS = 4 -- a press that moves farther is a drag of the window, not a click
local KIND_LABELS = { optional = "Optional", rare = "Rare" }

local frame

local function savePosition()
	local point, _, relativePoint, x, y = frame:GetPoint(1)
	local position = addon.settings.position
	position.point, position.relativePoint, position.x, position.y = point, relativePoint, x, y
end

local function routeMap()
	return addon.Guide.RouteMap()
end

local function text(font, anchor, gap, role)
	local line = frame:CreateFontString(nil, "OVERLAY", font)
	routeMap().ThemeText(line, role)
	line:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -gap)
	line:SetPoint("RIGHT", frame, "RIGHT", -PADDING, 0)
	line:SetJustifyH("LEFT")
	line:SetWordWrap(true)
	return line
end

-- A button as the route map makes them: the game's template in the window style, small fonts.
local function button(label, width, onClick, icon)
	local made = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	made:SetSize(width, BUTTON_HEIGHT)
	made:SetText(label)
	made:GetFontString():SetFontObject(GameFontNormalSmall)
	routeMap().StyleButton(made, { icon = icon, size = math.floor(width * 0.74 + 0.5), small = true })
	made:SetScript("OnClick", onClick)
	return made
end

local function build()
	frame = CreateFrame("Frame", "ForeverDungeonRoutesCompanionPanel", UIParent, "BackdropTemplate")
	routeMap().StyleBox(frame, 0.85, "small")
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

	local close = button("X", 20, function() frame:Hide() end, "close")
	close:SetPoint("TOPRIGHT", -PADDING + 4, -PADDING + 4)

	frame.Title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	routeMap().ThemeText(frame.Title, "title")
	frame.Title:SetPoint("TOPLEFT", PADDING, -PADDING)
	frame.Title:SetPoint("RIGHT", close, "LEFT", -48, 0)
	frame.Title:SetJustifyH("LEFT")
	frame.Title:SetWordWrap(false)
	frame.Count = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	routeMap().ThemeText(frame.Count, "text")
	frame.Count:SetPoint("RIGHT", close, "LEFT", -6, 0)
	frame.Count:SetPoint("TOP", frame.Title, "TOP", 0, 0)

	frame.Stop = text("GameFontHighlightLarge", frame.Title, 8) -- coloured by the stop's kind
	frame.Room = text("GameFontHighlightSmall", frame.Stop, 2, "accent")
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
	frame.Tip = text("GameFontNormalLarge", frame.Sketch, 8, "title") -- the boss fight's first point
	frame.Lines = text("GameFontHighlight", frame.Sketch, 8, "text")
	frame.Lines:SetSpacing(3)
	frame.Note = text("GameFontHighlightSmall", frame.Lines, 8, "muted")

	frame.Previous = button("Previous", 80, function() Panel.Move(-1) end)
	frame.Previous:SetPoint("BOTTOMLEFT", PADDING, PADDING)
	frame.Map = button("Map", 80, function() addon.Guide.OpenMap() end)
	frame.Map:SetPoint("BOTTOM", 0, PADDING)
	frame.Next = button("Next", 80, function() Panel.Move(1) end)
	frame.Next:SetPoint("BOTTOMRIGHT", -PADDING, PADDING)
	frame.TurnBack = button("Turn back", 80, function() Panel.Turn(-1) end)
	frame.TurnBack:SetPoint("BOTTOMLEFT", PADDING, PADDING + BUTTON_HEIGHT + BUTTON_GAP)
	frame.NextTurn = button("Next turn", 80, function() Panel.Turn(1) end)
	frame.NextTurn:SetPoint("BOTTOMRIGHT", -PADDING, PADDING + BUTTON_HEIGHT + BUTTON_GAP)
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
	-- the stop in its kind's colour, as in the route map's stop list
	local theme = routeMap().Theme()
	local color = (step.done and theme.done) or (theme.kinds and theme.kinds[step.kind]) or theme.text
	if color then frame.Stop:SetTextColor(color[1], color[2], color[3]) end
	frame.Room:SetText(step.room and ("You are in " .. step.room) or "")
	-- the drawing of the way, between the room and the lines; the lines move up when there is none
	frame.Sketch:SetShown(step.shape ~= nil)
	local estimate = step.shape and addon.Progress.Estimate()
	if step.shape then
		addon.Sketch.Draw(frame.Sketch, step.shape, theme, step.kind, estimate)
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
	local walkedColor = theme.done or theme.muted or { 0.5, 0.5, 0.5 }
	local numbered = {}
	for index, line in ipairs(step.lines) do
		numbered[index] = index .. ". " .. line
		local lineEnd = starts and (starts[index + 1] or step.shape.length)
		if index == current then
			-- the line you are probably on, in the guess's colour; the yards left on it once the guess is close
			local guessColor = addon.Sketch.GUESS_COLOR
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
		for index = 2, #tips do numbered[#numbered + 1] = "- " .. tips[index] end
	end
	frame.Lines:SetText(table.concat(numbered, "\n"))
	local note = not tips and step.note -- the tips are the note
	frame.Note:SetText(note or "")
	frame.Previous:SetEnabled(step.step > 1)
	frame.Next:SetEnabled(step.step < step.steps)
	local guessing = estimate ~= nil
	frame.TurnBack:SetShown(guessing)
	frame.NextTurn:SetShown(guessing)
	frame.Sketch:EnableMouse(guessing)

	local height = PADDING + frame.Title:GetStringHeight() + 8 + frame.Stop:GetStringHeight() + 2
		+ frame.Room:GetStringHeight() + (step.shape and (8 + frame.Sketch:GetHeight()) or 0)
		+ (tips and (8 + frame.Tip:GetStringHeight()) or 0)
		+ ((not tips or #tips > 1) and (8 + frame.Lines:GetStringHeight()) or 0)
		+ (note and (8 + frame.Note:GetStringHeight()) or 0) + 12 + BUTTON_HEIGHT + PADDING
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
