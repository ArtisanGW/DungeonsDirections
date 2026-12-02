-- Dungeons Directions outside the game. From the repo root: tests/run_both.sh (or luajit tests/run.lua)
-- The run over all routes reads the routes built in (Code/Routes/).
local failures, passes = 0, 0
local function check(condition, message)
	if condition then
		passes = passes + 1
		print("ok   " .. message)
	else
		failures = failures + 1
		print("FAIL " .. message)
	end
end

local addon = {}
assert(loadfile("Code/Directions.lua"))("DungeonsDirections", addon)
local Directions = addon.Directions

-- A floor 100 x 100 yards: u runs east, v runs south.
local FLOOR = 1
-- BIG is the same floor ten times larger, for turns far enough apart to be read one by one.
local BIG = 3
local floors = { [FLOOR] = { world = { 0, -100, 100, 0 } }, [2] = { world = { 0, -100, 100, 0 } },
	[BIG] = { world = { 0, -1000, 1000, 0 } } }
local function context(extra)
	local made = { links = {}, floorName = function(floor) return "Floor " .. floor end }
	for name, value in pairs(extra or {}) do made[name] = value end
	return made
end
local function route(paths, stops, links)
	return { paths = paths, stops = stops or {}, links = links or {} }
end
local function legFor(testRoute, fromStop, toStop, extra)
	local trail = Directions.BuildTrail(testRoute, floors, 1002, 668)
	local matches = Directions.MatchStops(trail, testRoute, floors, 1002, 668)
	local fromMatch = fromStop and matches[fromStop]
	local options = context(extra)
	options.links = testRoute.links
	return Directions.Leg(trail, fromMatch, matches[toStop], options), matches
end

do
	local east, north, inYards = Directions.ToGround(floors[FLOOR], 1, 0, 1002, 668)
	check(math.abs(east - 100) < 1e-9 and math.abs(north - 100) < 1e-9 and inYards, "world floor: top right is north-east")
	-- a map turned a quarter: u = north / 100, v = west / 100
	local turned = { frame = { 0.01, 0, 0, 0, 0.01, 0 } }
	east, north = Directions.ToGround(turned, 0.5, 0.25, 1002, 668)
	check(math.abs(north - 50) < 1e-9 and math.abs(east + 25) < 1e-9, "turned floor: solved back to north and west")
	local _, _, real = Directions.ToGround(nil, 0.5, 0.5, 1002, 668)
	check(real == false, "floor with no world position: no yards")
end

