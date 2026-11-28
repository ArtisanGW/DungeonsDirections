local _, addon = ...

-- The drawing of the step in the panel: the way to the stop seen from above, up the way you face at
-- the step's start (Directions.LegShape). It is a map, not a line on the floor: it stays put while you
-- walk. The start is a yellow ring, the stop a skull (a boss) or a square in its kind's colour. With
-- "Guess where you are" on (Progress.lua) the walked part fades and the drawing zooms in on the rest
-- of the way, keeping KEEP_BEHIND_YARDS behind the guess in sight in case the guess is wrong.

local Sketch = {}
addon.Sketch = Sketch

local HEIGHT = 140
local MARGIN = 12      -- room for the marks at the edges
local THICKNESS = 2
local START_RADIUS = 5
-- colours of our addon icons
local TEAL = { 0.36, 0.88, 0.78 }   -- the guess
local PINK = { 0.96, 0.65, 0.73 }   -- where you probably are
local YELLOW = { 0.96, 0.85, 0.55 } -- the start
Sketch.GUESS_COLOR = TEAL
local WALKED_ALPHA = 0.25    -- the part of the way behind the guess
local KEEP_BEHIND_YARDS = 40 -- the way behind the guess still in the drawing
local MIN_FIT_YARDS = 30     -- the drawing never zooms in closer than this many yards across
local MARK_SIZE = 14
local SKULL = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8"
local SPAN_THICKNESS = 5 -- where you probably are (Progress.lua): the route drawn thicker there
local SPAN_ALPHA = 0.5
local DOT_SIZE = 5
local RING_RADIUS = 6
local RING_PIECES = 16
local RING_THICKNESS = 1.5
local ROUND_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local CLICK_REACH = 15 -- a click this many pixels from the way still lands on it
local CLICK_TIE = 1    -- two passes of the way this close in pixels to a click are as near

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

-- A point "yards" along the segment from-to (both with yards).
local function along(from, to, yards)
	if to.yards == from.yards then return { x = to.x, y = to.y } end
	local share = (yards - from.yards) / (to.yards - from.yards)
	return { x = from.x + (to.x - from.x) * share, y = from.y + (to.y - from.y) * share }
end

-- What the drawing shows of shape (from Directions.LegShape): the way from "from" yards on, the stop,
-- and the start while it is in sight. estimate (Progress.Estimate, or nil: the whole step) moves
-- "from" to KEEP_BEHIND_YARDS before its low end. Returns minX, maxX, minY, maxY, from.
function Sketch.Fit(shape, estimate)
	local from = estimate and math.max(0, estimate.low - KEEP_BEHIND_YARDS) or 0
	local minX, maxX, minY, maxY = shape.stop.x, shape.stop.x, shape.stop.y, shape.stop.y
	local function widen(point)
		minX, maxX = math.min(minX, point.x), math.max(maxX, point.x)
		minY, maxY = math.min(minY, point.y), math.max(maxY, point.y)
	end
	if from == 0 then widen({ x = 0, y = 0 }) end
	for _, run in ipairs(shape.runs) do
		for i, point in ipairs(run) do
			if point.yards >= from then
				widen(point)
				local before = run[i - 1]
				if before and before.yards < from then widen(along(before, point, from)) end
			end
		end
	end
	return minX, maxX, minY, maxY, from
end

-- Draws a ring of lines from the pool, from line used + 1 on; returns the last line used.
local function ring(canvas, pool, used, centerX, centerY, radius, color, thickness)
	for piece = 1, RING_PIECES do
		local first, last = (piece - 1) / RING_PIECES * 2 * math.pi, piece / RING_PIECES * 2 * math.pi
		used = used + 1
		local drawn = line(canvas, used, color, pool, thickness, "OVERLAY")
		drawn:SetStartPoint("BOTTOMLEFT", canvas, centerX + radius * math.cos(first), centerY + radius * math.sin(first))
		drawn:SetEndPoint("BOTTOMLEFT", canvas, centerX + radius * math.cos(last), centerY + radius * math.sin(last))
	end
	return used
end

