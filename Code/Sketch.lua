local _, addon = ...

-- The drawing of the step in the panel: the way to the stop seen from above, up the way you face at
-- the step's start (Directions.LegShape). It is a map, not a line on the floor: it stays put while you
-- walk. "You" is a teal arrow at the start, the stop a skull (a boss) or a square in its kind's colour.

local Sketch = {}
addon.Sketch = Sketch

local HEIGHT = 140
local MARGIN = 12      -- room for the marks at the edges
local THICKNESS = 2
local ARROW = 6        -- half the width of "you"
local ARROW_THICKNESS = 3
local TEAL = { 0.36, 0.88, 0.78 } -- the teal of our addon icons
local PINK = { 0.96, 0.65, 0.73 } -- the pastel pink of our addon icons: the guess
Sketch.GUESS_COLOR = PINK
local MARK_SIZE = 14
local SKULL = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8"
local SPAN_THICKNESS = 5 -- where you probably are (Progress.lua): the route drawn thicker there
local SPAN_ALPHA = 0.5
local DOT_SIZE = 5
local RING_RADIUS = 6
local RING_PIECES = 16
local RING_THICKNESS = 1.5
local ROUND_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

function Sketch.Create(parent, width)
	local canvas = CreateFrame("Frame", nil, parent)
	canvas:SetSize(width, HEIGHT)
	canvas.lines = {}
	canvas.mark = canvas:CreateTexture(nil, "OVERLAY")
	canvas.mark:SetSize(MARK_SIZE, MARK_SIZE)
	canvas.spanLines = {}
	canvas.ringLines = {}
	canvas.guess = canvas:CreateTexture(nil, "OVERLAY")
	canvas.guess:SetSize(DOT_SIZE, DOT_SIZE)
	local round = canvas:CreateMaskTexture()
	round:SetTexture(ROUND_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	round:SetAllPoints(canvas.guess)
	canvas.guess:AddMaskTexture(round)
	return canvas
end

-- Lines are kept and used again for the next step: the first unused one, made when there is none.
-- A line of the route sits below the marks drawn on it (layer OVERLAY).
local function line(canvas, used, color, pool, thickness, layer, alpha)
	pool = pool or canvas.lines
	local made = pool[used]
	if not made then
		made = canvas:CreateLine(nil, "ARTWORK")
		pool[used] = made
	end
	made:SetDrawLayer(layer or "ARTWORK")
	made:SetThickness(thickness or THICKNESS)
	made:SetColorTexture(color[1], color[2], color[3], alpha or 1)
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
	-- "you": an arrow pointing up at the start, a shaft under an open head
	local startX, startY = place({ x = 0, y = 0 })
	local arrow = {
		{ 0, -ARROW * 1.5, 0, ARROW },
		{ -ARROW, 0, 0, ARROW },
		{ ARROW, 0, 0, ARROW },
	}
	for _, piece in ipairs(arrow) do
		used = used + 1
		local drawn = line(canvas, used, TEAL, nil, ARROW_THICKNESS, "OVERLAY")
		drawn:SetStartPoint("BOTTOMLEFT", canvas, startX + piece[1], startY + piece[2])
		drawn:SetEndPoint("BOTTOMLEFT", canvas, startX + piece[3], startY + piece[4])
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
-- thicker from low to high yards along the step, a dot in a circle at the best guess.
function Sketch.Mark(canvas, shape, estimate)
	local used, ringUsed = 0, 0
	local shown = estimate ~= nil and canvas.place ~= nil
	if shown then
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
				local drawn = line(canvas, used, PINK, canvas.spanLines, SPAN_THICKNESS, "ARTWORK", SPAN_ALPHA)
				drawn:SetStartPoint("BOTTOMLEFT", canvas, at(from, to, first))
				drawn:SetEndPoint("BOTTOMLEFT", canvas, at(from, to, last))
			end
		end
		canvas.guess:SetColorTexture(PINK[1], PINK[2], PINK[3], 1)
		canvas.guess:ClearAllPoints()
		local alongX, alongY = addon.Directions.PointAt(shape, estimate.yards)
		local guessX, guessY = canvas.place({ x = alongX, y = alongY })
		canvas.guess:SetPoint("CENTER", canvas, "BOTTOMLEFT", guessX, guessY)
		for piece = 1, RING_PIECES do
			local from, to = (piece - 1) / RING_PIECES * 2 * math.pi, piece / RING_PIECES * 2 * math.pi
			ringUsed = ringUsed + 1
			local drawn = line(canvas, ringUsed, PINK, canvas.ringLines, RING_THICKNESS, "OVERLAY")
			drawn:SetStartPoint("BOTTOMLEFT", canvas, guessX + RING_RADIUS * math.cos(from),
				guessY + RING_RADIUS * math.sin(from))
			drawn:SetEndPoint("BOTTOMLEFT", canvas, guessX + RING_RADIUS * math.cos(to), guessY + RING_RADIUS * math.sin(to))
		end
	end
	canvas.guess:SetShown(shown)
	for i = used + 1, #canvas.spanLines do canvas.spanLines[i]:Hide() end
	for i = ringUsed + 1, #canvas.ringLines do canvas.ringLines[i]:Hide() end
end
