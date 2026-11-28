# Changelog

## 1.0.0

- A small window with the way to the next stop of a dungeon route: left or right, yards and the rooms on the way, at the start and after each boss. It opens by itself when you enter a dungeon.
- Turns closer together than 50 yards read as one general way, but never across a turn back or a jump, stairs or a drop named in the route notes; those are read where they are.
- It moves on to the next stop by itself when a boss dies. Previous and Next look at the other stops; /ddir reset goes back to the step after the last boss down.
- Works on its own: the routes of Forever Dungeon Routes (MIT, by Checkov23) come built in. Install Forever Dungeon Routes too for its maps and your own routes: then its route guides you, and its map and small map get an icon that opens the window.
- Opens with /ddir, a key binding (Next stop and Previous stop have bindings too) or the AddOns menu.
- The window looks like the windows of the game: a dark frame with a round portrait and gold titles, on the background of the Collections window, with a case for each part: the stop, the drawing on a sheet of parchment, the turns or boss tips, and the buttons. The step count, such as 1/4, sits in the title bar after the dungeon name. A gear button opens the options, and the window works with a controller: the D-pad moves between its buttons, A presses, B closes, Select focuses it.
- A dungeon list on the side of the window, opened by the arrow in its title bar: every dungeon with a route, by level; its My level box leaves only those of your level. Pick one to read its route and its bosses ahead, in a dungeon or not. /ddir and the AddOns menu now open the window outside dungeons too, on the dungeon picked last.
- The window draws the way to the next stop as a pencil sketch, seen from above: up is the way you face at the start of the step, a chevron marks you and an icon the boss.
- Guess where you are (Options, off by default): the drawing marks where you probably are on the step, from the yards you walk, and the line you are probably on shows in teal, and counts down its yards while the guess is close. A boss kill or a named room sets it right again; walking backwards counts as going back. In a fight the game hides your speed: the guess grows wider instead. The guess stays over a /reload, and the drawing and the list of turns fade the walked part, and the drawing zooms in on the rest of the way.
- When the guess is off, set it yourself: Previous turn and Next turn move it to the previous or next line of the way (both also have key bindings), a click on the drawing puts it there, and a boss fight at the stop puts it at the stop.
- At a boss, the window shows what to do in its fight in place of the turns: the boss note from the route, its first point larger. It shows when the fight starts, or with Guess where you are on once you may be within 35 yards, and stays until the boss dies. Caveman boss tips (Options, off by default) cut it to a few short words, in English: "Tank away from lava / Uppercut knocks back".
- Next boss: read what to do in the next boss fight on the way at any time, in place of the turns; Previous and Next stop then go boss by boss, to prepare the run at the entrance; Turns shows the turns again.
- Options: the colors of the way, the start and where you are; the boss icon (boss, dungeon, skull or cross) and its size; the text size.
- Options, Delver and its size, the mark where you are on the drawing: a dot, a dot in your class color, a stick figure in your class color, a running stick figure, or Hero, an animated pixel-art hero. The running ones run along the drawn way as you walk, swing a sword while you fight, drink while you drink or eat, and stand and breathe when you stop. Hero is from Animated Pixel Adventurer by rvros (https://rvros.itch.io/animated-pixel-hero).
- Options, Jiberish class icons (off by default): with the JiberishUI Icons addon, the Delver can be your class icon in six of its Fabled styles.
- Options, Preview: the window beside the options, at a boss with its fight tips, drawn as the options say; each change shows there at once.
- Options: a Get the addon button for Forever Dungeon Routes and for JiberishUI Icons while they aren't installed, with the link to copy.
- Inside dungeons the game hides where you stand, so the drawing doesn't move with you and no line can be drawn on the floor.
