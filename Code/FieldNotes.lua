local _, addon = ...

-- Brann's note: a line under the turns from the explorer who drew the map, Brann Bronzebeard, signed
-- "With love, Brann". By default it tells of the dungeon (LORE, a few lines each, one for a step;
-- in a dungeon full of lava "Don't drink the lava." is one of them); a jump or a drop on the way
-- gets a warning instead. Options can turn
-- it off, pick one general line (GENERAL) for every step, or take a line the player wrote.

local FieldNotes = {}
addon.FieldNotes = FieldNotes

FieldNotes.SIGNATURE = "With love, Brann"
FieldNotes.JUMP = "Mind your jump, friend: the drop is longer than it looks."
FieldNotes.LAVA = "Don't drink the lava."

-- Lines for any dungeon. Options' Note slider offers each (its short label on the slider).
FieldNotes.GENERAL = {
	{ label = "Bring it back", text = "Bring that map back, I'm not drawing another." },
	{ label = "Drawn in the dark", text = "I drew this by torchlight, on the run. Forgive the corners." },
	{ label = "Count your party", text = "Count your party at every door. I lost a pack mule that way." },
	{ label = "If it glows", text = "If it glows, don't lick it. If it hums, don't stand on it." },
	{ label = "Eat first", text = "Eat before the boss, not during. Trust me on this one." },
	{ label = "Scale is a guess", text = "The scale is a guess. The danger is not." },
	{ label = "Left hand rule", text = "Lost? Keep a hand on the left wall. Works in most places." },
	{ label = "Write it down", text = "Whatever you find down there, write it down. The League pays for notes." },
	{ label = "Mind the healer", text = "Keep the healer alive and the healer keeps you alive. Old dwarven wisdom." },
}

-- The dungeons with lava: "Don't drink the lava." is one more of their lore lines.
local LAVA_DUNGEONS = { ragefire = true, blackrockdepths = true, lowerblackrock = true, upperblackrock = true,
	moltencore = true }
-- A line of the way that tells of a jump or a drop holds one of these words.
local JUMP_WORDS = { "jump", "drop" }

