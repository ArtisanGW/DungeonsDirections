local _, addon = ...

-- The drawing of the step in the panel: the way to the stop seen from above, up the way you face at
-- the step's start (Directions.LegShape). It is a map, not a line on the floor: it stays put while you
-- walk. Drawn as a pencil sketch on the panel's parchment: the way's corners cut round (SMOOTH_PASSES)
-- and drawn in two strokes, the second wavering a little beside the first, as a hand draws. The start
-- is a ring, the stop the boss icon picked in Options (a skull by default) or a square in its kind's
-- colour; the colours of the way, the start and the guess are picked in Options too. With "Guess where you are" on (Progress.lua) the
-- walked part fades and the drawing zooms in on the rest of the way, keeping KEEP_BEHIND_YARDS behind
-- the guess in sight in case the guess is wrong. The guess's mark is the "You are here icon" picked
-- in Options (HERE_ICONS): a dot, a dot in your class's colour with a ring, a stick figure, a pixel-art adventurer with the
-- head of your race, or your class's icon from the Jiberish Icons addon.

local Sketch = {}
addon.Sketch = Sketch

local HEIGHT = 140
local MARGIN = 12      -- room for the marks at the edges
local THICKNESS = 2
local START_RADIUS = 5
-- the pencil: a second, thinner stroke beside the first, PENCIL_WAVER pixels off at most
local PENCIL_ALPHA, PENCIL_SECOND_ALPHA, PENCIL_SECOND_THICKNESS, PENCIL_WAVER = 0.85, 0.35, 1.2, 0.8
local SMOOTH_TOLERANCE = 1.5 -- yards: wiggles smaller than this become straight strokes
local SMOOTH_PASSES = 3      -- then each pass cuts every corner (Chaikin): 3 passes draw it round
-- Options' colours, as the settings page's swatches keep them ("AARRGGBB"): the way (graphite), the
-- start (ochre) and where you probably are (teal, also the line you are on in the list)
Sketch.COLOR_DEFAULTS = { routeColor = "FF3D3833", startColor = "FF8C590D", guessColor = "FF00615C" }
-- the boss icons Options offers, the first by default: a file or an atlas
Sketch.BOSS_ICONS = {
	{ name = "Boss", atlas = "worldquest-icon-boss" },
	{ name = "Dungeon", atlas = "questlog-questtypeicon-dungeon" },
	{ name = "Skull", file = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8" },
	{ name = "Cross", file = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_7" },
}
-- Options' icon sizes in pixels, the boss icon (bossIconSize) and the "you are here" icon
-- (hereIconSize): the height of the icon on the drawing, the stick figure and the adventurer from
-- their feet to the top of their head.
Sketch.ICON_SIZE = { lowest = 12, highest = 48, step = 2, defaults = { bossIconSize = 24, hereIconSize = 32 } }
-- The "you are here" icons Options offers, the first by default:
--   atlas     the game's dot, in the guess's colour
--   ring      a small dot with a circle around it, drawn in your class's colour
--   figure    a stick figure, drawn in your class's colour
--   adventurer  a pixel-art adventurer in your class's colour, its head the face of your race and sex
--             from the game's character creation (RaceHeadAtlas); the dot when the game has no such face
--   jiberish  your class's icon from a sheet of the Jiberish Icons addon (size: the sheet's pixels),
--             only with "Jiberish class icons" on and that addon loaded: the dot otherwise
Sketch.HERE_ICONS = {
	{ name = "Dot", atlas = "WhiteDotCircle-RaidBlips" }, -- a dot in a ring, as party members on the map
	{ name = "Class color dot", ring = true },
	{ name = "Stick figure", figure = true },
	{ name = "Adventurer", adventurer = true },
	{ name = "Fabled", jiberish = "fabled", size = 1024 },
	{ name = "Fabled Pixels", jiberish = "fabledpixels", size = 1024 },
	{ name = "Fabled Pixels 2", jiberish = "fabledpixelsv2", size = 1024 },
	{ name = "Fabled Realm", jiberish = "fabledrealm", size = 1024 },
	{ name = "Fabled Regalia", jiberish = "fabledregalia", size = 2048 },
	{ name = "Fabled Class", jiberish = "fabledclass", size = 2048 },
}
local FEMALE_SEX = 3 -- UnitSex: 2 male, 3 female
-- Jiberish Icons, an addon of its own: named only to check it is loaded and for its class sheets.
-- A sheet is JIBERISH_COLUMNS cells wide and high; each class's cell { column, row } from the left
-- and the top, measured on the pictures.
local JIBERISH_ADDON = "JiberishIcons"
local JIBERISH_SHEET = "Interface\\AddOns\\JiberishIcons\\Media\\Class\\%s.tga"
local JIBERISH_COLUMNS = 8
local JIBERISH_CELLS = {
	WARRIOR = { 0, 0 }, MAGE = { 1, 0 }, ROGUE = { 2, 0 }, DRUID = { 3, 0 }, EVOKER = { 4, 0 },
	HUNTER = { 0, 1 }, SHAMAN = { 1, 1 }, PRIEST = { 2, 1 }, WARLOCK = { 3, 1 },
	PALADIN = { 0, 2 }, DEATHKNIGHT = { 1, 2 }, MONK = { 2, 2 }, DEMONHUNTER = { 3, 2 },
}
-- the stop's kind, here and on the panel's stop name; other stops in the parchment's title ink
Sketch.KIND_COLORS = { optional = { 0.10, 0.30, 0.60 }, rare = { 0.35, 0.35, 0.35 } }

-- An Options colour as { r, g, b }.
function Sketch.Color(key)
	local color = CreateColorFromHexString(addon.settings[key] or Sketch.COLOR_DEFAULTS[key])
	return { color.r, color.g, color.b }
end

-- An icon size picked in Options: "bossIconSize" or "hereIconSize".
function Sketch.IconSize(key)
	return addon.settings[key] or Sketch.ICON_SIZE.defaults[key]
end

-- The boss icon picked in Options (its number in BOSS_ICONS).
function Sketch.BossIcon()
	return Sketch.BOSS_ICONS[addon.settings.bossIcon or 1] or Sketch.BOSS_ICONS[1]
end

-- Your class's colour, as the game shows it (RAID_CLASS_COLORS): { r, g, b }, or nil.
function Sketch.ClassColor()
	local _, classToken = UnitClass("player")
	local color = classToken and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classToken]
	return color and { color.r, color.g, color.b }
