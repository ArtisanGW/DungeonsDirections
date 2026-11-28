local _, addon = ...

-- Starts the addon: saved settings, the chat command, the key bindings, the AddOns menu entry, the
-- route map's icons, and a fresh panel whenever the route map reports a kill, another dungeon or
-- another route.
--
-- Files, one job each (in the .toc's load order):
--   Directions.lua                     a route turned into directions: "Right, 25 yd"
--   Guide.lua                          which stop of the route comes next, and what to read for it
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
SlashCmdList.FOREVERDUNGEONROUTESCOMPANION = function() addon.Toggle() end

local function listen(routeMap)
	local function followKills()
		addon.Guide.FollowKills()
		addon.Panel.Refresh()
	end
	routeMap:On("PROGRESS_CHANGED", followKills)
	routeMap:On("DUNGEON_CHANGED", followKills)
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