-- What Brann tells of each dungeon, by its route key.
FieldNotes.LORE = {
	ragefire = {
		"Right under Orgrimmar, this one. The orcs built a city on top of a volcano and called it home.",
		"The Burning Blade cult hides down here. Warlocks, the lot of them.",
		"The troggs dug up from below, same as they did to us in Gnomeregan.",
		"Taragaman is a felguard the cultists called up. They can't send him back.",
	},
	hallofthanes = {
		"Under the High Seat of Ironforge. I walked these halls as a lad.",
		"The old thanes of the Bronzebeard clan rest here. Step lightly.",
		"Dark Iron hands have been at the vaults. The forge fires burn the wrong color.",
		"If you see Magni, tell him his brother says hello.",
	},
	ruinsoflordaeron = {
		"The capital of Lordaeron, before Prince Arthas came home.",
		"King Terenas fell in the throne room. Some say you can still hear it.",
		"Rose petals on the way in, blood on the way out. That was the day.",
		"The Forsaken live under these stones now. Knock first.",
	},
	deadmines = {
		"The Defias were the stonemasons who rebuilt Stormwind. Nobody paid them.",
		"Edwin VanCleef runs the Brotherhood from a ship, in a cave, under a barn.",
		"Mind the goblins and their shredders. They cut more than timber.",
		"There is a whole juggernaut down there, ready to sail on Stormwind.",
		"Cookie makes a stew you should not try.",
	},
	wailingcaverns = {
		"Naralex came to dream the Barrens green again. The dream went bad.",
		"His own druids turned on him. They wear fangs now.",
		"The wailing is steam through the rock. Mostly.",
		"Wake the dreamer and the caverns may yet heal.",
	},
	shadowfang = {
		"Baron Silverlaine held this keep, before the archmage came.",
		"Arugal called the worgen to fight the Scourge. They ate his allies instead.",
		"He calls them his children now. Mad as a box of gnomes.",
		"The stables are haunted. So is the kitchen. So is everything.",
	},
	excavationsite = {
		"One of ours, this dig. The Explorers' League broke ground here.",
		"Whelgar found fossils on top. What lies under them is older.",
		"The raptors moved in when the diggers moved out.",
		"That guardian is titan work. Don't scratch it, I want a rubbing.",
	},
	blackfathom = {
		"A temple of Elune once, before the Sundering dropped it in the sea.",
		"The Twilight's Hammer pray here to something that sleeps under the water.",
		"Naga and satyrs share these halls. Neither likes guests.",
		"Aku'mai is a hydra the old ones left behind. The cult feeds it.",
	},
	stockade = {
		"The prison of Stormwind, right under the canals. The inmates hold it now.",
		"Bazil Thredd leads the riot. Defias, of course.",
		"Dextren Ward ate his own squad. Don't share his table.",
		"Short halls, tight corners. Pull them back to you.",
	},
	dalaran = {
		"The city of the Kirin Tor, under its violet dome since Archimonde knocked it flat.",
		"You go in through the sewers. Every wizard city has good sewers.",
		"Magic leaks from every wall. The anomalies are what it leaves behind.",
		"The shade at the end was an archmage once. He never left his study.",
	},
	razorfenkraul = {
		"The quilboar say these thorns grew from the blood of Agamaggan, the great boar.",
		"Charlga Razorflank rules here, with a little help from the Scourge.",
		"Mind the thorns overhead. They mind you.",
		"The bats are worse than the boars. Don't tell the boars.",
	},
	gnomeregan = {
		"The gnomes let out the radiation to drown the troggs. It drowned the gnomes too.",
		"Thermaplugg told them to do it. He wanted the throne.",
		"The leper gnomes still think it is all going fine.",
		"Don't press the buttons. If you press the buttons, press them all.",
		"That green glow is not good for your beard.",
	},
	sm_graveyard = {
		"The Scarlet Crusade bury their own here, and question everyone else.",
		"Vishas loves his work. Don't let him start on you.",
		"The dead of the monastery don't all stay down.",
		"Bloodmage Thalnos was a Crusader once. Look what it got him.",
	},
	sm_library = {
		"The finest library in Lordaeron, and nobody is allowed to read in it.",
		"Loksey trains the hounds. They are better company than he is.",
		"Arcanist Doan guards the books. He burns what he can't keep.",
		"Whisper in here. Not for the monks, for your own good.",
	},
	drownedcity = {
		"I'lalai, the troll city from the Third Legend. The sea took it whole.",
		"Trolls built it, naga hold it, and a pirate crew got lost in it.",
		"Hold your breath for the door. It is under the water.",
		"Min'loth called the wave that drowned the place. He is still in it.",
	},
	sm_armory = {
		"Herod is the champion of the Crusade. He spins. Step back when he spins.",
		"Every blade in here was meant for the undead. They are not picky now.",
		"The trainees rush in when Herod falls. Twenty of them.",
		"A fine armory. Shame about the owners.",
	},
	razorfendowns = {
		"The Scourge came to the quilboar here, and the quilboar said yes.",
		"Amnennar the Coldbringer is a lich. He made the bone piles walk.",
		"There is a gong at the top. Ring it and see who answers.",
		"Dead boars smell worse than living ones. Only just.",
	},
	sm_cathedral = {
		"Mograine killed his own father for that command. Ask him about it.",
		"Whitemane brings him back up when he falls. Mind her sleep spell.",
		"Every door in here opens on a sermon and a sword.",
		"Arise, my champion! You will hear it. Be ready.",
	},
	kroldok = {
		"The ogres fell back here after the siege of Farholde went wrong.",
		"Twilight's Hammer colors on an ogre. I have seen prettier things.",
		"Two heads, one thought between them, and it is about you.",
		"Overlord Mugg sits at the back. Ogres always put the big one at the back.",
	},
	uldaman = {
		"My favorite. A titan vault, buried since before the dwarves were dwarves.",
		"The earthen in here are our grandfathers, in a way. Be polite.",
		"The Dark Irons got in before us. They dig fast and read slow.",
		"The Discs of Norgannon are in the back. Don't touch. Well, touch a little.",
		"Archaedas wakes when you reach the vault. He is not a morning person.",
	},
	zulfarrak = {
		"The Sandfury trolls held this city when the desert was still a jungle.",
		"There is a pool at the heart of it, and Gahz'rilla sleeps under it.",
		"Free the prisoners on the pyramid and hold the stairs. Trust me.",
		"Sul'thraze was broken in two here. Both halves are still about.",
	},
	alcazprison = {
		"The Defias held King Varian on this island. Nobody knew for years.",
		"Naga had the place first. Some never left.",
		"The cells go deeper than the keep. So does the water.",
		"Whatever The Questioner asks, don't answer.",
	},
	maraudon = {
		"Zaetar, son of Cenarius, loved an earth princess here. The centaur came of it.",
		"The centaur killed their father. They guard his grave all the same.",
		"Princess Theradras keeps him below the falls. She is the size of a house.",
		"Purple side or orange side, both end at the same drop.",
	},
	sunkentemple = {
		"The Atal'ai tried to call up Hakkar the Soulflayer here. Ysera sank the lot.",
		"The green dragons she left on guard went wrong in the dark.",
		"Light the statues in the right order. I got it on the fourth try.",
		"The Shade of Eranikus was her own consort. A sad business.",
	},
	blackrockdepths = {
		"Shadowforge City. The Dark Irons carved a whole kingdom into the mountain.",
		"Emperor Thaurissan serves Ragnaros now. His forefather called the brute up.",
		"The Grim Guzzler is the best tavern you will ever fight your way into.",
		"Seven dwarf kings lie in the Summoners' Tomb. They get up for guests.",
		"Princess Moira is in there. My niece. Be gentle.",
	},
	diremaul_east = {
		"Eldre'Thalas, a Highborne city. The satyrs took this wing.",
		"Alzzin the Wildshaper is rotting the old tree from the roots.",
		"Pusillin has a key and a head start. Chase him.",
		"The imps come in packs. Count them twice.",
	},
	lowerblackrock = {
		"The Dark Horde holds the lower spire. Orcs, trolls and ogres, all angry.",
		"Rend Blackhand calls himself Warchief. Thrall disagrees.",
		"The spiders nest by the bridge. Step on them before they hatch.",
		"Wyrmthalak answers to Nefarian upstairs. Everyone in here does.",
	},
	upperblackrock = {
		"Nefarian breeds dragons up here. The eggs are in the Rookery. Mind your feet.",
		"Rend rides Gyth into the arena. Kill the dragon first, he comes down with it.",
		"The Beast came out of the Molten Core and nobody could put it back.",
		"General Drakkisath holds the door to Blackwing Lair.",
	},
	blackmawhold = {
		"The Blackmaw have held this hold since before the War of the Ancients.",
		"Furbolgs are a gentle folk, until something gets into them. Something got in.",
		"The door is a bear head. You walk in through the teeth.",
		"The shamans keep a bone pit. Don't fall in, they will add you.",
	},
	diremaul_west = {
		"The Highborne here feed on a demon they keep chained. Immol'thar.",
		"Prince Tortheldrin killed half his own people to make the magic last.",
		"The ghosts in the halls are the half he killed.",
		"Five pylons hold the prison shut. Break them all.",
	},
	diremaul_north = {
		"The Gordok ogres took this wing. Whoever kills the king is king.",
		"Leave the guards alive and the ogres pay you tribute. I tested it.",
		"Mizzle the Crafty will crown you. He crowns everyone.",
		"There is an ogre suit, if you can stand the smell.",
	},
	scholomance = {
		"The Barov family traded their whole estate to Kel'Thuzad for this school.",
		"The Cult of the Damned teaches necromancy in the cellars. Class is in session.",
		"Rattlegore is made of what the students left behind.",
		"Darkmaster Gandling sends you to detention. It is a real room. With things in it.",
	},
	stratholme = {
		"Arthas put this city to the sword before the plague could take it. It took it anyway.",
		"The Crusade holds one side and the Scourge the other. Pick a door.",
		"Baron Rivendare rides a deathcharger. People wait years to see that horse.",
		"The fires have burned since the Culling. They don't go out.",
		"Mind the postboxes. Long story.",
	},
	shapersterrace = {
		"Titan work, up on the rim of Un'Goro. Khaz'goroth shaped life from here.",
		"The crater below is his workshop. The devilsaurs are the leftovers.",
		"There is a waygate up here. I have not found where it goes. Yet.",
		"The watcher still runs the experiments. You are one now.",
	},
	moltencore = {
		"The Dark Irons called up Ragnaros three hundred years ago. He blew the top off the mountain.",
		"The Firelord is not at full strength. Thank your gods.",
		"Douse the runes or Majordomo will not come out to play.",
		"Too soon! You have awakened me too soon! He says that. Every time.",
	},
	onyxia = {
		"Onyxia, daughter of Deathwing. She sat in Stormwind as Lady Prestor and nobody noticed.",
		"Whelps on the left side. Handle it.",
		"When she takes a deep breath, be somewhere else.",
		"Her head looks grand on the city gate.",
	},
	blackwinglair = {
		"Nefarian mixes the dragonflights up here. The chromatic ones are his pride.",
		"Vaelastrasz was a friend. What Nefarian did to him, he pays for.",
		"Razorgore guards the eggs. Break them before he breaks you.",
		"The lord of Blackrock sits on a balcony and watches you bleed. Wave.",
	},
	zulgurub = {
		"The Gurubashi capital. The Atal'ai brought Hakkar back here, and this time it worked.",
		"Five priests feed the Blood God from five altars. Take them away first.",
		"The poisoned blood is a cure, of a kind. You will see.",
		"Mandokir counts every death. Don't give him a number.",
	},
	ruinsofahnqiraj = {
		"The night elves and the dragons shut the qiraji behind that wall a thousand years ago.",
		"General Rajaxx comes at you in waves. Seven of them, then himself.",
		"Ossirian the Unscarred is only unscarred near his crystals.",
		"Sand in everything. I am still finding it in my beard.",
	},
	templeofahnqiraj = {
		"C'Thun, an Old God, under the sand since the titans chained him.",
		"The Twin Emperors share one life. Keep them apart.",
		"Don't look into the eye. It looks back, and it has a beam.",
		"The qiraji were his army. The silithid are what he made them from.",
	},
	naxxramas = {
		"A necropolis the Scourge tore out of Azjol-Nerub and hung in the sky.",
		"Kel'Thuzad runs it for the Lich King. He has a cat. Don't touch the cat.",
		"Four wings: spiders, plague, soldiers and the things they stitched together.",
		"Patchwerk want to play. That is all he says.",
		"Heigan makes you dance. Learn the steps.",
	},
}

