# Dev log

Newest day first. A few short bullets a day: what changed, what was decided, what's next.
- Faster video drafts: `tools/film.sh` records at 720p without anti-aliasing, about 3 times less time per frame than a 1080p final (`--final`).

## Jan 2, 2027 (day 2 of 28)

- Cable room, fighting: the loop folds double in his right fist into a heavy club on the cable's own physics (left click), a held swing fires cable out to about 3 m in mid sweep, and the rope gun (right click) shoots the fold with a tip on it: ram, magnet or explosive charge. Practice robots to hit. He keeps facing the one he hit, the club sags after a blow, and a snagged cable slips free instead of stretching.
- Cable room, controls and feel: everything is on the mouse and aims like a slingshot. Press right, drag back, let go: he shoots or throws the other way, harder the farther it is pulled, with a drawn band, handles and a path on screen. With something caught, the same pull flings it, or sends him to a post. The wheel picks the loop or a tip. The grapple is gone (Daniel did not like it). The gun shoots harder and twists its two strands into one straight rope, and the throw has a proper wind-up and follow-through.
- Cable room, combat: the demo's club combos now run on the real cable (click strings, step-in blows, held, dragged and air blows, dash attacks). Targets: practice robots, one with armor plates, one on a rail, and two running enemies. Balls, gas bottles and concrete blocks to loop and fling. New keys: R tightens, T loosens, V sends current down the cable, Shift runs, Space dashes.
- Cable room, tripping: a tight cable takes the legs from a running enemy, and he trips too, over the cable, over things on the floor, or when he runs out of cable. His armor plates are back on and the back reel sits on his body again.
- Clipping loops to his body (`cliplab`, /clips/): three hooks on his belt and a ring on his chest. Throw, hook, then the left hand grabs the cable behind the hook and pulls more through the right arm, which it never leaves. Settled with Daniel over drawings. Not in the game yet.
- Clips are now filmed on the PC's graphics card, on a hidden desktop (tools/film/branch.ps1).
- Rope room (`riglab/`, /ropeonly/): a try-out with no guns. Hip carabiners join things on the cable and four clip-ons go on the loop. The demo is unchanged.
- Decided to stay on Godot and rebuild the rope as one real cable. New test room in `cablelab/` (web: /cable/): a C++ cable holds the robot, wraps posts, drags a crate and winches him over a drop. It replaces the demo rope only if it feels right.
- Calmed that cable after the first look ("too excited"): he turns smoothly, the base winch has a brake that gives, and the cable and crate are heavier.
- Cable room, round 2: he slows and leans under the cable's real pull, the loop drops over its target and cinches shut, the cable goes round his body, it runs at the screen's full speed, and the picked reel, creak, clank and step sounds are in.
- Cable room, round 3: a caught loop can be clipped to his chest (right click), up to three, and he can throw another while they hold. Each is its own section of the one cable. The cable now bends like a stiff real one, and winches and clips slip under too much load instead of trembling.
- Cable room: each clipped loop has its own spool. Hold 1, 2 or 3 to wind that one in, with Shift to let it out; the others keep their length and tension.
- Cable room, round 4: the robot without armour, and both hands on the cable. The ready loop hangs between his right fist and left hand, both hold a catch, and the clips on his chest are real parts with the cable running through them to his head.
- Cable room, round 5: the hooks moved from his chest to his belt, and the chest keeps only the ring the cable passes on its way to his head. Both strands of a loop now share the load, and he strains against a tight cable instead of shaking.
- Cable room, round 6: after a hook shuts, his left hand lets go, takes the cable behind the hook and pulls a new loop out through the right arm. A throw asked for too early goes as soon as it is ready. Cable pressing on his own body now pushes back, which was what still made him shake between two posts.
- Cable room, round 7: all his cable now ends at a plug in his chest, with a lead of fixed length from there to his head. New club grip (G): the right fist takes both strands of the loop, and the left hand draws back holding the slack, like nunchucks. It is the base for the swings and the rope gun.
- Cable room: towed about between two hooked loops, he no longer whips round to face the way he is pulled. Two-post runs that shook: 0 of 144. The screen now shows the frame rate.
- Cable: the two strands of a folded loop can now twist round each other into one rope, on the physics. A twisted shot flies within 2 to 15 cm of a straight line over 7 m and stays still when it lands. It is for the rope gun's next round.
- Cable room: his arms now stop at walls and posts instead of reaching through them, and the cable keeps up with his fastest swings. In a test of swings right against a wall, the worst stretch went from 2.7 m to 0.8 m. A hook also lets cable run when something stronger yanks him away.
- Cable, the physics itself: a slack cable was pulling its ends together 5 to 10 times harder than its weight, and a tight one shook when pulled past its length. Both are fixed. Holding a robot on the magnet, the cable moves at 1 to 4 m/s where it was 13 to 19, and the twisted rope hangs still when it is slack.
- Added the picked factory stains, wall wear, vents and ambient loops (`assets/factory`, `scripts/dressing.gd`). Not placed in any level.
- Put free decals, effects, critters and ambient sounds for the factory on a page to pick from. None added yet.
- Hanging blocks are a puzzle sandbox piece now, and in the demo their floor ring turns green while a robot stands under one.
- Puzzle sandbox now runs on the latest demo (concrete rooms): one tap of E works a lever or crank, no G for cleats or contacts, floor hoses removed so only your cable looks like cable, bolder floor wiring.
- Gore, later that night: guts that spill and stretch between halves, holes blown through torsos, twitching bodies, and a much shorter stall when the club cuts.
- Gore, night pass: new blood (shaped splats, streaks, mist, wall runs, spreading pools) and flying meat and bone that sticks to walls and slides off.
- Human enemies, after feedback: looser ragdolls that stick to walls and slide down them, severed parts go limp too, and layered clothing (coats, scarves, pockets).
- Human enemies, second pass: masks and darker clothes; they slice along wherever the electric club passes; ragdolls, heavy hits that smear them on walls or tear them in half. All in `humanlab/` (`/humans/`), not in the game yet.

