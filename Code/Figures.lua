local addonName, addon = ...

-- The figures of the "You are here icon" (Sketch.lua draws them): the stick figure and the pixel-art
-- adventurer, standing, drawn here in numbers and letters, and the two that move: the running stick
-- figure, drawn here too, and the hero, a sheet of sprites.
--
-- What a moving figure does (Figures.State), the first that is true:
--   fight  you are in a fight (the game says so): it swings its sword
--   drink  you have the Drink or the Food buff: it raises a flask
--   run    you move: it runs along the way
--   idle   it stands and breathes
-- Each is an animation: a list of frames shown in turn, each for its "seconds", then again from the
-- first (Figures.STICK.run, Figures.HERO.run). The figures face right; Sketch.lua mirrors them when
-- they go left.

local Figures = {}
addon.Figures = Figures

----------------------------------------------------------------------------------------------------
-- What you do
----------------------------------------------------------------------------------------------------

-- The buffs of sitting down to drink or eat, by the name of a spell that gives each (every rank has
-- the same name, in your language).
local DRINK_SPELLS = { 430, 433 } -- Drink, Food
local player = { fighting = false, drinking = false }

-- Whether you have a buff named as one of DRINK_SPELLS.
local function hasDrinkBuff()
	for _, spellID in ipairs(DRINK_SPELLS) do
		local name = C_Spell.GetSpellName(spellID)
		if name and not (issecretvalue and issecretvalue(name))
			and C_UnitAuras.GetAuraDataBySpellName("player", name, "HELPFUL") ~= nil then
			return true
		end
	end
	return false
end

-- Reads from the game whether you fight and whether you drink; event is the game event that tells
-- of a change (nil: just read). The fight's start and end are taken from their events; your buffs are
-- not read in a fight, where nobody drinks.
function Figures.ReadPlayer(event)
	if event == "PLAYER_REGEN_DISABLED" then
		player.fighting = true
	elseif event == "PLAYER_REGEN_ENABLED" then
		player.fighting = false
	else
		player.fighting = UnitAffectingCombat("player") == true
	end
	player.drinking = not player.fighting and hasDrinkBuff()
end

-- What a moving figure does now; moving: whether it still has a way to run.
function Figures.State(moving)
	if player.fighting then return "fight" end
	if player.drinking then return "drink" end
	if moving then return "run" end
	return "idle"
end

-- The frame after frame "index" of an animation: the next, or the first after the last.
function Figures.NextFrame(animation, index)
	return index % #animation + 1
end

----------------------------------------------------------------------------------------------------
-- The stick figure
----------------------------------------------------------------------------------------------------

