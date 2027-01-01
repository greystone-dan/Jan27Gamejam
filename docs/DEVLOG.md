# Dev log

Newest day first. A few short bullets a day: what changed, what was decided, what's next.

## Jan 1, 2027 (day 1 of 28)

- Researched Claude and Godot workflows: work in small playable steps, and check each one by reading the log and a screenshot, because Godot can report success after an error.
- Set up the Godot 4.8 project, folders and GitHub repository.
- Broke the jam rules down into a [checklist](JAM_RULES.md).
- Added a browser version that rebuilds when `main` changes.
- Decided: browser is how we test, work goes straight to `main`, and public assets and code are fine as long as we log them.
- Built a first gun-feel demo: twin-stick robot, carbine and scattergun, three enemy types, explosive barrels, dynamic lights and a live tuning panel (Tab). Art and sound are made in code.
- PC pass: darker mood, volumetric fog, waist-high cover for both sides, a gunner enemy that fights from cover, hotter sparks, rounded edges (Forward+ on PC).
- Right button now aims (laser, tighter spread, closer camera), left fires.
- Smarter cover: marker for where you will go, jump cover to cover, slide round corners, lean out, arrows for who can hit you. Gunners flank, lead shots and throw grenades if you stay down.
- Q and E lean (in or out of cover), blind fire over or round cover, C to crouch.
- Guns rebuilt with real parts, star muzzle flash, thin tracers, layered gunshot sounds; enemy fire is fast tracer rounds.
- Turned the demo into a sandbox: spawn any enemy, practice dummies that show damage, freeze, slow motion, cannot die, endless ammo; waves are now a switch.
- The Tab panel has about 80 sliders in groups (guns, recoil, movement, aim and lean, cover, enemies, look), four feel presets, three save slots and undo. Settings are kept between runs.
- Cover is now concrete, wood, glass or metal and breaks where it is hit: concrete crumbles, bullets go through wood and glass, metal throws ricochets. Explosions, enemy fire and charging brutes break it too, and gunners run when their cover goes.
- Researched other shooters and horror games for ideas worth borrowing.
- Looked into sound early: free CC0 packs and code-made sounds first, AI generators later. Browser builds can't use Godot's live audio effects, so effects get built into the files.
- Made a listening test of placeholder sounds, and a script that makes the code ones (`tools/sfx/`).
- Built a small drawing program for concept art, with freehand, vector curves and tracing (`tools/sketchpad/`).
- Shortlisted free packs and code for environments, effects and destruction. Nothing added to the game yet.
- Added Quaternius's free Universal Animation Library (46 animations, CC0).
- Drawing program: sketches now save themselves, with a My sketches list.
- The player now has an animated body (the library's mannequin): legs run where you go, the upper body follows the aim, both hands hold the gun. The old robot is a switch in the Spawn tab.
- Two flesh enemies from Daniel's sketch: a stump that drags itself along and lunges (replaces the crawler), and a rooted clump of tentacles that slams over cover and hauls you out if you hide. Limbs can be shot off.
- Rebuilt the room to get closer to DUST: Origins: worn metal plates, lit grates, tall walls, railings over a drop, hoses, steam, screens, and a few strong lights in real darkness. The camera is now turned and further back. Uses Quaternius's free sci-fi kit (CC0) under our own grime shader.
- After Daniel played it: the player's lamp and a few coloured pools now light the room, with near black elsewhere. Surfaces are plainer, sparks are thin streaks, blood no longer glows, and both flesh enemies are closer to the sketch.
- Daniel's big idea: the robot is on a cord. First version in the demo: a chain-like cord runs from a winch at the base to the backpack, catches on cover, slows you and pulls tight. When you die, the winch drags the wreck home along the same route and you go back out, with the room as you left it.
- Browser version: touch controls for phones (two sticks and buttons), no more striped floor shadows, and the web link now rebuilds whenever a new demo version is released.
- The cord is now a black power cable you work with: reel yourself in, lock it tight to trip enemies, shake it to knock them off. Some enemies chew it, which dims the lamp and hurts.
- You can throw a hooked line by flicking the mouse: winch across gaps, pull enemies in, drag a battery. Cable puzzle rooms (posts, battery, sockets, the gap), and each one cleared adds 3 m of cable.
- A launcher on the cable: fire the line, grab an enemy or a barrel, hold it as a shield, throw it. Pulleys wind out bridges and lift gates, in a fifth room. A gate can't close on your cable.
- Cable whip (V), Daniel's idea: a sword-length loop of cable, three-blow combo, or hold to whirl. It knocks shots back. Everything you throw or swing now comes off the same cable, so it uses up your slack.
- Simple graphics option (L): flat surfaces and plain light, no shadows, fog or glow, for slower computers and the browser.
- Robots only, at Daniel's request: the flesh enemies are gone. New rogue robots built out of each other: a scrapper that bolts loose limbs back on and adds armour, factory arms that slam over cover, a heavy loader, and a rebuilt gunner and drone. Limbs fly off as scrap, with sparks and oil.
- Rope club, brought over from the rope sandbox at Daniel's request and dressed up: the cable folded in half, lashed with steel clamps. V for a three-blow combo ending in a slam, hold for a bigger slam, or slam out of a jump.
- Jump on Space: over low cover, up onto it, and out of cover. The cable's weight and length hold it back.
- Cover, after a look at The Ascent, Vanquish and others: one button (C) slides you in, no more sticking, you run off the end or round the corner freely, aiming and reloading are better there, and tall pillars give corners to fight round.
- Bare graphics for phones and the browser: plain boxes and a grid floor, a few dozen draw calls instead of 1,700. L steps through full, simple and bare.
- You now play the hunched old robot Daniel picked: gun for a left arm, cable on the right, pack and winch on the back, in a full and a light version.
- Live cable, Daniel's idea: G sends power down it for a few seconds. It shocks robots that touch it, jumps between them and charges the club. Cleats in the floor hold a cable looped round them, and power circuits. Sixth cable room: Live wire.
- Camera closer and the cable thinner next to the robot.
- Cable thickness picked by Daniel (between 3 and 4 of 5 in the Rope Lab). The main cable, the length down the arm, the throw and the club are now all one thickness.
- CAMERA button (O on a keyboard): sliders for zoom, turn and height, and a button to save the view as your own default.
- The cable in the demo is now the physical one from the Rope Lab: it drags, slides round corners, hangs into gaps and pushes barrels. Thrown and fired lines use the same rope. The club is hand-animated, no physics, as Daniel asked.
- Club combos from the melee lab are in: whole-body chain, charged smash, ram, whirlwind, lunge and dive. The club is now plainly the same cable folded over, without bulky clamps.
- Polish: a faint edge light on your robot so you can find it in the dark, the camera keeps the robot well inside the picture when you aim, smoother club blows, softer red flash when hit, slimmer enemy shots, smooth thin club streak, clear way out of the base.
- Idea for later, from Daniel: cleared sectors become fast travel, riding the cable like a zip line.
- Next: see how the club, jump, cover and live cable play.
- Still to do: pick the game idea.
- Player robot moves with weight now: each foot stays where it lands, and he leans into starts, stops and turns. First plain steel armor panels on chest, gun shoulder, thighs and shins, and better worn metal.
- Livelier robot: a spine that bends, the gun carried low and brought up to fire, real recoil and reload moves. Shots now leave the barrel.
- Club: quick diagonal slashes you can mash, back and forth (slowed a little, with a shorter club), with the whole back and shoulders behind every blow. The uppercut and leaping smash moved to the held heavy blow.
- It all comes together: one yellow and black cable now runs from the new base winch, through a reel on the robot's back, over the pulleys of his right arm, out as a loop and into his head. The club is that loop held stiff.
- Slingshot throw: hold E, pull the mouse back, let go. The arm twists the loop into a spear and fires it, and it snaps open where it lands. It hooks rings, pulleys, batteries and enemies; hold E to wind in. The loop comes off his back reel, so it no longer costs walking distance.
- New controls so shooting, club and cable work together: left button shoots, F clubs, E works the cable, Q reels you back. The armored robot is a lighter model made for the game.
