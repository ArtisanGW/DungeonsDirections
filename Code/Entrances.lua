local _, addon = ...

-- Dungeons with two entrances (Maraudon: the orange and the purple side; Stratholme: the living and the undead
-- side): each entrance has its own standard route, and nobody tells which door you took. Coming in, the directions
-- start on the route the route map has active. The first room the game names tells the side: the route that
-- reaches that room soonest from its start (and much sooner than the other) is the door you took. When that is
-- not the active route, it becomes the active one, and the guess where you are starts in that room.
-- Only on the standard routes, before the first boss is down, once per entry; a route of your own stays.
-- The first page of these dungeons says so (Entrances.Note).
--
-- The problem was named by the addon Player Marker for Forever Dungeon Routes, which shows no dot in these two
-- dungeons until a room or a boss fight tells where you are.

local Entrances = {}
addon.Entrances = Entrances

local SAME_DOOR = 0.03  -- two routes whose lines start this close (floor map share) start at the same door
local NEAR_YARDS = 150  -- a room farther along a route than this from its start says nothing about its door
local LEAD_YARDS = 50   -- the route the room tells must reach it this much sooner than any other route

local MAP_WIDTH, MAP_HEIGHT = 1002, 668

local pending = false -- came in, no boss down yet, the door not told yet
local told            -- { key, route (the route switched to or kept), room (its name) } once a room told the door

local function routeMap()
	return addon.Guide.RouteMap()
end

-- The standard routes of a dungeon (Forever Dungeon Routes, or the routes built in).
local function standardRoutes(key)
	local map = routeMap()
	if not (key and map and map.GetBuiltInRoutes) then return {} end
	return map:GetBuiltInRoutes(key) or {}
end

-- Where a route's line starts: floor, u, v of its first main path.
local function startOf(route)
	local first
	for _, path in ipairs(route.paths or {}) do
		if path.kind == "main" and path.pts and #path.pts >= 2 and (not first or (path.t0 or 0) < (first.t0 or 0)) then
			first = path
		end
	end
	if first then return first.floor, first.pts[1], first.pts[2] end
	return nil
end

