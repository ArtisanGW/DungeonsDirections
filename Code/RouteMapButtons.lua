local _, addon = ...

-- Ties the directions to the route map: a map icon in the bar of its window and of its small map
-- opens and closes them, and the directions open whenever the route map opens (on entering a
-- dungeon it opens by itself). The route map's frames are made on first use, so the icons are added
-- after its Open and OpenMini, as post-hooks.

local RouteMapButtons = {}
addon.RouteMapButtons = RouteMapButtons

local MAP_ICON = "Interface\\Icons\\INV_Misc_Map_01"

-- A map icon button left of "neighbour" (the route map's resize button), in the same bar.
local function addMapIcon(name, neighbour, size, gap)
	local button = CreateFrame("Button", name, neighbour:GetParent())
	button:SetSize(size, size)
	button:SetPoint("RIGHT", neighbour, "LEFT", -gap, 0)
	button:SetNormalTexture(MAP_ICON)
	button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	button:SetScript("OnClick", addon.Toggle)
	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetText("Directions", 1, 1, 1)
		GameTooltip:AddLine("Left or right to the next stop", 0.7, 0.7, 0.7, true)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", GameTooltip_Hide)
	return button
end

local windowIcon, miniIcon

local function addIcons()
	local window = _G.ForeverDungeonRoutesFrame
	if not windowIcon and window and window.Smaller then
		windowIcon = addMapIcon("DungeonsDirectionsWindowIcon", window.Smaller, 20, 8)
	end
	local miniWindow = _G.ForeverDungeonRoutesMini
	if not miniIcon and miniWindow and miniWindow.Larger then
		miniIcon = addMapIcon("DungeonsDirectionsMiniIcon", miniWindow.Larger, 16, 3)
		-- the small map's title ends at the icon now, not under it
		if miniWindow.Title then miniWindow.Title:SetPoint("RIGHT", miniIcon, "LEFT", -6, 0) end
	end
end

local function onRouteMapOpened()
	addIcons()
	addon.Panel.Show()
end

function RouteMapButtons.Attach(routeMap)
	local window = routeMap.Window
	if not window or not window.Open or not window.OpenMini then return end
	hooksecurefunc(window, "Open", onRouteMapOpened)
	hooksecurefunc(window, "OpenMini", onRouteMapOpened)
end
