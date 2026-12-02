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
--   Entrances.lua                      Maraudon, Stratholme: the door you came in by, from the first room named
--   BossTipsData.lua                   the boss notes cut to a few short words (Caveman boss tips)
--   BossTips.lua                       what to do in the boss fight, at the boss
--   Sketch.lua                         the drawing of the step, seen from above
--   KeyLegend.lua                      a bar of controller keys under the window (DevTools snippet)
--   ControllerFocus.lua                the window's own controller focus (DevTools snippet)
--   FieldNotes.lua                     the note of Brann under the turns: dungeon lore and other lines
--   Panel.lua                          the small window with the step to walk, and the options preview
--   RouteMapButtons.lua                the map icon in the route map's windows
--   RouteMapMarker.lua                 the guess where you are as the player dot on the route map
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
function DungeonsDirections_NextBoss() addon.Panel.PageBoss(1) end
function DungeonsDirections_PreviousBoss() addon.Panel.PageBoss(-1) end
-- The routes the window reads (Forever Dungeon Routes when installed, else the built-in ones), for
-- dev tools such as the screenshot tour.
function DungeonsDirections_RouteMap() return addon.Guide.RouteMap() end

BINDING_HEADER_DUNGEONSDIRECTIONS = "Dungeons Directions"
BINDING_NAME_DUNGEONSDIRECTIONS_TOGGLE = "Show directions"
BINDING_NAME_DUNGEONSDIRECTIONS_NEXT = "Next stop"
BINDING_NAME_DUNGEONSDIRECTIONS_PREVIOUS = "Previous stop"
BINDING_NAME_DUNGEONSDIRECTIONS_NEXT_BOSS = "Next boss"
BINDING_NAME_DUNGEONSDIRECTIONS_PREVIOUS_BOSS = "Previous boss"

SLASH_DUNGEONSDIRECTIONS1 = "/ddir"
SLASH_DUNGEONSDIRECTIONS2 = "/dungeonsdirections"
-- /ddir reset: back to the step after the last boss down, drawn from its start (after Previous or
-- Next, or when the step looks wrong)
SlashCmdList.DUNGEONSDIRECTIONS = function(message)
	if strtrim(message or ""):lower() ~= "reset" then
		addon.Toggle()
		return
	end
	addon.Guide.FollowKills()
	addon.Progress.Reset()
	if addon.Panel.Show() then
		report("back to the step after the last boss down.")
	else
		report("no dungeon route here. Enter a dungeon, or open the route map of a dungeon.")
	end
end

-- A death in a dungeon: coming back in, the way to the next boss reads from the entrance (run back).
-- Brought back to life where you fell (a resurrection), there is no run back.
local diedIn
local deathEventFrame = CreateFrame("Frame")
deathEventFrame:RegisterEvent("PLAYER_DEAD")
deathEventFrame:RegisterEvent("PLAYER_ALIVE")
deathEventFrame:RegisterEvent("PLAYER_UNGHOST")
deathEventFrame:SetScript("OnEvent", function(_, event)
	local routeMap = addon.Guide.RouteMap()
	local insideKey = routeMap and routeMap.currentKey
	if event == "PLAYER_DEAD" then
		diedIn = insideKey
	elseif insideKey and not UnitIsGhost("player") then
		diedIn = nil
	end
end)

local function listenTo(routeMap)
	local function followKills()
		addon.RunRecords.Update()
		addon.Guide.FollowKills()
		addon.Panel.Refresh()
	end
	routeMap:On("PROGRESS_CHANGED", followKills)
	-- entering a dungeon (or logging in inside one) opens the panel, leaving it closes the panel
	if addon.Guide.DungeonChanged() == "entered" then
		addon.Entrances.Entered()
		addon.Panel.Show(true)
	end
	addon.RunRecords.Update()
	routeMap:On("DUNGEON_CHANGED", function()
		local change = addon.Guide.DungeonChanged()
		if change == "entered" then
			if diedIn and diedIn == routeMap.currentKey then addon.Guide.StartRunBack() end
			diedIn = nil
		end
		followKills()
		if change == "entered" then
			addon.Entrances.Entered()
			addon.Panel.Show(true)
		end
		if change == "left" then addon.Panel.Hide() end
	end)
	routeMap:On("ROUTE_CHANGED", function()
		addon.Guide.ForgetRoutes()
		followKills()
	end)
	routeMap:On("ROOM_CHANGED", function()
		-- Maraudon, Stratholme: the first room named may tell the door you came in by (and switch the route)
		addon.Entrances.RoomChanged()
		addon.Progress.RoomChanged(addon.Guide.RoomName())
		addon.Panel.Refresh()
	end)
	-- a boss fight of the step's stop: you are at the stop, and the window shows what to do in the fight
	routeMap:On("ENCOUNTER_STARTED", function(encounterID)
		local step = addon.Guide.Describe()
		if not (step and step.encounters) then return end
		for _, stepEncounterID in ipairs(step.encounters) do
			if stepEncounterID == encounterID then
				addon.BossTips.FightStarted(step.dungeon .. ":" .. step.step)
				if step.shape and addon.Progress.Estimate() then addon.Progress.SetYards(step.shape.length, 0) end
				addon.Panel.Refresh()
				return
			end
		end
	end)
	routeMap:On("SHOWN_CHANGED", addon.Panel.Refresh)
	addon.RouteMapButtons.Attach(routeMap)
	addon.RouteMapMarker.Attach(routeMap)
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:SetScript("OnEvent", function(self, event, addonName)
	if event == "ADDON_LOADED" and addonName == "DungeonsDirections" then
		DungeonsDirectionsDB = DungeonsDirectionsDB or {}
		DungeonsDirectionsDB.position = DungeonsDirectionsDB.position or {}
		addon.settings = DungeonsDirectionsDB
		addon.SettingsPage.Register()
	elseif event == "PLAYER_LOGIN" then
		self:UnregisterAllEvents()
		if not _G.ForeverDungeonRoutes then addon.BuiltInRoutes.Start() end
		listenTo(addon.Guide.RouteMap())
	end
end)
