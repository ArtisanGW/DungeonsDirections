local _, addon = ...

-- How far along the step you probably are, when "Guess where you are" is on. Inside dungeons the game
-- hides where you stand and which way you face, but tells your speed: the yards you walk are counted
-- as if you walked the route. Walking off the line, pulls, going back or a jump down make the count
-- wrong, so it is a span (low to high yards along the step) that grows as you walk and shrinks again
-- where the game tells more: a kill (a new step starts at 0) and entering or leaving a named room
-- (its edge on the route). /ddir reset starts the step again at 0. Walking backwards (a Move Backward
-- key held, or the controller's movement stick pulled back) counts as going back along the route.
-- In a fight the game hides your speed (a secret value), so those yards are not counted. The way you
-- face can't help either: GetPlayerFacing is nil in dungeons, and the rotating minimap's compass
-- refuses GetRotation there ("forbidden aspect QueryRotation", probe 2026-11-28).
-- When the guess is off, the player sets it: Next turn / Previous turn (buttons and key bindings) move it
-- to the next or previous line of the way, a click on the drawing puts it there, and a boss fight
-- starting at the step's stop puts it at the stop. A screenshot can't help: addons can't read files.

local Progress = {}
addon.Progress = Progress

-- low, best and high grow by this share of the yards walked: walking beside the line, around a pull
-- or into a wall counts more yards than the route has
-- or into a wall counts more yards than the route has; cutting its corners counts fewer
local SURE, LIKELY, UNSURE = 0.6, 0.8, 1.05
local ROOM_SLACK = 15   -- a room's edge is known to about this many yards (its boxes overlap)
local TIGHT_YARDS = 40  -- a span this narrow is good enough to count down the yards to the next turn
local TICK_SECONDS = 0.25
-- in a fight the game hides your speed: the span widens by this share of the yards you could have
-- walked (high forward, low back half as much), up to UNSEEN_MOST_YARDS per fight
local UNSEEN_SHARE, UNSEEN_MOST_YARDS = 0.25, 20
local DEFAULT_SPEED = 7 -- run speed, before the game told any
local SAVED_SECONDS = 30 * 60 -- a guess saved at logout is used again this long (an empty dungeon resets after 30 min)
local PLACED_SLACK_YARDS = 10 -- a guess the player set (a turn, a click on the drawing) is this sure
local NUDGE_SKIP_YARDS = 5    -- a turn this close to the guess is the one you are at: Next turn goes one further

local state -- { stepID, shape, length, spans, leadIn, yards, low, high, room, unseen, lastSpeed }

-- Starts a step at its beginning; shape from Directions.LegShape.
function Progress.Start(stepID, shape)
	state = {
		stepID = stepID, shape = shape, length = shape.length, spans = addon.Directions.RoomSpans(shape),
		leadIn = shape.leadIn or 0, yards = 0, low = 0, high = 0, unseen = 0, lastSpeed = DEFAULT_SPEED,
	}
end

function Progress.Stop()
	state = nil
end

local function clamp(yards)
	return math.max(0, math.min(state.length, yards))
end

-- yards < 0: walked back. The walk back to the route after a stop off it (the lead-in) is not on
-- the step's line: it is walked first.
function Progress.Advance(yards)
	if not state then return end
	state.unseen = 0
	if yards > 0 and state.leadIn > 0 then
		local used = math.min(yards, state.leadIn)
		state.leadIn, yards = state.leadIn - used, yards - used
		if yards == 0 then return end
	end
	local lowShare, highShare = SURE, UNSURE
	if yards < 0 then lowShare, highShare = UNSURE, SURE end -- going back, the low end moves most
	state.yards = clamp(state.yards + yards * LIKELY)
	state.low = clamp(state.low + yards * lowShare)
	state.high = clamp(state.high + yards * highShare)
end

-- Seconds of moving the game hid (a fight): the span widens, the best guess stays.
function Progress.Unseen(seconds)
	if not state or state.unseen >= UNSEEN_MOST_YARDS then return end
	local widen = math.min(state.lastSpeed * seconds * UNSEEN_SHARE, UNSEEN_MOST_YARDS - state.unseen)
	state.unseen = state.unseen + widen
	state.high = clamp(state.high + widen)
	state.low = clamp(state.low - widen / 2)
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

-- The player says where they are: "yards" along the step, sure to "slack" yards (PLACED_SLACK_YARDS when nil).
function Progress.SetYards(yards, slack)
	if not state then return end
	slack = slack or PLACED_SLACK_YARDS
	state.yards = clamp(yards)
	state.low, state.high = clamp(state.yards - slack), clamp(state.yards + slack)
	state.leadIn, state.unseen = 0, 0
end

-- Next turn (direction 1) or Previous turn (-1): the guess goes to the start of the next or previous line
-- of the way (lineStarts from Directions.LineStarts); past the last line, the stop; before the first, the start.
function Progress.Nudge(lineStarts, direction)
	if not state then return end
	local target = direction > 0 and state.length or 0
	for _, start in ipairs(lineStarts) do
		if direction > 0 and start > state.yards + NUDGE_SKIP_YARDS then
			target = start
			break
		elseif direction < 0 and start < state.yards - NUDGE_SKIP_YARDS then
			target = start -- the starts go up: the last one before the guess wins
		end
	end
	Progress.SetYards(target)
end

-- nil when there is no guess, else { yards, low, high, tight } along the step.
function Progress.Estimate()
	if not state then return nil end
	return { yards = state.yards, low = state.low, high = state.high, tight = state.high - state.low <= TIGHT_YARDS }
end

-- The guess to save at logout (a /reload too), so that it comes back after; nil: none.
function Progress.Snapshot(runStarted, now)
	if not state or not runStarted then return nil end
	return { stepID = state.stepID, runStarted = runStarted, length = state.length, yards = state.yards,
		low = state.low, high = state.high, room = state.room, savedAt = now }
end

-- Takes back a saved guess (Snapshot) right after Start, when it is of this step of the same run and
-- recent. A route line changed since keeps the yards, inside the new length. True when it was taken.
function Progress.Restore(saved, runStarted, now)
	if not (state and saved and runStarted) then return false end
	local age = now - (saved.savedAt or 0)
	local fits = saved.stepID == state.stepID and saved.runStarted == runStarted
		and age >= 0 and age <= SAVED_SECONDS
		and type(saved.yards) == "number" and type(saved.low) == "number" and type(saved.high) == "number"
		and saved.low <= saved.yards and saved.yards <= saved.high
	if not fits then return false end
	state.yards, state.low, state.high = clamp(saved.yards), clamp(saved.low), clamp(saved.high)
	state.room, state.leadIn = saved.room, 0
	return true
end

-- In the game: counts while in a dungeon with the guess on and the step followed from the kills, not
-- while the window reads another dungeon picked in its list.
local shownGuess -- the guess the window shows, as text

local function wanted()
	local routeMap = addon.Guide.RouteMap()
	return addon.settings and addon.settings.estimate and routeMap and routeMap.currentKey
		and addon.Guide.FollowingKills() and not addon.Guide.Reading()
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
	elseif not state or state.stepID ~= id or state.shape ~= step.shape then
		-- another step, or the same step of a route changed since
		Progress.Start(id, step.shape)
		state.room = addon.Guide.RoomName()
		if Progress.Restore(addon.settings.guess, addon.Guide.RunStarted(), time()) then
			addon.settings.guess = nil
		end
	end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("UPDATE_BINDINGS")
events:RegisterEvent("PLAYER_LOGOUT")
events:SetScript("OnEvent", function(_, event)
	if event ~= "PLAYER_LOGOUT" then return readBackKeys() end
	-- a guess not taken back yet stays saved: Previous / Next may be showing another step
	local snapshot = Progress.Snapshot(addon.Guide.RunStarted(), time())
	if snapshot then addon.settings.guess = snapshot end
end)

-- 4 times a second, not every frame: the speed then holds for the whole tick
C_Timer.NewTicker(TICK_SECONDS, function()
	checkStep()
	if state then
		local speed = GetUnitSpeed("player")
		if issecretvalue and issecretvalue(speed) then
			Progress.Unseen(TICK_SECONDS)
		elseif type(speed) == "number" and speed > 0 then
			if not movingBack() then state.lastSpeed = speed end
			Progress.Advance(movingBack() and -speed * TICK_SECONDS or speed * TICK_SECONDS)
		end
	end
	-- the window follows the guess, a yard at a time
	local shown = state and ("%d %d %d"):format(math.floor(state.yards), math.floor(state.low), math.floor(state.high))
	if shown ~= shownGuess then
		shownGuess = shown
		addon.Panel.Refresh()
	end
end)

-- A kill, another step or /ddir reset: the step starts again at 0.
function Progress.Reset()
	if addon.settings then addon.settings.guess = nil end
	Progress.Stop()
	checkStep()
end