-- In units of its own, from its middle: its feet at -8, the top of its head at 8 (Sketch.lua draws
-- it as tall as the icon's size). A frame is { headX, headY, strokes }: the middle of its head, and
-- its strokes { fromX, fromY, toX, toY, far = true for a limb on its far side (drawn darker),
-- item = true for what it holds (drawn thicker) }.
Figures.STICK_HEIGHT, Figures.STICK_FEET, Figures.STICK_HEAD_RADIUS = 16.6, 8, 2.5
Figures.STICK_THICKNESS, Figures.STICK_ITEM_THICKNESS, Figures.STICK_FAR_SHADE = 1.2, 1.6, 0.6
local STICK_HIP_Y, STICK_SHOULDER_Y, STICK_HEAD_Y = -2, 2.5, 5.5

-- The stick figure standing still, seen from the front: the "Stick figure" icon.
Figures.STICK_STANDING = { headX = 0, headY = STICK_HEAD_Y, strokes = {
	{ 0, 3, 0, -2 },      -- body
	{ -4, 0.5, 4, 1.5 },  -- arms, a little askew as a hand draws
	{ 0, -2, -3, -8 },    -- left leg
	{ 0, -2, 3.5, -7.5 }, -- right leg
} }

-- A frame from a pose seen from the side. A pose says where the joints are:
--   lean      how far its shoulders are ahead of its hips
--   drop      how far its shoulders and head are lowered (a breath, a landing foot)
--   nearLeg, farLeg  { kneeX, kneeY, footX, footY }
--   nearArm, farArm  { elbowX, elbowY, handX, handY }
--   item      { toX, toY } from the near hand: a sword, a flask
--   headX, headY  the head moved from its place (thrown back to drink)
local function stickFrame(pose)
	local drop = pose.drop or 0
	local shoulderX, shoulderY = pose.lean or 0, STICK_SHOULDER_Y - drop
	local strokes = { { 0, STICK_HIP_Y, shoulderX, shoulderY + 0.5 } }
	local function limb(fromX, fromY, joints, far)
		strokes[#strokes + 1] = { fromX, fromY, joints[1], joints[2], far = far }
		strokes[#strokes + 1] = { joints[1], joints[2], joints[3], joints[4], far = far }
	end
	limb(0, STICK_HIP_Y, pose.farLeg, true)
	limb(shoulderX, shoulderY, pose.farArm, true)
	limb(0, STICK_HIP_Y, pose.nearLeg)
	limb(shoulderX, shoulderY, pose.nearArm)
	if pose.item then
		local handX, handY = pose.nearArm[3], pose.nearArm[4]
		strokes[#strokes + 1] = { handX, handY, handX + pose.item[1], handY + pose.item[2], item = true }
	end
	return { headX = shoulderX * 1.3 + (pose.headX or 0), headY = STICK_HEAD_Y - drop + (pose.headY or 0),
		strokes = strokes }
end

-- The same pose a step later: the near and the far limbs changed places.
local function otherStep(pose)
	local other = {}
	for key, value in pairs(pose) do other[key] = value end
	other.nearLeg, other.farLeg, other.nearArm, other.farArm = pose.farLeg, pose.nearLeg, pose.farArm, pose.nearArm
	return other
end

local STICK_LEGS_STANDING = { near = { 0.6, -5, 1, -8 }, far = { -0.5, -5, -1.2, -8 } }
local STICK_ARMS_HANGING = { near = { 0.9, 0.4, 1.2, -1.6 }, far = { -0.8, 0.4, -1, -1.6 } }
local STICK_LEGS_FIGHTING = { near = { 1.8, -5, 2.8, -8 }, far = { -1.2, -5, -2.8, -8 } }
-- the run: a foot lands ahead, takes the weight, the other leg passes; then the same on the other foot
local STICK_RUN = {
	{ lean = 1.2, nearLeg = { 2.8, -4.5, 4.6, -7.6 }, farLeg = { -1.6, -5, -4.6, -5.4 },
		nearArm = { -0.6, 0.8, -2.6, 0.2 }, farArm = { 2.8, 1, 4.4, 2.8 } },
	{ lean = 1.2, drop = 0.6, nearLeg = { 1.8, -5.2, 0.6, -8 }, farLeg = { -0.6, -5.2, -3.4, -6 },
		nearArm = { 0, 0.4, -1.2, -0.8 }, farArm = { 2.2, 0.4, 3.6, 1.4 } },
	{ lean = 1.2, nearLeg = { 0.3, -5, -0.6, -8 }, farLeg = { 2.8, -4, 1.6, -6.6 },
		nearArm = { 1, 0.2, 1.8, -1.4 }, farArm = { 1.2, 0.2, 2.4, -0.8 } },
}

Figures.STICK = {
	idle = {
		seconds = 0.5,
		stickFrame({ nearLeg = STICK_LEGS_STANDING.near, farLeg = STICK_LEGS_STANDING.far,
			nearArm = STICK_ARMS_HANGING.near, farArm = STICK_ARMS_HANGING.far }),
		stickFrame({ drop = 0.5, nearLeg = STICK_LEGS_STANDING.near, farLeg = STICK_LEGS_STANDING.far,
			nearArm = { 1.1, 0.1, 1.3, -1.9 }, farArm = { -1, 0.1, -1.1, -1.9 } }),
	},
	run = {
		seconds = 0.1,
		stickFrame(STICK_RUN[1]), stickFrame(STICK_RUN[2]), stickFrame(STICK_RUN[3]),
		stickFrame(otherStep(STICK_RUN[1])), stickFrame(otherStep(STICK_RUN[2])), stickFrame(otherStep(STICK_RUN[3])),
	},
	-- the sword swing: raised behind the head, over the top, straight ahead, down
	fight = {
		seconds = 0.11,
		stickFrame({ lean = -0.4, nearLeg = STICK_LEGS_FIGHTING.near, farLeg = STICK_LEGS_FIGHTING.far,
			nearArm = { -1.6, 4, -1, 6.4 }, farArm = { 1.2, 0.8, 2.2, 0 }, item = { -3.2, 3.2 } }),
		stickFrame({ lean = 0.4, nearLeg = STICK_LEGS_FIGHTING.near, farLeg = STICK_LEGS_FIGHTING.far,
			nearArm = { 2.2, 4, 3.6, 5.6 }, farArm = { 1.4, 0.8, 2.2, 0 }, item = { 3, 3.4 } }),
		stickFrame({ lean = 1, nearLeg = STICK_LEGS_FIGHTING.near, farLeg = STICK_LEGS_FIGHTING.far,
			nearArm = { 3, 2.4, 5, 2.2 }, farArm = { 1.6, 0.6, 2.4, -0.2 }, item = { 4.6, 0 } }),
		stickFrame({ lean = 1.2, drop = 0.4, nearLeg = STICK_LEGS_FIGHTING.near, farLeg = STICK_LEGS_FIGHTING.far,
			nearArm = { 2.8, 0.6, 4.4, -1 }, farArm = { 1.6, 0.4, 2.4, -0.4 }, item = { 3.2, -3.4 } }),
	},
	-- the drink: the flask lifted, at the mouth, tipped with the head thrown back, at the mouth
	drink = {
		seconds = 0.3,
		stickFrame({ nearLeg = STICK_LEGS_STANDING.near, farLeg = STICK_LEGS_STANDING.far,
			nearArm = { 1.6, 0.4, 3, 1.6 }, farArm = STICK_ARMS_HANGING.far, item = { 0, 1.4 } }),
		stickFrame({ nearLeg = STICK_LEGS_STANDING.near, farLeg = STICK_LEGS_STANDING.far,
			nearArm = { 2.4, 1.4, 3, 3.8 }, farArm = STICK_ARMS_HANGING.far, item = { -0.4, 1.4 } }),
		stickFrame({ lean = -0.3, nearLeg = STICK_LEGS_STANDING.near, farLeg = STICK_LEGS_STANDING.far,
			nearArm = { 2.4, 2, 3, 4.6 }, farArm = STICK_ARMS_HANGING.far, item = { -1, 1.2 }, headX = -0.4 }),
	},
}
Figures.STICK.drink[4] = Figures.STICK.drink[2]

----------------------------------------------------------------------------------------------------
-- The adventurer
----------------------------------------------------------------------------------------------------

-- Pixel art: a letter a pixel, the top row first, "." nothing. C is your class's colour and c a
-- darker shade of it; the other inks are in INKS. Its head is not drawn here: the face of your race
-- (Sketch.RaceHeadAtlas), round, ADVENTURER_HEAD_PIXELS wide, over the top ADVENTURER_HEAD_OVERLAP
-- rows of its body, which is ADVENTURER_BODY_ROWS rows tall.
Figures.ADVENTURER_BODY_ROWS, Figures.ADVENTURER_HEAD_PIXELS, Figures.ADVENTURER_HEAD_OVERLAP = 10, 10, 2
Figures.CLASS_SHADE = 0.65
Figures.INKS = {
	o = { 0.13, 0.10, 0.08 }, -- the outline
	P = { 0.55, 0.36, 0.18 }, -- the pack
	B = { 0.30, 0.19, 0.10 }, -- the belt
	G = { 0.95, 0.78, 0.25 }, -- gold: the buckle and the sword's hilt
	L = { 0.32, 0.30, 0.36 }, -- the trousers
	T = { 0.42, 0.26, 0.13 }, -- the boots
	s = { 0.80, 0.84, 0.88 }, -- the sword's steel
	h = { 0.85, 0.66, 0.48 }, -- the hands
}

-- A figure from rows of pixels: { runs, middle }. runs are the rows as rectangles, each row's
-- stretches of one ink { column, row, length, ink }, columns from the left and rows from the bottom,
-- both from 0. middle: the pixels from the left edge to the middle of the figure.
local function pixelFigure(rows, middle)
	local runs = {}
	for rowIndex, row in ipairs(rows) do
		local column = 1
		while column <= #row do
			local ink = row:sub(column, column)
			local last = column
			while row:sub(last + 1, last + 1) == ink do last = last + 1 end
			if ink ~= "." then
				runs[#runs + 1] = { column = column - 1, row = #rows - rowIndex, length = last - column + 1, ink = ink }
			end
			column = last + 1
		end
	end
	return { runs = runs, middle = middle }
end

-- The adventurer standing still, seen from the front, a pack on its back and its sword in hand: the
-- "Adventurer" icon.
Figures.ADVENTURER_STANDING = pixelFigure({
	"...ooooooo.o.",
	".ooCCCCCCCoso",
	"oPocCCCCCcoso",
	"oPocCCCCCcoso",
	"oPocCCCCCcGGG",
	"oPohBBGBBhhGo",
	"..oCCCcCCCo..",
	"...oLLoLLo...",
	"...oTToTTo...",
	"..oTTToTTTo..",
}, 6.5)

----------------------------------------------------------------------------------------------------
-- The hero
----------------------------------------------------------------------------------------------------

-- The "Hero" icon: the sprites of "Animated Pixel Adventurer" by rvros (Media/CREDITS.md), the frames
-- this addon uses packed into one picture by tools/pack_hero.py: cells of cellWidth by cellHeight
-- pixels on a sheet of sheetWidth by sheetHeight, each frame { column, row } from the left and the
-- top, from 0. The hero stands on the bottom edge of its cell, in its middle, and is figureHeight
-- pixels tall from its feet to the top of its head.
Figures.HERO = {
	file = "Interface\\AddOns\\" .. addonName .. "\\Code\\Media\\Hero.tga",
	sheetWidth = 512, sheetHeight = 128, cellWidth = 50, cellHeight = 37, figureHeight = 30,
	idle = { seconds = 0.25, { 0, 0 }, { 1, 0 }, { 2, 0 }, { 3, 0 } },
	run = { seconds = 0.1, { 4, 0 }, { 5, 0 }, { 6, 0 }, { 7, 0 }, { 8, 0 }, { 9, 0 } },
	fight = { seconds = 0.1, { 0, 1 }, { 1, 1 }, { 2, 1 }, { 3, 1 }, { 4, 1 } },
	-- its "use an item" frames: a flask taken out, lifted, at the mouth
	drink = { seconds = 0.3, { 5, 1 }, { 6, 1 }, { 7, 1 }, { 6, 1 } },
}

-- A frame's cell on the sheet, as shares of it: left, right, top, bottom.
function Figures.HeroCell(frame)
	local hero = Figures.HERO
	return frame[1] * hero.cellWidth / hero.sheetWidth, (frame[1] + 1) * hero.cellWidth / hero.sheetWidth,
		frame[2] * hero.cellHeight / hero.sheetHeight, (frame[2] + 1) * hero.cellHeight / hero.sheetHeight
end
