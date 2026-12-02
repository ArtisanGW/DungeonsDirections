local _, addon = ...

-- Turns a dungeon route into spoken-style directions: "Right, 25 yd". Inside dungeons the game gives
-- addons no position and no facing, so the directions follow the route line itself: at the start you
-- face along the route, after a stop you face the way you came in.
--
-- Route layout (from the route map addon): paths = { { kind = "main", floor, t0, pts = { u1, v1, ... } } },
-- stops = { { floor, x, y, name } }, links = { { floor, x, y, to, label = "v" | "^" } }; u, v run 0..1
-- across a floor map, v pointing down. Floors carry where they lie in the world (yards):
-- world = { minX, minY, maxX, maxY } with x north and y west, or a turned map
-- frame = { a, b, c, d, e, f } with u = a * north + b * west + c, v = d * north + e * west + f.

local Directions = {}
addon.Directions = Directions

local SIMPLIFY_YARDS = 5     -- route line wiggles smaller than this are no turn
local SHORTEST_LEG_YARDS = 6 -- shorter pieces join the next one
local LOOK_BACK_YARDS = 8    -- how far back the way you came in is measured
local OFF_ROUTE_YARDS = 15   -- a stop farther from the route line is a side way
local PIXELS_PER_YARD = 1    -- floors with no world position: map pixels stand in for yards
local GROUP_YARDS = 50       -- pieces shorter than this join into one general way, until it is this long
local ROOM_STEP_YARDS = 2   -- along a step, the room is looked up this often
local HEIGHT_NOTE_YARDS = 15 -- a route note this close to the route line marks its spot
-- route notes about going up or down (a jump, stairs): the grouping stops there and the note is read
local HEIGHT_WORDS = { "jump", "stair", "ramp", "climb", "ledge", "elevator", "lift", "fall", "drop down",
	"drop off", "down into", "up into" }

local COMPASS = { "north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west" }

-- A floor map point (u, v) on the ground: east and north in yards, and whether they are real yards.
function Directions.ToGround(floorInfo, u, v, mapWidth, mapHeight)
	local frame = floorInfo and floorInfo.frame
	if frame then
		-- the floor's frame maps the world to the map: u = a*north + b*west + c, v = d*north + e*west + f;
		-- solved backwards here for north and west
		local a, b, c, d, e, f = frame[1], frame[2], frame[3], frame[4], frame[5], frame[6]
		local determinant = a * e - b * d
		if determinant ~= 0 then
			local north = ((u - c) * e - b * (v - f)) / determinant
			local west = (a * (v - f) - d * (u - c)) / determinant
			return -west, north, true
		end
	end
	local world = floorInfo and floorInfo.world
	if world then
		local minX, minY, maxX, maxY = world[1], world[2], world[3], world[4]
		local west = maxY - u * (maxY - minY)
		local north = maxX - v * (maxX - minX)
		return -west, north, true
	end
	return u * mapWidth / PIXELS_PER_YARD, -v * mapHeight / PIXELS_PER_YARD, false
end

local function distance(from, to)
	local east, north = to.east - from.east, to.north - from.north
	return math.sqrt(east * east + north * north)
end

