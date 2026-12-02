local _, addon = ...

-- The guess where you are (Progress.lua, "Guess where you are") as the player dot on the map of Forever Dungeon
-- Routes. Inside dungeons the game gives addons no position, so that map shows no player dot there: it asks
-- DR:LocatePlayer each tenth of a second and gets no floor. This file wraps DR:LocatePlayer and answers with the
-- spot of the guess on the route line, and draws the dot faint while the guess is wide.
--
-- The idea comes from the addon Player Marker for Forever Dungeon Routes (CurseForge, MIT), which puts that dot
-- in the middle of the room the game names, at the boss of a fight or at the entrance. Here the dot sits where
-- the guess is along the route instead, so it moves as you walk, also where the game names no room. Written anew
-- for this addon, no code of Player Marker taken over.
--
-- Where the game (or the route map's own locator, "My position in dungeons" of Forever Dungeon Routes 1.4) knows
-- the real position, that one is shown. With Player Marker also installed, the guess wins over its room estimate.
-- Any error in here switches this file off for the session and the route map runs on as it was.

local RouteMapMarker = {}
addon.RouteMapMarker = RouteMapMarker

local FAINT = 0.5 -- the dot's alpha while the guess is wide (not tight, Progress.lua)

local switchedOff = false
local servedSpot -- the spot the last DR:LocatePlayer got from the guess: { floor, u, v, tight }, or nil

local function switchOff(errorMessage)
	if switchedOff then return end
	switchedOff, servedSpot = true, nil
	print("|cffffd100Dungeons Directions:|r the guess on the route map is off after an error: " .. tostring(errorMessage))
end

-- The spot of the guess in the dungeon "key", or nil.
local function guessSpot(key)
	local settings = addon.settings
	if not (settings and settings.estimate and settings.routeMapMarker ~= false) then return nil end
	local estimate = addon.Progress.Estimate()
	if not estimate then return nil end
	local step = addon.Guide.Describe()
	if not (step and step.shape and step.key == key) then return nil end
	local floor, u, v = addon.Directions.MapPointAt(step.shape, estimate.yards)
	if not floor then return nil end
	return { floor = floor, u = u, v = v, tight = estimate.tight }
end

-- After the route map drew its player dot: faint while the guess is wide.
local function styleDot(view)
	if switchedOff or not servedSpot then return end
	local playerDot = view and view.player
	if playerDot and playerDot:IsShown() then playerDot:SetAlpha(servedSpot.tight and 1 or FAINT) end
end

-- routeMap: Forever Dungeon Routes (not the routes built in, which have no map).
function RouteMapMarker.Attach(routeMap)
	if routeMap ~= _G.ForeverDungeonRoutes or type(routeMap.LocatePlayer) ~= "function"
		or type(routeMap.GetUnitWorldPosition) ~= "function" or type(routeMap.MapView) ~= "table"
		or type(routeMap.MapView.UpdateGroup) ~= "function" or routeMap.DungeonsDirectionsMarker then
		return
	end
	routeMap.DungeonsDirectionsMarker = true
	local originalLocatePlayer = routeMap.LocatePlayer
	function routeMap:LocatePlayer(preferredFloor)
		local key, floor, u, v = originalLocatePlayer(self, preferredFloor)
		servedSpot = nil
		if switchedOff or not key then return key, floor, u, v end
		-- spotOrError: the guess's spot (or nil) when succeeded, else the error
		local succeeded, spotOrError = pcall(function()
			-- a real position (the game's, or the route map's locator) is better than any guess
			if self:GetUnitWorldPosition("player") then return nil end
			return guessSpot(key)
		end)
		if not succeeded then
			switchOff(spotOrError)
			return key, floor, u, v
		end
		local spot = spotOrError
		if not spot then return key, floor, u, v end
		servedSpot = spot
		return key, spot.floor, spot.u, spot.v
	end
	hooksecurefunc(routeMap.MapView, "UpdateGroup", function(view)
		local succeeded, errorMessage = pcall(styleDot, view)
		if not succeeded then switchOff(errorMessage) end
	end)
end