end

-- Whether the Jiberish class icons may be drawn: "Jiberish class icons" on and the addon loaded.
function Sketch.JiberishOn()
	return addon.settings.jiberish == true and C_AddOns.IsAddOnLoaded(JIBERISH_ADDON) == true
end

-- Your class's picture on a Jiberish sheet: its file, then the cell's left, right, top and bottom
-- edges as shares of the sheet. Nil for a class the sheets don't have.
function Sketch.JiberishTexture(icon)
	local _, classToken = UnitClass("player")
	local cell = JIBERISH_CELLS[classToken]
	if not cell then return nil end
	return JIBERISH_SHEET:format(icon.jiberish), cell[1] / JIBERISH_COLUMNS, (cell[1] + 1) / JIBERISH_COLUMNS,
		cell[2] / JIBERISH_COLUMNS, (cell[2] + 1) / JIBERISH_COLUMNS
end

-- The face of your race and sex, as character creation shows it: the atlas "raceicon128-tauren-male"
-- (GetRaceAtlas knows the races whose atlas has another name: scourge is undead). Nil when the game
-- has no such atlas.
function Sketch.RaceHeadAtlas()
	local _, raceFileName = UnitRace("player")
	if not raceFileName then return nil end
	local sexName = UnitSex("player") == FEMALE_SEX and "female" or "male"
	local atlas = GetRaceAtlas(raceFileName:lower(), sexName, true)
	return C_Texture.GetAtlasInfo(atlas) and atlas or nil
end

-- The "you are here" icon picked in Options (its number in HERE_ICONS); a Jiberish one that can't be
-- drawn is the dot, and so is the adventurer without a face for its head.
function Sketch.HereIcon()
	local icon = Sketch.HERE_ICONS[addon.settings.hereIcon or 1] or Sketch.HERE_ICONS[1]
	if icon.adventurer and not Sketch.RaceHeadAtlas() then return Sketch.HERE_ICONS[1] end
	if icon.jiberish and not (Sketch.JiberishOn() and Sketch.JiberishTexture(icon)) then return Sketch.HERE_ICONS[1] end
	return icon
