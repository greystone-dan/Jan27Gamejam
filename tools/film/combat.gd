extends SceneTree
# Combat video, one shot per run. W = shot name, DRAFT=1 for a quick rough pass. Use with --fixed-fps 30 --write-movie.
# W may list several shots, "barrel,heavy": they follow each other in one film, with a black caption card between.
# On the PC run it through pc.ps1 in this folder, which shows nothing on screen. In the cloud: film.sh.
var g: Node
var f := 0
var n := -24          # frames since the shot started; negative is the settle-in
var w := ""
var queue := Array(OS.get_environment("W").split(",", false))
var card: CanvasLayer
var black: ColorRect
var base := {"lean": 0.0, "crouch": false, "move": Vector2.ZERO, "aim": Vector2.RIGHT, "fire": false, "peek": false, "cover": false, "jump": false, "low": false, "dash": false, "reload": false, "swap": false, "launch": false, "whip": false, "whip_held": false, "reel": false, "brace": false, "throw": false, "pull": Vector2.ZERO, "far": 7.0, "drop": false, "flick": Vector2.ZERO, "drag": Vector2.ZERO, "block": false, "nade": false}
var inp := {}
var seen_freeze := 0
var freeze_left := 0
var at := Vector2.ZERO
var hold := 0
var aim := Vector2.RIGHT

# name: [label, room, seconds, camera zoom factor, foes [type, dx, dy, hp or 0], events, options]
# events: [time, key] taps; [key, from, to, value] holds; ["do", time, "toggle"|"cycle"]; ["hit", time]
var SHOTS := {
	"barrel": ["BARREL BLAST", "hold", 3.6, 0.68, [["barrel", 3.6, 0.0, 0], ["scrapper", 4.5, 0.8, 30], ["scrapper", 4.3, -1.0, 30], ["gunner", 2.9, 1.3, 30]],
		[["fire", 0.5, 1.0, true], ["peek", 0.3, 1.2, true]], {}],
	"string": ["CUTS", "hold", 4.6, 0.5, [["scrapper", 1.6, 0.0, 9000]],
		[[0.2, "whip"], [0.65, "whip"], [1.15, "whip"], [1.6, "whip"], [2.15, "whip"]], {}],
	"heavy": ["HEAVY HITS", "hold", 3.6, 0.58, [["scrapper", 1.5, -0.3, 300], ["gunner", 2.7, 0.0, 0], ["gunner", 3.3, 0.8, 0], ["gunner", 3.4, -1.0, 0]],
		[[0.2, "whip"], ["whip_held", 0.2, 0.75, true], ["drag", 0.25, 0.75, Vector2(200, 0)]], {}],
	"launch": ["LAUNCH AND JUGGLE", "arena", 4.0, 0.55, [["scrapper", 1.5, 0.0, 400]],
		[[0.2, "whip"], ["whip_held", 0.2, 0.65, true], ["drag", 0.25, 0.65, Vector2(0, -200)], [1.15, "whip"], [1.5, "whip"], [1.95, "whip"]], {}],
	"parry": ["PARRY AND RIPOSTE", "arena", 3.0, 0.46, [["scrapper", 1.5, 0.0, 400]],
		[["block", 0.3, 0.6, true], [0.85, "whip"], ["hit", 0.42]], {}],
	"finish1": ["FINISHERS", "hold", 2.6, 0.47, [["scrapper", 1.6, 0.0, 0]], [[0.3, "whip"]], {"stun": true, "fin": 0}],
	"finish2": ["FINISHERS", "hold", 2.6, 0.47, [["scrapper", 1.6, 0.0, 0]], [[0.3, "whip"]], {"stun": true, "fin": 1}],
	"finish3": ["FINISHERS", "arena", 2.6, 0.47, [["scrapper", 1.6, 0.0, 0]], [[0.3, "whip"]], {"stun": true, "fin": 2}],
	"grenade": ["GRENADE", "wake", 4.2, 0.68, [["scrapper", 4.2, 0.0, 30], ["scrapper", 5.0, 1.0, 30], ["gunner", 4.8, -1.1, 30], ["scrapper", 3.6, 1.4, 30], ["gunner", 5.4, 0.0, 30]],
		[["nade", 0.4, 0.47, true]], {"far": 4.8}],
	"chain": ["CHAIN REACTION", "hold", 4.6, 0.74, [["barrel", 3.4, -0.6, 0], ["barrel", 5.0, 0.6, 0], ["barrel", 6.6, -0.4, 0], ["scrapper", 5.0, 0.6, 30], ["scrapper", 5.8, -0.8, 30], ["gunner", 6.0, -1.4, 30], ["gunner", 6.8, 1.0, 30], ["scrapper", 4.2, 1.2, 30]],
		[["fire", 0.6, 1.1, true], ["peek", 0.4, 1.3, true]], {}],
	"crowd": ["ALL TOGETHER", "arena", 13.0, 0.66, [["scrapper", 4.0, 0.0, 70], ["scrapper", 2.0, 3.4, 70], ["scrapper", -2.4, 3.2, 70], ["scrapper", -4.0, 0.0, 70], ["scrapper", -1.6, -3.4, 70], ["scrapper", 2.4, -3.2, 70], ["barrel", -5.0, 2.0, 0]],
		[], {"live": true}],
}

