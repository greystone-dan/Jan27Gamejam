extends SceneTree
# The gear by itself on a plain stage: -- out=/folder
#   xvfb-run godot --path cablelab --resolution 1500x900 -s tests/gear_look.gd -- out=/tmp
const Gear := preload("res://gear.gd")
var out := "/tmp"
var cam := Camera3D.new()
var stage := Node3D.new()
func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
	_go.call_deferred()
func lit() -> void:
	var w := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.10, 0.11, 0.13)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.5, 0.56, 0.66); e.ambient_light_energy = 0.9
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	w.environment = e; root.add_child(w)
	for l in [[Vector3(-0.9, -0.7, -0.5), 2.0, Color(1, 0.94, 0.85)], [Vector3(0.9, -0.2, 0.6), 1.2, Color(0.6, 0.75, 1)], [Vector3(0.1, -0.4, 1), 0.8, Color(1, 0.8, 0.6)]]:
		var d := DirectionalLight3D.new(); root.add_child(d); d.look_at_from_position(Vector3.ZERO, l[0], Vector3.UP if absf(l[0].y) < 0.9 else Vector3.RIGHT); d.light_energy = l[1]; d.light_color = l[2]
	root.add_child(cam); cam.make_current(); root.add_child(stage)
func snap(what: String, at: Vector3, from: Vector3, fov := 30.0) -> void:
	cam.fov = fov; cam.near = 0.01
	cam.look_at_from_position(from, at, Vector3.UP if absf((from - at).normalized().y) < 0.95 else Vector3.FORWARD)
	for i in 3: await process_frame
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, what], 0.93)
func clear() -> void:
	for c in stage.get_children(): stage.remove_child(c); c.queue_free()
func rope(pts: PackedVector3Array) -> void:
	var t = load("res://loop_tube.gd").new(pts.size()); stage.add_child(t); t.draw(pts)
func _go() -> void:
	lit()
	var t := Gear.parts("res://assets/gear/tips.glb")
	var k := 0
	for set_ in [["Ram", "RamHead"], ["Magnet", "MagnetGlow"], ["Charge", "ChargeGlow"]]:
		var g := Node3D.new(); stage.add_child(g); g.position = Vector3(0.42 * (k - 1), 0, 0); g.rotation = Vector3(-0.0, 0.5, 0)
		for n in set_:
			g.add_child(t[n])
			if n.ends_with("Glow"): t[n].material_override = Gear.lamp(Gear.HOT if k == 2 else Gear.ICE); Gear.shine(t[n], 2.5)
		var p := PackedVector3Array()
		for i in 12: p.append(g.transform * Vector3(-0.042, 0, -0.45 + i * 0.035))
		for i in range(1, 12): var a := PI * i / 12.0; p.append(g.transform * Vector3(-0.042 * cos(a), 0, -0.05 + 0.042 * sin(a)))
		for i in 12: p.append(g.transform * Vector3(0.042, 0, -0.05 - i * 0.035))
		rope(p)
		k += 1
	await snap("tips_a", Vector3(0, 0, 0.1), Vector3(0.0, 0.75, 1.75))
	await snap("tips_b", Vector3(0, 0, 0.1), Vector3(-1.3, 0.35, 1.2))
	await snap("tips_top", Vector3(0, 0, 0.1), Vector3(0, 2.0, 0.1))
	clear()
	var l := Gear.parts("res://assets/gear/launcher.glb")
	for form in ["out", "drawn", "in"]:
		clear()
		l = Gear.parts("res://assets/gear/launcher.glb")
		var g := Node3D.new(); stage.add_child(g); g.rotation.z = PI / 2 # as when he aims: his grip's x is up, y to the right
		g.rotation.z = -PI / 2; g.scale.x = 1
		var L = preload("res://launcher.gd").new(); g.add_child(L); L.build(l)
		L.pose(0.0 if form == "in" else 1.0, 1.0 if form == "drawn" else 0.0)
		for s in [-1, 1]:
			var p := PackedVector3Array()
			for i in 12: p.append(g.transform * Vector3(0.037 * s, 0, -0.15 + i * 0.05))
			rope(p)
		await snap("gun_%s_a" % form, Vector3(0, 0, 0.18), Vector3(-0.9, 0.8, 1.0), 34)
		await snap("gun_%s_b" % form, Vector3(0, 0, 0.18), Vector3(1.0, 0.7, -0.7), 34)
		await snap("gun_%s_top" % form, Vector3(0, 0, 0.18), Vector3(0, 1.6, 0.18), 34)
	clear()
	var b := Gear.parts("res://assets/gear/belt.glb")
	stage.add_child(b.Bar)
	var k2 := 0
	for at in [Vector3(0.24, 0.12, 0.20), Vector3(0.0, 0.085, 0.24), Vector3(-0.24, 0.05, 0.20)]:
		var h := Node3D.new(); stage.add_child(h); h.position = at
		for n in ["Hook", "HookLamp", "Latch", "Roll", "Roll2"]:
			var m: MeshInstance3D = (b[n.trim_suffix("2")] as MeshInstance3D).duplicate(); h.add_child(m)
			if n.begins_with("Roll"): m.position = Vector3(0.060 if n == "Roll" else -0.060, -0.056, 0)
			if n == "Latch" and k2 == 2: m.rotation.x = -1.9
			if n == "HookLamp": m.material_override = Gear.lamp(); Gear.shine(m, 3.0 if k2 == 1 else 0.1)
		if k2 == 1:
			for z in [0.03, 0.10]: rope(PackedVector3Array([at + Vector3(-0.2, -0.06, z + 0.06), at + Vector3(-0.1, -0.005, z), at + Vector3(0, 0, z), at + Vector3(0.1, -0.005, z), at + Vector3(0.2, -0.06, z + 0.06)]))
		k2 += 1
	b.Ring.position = Vector3(0.0, 0.34, 0.1); stage.add_child(b.Ring)
	await snap("belt_a", Vector3(0, 0.12, 0.2), Vector3(0.5, 0.55, 1.5), 36)
	await snap("belt_b", Vector3(0, 0.08, 0.2), Vector3(-0.35, 0.25, 0.85), 40)
	quit()
