local _, addon = ...

-- Starts the addon: saved settings, the chat command, the key bindings, the AddOns menu entry, the
-- route map's icons, and a fresh panel whenever the route map reports a kill, another dungeon or
-- another route.

local function report(message)
	print("|cffffd100Route Directions:|r " .. message)
end

function addon.Toggle()
	if not addon.Guide.RouteMap() then
		report("needs Forever Dungeon Routes, for the routes.")
	elseif not addon.Panel.Toggle() then
		report("no dungeon route here. Enter a dungeon, or open a dungeon's route map.")
	end
end

-- key binding, and the entry in the game's AddOns menu (AddonCompartmentFunc)
function RouteDirections_Toggle() addon.Toggle() end
function RouteDirections_Next() addon.Panel.Move(1) end
function RouteDirections_Previous() addon.Panel.Move(-1) end

BINDING_HEADER_ROUTEDIRECTIONS = "Route Directions"
BINDING_NAME_ROUTEDIRECTIONS_TOGGLE = "Show directions"
BINDING_NAME_ROUTEDIRECTIONS_NEXT = "Next stop"
BINDING_NAME_ROUTEDIRECTIONS_PREVIOUS = "Previous stop"

SLASH_ROUTEDIRECTIONS1 = "/rdir"
SLASH_ROUTEDIRECTIONS2 = "/routedirections"
SlashCmdList.ROUTEDIRECTIONS = function() addon.Toggle() end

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
	if event == "ADDON_LOADED" and name == "RouteDirections" then
		RouteDirectionsDB = RouteDirectionsDB or {}
		RouteDirectionsDB.position = RouteDirectionsDB.position or {}
		addon.settings = RouteDirectionsDB
	elseif event == "PLAYER_LOGIN" then
		self:UnregisterAllEvents()
		local routeMap = addon.Guide.RouteMap()
		if routeMap and routeMap.On then listen(routeMap) end
	end
end)