end
local WALKED_ALPHA = 0.3     -- the part of the way behind the guess
local KEEP_BEHIND_YARDS = 40 -- the way behind the guess still in the drawing
local MIN_FIT_YARDS = 30     -- the drawing never zooms in closer than this many yards across
local STOP_SQUARE_SIZE = 7 -- a stop that is no boss: a square in its kind's colour
local SPAN_THICKNESS = 5 -- where you probably are (Progress.lua): the route drawn thicker there
local SPAN_ALPHA = 0.35
-- the class colour dot: a small round dot, a circle of lines around it, as shares of the icon's size
local RING_DOT_SHARE, RING_THICKNESS_SHARE = 0.36, 0.1
local ROUND_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
-- The stick figure's strokes: { fromX, fromY, toX, toY } from its middle, in units of its own; its
-- head is a circle of FIGURE_HEAD_RADIUS around FIGURE_HEAD_Y. It is FIGURE_HEIGHT units tall, drawn
-- as tall as the icon's size, standing on the guess (its feet FIGURE_FEET below its middle).
local FIGURE_THICKNESS, FIGURE_HEAD_RADIUS, FIGURE_HEAD_Y = 1.2, 2.5, 5.5
local FIGURE_HEIGHT, FIGURE_FEET = 16.6, 8
local FIGURE_STROKES = {
	{ 0, 3, 0, -2 },      -- body
	{ -4, 0.5, 4, 1.5 },  -- arms, a little askew as a hand draws
	{ 0, -2, -3, -8 },    -- left leg
	{ 0, -2, 3.5, -7.5 }, -- right leg
}
local RING_PIECES = 16
-- The adventurer: pixel art, a letter a pixel, the top row first. Its inks are in ADVENTURER_INKS; C is
-- your class's colour and c a darker shade of it. It carries a pack on its back and a sword. Its
-- head is the face of your race, round, ADVENTURER_HEAD_PIXELS wide, over the top
-- ADVENTURER_HEAD_OVERLAP rows; it stands on the guess, its middle ADVENTURER_MIDDLE pixels from
-- its left edge.
local ADVENTURER_ROWS = {
	"...ooooooo.o.",
	".ooCCCCCCCoso",
	"oPocCCCCCcoso",
	"oPocCCCCCcoso",
	"oPocCCCCCcGGG",
	"oPohBBGBBhhGo",
	"..oCCCcCCCo..",
	"...oLLoLLo...",
	"...oTToTTo...",
	"..oTTToTTTo..",
}
local ADVENTURER_INKS = {
	o = { 0.13, 0.10, 0.08 }, -- the outline
	P = { 0.55, 0.36, 0.18 }, -- the pack
	B = { 0.30, 0.19, 0.10 }, -- the belt
	G = { 0.95, 0.78, 0.25 }, -- gold: the buckle and the sword's hilt
	L = { 0.32, 0.30, 0.36 }, -- the trousers
	T = { 0.42, 0.26, 0.13 }, -- the boots
	s = { 0.80, 0.84, 0.88 }, -- the sword's steel
	h = { 0.85, 0.66, 0.48 }, -- the hands
}
local ADVENTURER_SHADE = 0.65
local ADVENTURER_HEAD_PIXELS, ADVENTURER_HEAD_OVERLAP, ADVENTURER_MIDDLE = 10, 2, 6.5