-- The route's main line in walking order: one point list across all floors. Each point knows its
-- floor, map position, ground position and which path piece it came from.
function Directions.BuildTrail(route, floors, mapWidth, mapHeight)
	local mainPaths = {}
	for order, path in ipairs(route.paths or {}) do
		if path.kind == "main" and path.pts and #path.pts >= 2 then
			mainPaths[#mainPaths + 1] = { path = path, order = order }
		end
	end
	table.sort(mainPaths, function(first, second)
		local firstStart, secondStart = first.path.t0 or 0, second.path.t0 or 0
		if firstStart ~= secondStart then return firstStart < secondStart end
		return first.order < second.order
	end)
	local trail = {}
	for pieceIndex, entry in ipairs(mainPaths) do
		local path = entry.path
		for i = 1, #path.pts - 1, 2 do
			local u, v = path.pts[i], path.pts[i + 1]
			local east, north, inYards = Directions.ToGround(floors[path.floor], u, v, mapWidth, mapHeight)
			trail[#trail + 1] = { floor = path.floor, u = u, v = v, east = east, north = north,
				inYards = inYards, piece = pieceIndex }
		end
	end
	Directions.MarkHeightNotes(trail, route, floors, mapWidth, mapHeight)
	return trail
end

local function isHeightNote(text)
	local lower = text:lower()
	for _, word in ipairs(HEIGHT_WORDS) do
		if lower:find(word, 1, true) then return true end
	end
	return false
end

-- The part of a note that says how to go up or down: its clause (between colons, semicolons, full
-- stops and brackets) with the height word, starting with a capital.
local function shortNote(text)
	for clause in text:gmatch("[^:;%.%(%)]+") do
		if isHeightNote(clause) then
			clause = clause:gsub("^%s+", ""):gsub("%s+$", "")
			return clause:sub(1, 1):upper() .. clause:sub(2)
		end
	end
	return text
end

-- Puts each route note about going up or down on the nearest trail point (heightNote).
function Directions.MarkHeightNotes(trail, route, floors, mapWidth, mapHeight)
	for _, note in ipairs(route.notes or {}) do
		if type(note.text) == "string" and isHeightNote(note.text) then
			local east, north = Directions.ToGround(floors[note.floor], note.x, note.y, mapWidth, mapHeight)
			local spot = { east = east, north = north }
			local bestIndex, bestDistance
			for i, point in ipairs(trail) do
				if point.floor == note.floor then
					local gap = distance(point, spot)
					if not bestDistance or gap < bestDistance then bestIndex, bestDistance = i, gap end
				end
			end
			if bestIndex and bestDistance <= HEIGHT_NOTE_YARDS then
				trail[bestIndex].heightNote = shortNote(note.text)
			end
		end
	end
end

local function groundPoints(path, floors, mapWidth, mapHeight)
	local points = {}
	for i = 1, #path.pts - 1, 2 do
		local u, v = path.pts[i], path.pts[i + 1]
		local east, north, inYards = Directions.ToGround(floors[path.floor], u, v, mapWidth, mapHeight)
		points[#points + 1] = { floor = path.floor, u = u, v = v, east = east, north = north, inYards = inYards }
	end
	return points
end

local function pathLength(points)
	local yards = 0
	for i = 2, #points do yards = yards + distance(points[i - 1], points[i]) end
	return yards
end

-- The nearest trail point on a floor to a ground spot, from trail point "first" on.
local function nearestOnTrail(trail, floor, spot, first)
	local bestIndex, bestDistance
	for i = first, #trail do
		if trail[i].floor == floor then
			local gap = distance(trail[i], spot)
			if not bestDistance or gap < bestDistance then
				bestIndex, bestDistance = i, gap
			end
		end
	end
	return bestIndex, bestDistance
end

-- The side way of the route that leads to a stop: named after it, or ending at it.
local function sideWayTo(route, stop, spot, floors, mapWidth, mapHeight)
	for _, path in ipairs(route.paths or {}) do
		if path.kind == "side" and path.floor == stop.floor and path.pts and #path.pts >= 4 then
			local points = groundPoints(path, floors, mapWidth, mapHeight)
			if (stop.name and path.title == stop.name) or distance(points[#points], spot) <= SHORTEST_LEG_YARDS then
				return points
			end
		end
	end
	return nil
end

-- Where each stop lies on the trail, in route order: the nearest trail point on its floor, searched
-- from the previous stop on so that a route passing a room twice keeps its order. A stop on a side
-- way lies where the side way leaves the trail, and carries the side way; any other stop far from the
-- trail carries how far off it is.
-- Returns { [stopIndex] = { index = trailIndex, side = points, sideYards, offRoute = yards, east, north } }.
function Directions.MatchStops(trail, route, floors, mapWidth, mapHeight)
	local matches, searchFrom = {}, 1
	for stopIndex, stop in ipairs(route.stops or {}) do
		local east, north = Directions.ToGround(floors[stop.floor], stop.x, stop.y, mapWidth, mapHeight)
		local spot = { east = east, north = north }
		local side = sideWayTo(route, stop, spot, floors, mapWidth, mapHeight)
		local target = side and side[1] or spot
		local index, gap = nearestOnTrail(trail, stop.floor, target, searchFrom)
		if not index then index, gap = nearestOnTrail(trail, stop.floor, target, 1) end
		if index then
			local match = { index = index, east = east, north = north }
			if side then
				match.side, match.sideYards = side, pathLength(side)
			elseif gap > OFF_ROUTE_YARDS then
				match.offRoute = gap
			end
			matches[stopIndex] = match
			-- a stop off the trail with no side way says nothing about where the route goes on
			if not match.offRoute and index > searchFrom then searchFrom = index end
		end
	end
	return matches
end

-- Keeps the points where the line bends (Douglas-Peucker), dropping wiggles under the tolerance.
local function simplify(points, tolerance)
	local keep = { [1] = true, [#points] = true }
	local function split(first, last)
		if last - first < 2 then return end
		local start, finish = points[first], points[last]
		local east, north = finish.east - start.east, finish.north - start.north
		local length = math.sqrt(east * east + north * north)
		local farthestIndex, farthestGap = nil, tolerance
		for i = first + 1, last - 1 do
			local point = points[i]
			local gap
			if length == 0 then
				gap = distance(start, point)
			else
				gap = math.abs((point.east - start.east) * north - (point.north - start.north) * east) / length
			end
			if gap > farthestGap then
				farthestIndex, farthestGap = i, gap
			end
		end
		if farthestIndex then
			keep[farthestIndex] = true
			split(first, farthestIndex)
			split(farthestIndex, last)
		end
	end
	split(1, #points)
	local corners = {}
	for i = 1, #points do
		if keep[i] then
			local previous = corners[#corners]
			-- short pieces join the next one, but the start and the end always stay
			if i == #points or not previous or distance(previous, points[i]) >= SHORTEST_LEG_YARDS then
				corners[#corners + 1] = points[i]
			end
		end
	end
	if #corners == 1 and #points > 1 then corners[2] = points[#points] end
	return corners
end

local function compassWord(east, north)
	local degrees = math.deg(math.atan2(east, north)) % 360
	return COMPASS[math.floor((degrees + 22.5) / 45) % 8 + 1]
end

-- Left or right from one heading to the next; positive cross product turns left (east, north axes).
local function turnWord(fromEast, fromNorth, toEast, toNorth)
	local cross = fromEast * toNorth - fromNorth * toEast
	local dot = fromEast * toEast + fromNorth * toNorth
	local degrees = math.abs(math.deg(math.atan2(cross, dot)))
	if degrees < 30 then return nil end
	if degrees >= 150 then return "Turn back" end
	local side = cross > 0 and "left" or "right"
	if degrees < 60 then return "Slight " .. side end
	return side == "left" and "Left" or "Right"
end

local function roundYards(yards)
	return math.max(5, math.floor(yards / 5 + 0.5) * 5)
end

-- The way you face at a trail point, coming along the route: from a point a few yards back on the
-- same piece. Nil at the very start of a piece.
local function arrivalHeading(trail, index)
	local here = trail[index]
	for i = index - 1, 1, -1 do
		local back = trail[i]
		if back.piece ~= here.piece then return nil end
		if distance(back, here) >= LOOK_BACK_YARDS or i == 1 or trail[i - 1].piece ~= here.piece then
			if distance(back, here) == 0 then return nil end
			return here.east - back.east, here.north - back.north
		end
	end
	return nil
end

local function linkWord(links, floor, point, toFloor)
	local bestLink, bestGap
	for _, link in ipairs(links or {}) do
		if link.floor == floor and link.to == toFloor then
			local east, north = link.x - point.u, link.y - point.v
			local gap = east * east + north * north
			if not bestGap or gap < bestGap then bestLink, bestGap = link, gap end
		end
	end
	if bestLink and bestLink.label == "v" then return "Down" end
	if bestLink and bestLink.label == "^" then return "Up" end
	return "Go"
end

-- One step of the route as lines to read, from the stop before (fromMatch, nil: the route start) to
-- the stop (toMatch), both from MatchStops. context = { links, floorName(floor), roomAt(floor, u, v) }.
-- Also returns the yards each line walks (0 for a line that walks none: a floor change, a note).
function Directions.Leg(trail, fromMatch, toMatch, context)
	local lines = {}
	if not toMatch or #trail == 0 then return { "Close by" }, { 0 } end
	local fromIndex = fromMatch and fromMatch.index
	local startIndex, endIndex = fromIndex or 1, toMatch.index
	local direction = endIndex >= startIndex and 1 or -1

	-- the leg in pieces: a new piece starts on another floor (stairs, a portal) and after a spot to go
	-- up or down (its note is read there); the side way to the stop comes last and keeps the heading
	local runs, run = {}, nil
	for i = startIndex, endIndex, direction do
		local point = trail[i]
		if not run or point.piece ~= run.piece then
			run = { piece = point.piece, floor = point.floor, points = {} }
			runs[#runs + 1] = run
		end
		run.points[#run.points + 1] = point
		if point.heightNote then
			runs[#runs + 1] = { note = point.heightNote }
			run = { piece = point.piece, floor = point.floor, points = { point }, keepsHeading = true }
			runs[#runs + 1] = run
		end
	end
	if toMatch.side then
		runs[#runs + 1] = { floor = toMatch.side[1].floor, points = toMatch.side, keepsHeading = true }
	end

	local headingEast, headingNorth
	if fromMatch and (fromMatch.side or fromMatch.offRoute) then
		-- the stop before was off the route: back to it first, then the compass way
		lines[#lines + 1] = { word = "Back to the route", yards = fromMatch.sideYards or fromMatch.offRoute,
			inYards = trail[startIndex].inYards }
	elseif fromIndex and direction == 1 then
		headingEast, headingNorth = arrivalHeading(trail, fromIndex)
	end
	local start = trail[startIndex]
	local lastRoom = context.roomAt and context.roomAt(start.floor, start.u, start.v)

	local previous
	for _, piece in ipairs(runs) do
		if piece.note then
			lines[#lines + 1] = piece.note
		else
			if previous then
				local exitPoint = previous.points[#previous.points]
				if piece.floor ~= previous.floor then
					local word = linkWord(context.links, previous.floor, exitPoint, piece.floor)
					lines[#lines + 1] = word .. " to " .. context.floorName(piece.floor)
				end
				if not piece.keepsHeading then headingEast, headingNorth = nil, nil end
			end
			previous = piece
		end
		local corners = piece.points and simplify(piece.points, SIMPLIFY_YARDS) or {}
		local firstLine = #lines + 1
		-- the pieces between corners; short ones in a row join into one general way
		local segments = {}
		for i = 1, #corners - 1 do
			local from, to = corners[i], corners[i + 1]
			local east, north = to.east - from.east, to.north - from.north
			local yards = math.sqrt(east * east + north * north)
			if yards > 0 then segments[#segments + 1] = { east = east, north = north, yards = yards, to = to } end
		end
		-- a turn back is never folded into a general way
		local function turnsBack(index)
			local before = segments[index - 1]
			local fromEast, fromNorth = headingEast, headingNorth
			if before then fromEast, fromNorth = before.east, before.north end
			return fromEast ~= nil and turnWord(fromEast, fromNorth, segments[index].east, segments[index].north) == "Turn back"
		end
		local first = 1
		while first <= #segments do
			local last = first
			if segments[first].yards < GROUP_YARDS and not turnsBack(first) then
				local total = segments[first].yards
				while total < GROUP_YARDS and segments[last + 1] and segments[last + 1].yards < GROUP_YARDS
					and not turnsBack(last + 1) do
					last = last + 1
					total = total + segments[last].yards
				end
			end
			local east, north, yards = 0, 0, 0
			for segmentIndex = first, last do
				local segment = segments[segmentIndex]
				east, north, yards = east + segment.east, north + segment.north, yards + segment.yards
			end
			local to = segments[last].to
			first = last + 1
			do
				local word
				if headingEast then
					word = turnWord(headingEast, headingNorth, east, north)
				elseif #lines == 0 and not fromMatch then
					word = "Ahead"
				else
					word = "Head " .. compassWord(east, north)
				end
				local room = context.roomAt and context.roomAt(to.floor, to.u, to.v)
				local entering = room and room ~= lastRoom and room or nil
				if room then lastRoom = room end
				local previousLine = lines[#lines]
				if not word and #lines >= firstLine and type(previousLine) == "table" and not entering then
					-- straight on: the yards join the line before
					previousLine.yards = previousLine.yards + yards
				else
					-- after a stop the first turn also names the compass way, for when you turned around
					if #lines == 0 and headingEast then
						word = (word or "Ahead") .. " (" .. compassWord(east, north) .. ")"
					end
					lines[#lines + 1] = { word = word or "Ahead", yards = yards, inYards = to.inYards, room = entering }
				end
				headingEast, headingNorth = east, north
			end
		end
	end

	if toMatch.offRoute then
		local exitPoint = trail[endIndex]
		local way = compassWord(toMatch.east - exitPoint.east, toMatch.north - exitPoint.north)
		lines[#lines + 1] = { word = "Off the route " .. way, yards = toMatch.offRoute, inYards = exitPoint.inYards }
	end

	local texts, lineYards = {}, {}
	for _, line in ipairs(lines) do
		lineYards[#texts + 1] = type(line) == "table" and line.inYards and line.yards or 0
		if type(line) == "string" then
			texts[#texts + 1] = line
		else
			local text = line.word
			if line.inYards then text = text .. ", " .. roundYards(line.yards) .. " yd" end
			if line.room then text = text .. ", into " .. line.room end
			texts[#texts + 1] = text
		end
	end
	if #texts == 0 then texts[1], lineYards[1] = "Close by", 0 end
	return texts, lineYards
end

-- One step of the route as a drawing seen from above, turned so that up is the way you face at its
-- start: after a stop the way you came in, at the route start (or when that is unknown) the way the
-- route goes. Inside dungeons the game gives no position, so the drawing doesn't follow you: it is
-- the shape of the way, from the start of the step. Returns nil when there is no line, else
-- { runs = { { { x = right, y = ahead, yards }, ... }, ... }, stop = { x, y }, inYards, path, length }: one
-- run per piece of the route (a floor, stairs), in yards (map pixels where the floor has no world
-- position) from the start. path is every route point in walking order with the yards walked to it
-- ({ x, y, yards, room, floor, u, v }; going to another floor counts no yards; floor, u, v: the spot on the
-- floor map, nil for a stop off the route); length is the yards of the step;
-- leadIn is the walk back to the route first, after a stop off it (0: none).
-- roomAt(floor, u, v), when given, names the room each point lies in.
function Directions.LegShape(trail, fromMatch, toMatch, roomAt)
	if not toMatch or #trail == 0 then return nil end
	local startIndex, endIndex = fromMatch and fromMatch.index or 1, toMatch.index
	local direction = endIndex >= startIndex and 1 or -1
	local start = trail[startIndex]

	local pieces, piece = {}, nil
	for i = startIndex, endIndex, direction do
		local point = trail[i]
		if not piece or point.piece ~= piece.piece then
			piece = { piece = point.piece, points = {} }
			pieces[#pieces + 1] = piece
		end
		piece.points[#piece.points + 1] = point
	end
	if toMatch.side then
		pieces[#pieces + 1] = { points = toMatch.side }
	elseif toMatch.offRoute then
		pieces[#pieces + 1] = { points = { trail[endIndex], { east = toMatch.east, north = toMatch.north } } }
	end

	local headingEast, headingNorth
	if fromMatch and direction == 1 and not (fromMatch.side or fromMatch.offRoute) then
		headingEast, headingNorth = arrivalHeading(trail, startIndex)
	end
	if not headingEast then
		local firstPoints = pieces[1].points
		local ahead = firstPoints[#firstPoints]
		for _, point in ipairs(firstPoints) do
			if distance(start, point) >= LOOK_BACK_YARDS then
				ahead = point
				break
			end
		end
		headingEast, headingNorth = ahead.east - start.east, ahead.north - start.north
	end
	local length = math.sqrt(headingEast * headingEast + headingNorth * headingNorth)
	if length == 0 then
		headingEast, headingNorth, length = 0, 1, 1 -- no way to face: north up
	end
	headingEast, headingNorth = headingEast / length, headingNorth / length

	-- ahead along the heading, right across it
	local function turned(point)
		local east, north = point.east - start.east, point.north - start.north
		return { x = east * headingNorth - north * headingEast, y = east * headingEast + north * headingNorth }
	end
	local runs, path, walked = {}, {}, 0
	local yardsAt = {} -- route point -> yards walked to it
	for _, each in ipairs(pieces) do
		for i, point in ipairs(each.points) do
			local before = each.points[i - 1]
			local gap = before and distance(before, point) or 0
			-- rooms are looked up every ROOM_STEP_YARDS between route points, which can lie far apart
			local steps = (roomAt and point.u and before and before.u) and math.floor(gap / ROOM_STEP_YARDS) or 0
			for step = 1, steps do
				local share = step * ROOM_STEP_YARDS / gap
				if share < 1 then
					local spot = turned({ east = before.east + (point.east - before.east) * share,
						north = before.north + (point.north - before.north) * share })
					spot.yards = walked + gap * share
					spot.floor, spot.u, spot.v = point.floor, before.u + (point.u - before.u) * share,
						before.v + (point.v - before.v) * share
					spot.room = roomAt(spot.floor, spot.u, spot.v)
					path[#path + 1] = spot
				end
			end
			walked = walked + gap
			yardsAt[point] = walked
			local spot = turned(point)
			spot.yards = walked
			spot.floor, spot.u, spot.v = point.floor, point.u, point.v
			spot.room = roomAt and point.u and roomAt(point.floor, point.u, point.v) or nil
			path[#path + 1] = spot
		end
		local run = {}
		for _, corner in ipairs(simplify(each.points, SIMPLIFY_YARDS)) do
			local spot = turned(corner)
			spot.yards = yardsAt[corner]
			run[#run + 1] = spot
		end
		runs[#runs + 1] = run
	end
	return { runs = runs, stop = turned({ east = toMatch.east, north = toMatch.north }), inYards = start.inYards,
		path = path, length = walked,
		leadIn = fromMatch and (fromMatch.sideYards or fromMatch.offRoute) or 0 }
end

-- The spot of a LegShape after walking "yards" along it: x, y.
function Directions.PointAt(shape, yards)
	local path = shape.path
	for i = 2, #path do
		local from, to = path[i - 1], path[i]
		if to.yards >= yards and to.yards > from.yards then
			local share = math.max(0, (yards - from.yards) / (to.yards - from.yards))
			return from.x + (to.x - from.x) * share, from.y + (to.y - from.y) * share
		end
	end
	local last = path[#path]
	return last.x, last.y
end

-- The spot of a LegShape after walking "yards" along it, on the floor map: floor, u, v (nil when the
-- step has no spot on a map). Between two floors (stairs) it is the nearer end; a stop off the route
-- (no map spot) counts as the last spot on the route.
function Directions.MapPointAt(shape, yards)
	local path = shape.path
	local last -- the last spot on a map before "yards"
	for i = 1, #path do
		local spot = path[i]
		if spot.u then
			if spot.yards >= yards then
				if not last then return spot.floor, spot.u, spot.v end
				if spot.floor ~= last.floor or spot.yards <= last.yards then
					if yards - last.yards <= spot.yards - yards then return last.floor, last.u, last.v end
					return spot.floor, spot.u, spot.v
				end
				local share = math.max(0, (yards - last.yards) / (spot.yards - last.yards))
				return spot.floor, last.u + (spot.u - last.u) * share, last.v + (spot.v - last.v) * share
			end
			last = spot
		end
	end
	if last then return last.floor, last.u, last.v end
	return nil
end

-- Where each line of the way (lineYards from Leg) starts, in yards along the LegShape of "length"
-- yards. The lines' yards come from the route's corners, a little shorter than the route itself: they
-- are stretched to its length. nil when the lines have no yards.
function Directions.LineStarts(lineYards, length)
	local total = 0
	for _, yards in ipairs(lineYards) do total = total + yards end
	if total == 0 then return nil end
	local starts, walked = {}, 0
	for index, yards in ipairs(lineYards) do
		starts[index] = walked
		walked = walked + yards * length / total
	end
	return starts
end

-- The rooms a LegShape walks through, in order: { { name, enter, leave } } in yards along it; a room
-- walked through twice is there twice.
function Directions.RoomSpans(shape)
	local spans, current = {}, nil
	for _, spot in ipairs(shape.path) do
		if spot.room ~= (current and current.name) then
			if current then current.leave = spot.yards end
			current = spot.room and { name = spot.room, enter = spot.yards } or nil
			if current then spans[#spans + 1] = current end
		end
	end
	if current then current.leave = shape.length end
	return spans
end
