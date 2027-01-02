# Dev log

Newest day first. A few short bullets a day: what changed, what was decided, what's next.
- Faster video drafts: `tools/film.sh` records at 720p without anti-aliasing, about 3 times less time per frame than a 1080p final (`--final`).

## Jan 2, 2027 (day 2 of 28)

- Robots fight back: warned attack strings for each type and build, blocking, hopping out of swings, a break-out when you keep hitting them, and up to three attacking at once (new Tab sliders).
- Enemy robots now come in mixed builds: interchangeable legs, torsos, heads, guns and arms, new crawler and one-wheel scrappers, tracked gunners and loaders, ring and four-rotor drones, and three paint schemes each.

## Jan 2, 2027 (day 2 of 28)

- Menus and HUD redone, since Daniel found them clunky: new start screen, level picker, settings, pause, controls page (keys or gamepad), sandbox panel with its pages down the side, and framed readouts in three new fonts. One shared style in `scripts/ui.gd`.
- Enemies find their way round cover now. Before, gunners often stood pushing against a corner, for up to 50 seconds.
- Puzzles need fewer steps: E works a lever, crank or cleat you stand beside, sockets plug in as you walk over them, and you can shove a loose battery.
- New blood, flying meat and guts on human enemies, with quicker cuts.
- Faster drawing: the fixed parts of the room and each whole piece of cover are joined into a few meshes, which halves the draw calls. The picture is the same.
- Levels 5 to 7 reviewed picture by picture: lamps on the switches, plug-in points on the way, clearer hints, Level 6 eased. The tape noise now stays off the hint line.
- Dying no longer leaves you facing a shut door with the wrong hint: doors you have been through stay open, and the hint goes back a step when it has to. Tested with a death at every step of all seven levels.
- Level 6, The crossing: a drawn-back bridge on a lever, and a ferry. Level 7, The long way round: a door that only opens for a long run of cable. The start screen now lists all seven in order.
- Level 5, Night shift: a spring door on a crank, a fence with an eye to shoot, and a lift that wants weight on its button.
- Waves start gentler, and every fourth wave is people (PC). Clearing a level shows your time, kills and times pulled back.
- Music: Bad Signal, cut into a quiet loop and a heavy one that comes up in a fight. Music slider in the pause menu.
- Human enemies are in the PC sandbox (Tab, Spawn): raider, trooper and brute. They use cover, shoot, charge, bleed, and come apart to the club, blasts and shots. Not in the browser build, to keep it small, and not in the levels yet.
- Cleaner start screen, a full controls page (with gamepad), and a pause menu: resume, restart, graphics, tape look, volume, back to the start.
- Moves are taught by a short hint the first time they would help. Wrecked robots drop repair cells when you are hurt.
- Slow graphics cards: reflections, sharpness, edge smoothing and shadows now step down one at a time until the game runs smoothly.
- Our own fire and smoke: one small simulated wind runs on the graphics card, and blasts, bullets and the shield all push it. No two explosions are alike, smoke flows round cover, and sparks ride the blast. All written from scratch. PC full graphics only; the browser keeps the simple effects.
- New to fight with: grenades (V, hold for plasma), a plasma coil shield on block that sends well-timed shots back, ricochets off armor, and bullet holes that glow and cool.
- Explosion lab on the start screen: a blast that repeats while you move the sliders, with six ready-made looks.
- Melee is now a proper fight: X locks on (the wheel changes target), he steps in to strike whoever you picked, and only two robots attack at a time while the rest circle. Two strings, moving cuts, air hits, parry and dodge answers, stun with three finishers, bodies that bowl others over, a guard that can break, and an overload blast for when you are surrounded.
- New robot hero, picked by Daniel: a faceted helmet with one huge eye, and big uneven armor plates (heavy left side, bare right side with one big shin guard). Same skeleton, so every move still works.
- Lighter robot hero that looks the same: 68k triangles instead of 163k, and 21k in simple graphics. A whole frame of the arena drops from 289k to 167k triangles.
- Enemy robots now come in mixed builds: interchangeable legs, torsos, heads, guns and arms, new crawler and one-wheel scrappers, tracked gunners and loaders, ring and four-rotor drones, and three paint schemes each.
- Level 4: once the lift is up, the winch lets out more cable, so a cable wound round the cover in the fight can't strand you.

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
- Rope throw rebuilt: the loop flies as a real object that walls, glass and robots stop, weight decides what moves, posts and batteries can be caught, flings help you aim, and the loop slips off if you keep walking away.
- Throw made slower and easier to aim: more room to drag, a dashed line to the target, a marker that settles on what is near, and sliders for speed and aim help.
- First one-minute showcase video, filmed in the game.
- Next: Daniel plays the four levels; tune difficulty and controls from that.
- Still to do: pick the game idea.
- Player robot moves with weight now: each foot stays where it lands, and he leans into starts, stops and turns. First plain steel armor panels on chest, gun shoulder, thighs and shins, and better worn metal.
- Livelier robot: a spine that bends, the gun carried low and brought up to fire, real recoil and reload moves. Shots now leave the barrel.
- Club: quick diagonal slashes you can mash, back and forth (slowed a little, with a shorter club), with the whole back and shoulders behind every blow. The uppercut and leaping smash moved to the held heavy blow.
- It all comes together: one yellow and black cable now runs from the new base winch, through a reel on the robot's back, over the pulleys of his right arm, out as a loop and into his head. The club is that loop held stiff.
- Slingshot throw: hold E, pull the mouse back, let go. The arm twists the loop into a spear and fires it, and it snaps open where it lands. It hooks rings, pulleys, batteries and enemies; hold E to wind in. The loop comes off his back reel, so it no longer costs walking distance.
- New controls so shooting, club and cable work together: at Daniel's call the right button aims and shoots, the left button clubs, and the wheel button throws the cable (press, drag, let go). Q reels you back. The armored robot is a lighter model made for the game.
- Four first levels after the sandbox, picked from the start screen: Wake up (moving, shooting, clubbing, a battery to drag), The drop (flying over gaps on the loop, a short cable and a socket), Lights out (bring the power back through your own cable, then a loader) and Hold the lift (three waves). Each teaches one step at a time, has its own light, and shows where to go next.
- VHS look, to try (P steps through Home tape, Liminal, Night camcorder, Worn-out copy, Off). Our own shader, made after Daniel shared a paid old-camera pack that has no stated license and needs Forward+.
- Controls again: the wheel button is out, because pressing it is awkward. Hold E, point with the mouse, let go, and the loop goes there; you can shoot while you aim it. G powers the cable. Dragging back is still there as a switch in the Tab panel.
- Three throw feels to compare with Y: Heavy, Snap and Heavy auto.
- Aiming a throw now shows where it goes: arrows along the floor, the arc of the loop, the landing ring, and a word for what winding in will do.
- The throw has weight now: the loop flies in a real arc with a whip wave rolling down the cable, drops over the target, is drawn shut, he braces, and only then does the winch pull.
- Melee, from Daniel's "super rushed" note: mashing is now three readable cuts (wind up, snap, follow through) at about half the speed, ending in a bigger felling cut. Hits stop longer and rock the enemy over.
- A club swing no longer carries him off the edge of a drop.
- The throw is overhand now, and the club sags like the heavy cable it is, straightening only in a fast swing.
- Melee system, at Daniel's ask: hold and drag for four directional heavies, hold still for a thrust, F to block and parry, dodge animations on Shift with a counter, and a pause branches the click string.
- Robots that cross the cable trip over it: they pitch onto their faces, lie there a second or so, then get up. A loose cable works too; a tight or live one also hurts them.
- The cable sits properly on the map: it drapes over cover he jumps, bends round poles and pulley stands, lies on plates and sockets, and no longer cuts through crates.
- New walk, at Daniel's ask: he strides from the hips on near-straight legs instead of shuffling in a crouch. Longer, fewer steps, heel to toe, arms swinging against the legs. His model has a new working joint above each ankle (`HockR`, `HockL`).
- The club is electrified: current runs round the loop with neon glow, sparks, arcs and motion blur. Four Tab panel pages of sliders and six ready-made looks to play with. Looks only, no extra damage.
- Enemy robots remade: all five (gunner, scrapper, loader, drone, assembler) have new models built by script (`tools/enemies/`) and new movement: heads track you, the gunner raises its rifle and kicks, the loader draws its ram back and punches, the scrapper's sting arm strikes, tripped robots thrash, and dead ones come apart into their pieces. A red edge light keeps them readable in the dark.
