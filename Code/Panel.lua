local _, addon = ...

-- The small window with the step to walk: dungeon and step count, the stop, a drawing of the way
-- (Sketch.lua), the numbered lines of the way there, the stop's note, and Previous / Next / Map. Drag
-- to move; the place is kept. Drawn in the route map's window style (its StyleBox, ThemeText and
-- StyleButton), which also restyles it when the player picks another style there.

local Panel = {}
addon.Panel = Panel

local WIDTH, PADDING, BUTTON_HEIGHT = 300, 12, 20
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
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		savePosition()
	end)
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
	frame.Lines = text("GameFontHighlight", frame.Sketch, 8, "text")
	frame.Lines:SetSpacing(3)
	frame.Note = text("GameFontHighlightSmall", frame.Lines, 8, "muted")

	frame.Previous = button("Previous", 80, function() Panel.Move(-1) end)
	frame.Previous:SetPoint("BOTTOMLEFT", PADDING, PADDING)
	frame.Map = button("Map", 80, function() addon.Guide.OpenMap() end)
	frame.Map:SetPoint("BOTTOM", 0, PADDING)
	frame.Next = button("Next", 80, function() Panel.Move(1) end)
	frame.Next:SetPoint("BOTTOMRIGHT", -PADDING, PADDING)
end

-- The line of the step you are probably on (estimate from Progress.lua), with the yards left on it.
-- The lines' yards come from the route's corners, a little shorter than the route itself: they are
-- stretched to its length.
local function currentLine(step, estimate)
	local total = 0
	for _, yards in ipairs(step.lineYards) do total = total + yards end
	if total == 0 then return nil end
	local stretch, walked = step.shape.length / total, 0
	for index, yards in ipairs(step.lineYards) do
		walked = walked + yards * stretch
		if yards > 0 and walked >= estimate.yards then return index, walked - estimate.yards end
	end
	return nil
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
		addon.Sketch.Draw(frame.Sketch, step.shape, theme, step.kind)
		addon.Sketch.Mark(frame.Sketch, step.shape, estimate, theme)
	end
	frame.Lines:SetPoint("TOPLEFT", step.shape and frame.Sketch or frame.Room, "BOTTOMLEFT", 0, -8)
	local current, yardsLeft
	if estimate and estimate.tight then current, yardsLeft = currentLine(step, estimate) end
	local numbered = {}
	for index, line in ipairs(step.lines) do
		numbered[index] = index .. ". " .. line
		if index == current then
			-- the line you are probably on, in the title colour, with the yards left on it
			local title = theme.title or { 1, 1, 1 }
			numbered[index] = ("|cff%02x%02x%02x%s, %d yd left|r"):format(title[1] * 255, title[2] * 255, title[3] * 255,
				numbered[index], math.max(5, math.floor(yardsLeft / 5 + 0.5) * 5))
		end
	end
	frame.Lines:SetText(table.concat(numbered, "\n"))
	frame.Note:SetText(step.note or "")
	frame.Previous:SetEnabled(step.step > 1)
	frame.Next:SetEnabled(step.step < step.steps)

	local height = PADDING + frame.Title:GetStringHeight() + 8 + frame.Stop:GetStringHeight() + 2
		+ frame.Room:GetStringHeight() + (step.shape and (8 + frame.Sketch:GetHeight()) or 0)
		+ 8 + frame.Lines:GetStringHeight()
		+ (step.note and (8 + frame.Note:GetStringHeight()) or 0) + 12 + BUTTON_HEIGHT + PADDING
	frame:SetHeight(height)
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
