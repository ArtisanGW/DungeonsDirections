local _, addon = ...

-- The routes when Forever Dungeon Routes isn't installed: its route data, copied into Code/Routes/
-- (MIT licence, tools/copy_route_data.sh), read here with the same calls Guide.lua makes on that
-- addon. The dungeon you are in comes from the game (GetInstanceInfo, and for a dungeon in wings
-- the room you are in or the boss you fight), the bosses down from the game's boss fight events,
-- kept per character for the run (DungeonsDirectionsRunDB). Each dungeon shows its first route.

local BuiltInRoutes = {}
addon.BuiltInRoutes = BuiltInRoutes

local routeData = addon.RouteData
local RUN_GAP_SECONDS = 30 * 60 -- out of the dungeon longer than this: the next visit is a new run

BuiltInRoutes.MAP_W, BuiltInRoutes.MAP_H = 1002, 668 -- the floor maps the route data is drawn on
BuiltInRoutes.Floors = routeData.Floors
BuiltInRoutes.Dungeons = routeData.Dungeons -- for the dungeon list: each with its key and levels

-- name, nameDE, nameFR, ...: the field in the game's language, else in English
local LANGUAGE_SUFFIXES = { deDE = "DE", frFR = "FR", esES = "ES", esMX = "ES", ptBR = "PT", ruRU = "RU",
	koKR = "KO", zhCN = "CN", zhTW = "TW" }
local languageSuffix = LANGUAGE_SUFFIXES[GetLocale and GetLocale() or "enUS"]

function BuiltInRoutes.LocText(entry, field)
	if not entry then return nil end
	return languageSuffix and entry[field .. languageSuffix] or entry[field]
end
local LocText = BuiltInRoutes.LocText

local dungeonsByKey, keysByInstance = {}, {}
for _, dungeon in ipairs(routeData.Dungeons) do
	dungeonsByKey[dungeon.key] = dungeon
	keysByInstance[dungeon.instanceID] = keysByInstance[dungeon.instanceID] or {}
	table.insert(keysByInstance[dungeon.instanceID], dungeon.key)
end

-- Listeners, as on the route map addon: On(event, callback), Fire(event, ...).
local listeners = {}
function BuiltInRoutes:On(event, callback)
	listeners[event] = listeners[event] or {}
	table.insert(listeners[event], callback)
end
function BuiltInRoutes:Fire(event, ...)
	for _, callback in ipairs(listeners[event] or {}) do callback(...) end
end

-- All routes of a dungeon: { route, ... } (a dungeon with several routes keeps them in a list).
function BuiltInRoutes:GetBuiltInRoutes(key)
	local routes = key and routeData.DefaultRoutes[key]
	if not routes then return {} end
	return routes.stops and { routes } or routes
end

-- The route of the run's door (SetActiveRoute: Entrances.lua), else the dungeon's first route.
function BuiltInRoutes:GetActiveRoute(key)
	local routes = BuiltInRoutes:GetBuiltInRoutes(key)
	local run = DungeonsDirectionsRunDB
	if run and run.key == key and run.routeId then
		for _, route in ipairs(routes) do
			if route.id == run.routeId then return route end
		end
	end
	return routes[1]
end

function BuiltInRoutes:GetKeyName(key)
	return LocText(dungeonsByKey[key], "name") or key
end

function BuiltInRoutes:GetFloorName(floor)
	return LocText(routeData.Floors[floor], "name")
end

function BuiltInRoutes:GetStopName(stop)
	return LocText(stop, "name")
end

-- The run: { key, started = time(), finished = time() once its last boss is down, left = time() or
-- nil while inside, reset = true once the game
-- reset the dungeon, killed = { [encounterID] = true } }
local function currentRun()
	DungeonsDirectionsRunDB = DungeonsDirectionsRunDB or {}
	DungeonsDirectionsRunDB.killed = DungeonsDirectionsRunDB.killed or {}
	return DungeonsDirectionsRunDB
end