-- The pixels of rows as rectangles: each row's stretches of one ink, { column, row, length, ink },
-- columns from the left and rows from the bottom, both from 0.
local function pixelRuns(rows)
	local runs = {}
	for rowIndex, row in ipairs(rows) do
		local column = 1
		while column <= #row do
			local ink = row:sub(column, column)
			local last = column
			while row:sub(last + 1, last + 1) == ink do last = last + 1 end
			if ink ~= "." then
				runs[#runs + 1] = { column = column - 1, row = #rows - rowIndex, length = last - column + 1, ink = ink }
			end
			column = last + 1
		end
	end
	return runs
end
local ADVENTURER_RUNS = pixelRuns(ADVENTURER_ROWS)
local CLICK_REACH = 15 -- a click this many pixels from the way still lands on it
local CLICK_TIE = 1    -- two passes of the way this close in pixels to a click are as near

function Sketch.Create(parent, width)
	local canvas = CreateFrame("Frame", nil, parent)
	canvas:SetSize(width, HEIGHT)
	canvas.lines = {}
	canvas.mark = canvas:CreateTexture(nil, "OVERLAY")
	canvas.spanLines = {}
	canvas.guess = canvas:CreateTexture(nil, "OVERLAY")
	canvas.hereLines = {}
	canvas.herePixels = {}
	canvas.head = canvas:CreateTexture(nil, "OVERLAY", nil, 1)
	local headRound = canvas:CreateMaskTexture()
	headRound:SetTexture(ROUND_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	headRound:SetAllPoints(canvas.head)
	canvas.head:AddMaskTexture(headRound)
	canvas.ringDot = canvas:CreateTexture(nil, "OVERLAY")
	local round = canvas:CreateMaskTexture()
	round:SetTexture(ROUND_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	round:SetAllPoints(canvas.ringDot)
	canvas.ringDot:AddMaskTexture(round)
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

-- The points to keep from first to last: the one farthest from the straight line between them, when
-- farther than SMOOTH_TOLERANCE, and so on each side (Douglas-Peucker).
local function straighten(points, first, last, kept)
	local fromX, fromY = points[first].x, points[first].y
	local stepX, stepY = points[last].x - fromX, points[last].y - fromY
	local length = math.sqrt(stepX * stepX + stepY * stepY)
	local farthest, farthestGap = nil, SMOOTH_TOLERANCE
	for i = first + 1, last - 1 do
		local gapX, gapY = points[i].x - fromX, points[i].y - fromY
		local gap = length > 0 and math.abs(gapX * stepY - gapY * stepX) / length or math.sqrt(gapX * gapX + gapY * gapY)
		if gap > farthestGap then farthest, farthestGap = i, gap end
	end
	if farthest then
		straighten(points, first, farthest, kept)
		straighten(points, farthest, last, kept)
	else
		kept[#kept + 1] = points[last]
	end
end

-- The way as a hand draws it: wiggles smaller than SMOOTH_TOLERANCE straightened, then each corner
-- cut SMOOTH_PASSES times (a quarter and three quarters along each piece); both ends stay. Each point
-- keeps its yards along the step.
function Sketch.Smooth(points)
	if #points < 3 then return points end
	local kept = { points[1] }
	straighten(points, 1, #points, kept)
	local function mix(from, to, share)
		return { x = from.x + (to.x - from.x) * share, y = from.y + (to.y - from.y) * share,
			yards = from.yards + (to.yards - from.yards) * share }
	end
	for _ = 1, SMOOTH_PASSES do
		local cut = { kept[1] }
		for i = 1, #kept - 1 do
			if i > 1 then cut[#cut + 1] = mix(kept[i], kept[i + 1], 0.25) end
			cut[#cut + 1] = i < #kept - 1 and mix(kept[i], kept[i + 1], 0.75) or kept[#kept]
		end
		kept = cut
	end
	return kept
end

-- A point "yards" along the segment from-to (both with yards), with its yards.
local function along(from, to, yards)
	if to.yards == from.yards then return { x = to.x, y = to.y, yards = to.yards } end
	local share = (yards - from.yards) / (to.yards - from.yards)
	return { x = from.x + (to.x - from.x) * share, y = from.y + (to.y - from.y) * share, yards = yards }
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

-- Draws shape (from Directions.LegShape) to fit the canvas; estimate is the guess (Progress.Estimate,
-- nil: none).
function Sketch.Draw(canvas, shape, kind, estimate)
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

	local routeColor = Sketch.Color("routeColor")
	local walkedTo = estimate and estimate.low or 0
	local used = 0
	-- the second stroke wavers beside the first by the yards along, so it stays put between drawings
	local function waver(point) return PENCIL_WAVER * math.sin(point.yards * 0.9) end
	local function draw(first, last, alpha)
		local firstX, firstY = place(first)
		local lastX, lastY = place(last)
		used = used + 1
		local drawn = line(canvas, used, routeColor, nil, THICKNESS, nil, alpha * PENCIL_ALPHA)
		drawn:SetStartPoint("BOTTOMLEFT", canvas, firstX, firstY)
		drawn:SetEndPoint("BOTTOMLEFT", canvas, lastX, lastY)
		local length = math.sqrt((lastX - firstX) ^ 2 + (lastY - firstY) ^ 2)
		if length > 0 then
			local acrossX, acrossY = -(lastY - firstY) / length, (lastX - firstX) / length
			used = used + 1
			local second = line(canvas, used, routeColor, nil, PENCIL_SECOND_THICKNESS, nil, alpha * PENCIL_SECOND_ALPHA)
			second:SetStartPoint("BOTTOMLEFT", canvas, firstX + acrossX * waver(first), firstY + acrossY * waver(first))
			second:SetEndPoint("BOTTOMLEFT", canvas, lastX + acrossX * waver(last), lastY + acrossY * waver(last))
		end
	end
	for _, rawRun in ipairs(shape.runs) do
		local run = Sketch.Smooth(rawRun)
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
		used = ring(canvas, canvas.lines, used, startX, startY, START_RADIUS, Sketch.Color("startColor"), THICKNESS)
	end
	for i = used + 1, #canvas.lines do canvas.lines[i]:Hide() end

	local mark = canvas.mark
	if kind == "boss" then
		local icon = Sketch.BossIcon()
		if icon.atlas then mark:SetAtlas(icon.atlas) else mark:SetTexture(icon.file) end
		mark:SetVertexColor(1, 1, 1)
	else
		local color = Sketch.KIND_COLORS[kind] or routeColor
		mark:SetColorTexture(color[1], color[2], color[3], 1)
	end
	local markSize = kind == "boss" and Sketch.IconSize("bossIconSize") or STOP_SQUARE_SIZE
	mark:SetSize(markSize, markSize)
	mark:ClearAllPoints()
	mark:SetPoint("CENTER", canvas, "BOTTOMLEFT", place(shape.stop))
end

-- Draws the adventurer, size pixels tall, standing on guessX, guessY: its body as rectangles from canvas.herePixels (kept
-- and used again; returns how many are in use), its head in canvas.head.
local function drawAdventurer(canvas, guessX, guessY, size, bodyColor)
	local rowCount = #ADVENTURER_ROWS
	local pixel = size / (rowCount - ADVENTURER_HEAD_OVERLAP + ADVENTURER_HEAD_PIXELS)
	local left = guessX - ADVENTURER_MIDDLE * pixel
	for used, run in ipairs(ADVENTURER_RUNS) do
		local rectangle = canvas.herePixels[used]
		if not rectangle then
			rectangle = canvas:CreateTexture(nil, "OVERLAY")
			canvas.herePixels[used] = rectangle
		end
		local color = ADVENTURER_INKS[run.ink] or bodyColor
		local shade = run.ink == "c" and ADVENTURER_SHADE or 1
		rectangle:SetColorTexture(color[1] * shade, color[2] * shade, color[3] * shade, 1)
		rectangle:SetSize(run.length * pixel, pixel)
		rectangle:ClearAllPoints()
		rectangle:SetPoint("BOTTOMLEFT", canvas, "BOTTOMLEFT", left + run.column * pixel, guessY + run.row * pixel)
		rectangle:Show()
	end
	canvas.head:SetAtlas(Sketch.RaceHeadAtlas())
	canvas.head:SetSize(ADVENTURER_HEAD_PIXELS * pixel, ADVENTURER_HEAD_PIXELS * pixel)
	canvas.head:ClearAllPoints()
	canvas.head:SetPoint("BOTTOM", canvas, "BOTTOMLEFT", guessX, guessY + (rowCount - ADVENTURER_HEAD_OVERLAP) * pixel)
	return #ADVENTURER_RUNS
end

-- Draws the "you are here" icon at guessX, guessY on the canvas (icon nil: none), as tall as Options'
-- "You are here size": a picture in
-- canvas.guess, the ring's dot in canvas.ringDot, the ring and the stick figure in lines, the
-- adventurer in rectangles and canvas.head.
local function drawHere(canvas, icon, guessX, guessY, guessColor)
	local used, usedPixels = 0, 0
	local size = Sketch.IconSize("hereIconSize")
	local picture = icon ~= nil and (icon.atlas or icon.jiberish) ~= nil
	if picture then
		if icon.atlas then
			canvas.guess:SetAtlas(icon.atlas)
			canvas.guess:SetVertexColor(guessColor[1], guessColor[2], guessColor[3])
		else
			local file, left, right, top, bottom = Sketch.JiberishTexture(icon)
			canvas.guess:SetTexture(file)
			canvas.guess:SetTexCoord(left, right, top, bottom)
			canvas.guess:SetVertexColor(1, 1, 1)
		end
		canvas.guess:SetSize(size, size)
		canvas.guess:ClearAllPoints()
		canvas.guess:SetPoint("CENTER", canvas, "BOTTOMLEFT", guessX, guessY)
	elseif icon and icon.ring then
		local dotColor = Sketch.ClassColor() or guessColor
		local thickness = size * RING_THICKNESS_SHARE
		canvas.ringDot:SetColorTexture(dotColor[1], dotColor[2], dotColor[3], 1)
		canvas.ringDot:SetSize(size * RING_DOT_SHARE, size * RING_DOT_SHARE)
		canvas.ringDot:ClearAllPoints()
		canvas.ringDot:SetPoint("CENTER", canvas, "BOTTOMLEFT", guessX, guessY)
		used = ring(canvas, canvas.hereLines, used, guessX, guessY, (size - thickness) / 2, dotColor, thickness)
	elseif icon and icon.figure then
		local figureColor = Sketch.ClassColor() or guessColor
		local unit = size / FIGURE_HEIGHT
		local originY = guessY + FIGURE_FEET * unit
		used = ring(canvas, canvas.hereLines, used, guessX, originY + FIGURE_HEAD_Y * unit,
			FIGURE_HEAD_RADIUS * unit, figureColor, FIGURE_THICKNESS * unit)
		for _, stroke in ipairs(FIGURE_STROKES) do
			used = used + 1
			local drawn = line(canvas, used, figureColor, canvas.hereLines, FIGURE_THICKNESS * unit, "OVERLAY")
			drawn:SetStartPoint("BOTTOMLEFT", canvas, guessX + stroke[1] * unit, originY + stroke[2] * unit)
			drawn:SetEndPoint("BOTTOMLEFT", canvas, guessX + stroke[3] * unit, originY + stroke[4] * unit)
		end
	elseif icon and icon.adventurer then
		usedPixels = drawAdventurer(canvas, guessX, guessY, size, Sketch.ClassColor() or guessColor)
	end
	canvas.head:SetShown(icon ~= nil and icon.adventurer == true)
	for i = usedPixels + 1, #canvas.herePixels do canvas.herePixels[i]:Hide() end
	canvas.guess:SetShown(picture)
	canvas.ringDot:SetShown(icon ~= nil and icon.ring == true)
	for i = used + 1, #canvas.hereLines do canvas.hereLines[i]:Hide() end
end

-- Where you probably are, on the drawing made last (Progress.Estimate; nil: no guess): the route
-- thicker from low to high yards along the step, the "you are here" icon at the best guess.
function Sketch.Mark(canvas, shape, estimate)
	local used = 0
	local shown = estimate ~= nil and canvas.place ~= nil
	if shown then
		local guessColor = Sketch.Color("guessColor")
		local path = Sketch.Smooth(shape.path)
		for i = 2, #path do
			local before, point = path[i - 1], path[i]
			local first, last = math.max(before.yards, estimate.low), math.min(point.yards, estimate.high)
			if point.yards > before.yards and first < last then
				used = used + 1
				local drawn = line(canvas, used, guessColor, canvas.spanLines, SPAN_THICKNESS, "ARTWORK", SPAN_ALPHA)
				drawn:SetStartPoint("BOTTOMLEFT", canvas, canvas.place(along(before, point, first)))
				drawn:SetEndPoint("BOTTOMLEFT", canvas, canvas.place(along(before, point, last)))
			end
		end
		local alongX, alongY = addon.Directions.PointAt(shape, estimate.yards)
		local guessX, guessY = canvas.place({ x = alongX, y = alongY })
		drawHere(canvas, Sketch.HereIcon(), guessX, guessY, guessColor)
	else
		drawHere(canvas)
	end
	for i = used + 1, #canvas.spanLines do canvas.spanLines[i]:Hide() end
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
