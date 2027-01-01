extends RefCounted
# The two guns, built up from small parts. Each points down -Z from its grip.
const B := preload("res://scripts/build.gd")

static func carbine() -> Node3D:
	var g := Node3D.new()
	var steel := B.mat(Color(0.34, 0.36, 0.4), 0.75, 0.3)
	var black := B.mat(Color(0.09, 0.095, 0.1), 0.55, 0.45)
	var tan := B.mat(Color(0.42, 0.35, 0.23), 0.25, 0.55)
	var dot := B.mat(Color(0.2, 0.0, 0.0), 0.0, 1.0, Color(1.0, 0.1, 0.05), 3.0)
	var along := Vector3(PI / 2, 0, 0)
	B.box(g, Vector3(0.1, 0.14, 0.42), steel, Vector3(0, 0, -0.08))           # receiver
	B.box(g, Vector3(0.095, 0.105, 0.34), tan, Vector3(0, 0.005, -0.46))      # handguard
	for i in 5:
		B.box(g, Vector3(0.104, 0.018, 0.028), black, Vector3(0, 0.062, -0.34 - i * 0.062))
		B.box(g, Vector3(0.11, 0.028, 0.026), black, Vector3(0, -0.005, -0.34 - i * 0.062))
	B.box(g, Vector3(0.05, 0.022, 0.5), black, Vector3(0, 0.083, -0.1))       # top rail
	B.tube(g, 0.024, 0.024, 0.28, steel, Vector3(0, 0.012, -0.76), along)     # barrel
	B.tube(g, 0.04, 0.04, 0.12, black, Vector3(0, 0.012, -0.95), along)       # muzzle brake
	for i in 3:
		B.box(g, Vector3(0.088, 0.012, 0.014), steel, Vector3(0, 0.012, -0.915 - i * 0.032))
	B.box(g, Vector3(0.05, 0.06, 0.13), black, Vector3(0, 0.135, -0.08))      # sight
	B.box(g, Vector3(0.014, 0.014, 0.01), dot, Vector3(0, 0.14, -0.012))
	for i in 3:                                                               # curved magazine
		B.box(g, Vector3(0.062, 0.1, 0.11), black, Vector3(0, -0.11 - i * 0.075, -0.15 - i * i * 0.018), Vector3(0.14 * i, 0, 0))
	B.box(g, Vector3(0.06, 0.16, 0.08), black, Vector3(0, -0.12, 0.07), Vector3(-0.35, 0, 0))  # grip
	B.tube(g, 0.032, 0.032, 0.24, steel, Vector3(0, 0.005, 0.24), along)      # stock
	B.box(g, Vector3(0.07, 0.11, 0.16), black, Vector3(0, -0.015, 0.36))
	B.box(g, Vector3(0.08, 0.19, 0.035), black, Vector3(0, -0.035, 0.455))
	return g

static func scattergun() -> Node3D:
	var g := Node3D.new()
	var steel := B.mat(Color(0.36, 0.36, 0.39), 0.75, 0.3)
	var black := B.mat(Color(0.09, 0.095, 0.1), 0.55, 0.45)
	var wood := B.mat(Color(0.28, 0.14, 0.06), 0.1, 0.45)
	var along := Vector3(PI / 2, 0, 0)
	B.box(g, Vector3(0.12, 0.17, 0.4), steel, Vector3(0, 0, -0.05))
	B.tube(g, 0.043, 0.043, 0.72, steel, Vector3(0, 0.038, -0.6), along)      # barrel
	B.tube(g, 0.036, 0.036, 0.56, black, Vector3(0, -0.052, -0.52), along)    # tube magazine
	B.tube(g, 0.052, 0.052, 0.07, black, Vector3(0, 0.038, -0.93), along)
	B.box(g, Vector3(0.11, 0.1, 0.24), wood, Vector3(0, -0.055, -0.5))        # pump
	for i in 6:
		B.box(g, Vector3(0.118, 0.108, 0.012), black, Vector3(0, -0.055, -0.41 - i * 0.036))
	B.box(g, Vector3(0.016, 0.022, 0.016), black, Vector3(0, 0.09, -0.91))
	B.box(g, Vector3(0.065, 0.15, 0.085), black, Vector3(0, -0.12, 0.09), Vector3(-0.4, 0, 0))
	B.box(g, Vector3(0.085, 0.13, 0.26), wood, Vector3(0, -0.04, 0.27), Vector3(-0.12, 0, 0))
	B.box(g, Vector3(0.095, 0.18, 0.04), black, Vector3(0, -0.06, 0.41))
	return g