function BuiltInRoutes:IsStopDone(key, route, index)
	local run = currentRun()
	local stop = route.stops[index]
	if run.key ~= key or not (stop and stop.encounters) then return false end
	for _, encounterID in ipairs(stop.encounters) do
		if run.killed[encounterID] then return true end
	end
	return false
end

-- When the run in a dungeon started and, once its last boss is down, when it finished (time()).
function BuiltInRoutes:GetRunTimes(key)
	local run = currentRun()
	if run.key == key then return run.started, run.finished end
	return nil
end

-- The route of the door you came in by (Entrances.lua), for the run in the dungeon you are in; a new run starts on
-- the first route again.
function BuiltInRoutes:SetActiveRoute(key, id)
	local run = currentRun()
	if run.key ~= key then return end
	run.routeId = id
	BuiltInRoutes:Fire("ROUTE_CHANGED", key)
end

-- The run you left less than RUN_GAP_SECONDS ago (a death, a step out): its dungeon, when it
-- started and when it finished; nil when there is none. Coming back in goes on with it.
function BuiltInRoutes:GetLeftRun()
	local run = currentRun()
	if not (run.key and run.left and time() - run.left <= RUN_GAP_SECONDS) or run.reset then return nil end
	return run.key, run.started, run.finished
end

-- Whether every boss of the dungeon's route is down.
local function allBossesDown(key)
	local route = BuiltInRoutes:GetActiveRoute(key)
	if not route then return false end
	local bosses = 0
	for index, stop in ipairs(route.stops) do
		if stop.kind == "boss" then
			if not BuiltInRoutes:IsStopDone(key, route, index) then return false end
			bosses = bosses + 1
		end
	end
	return bosses > 0
end

-- Rooms: the one you are in is the game's name of where you stand (the minimap's zone text),
-- matched to the dungeon's rooms; a point of a floor map is in a room when inside one of its boxes
-- (centre u, v; width and height in pixels of the floor map; turned by angle, y pointing down).
local function roomNamed(key, text)
	if not (key and text and text ~= "") then return nil end
	for _, room in ipairs(routeData.Rooms[key] or {}) do
		if LocText(room, "name") == text then return room end
	end
	return nil
end

function BuiltInRoutes.IsInBox(box, u, v)
	local x = (u - box[2]) * BuiltInRoutes.MAP_W
	local y = (v - box[3]) * BuiltInRoutes.MAP_H
	local angle = box[6] or 0
	local along = x * math.cos(angle) + y * math.sin(angle)
	local across = -x * math.sin(angle) + y * math.cos(angle)
	return math.abs(along) <= box[4] / 2 and math.abs(across) <= box[5] / 2
end

local currentRoom
BuiltInRoutes.Room = {}
function BuiltInRoutes.Room:Get()
	return currentRoom
end
function BuiltInRoutes.Room:At(key, floor, u, v)
	for _, room in ipairs(routeData.Rooms[key] or {}) do
		for _, box in ipairs(room.boxes or {}) do
			if box[1] == floor and BuiltInRoutes.IsInBox(box, u, v) then return room end
		end
	end
	return nil
end

