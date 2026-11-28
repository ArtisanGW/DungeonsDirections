-- Prints the figures of Code/Figures.lua as JSON, for tools/figure_gifs.py.
-- From the repo root:  luajit tools/dump_figures.lua
local addon = {}
assert(loadfile("Code/Figures.lua"))("DungeonsDirections", addon)
local Figures = addon.Figures

-- A table with numbered items is {"list": [...]} plus its named fields; any other table an object.
local function json(value)
	if type(value) == "table" then
		local items, fields = {}, {}
		for _, item in ipairs(value) do items[#items + 1] = json(item) end
		for key, item in pairs(value) do
			if type(key) == "string" then fields[#fields + 1] = ('"%s":%s'):format(key, json(item)) end
		end
		if #items > 0 then fields[#fields + 1] = '"list":[' .. table.concat(items, ",") .. "]" end
		return "{" .. table.concat(fields, ",") .. "}"
	end
	if type(value) == "string" then return '"' .. value:gsub("\\", "\\\\") .. '"' end
	return tostring(value)
end

print(json({ stick = Figures.STICK, hero = Figures.HERO, stickHeight = Figures.STICK_HEIGHT,
	stickFeet = Figures.STICK_FEET, headRadius = Figures.STICK_HEAD_RADIUS, thickness = Figures.STICK_THICKNESS,
	itemThickness = Figures.STICK_ITEM_THICKNESS, farShade = Figures.STICK_FAR_SHADE }))