-- Draws shape (from Directions.LegShape) to fit the canvas; theme is the route map's window style,
-- estimate the guess (Progress.Estimate, nil: none).
function Sketch.Draw(canvas, shape, theme, kind, estimate)
	local minX, maxX, minY, maxY, from = Sketch.Fit(shape, estimate)
	local width, height = canvas:GetWidth() - 2 * MARGIN, canvas:GetHeight() - 2 * MARGIN
	local spanX, spanY = math.max(maxX - minX, MIN_FIT_YARDS), math.max(maxY - minY, MIN_FIT_YARDS)
	local scale = math.min(width / spanX, height / spanY)
	-- the middle of what is shown in the middle of the canvas
	local offsetX = MARGIN + width / 2 - (minX + maxX) / 2 * scale
	local offsetY = MARGIN + height / 2 - (minY + maxY) / 2 * scale
	local function place(point)
		return offsetX + point.x * scale, offsetY + point.y * scale
	end
	canvas.place = place
	canvas.offsetX, canvas.offsetY, canvas.scale, canvas.from = offsetX, offsetY, scale, from

	local routeColor = theme.accent or { 1, 0.82, 0 }
	local walkedTo = estimate and estimate.low or 0
	local used = 0
	local function draw(first, last, alpha)
		used = used + 1
		local drawn = line(canvas, used, routeColor, nil, nil, nil, alpha)
		local firstX, firstY = place(first)
		local lastX, lastY = place(last)
		drawn:SetStartPoint("BOTTOMLEFT", canvas, firstX, firstY)
		drawn:SetEndPoint("BOTTOMLEFT", canvas, lastX, lastY)
	end
	for _, run in ipairs(shape.runs) do
		for i = 2, #run do
			local before, point = run[i - 1], run[i]
			-- the part out of sight is left out, the walked part faded
			local first = math.max(before.yards, from)
			if point.yards > first then
				local fadedTo = math.min(point.yards, walkedTo)
				if fadedTo > first then draw(along(before, point, first), along(before, point, fadedTo), WALKED_ALPHA) end
				local fullFrom = math.max(first, walkedTo)
				if point.yards > fullFrom then draw(along(before, point, fullFrom), point, 1) end
			end
		end
	end
	if from == 0 then
		local startX, startY = place({ x = 0, y = 0 })
		used = ring(canvas, canvas.lines, used, startX, startY, START_RADIUS, YELLOW, THICKNESS)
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
-- thicker from low to high yards along the step, a dot in a ring at the best guess.
function Sketch.Mark(canvas, shape, estimate)
	local used, ringUsed = 0, 0
	local shown = estimate ~= nil and canvas.place ~= nil
	if shown then
		local path = shape.path
		for i = 2, #path do
			local before, point = path[i - 1], path[i]
			local first, last = math.max(before.yards, estimate.low), math.min(point.yards, estimate.high)
			if point.yards > before.yards and first < last then
				used = used + 1
				local drawn = line(canvas, used, PINK, canvas.spanLines, SPAN_THICKNESS, "ARTWORK", SPAN_ALPHA)
				drawn:SetStartPoint("BOTTOMLEFT", canvas, canvas.place(along(before, point, first)))
				drawn:SetEndPoint("BOTTOMLEFT", canvas, canvas.place(along(before, point, last)))
			end
		end
		canvas.guess:SetColorTexture(TEAL[1], TEAL[2], TEAL[3], 1)
		canvas.guess:ClearAllPoints()
		local alongX, alongY = addon.Directions.PointAt(shape, estimate.yards)
		local guessX, guessY = canvas.place({ x = alongX, y = alongY })
		canvas.guess:SetPoint("CENTER", canvas, "BOTTOMLEFT", guessX, guessY)
		ringUsed = ring(canvas, canvas.ringLines, 0, guessX, guessY, RING_RADIUS, TEAL, RING_THICKNESS)
	end
	canvas.guess:SetShown(shown)
	for i = used + 1, #canvas.spanLines do canvas.spanLines[i]:Hide() end
	for i = ringUsed + 1, #canvas.ringLines do canvas.ringLines[i]:Hide() end
end

-- The yards along the step of a click on the drawing made last, at pixelX, pixelY from its bottom
-- left; nil when the click is not on the way in sight. The spot of the way nearest the click wins; a
-- way walked twice (into a dead end and back) passes it twice: then the pass nearest hintYards (the guess).
function Sketch.YardsAt(canvas, shape, pixelX, pixelY, hintYards)
	if not canvas.scale then return nil end
	local clickX, clickY = (pixelX - canvas.offsetX) / canvas.scale, (pixelY - canvas.offsetY) / canvas.scale
	local best, bestGap
	local path = shape.path
	for i = 2, #path do
		local before, point = path[i - 1], path[i]
		if point.yards > before.yards and point.yards >= canvas.from then
			-- the spot of this piece of the way closest to the click
			local stepX, stepY = point.x - before.x, point.y - before.y
			local lengthSquared = stepX * stepX + stepY * stepY
			local share = 0
			if lengthSquared > 0 then
				share = ((clickX - before.x) * stepX + (clickY - before.y) * stepY) / lengthSquared
				share = math.max(0, math.min(1, share))
			end
			local gapX, gapY = before.x + stepX * share - clickX, before.y + stepY * share - clickY
			local gap = math.sqrt(gapX * gapX + gapY * gapY) * canvas.scale -- in pixels
			local yards = before.yards + (point.yards - before.yards) * share
			if gap <= CLICK_REACH and yards >= canvas.from then
				local nearer = not best or gap < bestGap - CLICK_TIE
				local asNear = best and math.abs(gap - bestGap) <= CLICK_TIE
				if nearer or (asNear and math.abs(yards - hintYards) < math.abs(best - hintYards)) then
					best, bestGap = yards, gap
				end
			end
		end
	end
	return best
end
