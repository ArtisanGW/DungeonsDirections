local _, addon = ...

-- Dungeon runs, kept for speedrunning: each finished run of a character saved as a record in the
-- saved settings (runs), timed by the realm clock (GetServerTime), not the computer clock.
-- A record: { dungeon, character, started, finished, kills = { { stop, name, at } }, group, build,
-- seal }. The seal is a checksum of its fields: a record edited by hand, or broken, no longer
-- matches it and is left out of the best times. It stops accidents and casual edits, not a
-- determined cheater: the saved file is plain Lua and this code ships with the addon.
-- A run under way is kept in openRuns (one per character) until its last boss is down.

local RunRecords = {}
addon.RunRecords = RunRecords

local SALT = "DungeonsDirections:run:1"
local HASH_MODULUS = 2147483647 -- 2^31 - 1: every hash value fits a 32-bit integer

local function hash(text, multiplier)
	local value = 0
	for i = 1, #text do value = (value * multiplier + text:byte(i)) % HASH_MODULUS end
	return value
end

-- The checksum of a record's fields (not its names: those are for reading).
function RunRecords.Seal(record)
	local parts = { SALT, tostring(record.dungeon), tostring(record.character), tostring(record.started),
		tostring(record.finished), tostring(record.group), tostring(record.build) }
	for _, kill in ipairs(type(record.kills) == "table" and record.kills or {}) do
		local isKill = type(kill) == "table"
		parts[#parts + 1] = tostring(isKill and kill.stop) .. "@" .. tostring(isKill and kill.at)
	end
	local text = table.concat(parts, "|")
	return ("%08x%08x"):format(hash(text, 31), hash(text, 131))
end

function RunRecords.IsSealed(record)
	return type(record) == "table" and type(record.seal) == "string" and record.seal == RunRecords.Seal(record)
end

local function saved()
	addon.settings.runs = addon.settings.runs or {}
	addon.settings.openRuns = addon.settings.openRuns or {}
	return addon.settings
end

-- The best time (seconds) of a dungeon among the sealed records; nil with none.
function RunRecords.Best(dungeon)
	local best
	for _, record in ipairs(saved().runs) do
		if RunRecords.IsSealed(record) and record.dungeon == dungeon
			and type(record.started) == "number" and type(record.finished) == "number" then
			local seconds = record.finished - record.started
			if seconds > 0 and (not best or seconds < best) then best = seconds end
		end
	end
	return best
end

local function characterName()
	return (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?")
end

-- Follows the run you are in (the route map's run times and the bosses down): called on each kill
-- and on entering a dungeon. The run is timed from its start as the route map tells it, put on the
-- realm clock; a run already over when first seen (after a reload) is not timed.
function RunRecords.Update()
	local routeMap = addon.Guide.RouteMap()
	local key = routeMap and routeMap.currentKey
	if not (key and routeMap.GetRunTimes) then return end
	local localStarted, localFinished = routeMap:GetRunTimes(key)
	if not localStarted then return end
	local data, character, now = saved(), characterName(), GetServerTime()
	local open = data.openRuns[character]
	if not (open and open.dungeon == key and open.localStarted == localStarted) then
		if localFinished then return end
		open = { dungeon = key, localStarted = localStarted, started = now - (time() - localStarted), kills = {} }
		data.openRuns[character] = open
	end
	local route = routeMap:GetActiveRoute(key)
	for index, stop in ipairs(route and route.stops or {}) do
		if stop.kind == "boss" and routeMap:IsStopDone(key, route, index) then
			local known = false
			for _, kill in ipairs(open.kills) do known = known or kill.stop == index end
			if not known then open.kills[#open.kills + 1] = { stop = index, name = routeMap:GetStopName(stop), at = now } end
		end
	end
	if not localFinished then return end
	local version, build = GetBuildInfo()
	local record = { dungeon = key, character = character, started = open.started, finished = now, kills = open.kills,
		group = math.max(1, GetNumGroupMembers()), build = tostring(version) .. "." .. tostring(build) }
	record.seal = RunRecords.Seal(record)
	data.runs[#data.runs + 1] = record
	data.openRuns[character] = nil
end
