local _, addon = ...

-- Short tips per boss fight, in English, for the window at a boss (BossTips.lua): the boss's note
-- from Forever Dungeon Routes' route, cut to a few short lines, the most important first. Keyed by
-- the game's boss fight ID (the stop's encounters). Written from the notes of Forever Dungeon Routes
-- 1.3.16; a boss with no entry here (or another language) shows the route's note as it is.
addon.BossTipsData = {
	-- alcazprison
	[3410] = { "Kill 2 naga adds first", "Interrupt their Polymorph" }, -- Tidemistress Ca'zass
	[3403] = { "Clear cells around first", "He pulls all nearby mobs", "Key opens door to Katerina" }, -- Overseer Wrex
	[3418] = { "Leave chained prisoners alone" }, -- Katerina the Cleaner
	[3409] = { "Prisoner Zarla Ober becomes Blazeroar", "Red dragon" }, -- Blazeroar
	[3415] = { "Talk to Mason Connery first", "Else his quest is lost", "He stands in Blazeroar's hall" }, -- The Questioner

	-- blackfathom
	[2710] = { "Position varies" }, -- Lorgus Jett
	[2764] = { "Position varies" }, -- Lorgus Jett
	[2913] = { "Position varies" }, -- Lorgus Jett
	[2767] = { "Step out of poison clouds" }, -- Aku'mai
	[2891] = { "Step out of poison clouds" }, -- Aku'mai
	[2910] = { "Step out of poison clouds" }, -- Aku'mai

	-- blackmawhold
	[3315] = { "West end of Festering Grotto", "By the pond", "Grotto is a dead end" }, -- Withermaw
	[3322] = { "Kill 4 Legashi Ritualists first", "Shielded until they die", "Patrols by log walkway" }, -- Bonesnout the Unbroken
	[3323] = { "Big red hall underground", "Gate east of Bonesnout's Thicket", "Down past quest giver" }, -- Blackmaw Behemoth
	[3334] = { "Bottom, purple magic circle", "Round hole next to Behemoth's hall" }, -- Varrox Bleakhoof
	[3327] = { "Kill Devotees around him first", "Interrupt Chain Lightning", "Green glowing room" }, -- Elder Shaman Bloodmane
	[3336] = { "Talk to Elder Bramblesnap to start", "At big wooden hut" }, -- Unbound Spirit

	-- blackrockdepths
	[230] = { "Step onto middle grate", "2 waves, then random boss" }, -- Ring of Law
	[237] = { "Clear Manufactory first", "He calls remaining golems, technicians" }, -- Golem Lord Argelmach
	[241] = { "Buy 6 Dark Iron Ale Mugs first", "Mugs are for Rocknot", "Hitting him turns bar hostile", "Hitting any patron too" }, -- Plugger Spazzring
	[238] = { "Break 3 kegs to summon" }, -- Hurley Blackbreath
	[239] = { "Give Rocknot 6 Dark Iron Ale Mugs", "He blasts back door open", "Then Phalanx attacks", "Mugs come from Plugger" }, -- Phalanx
	[242] = { "Kill fire spirits before they arrive", "Each arrival makes him stronger" }, -- Ambassador Flamelash
	[243] = { "Talk to Doom'rel to start", "The 7 attack one by one" }, -- The Seven
	[244] = { "Fight out of flame jets", "Statues spew fire when pulled" }, -- Magmus
	[2790] = { "With Princess Moira" }, -- Emperor Dagran Thaurissan

	-- blackwinglair
	[610] = { "Control him with Orb of Domination", "Destroy all eggs", "Then he fights" }, -- Razorgore the Untamed
	[611] = { "Talk to him to start" }, -- Vaelastrasz the Corrupt
	[617] = { "Talk to him on throne to start", "Drakonid waves come first" }, -- Nefarian

	-- dalaran
	[3311] = { "Ritual circle, middle of sewers" }, -- Atrexis the Grave Knight
	[3298] = { "At Krasus' Landing on surface" }, -- Arcane Anomaly
	[3300] = { "Clear everything around first", "Every mob left alive joins", "Courtyard north of Violet Hold" }, -- Mana Devourer
	[3299] = { "Kill treants", "Talk to Magus Fansy Goodbringer", "South of barrier, lowers it" }, -- Fel Ancient
	[3301] = { "Kill 2 Mana Phantoms first", "Game name: Arcanic Enigma", "Path of Renewal, east of centre" }, -- Mana Elemental
	[3302] = { "Kill Angry Tomes first", "Magus Commerce Exchange, north-east" }, -- Unstable Sentinel
	[3303] = { "Talk to Archmage Modera", "She opens portal", "On Violet Citadel steps" }, -- Shade of the Archmage

	-- deadmines
	[2742] = { "Destroy Shredder", "Kill Sneed when he jumps out" }, -- Sneed's Shredder
	[2745] = { "Kill 2 stealthed Blackguards first", "He stuns whole group twice" }, -- Mr. Smite
	[2747] = { "Kill 2 Blackguards first", "Half health: calls 2 more" }, -- Edwin VanCleef

	-- diremaul_east
	[2792] = { "Talk to him at entrance", "Talk again each time he stops", "Fights at end of chase" }, -- Pusillin
	[345] = { "Together with Pimgib" }, -- Lethtendris
	[346] = { "Clear ramp and around him first", "Imps pour in during fight", "Leftover mobs join them" }, -- Alzzin the Wildshaper

	-- diremaul_north
	[366] = { "Pull back to cleared ground", "Fear sends players into packs", "At 50% 2 elite ogres join" }, -- Captain Kromcrush
	[367] = { "Kill him first", "Heals King Gordok" }, -- Cho'Rush the Observer
	[368] = { "Kill only him", "Then talk to Mizzle the Crafty", "Makes you king, brings tribute chest", "Then guards give buffs" }, -- King Gordok

	-- diremaul_west
	[350] = { "Kill patrolling Ancients first", "He calls them to help" }, -- Tendris Warpwood
	[349] = { "Shut down all 5 pylons", "Kill every elemental at each pylon", "Opens prison" }, -- Immol'thar

	-- drownedcity
	[3474] = { "West end of Sunken Hollow", "Up hill after entrance" }, -- Zul'Alai
	[3475] = { "2 Brinescale Priestesses heal him", "After: click Glowing Pearl", "Both pearls lower a barrier" }, -- Var'Taka
	[3476] = { "Break bubble around trapped player", "Before they drown", "After: click Glowing Pearl" }, -- Captain Dreadrise
	[3478] = { "Kill at least 3 add waves first", "He takes more damage per add killed", "Boss is Deathless Marrow" }, -- Deathless Guardians
	[3479] = { "Remove poison quickly", "Serpent poisons everyone and fears", "Tremor Totem helps", "First troll, then serpent" }, -- Min'loth the Serpent

	-- excavationsite
	[3480] = { "Pull to cleared, dry spot", "Patrols lake below entrance" }, -- Saltspine
	[3481] = { "Clear stealthed raptors in grass first", "Roar fears players into them", "Keep him out of water (reset)" }, -- Shadetooth
	[3482] = { "Knockback costs tank threat", "Damage dealers wait for tank", "Archival Panel on his right starts fight" }, -- Relic Guardian

	-- gnomeregan
	[2768] = { "Talk to Emi Shortfuse", "Hold off trogg waves", "Then Grubbis and Chomper come" }, -- Grubbis
	[2925] = { "Talk to Emi Shortfuse", "Hold off trogg waves", "Then Grubbis and Chomper come" }, -- Grubbis
	[2770] = { "Drops Workshop Key", "Then jump down into bay", "Platform in middle of Launch Bay" }, -- Electrocutioner 6000
	[2927] = { "Drops Workshop Key", "Then jump down into bay", "Platform in middle of Launch Bay" }, -- Electrocutioner 6000
	[2772] = { "Press red button on bomb machines", "Stops their walking bombs", "Assign 1 player to this", "He keeps switching machines on" }, -- Mekgineer Thermaplugg
	[2940] = { "Press red button on bomb machines", "Stops their walking bombs", "Assign 1 player to this", "He keeps switching machines on" }, -- Mekgineer Thermaplugg

	-- hallofthanes
	[3493] = { "Patrols around his tomb" }, -- Faldrim Anvilmar
	[3495] = { "Kill his summoner first", "Game name: Magmatus", "Dark Iron cave east of main hall" }, -- Infurnus
	[3494] = { "Pull back into cleared tunnel", "Tank him at a wall", "Knockback throws players into packs", "Patrols pillared hall" }, -- Plunder
	[3496] = { "Clear room first", "Fear sends players into mobs", "With 2 stone golems", "After: vault lever opens shortcut" }, -- Durgen Dirgehammer

	-- kroldok
	[3450] = { "Wanders east of entrance", "Sometimes at first fork" }, -- Slavecrusher Grox
	[3452] = { "Stand close together", "Charge hits farthest player", "His death opens large gate" }, -- Twilight Commander Zarmok
	[3449] = { "Interrupt casters' casts", "He mind-controls a player", "Damage them to half health to free" }, -- Nar'gurk
	[3451] = { "Kill 2 centurions first", "Spread out", "He leaps at 3 players", "Game name: Overlord Mugg" }, -- Overseer Mugg

	-- lowerblackrock
	[271] = { "Plant Roughshod Pike in skull pile", "Put Omokk's Head on it", "Ogre waves, then Urok" }, -- Urok Doomhowl
	[273] = { "Attacks after Halycon dies" }, -- Gizrul the Slavener
	[275] = { "Half health: calls 2 guards", "Control or off-tank them" }, -- Overlord Wyrmthalak

	-- maraudon
	[425] = { "Kill Celebras first", "He keeps summoning adds", "Clean up adds after" }, -- Celebras the Cursed
	[426] = { "Ignore rock adds", "Kill Landslide: adds die with him" }, -- Landslide

	-- moltencore
	[671] = { "Appears after other bosses die", "Except Lucifron", "Their runes must be doused" }, -- Majordomo Executus
	[672] = { "Talk to Majordomo to summon", "Go back west to path by Garr", "Enter lair" }, -- Ragnaros

	-- naxxramas
	[1119] = { "Opens after all 4 quarters", "Teleport from upper platform", "In entrance hall" }, -- Sapphiron

	-- onyxia
	[1084] = { "Everyone needs Drakefire Amulet", "In bags, to enter" }, -- Onyxia

	-- ragefire
	[2733] = { "Tank away from lava", "Uppercut knocks back" }, -- Taragaman the Hungerer

	-- razorfendowns
	[2780] = { "Ring gong 3 times", "2 spider waves, then Tuten'kash" }, -- Tuten'kash

	-- razorfenkraul
	[2773] = { "First passage left after entrance", "Over big root" }, -- Roogug
	[2775] = { "Kill adds around him first", "Interrupt Dominate Mind", "Or dispel controlled player" }, -- Death Speaker Jargba
	[2777] = { "Kill Death's Head Seer at seal", "Kill 2 Ward Guardians too", "Sealed until then" }, -- Agathelos the Raging

	-- ruinsofahnqiraj
	[719] = { "Talk to Lieutenant General Andorov", "7 waves come before Rajaxx" }, -- General Rajaxx
	[723] = { "Crystal about every 40 seconds", "No debuff: he hits extremely hard" }, -- Ossirian the Unscarred

	-- ruinsoflordaeron
	[3353] = { "Patrols King's Alley with broodlings", "Right after entrance" }, -- Witherfang
	[3355] = { "Tank with back to a wall", "Knockback throws you into packs", "Game name: The Baron", "South-east, Lordamere Overlook" }, -- The Butcher
	[3411] = { "Click fire in fireplace", "5 waves, then Viktor", "Burned-down house, Lordamere Overlook", "Can be done last" }, -- Viktor the Vile
	[3357] = { "Interrupt Life Drain", "Walk to red-eyed statue to start", "3 waves, then boss" }, -- The Abandoned
	[3412] = { "Patrols north-west", "From Market Street north, then west" }, -- Bjork
	[3354] = { "Step out of Flamestrike", "Way leads around fence", "Fenced part of Lordaeron Graveyard" }, -- Rath'mael

	-- scholomance
	[2811] = { "Down in Great Ossuary" }, -- Rattlegore
	[2801] = { "Teleports players into side rooms", "Kill adds there to get out", "Appears after 6 bosses die", "Those around Headmaster's Study" }, -- Darkmaster Gandling

	-- shadowfang
	[2748] = { "After: free prisoner in cell", "He opens way to courtyard" }, -- Rethilgore
	[2750] = { "Remove curse from tank at once", "Curse cuts healing taken by 75%" }, -- Baron Silverlaine
	[2755] = { "Crowd-control cursed player", "Do not kill them", "Curse turns player on group 10 s" }, -- Archmage Arugal

	-- shapersterrace
	[3498] = { "Clear packs along path first", "Fear scatters group", "Appears near door, patrols stone path" }, -- Titanosaur
	[3499] = { "Izha'Rel and Tor'Rel", "North-east of tar pits" }, -- Ravasaur Hunters
	[3507] = { "Stand at her sides", "Not behind her (tail lash)", "Not at cliff edge" }, -- Direhorn Matriarch
	[3500] = { "Interrupt lightning casts" }, -- Thunderhoof
	[3501] = { "Cure poison quickly", "Poison hits whole group" }, -- Venomridge
	[3502] = { "Fill all 4 Archival Panels", "Then appears at Titan Panel", "Island at Pillar of Assimilation", "Causeway in north" }, -- Nanaya

	-- sm_armory
	[448] = { "Whirlwind: leave melee range", "After death 20 Scarlet Trainees rush in" }, -- Herod

	-- sm_cathedral
	[450] = { "Clear chapel before pull", "Whitemane comes when Mograine dies", "Half health: sleep, Mograine raised", "Then kill Whitemane first" }, -- Scarlet Commander Mograine, High Inquisitor Whitemane

	-- sm_library
	[447] = { "Leave line of sight before Detonation", "He shields himself at half health", "Scarlet Key is here", "Key opens Armory and Cathedral" }, -- Arcanist Doan

	-- stockade
	[2756] = { "Spawns in 1 of 3 cells", "Other 2 are marked" }, -- Targorr the Dread
	[2759] = { "Clear cells around first", "Fear sends players into prisoners" }, -- Dextren Ward

	-- stratholme
	[473] = { "Rare in Classic", "Here or north end of Market Row" }, -- Hearthsinger Forresten
	[476] = { "Guards Medallion of Faith (quest)" }, -- Malor the Zealous
	[478] = { "Appears as Grand Crusader Dathrohan", "Turns into Balnazzar at 40% health" }, -- Balnazzar
	[479] = { "Damage possessed player", "Half health frees them" }, -- Baroness Anastari
	[482] = { "Service entrance: he flees here", "Fight at gate before Slaughter Square" }, -- Magistrate Barthilas
	[483] = { "Kill all Slaughter Square abominations", "Then he comes out", "After death: undead wave", "Then Black Guard Sentries attack" }, -- Ramstein the Gorger
	[484] = { "Kill skeletons at once", "He sacrifices them to heal", "In Slaughter House" }, -- Baron Rivendare

	-- sunkentemple
	[488] = { "Kill 6 trolls on upper gallery", "Then force field drops", "With Ogom the Wretched" }, -- Jammal'an the Prophet
	[3589] = { "Kill 6 trolls on upper gallery", "Then force field drops", "With Ogom the Wretched" }, -- Jammal'an the Prophet
	[486] = { "Fight away from middle hole (Wing Flap)", "Appears in pit after Jammal'an" }, -- Dreamscythe
	[3588] = { "Fight away from middle hole (Wing Flap)", "Appears in pit after Jammal'an" }, -- Dreamscythe
	[487] = { "Fight away from middle hole (Wing Flap)", "Appears in pit after Jammal'an" }, -- Weaver
	[3587] = { "Fight away from middle hole (Wing Flap)", "Appears in pit after Jammal'an" }, -- Weaver
	[493] = { "Clear remaining dragonkin first", "He calls them when pulled" }, -- Shade of Eranikus
	[2959] = { "Clear remaining dragonkin first", "He calls them when pulled" }, -- Shade of Eranikus
	[3584] = { "Clear remaining dragonkin first", "He calls them when pulled" }, -- Shade of Eranikus

	-- uldaman
	[548] = { "Baelog, Eric, Olaf fight together", "Friendly to Alliance", "Baelog's chest: Gni'kiv Medallion", "Medallion is for Ironaya" }, -- The Lost Dwarves
	[547] = { "Loot Shaft of Tsol", "Half of staff that summons Ironaya" }, -- Revelosh
	[549] = { "Shaft of Tsol + Gni'kiv Medallion", "Makes Staff of Prehistoria", "Use it in Map Chamber to summon", "From Revelosh and Baelog's chest" }, -- Ironaya
	[1887] = { "Kill each Obsidian Shard at once", "Shards split off during fight" }, -- Obsidian Sentinel
	[554] = { "Clear room first", "Use altar to wake him", "Kill stone adds he awakens" }, -- Archaedas

	-- upperblackrock
	[3062] = { "Use Blackrock Altar to start", "Kill Incarcerators", "Then Emberseer breaks free" }, -- Pyroguard Emberseer
	[3063] = { "Several waves in arena", "Then Rend arrives on Gyth" }, -- Warchief Rend Blackhand
	[3069] = { "Kill 2 Chromatic Elite Guards first", "1 player tanks or kites him away", "On Spire Throne" }, -- General Drakkisath

	-- wailingcaverns
	[585] = { "Interrupt Sleep and Healing Touch", "Same for every Fanglord", "Position varies" }, -- Lady Anacondra
	[587] = { "Patrols river" }, -- Kresh
	[592] = { "Kill 4 Fanglords first", "Escort Disciple of Naralex from entrance", "Protect him from waves", "Then Mutanus comes" }, -- Mutanus the Devourer

	-- zulfarrak
	[597] = { "Destroy his ward quickly", "Hostile when you come close", "Raises zombies from graves" }, -- Witch Doctor Zum'rah
	[598] = { "Last wave of stairs event", "Comes with Sezz'ziz", "Start at cages on pyramid top" }, -- Nekrum Gutchewer
	[599] = { "Interrupt his heals", "Heals Nekrum, fights with him" }, -- Shadowpriest Sezz'ziz
	[600] = { "Talk to Weegli before Bly", "Weegli blasts door open", "After stairs event", "With Ruuzlu" }, -- Chief Ukorz Sandscalp

	-- zulgurub
	[791] = { "Strike gong in her room to summon" }, -- High Priestess Arlokk
	[793] = { "Kill 5 high priests first", "Each alive gives him extra ability" }, -- Hakkar
}
