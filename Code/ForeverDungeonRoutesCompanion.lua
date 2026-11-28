local _, addon = ...

-- Starts the addon: saved settings, the chat command, the key bindings, the AddOns menu entry, the
-- route map's icons, the panel opening on entering a dungeon, and a fresh panel whenever the route
-- map reports a kill, another dungeon or another route.
--
-- Files, one job each (in the .toc's load order):
--   Directions.lua                     a route turned into directions: "Right, 25 yd"
--   Guide.lua                          which stop of the route comes next, and what to read for it
--   Sketch.lua                         the drawing of the step, seen from above
--   WorldLine.lua                      the step's line on the floor (proof of concept, /fdrc world)
--   Panel.lua                          the small window with the step to walk
--   RouteMapButtons.lua                the map icon in the route map's windows
--   ForeverDungeonRoutesCompanion.lua  saved settings, the chat command, key bindings, events

local function report(message)
	print("|cffffd100Forever Dungeon Routes Companion:|r " .. message)
end

function addon.Toggle()
	if not addon.Guide.RouteMap() then
		report("needs Forever Dungeon Routes, for the routes.")
	elseif not addon.Panel.Toggle() then
		report("no dungeon route here. Enter a dungeon, or open a dungeon's route map.")
	end
end

-- key binding, and the entry in the game's AddOns menu (AddonCompartmentFunc)
function ForeverDungeonRoutesCompanion_Toggle() addon.Toggle() end
function ForeverDungeonRoutesCompanion_Next() addon.Panel.Move(1) end
function ForeverDungeonRoutesCompanion_Previous() addon.Panel.Move(-1) end

BINDING_HEADER_FOREVERDUNGEONROUTESCOMPANION = "Forever Dungeon Routes Companion"
BINDING_NAME_FOREVERDUNGEONROUTESCOMPANION_TOGGLE = "Show directions"
BINDING_NAME_FOREVERDUNGEONROUTESCOMPANION_NEXT = "Next stop"
BINDING_NAME_FOREVERDUNGEONROUTESCOMPANION_PREVIOUS = "Previous stop"

SLASH_FOREVERDUNGEONROUTESCOMPANION1 = "/fdrc"
SLASH_FOREVERDUNGEONROUTESCOMPANION2 = "/foreverdungeonroutescompanion"
-- /fdrc reset: back to the step after the last boss down, drawn from its start (after Previous or
-- Next, or when the step looks wrong)
-- /fdrc world: the line on the floor (a proof of concept, WorldLine.lua); /fdrc world pitch 25 and
-- /fdrc world fov 80 set the camera it takes, with no number back to the default
SlashCmdList.FOREVERDUNGEONROUTESCOMPANION = function(message)
	local command, setting, value = strsplit(" ", strtrim(message or ""):lower())
	if command == "world" then
		if setting == "pitch" or setting == "fov" then
			addon.WorldLine.Set(setting, value)
		elseif not addon.WorldLine.Toggle() then
			return report("line on the floor off.")
		end
		return report("line on the floor: " .. addon.WorldLine.Status())
	end
	if command ~= "reset" then return addon.Toggle() end
	addon.Guide.FollowKills()
	addon.WorldLine.Reset()
	if not addon.Guide.RouteMap() then
		report("needs Forever Dungeon Routes, for the routes.")
	elseif addon.Panel.Show() then
		report("back to the step after the last boss down.")
	else
		report("no dungeon route here. Enter a dungeon, or open a dungeon's route map.")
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
		followKills()
		if routeMap.currentKey and not inside then addon.Panel.Show() end
		inside = routeMap.currentKey ~= nil
	end)
	routeMap:On("ROUTE_CHANGED", function()
		addon.Guide.ForgetRoutes()
		followKills()
	end)
	routeMap:On("ROOM_CHANGED", addon.Panel.Refresh)
	routeMap:On("SHOWN_CHANGED", addon.Panel.Refresh)
	routeMap:On("SETTINGS_CHANGED", addon.Panel.Refresh) -- another window style: the stop's colour
	addon.RouteMapButtons.Attach(routeMap)
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event, name)
	if event == "ADDON_LOADED" and name == "ForeverDungeonRoutesCompanion" then
		ForeverDungeonRoutesCompanionDB = ForeverDungeonRoutesCompanionDB or {}
		ForeverDungeonRoutesCompanionDB.position = ForeverDungeonRoutesCompanionDB.position or {}
		addon.settings = ForeverDungeonRoutesCompanionDB
	elseif event == "PLAYER_LOGIN" then
		self:UnregisterAllEvents()
		local routeMap = addon.Guide.RouteMap()
		if routeMap and routeMap.On then listen(routeMap) end
	end
end)
