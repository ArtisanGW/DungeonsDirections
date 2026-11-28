local _, addon = ...

-- Which stop of the dungeon's route comes next, and what to read for it. The route, the dungeon the
-- player is in and the bosses down come from Forever Dungeon Routes when installed (its global
-- ForeverDungeonRoutes), else from the routes built in (BuiltInRoutes.lua); this file only reads them.
-- The step follows the kills: the first stop after the last one ticked off.
-- Previous and Next look at other steps until the next kill.

local Guide = {}
addon.Guide = Guide

local MAP_WIDTH, MAP_HEIGHT = 1002, 668 -- the route map's floor maps, in pixels

local shownStep          -- step picked with Previous/Next, nil: follow the kills
local trails = setmetatable({}, { __mode = "k" }) -- [route] = { trail, matches }

-- Forever Dungeon Routes when installed (the route you picked there, its route map), else the routes
-- built in (BuiltInRoutes.lua).
function Guide.RouteMap()
	return _G.ForeverDungeonRoutes or addon.BuiltInRoutes
end

-- The dungeon the player is in, else the one the route map shows.
function Guide.CurrentKey()
	local routeMap = Guide.RouteMap()
	if not routeMap then return nil end
	if routeMap.currentKey then return routeMap.currentKey end
	return routeMap.Window and routeMap.Window.GetShownKey and routeMap.Window:GetShownKey()
end

local function routeOf(key)
	local routeMap = Guide.RouteMap()
	return key and routeMap and routeMap:GetActiveRoute(key)
end

local function trailOf(route)
	local cached = trails[route]
	if not cached then
		local routeMap = Guide.RouteMap()
		local width, height = routeMap.MAP_W or MAP_WIDTH, routeMap.MAP_H or MAP_HEIGHT
		local trail = addon.Directions.BuildTrail(route, routeMap.Floors, width, height)
		cached = { trail = trail, matches = addon.Directions.MatchStops(trail, route, routeMap.Floors, width, height),
			legs = {} } -- [step] = { lines, lineYards, shape }, worked out once
		trails[route] = cached
	end
	return cached
end

-- The first stop after the last one done; the first stop before any kill, the last after all.
local function stepFromKills(key, route)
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
end

function Guide.FollowKills()
	shownStep = nil
end

-- Forgets the lines worked out for routes that changed (the route editor changes them in place).
function Guide.ForgetRoutes()
	for route in pairs(trails) do trails[route] = nil end
end

-- false while Previous or Next shows another step than the kills say
function Guide.FollowingKills()
	return shownStep == nil
end

-- When the run in this dungeon started (time()), as the route map keeps it; a new run, a new time.
function Guide.RunStarted()
	local routeMap = Guide.RouteMap()
	if not (routeMap and routeMap.currentKey and routeMap.GetRunTimes) then return nil end
	return (routeMap:GetRunTimes(routeMap.currentKey))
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
-- player is in.
local function describe(key, step)
	local route = routeOf(key)
	if not (route and step and route.stops[step]) then return nil end
	local routeMap = Guide.RouteMap()
	local stop = route.stops[step]
	local cached = trailOf(route)
	local leg = cached.legs[step]
	if not leg then
		leg = {}
		if #cached.trail > 0 then
			local roomAt = routeMap.Room and roomName(key)
			leg.lines, leg.lineYards = addon.Directions.Leg(cached.trail, cached.matches[step - 1],
				cached.matches[step], {
					links = route.links,
					floorName = function(floor) return routeMap:GetFloorName(floor) end,
					roomAt = roomAt,
				})
			leg.shape = addon.Directions.LegShape(cached.trail, cached.matches[step - 1], cached.matches[step], roomAt)
		else
			leg.lines, leg.lineYards = { "This route has no route line" }, { 0 }
		end
		cached.legs[step] = leg
	end
	return {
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
		room = Guide.RoomName(),
	}
end

-- What the panel shows: nil outside a dungeon with a route, else the step to walk (describe).
function Guide.Describe()
	return describe(Guide.CurrentKey(), Guide.Step())
end

-- The step the options preview shows: Ragefire Chasm's walk to Taragaman, a boss with fight tips.
Guide.PREVIEW_KEY, Guide.PREVIEW_STEP = "ragefire", 2

function Guide.DescribePreview()
	local step = describe(Guide.PREVIEW_KEY, Guide.PREVIEW_STEP)
	if not step then return nil end
	step.done, step.room, step.preview = false, nil, true
	return step
end

-- The next boss of the route from the step shown on (that step too), not yet down, with a note:
-- { step, name, note, encounters }; nil when there is none.
function Guide.NextBoss()
	local key, step = Guide.CurrentKey(), Guide.Step()
	local route = routeOf(key)
	if not (route and step) then return nil end
	local routeMap = Guide.RouteMap()
	for index = step, #route.stops do
		local stop = route.stops[index]
		local note = routeMap.LocText(stop, "note")
		if stop.kind == "boss" and note and not routeMap:IsStopDone(key, route, index) then
			return { step = index, name = routeMap:GetStopName(stop), note = note, encounters = stop.encounters }
		end
	end
	return nil
end

function Guide.OpenMap()
	local routeMap = Guide.RouteMap()
	if routeMap and routeMap.ToggleWindow then routeMap:ToggleWindow() end
end
