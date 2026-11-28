local _, addon = ...

-- How far along the step you probably are, when "Guess where you are" is on. Inside dungeons the game
-- hides where you stand and which way you face, but tells your speed: the yards you walk are counted
-- as if you walked the route. Walking off the line, pulls, going back or a jump down make the count
-- wrong, so it is a span (low to high yards along the step) that grows as you walk and shrinks again
-- where the game tells more: a kill (a new step starts at 0) and entering or leaving a named room
-- (its edge on the route). /fdrc reset starts the step again at 0. Walking backwards (a Move Backward
-- key held, or the controller's movement stick pulled back) counts as going back along the route.
-- In a fight the game hides your speed (a secret value), so those yards are not counted. The way you
-- face can't help either: GetPlayerFacing is nil in dungeons, and the rotating minimap's compass
-- refuses GetRotation there ("forbidden aspect QueryRotation", probe 2026-11-28).

local Progress = {}
addon.Progress = Progress

-- low, best and high grow by this share of the yards walked: walking beside the line, around a pull
-- or into a wall counts more yards than the route has
local SURE, LIKELY, UNSURE = 0.6, 0.8, 1
local ROOM_SLACK = 15   -- a room's edge is known to about this many yards (its boxes overlap)
local TIGHT_YARDS = 30  -- a span this narrow is good enough to count down the yards to the next turn
local TICK_SECONDS = 0.25

local state -- { stepID, length, spans, yards, low, high, room }

-- Starts a step at its beginning; shape from Directions.LegShape.
function Progress.Start(stepID, shape)
	state = {
		stepID = stepID, length = shape.length, spans = addon.Directions.RoomSpans(shape),
		yards = 0, low = 0, high = 0,
	}
end

function Progress.Stop()
	state = nil
end

local function clamp(yards)
	return math.max(0, math.min(state.length, yards))
end

-- yards < 0: walked back
function Progress.Advance(yards)
	if not state then return end
	local lowShare, highShare = SURE, UNSURE
	if yards < 0 then lowShare, highShare = UNSURE, SURE end -- going back, the low end moves most
	state.yards = clamp(state.yards + yards * LIKELY)
	state.low = clamp(state.low + yards * lowShare)
	state.high = clamp(state.high + yards * highShare)
end

-- The room edge (enter or leave) of a room with this name closest to the guess, within the span.
local function snapTo(name, edge)
	local best, bestGap
	for _, span in ipairs(state.spans) do
		local yards = span[edge]
		if span.name == name and yards >= state.low - ROOM_SLACK and yards <= state.high + ROOM_SLACK then
			local gap = math.abs(yards - state.yards)
			if not bestGap or gap < bestGap then best, bestGap = yards, gap end
		end
	end
	if best then
		state.yards, state.low, state.high = best, clamp(best - ROOM_SLACK), clamp(best + ROOM_SLACK)
	end
end

-- The game named another room (nil: none): leaving the old one, entering the new one.
function Progress.RoomChanged(room)
	if not state or room == state.room then return end
	if state.room then snapTo(state.room, "leave") end
	if room then snapTo(room, "enter") end
	state.room = room
end

-- nil when there is no guess, else { yards, low, high, tight } along the step.
function Progress.Estimate()
	if not state then return nil end
	return { yards = state.yards, low = state.low, high = state.high, tight = state.high - state.low <= TIGHT_YARDS }
end

-- In the game: counts while in a dungeon with the guess on and the step followed from the kills.
local shownYards

local function wanted()
	local routeMap = addon.Guide.RouteMap()
	return addon.settings and addon.settings.estimate and routeMap and routeMap.currentKey
		and addon.Guide.FollowingKills()
end

-- The keys bound to Move Backward, without modifiers (IsKeyDown takes the key alone).
local backKeys = {}
local function readBackKeys()
	backKeys = {}
	for _, key in ipairs({ GetBindingKey("MOVEBACKWARD") }) do backKeys[#backKeys + 1] = key:match("[^-]+$") end
end

-- Walking backwards: a Move Backward key held, or the movement stick pulled mostly back.
local function movingBack()
	for _, key in ipairs(backKeys) do
		if IsKeyDown(key) then return true end
	end
	local pad = C_GamePad and C_GamePad.GetDeviceMappedState and C_GamePad.GetDeviceMappedState()
	if not pad then return false end
	for i = 1, pad.stickCount do
		if C_GamePad.StickIndexToConfigName(i - 1) == "Movement" then
			local stick = pad.sticks[i]
			return stick.len > 0 and stick.y < 0 and -stick.y >= math.abs(stick.x)
		end
	end
	return false
end

local function checkStep()
	if not wanted() then
		Progress.Stop()
		return
	end
	local step = addon.Guide.Describe()
	local id = step and step.shape and (step.dungeon .. ":" .. step.step)
	if not id then
		Progress.Stop()
	elseif not state or state.stepID ~= id then
		Progress.Start(id, step.shape)
		state.room = addon.Guide.RoomName()
	end
end

local bindings = CreateFrame("Frame")
bindings:RegisterEvent("PLAYER_LOGIN")
bindings:RegisterEvent("UPDATE_BINDINGS")
bindings:SetScript("OnEvent", readBackKeys)

-- 4 times a second, not every frame: the speed then holds for the whole tick
C_Timer.NewTicker(TICK_SECONDS, function()
	checkStep()
	if state then
		local speed = GetUnitSpeed("player")
		if not (issecretvalue and issecretvalue(speed)) and type(speed) == "number" and speed > 0 then
			Progress.Advance(movingBack() and -speed * TICK_SECONDS or speed * TICK_SECONDS)
		end
	end
	-- the window follows the guess, a yard at a time
	local yards = state and math.floor(state.yards)
	if yards ~= shownYards then
		shownYards = yards
		addon.Panel.Refresh()
	end
end)

-- A kill, another step or /fdrc reset: the step starts again at 0.
function Progress.Reset()
	Progress.Stop()
	checkStep()
end
