local _, addon = ...

-- What to do in the boss fight, shown in place of the turns when you are at the boss: a few short
-- lines, the most important first and larger. With "Caveman boss tips" on, in English, they come from
-- BossTipsData.lua (the route's notes cut short); otherwise the stop's note from the route (its
-- tooltip on the route map), cut into points. It shows from
-- the start of the boss's fight, or with "Guess where you are" on once you may be within NEAR_YARDS of
-- the boss, and stays until the step changes (after a wipe too). The game's Adventure Guide can't
-- give these: Forever turns it off (EncounterJournalDisabled game rule, empty in Ragefire Chasm,
-- probe 2026-11-28).

local BossTips = {}
addon.BossTips = BossTips

local NEAR_YARDS = 35

-- The note's points: split at ";", each started with a capital, without the spaces around.
function BossTips.Points(note)
	local points = {}
	for part in (note or ""):gmatch("[^;]+") do
		part = part:match("^%s*(.-)%s*$")
		if part ~= "" then points[#points + 1] = part:sub(1, 1):upper() .. part:sub(2) end
	end
	return points
end

-- With the guess (Progress.Estimate) the boss may be this close: its far end within NEAR_YARDS.
function BossTips.IsNear(stepLength, estimate)
	return estimate ~= nil and stepLength - estimate.high <= NEAR_YARDS
end

local shownFor -- the step ("dungeon:step") the tips show for, once near or fighting

-- The boss of this step ("dungeon:step") started its fight.
function BossTips.FightStarted(stepKey)
	shownFor = stepKey
end

-- The short English lines of a boss fight from BossTipsData.lua (encounters: the stop's IDs), else nil.
function BossTips.Short(encounters, locale)
	if not (encounters and addon.BossTipsData and (locale == "enUS" or locale == "enGB")) then return nil end
	for _, encounterID in ipairs(encounters) do
		if addon.BossTipsData[encounterID] then return addon.BossTipsData[encounterID] end
	end
	return nil
end

-- The points to show for step (Guide.Describe) instead of its turns, else nil.
function BossTips.For(step, estimate)
	if step.kind ~= "boss" or step.done or not step.note then return nil end
	if not step.preview then -- the options preview shows them at once, and keeps nothing
		local stepKey = step.dungeon .. ":" .. step.step
		if shownFor ~= stepKey and step.shape and BossTips.IsNear(step.shape.length, estimate) then
			shownFor = stepKey
		end
		if shownFor ~= stepKey then return nil end
	end
	return BossTips.Of(step.encounters, step.note)
end

-- With Caveman boss tips on, each tip starts with "- ": a bullet list.
function BossTips.Bulleted(points)
	if not (addon.settings and addon.settings.caveman) then return points end
	local bulleted = {}
	for index, point in ipairs(points) do bulleted[index] = "- " .. point end
	return bulleted
end

-- The points of a boss fight (its encounters and the stop's note): the short lines with Caveman boss
-- tips on, else the note cut into points; nil when there are none.
function BossTips.Of(encounters, note)
	local short = addon.settings and addon.settings.caveman and BossTips.Short(encounters, GetLocale())
	local points = short or BossTips.Points(note)
	return #points > 0 and points or nil
end