do
	-- start in the south, walk north 400 yards, then east 300
	local testRoute = route({ { kind = "main", floor = BIG, t0 = 0, pts = { 0.1, 0.9, 0.1, 0.5, 0.4, 0.5 } } },
		{ { kind = "boss", floor = BIG, x = 0.4, y = 0.5, name = "Boss" } })
	local lines = legFor(testRoute, nil, 1)
	check(lines[1] == "Ahead, 400 yd", "start: ahead first (" .. tostring(lines[1]) .. ")")
	check(lines[2] == "Right, 300 yd", "then right (" .. tostring(lines[2]) .. ")")
	check(#lines == 2, "two lines")
	-- the same, 40 and 30 yards: under 50 yards they read as one general way
	testRoute.paths[1].floor, testRoute.stops[1].floor = FLOOR, FLOOR
	lines = legFor(testRoute, nil, 1)
	check(#lines == 1 and lines[1] == "Ahead, 70 yd", "short turns: one general way (" .. table.concat(lines, " / ") .. ")")
end

do
	-- north, a boss at the end of a dead end, back south and west
	local testRoute = route({ { kind = "main", floor = FLOOR, t0 = 0,
		pts = { 0.5, 0.9, 0.5, 0.5, 0.5, 0.7, 0.2, 0.7 } } },
		{ { kind = "boss", floor = FLOOR, x = 0.5, y = 0.5, name = "First" },
		  { kind = "boss", floor = FLOOR, x = 0.2, y = 0.7, name = "Second" } })
	local lines = legFor(testRoute, 1, 2)
	check(lines[1] == "Turn back (south), 20 yd", "after a boss in a dead end: turn back, never grouped (" .. tostring(lines[1]) .. ")")
	check(lines[2] == "Right, 30 yd", "then right: west, as seen walking south (" .. tostring(lines[2]) .. ")")
end

do
	-- a small bend: slight right
	local testRoute = route({ { kind = "main", floor = BIG, t0 = 0, pts = { 0.5, 0.9, 0.5, 0.5, 0.7, 0.2 } } },
		{ { kind = "boss", floor = BIG, x = 0.7, y = 0.2 } })
	local lines = legFor(testRoute, nil, 1)
	check(lines[2] == "Slight right, 360 yd", "small bend: slight right (" .. tostring(lines[2]) .. ")")
end

do
	-- small wiggles are no turn
	local testRoute = route({ { kind = "main", floor = FLOOR, t0 = 0,
		pts = { 0.5, 0.9, 0.51, 0.8, 0.49, 0.7, 0.51, 0.6, 0.5, 0.5 } } },
		{ { kind = "boss", floor = FLOOR, x = 0.5, y = 0.5 } })
	local lines = legFor(testRoute, nil, 1)
	check(#lines == 1 and lines[1] == "Ahead, 40 yd", "wiggles join one line (" .. table.concat(lines, " / ") .. ")")
end

do
	-- stairs down to another floor, then east there
	local testRoute = route({
		{ kind = "main", floor = FLOOR, t0 = 0, pts = { 0.5, 0.9, 0.5, 0.5 } },
		{ kind = "main", floor = 2, t0 = 0.5, pts = { 0.5, 0.5, 0.8, 0.5 } } },
		{ { kind = "boss", floor = 2, x = 0.8, y = 0.5 } },
		{ { floor = FLOOR, x = 0.5, y = 0.5, to = 2, label = "v" } })
	local lines = legFor(testRoute, nil, 1)
	check(lines[2] == "Down to Floor 2", "stairs down named (" .. tostring(lines[2]) .. ")")
	check(lines[3] == "Head east, 30 yd", "new floor: compass way (" .. tostring(lines[3]) .. ")")
end

do
	-- a stop off the main line: a side way at the end
	local testRoute = route({ { kind = "main", floor = FLOOR, t0 = 0, pts = { 0.5, 0.9, 0.5, 0.5 } } },
		{ { kind = "optional", floor = FLOOR, x = 0.8, y = 0.5 } })
	local lines = legFor(testRoute, nil, 1)
	check(lines[#lines] == "Off the route east, 30 yd", "side way last (" .. tostring(lines[#lines]) .. ")")
end

do
	-- a route that passes the same room twice keeps the stops in order
	local testRoute = route({ { kind = "main", floor = FLOOR, t0 = 0,
		pts = { 0.5, 0.9, 0.5, 0.5, 0.8, 0.5, 0.8, 0.9, 0.52, 0.9, 0.52, 0.6 } } },
		{ { kind = "boss", floor = FLOOR, x = 0.8, y = 0.9 }, { kind = "boss", floor = FLOOR, x = 0.52, y = 0.6 } })
	local _, matches = legFor(testRoute, 1, 2)
	check(matches[2].index == 6, "second stop matched after the first, not on the way out")
end

do
	-- room names on entering
	local function roomAt(_, u) return u > 0.3 and "Great Hall" or nil end
	local testRoute = route({ { kind = "main", floor = BIG, t0 = 0, pts = { 0.1, 0.9, 0.1, 0.5, 0.4, 0.5 } } },
		{ { kind = "boss", floor = BIG, x = 0.4, y = 0.5 } })
	local lines = legFor(testRoute, nil, 1, { roomAt = roomAt })
	check(lines[2] == "Right, 300 yd, into Great Hall", "room named on entering (" .. tostring(lines[2]) .. ")")
end

do
	-- a jump on the way: its note is read there, and the short turns around it don't join across it
	local testRoute = route({ { kind = "main", floor = FLOOR, t0 = 0,
		pts = { 0.5, 0.9, 0.5, 0.7, 0.3, 0.7, 0.3, 0.5 } } },
		{ { kind = "boss", floor = FLOOR, x = 0.3, y = 0.5 } })
	testRoute.notes = { { floor = FLOOR, x = 0.5, y = 0.7, text = "Jump down here (the ledge breaks the fall)" } }
	local lines = legFor(testRoute, nil, 1)
	check(lines[1] == "Ahead, 20 yd", "before the jump (" .. tostring(lines[1]) .. ")")
	check(lines[2] == "Jump down here", "the jump read where it is (" .. tostring(lines[2]) .. ")")
	check(lines[3] == "Slight left, 40 yd", "after it, the rest as one general way (" .. tostring(lines[3]) .. ")")
end

do
	-- a rare at the end of a side way, then on along the main line
	local testRoute = route({
		{ kind = "main", floor = FLOOR, t0 = 0, pts = { 0.5, 0.9, 0.5, 0.5, 0.5, 0.1 } },
		{ kind = "side", floor = FLOOR, title = "Rare", pts = { 0.5, 0.5, 0.8, 0.5 } } },
		{ { kind = "rare", floor = FLOOR, x = 0.8, y = 0.5, name = "Rare" },
		  { kind = "boss", floor = FLOOR, x = 0.5, y = 0.1, name = "Boss" } })
	local lines, matches = legFor(testRoute, nil, 1)
	check(matches[1].index == 2, "side way stop lies where the side way leaves the route")
	check(lines[2] == "Right, 30 yd", "side way followed with the heading kept (" .. tostring(lines[2]) .. ")")
	lines = legFor(testRoute, 1, 2)
	check(lines[1] == "Back to the route, 30 yd", "after a side way: back to the route (" .. tostring(lines[1]) .. ")")
	check(lines[2] == "Head north, 40 yd", "then the compass way (" .. tostring(lines[2]) .. ")")
end

do
	-- the step follows the kills, Previous and Next look around until the next kill
	assert(loadfile("Code/Entrances.lua"))("DungeonsDirections", addon)
	assert(loadfile("Code/Guide.lua"))("DungeonsDirections", addon)
	local Guide = addon.Guide
	local done = {}
	local testRoute = route({ { kind = "main", floor = FLOOR, t0 = 0, pts = { 0.5, 0.9, 0.5, 0.5, 0.5, 0.3, 0.5, 0.1 } } },
		{ { kind = "boss", floor = FLOOR, x = 0.5, y = 0.5, name = "First", note = "Pull back" },
		  { kind = "optional", floor = FLOOR, x = 0.5, y = 0.3, name = "Middle" },
		  { kind = "boss", floor = FLOOR, x = 0.5, y = 0.1, name = "Last" } })
	_G.ForeverDungeonRoutes = {
		currentKey = "test", Floors = floors, MAP_W = 1002, MAP_H = 668,
		GetActiveRoute = function() return testRoute end,
		IsStopDone = function(_, _, _, index) return done[index] == true end,
		GetKeyName = function() return "Test Dungeon" end,
		GetStopName = function(_, stop) return stop.name end,
		GetFloorName = function(_, floor) return "Floor " .. floor end,
		LocText = function(entry, field) return entry[field] end,
	}
	local step = Guide.Describe()
	check(step.step == 1 and step.stop == "First" and step.lines[1] == "Ahead, 40 yd", "before any kill: the first stop")
	check(step.note == "Pull back" and step.dungeon == "Test Dungeon" and step.steps == 3, "note, dungeon and count")
	check(step.shape and #step.shape.runs == 1 and math.abs(step.shape.stop.y - 40) < 1, "the step carries its drawing")
	local bosses = Guide.Bosses()
	check(#bosses == 2 and bosses[1].step == 1 and bosses[1].name == "First" and bosses[1].note == "Pull back"
		and bosses[2].step == 3 and bosses[2].name == "Last" and bosses[2].note == nil,
		"bosses: those from the step shown on, past the optional stop, with or without a note")
	done[1] = true
	step = Guide.Describe()
	check(step.step == 2 and step.lines[1] == "Ahead (north), 20 yd", "after the first kill: on from the boss")
	bosses = Guide.Bosses()
	check(#bosses == 1 and bosses[1].step == 3 and bosses[1].name == "Last", "bosses: a boss down is left out")
	Guide.Move(1)
	check(Guide.Step() == 3, "Next looks one ahead")
	Guide.Move(5)
	check(Guide.Step() == 3, "Next stops at the last stop")
	-- Here on a boss read ahead: that boss is the one walked to, and the guess counts on it
	Guide.FollowKills()
	Guide.Choose(3)
	check(Guide.Step() == 3 and Guide.FollowingKills(), "Here: the boss picked is the step walked, the guess counts")
	Guide.Choose(2)
	check(Guide.Step() == 2 and Guide.FollowingKills(), "Here on the step from the kills: back to the kills")
	-- after a death: the step reads from the entrance until another step
	local fromBoss = Guide.Describe()
	Guide.StartRunBack()
	local runBack = Guide.Describe()
	check(runBack.runBack and runBack.step == 2 and runBack.lines[1] == "Ahead, 60 yd" and not fromBoss.runBack,
		"run back: from the entrance to the next stop (" .. tostring(runBack.lines[1]) .. ")")
	check(runBack.shape.length > fromBoss.shape.length, "run back: the drawing from the entrance")
	Guide.Move(1)
	check(not Guide.Describe().runBack, "run back: another step ends it")
	Guide.FollowKills()
	check(not Guide.Describe().runBack, "run back: not back on it after")
	Guide.Move(5)
	done[3] = true
	Guide.FollowKills()
	check(Guide.Step() == 3, "after the last kill: the last stop")
	_G.ForeverDungeonRoutes.currentKey = nil
	_G.UnitLevel = function() return 20 end
	check(Guide.Describe() == nil, "no dungeon and no dungeon list: nothing to show")

	-- the clock's time in the run: m:ss, h:mm:ss past an hour, stopped at the finish, --:-- with no run
	check(Guide.RunTimeText(1000, nil, 1245) == "4:05" and Guide.RunTimeText(1000, nil, 1000) == "0:00",
		"run time: minutes and seconds")
	check(Guide.RunTimeText(1000, nil, 1000 + 3600 + 4 * 60 + 5) == "1:04:05", "run time: hours past an hour")
	check(Guide.RunTimeText(1000, 1300, 9999) == "5:00", "run time: the last boss down, it stays at the full run time")
	check(Guide.RunTimeText(nil, nil, 1245) == "--:--", "run time: no run")
	check(Guide.RunTimes() == nil, "run time: outside a dungeon, no run")
	local routeMap0 = _G.ForeverDungeonRoutes
	routeMap0.currentKey = "test"
	routeMap0.GetRunTimes = function() return 1000, 1300 end
	local runStart, runEnd = Guide.RunTimes()
	check(runStart == 1000 and runEnd == 1300, "run time: the run you are in, from the route map")
	routeMap0.currentKey = nil
	routeMap0.GetLeftRun = function() return "test", 900, nil end
	check(Guide.RunTimes() == 900, "run time: outside, the run left a short while ago (dead, running back)")
	Guide.Pick("test")
	check(Guide.RunTimes() == 900, "run time: outside, the window reading the dungeon left keeps its run")
	Guide.Pick("other")
	check(Guide.RunTimes() == nil, "run time: outside, another dungeon read: no run")
	Guide.Pick(nil)
	routeMap0.GetLeftRun = nil

	-- the dungeon list: the dungeons with a route by level, a tick for your level; a pick is read
	-- from its first stop, in a key of our own
	local routeMap = _G.ForeverDungeonRoutes
	routeMap.Dungeons = {
		{ key = "high", levels = { 50, 60 } }, { key = "test", levels = { 18, 25 } },
		{ key = "low", levels = { 13, 19 } }, { key = "empty", levels = { 1, 5 } }, { key = "raid", levels = { 60, 60 } },
	}
	local names = { high = "High Keep", test = "Test Dungeon", low = "Low Cave", raid = "A Raid" }
	routeMap.GetKeyName = function(_, key) return names[key] end
	routeMap.GetActiveRoute = function(_, key) return names[key] and testRoute or nil end
	local dungeons = Guide.Dungeons()
	local order = {}
	for index, dungeon in ipairs(dungeons) do order[index] = dungeon.key .. (dungeon.fits and "+" or "") end
	check(table.concat(order, " ") == "low test+ high raid", "list: by level, those with a route, yours known ("
		.. table.concat(order, " ") .. ")")
	local mine = Guide.Dungeons(true)
	check(#mine == 1 and mine[1].key == "test", "list: My level, only the dungeons of your level")
	check(dungeons[1].name == "Low Cave" and dungeons[1].low == 13 and dungeons[1].high == 19, "list: name and levels")
	addon.settings = {}
	done = {}
	check(Guide.CurrentKey() == "test" and Guide.Describe().dungeon == "Test Dungeon",
		"list: outside a dungeon the window opens on the first dungeon of your level")
	Guide.Pick("high")
	check(Guide.CurrentKey() == "high" and Guide.Reading() and addon.settings.lastDungeon == "high"
		and Guide.Describe().dungeon == "High Keep" and Guide.Step() == 1, "list: a pick, read from its first stop")
	routeMap.currentKey = "test"
	done[1], done[2] = true, true
	check(routeMap.currentKey == "test" and Guide.CurrentKey() == "high" and Guide.Step() == 1
		and Guide.Describe().room == nil, "list: inside another dungeon the pick stays, and the route map's dungeon too")
	Guide.Move(1)
	check(Guide.Step() == 2, "list: Next stop reads ahead in the pick")
	Guide.Pick("test")
	check(not Guide.Reading() and Guide.CurrentKey() == "test" and Guide.Step() == 3,
		"list: the dungeon you are in picked, back to the step after the last boss down")
	routeMap.currentKey = nil
	check(Guide.CurrentKey() == "test", "list: outside again, the window opens on the last pick")
	-- entering a dungeon opens the window on it, leaving closes it
	check(Guide.DungeonChanged() == nil, "dungeon changed: outside at login, nothing")
	Guide.Pick("high")
	routeMap.currentKey = "low"
	check(Guide.DungeonChanged() == "entered" and Guide.CurrentKey() == "low" and not Guide.Reading(),
		"dungeon changed: entered, the window on that dungeon whatever was picked")
	routeMap.currentKey = "test"
	check(Guide.DungeonChanged() == nil and Guide.CurrentKey() == "test", "dungeon changed: a wing found later, no opening again")
	routeMap.currentKey = nil
	check(Guide.DungeonChanged() == "left", "dungeon changed: left, the window closes")
	check(Guide.DungeonChanged() == nil and Guide.CurrentKey() == "test" and Guide.Describe() ~= nil,
		"dungeon changed: outside, the window can still open on the last dungeon")
	addon.settings = nil
	_G.ForeverDungeonRoutes = nil
end

-- The sketch of a step: seen from above, up is the way you face at the step's start.
local function shapeFor(testRoute, fromStop, toStop)
	local trail = Directions.BuildTrail(testRoute, floors, 1002, 668)
	local matches = Directions.MatchStops(trail, testRoute, floors, 1002, 668)
	return Directions.LegShape(trail, fromStop and matches[fromStop], matches[toStop])
end
local function near(point, x, y) return math.abs(point.x - x) < 1 and math.abs(point.y - y) < 1 end

do
	-- start in the south facing north: 400 yards ahead, then 300 to the right
	local testRoute = route({ { kind = "main", floor = BIG, t0 = 0, pts = { 0.1, 0.9, 0.1, 0.5, 0.4, 0.5 } } },
		{ { kind = "boss", floor = BIG, x = 0.4, y = 0.5, name = "Boss" } })
	local shape = shapeFor(testRoute, nil, 1)
	local run = shape.runs[1]
	check(#shape.runs == 1 and #run == 3, "sketch: one run, three corners")
	check(near(run[1], 0, 0) and near(run[2], 0, 400) and near(run[3], 300, 400),
		"sketch: ahead then right, from the start")
	check(near(shape.stop, 300, 400) and shape.inYards, "sketch: the stop at the end, in yards")

	-- the route heading east first: still drawn ahead, east turned up
	testRoute = route({ { kind = "main", floor = BIG, t0 = 0, pts = { 0.1, 0.5, 0.5, 0.5, 0.5, 0.2 } } },
		{ { kind = "boss", floor = BIG, x = 0.5, y = 0.2, name = "Boss" } })
	run = shapeFor(testRoute, nil, 1).runs[1]
	check(near(run[2], 0, 400) and near(run[3], -300, 400), "sketch: east turned up, then north is left")
end

do
	-- after a stop: up is the way you came in, even when the next step starts going back
	local testRoute = route({ { kind = "main", floor = BIG, t0 = 0, pts = { 0.1, 0.9, 0.1, 0.5, 0.4, 0.5 } } },
		{ { kind = "boss", floor = BIG, x = 0.1, y = 0.5, name = "First" },
			{ kind = "boss", floor = BIG, x = 0.4, y = 0.5, name = "Second" } })
	local run = shapeFor(testRoute, 1, 2).runs[1]
	check(near(run[1], 0, 0) and near(run[#run], 300, 0), "sketch after a stop: came in going north, east is right")
end

do
	-- a step over two floors: one run each
	local testRoute = route({ { kind = "main", floor = FLOOR, t0 = 0, pts = { 0.5, 0.9, 0.5, 0.5 } },
		{ kind = "main", floor = 2, t0 = 1, pts = { 0.5, 0.5, 0.5, 0.1 } } },
		{ { kind = "boss", floor = 2, x = 0.5, y = 0.1, name = "Boss" } })
	local shape = shapeFor(testRoute, nil, 1)
	check(#shape.runs == 2 and near(shape.runs[2][#shape.runs[2]], 0, 80), "sketch: a run per floor, 80 yd ahead")
	check(Directions.LegShape({}, nil, nil) == nil, "sketch: nothing with no line")
end

do
	-- along the step: yards walked to each route point, rooms on the way, a spot after some yards
	local testRoute = route({ { kind = "main", floor = BIG, t0 = 0, pts = { 0.1, 0.9, 0.1, 0.5, 0.4, 0.5 } } },
		{ { kind = "boss", floor = BIG, x = 0.4, y = 0.5, name = "Boss" } })
	local trail = Directions.BuildTrail(testRoute, floors, 1002, 668)
	local matches = Directions.MatchStops(trail, testRoute, floors, 1002, 668)
	-- the hall: from 200 yards on, going north; the cave: from 50 yards after the turn east
	local function roomAt(_, u, v)
		if u > 0.15 then return "Cave" end
		if v < 0.7 then return "Hall" end
		return nil
	end
	local shape = Directions.LegShape(trail, nil, matches[1], roomAt)
	-- the pencil wavers by each point's yards (Sketch.Draw): no point without them
	local allYards = true
	for _, run in ipairs(shape.runs) do
		for _, point in ipairs(run) do allYards = allYards and type(point.yards) == "number" end
	end
	for _, point in ipairs(shape.path) do allYards = allYards and type(point.yards) == "number" end
	check(allYards, "sketch: every point of the shape has its yards")
	check(math.abs(shape.length - 700) < 1, "along the step: 700 yd (" .. shape.length .. ")")
	local x, y = Directions.PointAt(shape, 500)
	check(math.abs(x - 100) < 1 and math.abs(y - 400) < 1, "500 yd on: 100 yd right after the turn")
	local spans = Directions.RoomSpans(shape)
	check(#spans == 2 and spans[1].name == "Hall" and math.abs(spans[1].enter - 200) <= 2
		and spans[2].name == "Cave" and math.abs(spans[2].enter - 450) <= 2 and spans[2].leave == shape.length,
		"rooms on the way: the hall from 200 yd, the cave from 450 yd")
	-- the drawing: the whole step, or zoomed in on the rest of the way, 40 yd behind the guess kept
	assert(loadfile("Code/Figures.lua"))("DungeonsDirections", addon)
	assert(loadfile("Code/Sketch.lua"))("DungeonsDirections", addon)
	local minX, maxX, minY, maxY, from = addon.Sketch.Fit(shape)
	check(from == 0 and math.abs(minX) < 1 and math.abs(minY) < 1 and math.abs(maxX - 300) < 1
		and math.abs(maxY - 400) < 1, "no guess: the whole step")
	minX, maxX, minY, maxY, from = addon.Sketch.Fit(shape, { low = 500, yards = 520, high = 540 })
	check(from == 460 and math.abs(minX - 60) < 1 and math.abs(maxX - 300) < 1 and math.abs(minY - 400) < 1,
		"500 yd on: from 40 yd before the guess to the stop, the start out of sight")
	minX, _, minY, _, from = addon.Sketch.Fit(shape, { low = 20, yards = 25, high = 30 })
	check(from == 0 and math.abs(minY) < 1 and math.abs(minX) < 1, "close to the start: the start stays in sight")
	local _, lineYards = Directions.Leg(trail, nil, matches[1], context())
	check(lineYards[1] == 400 and lineYards[2] == 300, "each line's yards")

	-- the guess: a span that grows as you walk, set right by a room
	_G.CreateFrame = function() return { SetScript = function() end, RegisterEvent = function() end } end
	_G.C_Timer = _G.C_Timer or { NewTicker = function() end }
	assert(loadfile("Code/Progress.lua"))("DungeonsDirections", addon)
	local Progress = addon.Progress
	Progress.Start("test:1", shape)
	Progress.Advance(100)
	local estimate = Progress.Estimate()
	check(estimate.low == 60 and estimate.yards == 80 and estimate.high == 105 and estimate.tight == false,
		"guess after 100 yd walked: 60 to 105, best 80")
	Progress.Advance(160)
	Progress.RoomChanged("Hall")
	estimate = Progress.Estimate()
	check(math.abs(estimate.yards - 200) <= 2 and estimate.tight, "entering the hall: at its edge, close")
	Progress.Advance(5)
	check(Progress.Estimate().tight, "5 yd after a room: still close")
	Progress.RoomChanged(nil)
	Progress.RoomChanged("Hall")
	Progress.RoomChanged("Cave")
	check(math.abs(Progress.Estimate().yards - 200) <= 2, "a room too far from the guess changes nothing")
	Progress.Advance(-100)
	estimate = Progress.Estimate()
	check(math.abs(estimate.yards - 120) <= 2 and math.abs(estimate.low - 80) <= 2
		and math.abs(estimate.high - 155) <= 2, "walking back 100 yd: the span moves back, its low end most")
	Progress.Advance(1000)
	check(Progress.Estimate().high == shape.length, "never past the stop")
	Progress.Stop()
	check(Progress.Estimate() == nil, "stopped: no guess")
	check(Progress.Snapshot(1000, 5000) == nil, "no guess: nothing to save")

	-- a fight hides the speed: the span widens around the guess, up to a limit
	Progress.Start("test:1", shape)
	Progress.Advance(100)
	Progress.Unseen(4)
	estimate = Progress.Estimate()
	check(estimate.yards == 80 and math.abs(estimate.high - 112) < 0.01 and math.abs(estimate.low - 56.5) < 0.01,
		"4 s unseen: high 7 yd on, low 3.5 back, best stays")
	Progress.Unseen(60)
	check(math.abs(Progress.Estimate().high - 125) < 0.01, "a fight widens 20 yd at most")
	Progress.Advance(10)
	Progress.Unseen(4)
	check(Progress.Estimate().high > 135.4, "walking again: the next fight widens again")

	-- kept over a /reload: the same step of the same run, recent, same route line
	Progress.Start("test:1", shape)
	Progress.Advance(100)
	Progress.RoomChanged("Hall")
	local saved = Progress.Snapshot(1000, 5000)
	local function restoredWith(changes, runStarted, now)
		local copy = {}
		for key, value in pairs(saved) do copy[key] = value end
		for key, value in pairs(changes) do copy[key] = value end
		Progress.Start("test:1", shape)
		local taken = Progress.Restore(copy, runStarted or 1000, now or 5060)
		return taken, Progress.Estimate()
	end
	local taken, restored = restoredWith({})
	check(taken and restored.yards == saved.yards and restored.low == saved.low and restored.high == saved.high,
		"after a reload: the same guess")
	Progress.RoomChanged("Hall")
	check(Progress.Estimate().yards == saved.yards, "after a reload: the room the game names again changes nothing")
	taken, restored = restoredWith({ length = saved.length + 5, high = shape.length + 50 })
	check(taken and restored.yards == saved.yards and restored.high == shape.length,
		"a route line changed since: the same yards, inside the step")
	check(not restoredWith({}, 2000), "another run: from the start")
	check(not restoredWith({ stepID = "test:2" }), "another step: from the start")
	check(not restoredWith({}, 1000, 5000 + 31 * 60), "saved over 30 min ago: from the start")
	check(not restoredWith({}, 1000, 4000), "saved later than now: from the start")
	check(not Progress.Restore(saved, nil, 5060), "no run known: from the start")
	check(Progress.Estimate().yards == 0, "not taken: the guess stays at the start")

	-- the player sets the guess: a turn, a click, a boss fight at the stop
	Progress.Start("test:1", shape)
	Progress.SetYards(1000)
	estimate = Progress.Estimate()
	check(estimate.yards == shape.length and estimate.low == shape.length - 10 and estimate.tight,
		"set past the stop: at the stop, sure to 10 yd")
	Progress.SetYards(-5, 0)
	check(Progress.Estimate().yards == 0 and Progress.Estimate().high == 0, "set before the start: at the start")
	local starts = Directions.LineStarts({ 40, 30, 0, 50 }, 132)
	check(#starts == 4 and starts[1] == 0 and math.abs(starts[2] - 44) < 1e-9 and math.abs(starts[3] - 77) < 1e-9
		and starts[4] == starts[3], "line starts stretched to the step, a line of no yards shares the next start")
	check(Directions.LineStarts({ 0 }, 100) == nil, "lines with no yards: no starts")

	-- a click on the drawing: back to yards along the step
	local canvas = { offsetX = 10, offsetY = 20, scale = 0.25, from = 0 }
	local spotX, spotY = Directions.PointAt(shape, 500)
	local clicked = addon.Sketch.YardsAt(canvas, shape, 10 + spotX * 0.25, 20 + spotY * 0.25 + 2, 0)
	check(clicked and math.abs(clicked - 500) < 5, "click on the way 500 yd on: 500 yd, to a pixel (" .. tostring(clicked) .. ")")
	check(addon.Sketch.YardsAt(canvas, shape, 10 + 200 * 0.25, 20, 0) == nil, "click off the way: nothing")
	canvas.from = 600
	check(addon.Sketch.YardsAt(canvas, shape, 10 + spotX * 0.25, 20 + spotY * 0.25, 0) == nil,
		"click on the way out of sight: nothing")
	local deadEnd = { length = 200, path = { { x = 0, y = 0, yards = 0 }, { x = 0, y = 100, yards = 100 },
		{ x = 0, y = 0, yards = 200 } } }
	canvas = { offsetX = 0, offsetY = 0, scale = 1, from = 0 }
	check(math.abs(addon.Sketch.YardsAt(canvas, deadEnd, 0, 50, 10) - 50) < 1e-9
		and math.abs(addon.Sketch.YardsAt(canvas, deadEnd, 0, 50, 140) - 150) < 1e-9,
		"a dead end walked in and out: the pass nearest the guess")

	-- after a stop off the route, the walk back to it comes first
	Progress.Start("test:1", { length = shape.length, path = shape.path, leadIn = 30 })
	Progress.Advance(30)
	check(Progress.Estimate().yards == 0, "30 yd back to the route: still at the start")
	Progress.Advance(10)
	check(Progress.Estimate().yards == 8, "then 10 yd along it")
	_G.CreateFrame = nil
end

-- Every route of an installed Forever Dungeon Routes: directions for each step without an error.
do
	local builtIn = { RouteData = {} }
	for _, file in ipairs({ "Dungeons", "Floors", "DefaultRoutes", "Rooms", "Pictures" }) do
		assert(loadfile("Code/Routes/" .. file .. ".lua"))("DungeonsDirections", builtIn)
	end
	local data = builtIn.RouteData
	local routes, legs, unmatched, errors = 0, 0, 0, 0
	for key, entry in pairs(data.DefaultRoutes) do
		local list = entry.paths and { entry } or entry
		for _, testRoute in ipairs(list) do
			routes = routes + 1
			local ok, problem = pcall(function()
				local trail = Directions.BuildTrail(testRoute, data.Floors, 1002, 668)
				if #trail == 0 then return end
				local matches = Directions.MatchStops(trail, testRoute, data.Floors, 1002, 668)
				for stopIndex = 1, #testRoute.stops do
					if matches[stopIndex] then
						local previous = matches[stopIndex - 1]
						Directions.Leg(trail, previous, matches[stopIndex],
							{ links = testRoute.links, floorName = tostring })
						local shape = Directions.LegShape(trail, previous, matches[stopIndex])
						for _, run in ipairs(shape.runs) do
							for _, point in ipairs(run) do
								assert(point.x == point.x and point.y == point.y, "sketch point is not a number")
							end
						end
						legs = legs + 1
					elseif testRoute.stops[stopIndex].kind == "boss" then
						unmatched = unmatched + 1
					end
				end
			end)
			if not ok then
				errors = errors + 1
				print("     " .. key .. ": " .. tostring(problem))
			end
		end
	end
	check(errors == 0, ("all %d built-in routes, %d legs: no error"):format(routes, legs))
	check(unmatched == 0, ("every boss found on a route line (%d not)"):format(unmatched))
end

do
	-- what to do in the boss fight, at the boss
	_G.GetLocale = function() return "deDE" end
	assert(loadfile("Code/BossTips.lua"))("DungeonsDirections", addon)
	local BossTips = addon.BossTips
	local points = BossTips.Points("position varies; interrupt Sleep and Healing Touch ;")
	check(#points == 2 and points[1] == "Position varies" and points[2] == "Interrupt Sleep and Healing Touch",
		"a note cut into points at ';', capitals, no spaces")
	check(#BossTips.Points(nil) == 0, "no note: no points")
	check(not BossTips.IsNear(200, { high = 164 }) and BossTips.IsNear(200, { high = 165 }) and not BossTips.IsNear(200, nil),
		"near: the guess's far end within 35 yd of the boss")
	local step = { kind = "boss", dungeon = "Test", step = 2, note = "Keep away from the edge", shape = { length = 200 } }
	check(BossTips.For(step, { high = 100 }) == nil, "far from the boss: the turns")
	check(BossTips.For(step, { high = 170 })[1] == "Keep away from the edge", "near the boss: what to do")
	check(BossTips.For(step, { high = 100 }) ~= nil, "walked back after: still what to do")
	check(BossTips.For({ kind = "boss", dungeon = "Test", step = 3, note = "X" }, nil) == nil, "the next step: the turns")
	BossTips.FightStarted("Test:3")
	check(BossTips.For({ kind = "boss", dungeon = "Test", step = 3, note = "X" }, nil)[1] == "X",
		"its fight started: what to do, the guess off too")
	check(BossTips.For({ kind = "boss", dungeon = "Test", step = 3 }, nil) == nil, "a boss with no note: the turns")
	addon.BossTipsData = { [2733] = { "Tank away from lava", "Uppercut knocks back" } }
	_G.GetLocale = function() return "enUS" end
	addon.settings = {}
	local taragaman = { kind = "boss", dungeon = "Test", step = 9, encounters = { 2733 },
		note = "Keep the tank away from the lava edge: his Uppercut knocks his target back" }
	BossTips.FightStarted("Test:9")
	check(BossTips.For(taragaman, nil)[1] == taragaman.note,
		"Caveman boss tips off (the default): the route's note")
	addon.settings.caveman = true
	check(BossTips.For(taragaman, nil)[1] == "Tank away from lava", "Caveman boss tips on: the short lines")
	local preview = { kind = "boss", dungeon = "Test", step = 4, encounters = { 2733 }, note = "X", preview = true }
	check(BossTips.For(preview, nil)[1] == "Tank away from lava", "the options preview: the tips at once, the guess off too")
	check(BossTips.For({ kind = "boss", dungeon = "Test", step = 4, note = "X" }, nil) == nil,
		"after the preview, the real step still waits for the boss")
	addon.settings.caveman = false
	check(BossTips.For(preview, nil)[1] == "X", "the preview follows Caveman boss tips off: the route's note")
	addon.settings.caveman = true
	local bulleted = BossTips.Bulleted({ "Tank away", "Run" })
	check(bulleted[1] == "- Tank away" and bulleted[2] == "- Run", "Caveman boss tips: each tip a line of a bullet list")
	addon.settings.caveman = false
	check(BossTips.Bulleted({ "Tank away" })[1] == "Tank away", "Caveman off: no bullets")
	addon.settings.caveman = true
	check(BossTips.Of(nil, "Run; hide")[2] == "Hide" and BossTips.Of(nil, " ; ") == nil,
		"a boss fight read ahead: its points, nil with none")
	check(BossTips.Short({ 9, 2733 }, "enUS")[2] == "Uppercut knocks back", "English: the short lines of the boss fight")
	check(BossTips.Short({ 2733 }, "deDE") == nil and BossTips.Short({ 1 }, "enUS") == nil,
		"another language, or a boss with no short lines: the route's note")
	assert(loadfile("Code/BossTipsData.lua"))("DungeonsDirections", addon)
	local short = 0
	for _, lines in pairs(addon.BossTipsData) do
		short = short + 1
		local fine = #lines >= 1 and #lines <= 4
		for _, line in ipairs(lines) do fine = fine and #line <= 40 and not line:find("[\128-\255]") end
		if not fine then check(false, "short lines: 1 to 4, at most 40 letters, plain (" .. lines[1] .. ")") end
	end
	check(short > 100, "short lines for " .. short .. " boss fights")
end

-- Brann's note under the turns: lore of the dungeon, a jump or lava first; off, a picked line, your own.
do
	assert(loadfile("Code/RouteData.lua"))("DungeonsDirections", addon)
	assert(loadfile("Code/Routes/Dungeons.lua"))("DungeonsDirections", addon)
	assert(loadfile("Code/FieldNotes.lua"))("DungeonsDirections", addon)
	local FieldNotes = addon.FieldNotes
	local walk = { step = 2, lines = { "Ahead, 30 yd", "Left, 50 yd" } }
	local jump = { step = 2, lines = { "Ahead, 30 yd", "Right, 20 yd, jump down to the lower ring" } }
	check(FieldNotes.For(walk, "deadmines", {}) == FieldNotes.LORE.deadmines[2]
		and FieldNotes.For(walk, "deadmines", {}) == FieldNotes.For(walk, "deadmines", {}),
		"note: a line of the dungeon lore, the same while the step shows")
	check(FieldNotes.For({ step = 3, lines = {} }, "deadmines", {}) == FieldNotes.LORE.deadmines[3]
		and FieldNotes.For({ step = #FieldNotes.LORE.deadmines + 1, lines = {} }, "deadmines", {}) == FieldNotes.LORE.deadmines[1],
		"note: another step, another line; past the last line, the first again")
	local ragefire, lavaStep = FieldNotes.LORE.ragefire, #FieldNotes.LORE.ragefire + 1
	check(FieldNotes.For(walk, "ragefire", {}) == ragefire[2]
		and FieldNotes.For({ step = lavaStep, lines = {} }, "ragefire", {}) == "Don't drink the lava."
		and FieldNotes.For({ step = lavaStep + 1, lines = {} }, "ragefire", {}) == ragefire[1],
		"note: in a lava dungeon the lava line takes its turn with the lore")
	check(#FieldNotes.LoreLines("ragefire") == #ragefire + 1 and FieldNotes.LoreLines("deadmines") == FieldNotes.LORE.deadmines
		and #ragefire == 4, "note: the lava line is added for lava dungeons only, the lore itself untouched")
	check(FieldNotes.For(jump, "ragefire", {}) == "Mind your jump, friend: the drop is longer than it looks."
		and FieldNotes.For({ step = 1, lines = { "Drop down into the pit" } }, "deadmines", {}) == FieldNotes.JUMP,
		"note: a jump or a drop on the way wins over the lore, the lava line too")
	check(FieldNotes.For(walk, "nowhere", {}) == FieldNotes.GENERAL[2].text, "note: a dungeon with no lore takes a general line")
	check(FieldNotes.For(jump, "ragefire", { fieldNote = false }) == nil, "note: off, nothing")
	check(FieldNotes.For(jump, "ragefire", { fieldNoteChoice = 2 }) == "Bring that map back, I'm not drawing another.",
		"note: a general line picked, that line on every step")
	local own = FieldNotes.ChoiceCount()
	check(FieldNotes.For(jump, "ragefire", { fieldNoteChoice = own, fieldNoteText = "Mind the gap." }) == "Mind the gap."
		and FieldNotes.For(jump, "ragefire", { fieldNoteChoice = own }) == nil
		and FieldNotes.For(jump, "ragefire", { fieldNoteChoice = own, fieldNoteText = "" }) == nil,
		"note: your own line; none written, nothing")
	check(FieldNotes.SIGNATURE == "With love, Brann" and #FieldNotes.GENERAL >= 8, "note: signed, eight general lines or more")
	local missing, possessive = {}, nil
	for _, dungeon in ipairs(addon.RouteData.Dungeons) do
		local lore = FieldNotes.LORE[dungeon.key]
		if not lore or #lore < 4 or #lore > 6 then missing[#missing + 1] = dungeon.key end
	end
	check(#missing == 0, "note: every dungeon has 4 to 6 lines of lore (" .. table.concat(missing, " ") .. ")")
	for key, lore in pairs(FieldNotes.LORE) do
		for _, line in ipairs(lore) do
			-- names the game writes with 's are kept (the Twilight's Hammer)
			if line:gsub("Twilight's Hammer", ""):find("%a's ") then possessive = key .. ": " .. line end
		end
	end
	check(possessive == nil, "note: no 's possessives in the lore (" .. tostring(possessive) .. ")")
end

-- The drawing's pencil: straight strokes with round corners, ends and yards kept.
do
	local zigzag = {}
	for i = 0, 20 do zigzag[#zigzag + 1] = { x = i * 2, y = (i % 2) * 0.5, yards = i * 2 } end
	zigzag[#zigzag + 1] = { x = 40, y = 30, yards = 70 }
	local smooth = addon.Sketch.Smooth(zigzag)
	local ends = smooth[1].x == 0 and smooth[1].y == 0 and smooth[#smooth].x == 40 and smooth[#smooth].y == 30
	local rising, flat = true, true
	for i = 2, #smooth do
		rising = rising and smooth[i].yards >= smooth[i - 1].yards
		if smooth[i].x < 20 then flat = flat and smooth[i].y == 0 end
	end
	check(ends and rising, "pencil: both ends kept, yards still rise")
	check(flat, "pencil: a small zigzag drawn straight")
	check(#smooth > 4, "pencil: the corner drawn round")
	-- the drawing itself, on a stand-in canvas: every stroke drawn, the walked part included
	local strokes = 0
	local function stub() return function() end end
	local canvasStub = setmetatable({}, { __index = function(self, key)
		if key == "CreateLine" or key == "CreateTexture" then
			return function() strokes = strokes + (key == "CreateLine" and 1 or 0)
				return setmetatable({}, { __index = function() return stub() end }) end
		end
		if key == "GetWidth" then return function() return 276 end end
		if key == "GetHeight" then return function() return 140 end end
		return stub()
	end })
	canvasStub.lines, canvasStub.mark = {}, setmetatable({}, { __index = function() return stub() end })
	_G.CreateColorFromHexString = function() return { r = 0.2, g = 0.2, b = 0.2 } end
	addon.settings = {}
	local shape = { runs = { zigzag }, path = zigzag, stop = { x = 40, y = 30 }, length = 70 }
	local ok, problem = pcall(addon.Sketch.Draw, canvasStub, shape, "boss", { low = 10, yards = 15, high = 20 })
	check(ok and strokes > 4, "pencil: the drawing draws, walked part and all (" .. tostring(problem) .. ")")
end

-- The routes built in, without Forever Dungeon Routes: the same calls Guide.lua makes on it.
do
	local game = { instanceID = nil, zoneText = "", now = 1000, handlers = nil }
	_G.GetLocale = function() return "deDE" end
	_G.GetInstanceInfo = function() return "x", "party", 1, "", 5, 0, false, game.instanceID end
	_G.GetMinimapZoneText = function() return game.zoneText end
	_G.time = function() return game.now end
	_G.tContains = function(list, value) for _, item in ipairs(list) do if item == value then return true end end return false end
	_G.issecretvalue = function(value) return value == "secret" end
	_G.INSTANCE_RESET_SUCCESS = "%s has been reset."
	_G.CreateFrame = function()
		return { SetScript = function(_, _, handler) game.handlers = handler end, RegisterEvent = function() end }
	end
	_G.DungeonsDirectionsRunDB = nil
	local built = {}
	assert(loadfile("Code/RouteData.lua"))("DungeonsDirections", built)
	for _, file in ipairs({ "Dungeons", "Floors", "DefaultRoutes", "Rooms", "Pictures" }) do
		assert(loadfile("Code/Routes/" .. file .. ".lua"))("DungeonsDirections", built)
	end
	assert(loadfile("Code/BuiltInRoutes.lua"))("DungeonsDirections", built)
	local routes = built.BuiltInRoutes
	local function fire(event, ...) game.handlers(nil, event, ...) end
	local changes = {}
	routes:On("DUNGEON_CHANGED", function(key) changes[#changes + 1] = tostring(key) end)
	local progress = 0
	routes:On("PROGRESS_CHANGED", function() progress = progress + 1 end)

	routes.Start()
	check(routes.currentKey == nil, "built in: outside a dungeon, no dungeon")
	game.instanceID = 389
	fire("PLAYER_ENTERING_WORLD")
	check(routes.currentKey == "ragefire" and changes[1] == "ragefire", "built in: Ragefire Chasm from the game's instance")
	check(routes:GetKeyName("ragefire") == "Ragefireabgrund", "built in: names in the game's language")
	local route = routes:GetActiveRoute("ragefire")
	check(route and #route.stops == 4 and routes:GetStopName(route.stops[2]) ~= nil, "built in: the route and its stops")
	local maraudon = routes:GetActiveRoute("maraudon")
	check(maraudon and maraudon.id == "default:purple", "built in: a dungeon with several routes shows its first")
	check(not routes:IsStopDone("ragefire", route, 2), "built in: no boss down yet")
	fire("ENCOUNTER_END", 2733, "Taragaman", 1, 5, 0)
	check(not routes:IsStopDone("ragefire", route, 2), "built in: a wipe isn't a kill")
	fire("ENCOUNTER_END", "secret", "Taragaman", 1, 5, 1)
	check(progress == 0, "built in: a secret boss fight is left alone")
	fire("ENCOUNTER_END", 2733, "Taragaman", 1, 5, 1)
	check(routes:IsStopDone("ragefire", route, 2) and progress == 1, "built in: a kill ticks its stop off")
	fire("BOSS_KILL", 2733, "Taragaman")
	check(progress == 1, "built in: the same kill twice counts once")
	-- the run's time stops when its last boss is down
	local runStarted, runFinished = routes:GetRunTimes("ragefire")
	check(runStarted ~= nil and runFinished == nil, "built in: a boss still up, the run goes on")
	game.now = game.now + 600
	for _, stop in ipairs(route.stops) do
		if stop.kind == "boss" then fire("BOSS_KILL", stop.encounters[1], "a boss") end
	end
	runStarted, runFinished = routes:GetRunTimes("ragefire")
	check(runFinished == game.now and runFinished - runStarted >= 600, "built in: the last boss down, the run finished then")
	game.now = game.now + 50
	fire("BOSS_KILL", 2733, "Taragaman")
	check(select(2, routes:GetRunTimes("ragefire")) == runFinished, "built in: the finish stays")
	local started = routes:GetRunTimes("ragefire")

	game.instanceID, game.now = nil, 1100
	fire("ZONE_CHANGED_NEW_AREA")
	game.instanceID, game.now = 389, 1200
	fire("PLAYER_ENTERING_WORLD")
	check(routes:IsStopDone("ragefire", route, 2) and routes:GetRunTimes("ragefire") == started,
		"built in: back in soon, the same run")
	game.instanceID = nil
	fire("ZONE_CHANGED_NEW_AREA")
	fire("CHAT_MSG_SYSTEM", "Ragefireabgrund has been reset.")
	game.instanceID, game.now = 389, 1300
	fire("PLAYER_ENTERING_WORLD")
	check(not routes:IsStopDone("ragefire", route, 2), "built in: after a reset, a new run")
	game.instanceID, game.now = nil, 1400
	fire("ZONE_CHANGED_NEW_AREA")
	game.instanceID, game.now = 389, 1400 + 31 * 60
	fire("ENCOUNTER_END", 2733, "Taragaman", 1, 5, 1)
	fire("PLAYER_ENTERING_WORLD")
	check(not routes:IsStopDone("ragefire", route, 2), "built in: back after 30 minutes, a new run")
	-- outside a short while: that run still counts (a death, running back); a logout inside counts as leaving
	local runNow = routes:GetRunTimes("ragefire")
	game.instanceID, game.now = nil, game.now + 60
	fire("ZONE_CHANGED_NEW_AREA")
	local leftKey, leftStarted = routes:GetLeftRun()
	check(leftKey == "ragefire" and leftStarted == runNow, "built in: outside, the run just left")
	game.now = game.now + 31 * 60
	check(routes:GetLeftRun() == nil, "built in: outside over 30 minutes, no run left")
	game.instanceID = 389
	fire("PLAYER_ENTERING_WORLD")
	runNow = routes:GetRunTimes("ragefire")
	fire("PLAYER_LOGOUT")
	game.now = game.now + 5 * 3600
	fire("PLAYER_ENTERING_WORLD")
	check(routes:GetRunTimes("ragefire") ~= runNow, "built in: logged out inside for hours, a new run")
	runNow = routes:GetRunTimes("ragefire")
	fire("PLAYER_LOGOUT")
	game.now = game.now + 10
	fire("PLAYER_ENTERING_WORLD")
	check(routes:GetRunTimes("ragefire") == runNow, "built in: a reload inside, the same run")

	game.instanceID, game.zoneText = 429, ""
	fire("PLAYER_ENTERING_WORLD")
	check(routes.currentKey == nil, "built in: Dire Maul, wing not known yet")
	local kromcrush
	for _, stop in ipairs(routes:GetActiveRoute("diremaul_north").stops) do
		if stop.encounters and stop.encounters[1] == 366 then kromcrush = stop end
	end
	local started
	routes:On("ENCOUNTER_STARTED", function(id) started = id end)
	fire("ENCOUNTER_START", 366, "Captain Kromcrush", 1, 5)
	check(kromcrush and routes.currentKey == "diremaul_north" and started == 366, "built in: a boss fight tells the wing")
	game.zoneText = built.RouteData.Rooms.diremaul_west[1].nameDE or "Der Hof"
	fire("ZONE_CHANGED_INDOORS")
	check(routes.currentKey == "diremaul_north", "built in: a place two wings share keeps the wing")
	game.instanceID, game.zoneText = 189, ""
	fire("PLAYER_ENTERING_WORLD")
	local firstRoom = built.RouteData.Rooms.sm_library[1]
	game.zoneText = firstRoom.nameDE or firstRoom.name
	fire("ZONE_CHANGED_INDOORS")
	check(routes.currentKey == "sm_library" and routes.Room:Get() == firstRoom,
		"built in: a room tells the wing, and the room you are in")

	local box = { 1, 0.5, 0.5, 100, 20, math.pi / 2 }
	check(routes.IsInBox(box, 0.5, 0.5 + 40 / 668) and not routes.IsInBox(box, 0.5 + 40 / 1002, 0.5),
		"built in: a box turned a quarter is tall, not wide")
	local roomBox = firstRoom.boxes[1]
	check(routes.Room:At("sm_library", roomBox[1], roomBox[2], roomBox[3]) ~= nil, "built in: the room at a box's centre")
end

-- The Delver icon: the dot by default, a ring, a stick figure, or the class's Jiberish icon.
do
	local Sketch = addon.Sketch
	local game = { class = "DRUID", loaded = {}, installed = {} }
	_G.UnitClass = function() return "Druid", game.class end
	_G.C_AddOns = {
		IsAddOnLoaded = function(name) return game.loaded[name] == true end,
		DoesAddOnExist = function(name) return game.installed[name] == true end,
	}
	_G.CreateColorFromHexString = function() return { r = 0.2, g = 0.4, b = 0.6 } end
	addon.settings = {}
	check(Sketch.Delver() == Sketch.DELVERS[1] and Sketch.DELVERS[1].atlas == "WhiteDotCircle-RaidBlips",
		"here icon: the dot by default")
	addon.settings.delver = 2
	check(Sketch.Delver().ring == true, "here icon: the class color dot")
	check(Sketch.DELVERS[2].name == "Class color dot", "here icon: its name on the slider")
	addon.settings.delver = 3
	check(Sketch.Delver().figure == true, "here icon: the stick figure")
	local fabled
	local jiberishLast = true
	for index, icon in ipairs(Sketch.DELVERS) do
		if icon.jiberish == "fabled" then fabled = index end
		if fabled and not icon.jiberish then jiberishLast = false end
	end
	local names = {}
	for index = 1, fabled - 1 do names[index] = Sketch.DELVERS[index].name end
	check(table.concat(names, ", ") == "Dot, Class color dot, Stick figure, Running stick figure, Hero"
		and jiberishLast, "here icon: the addon's own icons, the Jiberish ones last (" .. table.concat(names, ", ") .. ")")
	local runningFigure, hero = 4, 5
	check(Sketch.DELVERS[3].moves == nil and Sketch.DELVERS[runningFigure].moves == true
		and Sketch.DELVERS[hero].moves == true,
		"here icon: the stick figure stands, the running stick figure and the hero move")
	addon.settings.delver = fabled
	check(Sketch.Delver() == Sketch.DELVERS[1], "here icon: Jiberish not loaded, box off: the dot")
	addon.settings.jiberish = true
	check(Sketch.Delver() == Sketch.DELVERS[1], "here icon: Jiberish not loaded: the dot")
	addon.settings.jiberish, game.loaded.JiberishIcons = false, true
	check(Sketch.Delver() == Sketch.DELVERS[1], "here icon: Jiberish loaded, box off: the dot")
	addon.settings.jiberish = true
	check(Sketch.Delver().jiberish == "fabled", "here icon: Jiberish loaded and box on: its class icon")
	local file, left, right, top, bottom = Sketch.JiberishTexture(Sketch.Delver())
	check(file == "Interface\\AddOns\\JiberishIcons\\Media\\Class\\fabled.tga" and left == 3 / 8 and right == 4 / 8
		and top == 0 and bottom == 1 / 8, "here icon: the druid's cell, fourth of the top row")
	game.class = "DEATHKNIGHT"
	_, left, right, top, bottom = Sketch.JiberishTexture(Sketch.Delver())
	check(left == 1 / 8 and right == 2 / 8 and top == 2 / 8 and bottom == 3 / 8, "here icon: the death knight's cell")
	game.class = "TINKER"
	check(Sketch.Delver() == Sketch.DELVERS[1], "here icon: a class the sheets don't have: the dot")
	local sizes = true
	for _, icon in ipairs(Sketch.DELVERS) do
		if icon.jiberish then
			sizes = sizes and icon.size == ((icon.jiberish == "fabledregalia" or icon.jiberish == "fabledclass") and 2048 or 1024)
		end
	end
	check(sizes, "here icon: each Jiberish sheet's size")

	-- the mark itself, on a stand-in canvas that notes what is called on its textures and lines
	local function recorder()
		local calls = {}
		return setmetatable({ calls = calls }, { __index = function(_, method)
			return function(_, ...) calls[method] = { ... } end
		end })
	end
	local canvas = { guess = recorder(), ringDot = recorder(), hero = recorder(), spanLines = {},
		delverLines = {}, lines = {}, scripts = {}, place = function(point) return point.x, point.y end }
	function canvas.SetScript(_, name, handler) canvas.scripts[name] = handler end
	function canvas.CreateLine() return recorder() end
	function canvas.GetWidth() return 276 end
	function canvas.GetHeight() return 140 end
	canvas.mark = recorder()
	local function shownLines()
		local count = 0
		for _, made in ipairs(canvas.delverLines) do
			if made.calls.Show then count = count + 1 end
			made.calls.Show = nil
		end
		return count
	end
	local path = { { x = 0, y = 0, yards = 0 }, { x = 0, y = 100, yards = 100 } }
	local shape = { runs = { path }, path = path, stop = { x = 0, y = 100 }, length = 100 }
	local estimate = { low = 40, yards = 50, high = 60 }
	game.class = "DRUID"
	Sketch.Mark(canvas, shape, estimate)
	local guess = canvas.guess.calls
	check(guess.SetTexture[1] == file and guess.SetTexCoord[1] == 3 / 8 and guess.SetTexCoord[4] == 1 / 8
		and guess.SetVertexColor[1] == 1 and guess.SetShown[1] == true and guess.SetPoint[5] == 50,
		"mark: the class icon, its cell, not tinted, at the guess")
	addon.settings.delver = 1
	Sketch.Mark(canvas, shape, estimate)
	check(guess.SetAtlas[1] == "WhiteDotCircle-RaidBlips" and guess.SetVertexColor[3] == 0.6 and guess.SetShown[1] == true
		and canvas.ringDot.calls.SetShown[1] == false and shownLines() == 0, "mark: the dot, in the guess's color")
	addon.settings.delver = 2
	Sketch.Mark(canvas, shape, estimate)
	check(guess.SetShown[1] == false and canvas.ringDot.calls.SetShown[1] == true
		and canvas.ringDot.calls.SetColorTexture[3] == 0.6 and shownLines() == 16, "mark: a dot and a ring of lines, in the guess's color without a class color")
	addon.settings.delver = 3
	Sketch.Mark(canvas, shape, estimate)
	check(guess.SetShown[1] == false and canvas.ringDot.calls.SetShown[1] == false and shownLines() == 20,
		"mark: the stick figure, a head and four strokes")
	_G.RAID_CLASS_COLORS = { [game.class] = { r = 1, g = 0.49, b = 0.04 } }
	Sketch.Mark(canvas, shape, estimate)
	local figureLine = canvas.delverLines[20].calls
	check(figureLine.SetColorTexture[1] == 1 and figureLine.SetColorTexture[2] == 0.49
		and math.abs(figureLine.SetThickness[1] - 1.2 * 32 / 16.6) < 0.001 and canvas.scripts.OnUpdate == nil
		and shownLines() == 20, "mark: the stick figure in the class's color, drawn bold")
	addon.settings.delver = 2
	Sketch.Mark(canvas, shape, estimate)
	local ringLine = canvas.delverLines[16].calls.SetColorTexture
	check(canvas.ringDot.calls.SetColorTexture[1] == 1 and canvas.ringDot.calls.SetColorTexture[2] == 0.49
		and ringLine[1] == 1 and ringLine[3] == 0.04 and shownLines() == 16, "mark: the class color dot and its ring")
	_G.RAID_CLASS_COLORS = nil

	-- the figures that move: what they do, the first that is true of a fight, a drink, a run
	local Figures = addon.Figures
	local clock, speed = 100, 0
	_G.GetTime = function() return clock end
	_G.GetUnitSpeed = function() return speed end
	game.combat, game.buffs = false, {}
	_G.UnitAffectingCombat = function() return game.combat end
	_G.C_Spell = { GetSpellName = function(spellID) return ({ [430] = "Drink", [433] = "Food" })[spellID] end }
	_G.C_UnitAuras = { GetAuraDataBySpellName = function(_, name) return game.buffs[name] and {} or nil end }
	Figures.ReadPlayer()
	check(Figures.State(false) == "idle" and Figures.State(true) == "run", "figures: standing is idle, moving is a run")
	game.buffs.Food = true
	Figures.ReadPlayer()
	check(Figures.State(true) == "drink" and Figures.State(false) == "drink", "figures: the Food buff beats moving")
	game.buffs = { Drink = true }
	game.combat = true
	Figures.ReadPlayer()
	check(Figures.State(true) == "fight", "figures: a fight beats a drink and moving")
	Figures.ReadPlayer("PLAYER_REGEN_ENABLED")
	check(Figures.State(true) == "drink", "figures: the fight's end from its event, the Drink buff read again")
	game.buffs = {}
	Figures.ReadPlayer("PLAYER_REGEN_DISABLED")
	check(Figures.State(false) == "fight", "figures: the fight's start from its event")
	game.combat = false
	Figures.ReadPlayer()
	-- their animations: frames in turn, then again from the first
	local animated = true
	for _, state in ipairs({ "idle", "run", "fight", "drink" }) do
		for _, animation in ipairs({ Figures.STICK[state], Figures.HERO[state] }) do
			animated = animated and #animation >= 2 and animation.seconds > 0
		end
	end
	check(animated and #Figures.STICK.run == 6 and #Figures.HERO.run == 6 and #Figures.HERO.idle == 4
		and #Figures.HERO.fight == 5, "figures: each animation has frames and seconds, the run six frames")
	check(Figures.NextFrame(Figures.STICK.run, 1) == 2 and Figures.NextFrame(Figures.STICK.run, 6) == 1
		and Figures.NextFrame(Figures.HERO.fight, 5) == 1, "figures: the next frame, the first after the last")
	local left, right, top, bottom = Figures.HeroCell(Figures.HERO.run[1])
	check(left == 200 / 512 and right == 250 / 512 and top == 0 and bottom == 37 / 128, "figures: the hero's cell on its sheet")
	local nearLeg, farLeg = Figures.STICK.run[1].strokes[6], Figures.STICK.run[4].strokes[2]
	check(nearLeg.far == nil and farLeg.far == true and nearLeg[3] == farLeg[3] and nearLeg[4] == farLeg[4],
		"figures: the run's second half, the same steps on the other leg")

	-- the hero runs along the way: up 100 yards, then to the right (or the left)
	local function corner(side)
		local bent = { { x = 0, y = 0, yards = 0 }, { x = 0, y = 100, yards = 100 }, { x = side * 100, y = 100, yards = 200 } }
		return { runs = { bent }, path = bent, stop = bent[3], length = 200 }
	end
	local function frames(count, seconds)
		for _ = 1, count do
			clock = clock + seconds
			canvas.scripts.OnUpdate(canvas, seconds)
		end
	end
	local heroAt = canvas.hero.calls
	local bentRight = corner(1)
	addon.settings.delver, addon.settings.delverSize = hero, 30
	Sketch.Mark(canvas, bentRight, { low = 80, yards = 90, high = 100 })
	check(canvas.scripts.OnUpdate ~= nil and heroAt.SetPoint[4] == 0 and heroAt.SetPoint[5] == 90 and heroAt.SetShown[1] == true
		and heroAt.SetSize[1] == 50 and heroAt.SetSize[2] == 37 and guess.SetShown[1] == false,
		"hero: put on the guess, its feet there, 30 pixels tall from a 37 pixel cell")
	frames(10, 0.1)
	check(canvas.run.yards == 90 and canvas.run.state == "idle" and canvas.run.frame == 4,
		"hero: standing, it stays and breathes (a frame every 0.25 s)")
	speed = 7
	local onTheWay, neverAhead, lastYards = true, true, 90
	for guessYards = 91.75, 112.75, 1.75 do
		clock = clock + 0.05
		Sketch.Mark(canvas, bentRight, { low = 80, yards = guessYards, high = 120 })
		for _ = 1, 4 do
			frames(1, 0.05)
			local shownX, shownY = heroAt.SetPoint[4], heroAt.SetPoint[5]
			onTheWay = onTheWay and (shownX == 0 or shownY == 100) and canvas.run.yards >= lastYards
			neverAhead = neverAhead and canvas.run.yards <= guessYards + 1.75 + 0.001
			lastYards = canvas.run.yards
		end
	end
	check(onTheWay, "hero: it runs along the way, around the corner, never across it or back")
	check(neverAhead and canvas.run.yards > 112.75, "hero: past the guess while you move, but never past the next guess")
	check(canvas.run.state == "run" and canvas.run.facing == 1 and heroAt.SetTexCoord[1] < heroAt.SetTexCoord[2]
		and heroAt.SetPoint[5] == 100 and heroAt.SetPoint[4] > 12, "hero: running to the right after the corner")
	speed = 0
	frames(30, 0.05)
	check(canvas.run.yards == 112.75 and canvas.run.state == "idle" and heroAt.SetPoint[4] == 12.75,
		"hero: you stop, it comes to a stop on the guess and stands")
	-- walking back: the guesses go back, it runs back, turned around
	speed = 7
	for guessYards = 111, 104, -1.75 do
		clock = clock + 0.25
		Sketch.Mark(canvas, bentRight, { low = 80, yards = guessYards, high = 120 })
		frames(5, 0.05)
	end
	check(canvas.run.facing == -1 and canvas.run.yards < 104 and canvas.run.yards >= 104 - 1.75 - 0.001
		and heroAt.SetTexCoord[1] > heroAt.SetTexCoord[2], "hero: walking back, it runs back along the way, mirrored")
	speed = 0
	frames(30, 0.05)
	-- a way that turns left: mirrored there
	local bentLeft = corner(-1)
	Sketch.Mark(canvas, bentLeft, { low = 100, yards = 110, high = 120 })
	check(canvas.run.yards == 110 and heroAt.SetPoint[4] == -10, "hero: another step, it is put on the guess")
	speed = 7
	clock = clock + 0.25
	Sketch.Mark(canvas, bentLeft, { low = 100, yards = 111.75, high = 120 })
	frames(3, 0.05)
	check(canvas.run.facing == -1 and heroAt.SetTexCoord[1] > heroAt.SetTexCoord[2], "hero: the way goes left, it faces left")
	Sketch.Mark(canvas, bentLeft, { low = 100, yards = 160, high = 170 })
	check(canvas.run.yards == 160, "hero: the guess set far away, it is put there")
	-- a fight: the game hides your speed; it stays on the guess and swings, a frame every 0.1 s
	_G.issecretvalue = function(value) return value == "secret" end
	speed = "secret"
	Figures.ReadPlayer("PLAYER_REGEN_DISABLED")
	frames(1, 0.05)
	local firstSwing = canvas.run.frame
	frames(4, 0.05)
	check(canvas.run.state == "fight" and firstSwing == 1 and canvas.run.frame == 3 and canvas.run.yards == 160
		and heroAt.SetTexCoord[3] == 37 / 128, "hero: in a fight it swings its sword on the guess")
	frames(6, 0.05)
	check(canvas.run.frame == 1, "hero: the swing again from its first frame after the fifth")
	game.buffs.Drink = true
	Figures.ReadPlayer("PLAYER_REGEN_ENABLED")
	frames(1, 0.05)
	check(canvas.run.state == "drink" and canvas.run.frame == 1 and heroAt.SetTexCoord[2] == 5 * 50 / 512,
		"hero: the fight over, it drinks while you drink (still facing left)")
	game.buffs = {}
	Figures.ReadPlayer()
	_G.issecretvalue, speed = nil, 0
	frames(1, 0.05)
	check(canvas.run.state == "idle", "hero: the drink done, it stands")
	-- the running stick figure: the same run, drawn in lines
	addon.settings.delver, addon.settings.delverSize = runningFigure, nil
	Sketch.Mark(canvas, bentLeft, { low = 100, yards = 160, high = 170 })
	check(heroAt.SetShown[1] == false and shownLines() == 16 + 9, "running stick figure: a head, a body, two arms and two legs")
	local headBefore = canvas.delverLines[1].calls.SetStartPoint[3]
	speed = 7
	clock = clock + 0.25
	Sketch.Mark(canvas, bentLeft, { low = 100, yards = 161.75, high = 170 })
	frames(3, 0.05)
	check(canvas.run.state == "run" and canvas.run.frame == 2 and canvas.run.facing == -1
		and canvas.delverLines[1].calls.SetStartPoint[3] < headBefore, "running stick figure: it runs to the left, in its run's frames")
	Figures.ReadPlayer("PLAYER_REGEN_DISABLED")
	frames(1, 0.05)
	shownLines()
	frames(1, 0.05)
	Sketch.Mark(canvas, bentLeft, { low = 100, yards = 161.75, high = 170 })
	check(canvas.run.state == "fight" and shownLines() == 16 + 10, "running stick figure: in a fight, a sword in its hand")
	Figures.ReadPlayer("PLAYER_REGEN_ENABLED")
	speed = 0
	-- another icon, or no guess: the run ends, nothing is called each frame any more
	addon.settings.delver = 3
	Sketch.Mark(canvas, bentLeft, { low = 100, yards = 161.75, high = 170 })
	check(canvas.scripts.OnUpdate == nil and canvas.run == nil and shownLines() == 20, "stick figure: it stands, nothing runs")
	addon.settings.delver = hero
	Sketch.Mark(canvas, bentLeft, { low = 100, yards = 161.75, high = 170 })
	check(canvas.scripts.OnUpdate ~= nil, "hero: picked again, it runs again")
	Sketch.Mark(canvas, bentLeft, nil)
	check(canvas.scripts.OnUpdate == nil and heroAt.SetShown[1] == false, "hero: no guess, hidden and nothing runs")
	-- the hero's picture missing: the running stick figure in its place
	Sketch.heroMissing = true
	check(Sketch.Delver() == Sketch.DELVERS[runningFigure], "hero: its picture missing, the running stick figure")
	Sketch.heroMissing = false
	check(Sketch.Delver().hero == true, "hero: its picture there, the hero")
	shownLines()

	-- the icon sizes of Options: 24 for the boss icon and 32 for the you are here icon by default
	local function near(value, wanted) return math.abs(value - wanted) < 0.001 end
	local function heights(size)
		addon.settings.delverSize = size
		size = size or 32
		local fine = true
		addon.settings.delver = 1
		Sketch.Mark(canvas, shape, estimate)
		fine = fine and guess.SetSize[1] == size and guess.SetSize[2] == size
		addon.settings.delver = fabled
		Sketch.Mark(canvas, shape, estimate)
		fine = fine and guess.SetSize[1] == size
		addon.settings.delver = 2
		Sketch.Mark(canvas, shape, estimate)
		local ringTop, ringThickness = -math.huge, canvas.delverLines[1].calls.SetThickness[1]
		for i = 1, 16 do ringTop = math.max(ringTop, canvas.delverLines[i].calls.SetStartPoint[4]) end
		fine = fine and near(ringTop + ringThickness / 2, 50 + size / 2) and near(canvas.ringDot.calls.SetSize[1], size * 0.36)
		addon.settings.delver = 3
		Sketch.Mark(canvas, shape, estimate)
		local top, bottom, thickness = -math.huge, math.huge, canvas.delverLines[1].calls.SetThickness[1]
		for i = 1, 20 do
			local from, to = canvas.delverLines[i].calls.SetStartPoint[4], canvas.delverLines[i].calls.SetEndPoint[4]
			top, bottom = math.max(top, from, to), math.min(bottom, from, to)
		end
		fine = fine and near(top + thickness / 2 - 50, size) and bottom <= 50.001 and bottom > 50 - size / 20
		shownLines()
		return fine
	end
	check(heights(nil), "size: each Delver icon 32 pixels tall by default")
	check(heights(12) and heights(48), "size: each Delver icon as tall as Delver size")
	addon.settings.delverSize = nil
	Sketch.Draw(canvas, shape, "boss", estimate)
	check(canvas.mark.calls.SetSize[1] == 24 and canvas.mark.calls.SetSize[2] == 24, "size: the boss icon 24 pixels by default")
	addon.settings.bossIconSize = 40
	Sketch.Draw(canvas, shape, "boss", estimate)
	check(canvas.mark.calls.SetSize[1] == 40, "size: the boss icon as large as Boss icon size")
	Sketch.Draw(canvas, shape, "optional", estimate)
	check(canvas.mark.calls.SetSize[1] == 7, "size: another stop's square stays small")
	addon.settings.bossIconSize = nil
	Sketch.Mark(canvas, shape, nil)
	local hidden = true
	for _, made in ipairs(canvas.delverLines) do hidden = hidden and made.calls.Hide ~= nil end
	check(guess.SetShown[1] == false and canvas.ringDot.calls.SetShown[1] == false and hidden and shownLines() == 0, "mark: no guess, nothing drawn")

	-- the options page: the slider's label, and a "Get the addon" button for each optional addon missing
	assert(loadfile("Code/SettingsPage.lua"))("DungeonsDirections", addon)
	local SettingsPage = addon.SettingsPage
	_G.CreateAtlasMarkup = function(atlas) return "<" .. atlas .. ">" end
	check(SettingsPage.DelverLabel(1) == "<WhiteDotCircle-RaidBlips> Dot" and SettingsPage.DelverLabel(3) == "Stick figure",
		"options: the dot's picture and name, the stick figure's name")
	check(SettingsPage.DelverLabel(hero) == "|TInterface\\AddOns\\DungeonsDirections\\Code\\Media\\Hero.tga:16:22:0:0:512:128:0:50:0:37|t Hero"
		and SettingsPage.DelverLabel(runningFigure) == "Running stick figure", "options: the hero's first frame from its sheet")
	Sketch.heroMissing = true
	check(SettingsPage.DelverLabel(hero) == "Hero", "options: the hero's picture missing, its name alone")
	Sketch.heroMissing = false
	check(SettingsPage.DelverLabel(fabled)
		== "|TInterface\\AddOns\\JiberishIcons\\Media\\Class\\fabled.tga:16:16:0:0:1024:1024:384:512:0:128|t Fabled",
		"options: the class icon's cell in pixels (" .. SettingsPage.DelverLabel(fabled) .. ")")
	addon.settings.jiberish = false
	check(SettingsPage.DelverLabel(fabled) == "<WhiteDotCircle-RaidBlips> Fabled", "options: box off, the dot it falls back to")

	-- Text size: in points, the game's own size (the turns' font) by default, 70 to 150 % of it
	assert(loadfile("Code/FieldNotes.lua"))("DungeonsDirections", addon)
	assert(loadfile("Code/Panel.lua"))("DungeonsDirections", addon)
	local Panel = addon.Panel
	_G.QuestFont = { GetFont = function() return "Fonts\\FRIZQT__.TTF", 13.0000001, "" end }
	local textSizes = Panel.TextSizes()
	check(textSizes.default == 13 and textSizes.lowest == 9 and textSizes.highest == 20,
		"text size: 13 points as the game draws the turns, from 9 to 20")
	check(Panel.TextScale() == 1, "text size: nothing changes until the slider is moved")
	check(Panel.TIP_SIZE == 16 and Panel.FIRST_TIP_SIZE > Panel.TIP_SIZE, "boss tips: 16 px by default, the first one larger")
	check(Panel.TipsFont().name == "Friz Quadrata", "boss tips: in the game letter font by default, as the note")
	check(Panel.NOTE_SIZE == 11, "note: 11 px at the default text size")
	check(Panel.DrawingGap(16) == 8 + 2 * 16 and Panel.DrawingGap(24) - Panel.DrawingGap(16) == 16,
		"drawing: two turn lines of room more before the turns, following the text size")
	local previewStep = { step = addon.Guide.PREVIEW_STEP, lines = {} }
	check(addon.FieldNotes.For(previewStep, addon.Guide.PREVIEW_KEY, {}) == addon.FieldNotes.LORE.ragefire[2]
		and addon.FieldNotes.For(previewStep, addon.Guide.PREVIEW_KEY, { fieldNote = false }) == nil,
		"note: the preview step has a note, and none with the note off")
	addon.settings.tipsFont = 3
	check(Panel.TipsFont().file == "Fonts\\ARIALN.TTF", "boss tips: the font picked in Options")
	addon.settings.tipsFont = nil
	addon.settings.textSize = 20
	check(Panel.TextScale() == 20 / 13, "text size: the texts drawn larger by the slider's share")
	addon.settings.textSize = nil
	-- Prev. boss / Next boss: 0 is the turns, then the bosses in turn; no further than either end
	check(Panel.BossPage(0, 3, 1) == 1 and Panel.BossPage(1, 3, 1) == 2 and Panel.BossPage(3, 3, 1) == 3,
		"boss paging: Next boss from the turns to the first boss, on to the last, no further")
	check(Panel.BossPage(2, 3, -1) == 1 and Panel.BossPage(1, 3, -1) == 0 and Panel.BossPage(0, 3, -1) == 0,
		"boss paging: Prev. boss back one, from the first boss to the turns, no further")
	check(Panel.BossPage(0, 0, 1) == 0, "boss paging: no boss on the route, the turns stay")
	-- the options preview starts only beside the options window
	local describePreview, described = addon.Guide.DescribePreview, 0
	addon.Guide.DescribePreview = function() described = described + 1 end
	_G.SettingsPanel = nil
	Panel.Preview()
	_G.SettingsPanel = { IsShown = function() return false end }
	Panel.Preview()
	check(described == 0, "preview: none while the options window is closed (a setting changed from elsewhere)")
	_G.SettingsPanel = { IsShown = function() return true end }
	Panel.Preview()
	check(described == 1, "preview: beside the options window when it is shown")
	addon.Guide.DescribePreview = describePreview

	local page
	local function settingStub() return { SetValueChangedCallback = function(self, callback) self.callback = callback end } end
	_G.MinimalSliderWithSteppersMixin = { Label = { Right = 1 } }
	_G.CreateSettingsButtonInitializer = function(title, buttonText, onClick, tooltip, searchable)
		return { title = title, buttonText = buttonText, onClick = onClick, tooltip = tooltip, searchable = searchable }
	end
	_G.Settings = {
		VarType = { Boolean = "boolean", Number = "number", String = "string" },
		RegisterVerticalLayoutCategory = function()
			page.layout = {
				AddInitializer = function(_, initializer)
					page.rows[#page.rows + 1] = initializer
					if not initializer.slider then page.buttons[#page.buttons + 1] = initializer end
				end,
				GetInitializers = function() return page.rows end,
			}
			return {}, page.layout
		end,
		RegisterAddOnSetting = function(_, _, key, _, _, label, default)
			page.settings[key] = settingStub()
			page.settings[key].label, page.settings[key].default = label, default
			return page.settings[key]
		end,
		CreateCheckbox = function(_, setting)
			local checkbox = { setting = setting }
			function checkbox:SetParentInitializer(parent, shown) self.parent, self.shown = parent, shown end
			page.checkboxes[setting] = checkbox
			return checkbox
		end,
		CreateColorSwatch = function() end,
		CreateSlider = function(_, setting, options)
			page.rows[#page.rows + 1] = { slider = true, setting = setting }
			page.sliders[setting] = options
		end,
		CreateSliderOptions = function(low, high, step)
			return { low = low, high = high, step = step, SetLabelFormatter = function() end }
		end,
		CreateSliderInitializer = function(setting, options) return { slider = true, setting = setting, max = options.high } end,
		RegisterAddOnCategory = function() end,
	}
	_G.SettingsPanel = {}
	_G.hooksecurefunc = function(_, name, hook) if name == "SetCurrentLayout" then page.onLayout = hook end end
	local function delverRow()
		for _, row in ipairs(page.rows) do
			if row.setting == page.settings.delver then return row end
		end
	end
	local function register()
		page = { buttons = {}, settings = {}, rows = {}, sliders = {}, checkboxes = {} }
		SettingsPage.Register()
		return page
	end
	register()
	check(#page.buttons == 4 and page.buttons[1].title == "Preview" and page.buttons[2].buttonText == "Write your note"
		and page.buttons[3].title == "JiberishUI Icons" and page.buttons[4].title == "Forever Dungeon Routes"
		and page.buttons[3].buttonText == "Get the addon",
		"options: Preview first, Write your note; neither addon installed, a Get the addon button each")
	local writeNote = page.buttons[2]
	table.remove(page.buttons, 1)
	table.remove(page.buttons, 1)
	addon.settings.jiberish, game.loaded.JiberishIcons = false, true
	check(delverRow().max == 5, "options: Jiberish class icons off, the slider has the addon's 5 icons only")
	addon.settings.jiberish = true
	page.onLayout(nil, {})
	check(delverRow().max == 5, "options: another page drawn, this slider left alone")
	page.onLayout(nil, page.layout)
	check(delverRow().max == #Sketch.DELVERS, "options: box on, the page drawn again: the slider has the Jiberish styles")
	game.loaded.JiberishIcons = false
	page.onLayout(nil, page.layout)
	check(delverRow().max == 5, "options: box on but Jiberish not loaded: the game's icons only")
	addon.settings.jiberish = false
	check(page.settings.delver.default == 1 and page.settings.delver.label == "Delver"
		and page.settings.jiberish.default == false and page.settings.jiberish.label == "Jiberish class icons",
		"options: the dot and no Jiberish by default")
	local previewed = 0
	addon.Panel.Preview = function() previewed = previewed + 1 end
	for _, key in ipairs({ "estimate", "caveman", "routeColor", "startColor", "guessColor", "bossIcon", "delver", "jiberish",
		"bossIconSize", "delverSize", "textSize", "tipsFont", "fieldNote", "fieldNoteChoice", "compact", "compactTurns" }) do
		page.settings[key].callback()
	end
	check(previewed == 16, "options: each change shows the preview")
	check(page.settings.estimate.default == true and page.settings.estimate.label == "Guess where you are",
		"options: Guess where you are on by default")
	local compactSetting, turnsSetting = page.settings.compact, page.settings.compactTurns
	local turnsBox = page.checkboxes[turnsSetting]
	compactSetting.GetValue = function() return true end
	check(compactSetting.label == "Compact" and compactSetting.default == false and turnsSetting.label == "Turns"
		and turnsSetting.default == true and turnsBox.parent == page.checkboxes[compactSetting] and turnsBox.shown(),
		"options: Compact off by default; Turns on, under Compact")
	check(page.settings.textSize.default == 13 and page.settings.textSize.label == "Text size"
		and page.sliders[page.settings.textSize].low == 9 and page.sliders[page.settings.textSize].high == 20
		and page.sliders[page.settings.textSize].step == 1, "options: Text size, the game's 13 points by default, 9 to 20 by 1")
	check(page.settings.bossIconSize.default == 24 and page.settings.bossIconSize.label == "Boss icon size"
		and page.settings.delverSize.default == 32 and page.settings.delverSize.label == "Delver size",
		"options: the icon sizes, 24 and 32 by default")
	local order = {}
	for position, row in ipairs(page.rows) do
		if row.setting then order[row.setting] = position end
	end
	check(order[page.settings.bossIconSize] == order[page.settings.bossIcon] + 1
		and order[page.settings.delverSize] == order[page.settings.delver] + 1
		and page.sliders[page.settings.bossIconSize].low == 12 and page.sliders[page.settings.delverSize].high == 48
		and page.sliders[page.settings.delverSize].step == 2,
		"options: each size slider right under its icon slider, 12 to 48 by 2")
	check(page.settings.bossIcon.default == 1 and Sketch.BOSS_ICONS[1].name == "Boss" and #Sketch.BOSS_ICONS == 4,
		"options: Boss, Dungeon, Skull and Cross, Boss by default")
	local popup
	addon.Popup = { Show = function(options) popup = options end }
	page.buttons[1].onClick()
	check(popup.copyText == "https://www.curseforge.com/wow/addons/jiberish-fabled-icons" and popup.buttons[1].reload == true,
		"options: the button shows the link to copy and a Reload")
	page.buttons[2].onClick()
	check(popup.copyText == "https://www.curseforge.com/wow/addons/forever-dungeon-routes", "options: the routes addon's link")
	game.installed.JiberishIcons = true
	register()
	check(#page.buttons == 3 and page.buttons[3].title == "Forever Dungeon Routes", "options: Jiberish installed, no button for it")
	game.installed.ForeverDungeonRoutes = true
	register()
	check(#page.buttons == 2 and page.buttons[1].title == "Preview", "options: both installed, Preview and Write your note")

	-- Brann's note in Options: on by default, the Note slider, and a line of your own
	local FieldNotes = addon.FieldNotes
	check(page.settings.fieldNote.default == true and page.settings.fieldNote.label == "Brann's note"
		and page.settings.fieldNoteChoice.default == 1 and page.sliders[page.settings.fieldNoteChoice].high == FieldNotes.ChoiceCount(),
		"options: Brann's note on, the Note slider from the dungeon lore to Your own")
	check(FieldNotes.ChoiceLabel(1) == "Dungeon lore" and FieldNotes.ChoiceLabel(2) == "Bring it back"
		and FieldNotes.ChoiceLabel(FieldNotes.ChoiceCount()) == "Your own", "options: what the Note slider's stops are called")
	check(page.settings.tipsFont.default == 1 and page.sliders[page.settings.tipsFont].high == 4
		and Panel.TIPS_FONTS[1].name == "Friz Quadrata" and Panel.TIPS_FONTS[2].file == "Fonts\\MORPHEUS.TTF",
		"options: Tips font, Morpheus first of four")
	local setTo
	_G.Settings.SetValue = function(variable, value) setTo = variable .. "=" .. value end
	writeNote.onClick()
	check(popup.editText == "" and popup.maxLetters == 120 and popup.buttons[1].text == "Save" and popup.buttons[2].text == "Cancel",
		"options: Write your note, a line to type of 120 letters at most, Save and Cancel")
	check(popup.buttons[1].onClick("   ") == false and addon.settings.fieldNoteText == nil and setTo == nil,
		"options: an empty note is not kept")
	check(popup.buttons[1].onClick("  Mind the gap.  ") == true and addon.settings.fieldNoteText == "Mind the gap."
		and setTo == "DungeonsDirections_fieldNoteChoice=" .. FieldNotes.ChoiceCount(),
		"options: a note saved, the slider moved to Your own")
	addon.settings.fieldNoteText = nil
	_G.Settings = nil
end

do
	-- run records: a finished run saved on the realm clock, sealed; a hand edit breaks the seal
	local records = { settings = {} }
	assert(loadfile("Code/RunRecords.lua"))("DungeonsDirections", records)
	local RunRecords = records.RunRecords
	local clock = { realm = 50000, here = 1000 }
	local done, finished = {}, nil
	local stops = { { kind = "boss", name = "First" }, { kind = "optional", name = "Side" }, { kind = "boss", name = "Last" } }
	local routeMap = {
		currentKey = "test",
		GetRunTimes = function() return 1000, finished end,
		GetActiveRoute = function() return { stops = stops } end,
		IsStopDone = function(_, _, _, index) return done[index] == true end,
		GetStopName = function(_, stop) return stop.name end,
	}
	records.Guide = { RouteMap = function() return routeMap end }
	local savedTime, savedServer = _G.time, _G.GetServerTime
	_G.time = function() return clock.here end
	_G.GetServerTime = function() return clock.realm end
	_G.UnitName = function() return "Hero" end
	_G.GetRealmName = function() return "Forever" end
	_G.GetNumGroupMembers = function() return 0 end
	_G.GetBuildInfo = function() return "1.0.0", "12345" end
	RunRecords.Update()
	check(records.settings.openRuns["Hero-Forever"].started == 50000, "run records: a run on the realm clock from its start")
	clock.realm, clock.here = clock.realm + 300, clock.here + 300
	done[1] = true
	RunRecords.Update()
	clock.realm, clock.here = clock.realm + 600, clock.here + 9999 -- the computer clock moved: not counted
	done[3], finished = true, clock.here
	RunRecords.Update()
	local record = records.settings.runs[1]
	check(record and record.finished - record.started == 900 and #record.kills == 2 and record.kills[1].at == 50300
		and record.group == 1 and record.build == "1.0.0.12345" and records.settings.openRuns["Hero-Forever"] == nil,
		"run records: the finished run saved, timed by the realm clock, with its kills")
	check(RunRecords.IsSealed(record) and RunRecords.Best("test") == 900, "run records: sealed, the best time")
	record.finished = record.finished - 100
	check(not RunRecords.IsSealed(record) and RunRecords.Best("test") == nil, "run records: an edited record is left out")
	routeMap.GetRunTimes = function() return 5000, 5100 end
	RunRecords.Update()
	check(#records.settings.runs == 1, "run records: a run already over when first seen is not timed")
	_G.time, _G.GetServerTime = savedTime, savedServer
end

-- The guess on a floor map: MapPointAt along a step over two floors (stairs: the nearer end).
do
	local D = addon.Directions
	local trail = {}
	local function add(floor, u, v, piece)
		local east, north = D.ToGround(nil, u, v, 1002, 668)
		trail[#trail + 1] = { floor = floor, u = u, v = v, east = east, north = north, inYards = false, piece = piece }
	end
	add(1, 0, 0, 1) add(1, 0.05, 0, 1) add(1, 0.1, 0, 1) add(2, 0.5, 0.5, 2) add(2, 0.5, 0.6, 2)
	local shape = D.LegShape(trail, nil, { index = 5, east = trail[5].east, north = trail[5].north }, function() return nil end)
	local floor, u, v = D.MapPointAt(shape, 0)
	check(floor == 1 and u == 0 and v == 0, "map point: the start")
	floor, u = D.MapPointAt(shape, 50)
	check(floor == 1 and math.abs(u - 0.0499) < 0.001, "map point: halfway along the first floor")
	floor, u, v = D.MapPointAt(shape, 101)
	check(floor == 2 and u == 0.5 and math.abs(v - 0.5012) < 0.001, "map point: past the stairs, on the next floor")
	floor, u, v = D.MapPointAt(shape, 1000)
	check(floor == 2 and v == 0.6, "map point: beyond the step, its end")
end

-- Maraudon and Stratholme: the first room named tells the door; the built-in routes switch to it.
do
	local game = { handlers = nil }
	_G.GetLocale = function() return "enUS" end
	_G.GetInstanceInfo = function() return "x", "party", 1, "", 5, 0, false, nil end
	_G.GetMinimapZoneText = function() return "" end
	_G.time = function() return 1000 end
	_G.CreateFrame = function()
		return { SetScript = function(_, _, handler) game.handlers = handler end, RegisterEvent = function() end }
	end
	local doors = { RouteData = {} }
	assert(loadfile("Code/RouteData.lua"))("DungeonsDirections", doors)
	for _, file in ipairs({ "Dungeons", "Floors", "DefaultRoutes", "Rooms", "Pictures" }) do
		assert(loadfile("Code/Routes/" .. file .. ".lua"))("DungeonsDirections", doors)
	end
	assert(loadfile("Code/BuiltInRoutes.lua"))("DungeonsDirections", doors)
	assert(loadfile("Code/Directions.lua"))("DungeonsDirections", doors)
	local routes = doors.BuiltInRoutes
	local room
	routes.Room.Get = function() return room end
	local placed, refreshed = nil, 0
	doors.Guide = { RouteMap = function() return routes end, RoomName = function() return room and room.name end,
		FollowKills = function() end }
	doors.Progress = { Reset = function() end, PlaceInRoom = function(name) placed = name end }
	doors.Panel = { Refresh = function() refreshed = refreshed + 1 end }
	assert(loadfile("Code/Entrances.lua"))("DungeonsDirections", doors)
	local Entrances = doors.Entrances
	local function roomNamed(key, name)
		for _, each in ipairs(doors.RouteData.Rooms[key]) do
			if each.name == name then return each end
		end
	end
	local function sideOf(key, name)
		local route = Entrances.RouteForRoom(key, name)
		return route and route.id
	end
	check(sideOf("maraudon", "Foulspore Cavern") == "default:orange", "doors: Foulspore Cavern is the orange side")
	check(sideOf("maraudon", "The Wicked Grotto") == "default:purple", "doors: The Wicked Grotto is the purple side")
	check(sideOf("maraudon", "Zaetar's Grave") == nil, "doors: a room both sides reach tells nothing")
	check(sideOf("stratholme", "King's Square") == "default:living", "doors: King's Square is the living side")
	check(sideOf("stratholme", "Elders' Square") == "default:undead", "doors: Elders' Square is the undead side")
	check(Entrances.Doors("deadmines") == nil and Entrances.Doors("diremaulnorth") == nil, "doors: other dungeons have none")

	-- a run in Maraudon: in by the orange door, the purple route active
	_G.DungeonsDirectionsRunDB = { key = "maraudon", started = 1000, killed = {} }
	routes.currentKey = "maraudon"
	local switched
	routes:On("ROUTE_CHANGED", function(key) switched = key end)
	check(routes:GetActiveRoute("maraudon").id == "default:purple", "doors: the first route before a room tells")
	Entrances.Entered()
	local note = Entrances.Note("maraudon", routes:GetActiveRoute("maraudon"), 1, true)
	check(note and note:find("start at the Purple side", 1, true) and note:find("they switch to it", 1, true),
		"doors: the first page says where the directions start (" .. tostring(note) .. ")")
	room = roomNamed("maraudon", "Poison Falls")
	Entrances.RoomChanged()
	check(switched == nil, "doors: a room that tells nothing keeps the route")
	room = roomNamed("maraudon", "Foulspore Cavern")
	Entrances.RoomChanged()
	check(switched == "maraudon" and routes:GetActiveRoute("maraudon").id == "default:orange",
		"doors: Foulspore Cavern switches to the orange route")
	check(placed == "Foulspore Cavern" and refreshed == 1, "doors: the guess starts in that room")
	note = Entrances.Note("maraudon", routes:GetActiveRoute("maraudon"), 1, true)
	check(note and note:find("You came in at the Orange side (Foulspore Cavern)", 1, true), "doors: the first page says so")
	check(Entrances.Note("maraudon", routes:GetActiveRoute("maraudon"), 2, true) == nil, "doors: only on the first page")
	switched = nil
	room = roomNamed("maraudon", "The Wicked Grotto")
	Entrances.RoomChanged()
	check(switched == nil, "doors: told once per entry")
	-- a new run starts on the first route again
	_G.DungeonsDirectionsRunDB = { key = "maraudon", started = 2000, killed = {} }
	check(routes:GetActiveRoute("maraudon").id == "default:purple", "doors: a new run starts on the first route")
	-- a boss already down: the side stays
	local purple = routes:GetActiveRoute("maraudon")
	for _, stop in ipairs(purple.stops) do
		if stop.encounters then
			_G.DungeonsDirectionsRunDB.killed[stop.encounters[1]] = true
			break
		end
	end
	room = nil
	Entrances.Entered()
	room = roomNamed("maraudon", "Foulspore Cavern")
	Entrances.RoomChanged()
	check(switched == nil, "doors: after a kill the route stays")
	local ahead = Entrances.Note("stratholme", routes:GetActiveRoute("stratholme"), 1, false)
	check(ahead and ahead:find("Inside, they follow", 1, true) ~= nil,
		"doors: read ahead from the list, the first page says what happens inside")
	_G.CreateFrame, _G.DungeonsDirectionsRunDB = nil, nil
end

-- The guess as the player dot on the map of Forever Dungeon Routes.
do
	local savedHook = _G.hooksecurefunc
	_G.hooksecurefunc = function(t, name, fn)
		local original = t[name]
		t[name] = function(...) original(...) fn(...) end
	end
	local real -- the game's (or the route map locator's) position, nil inside dungeons
	local map = { MapView = { UpdateGroup = function() end } }
	function map:LocatePlayer() return "dm", real and 7, real and 0.3, real and 0.3 end
	function map:GetUnitWorldPosition() return real end
	_G.ForeverDungeonRoutes = map
	local marker = { settings = { estimate = true } }
	local estimate = { yards = 10, tight = false }
	local stepKey = "dm"
	marker.Progress = { Estimate = function() return estimate end }
	marker.Guide = { Describe = function() return { key = stepKey, shape = {} } end }
	marker.Directions = { MapPointAt = function(_, yards) return 3, yards / 100, 0.5 end }
	assert(loadfile("Code/RouteMapMarker.lua"))("DungeonsDirections", marker)
	marker.RouteMapMarker.Attach(map)
	local key, floor, u, v = map:LocatePlayer()
	check(key == "dm" and floor == 3 and u == 0.1 and v == 0.5, "route map dot: the guess where the game gives no position")
	local alpha
	local view = { player = { IsShown = function() return true end, SetAlpha = function(_, value) alpha = value end } }
	map.MapView.UpdateGroup(view)
	check(alpha == 0.5, "route map dot: faint while the guess is wide")
	estimate.tight = true
	map:LocatePlayer()
	map.MapView.UpdateGroup(view)
	check(alpha == 1, "route map dot: full once it is close")
	real = 1
	key, floor = map:LocatePlayer()
	check(floor == 7, "route map dot: a real position wins")
	real = nil
	marker.settings.routeMapMarker = false
	key, floor = map:LocatePlayer()
	check(floor == nil, "route map dot: off in Options")
	marker.settings.routeMapMarker = nil
	stepKey = "other"
	key, floor = map:LocatePlayer()
	check(floor == nil, "route map dot: not for another dungeon")
	local savedPrint = _G.print
	_G.print = function() end
	marker.Guide.Describe = function() error("boom") end
	key, floor = map:LocatePlayer()
	_G.print = savedPrint
	check(key == "dm" and floor == nil, "route map dot: an error switches it off, the map runs on")
	_G.ForeverDungeonRoutes, _G.hooksecurefunc = nil, savedHook
end

-- The controller key bar under the window: shown while the window has the
-- focus, hidden once it loses it (Leave sets the prompts again, which shows it).
do
	local FakeFrame = {}
	FakeFrame.__index = FakeFrame
	local frames = {}
	local function NewFrame(kind, parent)
		local frame = setmetatable({ kind = kind, parent = parent, scripts = {}, shown = true }, FakeFrame)
		frames[#frames + 1] = frame
		return frame
	end
	local function Nothing() end
	for _, name in ipairs({ "SetPoint", "ClearAllPoints", "SetText", "SetAtlas", "SetAllPoints", "SetSize",
		"SetFrameStrata", "SetColorTexture", "RegisterEvent", "EnableGamePadButton", "SetWidth", "SetHeight" }) do
		FakeFrame[name] = Nothing
	end
	function FakeFrame:Show() self.shown = true; if self.scripts.OnShow then self.scripts.OnShow(self) end end
	function FakeFrame:Hide() self.shown = false; if self.scripts.OnHide then self.scripts.OnHide(self) end end
	function FakeFrame:SetShown(shown) if shown then self:Show() else self:Hide() end end
	function FakeFrame:IsShown() return self.shown end
	function FakeFrame:IsMouseOver() return false end
	function FakeFrame:GetChildren() end
	function FakeFrame:GetScript(name) return self.scripts[name] end
	function FakeFrame:SetScript(name, handler) self.scripts[name] = handler end
	function FakeFrame:HookScript(name, handler)
		local before = self.scripts[name]
		self.scripts[name] = function(...) if before then before(...) end handler(...) end
	end
	function FakeFrame:CreateTexture() return NewFrame("Texture") end
	function FakeFrame:CreateFontString()
		local text = NewFrame("FontString")
		self.isLegend = true
		function text:SetText(value) self.text = value end
		function text:GetStringWidth() return #(self.text or "") * 7 end
		return text
	end

	local names = { "CreateFrame", "C_Timer", "InputUtil", "hooksecurefunc", "GamepadMode", "UIErrorsFrame" }
	local saved = {}
	for _, name in ipairs(names) do saved[name] = _G[name] end
	_G.CreateFrame = function(kind, _, parent) return NewFrame(kind or "Frame", parent) end
	_G.C_Timer = { After = function(_, callback) callback() end }
	_G.InputUtil = { IsGamepadUIEnabled = function() return true end }
	_G.hooksecurefunc = Nothing
	_G.GamepadMode, _G.UIErrorsFrame = nil, nil

	local focusAddon = {}
	assert(loadfile("Code/KeyLegend.lua"))("DungeonsDirections", focusAddon)
	assert(loadfile("Code/ControllerFocus.lua"))("DungeonsDirections", focusAddon)
	local window = NewFrame("Frame")
	window.shown = false
	local focus = focusAddon.ControllerFocus.New(window)
	local legend
	for _, frame in ipairs(frames) do if frame.isLegend then legend = frame end end
	window:Show()
	check(legend and legend.shown, "controller focus: the key bar shows while the window has the focus")
	focus.SetFocused(false)
	check(legend and not legend.shown, "controller focus: the key bar hides when the window loses the focus")

	for _, name in ipairs(names) do _G[name] = saved[name] end
end

-- The popup closed in a fight. The game's frames as far as the popup needs them: a frame with a
-- secure child is protected (API ScriptRegion:IsProtected), and in a fight the game blocks addon
-- code that shows, hides or places a protected frame, or sets or clears override bindings: the
-- call does nothing (ADDON_ACTION_BLOCKED). blocked lists those calls.
do
	local names = { "UIParent", "CreateFrame", "InCombatLockdown", "ClearOverrideBindings", "InputUtil",
		"SetOverrideBindingClick", "SecureHandlerWrapScript", "DungeonsDirectionsPopupButton1",
		"DungeonsDirectionsPopupButton2", "DungeonsDirectionsPopupButton3", "DungeonsDirectionsPopupReload",
		"DungeonsDirectionsPopup" }
	local saved = {}
	for _, name in ipairs(names) do saved[name] = _G[name] end

	local inCombat, blocked, widgets = false, {}, {}
	-- key -> { owner = the frame that set it, buttonName = the button it clicks }
	local bindings, reloads = {}, 0
	local function allowedOutOfFight(method)
		if inCombat then
			blocked[#blocked + 1] = method
			return false
		end
		return true
	end
	local function clearBindings(owner)
		for key, binding in pairs(bindings) do
			if binding.owner == owner then bindings[key] = nil end
		end
	end
	local function isProtected(widget)
		if widget.secure then return true end
		for _, child in ipairs(widget.children) do
			if isProtected(child) then return true end
		end
		return false
	end
	local function allowed(widget, method)
		if inCombat and isProtected(widget) then
			blocked[#blocked + 1] = method
			return false
		end
		return true
	end
	local methods = {}
	-- secure: explicitly protected, made from a Secure... template.
	local function newWidget(parent, secure)
		local widget = setmetatable({ shown = true, children = {}, scripts = {}, events = {}, attributes = {},
			secure = secure }, { __index = methods })
		if parent then parent.children[#parent.children + 1] = widget end
		widgets[#widgets + 1] = widget
		return widget
	end
	function methods:Show() if allowed(self, "Show") then self.shown = true end end
	function methods:Hide()
		if not allowed(self, "Hide") or not self.shown then return end
		self.shown = false
		if self.scripts.OnHide then self.scripts.OnHide(self) end
	end
	function methods:SetShown(shown) if shown then self:Show() else self:Hide() end end
	function methods:IsShown() return self.shown end
	for _, method in ipairs({ "SetPoint", "ClearAllPoints", "SetSize", "SetWidth", "SetHeight", "SetAllPoints" }) do
		methods[method] = function(self) allowed(self, method) end
	end
	function methods:SetScript(name, handler) self.scripts[name] = handler end
	function methods:GetName() return self.name end
	function methods:SetAttribute(name, value) self.attributes[name] = value end
	function methods:RegisterEvent(event) self.events[event] = true end
	function methods:UnregisterEvent(event) self.events[event] = nil end
	function methods:SetText(text) self.text = text end
	function methods:GetText() return self.text end
	function methods:SetFocus() self.focused = true end
	function methods:ClearFocus() self.focused = false end
	function methods:CreateFontString() return newWidget(self) end
	function methods:CreateTexture() return newWidget(self) end
	-- any other widget method does nothing (fields such as controllerIcon stay nil)
	setmetatable(methods, { __index = function(_, key)
		if key:match("^%u") then return function() end end
	end })

	_G.UIParent = newWidget()
	_G.CreateFrame = function(_, name, parent, template)
		local widget = newWidget(parent, template ~= nil and template:find("Secure", 1, true) ~= nil)
		if name then
			widget.name = name
			_G[name] = widget
		end
		return widget
	end
	_G.InCombatLockdown = function() return inCombat end
	_G.SetOverrideBindingClick = function(owner, _, key, buttonName)
		if allowedOutOfFight("SetOverrideBindingClick") then bindings[key] = { owner = owner, buttonName = buttonName } end
	end
	_G.ClearOverrideBindings = function(owner)
		if allowedOutOfFight("ClearOverrideBindings") then clearBindings(owner) end
	end
	-- The game's secure wraps (SecureHandlers.lua:267-290 and 602, forever branch): the snippet
	-- runs before the frame's own click, in a fight only on a protected frame, and there its owner
	-- (the header) clears its bindings, in a fight too.
	_G.SecureHandlerWrapScript = function(frame, script, header, preBody)
		assert(not inCombat, "SecureHandlerWrapScript in a fight")
		assert(header.secure, "Header frame must be explicitly protected")
		local ownScript = frame.scripts[script]
		frame.scripts[script] = function(self, ...)
			if not inCombat or self.secure then
				local snippet = assert(loadstring(preBody))
				setfenv(snippet, { owner = { ClearBindings = function() clearBindings(header) end } })
				if snippet() == false then return end
			end
			if ownScript then ownScript(self, ...) end
		end
	end
	_G.InputUtil = nil
	-- A click by the player; the secure Reload's own click runs its /reload macro.
	local function click(button)
		if button.scripts.PreClick then button.scripts.PreClick(button, "LeftButton", false) end
		if button.scripts.OnClick then
			button.scripts.OnClick(button, "LeftButton", false)
		elseif button.attributes.macrotext == "/reload" then
			reloads = reloads + 1
		end
	end
	-- A controller button pressed: it clicks the button bound to it, if any.
	local function press(key)
		local binding = bindings[key]
		if binding then click(_G[binding.buttonName]) end
	end
	local function endFight()
		inCombat = false
		for _, widget in ipairs(widgets) do
			if widget.events.PLAYER_REGEN_ENABLED then widget.scripts.OnEvent(widget, "PLAYER_REGEN_ENABLED") end
		end
	end

	local popupAddon = {}
	assert(loadfile("Code/Popup.lua"))("DungeonsDirections", popupAddon)
	local Popup = popupAddon.Popup
	local savedNote
	Popup.Show({ text = "Your note under the turns:", editText = "old", maxLetters = 120,
		buttons = { { text = "Save", onClick = function(typed) savedNote = typed end }, { text = "Cancel" } } })
	local popup = Popup.frame
	inCombat = true
	popup.editBox:SetText("new")
	popup.buttons[1].scripts.OnClick(popup.buttons[1])
	check(#blocked == 0, "popup: Save in a fight calls nothing the game blocks (" .. table.concat(blocked, ", ") .. ")")
	check(savedNote == "new", "popup: Save in a fight saves what was typed")
	check(popup.editBox.focused == false, "popup: closed in a fight, its line lets the keys go")
	endFight()
	check(#blocked == 0 and not popup.shown, "popup: closed in a fight, it closes when the fight ends")

	Popup.Show({ text = "To get", copyText = "https://example", buttons = { { text = "Reload", reload = true },
		{ text = "Close" } } })
	inCombat = true
	popup.editBox.scripts.OnEscapePressed(popup.editBox)
	Popup.Show({ text = "second", buttons = { { text = "Close" } } })
	endFight()
	check(#blocked == 0 and popup.shown and popup.buttons[1].text == "Close",
		"popup: Escape in a fight, another asked for: closed, then the new one opens")

	Popup.Hide()
	check(not popup.shown, "popup: closed out of a fight, it closes at once")

	-- With the controller, A clicks the first button and B the last. B or a click closing it in a
	-- fight lets them go at once: A (often Jump) no longer reloads.
	_G.InputUtil = { IsGamepadUIEnabled = function() return true end }
	local reloadClose = { text = "To get", buttons = { { text = "Reload", reload = true }, { text = "Close" } } }
	Popup.Show(reloadClose)
	press("PAD1")
	check(reloads == 1, "popup: with the controller, A clicks Reload")
	for _, closeWith in ipairs({ "B", "a click on Close" }) do
		reloads, blocked = 0, {}
		Popup.Show(reloadClose)
		inCombat = true
		if closeWith == "B" then press("PAD2") else click(popup.buttons[1]) end
		press("PAD1")
		check(reloads == 0 and #blocked == 0, "popup: closed with " .. closeWith .. " in a fight, A no longer reloads")
		endFight()
		check(not popup.shown and #blocked == 0, "popup: closed with " .. closeWith .. " in a fight, closed after it")
	end

	for _, name in ipairs(names) do _G[name] = saved[name] end
end

print(("%d passed, %d failed"):format(passes, failures))
if failures > 0 then os.exit(1) end
