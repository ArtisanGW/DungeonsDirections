# Changelog

## 1.1.2

- With a controller, entering a dungeon opens the window without taking the controller: your next button press goes to the game, not the window. Select still gives the window the focus.

## 1.1.1

- With a controller, the key bar under the window now goes away when the window loses the focus.

## 1.1.0

- Guess where you are, now also on the map of Forever Dungeon Routes: your dot there sits where the guess is along the route and moves as you walk, also in dungeons where the game names no room. It is faint while the guess is wide. Where the game or that map's own "My position in dungeons" (Forever Dungeon Routes 1.4) knows where you really are, that one shows. Options, Guess where you are, On the route map (on by default) switches it off. The idea comes from the addon Player Marker for Forever Dungeon Routes (https://www.curseforge.com/wow/addons/player-marker-for-forever-dungeon-routes), which puts that dot in the room the game names; thanks.
- Maraudon and Stratholme have two entrances, each with its own route, and the game doesn't say which door you took. Now the first room the game names tells it (Foulspore Cavern: the orange side, The Wicked Grotto: the purple side; King's Square: the living side, Elders' Square: the undead side): the directions switch to that door's route, and the guess where you are starts in that room. Only before the first boss is down and on the standard routes; a route of your own in Forever Dungeon Routes stays. The first page of both dungeons says which door the directions start at. Player Marker for Forever Dungeon Routes names this problem too.

## 1.0.1

- Guess where you are is on by default.

## 1.0.0

- A small window with the way to the next stop of a dungeon route: left or right, yards and the rooms on the way, at the start and after each boss. It opens by itself when you enter a dungeon.
- Turns closer together than 50 yards read as one general way, but never across a turn back or a jump, stairs or a drop named in the route notes; those are read where they are.
- It moves on to the next stop by itself when a boss dies. The Previous stop and Next stop key bindings look at the other stops; /ddir reset goes back to the step after the last boss down.
- Works on its own: the routes of Forever Dungeon Routes (MIT, by Checkov23) come built in. Install Forever Dungeon Routes too for its maps and your own routes: then its route guides you, and its map and small map get an icon that opens the window.
- Opens with /ddir, a key binding (Next stop and Previous stop have bindings too) or the AddOns menu.
- The window is built as the Toy Box of the game: the dungeon in its title bar, the step count (Step 1/4) in a strip under it with the dungeon list arrow and the gear, a page of quest parchment on a blue background, and the buttons in a band under it. The gear opens the options, and the window works with a controller: the D-pad moves between its buttons, A presses, B closes, Select focuses it.
- A note from Brann Bronzebeard under the turns, signed With love, Brann: a line of lore about the dungeon, or a warning before a jump. Options: turn it off, pick one of his lines for every step, or write your own with Write your note.
- The boss tips are larger, 16 pixels, in the same font as the note from Brann, which you pick in Options (Font: Friz Quadrata, Morpheus, Arial Narrow or Skurri). With Caveman boss tips on, they read as a list.
- Prev. boss and Next boss show the walk to that boss on the drawing, with its name on top of the page. They carry the page arrows: one pair of buttons at the bottom.
- Here, between them: on a boss read ahead, that boss becomes the one you walk to; on the turns, the guess starts the step again from where you stand.
- After a death, coming back in: the way to the next boss reads from the entrance (run back).
- The page keeps one height for the whole dungeon, that of its longest page, so it no longer jumps from step to step. A boss with no tips leaves the page blank under the drawing.
- Each finished run is saved, timed by the realm clock, and sealed so an edited time is left out. The clock tooltip shows your best time for the dungeon.
- The time in the run goes on while you are dead and running back. Logging out inside counts as leaving: back after 30 minutes, a new run.
- A clock in the round portrait of the window, the globe of the game clock: the time of day, as your game clock is set. Right-click it, or press Y on it with a controller, for the time in this run, counted from when you entered the dungeon; it stops when the last boss dies.
- A dungeon list on the side of the window, opened by the arrow in its title bar: every dungeon with a route, by level; its My level box leaves only those of your level. Pick one to read its route and its bosses ahead, in a dungeon or not. The window still closes by itself when you leave a dungeon; /ddir and the AddOns menu open it outside dungeons too, on the dungeon picked last.
- The window draws the way to the next stop as a pencil sketch, seen from above: up is the way you face at the start of the step, a chevron marks you and an icon the boss.
- Guess where you are (Options, off by default): the drawing marks where you probably are on the step, from the yards you walk, and the line you are probably on shows in teal, and counts down its yards while the guess is close. A boss kill or a named room sets it right again; walking backwards counts as going back. In a fight the game hides your speed: the guess grows wider instead. The guess stays over a /reload, and the drawing and the list of turns fade the walked part, and the drawing zooms in on the rest of the way.
- When the guess is off, set it yourself: a click on the drawing puts it there, and a boss fight at the stop puts it at the stop.
- At a boss, the window shows what to do in its fight in place of the turns: the boss note from the route, its first point larger. It shows when the fight starts, or with Guess where you are on once you may be within 35 yards, and stays until the boss dies. Caveman boss tips (Options, off by default) cut it to a few short words, in English: "Tank away from lava / Uppercut knocks back".
- Prev. boss and Next boss: read what to do in the boss fights of the route at any time, in place of the turns. Next boss shows the next boss not down, then the one after; Prev. boss goes back, and from the first boss back to the turns. Both have key bindings.
- Options: the colors of the way, the start and where you are; the boss icon (boss, dungeon, skull or cross) and its size; the text size.
- Options, Delver and its size, the mark where you are on the drawing: a dot, a dot in your class color, a stick figure in your class color, a running stick figure, or Hero, an animated pixel-art hero. The running ones run along the drawn way as you walk, swing a sword while you fight, drink while you drink or eat, and stand and breathe when you stop. Hero is from Animated Pixel Adventurer by rvros (https://rvros.itch.io/animated-pixel-hero).
- Options, Jiberish class icons (off by default): with the JiberishUI Icons addon, the Delver can be your class icon in six of its Fabled styles.
- Options, Preview: the window beside the options while they are open, at a boss with its fight tips, drawn as the options say; each change shows there at once.
- Options: a Get the addon button for Forever Dungeon Routes and for JiberishUI Icons while they aren't installed, with the link to copy.
- Compact (Options, off by default): the page alone on its parchment, with the stop, the clock and the gear on one line over the drawing and the turns; the window fits just that. Turns, under it, leaves only the drawing. The bottom buttons hide, their key bindings still work.
- Inside dungeons the game hides where you stand, so the drawing doesn't move with you and no line can be drawn on the floor.
