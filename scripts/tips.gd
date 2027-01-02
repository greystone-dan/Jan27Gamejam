extends RefCounted
# Teaches a move the first time it would help: one line near the bottom of the screen, gone once it
# is used or has been read, and never more than twice each.
const Fight := preload("res://scripts/fight.gd")
const ROBOTS := ["scrapper", "gunner", "drone", "loader", "assembler"]
# What, words, keys, gamepad.
const TIPS := {
	"block": ["Block. Just in time, it stuns", "F", "LT + RB"],
	"dodge": ["Dash clear of a charge", "SHIFT", "B"],
	"reload": ["Reload", "R", "X"],
	"cover": ["Duck behind the cover", "C", "PRESS RIGHT STICK"],
	"lock": ["Lock on to one of them", "X", "PRESS LEFT STICK"],
	"nade": ["Grenade. Hold it to charge it with plasma", "V", "D-PAD RIGHT"],
	"reel": ["Out of cable. Reel yourself back along it", "HOLD Q", "D-PAD DOWN"],
	"load": ["Throw the loop on the hanging block and bring it down on them", "HOLD E", "HOLD LB"],
	"let_go": ["Hold to wind in, tap to let go", "E", "LB"]}
const SHOW := 6.0

var game: Node
var now := ""
var age := 0.0
var seen := {}
var used := {}
var _rest := 4.0
var _hurt_by_shot := 0.0
var _hp := 100.0

func step(delta: float) -> void:
	var p: Node = game.player
	_hurt_by_shot -= delta
	if p.hp < _hp:
		_hurt_by_shot = 3.0
	_hp = p.hp
	_watch(p)
	if now != "":
		age += delta
		if now == "reload" and p.reload_time > 0.0:
			age = maxf(age, SHOW - 0.3) # he is at it
		if age > SHOW or used.has(now) and age > 0.8:
			now = ""
			_rest = 3.5
		return
	_rest -= delta
	if _rest > 0.0 or game.touch.active:
		return
	var next := _wanted(p)
	if next != "":
		now = next
		age = 0.0
		seen[next] = int(seen.get(next, 0)) + 1

# Once he has done it himself, there is no need to say it.
func _watch(p: Node) -> void:
	if p.dash_time > 0.0: used["dodge"] = true
	if p.reload_time > 0.0 and p.ammo[p.gun] > 0: used["reload"] = true
	if p.crouched: used["cover"] = true
	if p.reeling: used["reel"] = true
	if game.coil.up(): used["block"] = true
	if Fight.foe(game.fight.target): used["lock"] = true
	if is_instance_valid(game.hook._loads) and game.hook._loads.falling.size(): used["load"] = true
	if game.nades.flying.size(): used["nade"] = true

func _load_near(p: Node) -> bool:
	var l: Variant = game.hook._loads
	return is_instance_valid(l) and l.hung.any(func(h: Dictionary) -> bool: return Vector2(h.mark.position.x, h.mark.position.z).distance_to(p.pos2) < 7.5)

func _wanted(p: Node) -> String:
	var close := 0
	var shooters := 0
	var charging := false
	var striking := false
	for e in game.enemies:
		if e.dead or not e.type in ROBOTS:
			continue
		var d: float = e.pos2.distance_to(p.pos2)
		close += int(d < 8.0)
		shooters += int(e.type == "gunner" and d < 15.0)
		charging = charging or e.type == "loader" and e.state in ["windup", "charge"] and d < 9.0
		striking = striking or e.type == "scrapper" and game.fight.warned(e) >= 0.0 and d < 4.0
	for t in [
		["dodge", charging],
		["block", striking],
		["reel", game.cord_on and game.cord.left() < 0.4 and close == 0],
		["let_go", game.hook.state == "held"],
		["load", close > 0 and game.hook.state == "off" and _load_near(p)],
		["cover", shooters > 0 and _hurt_by_shot > 0.0 and not p.offer.is_empty()],
		["reload", p.ammo[p.gun] <= p.mag[p.gun] / 4 and p.reload_time <= 0.0],
		["lock", close >= 3],
		["nade", close >= 3 and game.nades.left >= 1.0]]:
		if t[1] and not used.has(t[0]) and int(seen.get(t[0], 0)) < 2:
			return t[0]
	return ""

func paint(draw: Control, font: Font) -> void:
	if now == "":
		return
	var a := minf(1.0, minf(age * 5.0, (SHOW - age) * 2.0))
	var key: String = TIPS[now][2 if game.using_pad else 1]
	var text: String = TIPS[now][0]
	var kw := font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + 32.0
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	var at := Vector2((draw.size.x - kw - tw - 22.0) / 2.0, draw.size.y * 0.8)
	# Aiming through it: get out of the way.
	if Rect2(at - Vector2(18, 14), Vector2(kw + tw + 58.0, 76)).grow(45.0).has_point(game.crosshair()):
		a *= 0.2
	draw.draw_rect(Rect2(at - Vector2(18, 14), Vector2(kw + tw + 58.0, 76)), Color(0, 0.015, 0.02, 0.72 * a))
	draw.draw_rect(Rect2(at, Vector2(kw, 48)), Color(1.0, 0.72, 0.25, a), false, 3.0)
	draw.draw_string(font, at + Vector2(0, 35), key, HORIZONTAL_ALIGNMENT_CENTER, kw, 30, Color(1.0, 0.72, 0.25, a))
	draw.draw_string(font, at + Vector2(kw + 22.0, 35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(0.95, 0.97, 0.97, a))