-- A dungeon in wings (one instance, several routes): the wing whose room or floor you are in, when
-- only one wing has a place by that name (Dire Maul's wings share The Maul).
local function wingOf(keys, placeText)
	local found
	for _, key in ipairs(keys) do
		local placeInWing = roomNamed(key, placeText) ~= nil
		for _, floor in ipairs(dungeonsByKey[key].floors or {}) do
			placeInWing = placeInWing or (placeText ~= nil and LocText(routeData.Floors[floor], "name") == placeText)
		end
		if placeInWing then
			if found then return nil end
			found = key
		end
	end
	return found
end

-- The wing whose route has a stop with this boss fight.
local function wingOfEncounter(keys, encounterID)
	for _, key in ipairs(keys) do
		local route = BuiltInRoutes:GetActiveRoute(key)
		for _, stop in ipairs(route and route.stops or {}) do
			if stop.encounters and tContains(stop.encounters, encounterID) then return key end
		end
	end
	return nil
end

local function instanceKeys()
	local instanceID = select(8, GetInstanceInfo())
	return instanceID and keysByInstance[instanceID]
end

local function setDungeon(key)
	local run = currentRun()
	if key then
		if run.key ~= key or run.reset or (run.left and time() - run.left > RUN_GAP_SECONDS) then
			DungeonsDirectionsRunDB = { key = key, started = time(), killed = {} }
		else
			run.left = nil
		end
	elseif run.key and not run.left then
		run.left = time()
	end
	if key ~= BuiltInRoutes.currentKey then
		BuiltInRoutes.currentKey = key
		BuiltInRoutes:Fire("DUNGEON_CHANGED", key)
	end
end

local function placeChanged()
	local keys = instanceKeys()
	local placeText = GetMinimapZoneText()
	if not keys then
		setDungeon(nil)
	elseif #keys == 1 then
		setDungeon(keys[1])
	else
		local wing = wingOf(keys, placeText)
		if wing then
			setDungeon(wing)
		elseif not (BuiltInRoutes.currentKey and tContains(keys, BuiltInRoutes.currentKey)) then
			setDungeon(nil)
		end
	end
	local room = roomNamed(BuiltInRoutes.currentKey, placeText)
	if room ~= currentRoom then
		currentRoom = room
		BuiltInRoutes:Fire("ROOM_CHANGED", room)
	end
end

-- Boss fight events can carry secret values in combat: those are left alone.
local function plainValue(value)
	if issecretvalue and issecretvalue(value) then return nil end
	return value
end

-- A boss down in the run (once per boss): the run may be over, and the route map hears of it.
local function bossDown(encounterID)
	if not encounterID or not BuiltInRoutes.currentKey then return end
	local run = currentRun()
	if run.killed[encounterID] then return end
	run.killed[encounterID] = true
	-- the last boss down: the run is over, its time stops
	if not run.finished and allBossesDown(BuiltInRoutes.currentKey) then run.finished = time() end
	BuiltInRoutes:Fire("PROGRESS_CHANGED", BuiltInRoutes.currentKey)
end

-- "<dungeon> has been reset.": the next visit is a new run.
local resetPattern = INSTANCE_RESET_SUCCESS and "^" .. INSTANCE_RESET_SUCCESS:gsub("([%%%(%)%.%-%+%*%?%[%]%^%$])", "%%%1")
	:gsub("%%%%s", "(.+)") .. "$"

local eventFrame = CreateFrame("Frame")
eventFrame:SetScript("OnEvent", function(_, event, ...)
	if event == "ENCOUNTER_START" then
		local encounterID, encounterName = plainValue((...)), plainValue((select(2, ...)))
		local keys = instanceKeys()
		if encounterID and keys and #keys > 1 then
			local wing = wingOfEncounter(keys, encounterID)
			if wing then setDungeon(wing) end
		end
		if encounterID then BuiltInRoutes:Fire("ENCOUNTER_STARTED", encounterID, encounterName) end
	elseif event == "ENCOUNTER_END" then
		local encounterID, success = plainValue((...)), plainValue((select(5, ...)))
		if success == 1 then bossDown(encounterID) end
	elseif event == "BOSS_KILL" then
		bossDown(plainValue((...)))
	elseif event == "PLAYER_LOGOUT" then
		-- logging out (or a reload) inside counts as leaving: back within RUN_GAP_SECONDS, the same run
		local run = currentRun()
		if run.key and BuiltInRoutes.currentKey and not run.left then run.left = time() end
	elseif event == "CHAT_MSG_SYSTEM" then
		local text = plainValue((...))
		if resetPattern and text and text:match(resetPattern) then
			currentRun().reset = true
		end
	else
		placeChanged()
	end
end)

-- Called at login when Forever Dungeon Routes isn't there.
function BuiltInRoutes.Start()
	for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED",
		"ZONE_CHANGED_INDOORS", "ENCOUNTER_START", "ENCOUNTER_END", "BOSS_KILL", "CHAT_MSG_SYSTEM", "PLAYER_LOGOUT" }) do
		eventFrame:RegisterEvent(event)
	end
	placeChanged()
end
