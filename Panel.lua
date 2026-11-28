local _, addon = ...

-- The small window with the step to walk: dungeon and step count, the stop, the numbered lines of the
-- way there, the stop's note, and Previous / Next / Map. Drag to move; the place is kept.

local Panel = {}
addon.Panel = Panel

local WIDTH, PADDING, BUTTON_HEIGHT = 300, 12, 22
local KIND_LABELS = { optional = "Optional", rare = "Rare" }

local frame

local function savePosition()
	local point, _, relativePoint, x, y = frame:GetPoint(1)
	local position = addon.settings.position
	position.point, position.relativePoint, position.x, position.y = point, relativePoint, x, y
end

local function text(font, anchor, gap)
	local line = frame:CreateFontString(nil, "OVERLAY", font)
	line:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -gap)
	line:SetPoint("RIGHT", frame, "RIGHT", -PADDING, 0)
	line:SetJustifyH("LEFT")
	line:SetWordWrap(true)
	return line
end

local function button(label, onClick)
	local made = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	made:SetSize(80, BUTTON_HEIGHT)
	made:SetText(label)
	made:SetScript("OnClick", onClick)
	return made
end

local function build()
	frame = CreateFrame("Frame", "RouteDirectionsPanel", UIParent, "TooltipBackdropTemplate")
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

	local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", 2, 2)

	frame.Title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	frame.Title:SetPoint("TOPLEFT", PADDING, -PADDING)
	frame.Title:SetPoint("RIGHT", close, "LEFT", -48, 0)
	frame.Title:SetJustifyH("LEFT")
	frame.Title:SetWordWrap(false)
	frame.Count = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	frame.Count:SetPoint("RIGHT", close, "LEFT", -2, 0)
	frame.Count:SetPoint("TOP", frame.Title, "TOP", 0, 0)

	frame.Stop = text("GameFontHighlightLarge", frame.Title, 8)
	frame.Room = text("GameFontDisableSmall", frame.Stop, 2)
	frame.Lines = text("GameFontHighlight", frame.Room, 8)
	frame.Lines:SetSpacing(3)
	frame.Note = text("GameFontNormalSmall", frame.Lines, 8)
	frame.Note:SetTextColor(0.75, 0.75, 0.75)

	frame.Previous = button("Previous", function() Panel.Move(-1) end)
	frame.Previous:SetPoint("BOTTOMLEFT", PADDING, PADDING)
	frame.Map = button("Map", function() addon.Guide.OpenMap() end)
	frame.Map:SetPoint("BOTTOM", 0, PADDING)
	frame.Next = button("Next", function() Panel.Move(1) end)
	frame.Next:SetPoint("BOTTOMRIGHT", -PADDING, PADDING)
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
	frame.Room:SetText(step.room and ("You are in " .. step.room) or "")
	local numbered = {}
	for index, line in ipairs(step.lines) do
		numbered[index] = index .. ". " .. line
	end
	frame.Lines:SetText(table.concat(numbered, "\n"))
	frame.Note:SetText(step.note or "")
	frame.Previous:SetEnabled(step.step > 1)
	frame.Next:SetEnabled(step.step < step.steps)

	local height = PADDING + frame.Title:GetStringHeight() + 8 + frame.Stop:GetStringHeight() + 2
		+ frame.Room:GetStringHeight() + 8 + frame.Lines:GetStringHeight()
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
	return true
end

function Panel.Toggle()
	if frame and frame:IsShown() then
		frame:Hide()
		return true
	end
	return Panel.Show()
end