-- The dungeons with two entrances. Other dungeons have standard routes that start apart too (variants of the same
-- ground, such as a raid's "all bosses" and "efficient"): those are no doors.
local TWO_DOORS = { maraudon = true, stratholme = true }

-- The standard routes of a dungeon that start at different doors: a list of two or more, else nil.
local doorsCache = {}
function Entrances.Doors(key)
	if not (key and TWO_DOORS[key]) then return nil end
	if doorsCache[key] == nil then
		local routes, starts = {}, {}
		for _, route in ipairs(standardRoutes(key)) do
			local floor, u, v = startOf(route)
			if floor then
				local same = false
				for _, start in ipairs(starts) do
					if start.floor == floor and math.abs(start.u - u) + math.abs(start.v - v) < SAME_DOOR then same = true end
				end
				if not same then
					starts[#starts + 1] = { floor = floor, u = u, v = v }
					routes[#routes + 1] = route
				end
			end
		end
		doorsCache[key] = #routes >= 2 and routes or false
	end
	return doorsCache[key] or nil
end

local function nameOf(entry)
	local map = routeMap()
	return entry and map and map.LocText and map.LocText(entry, "name") or (entry and entry.name)
end

-- The yards from a route's start to where its line first enters the room named "roomName"; nil: never.
local trails = setmetatable({}, { __mode = "k" })
local function yardsToRoom(key, route, roomName)
	local map = routeMap()
	local trail = trails[route]
	if not trail then
		trail = addon.Directions.BuildTrail(route, map.Floors, map.MAP_W or MAP_WIDTH, map.MAP_H or MAP_HEIGHT)
		trails[route] = trail
	end
	local walked, before = 0, nil
	for _, point in ipairs(trail) do
		if before and before.piece == point.piece then
			local east, north = point.east - before.east, point.north - before.north
			walked = walked + math.sqrt(east * east + north * north)
		end
		local room = map.Room and map.Room:At(key, point.floor, point.u, point.v)
		if room and nameOf(room) == roomName then return walked end
		before = point
	end
	return nil
end

-- The route of the door that leads soonest to the room named roomName, or nil when the room doesn't tell.
function Entrances.RouteForRoom(key, roomName)
	local doors = Entrances.Doors(key)
	if not (doors and roomName) then return nil end
	local best, bestYards, nextYards
	for _, route in ipairs(doors) do
		local yards = yardsToRoom(key, route, roomName)
		if yards then
			if not bestYards or yards < bestYards then
				best, nextYards, bestYards = route, bestYards, yards
			elseif not nextYards or yards < nextYards then
				nextYards = yards
			end
		end
	end
	if not best or bestYards > NEAR_YARDS then return nil end
	if nextYards and nextYards - bestYards < LEAD_YARDS then return nil end
	return best
end

-- No boss of the route down yet.
local function nothingDone(key)
	local map = routeMap()
	local route = map:GetActiveRoute(key)
	if not route then return false end
	for index = 1, #route.stops do
		if map:IsStopDone(key, route, index) then return false end
	end
	return true
end

-- Makes "route" the active route of the dungeon. Forever Dungeon Routes: as it switches the sides of
-- Stratholme itself (its Routes.lua, switchPart), a run clock that is running goes over to the new route.
local function activate(key, route)
	local map = routeMap()
	if map == addon.BuiltInRoutes then
		map:SetActiveRoute(key, route.id)
		return
	end
	local from = map:GetActiveRoute(key)
	local progress = map.cdb and map.cdb.progress and map.cdb.progress[key]
	if from and progress and progress.routeId == from.id and progress.started and not progress.finished then
		map.cdb.progress[key] = { routeId = route.id, done = {}, time = time(), started = progress.started }
	end
	map:SetActiveRoute(key, route.id)
end

-- The room the game names now tells the door, if it can: the route of that door becomes the active one.
local function tryRoom()
	local map = routeMap()
	local key = map and map.currentKey
	if not (pending and key and Entrances.Doors(key)) then return end
	if not nothingDone(key) then
		pending = false
		return
	end
	local active = map:GetActiveRoute(key)
	if not (active and active.builtin) then
		pending = false -- a route of your own: it stays
		return
	end
	local roomName = addon.Guide.RoomName()
	local route = Entrances.RouteForRoom(key, roomName)
	if not route then return end
	pending = false
	told = { key = key, route = route, room = roomName }
	if route.id ~= active.id then activate(key, route) end
	-- the guess starts where the route enters that room
	addon.Guide.FollowKills()
	addon.Progress.Reset()
	addon.Progress.PlaceInRoom(roomName)
	addon.Panel.Refresh()
end

-- Came into a dungeon (or logged in inside one).
function Entrances.Entered()
	local map = routeMap()
	local key = map and map.currentKey
	told = nil
	pending = key ~= nil and Entrances.Doors(key) ~= nil and nothingDone(key)
	tryRoom()
end

function Entrances.RoomChanged()
	tryRoom()
end

-- The line for the first page of a dungeon with two entrances (step 1 of a standard route), else nil.
-- inside: the window reads the dungeon you are in.
function Entrances.Note(key, route, step, inside)
	if step ~= 1 or not (route and route.builtin) then return nil end
	local doors = Entrances.Doors(key)
	if not doors then return nil end
	local sides = {}
	for _, door in ipairs(doors) do sides[#sides + 1] = nameOf(door) or "?" end
	local dungeon = routeMap():GetKeyName(key)
	local here = nameOf(route) or "?"
	local intro = ("%s has %d entrances: %s."):format(dungeon, #doors, (table.concat(sides, ", "):gsub(", ([^,]+)$", " and %1")))
	if not inside then
		return intro .. (" These directions start at the %s. Inside, they follow the door you came in by, from "
			.. "the first room the game names."):format(here)
	end
	if told and told.key == key and told.route.id == route.id then
		return intro .. (" You came in at the %s (%s), so the directions start there."):format(here, told.room)
	end
	if pending then
		return intro .. (" These directions start at the %s. Came in at the other door? Walk on: at the first "
			.. "room the game names they switch to it."):format(here)
	end
	return intro .. (" These directions start at the %s."):format(here)
end