-- Whether a line of the way tells of a jump or a drop.
local function tellsOfJump(lines)
	for _, line in ipairs(lines or {}) do
		local lowered = line:lower()
		for _, word in ipairs(JUMP_WORDS) do
			if lowered:find(word, 1, true) then return true end
		end
	end
	return false
end

-- The lore lines of a dungeon, the lava line after them in a dungeon with lava; nil with no lore.
function FieldNotes.LoreLines(dungeonKey)
	local lore = FieldNotes.LORE[dungeonKey]
	if not (lore and LAVA_DUNGEONS[dungeonKey]) then return lore end
	local withLava = {}
	for index, line in ipairs(lore) do withLava[index] = line end
	withLava[#withLava + 1] = FieldNotes.LAVA
	return withLava
end

-- Options' Note slider: 1 the dungeon lore, then each general line, then the player's own.
function FieldNotes.ChoiceCount()
	return #FieldNotes.GENERAL + 2
end

-- What a stop of the Note slider is called.
function FieldNotes.ChoiceLabel(choice)
	if choice <= 1 then return "Dungeon lore" end
	local general = FieldNotes.GENERAL[choice - 1]
	return general and general.label or "Your own"
end

-- Brann's note for a step (from Guide.Describe: its number and its lines) of the dungeon dungeonKey,
-- as the settings say (fieldNote, fieldNoteChoice, fieldNoteText). Nil when the note is off, or
-- the player's own is picked and empty.
function FieldNotes.For(step, dungeonKey, settings)
	if settings.fieldNote == false then return nil end
	local choice = settings.fieldNoteChoice or 1
	if choice >= FieldNotes.ChoiceCount() then
		local own = settings.fieldNoteText
		return own ~= nil and own ~= "" and own or nil
	end
	if choice > 1 then return FieldNotes.GENERAL[choice - 1].text end
	-- the dungeon lore: a jump on the way first, then a line of the dungeon, in turn by the step
	if tellsOfJump(step.lines) then return FieldNotes.JUMP end
	local lore = FieldNotes.LoreLines(dungeonKey)
	if lore then return lore[(step.step - 1) % #lore + 1] end
	return FieldNotes.GENERAL[(step.step - 1) % #FieldNotes.GENERAL + 1].text
end
