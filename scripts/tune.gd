extends RefCounted
# Every number that shapes how shooting feels, in one place.
# The in-game tuning panel (Tab or T) edits these live.

static var v := {
	"move_speed": 7.5,
	"carbine_rate": 11.0,
	"carbine_damage": 11.0,
	"carbine_spread": 1.6,
	"bullet_speed": 70.0,
	"scatter_rate": 1.5,
	"scatter_damage": 9.0,
	"shake": 1.0,
	"cam_kick": 1.0,
	"recoil_push": 1.0,
	"knockback": 1.0,
	"hitstop": 1.0,
	"flash": 1.0,
	"volume": 0.8,
}

# name, label, min, max, step
const SLIDERS := [
	["carbine_rate", "Carbine shots per second", 4.0, 20.0, 0.5],
	["carbine_damage", "Carbine damage", 4.0, 30.0, 1.0],
	["carbine_spread", "Carbine spread (degrees)", 0.0, 8.0, 0.2],
	["bullet_speed", "Bullet speed", 30.0, 140.0, 5.0],
	["scatter_rate", "Scattergun shots per second", 0.6, 4.0, 0.1],
	["scatter_damage", "Scattergun pellet damage", 3.0, 20.0, 1.0],
	["shake", "Screen shake", 0.0, 2.5, 0.1],
	["cam_kick", "Camera kick", 0.0, 2.5, 0.1],
	["recoil_push", "Recoil pushes robot", 0.0, 3.0, 0.1],
	["knockback", "Enemy knockback", 0.0, 3.0, 0.1],
	["hitstop", "Hit freeze", 0.0, 3.0, 0.1],
	["flash", "Muzzle flash light", 0.0, 2.5, 0.1],
	["move_speed", "Robot speed", 4.0, 12.0, 0.25],
	["volume", "Volume", 0.0, 1.0, 0.05],
]
