local _, addon = ...

-- The drawing of the step in the panel: the way to the stop seen from above, up the way you face at
-- the step's start (Directions.LegShape). It is a map, not a line on the floor: it stays put while you
-- walk. "You" is a chevron at the start, the stop a skull (a boss) or a square in its kind's colour.

local Sketch = {}
addon.Sketch = Sketch

local HEIGHT = 140
local MARGIN = 12      -- room for the marks at the edges
local THICKNESS = 2
local CHEVRON = 6      -- half the width of "you"
local MARK_SIZE = 14
local SKULL = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8"
local SPAN_THICKNESS = 5 -- where you probably are (Progress.lua): the route drawn thicker there
local GUESS_SIZE = 7

function Sketch.Create(parent, width)
	local canvas = CreateFrame("Frame", nil, parent)
	canvas:SetSize(width, HEIGHT)
	canvas.lines = {}
	canvas.mark = canvas:CreateTexture(nil, "OVERLAY")
	canvas.mark:SetSize(MARK_SIZE, MARK_SIZE)
	canvas.spanLines = {}
	canvas.guess = canvas:CreateTexture(nil, "OVERLAY")
	canvas.guess:SetSize(GUESS_SIZE, GUESS_SIZE)
	return canvas
end

-- Lines are kept and used again for the next step: the first unused one, made when there is none.
local function line(canvas, used, color, pool, thickness)
	pool, thickness = pool or canvas.lines, thickness or THICKNESS
	local made = pool[used]
	if not made then
		made = canvas:CreateLine(nil, "ARTWORK")
		made:SetThickness(thickness)
		pool[used] = made
	end
	made:SetColorTexture(color[1], color[2], color[3], 1)
	made:Show()
	return made
end

-- Draws shape (from Directions.LegShape) to fit the canvas; theme is the route map's window style.
function Sketch.Draw(canvas, shape, theme, kind)
	local minX, maxX, minY, maxY = 0, 0, 0, 0
	local function widen(point)
		minX, maxX = math.min(minX, point.x), math.max(maxX, point.x)
		minY, maxY = math.min(minY, point.y), math.max(maxY, point.y)
	end
	for _, run in ipairs(shape.runs) do
		for _, point in ipairs(run) do widen(point) end
	end
	widen(shape.stop)
	local width, height = canvas:GetWidth() - 2 * MARGIN, canvas:GetHeight() - 2 * MARGIN
	local spanX, spanY = math.max(maxX - minX, 1), math.max(maxY - minY, 1)
	local scale = math.min(width / spanX, height / spanY)
	-- centred in the canvas
	local offsetX = MARGIN + (width - spanX * scale) / 2 - minX * scale
	local offsetY = MARGIN + (height - spanY * scale) / 2 - minY * scale
	local function place(point)
		return offsetX + point.x * scale, offsetY + point.y * scale
	end
	canvas.place = place

	local routeColor = theme.accent or { 1, 0.82, 0 }
	local used = 0
	for _, run in ipairs(shape.runs) do
		for i = 2, #run do
			used = used + 1
			local drawn = line(canvas, used, routeColor)
			local fromX, fromY = place(run[i - 1])
			local toX, toY = place(run[i])
			drawn:SetStartPoint("BOTTOMLEFT", canvas, fromX, fromY)
			drawn:SetEndPoint("BOTTOMLEFT", canvas, toX, toY)
		end
	end
	-- "you": a chevron pointing up at the start
	local youColor = theme.title or { 1, 1, 1 }
	local startX, startY = place({ x = 0, y = 0 })
	for _, side in ipairs({ -1, 1 }) do
		used = used + 1
		local drawn = line(canvas, used, youColor)
		drawn:SetStartPoint("BOTTOMLEFT", canvas, startX + side * CHEVRON, startY - CHEVRON)
		drawn:SetEndPoint("BOTTOMLEFT", canvas, startX, startY + CHEVRON)
	end
	for i = used + 1, #canvas.lines do canvas.lines[i]:Hide() end

	local mark = canvas.mark
	if kind == "boss" then
		mark:SetTexture(SKULL)
		mark:SetVertexColor(1, 1, 1)
	else
		local color = (theme.kinds and theme.kinds[kind]) or theme.text or { 1, 1, 1 }
		mark:SetColorTexture(color[1], color[2], color[3], 1)
	end
	mark:SetSize(kind == "boss" and MARK_SIZE or MARK_SIZE / 2, kind == "boss" and MARK_SIZE or MARK_SIZE / 2)
	mark:ClearAllPoints()
	mark:SetPoint("CENTER", canvas, "BOTTOMLEFT", place(shape.stop))
end

-- Where you probably are, on the drawing made last (Progress.Estimate; nil: no guess): the route
-- thicker from low to high yards along the step, a dot at the best guess.
function Sketch.Mark(canvas, shape, estimate, theme)
	local used = 0
	local shown = estimate ~= nil and canvas.place ~= nil
	if shown then
		local color = theme.title or { 1, 1, 1 }
		local path = shape.path
		-- the part of each piece of the route between low and high
		local function at(from, to, yards)
			local share = (yards - from.yards) / (to.yards - from.yards)
			return canvas.place({ x = from.x + (to.x - from.x) * share, y = from.y + (to.y - from.y) * share })
		end
		for i = 2, #path do
			local from, to = path[i - 1], path[i]
			local first, last = math.max(from.yards, estimate.low), math.min(to.yards, estimate.high)
			if to.yards > from.yards and first < last then
				used = used + 1
				local drawn = line(canvas, used, color, canvas.spanLines, SPAN_THICKNESS)
				drawn:SetStartPoint("BOTTOMLEFT", canvas, at(from, to, first))
				drawn:SetEndPoint("BOTTOMLEFT", canvas, at(from, to, last))
			end
		end
		canvas.guess:SetColorTexture(color[1], color[2], color[3], 1)
		canvas.guess:ClearAllPoints()
		local guessX, guessY = addon.Directions.PointAt(shape, estimate.yards)
		canvas.guess:SetPoint("CENTER", canvas, "BOTTOMLEFT", canvas.place({ x = guessX, y = guessY }))
	end
	canvas.guess:SetShown(shown)
	for i = used + 1, #canvas.spanLines do canvas.spanLines[i]:Hide() end
end
