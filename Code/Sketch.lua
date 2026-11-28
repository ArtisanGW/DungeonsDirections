local _, addon = ...

-- The drawing of the step in the panel: the way to the stop seen from above, up the way you face at
-- the step's start (Directions.LegShape). It is a map, not a line on the floor: it stays put while
-- you walk. Drawn as a pencil sketch on the panel's parchment: the way's corners cut round
-- (SMOOTH_PASSES) and drawn in two strokes, the second wavering a little beside the first, as a
-- hand draws. The start is a ring, the stop the boss icon picked in Options (a skull by default) or
-- a square in its kind's colour; the colours of the way, the start and the guess are picked in
-- Options too. With "Guess where you are" on (Progress.lua) the walked part fades and the drawing
-- zooms in on the rest of the way, keeping KEEP_BEHIND_YARDS behind the guess in sight in case the
-- guess is wrong. The guess's mark is the "You are here icon" picked in Options (HERE_ICONS): a
-- dot, a dot in your class's colour with a ring, a stick figure, a pixel-art adventurer with the
-- head of your race, or your class's icon from the Jiberish Icons addon. Two of them move
-- (Figures.lua has their frames): the running stick figure and the hero run along the way as you
-- walk, swing a sword while you fight and drink while you drink.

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
-- (hereIconSize): the height of the icon on the drawing, the figures from their feet to the top of
-- their head.
Sketch.ICON_SIZE = { lowest = 12, highest = 48, step = 2, defaults = { bossIconSize = 24, hereIconSize = 32 } }
-- The "you are here" icons Options offers, the first by default:
--   atlas     the game's dot, in the guess's colour
--   ring      a small dot with a circle around it, drawn in your class's colour
--   figure    a stick figure, drawn in your class's colour
--   hero      the hero, a sprite (Code/Media/Hero.tga); the adventurer when the picture is missing
--   moves     it runs along the way and does what you do: the running stick figure and the hero
--   adventurer  a pixel-art adventurer in your class's colour, its head the face of your race and sex
--             from the game's character creation (RaceHeadAtlas); the dot when the game has no such face
--   jiberish  your class's icon from a sheet of the Jiberish Icons addon (size: the sheet's pixels),
--             only with "Jiberish class icons" on and that addon loaded: the dot otherwise
Sketch.HERE_ICONS = {
	{ name = "Dot", atlas = "WhiteDotCircle-RaidBlips" }, -- a dot in a ring, as party members on the map
	{ name = "Class color dot", ring = true },
	{ name = "Stick figure", figure = true },
	{ name = "Running stick figure", figure = true, moves = true },
	{ name = "Adventurer", adventurer = true },
	{ name = "Hero", hero = true, moves = true },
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

-- The "you are here" icon picked in Options (its number in HERE_ICONS). The hero whose picture is
-- missing is the adventurer; a Jiberish icon that can't be drawn is the dot, and so is the adventurer
-- without a face for its head.
function Sketch.HereIcon()
	local icon = Sketch.HERE_ICONS[addon.settings.hereIcon or 1] or Sketch.HERE_ICONS[1]
	if icon.hero and Sketch.heroMissing then
		for _, other in ipairs(Sketch.HERE_ICONS) do
			if other.adventurer then icon = other end
		end
	end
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
-- The run along the way of the figures that move (runFrame):
local GUESS_SECONDS = 0.25       -- a new guess comes this often while you walk (Progress.lua's tick)
local GUESS_FRESH_SECONDS = 0.6  -- with your speed hidden, the last guesses tell it for this long
local RUN_EASE = 10              -- the figure covers this share of what is left a second: no jumps
local RUN_STOP_YARDS = 0.05      -- this close to the guess it has arrived
local RUN_REACH_YARDS = 15       -- a guess set farther away than this: the figure is put there
local FACING_YARDS, FACING_PIXELS = 1, 0.5 -- it faces the way the line goes over these yards, if that much across
local RING_PIECES = 16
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
	-- the hero: its pixels kept sharp at any size; SetTexture tells when the picture is missing (a
	-- picture new since the game started draws as a green square until the game is started again)
	canvas.hero = canvas:CreateTexture(nil, "OVERLAY")
	Sketch.heroMissing = canvas.hero:SetTexture(addon.Figures.HERO.file, nil, nil, "NEAREST") == false
	canvas.hero:SetTexelSnappingBias(0)
	canvas.hero:SetSnapToPixelGrid(false)
	-- what the figures that move do follows what you do: a fight, a drink
	canvas:RegisterEvent("PLAYER_REGEN_DISABLED")
	canvas:RegisterEvent("PLAYER_REGEN_ENABLED")
	canvas:RegisterUnitEvent("UNIT_AURA", "player")
	canvas:SetScript("OnEvent", function(_, event) addon.Figures.ReadPlayer(event) end)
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

-- Draws the stick figure in a frame (Figures.lua), size pixels tall, its feet on guessX, guessY,
-- facing right (1) or mirrored (-1), in lines from canvas.hereLines; returns how many are in use.
local function drawStickFigure(canvas, frame, guessX, guessY, size, color, facing)
	local Figures = addon.Figures
	-- a unit of the figure in pixels: across, it is mirrored when the figure faces left
	local unit = size / Figures.STICK_HEIGHT
	local across = unit * facing
	local originY = guessY + Figures.STICK_FEET * unit
	local farShade = Figures.STICK_FAR_SHADE
	local farColor = { color[1] * farShade, color[2] * farShade, color[3] * farShade }
	local used = ring(canvas, canvas.hereLines, 0, guessX + frame.headX * across, originY + frame.headY * unit,
		Figures.STICK_HEAD_RADIUS * unit, color, Figures.STICK_THICKNESS * unit)
	for _, stroke in ipairs(frame.strokes) do
		used = used + 1
		local thickness = stroke.item and Figures.STICK_ITEM_THICKNESS or Figures.STICK_THICKNESS
		local drawn = line(canvas, used, stroke.far and farColor or color, canvas.hereLines, thickness * unit, "OVERLAY")
		drawn:SetStartPoint("BOTTOMLEFT", canvas, guessX + stroke[1] * across, originY + stroke[2] * unit)
		drawn:SetEndPoint("BOTTOMLEFT", canvas, guessX + stroke[3] * across, originY + stroke[4] * unit)
	end
	return used
end

-- Draws the adventurer (Figures.ADVENTURER_STANDING), size pixels tall, standing on guessX, guessY: its
-- body as rectangles from canvas.herePixels (kept and used again; returns how many are in use), its
-- head, the face of your race, in canvas.head.
local function drawAdventurer(canvas, guessX, guessY, size, bodyColor)
	local Figures = addon.Figures
	local figure = Figures.ADVENTURER_STANDING
	local bodyRows, headPixels = Figures.ADVENTURER_BODY_ROWS, Figures.ADVENTURER_HEAD_PIXELS
	local headBottom = bodyRows - Figures.ADVENTURER_HEAD_OVERLAP
	local pixel = size / (headBottom + headPixels)
	local left = guessX - figure.middle * pixel
	for used, run in ipairs(figure.runs) do
		local rectangle = canvas.herePixels[used]
		if not rectangle then
			rectangle = canvas:CreateTexture(nil, "OVERLAY")
			canvas.herePixels[used] = rectangle
		end
		local color = Figures.INKS[run.ink] or bodyColor
		local shade = run.ink == "c" and Figures.CLASS_SHADE or 1
		rectangle:SetColorTexture(color[1] * shade, color[2] * shade, color[3] * shade, 1)
		rectangle:SetSize(run.length * pixel, pixel)
		rectangle:ClearAllPoints()
		rectangle:SetPoint("BOTTOMLEFT", canvas, "BOTTOMLEFT", left + run.column * pixel, guessY + run.row * pixel)
		rectangle:Show()
	end
	canvas.head:SetAtlas(Sketch.RaceHeadAtlas())
	canvas.head:SetSize(headPixels * pixel, headPixels * pixel)
	canvas.head:ClearAllPoints()
	canvas.head:SetPoint("BOTTOM", canvas, "BOTTOMLEFT", guessX, guessY + headBottom * pixel)
	return #figure.runs
end

-- Draws the hero in a frame (a cell of its sheet, Figures.HERO), size pixels tall from its feet to the
-- top of its head, standing on guessX, guessY, facing right (1) or mirrored (-1), in canvas.hero.
local function drawHero(canvas, frame, guessX, guessY, size, facing)
	local hero = addon.Figures.HERO
	local pixel = size / hero.figureHeight
	local left, right, top, bottom = addon.Figures.HeroCell(frame)
	if facing < 0 then left, right = right, left end
	canvas.hero:SetTexCoord(left, right, top, bottom)
	canvas.hero:SetSize(hero.cellWidth * pixel, hero.cellHeight * pixel)
	canvas.hero:ClearAllPoints()
	canvas.hero:SetPoint("BOTTOM", canvas, "BOTTOMLEFT", guessX, guessY)
end

-- Draws the "you are here" icon at guessX, guessY on the canvas (icon nil: none), as tall as Options'
-- "You are here size": a picture in canvas.guess, the ring's dot in canvas.ringDot, the ring and the
-- stick figures in lines, the adventurer in rectangles and canvas.head, the hero in canvas.hero. The
-- figures that move (icon.moves) are drawn in the frame and facing the way of canvas.run (below).
local function drawHere(canvas, icon, guessX, guessY, guessColor)
	local Figures = addon.Figures
	local used, usedPixels = 0, 0
	local size = Sketch.IconSize("hereIconSize")
	local run = icon ~= nil and icon.moves and canvas.run or nil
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
		local frame = run and Figures.STICK[run.state][run.frame] or Figures.STICK_STANDING
		used = drawStickFigure(canvas, frame, guessX, guessY, size, Sketch.ClassColor() or guessColor,
			run and run.facing or 1)
	elseif icon and icon.adventurer then
		usedPixels = drawAdventurer(canvas, guessX, guessY, size, Sketch.ClassColor() or guessColor)
	elseif icon and icon.hero then
		drawHero(canvas, Figures.HERO[run.state][run.frame], guessX, guessY, size, run.facing)
	end
	canvas.guess:SetShown(picture)
	canvas.ringDot:SetShown(icon ~= nil and icon.ring == true)
	canvas.head:SetShown(icon ~= nil and icon.adventurer == true)
	canvas.hero:SetShown(icon ~= nil and icon.hero == true)
	for i = used + 1, #canvas.hereLines do canvas.hereLines[i]:Hide() end
	for i = usedPixels + 1, #canvas.herePixels do canvas.herePixels[i]:Hide() end
end

-- The figures that move: the running stick figure and the hero. They don't jump from one guess to
-- the next: they run along the drawn way, frame by frame (the canvas's OnUpdate, runFrame, only
-- while one of them is drawn and the window shows), a little past the guess while you move, and
-- stop on the guess when you stop. What they do there (Figures.State): swing a sword in a fight,
-- drink, run, or stand and breathe. canvas.run keeps:
--   shape, icon, color  what is drawn, from Sketch.Mark
--   guess, guessTime    the guess in yards along the step, and when it came (GetTime)
--   guessRate           the yards a second between the last two guesses, below 0 when walking back
--   yards               where the figure is drawn now
--   state               what it does: "fight", "drink", "run" or "idle"
--   frame, frameSeconds the frame of that animation, and how long it has shown
--   facing              1 when it faces right on the drawing, -1 left

-- The animation of a state, for the figure of the icon: its frames, and the seconds each shows.
local function animationOf(icon, state)
	return (icon.hero and addon.Figures.HERO or addon.Figures.STICK)[state]
end

-- The yards a second the figure runs at: your speed, backwards when the guesses go back. In a fight
-- the game hides your speed: then the rate of the last guesses, while they still come.
local function runRate(run)
	local speed = GetUnitSpeed("player")
	if issecretvalue and issecretvalue(speed) then
		return GetTime() - run.guessTime < GUESS_FRESH_SECONDS and run.guessRate or 0
	end
	if type(speed) ~= "number" or speed <= 0 then return 0 end
	return run.guessRate < 0 and -speed or speed
end

-- Where the figure runs to: the guess, and while you move as far past it as you went since it came,
-- but never past the next guess (one tick of walking, or a whole yard when that is more).
local function runTarget(run, rate)
	local reach = math.max(math.abs(rate) * GUESS_SECONDS, 1)
	local past = rate * (GetTime() - run.guessTime)
	past = math.max(-reach, math.min(reach, past))
	return math.max(0, math.min(run.shape.length, run.guess + past))
end

-- Where "yards" along the step is on the canvas, in pixels.
local function placeAt(canvas, shape, yards)
	local alongX, alongY = addon.Directions.PointAt(shape, yards)
	return canvas.place({ x = alongX, y = alongY })
end

-- The way the figure faces at run.yards along the step: the way the drawn line goes there, left (-1)
-- or right (1), turned around when it runs back. Where the line goes straight up or down, as before.
local function runFacing(canvas, run, backwards)
	local fromX = placeAt(canvas, run.shape, math.max(0, run.yards - FACING_YARDS))
	local toX = placeAt(canvas, run.shape, math.min(run.shape.length, run.yards + FACING_YARDS))
	local across = backwards and fromX - toX or toX - fromX
	if math.abs(across) < FACING_PIXELS then return run.facing end
	return across > 0 and 1 or -1
end

-- Draws the figure where it is on its run.
local function drawRunner(canvas)
	local run = canvas.run
	local runnerX, runnerY = placeAt(canvas, run.shape, run.yards)
	drawHere(canvas, run.icon, runnerX, runnerY, run.color)
end

-- The canvas's OnUpdate while a figure that moves is drawn. In a fight or drinking it goes to the
-- guess and stays; else it runs toward a little past the guess. It covers a share of what is left
-- each frame (RUN_EASE a second), along the way, facing the way it goes. Its animation shows the next
-- frame when the last has shown long enough, and starts over when what it does changes. Drawn again
-- only when it moved or changed.
local function runFrame(canvas, elapsed)
	local run = canvas.run
	local busy = addon.Figures.State(false) ~= "idle" -- a fight or a drink
	local rate = busy and 0 or runRate(run)
	local target = busy and run.guess or runTarget(run, rate)
	local left = target - run.yards
	local arrived = rate == 0 and math.abs(left) < RUN_STOP_YARDS
	local changed
	if arrived then
		changed = run.yards ~= target
		run.yards, run.guessRate = target, 0
	else
		run.yards = run.yards + left * math.min(1, elapsed * RUN_EASE)
		run.facing = runFacing(canvas, run, left < 0)
		changed = true
	end
	local state = addon.Figures.State(not arrived)
	run.frameSeconds = run.frameSeconds + elapsed
	if state ~= run.state then
		run.state, run.frame, run.frameSeconds = state, 1, 0
		changed = true
	elseif run.frameSeconds >= animationOf(run.icon, state).seconds then
		run.frame, run.frameSeconds = addon.Figures.NextFrame(animationOf(run.icon, state), run.frame), 0
		changed = true
	end
	if changed then drawRunner(canvas) end
end

-- A new guess for a figure that moves, guessYards along the step: it runs there from where it is. On
-- another step, or with the guess set farther than RUN_REACH_YARDS away (a boss kill, a click on the
-- drawing), it is put there.
local function runTo(canvas, shape, guessYards, icon, guessColor)
	local run = canvas.run
	local now = GetTime()
	if not run then
		run = { state = "idle", frame = 1, frameSeconds = 0, facing = 1 }
		canvas.run = run
		addon.Figures.ReadPlayer()
		canvas:SetScript("OnUpdate", runFrame)
	end
	if run.shape ~= shape or math.abs(guessYards - run.yards) > RUN_REACH_YARDS then
		run.shape, run.yards, run.guess, run.guessTime, run.guessRate = shape, guessYards, guessYards, now, 0
	elseif guessYards ~= run.guess then
		run.guessRate = now > run.guessTime and (guessYards - run.guess) / (now - run.guessTime) or 0
		run.guess, run.guessTime = guessYards, now
	end
	if run.icon ~= icon then run.frame, run.frameSeconds = 1, 0 end
	run.icon, run.color = icon, guessColor
	drawRunner(canvas)
end

-- No figure that moves is drawn any more: its run ends.
local function endRun(canvas)
	if not canvas.run then return end
	canvas.run = nil
	canvas:SetScript("OnUpdate", nil)
end

-- Where you probably are, on the drawing made last (Progress.Estimate; nil: no guess): the route
-- thicker from low to high yards along the step, the "you are here" icon at the best guess (the
-- figures that move run there).
function Sketch.Mark(canvas, shape, estimate)
	local used = 0
	local shown = estimate ~= nil and canvas.place ~= nil
	local icon = shown and Sketch.HereIcon() or nil
	if not (icon and icon.moves) then endRun(canvas) end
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
		if icon.moves then
			runTo(canvas, shape, estimate.yards, icon, guessColor)
		else
			local guessX, guessY = placeAt(canvas, shape, estimate.yards)
			drawHere(canvas, icon, guessX, guessY, guessColor)
		end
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
