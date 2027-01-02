# The demo's throw, plus what a carabiner and a clip-on change about it.
extends "res://scripts/hook.gd"

func rig() -> Node3D:
	return game.rig

func control(pressed: bool, want: Vector2, delta: float) -> void:
	# With a magnet full of scrap, the throw button flings it.
	if rig().load.size() > 0:
		if pressed and not held:
			rig().fling()
		held = pressed
		_move_flung(delta)
		return
	super.control(pressed, want, delta)

# Nothing winds in by itself here: you choose between winding, clipping and letting go.
func _goes() -> bool:
	return false

func winch(delta: float) -> Vector2:
	if state == "stuck" and what.get("kind", "") != "pulley":
		_follow_mark()
		if rig().ties.size() > 0:
			rig().crash(rig().ties.size() - 1, what, delta)
			return game.player.vel.move_toward(Vector2.ZERO, delta * 110.0)
		if rig().clip == rig().HOOK and what.kind == "foe":
			rig().rip(what.e)
			drop()
			game.player.reel_spent = true
			return game.player.vel
	return super.winch(delta)

func _bite() -> void:
	var at := _head
	if rig().clip == rig().WEIGHT:
		var point := _hold_point()
		drop()
		rig().slam(point)
		return
	if rig().clip == rig().MAGNET and what.get("kind", "") != "ring":
		if rig().gather(_hold_point()):
			drop()
			return
	super._bite()
	if state == "stuck" and what.kind != "pulley":
		game.hud.say("CAUGHT\nRIGHT CLICK TO CLIP IT     HOLD E TO WIND", 1.4)

func _fly(delta: float) -> void:
	super._fly(delta)
	# It came down on nothing, or hit a wall.
	if state == "off":
		if rig().clip == rig().WEIGHT:
			rig().slam(_head)
		elif rig().clip == rig().MAGNET:
			rig().gather(_head)

# What you have clipped to your hip is not in the way of the next throw, and is not caught twice.
func _holds() -> Array:
	return super._holds().filter(func(c: Dictionary) -> bool: return not rig().tied(c))

func _foe_on(a: Vector2, b: Vector2, but: Variant) -> Dictionary:
	var found := {}
	var first := 1.0
	var d := b - a
	for e in game.enemies:
		if e.dead or e.grabbed or e == but or e.born > 0.0 or rig().tied({"e": e}):
			continue
		var t: float = (e.pos2 - a).dot(d) / maxf(d.length_squared(), 0.0001)
		if t <= 0.0 or t >= first or (a + d * t).distance_to(e.pos2) > e.radius * 0.75 + 0.1:
			continue
		first = t
		found = _as_hold(e)
	return found