var SPOTS := {"cuts": Vector2(-2.5, -8), "walk": Vector2(-2.5, -8), "after": Vector2(-9, -2), "throw": Vector2(-9, -2), "barrel": Vector2(-9, -2), "string": Vector2(-9, -2), "heavy": Vector2(-3, 0), "launch": Vector2(-2.5, -8), "parry": Vector2(-2.5, -8), "finish1": Vector2(-9, -2), "finish2": Vector2(-3, 0), "finish3": Vector2(-2.5, -8), "grenade": Vector2(-4, -9), "chain": Vector2(-9, -2), "crowd": Vector2(-2.5, -8)}

func _initialize() -> void:
	w = queue.pop_front()
	seed(5 + OS.get_environment("SEED").to_int())
	Engine.set_meta("film", true)
	g = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(g)

func _clear() -> void:
	for e in g.enemies.duplicate(): g.enemies.erase(e); e.queue_free()

func _setup() -> void:
	var s: Array = SHOTS[w]
	g.bot = func() -> Dictionary: return inp
	inp = base.duplicate()
	g.connect_link(); g.go_to_room(s[1]); g.set_waves(false); g.waves_on = false; g.god = true
	g.T.v.cam_zoom = s[3]
	g.hud.visible = false; g.panel_open = false
	for e in g.find_children("*", "CanvasLayer", true, false):
		if e == g.hud or g.hud.is_ancestor_of(e) or e == g.hud.menu: e.visible = false
	if card: card.queue_free()
	var layer := CanvasLayer.new(); layer.layer = 40; root.add_child(layer); card = layer
	black = ColorRect.new(); black.color = Color.BLACK; black.size = Vector2(4000, 3000); layer.add_child(black)
	var label := Label.new(); label.text = s[0]
	label.position = Vector2(70, 960); label.add_theme_font_size_override("font_size", 46)
	label.add_theme_color_override("font_outline_color", Color.BLACK); label.add_theme_constant_override("outline_size", 12)
	layer.add_child(label)
	if OS.has_environment("DRAFT"): g.get_viewport().scaling_3d_scale = 0.3

func _stage() -> void:
	var s: Array = SHOTS[w]
	_clear()
	at = SPOTS[w]
	print("spot ", at)
	g.player.pos2 = at; g.cord.reset(at); g.player.vel = Vector2.ZERO; g.player.push = Vector2.ZERO; g.look = at
	g.club.stow(); g.player.hp = 100.0; g.fight.target = null; g.fight._locked = false; g.fight.hits = 0; g.fight.overload = 0.3; g.fight.guard = 1.0
	var opt: Dictionary = s[6]
	g.still = not opt.has("live")
	if opt.has("fin"): g.fight._next_fin = opt.fin
	for q in s[4]:
		var e: Node = g._spawn(q[0], at + Vector2(q[1], q[2])); e.born = 0.0; e.cooldown = 1.6
		if q[3] > 0: e.hp = q[3]; e.hp_full = q[3]
		e.rotation.y = atan2(q[1], q[2])
	aim = Vector2(1, 0)

func _live(t: float) -> void:
	var me: Vector2 = g.player.pos2
	if not is_instance_valid(g.fight.target): g.fight.toggle()
	var tg = g.fight.target
	if not is_instance_valid(tg): return
	var th = g.fight.threat()
	if th and g.fight.warned(th) < 0.16 and g.fight.warned(th) >= 0: hold = 8
	hold -= 1
	var d: float = tg.pos2.distance_to(me)
	inp.aim = (tg.pos2 - me).normalized()
	# A grenade early on and another late, the club the rest of the time.
	if (t > 2.6 and t < 2.68) or (t > 8.0 and t < 8.08): inp.nade = true; inp.far = clampf(d + 1.5, 3.0, 9.0)
	elif hold > 0: inp.block = true
	elif n % 13 == 0: inp.whip = true
	if d > 2.4 and hold <= 0: inp.move = (tg.pos2 - me).normalized()

func _process(_d: float) -> bool:
	f += 1
	if f == 2: _setup()
	if f < 12: return false
	var s: Array = SHOTS[w]
	var opt: Dictionary = s[6]
	if n == -24: _stage()
	g.slow_time = 0.0
	# Hit stop runs on the wall clock, which a film does not follow: count it in frames.
	if g.last_freeze != seen_freeze:
		seen_freeze = g.last_freeze
		freeze_left = clampi(int(round((g.freeze_until - g.last_freeze) / 33.0)), 1, 6)
	g.freeze_until = Time.get_ticks_msec() + 100000 if freeze_left > 0 else 0
	freeze_left -= 1
	if opt.has("stun") and n < 8:
		for e in g.enemies: e.stun = 2.0; e.daze = 1.0
	inp = base.duplicate()
	inp.aim = aim
	inp.far = opt.get("far", 7.0)
	var t := n / 30.0
	for e in s[5]:
		if e[0] is float:
			if n == int(round(e[0] * 30)): inp[e[1]] = true
		elif e[0] == "hit":
			if n == int(round(e[1] * 30)):
				g.god = false; g.hurt_player(8.0, Vector2(-1, 0)); g.god = true
		elif n >= 0 and t >= e[1] - 0.001 and t < e[2]: inp[e[0]] = e[3]
	if opt.has("live") and n > 0: _live(t)
	if n == 0: print("start_frame ", Engine.get_frames_drawn())
	if n >= 0 and n % 15 == 0: print(n, " ", g.club.combo.move, " foes ", g.enemies.size(), " nades ", g.nades.flying.size(), " hp ", g.enemies.map(func(e): return int(e.hp)))
	n += 1
	black.visible = n < 1
	if n > s[2] * 30 and not queue.is_empty():
		w = queue.pop_front(); f = 1; n = -24; black.visible = true
	return n > s[2] * 30
