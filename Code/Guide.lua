local _, addon = ...

-- Which stop of the dungeon's route comes next, and what to read for it. The route, the dungeon the
-- player is in and the bosses down come from Forever Dungeon Routes when installed (its global
-- ForeverDungeonRoutes), else from the routes built in (BuiltInRoutes.lua); this file only reads them.
-- The step follows the kills: the first stop after the last one ticked off.
-- Previous and Next look at other steps until the next kill.
-- The dungeon list (Panel.lua) picks another dungeon to read ahead (Guide.Pick): its route from the
-- first stop, in a key of our own. The route map's own dungeon (its currentKey, the one you are in)
-- is never changed.

local Guide = {}
addon.Guide = Guide

local MAP_WIDTH, MAP_HEIGHT = 1002, 668 -- the route map's floor maps, in pixels

local shownStep          -- step picked with Previous/Next, nil: follow the kills
local chosen = false     -- shownStep was set with Here: the guess counts on it as on the step from the kills
local runBackStep        -- after a death, re-entering: this step reads from the entrance (run back)
local pickedKey          -- the dungeon picked in the list to read ahead, nil: the one you are in
local trails = setmetatable({}, { __mode = "k" }) -- [route] = { trail, matches }

-- Forever Dungeon Routes when installed (the route you picked there, its route map), else the routes
-- built in (BuiltInRoutes.lua).
function Guide.RouteMap()
	return _G.ForeverDungeonRoutes or addon.BuiltInRoutes
end

local function routeOf(key)
	local routeMap = Guide.RouteMap()
	return key and routeMap and routeMap:GetActiveRoute(key)
end

-- The dungeons that have a route, by level: { key, name, low, high, fits }, low and high the levels
-- the dungeon is for (from the route data), fits whether your level is one of them. myLevelOnly:
-- only those that fit.
function Guide.Dungeons(myLevelOnly)
	local routeMap = Guide.RouteMap()
	local playerLevel = UnitLevel("player")
	local dungeons = {}
	for _, dungeon in ipairs(routeMap and routeMap.Dungeons or {}) do
		local route = routeOf(dungeon.key)
		if route and #route.stops > 0 then
			local low, high = dungeon.levels and dungeon.levels[1], dungeon.levels and dungeon.levels[2]
			local fits = low ~= nil and playerLevel >= low and playerLevel <= (high or low)
			if fits or not myLevelOnly then
				dungeons[#dungeons + 1] = { key = dungeon.key, name = routeMap:GetKeyName(dungeon.key), low = low,
					high = high or low, fits = fits }
			end
		end
	end
	table.sort(dungeons, function(first, second)
		if first.low ~= second.low then return (first.low or math.huge) < (second.low or math.huge) end
		if first.high ~= second.high then return (first.high or math.huge) < (second.high or math.huge) end
		return first.name < second.name
	end)
	return dungeons
end

-- The dungeon the window opens on outside a dungeon: the one picked last, else the first that fits
-- your level, else the first of the list.
local function dungeonToOpenOn()
	local lastPicked = addon.settings and addon.settings.lastDungeon
	if routeOf(lastPicked) then return lastPicked end
	local dungeons = Guide.Dungeons()
	for _, dungeon in ipairs(dungeons) do
		if dungeon.fits then return dungeon.key end
	end
	return dungeons[1] and dungeons[1].key
end

-- The dungeon the window shows: the one picked in the list, else the one the player is in, else the
-- one the route map shows, else the one to open on.
function Guide.CurrentKey()
	local routeMap = Guide.RouteMap()
	if not routeMap then return nil end
	if pickedKey then return pickedKey end
	if routeMap.currentKey then return routeMap.currentKey end
	return routeMap.Window and routeMap.Window.GetShownKey and routeMap.Window:GetShownKey() or dungeonToOpenOn()
end

-- Picks a dungeon in the list: its route is read from its first stop. Picking the dungeon you are in
-- goes back to it, at the step after the last boss down.
function Guide.Pick(key)
	local routeMap = Guide.RouteMap()
	pickedKey = key ~= (routeMap and routeMap.currentKey) and key or nil
	shownStep, chosen = nil, false
	if addon.settings then addon.settings.lastDungeon = key end
end

-- The route map says the dungeon you are in changed (and once at login). Returns "entered" when you
-- came into a dungeon: the window opens on it, whatever was picked in its list; "left" when you
-- came out of one: the window closes; nil for a wing found later or no change.
local inside = false
function Guide.DungeonChanged()
	local routeMap = Guide.RouteMap()
	local insideKey = routeMap and routeMap.currentKey
	local wasInside = inside
	inside = insideKey ~= nil
	if insideKey then Guide.Pick(insideKey) end
	if inside and not wasInside then return "entered" end
	if wasInside and not inside then return "left" end
	return nil
