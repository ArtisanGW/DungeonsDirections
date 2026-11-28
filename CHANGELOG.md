# Changelog

## 1.1.0

- Forever Dungeon Routes Companion is now Dungeons Directions: /ddir replaces /fdrc. Your settings come along; set its key bindings again.
- Works on its own: the routes of Forever Dungeon Routes (MIT, by Checkov23) come built in. Install Forever Dungeon Routes too for its maps and your own routes: then its route guides you, as before.
- The window is a page of quest parchment, in the art of the game; the icon is the map icon of the game.
- The way is drawn as a pencil sketch: smooth strokes with round corners.
- Options: the colors of the way, the start and where you are, and the boss icon: boss (default), dungeon, skull or cross.
- Options, You are here icon: the mark where you probably are is a dot (as before), a dot in your class color or a stick figure in your class color.
- Options, You are here icon: Adventurer, a small pixel-art adventurer in your class color, with the head of your race.
- Options, You are here icon: Running stick figure runs along the drawn way as you walk, facing the way it goes. It swings a sword while you fight, drinks while you drink or eat, and stands and breathes when you stop. Stick figure and Adventurer stand still.
- Options, You are here icon: Hero, a pixel-art hero that runs, fights and drinks as the running stick figure does. It is from Animated Pixel Adventurer by rvros (https://rvros.itch.io/animated-pixel-hero).
- Options, Text size: how large the texts of the window are, in points. The size the game uses by default; the title, the stop and the notes grow and shrink with it.
- Options, Boss icon size and You are here size: how large each icon is on the drawing, 12 to 48 pixels. The boss icon is 24 pixels and the You are here icon 32 by default.
- Options, Jiberish class icons (off by default): with the JiberishUI Icons addon, the You are here icon can be your class icon in six of its Fabled styles; the slider offers them only with the box on.
- Options, Preview: the window beside the options, at a boss with its fight tips, drawn as the options say; each change shows there at once.
- The step count, such as 1/4, sits right after the dungeon name, as large as it. The window has a gear button for its options, and works with a controller: the D-pad moves between its buttons, A presses, B closes, Select focuses it.
- Options: a Get the addon button for Forever Dungeon Routes and for JiberishUI Icons while they aren't installed, with the link to copy.
- The window draws the way to the next stop, seen from above: up is the way you face at the start of the step, a chevron marks you and an icon the boss.
- The window opens by itself when you enter a dungeon.
- /ddir reset goes back to the step after the last boss down.
- Guess where you are (Options, off by default): the drawing marks where you probably are on the step, from the yards you walk, and the line you are probably on shows in teal, and counts down its yards while the guess is close. A boss kill or a named room sets it right again; walking backwards counts as going back. In a fight the game hides your speed: the guess grows wider instead. The guess stays over a /reload, and the drawing and the list of turns fade the walked part, and the drawing zooms in on the rest of the way.
- When the guess is off, set it yourself: Turn back and Next turn move it to the previous or next line of the way (both also have key bindings), a click on the drawing puts it there, and a boss fight at the stop puts it at the stop.
- At a boss, the window shows what to do in its fight in place of the turns: the boss note from the route, its first point larger. It shows when the fight starts, or with Guess where you are on once you may be within 35 yards, and stays until the boss dies. Caveman boss tips (Options, off by default) cut it to a few short words, in English: "Tank away from lava / Uppercut knocks back".
- Inside dungeons the game hides where you stand, so the drawing doesn't move with you and no line can be drawn on the floor.

## 1.0.0

- A small window with the way to the next stop of a dungeon route: left or right, yards and the rooms on the way, at the start and after each boss.
- Turns closer together than 50 yards read as one general way, but never across a turn back or a jump, stairs or a drop named in the route notes; those are read where they are.
- It moves on to the next stop by itself when a boss dies. Previous and Next look at the other stops.
- Opens with the Forever Dungeon Routes map, and from a map icon in its window and small map.
- Also opens with /fdrc, a key binding (Next stop and Previous stop have bindings too) or the AddOns menu.