## Jan 1, 2027 (day 1 of 28)

- Made three human enemies (raider, gunner, brute), clothed and armed, that lose limbs, heads and halves, with blood that soaks in where they are hit. Test room in `humanlab/`, also at `/humans/` beside the browser build. Not in the game yet.
- Rope puzzle sandbox (`puzzlekit/`, browser at /puzzle/): the demo's robot, cable and throw in a room you build yourself, with ten kinds of switch, doors, bridges, a ferry, fences and cable-length meters, wired by colour. Three example puzzles.
- Wrote five dark background loop demos in the music tool (Basement Hum, Cable Drag, Rusted Music Box, Dead Network Choir, Something Follows). Daniel to pick by ear. Then five versions of Cable Drag with bass, drums and light glitches. Daniel picked Machine Walk; made five variations of it, then five heavier, glitchier takes on Corrupted, then baked much louder tape slips, stutters and distortion into those five. Daniel found that too much like effects laid on top, so redid them by glitching the parts themselves at their own volume. Daniel liked number 3 (Bad Signal); built it into a full song that escalates, with glitches on the beat.
- Built a music tool for the soundtrack (`tools/composer`): step sequencer, piano roll, song timeline, mixer and effects, sheet music, recorded orchestra and drums, synths, and loop and stem export. It is at https://claude.ai/artifact/Jdrdj7ef9Wq1o1nTPALmLX, where Claude can see and edit the song, and at `/composer/` beside the browser build.
- Added `tools/check.sh` (catches errors Godot reports as success) and `tools/shot.sh` (plays with scripted input and saves screenshots).
- Researched Claude and Godot workflows: work in small playable steps, and check each one by reading the log and a screenshot, because Godot can report success after an error.
- Set up the Godot 4.8 project, folders and GitHub repository.
- Broke the jam rules down into a [checklist](JAM_RULES.md).
- Added a browser version that rebuilds when `main` changes.
- Decided: browser is how we test, work goes straight to `main`, and public assets and code are fine as long as we log them.
- Researched other shooters and horror games for ideas worth borrowing.
- Looked into sound early: free CC0 packs and code-made sounds first, AI generators later. Browser builds can't use Godot's live audio effects, so effects get built into the files.
- Made a listening test of placeholder sounds, and a script that makes the code ones (`tools/sfx/`).
- Built a small drawing program for concept art, with freehand, vector curves and tracing (`tools/sketchpad/`).
- Shortlisted free packs and code for environments, effects and destruction. Nothing added to the game yet.
- Added Quaternius's free Universal Animation Library (46 animations, CC0). Not used in the game yet.
- Drawing program: sketches now save themselves, with a My sketches list.
- Added menu, upgrade console and decal code candidates to the shortlist.
- Drawing program: added a Concept art shelf for reference pictures (kept out of the repo).
- Drawing program: works on phones now, with pinch zoom, two-finger drag and its own phone layout.
- Rope sandbox (`sandbox/`, its own Godot project): a plain room for trying the cable, hook, lasso, blade loop, pulley door and drag puzzles. Published at `/sandbox/` beside the web game.
- Rope sandbox: throws now run on a real point-by-point rope, with six throw styles, a lasso loop, four rope weights, and a folded-cable club.
- Rope sandbox: slingshot aim to try. Right-drag back and release; a cone and target show where it goes and stop at the slack limit.
- Rope sandbox: the slingshot now throws a two-strand loop with a half-circle target, and it lands where aimed.
- Next: pick the game idea.
- Rope lab (`ropelab/`, browser at /ropelab/): Daniel chose to simulate the whole cable physically. One chain from the winch that stretches about 1-3% in tests, catches on posts and walls, shoves barrels, with a weighted end to swing and throw. Plain placeholders and touch controls for phones.
- Rope lab: the folded-cable baton (F, or FOLD on a phone) comes out of the same cable, at the same thickness. Its attack is an animated three-hit combo; the cable and throw stay physical. Daniel picked a thickness between 3 and 4 (about 9.5 cm).
- Size check: the browser demo is about 55 MB, far under the jam limit.
- Melee lab (`meleelab/`, browser at /melee/): animated club combos that use the whole body (stance, hips, steps, leaps, spins). Four-hit light chain, charged heavy, ram, whirlwind, lunge and dive slam. To be moved into the demo.
- Basic four-hit chain reworked for flow: one smooth curve through each swing, hips lead and the club trails, speed carries from one hit into the next, and the robot holds its guard after.
- Rope arm: drew three pulley concepts (slack and pulled tight) and a first test model at the real cable thickness, built by script (`tools/rope_arm/`).
- Rope arm lab (`armlab/`, browser at /ropearm/): the whole mechanism animated with labels. Daniel's call: the cable ends plugged into his head, so there is no free end and everything he does with it is one loop, larger or smaller. It runs base, two-coil back winch, sprung back pulley, elbow wheel, forearm feed rollers, fist, loop, back through the fist, up the inner arm and into the head. The loop is thrown over posts, pulled tight, hauled, or held stiff as the club, and its length comes off how far he can walk.
- Rope arm: the two-coil winch could not really share cable, so the back now has one powered drum with three gripping wraps. Turning it takes cable in from the base and gives the same length to the arm, or the reverse; the spare sits on the base reel. Cable is thinner (0.036 m radius) with yellow and black stripes for now.
- Rope arm, two calls from Daniel: the back winch now stores the loop's cable, so taking the loop in fills the reel and never moves the cable behind him (the base cable is clamped and enters through the hollow axle). That makes two lengths: base to back sets how far he can go, back reel and loop set how far he can throw.
- Rope arm: added the base winch (motor, brake, grooved drum, guide that lays the cable) and the slingshot throw: drag back, further throws further, let go. Same plain circle as the rope sandbox.
- Rope arm: game-weight models (arm and back reel 19k triangles, base winch 9.6k) for the combined PC build, and the scripts now drop into any project folder.
- Rope arm: the throw is now a mechanical shot. Charging twists the loop into a tight spear while the back reel lets cable out; letting go clamps the rollers and fires it straight at 18 to 30 m/s with recoil, and it snaps open where it lands.
- Rope arm lab: mouse buttons match the demo (wheel button throws, left clubs; right looks round, since the lab has no gun).
- Rope throw rebuilt for the PC demo: the loop now flies as a real object that walls, glass and robots stop, and the winch pulls on both ends, so weight decides who moves. Posts could never be caught before. Nothing in clear view was missed in about 450 scripted throws (battery and post misses gone) and random button mashing.
- Rope throw, second pass after Daniel found it a little fast: slower flight and winding, twice the mouse distance for a full pull, and a marker that settles on what you point near. The camera leans toward the target. Sliders for all of it are in the Tab panel under Cable.
- Rope throw, third pass: it still didn't feel right, so there are three feels to switch between with Y. Heavy swings his whole body into it and the loop arcs over, opens, drops on and cracks tight. Snap is quick and winds in by itself. Heavy auto is Heavy that winds in by itself. The throw is now on E: hold, point, let go. While you hold it, arrows on the floor, the loop's arc and a landing ring show where it will go.
- Rope throw, fourth pass, for weight: the loop falls in a real arc with a whip wave rolling down the cable, drops over the target, is drawn shut and cracks tight. He braces, and only then does the winch start, slowly.
- HIT is now a quick mashable four (swat, backswat, gun jab, chop) that loops; the uppercut and leaping smash moved to HEAVY. The gun arm and torso swing much more in every attack. Lab uses the demo's current robot body.
- HIT reworked to quick sword-style cuts on the 45, back and forth, with a stiffer club and no gun hit.
- Club hits use the new five-piece spine and push the body further: arch and stretch to wind up, a deeper, rounded drop on the hit, shoulders thrown back and driven through.
- Basic cuts slowed by about a quarter and the club shortened by a fifth (1.8 to 1.44 m), from Daniel's notes.
- YouTube publishing: `tools/youtube/` previews and uploads a video from a small post file, only after Daniel's yes. Tested against a stand-in for Google; the channel is not connected yet.
- Filmed the rope arm on its own in the lab (`armlab/reel.gd`): the cord's route, gears, rollers, base winch, the loop folding into the melee weapon, the three swings and the new throw. Every clip sits still for a second before and after its move.
- The lab now has the latest swings (`combo.gd`) and, for filming, the demo's weightier throw (`throw_arm.gd`).
- Daniel's notes on the rope arm film: the throw is now overhand (loop back over the shoulder, over the top, wave down the cable), and the melee club is heavy cable that sags and lags instead of a rigid stick. Same change handed to the demo.
- Impact lab (`fxlab/`, its own Godot project, Forward+): bullets against robots and metal, built from scratch. Wounds stay on the metal (dents, holes, gouges, heat that cools), sparks bounce and split, armour and limbs tear off, marched fireballs, and the tape look flinches on big hits. No outside code or assets.
- Electric club (`armlab/volt.gd`): the swung loop is a live circuit, with neon stripes, pulses, arcs that climb between the strands and jump to metal and floor, sparks, a light trail and motion blur. Its own test page has about 50 sliders and six looks: `/ropearm/#volt`, or `godot --path armlab volt.tscn`.