end

-- Whether the window reads a dungeon picked in the list, not the one you are in: nothing of where
-- you are (the room, the guess) counts for it.
function Guide.Reading()
	return pickedKey ~= nil
end

local function trailOf(route)
	local cached = trails[route]
	if not cached then
		local routeMap = Guide.RouteMap()
		local width, height = routeMap.MAP_W or MAP_WIDTH, routeMap.MAP_H or MAP_HEIGHT
		local trail = addon.Directions.BuildTrail(route, routeMap.Floors, width, height)
		cached = { trail = trail, matches = addon.Directions.MatchStops(trail, route, routeMap.Floors, width, height),
			legs = {}, runBackLegs = {} } -- [step] = { lines, lineYards, shape }, worked out once
		trails[route] = cached
	end
	return cached
end

-- The first stop after the last one done; the first stop before any kill, the last after all. A
-- dungeon picked to read ahead starts at its first stop.
local function stepFromKills(key, route)
	if pickedKey then return 1 end
	local routeMap = Guide.RouteMap()
	local lastDone = 0
	for index = 1, #route.stops do
		if routeMap:IsStopDone(key, route, index) then lastDone = index end
	end
	return math.min(lastDone + 1, #route.stops)
end

function Guide.Step()
	local key = Guide.CurrentKey()
	local route = routeOf(key)
	if not route or #route.stops == 0 then return nil end
	if shownStep and shownStep <= #route.stops then return shownStep end
	return stepFromKills(key, route)
end

function Guide.Move(offset)
	local key = Guide.CurrentKey()
	local route = routeOf(key)
	local step = Guide.Step()
	if not step then return end
	shownStep = math.max(1, math.min(#route.stops, step + offset))
	if shownStep == stepFromKills(key, route) then shownStep = nil end
	chosen, runBackStep = false, nil
end

function Guide.FollowKills()
	shownStep, chosen = nil, false
end

-- Here on a boss read ahead: that boss is the one you walk to now, from the stop before it, and the
-- guess counts on it; the next kill follows the kills again.
function Guide.Choose(step)
	local key = Guide.CurrentKey()
	local route = routeOf(key)
	if not route then return end
	shownStep = math.max(1, math.min(#route.stops, step))
	chosen = shownStep ~= stepFromKills(key, route)
	if not chosen then shownStep = nil end
	runBackStep = nil
end

-- After a death: you come back in at the entrance, so the step you are on reads from there (run
-- back) until a kill, Here or another step.
function Guide.StartRunBack()
	runBackStep = not pickedKey and Guide.Step() or nil
end

function Guide.EndRunBack()
	runBackStep = nil
end

function Guide.RunningBack()
	return runBackStep ~= nil and not pickedKey and Guide.Step() == runBackStep
end

-- Forgets the lines worked out for routes that changed (the route editor changes them in place).
function Guide.ForgetRoutes()
	for route in pairs(trails) do trails[route] = nil end
end

-- false while Previous or Next shows another step than the kills say (Here keeps it true)
function Guide.FollowingKills()
	return shownStep == nil or chosen
end

-- When the run in this dungeon started (time()), as the route map keeps it; a new run, a new time.
function Guide.RunStarted()
	local routeMap = Guide.RouteMap()
	if not (routeMap and routeMap.currentKey and routeMap.GetRunTimes) then return nil end
	return (routeMap:GetRunTimes(routeMap.currentKey))
end

-- The run you are in: when it started and, once its last boss is down, when it finished (time()).
-- Outside, the run you left a short while ago (a death: the clock goes on while you run back).
-- Nil with no run, and while the window reads a dungeon picked in its list.
function Guide.RunTimes()
	local routeMap = Guide.RouteMap()
	if not routeMap then return nil end
	if not routeMap.currentKey then
		-- outside, the window reads the dungeon you left as one picked in its list
		if not routeMap.GetLeftRun then return nil end
		local leftKey, started, finished = routeMap:GetLeftRun()
		if pickedKey and pickedKey ~= leftKey then return nil end
		return started, finished
	end
	if pickedKey or not routeMap.GetRunTimes then return nil end
	local started, finished = routeMap:GetRunTimes(routeMap.currentKey)
	return started, finished
end

-- The time in a run as the window's clock shows it: "4:05", past an hour "1:04:05", from "started"
-- to "finished" (the last boss down: the time stays) or to "now"; "--:--" with no run.
function Guide.RunTimeText(started, finished, now)
	if not started then return "--:--" end
	local seconds = math.max(0, (finished or now) - started)
	local hours, minutes = math.floor(seconds / 3600), math.floor(seconds / 60) % 60
	if hours > 0 then return ("%d:%02d:%02d"):format(hours, minutes, seconds % 60) end
	return ("%d:%02d"):format(minutes, seconds % 60)
end

-- The name of the room the player is in, as the route's rooms are named; nil: none known.
function Guide.RoomName()
	local routeMap = Guide.RouteMap()
	local room = routeMap and routeMap.Room and routeMap.Room:Get()
	return room and routeMap.LocText(room, "name")
end

local function roomName(key)
	local routeMap = Guide.RouteMap()
	return function(floor, u, v)
		local room = routeMap.Room and routeMap.Room:At(key, floor, u, v)
		return room and routeMap.LocText(room, "name")
	end
end

-- The step of a dungeon's route: the dungeon, the step, the stop, the lines to walk there with the
-- yards of each, their drawing (shape, nil with no route line), the stop's note and the room the
-- player is in. With runBack, the walk is from the entrance (after a death), not from the stop before.
local function describe(key, step, runBack)
	local route = routeOf(key)
	if not (route and step and route.stops[step]) then return nil end
	local routeMap = Guide.RouteMap()
	local stop = route.stops[step]
	local cached = trailOf(route)
	local legs = runBack and cached.runBackLegs or cached.legs
	local fromMatch = not runBack and cached.matches[step - 1] or nil
	local leg = legs[step]
	if not leg then
		leg = {}
		if #cached.trail > 0 then
			local roomAt = routeMap.Room and roomName(key)
			leg.lines, leg.lineYards = addon.Directions.Leg(cached.trail, fromMatch,
				cached.matches[step], {
					links = route.links,
					floorName = function(floor) return routeMap:GetFloorName(floor) end,
					roomAt = roomAt,
				})
			leg.shape = addon.Directions.LegShape(cached.trail, fromMatch, cached.matches[step], roomAt)
		else
			leg.lines, leg.lineYards = { "This route has no route line" }, { 0 }
		end
		legs[step] = leg
	end
	return {
		key = key,
		dungeon = routeMap:GetKeyName(key),
		step = step,
		steps = #route.stops,
		stop = routeMap:GetStopName(stop),
		kind = stop.kind,
		encounters = stop.encounters, -- the game's boss fight IDs of the stop (DungeonEncounter)
		done = routeMap:IsStopDone(key, route, step),
		lines = leg.lines,
		lineYards = leg.lineYards,
		shape = leg.shape,
		note = routeMap.LocText(stop, "note"),
		room = not pickedKey and Guide.RoomName() or nil,
		-- Maraudon, Stratholme: the door the directions start at (first page only)
		entrance = addon.Entrances.Note(key, route, step, not pickedKey and key == routeMap.currentKey),
		runBack = runBack or nil,
	}
end

-- What the panel shows: nil outside a dungeon with a route, else the step to walk (describe).
function Guide.Describe()
	return describe(Guide.CurrentKey(), Guide.Step(), Guide.RunningBack())
end

-- Another step of the route shown now: the walk to a boss read ahead (Prev. boss / Next boss).
function Guide.DescribeStep(step)
	return describe(Guide.CurrentKey(), step)
end

-- The step the options preview shows: Ragefire Chasm's walk to Taragaman, a boss with fight tips.
Guide.PREVIEW_KEY, Guide.PREVIEW_STEP = "ragefire", 2

function Guide.DescribePreview()
	local step = describe(Guide.PREVIEW_KEY, Guide.PREVIEW_STEP)
	if not step then return nil end
	step.done, step.room, step.preview = false, nil, true
	return step
end

-- The bosses of the route from the step shown on (that step too) that are not down yet, in the
-- route's order: { { step, name, note, encounters }, ... } (note nil when the route has none).
function Guide.Bosses()
	local key, step = Guide.CurrentKey(), Guide.Step()
	local route = routeOf(key)
	local bosses = {}
	if not (route and step) then return bosses end
	local routeMap = Guide.RouteMap()
	for index = step, #route.stops do
		local stop = route.stops[index]
		if stop.kind == "boss" and not routeMap:IsStopDone(key, route, index) then
			bosses[#bosses + 1] = { step = index, name = routeMap:GetStopName(stop),
				note = routeMap.LocText(stop, "note"), encounters = stop.encounters }
		end
	end
	return bosses
end

function Guide.OpenMap()
	local routeMap = Guide.RouteMap()
	if routeMap and routeMap.ToggleWindow then routeMap:ToggleWindow() end
end
