# Summary

Never take the wrong turn again. Left or right, step by step, to the next boss at the start and after each kill, from Forever Dungeon Routes.

# Categories

- Map & Minimap
- Dungeons & Raids

# License

GNU General Public License version 3 (GPLv3)

# Description

When you enter a dungeon, a small window opens that tells you the way to the next stop of the route, as you would tell a friend:
- Ahead, 40 yd
- Right, 25 yd, into the Mast Room
- Down to Maximum Security

Turns closer together than 50 yards read as one general way, so the window stays short. A turn back, and a jump, stairs or a drop the route's notes name, are always read where they are.

When a boss dies, the window moves on to the next stop by itself, starting from where the boss stood. The first line after a boss also names the compass way, for when you turned around during the fight.

The window shows:
- The dungeon and the step, such as 3/8
- The next stop and the room you are in
- A drawing of the way in pencil, seen from above: up is the way you face at the start of the step. Its colors, the boss icon and the You are here icon (a dot, a dot in your class color, a stick figure in your class's color, a pixel-art adventurer with the head of your race, or your class's icon with the JiberishUI Icons addon) and the size of both icons are yours to pick in Options, with a preview beside them
- A running stick figure or a pixel-art hero as the You are here icon: it runs along the drawn way as you walk, swings a sword while you fight and drinks while you drink or eat
- The turns, with yards and the rooms you enter
- The stop's note from the route
- Text size in Options: the texts of the window as large as you like
- Previous, Next and Map buttons, and a gear for Options; a controller moves between them with the D-pad

**None of this would exist without [Forever Dungeon Routes](https://www.curseforge.com/wow/addons/forever-dungeon-routes) by Checkov23.** Its hand-made routes, rooms and boss notes for every dungeon are what Dungeon Directions reads, and they come built in (MIT licence), so it works on its own. But go install it: its full dungeon maps, routes you can edit and share, and bosses that tick themselves off are amazing, and with it installed you are guided along the route you picked there, built-in or your own, and the Map button opens its map.

Inside dungeons the game tells addons neither where you stand nor which way you face. So the directions and the drawing follow the route itself: at the start you face along the route, after a boss you face the way you came in. No line can be drawn on the floor, and the drawing doesn't move with you. If the step looks wrong, /ddir reset goes back to the step after the last boss down.

At a boss, the window shows what to do in its fight in place of the turns: the boss's note from the route, its first point larger. It shows when the fight starts, or with Guess where you are on once you may be within 35 yards, and stays until the boss dies. Caveman boss tips (Options, off by default) cut it to a few short words, in English: "Tank away from lava / Uppercut knocks back".

Guess where you are (Options > AddOns, off by default) counts the yards you walk as if along the route. The drawing then marks where you probably are, and the line you are probably on shows in teal and, while the guess is close, counts down its yards. Walking backwards (Move Backward, or the controller stick pulled back) counts as going back. In a fight the game hides your speed, so the guess grows wider instead. Turning around and jumps down make the guess wider, and the game tells addons nothing about the way you face inside dungeons; a boss kill or a named room sets it right again. Dungeons with many named rooms, such as Scholomance or the Sunken Temple, keep it closest. The walked part of the drawing and of the list of turns fades and the drawing zooms in on the rest of the way, and the guess stays where it was over a /reload. When it is off, set it yourself: Turn back and Next turn (buttons, or key bindings for the controller) move it to the previous or next line of the way, a click on the drawing puts it there, and a boss fight at the stop puts it at the stop.

Credits: the routes are from Forever Dungeon Routes by Checkov23 (MIT), and the hero is from Animated Pixel Adventurer by rvros (https://rvros.itch.io/animated-pixel-hero).

[![Support me on Ko-fi](https://images.weserv.nl/?url=storage.ko-fi.com/cdn/kofi5.png&h=36)](https://ko-fi.com/artisangw)

Ways to open it:
- On entering a dungeon by itself, and with the Forever Dungeon Routes map
- The map icon in the Forever Dungeon Routes window and small map
- /ddir, or the AddOns menu
- Key bindings, under AddOns: Show directions, Next stop, Previous stop
