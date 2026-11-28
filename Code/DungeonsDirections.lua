local _, addon = ...

-- Starts the addon: saved settings, the chat command, the key bindings, the AddOns menu entry, the
-- route map's icons, the panel opening on entering a dungeon, and a fresh panel whenever the route
-- map reports a kill, another dungeon or another route.
--
-- Files, one job each (in the .toc's load order):
--   RouteData.lua, Routes/             the routes of Forever Dungeon Routes, copied in (MIT licence)
--   BuiltInRoutes.lua                  those routes, the dungeon you are in and the bosses down, without it
--   Directions.lua                     a route turned into directions: "Right, 25 yd"
--   Guide.lua                          which stop of the route comes next, and what to read for it
--   Progress.lua                       how far along the step you probably are
--   BossTipsData.lua                   the boss notes cut to a few short words (Caveman boss tips)
--   BossTips.lua                       what to do in the boss fight, at the boss
--   Sketch.lua                         the drawing of the step, seen from above
--   KeyLegend.lua                      a bar of controller keys under the window (DevTools snippet)
--   ControllerFocus.lua                the window's own controller focus (DevTools snippet)
--   Panel.lua                          the small window with the step to walk, and the options preview
--   RouteMapButtons.lua                the map icon in the route map's windows
--   Popup.lua                          a popup with a link to copy, for getting the optional addons
--   SettingsPage.lua                   the options page
--   DungeonsDirections.lua  saved settings, the chat command, key bindings, events

local function report(message)
	print("|cffffd100Dungeons Directions:|r " .. message)
end

function addon.Toggle()
	if not addon.Panel.Toggle() then
		report("no dungeon route here. Enter a dungeon, or open the route map of a dungeon.")
	end
end

-- key binding, and the entry in the game's AddOns menu (AddonCompartmentFunc)
function DungeonsDirections_Toggle() addon.Toggle() end
function DungeonsDirections_Next() addon.Panel.Move(1) end
function DungeonsDirections_Previous() addon.Panel.Move(-1) end
function DungeonsDirections_NextTurn() addon.Panel.Turn(1) end
function DungeonsDirections_PreviousTurn() addon.Panel.Turn(-1) end
-- The routes the window reads (Forever Dungeon Routes when installed, else the built-in ones), for
-- dev tools such as the screenshot tour.
function DungeonsDirections_RouteMap() return addon.Guide.RouteMap() end

BINDING_HEADER_DUNGEONSDIRECTIONS = "Dungeons Directions"
BINDING_NAME_DUNGEONSDIRECTIONS_TOGGLE = "Show directions"
BINDING_NAME_DUNGEONSDIRECTIONS_NEXT = "Next stop"
BINDING_NAME_DUNGEONSDIRECTIONS_PREVIOUS = "Previous stop"
BINDING_NAME_DUNGEONSDIRECTIONS_NEXT_TURN = "Guess: next turn"
BINDING_NAME_DUNGEONSDIRECTIONS_PREVIOUS_TURN = "Guess: previous turn"

SLASH_DUNGEONSDIRECTIONS1 = "/ddir"
SLASH_DUNGEONSDIRECTIONS2 = "/dungeonsdirections"
-- /ddir reset: back to the step after the last boss down, drawn from its start (after Previous or
-- Next, or when the step looks wrong)
SlashCmdList.DUNGEONSDIRECTIONS = function(message)
	if strtrim(message or ""):lower() ~= "reset" then return addon.Toggle() end
	addon.Guide.FollowKills()
	addon.Progress.Reset()
	if addon.Panel.Show() then
		report("back to the step after the last boss down.")
	else
		report("no dungeon route here. Enter a dungeon, or open the route map of a dungeon.")
	end
end

local function listen(routeMap)
	local function followKills()
		addon.Guide.FollowKills()
		addon.Panel.Refresh()
	end
	routeMap:On("PROGRESS_CHANGED", followKills)
	-- entering a dungeon (or logging in inside one) opens the panel; a wing found later doesn't again
	local inside = routeMap.currentKey ~= nil
	if inside then addon.Panel.Show() end
	routeMap:On("DUNGEON_CHANGED", function()
		-- entering a dungeon: the window is on that one, whatever was picked in its list
		if routeMap.currentKey then addon.Guide.Pick(routeMap.currentKey) end
		followKills()
		if routeMap.currentKey and not inside then addon.Panel.Show() end
		inside = routeMap.currentKey ~= nil
	end)
	routeMap:On("ROUTE_CHANGED", function()
		addon.Guide.ForgetRoutes()
		followKills()
	end)
	routeMap:On("ROOM_CHANGED", function()
		addon.Progress.RoomChanged(addon.Guide.RoomName())
		addon.Panel.Refresh()
	end)
	-- a boss fight of the step's stop: you are at the stop, and the window shows what to do in the fight
	routeMap:On("ENCOUNTER_STARTED", function(encounterID)
		local step = addon.Guide.Describe()
		if not (step and step.encounters) then return end
		for _, id in ipairs(step.encounters) do
			if id == encounterID then
				addon.BossTips.FightStarted(step.dungeon .. ":" .. step.step)
				if step.shape and addon.Progress.Estimate() then addon.Progress.SetYards(step.shape.length, 0) end
				return addon.Panel.Refresh()
			end
		end
	end)
	routeMap:On("SHOWN_CHANGED", addon.Panel.Refresh)
	addon.RouteMapButtons.Attach(routeMap)
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event, name)
	if event == "ADDON_LOADED" and name == "DungeonsDirections" then
		DungeonsDirectionsDB = DungeonsDirectionsDB or {}
		DungeonsDirectionsDB.position = DungeonsDirectionsDB.position or {}
		addon.settings = DungeonsDirectionsDB
		addon.SettingsPage.Register()
	elseif event == "PLAYER_LOGIN" then
		self:UnregisterAllEvents()
		if not _G.ForeverDungeonRoutes then addon.BuiltInRoutes.Start() end
		listen(addon.Guide.RouteMap())
	end
end)
