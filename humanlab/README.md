# Human enemy lab

Three human enemies (raider, gunner, brute) that can be taken apart, in their own test room.
In the browser: https://greystone-dan.github.io/jan27gamejam/humans/ . On a PC: open this folder in Godot 4.8 and press F5.

## Using them in the game
Copy the `human/` folder (change `DIR` in `human.gd` to suit), then:

    var h := Human.make("raider")        # or "gunner", "brute"; make(who, true) is the lighter model
    add_child(h)
    h.bled.connect(func(at, dir, amount): ...)   # send to the blood effects
    h.play("Walk")                        # any Universal Animation Library clip, without "_Loop"
    h.hit(point, from_direction)          # blood soaks the spot
    h.sever(h.nearest_cut(point), push)   # or waist, neck, shoulder_L, elbow_R, thigh_L, knee_R ...
    h.burst_head(push)
    h.die(push)

Severed pieces are rigid bodies in the group `gore`; they only collide with layer 1. Free them when there are too many.
`blood.gd` is a stand-in for this room only.

## Rebuilding
`python3 tools/humans/make.py` (needs numpy and Pillow; fetches MakeHuman's CC0 data on first run).
Shapes, clothes and guns are in `tools/humans/cast.py`. Pictures: `tools/humans/stills.sh <folder> [--film]`.
Test every cut: `godot --path humanlab --fixed-fps 60 -- --test`.
