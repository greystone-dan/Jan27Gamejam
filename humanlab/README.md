# Human enemy lab

Three human enemies (raider, gunner, brute) that can be taken apart, in their own test room.
In the browser: https://greystone-dan.github.io/Jan27Gamejam/humans/ . On a PC: open this folder in Godot 4.8 and press F5.

## Using them in the game
Copy the `human/` folder (change `DIR` in `human.gd` to suit), then:

    var h := Human.make("raider")        # or "gunner", "brute"; make(who, true) is the lighter model
    add_child(h)
    h.bled.connect(func(at, dir, amount): ...)        # send to the blood effects
    h.splattered.connect(func(at, normal, speed): ...)  # a body or piece hit the floor or a wall
    h.play("Walk")                        # any Universal Animation Library clip, without "_Loop"

    # the electric club: every physics frame of a swing, give it the blade's points (world space)
    h.sweep(points_last_frame, points_now)   # cuts where the blade really passed
    h.slice(point, normal, push, true)       # or one clean cut along any plane (true = burnt edge)

    # heavy hits from the robot: 1 thrown as a ragdoll, 2 also loses the head or a limb, 3 torn in half
    h.impact(point, velocity, 2)
    h.ragdoll(velocity)                   # just drop or throw the body

    h.hit(point, from_direction)          # a shot: blood soaks the spot
    h.sever(h.nearest_cut(point), push)   # waist, neck, shoulder_L, elbow_R, thigh_L, knee_R ...
    h.burst_head(push)
    h.blow_out(point)                     # a ragged hole through the torso, ribs showing
    h.burst.connect(func(at, dir, count, speed): ...)  # send to blood.chunks

Walls and floor must be on collision layer 1. Ragdolls are our own (`ragdoll.gd`): thrown at a wall,
a body sticks, flattens and slides down. Severed parts are limp bodies of their own (group `gore`);
free them when there are too many. Guts (`guts.gd`) also join `gore`. `blood.gd` is the blood and flying meat;
its splat shapes come from `tools/humans/blood_atlas.py`.
`volt.gd` and `shaders/volt_*` are a copy of our own club electricity from `armlab/`, used here to show the cuts.
A cut takes 30 to 100 ms in the test container (the raw ends are built a frame after it); speed on a real PC
has not been measured.

## Rebuilding
`python3 tools/humans/make.py` (needs numpy and Pillow; fetches MakeHuman's CC0 data on first run).
Shapes, clothes and guns are in `tools/humans/cast.py`. Pictures: `tools/humans/stills.sh <folder> [--film]`.
Test every cut: `godot --path humanlab --fixed-fps 60 -- --test`.
