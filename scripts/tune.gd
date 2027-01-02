extends RefCounted
# Every number that shapes how the game feels, in one place.
# The sandbox panel (Tab or T) edits these live and keeps them between runs.

# Group name, then rows of: name, starting value, label, min, max, step
const GROUPS := [
	["Guns", [
		["carbine_rate", 11.0, "Carbine shots per second", 4.0, 20.0, 0.5],
		["carbine_damage", 11.0, "Carbine damage", 2.0, 40.0, 1.0],
		["carbine_spread", 1.6, "Carbine spread (degrees)", 0.0, 8.0, 0.1],
		["bloom", 1.8, "Spread growth while firing", 0.0, 6.0, 0.1],
		["carbine_mag", 32.0, "Carbine magazine", 5.0, 100.0, 1.0],
		["scatter_rate", 1.5, "Scattergun shots per second", 0.6, 5.0, 0.1],
		["scatter_damage", 9.0, "Scattergun pellet damage", 2.0, 25.0, 1.0],
		["scatter_pellets", 9.0, "Scattergun pellets", 3.0, 20.0, 1.0],
		["scatter_width", 27.0, "Scattergun width (degrees)", 4.0, 60.0, 1.0],
		["scatter_mag", 6.0, "Scattergun shells", 2.0, 16.0, 1.0],
		["reload", 1.0, "Reload time", 0.3, 2.5, 0.05],
		["bullet_speed", 70.0, "Bullet speed", 30.0, 200.0, 5.0],
		["tracer_length", 2.6, "Tracer length", 0.5, 8.0, 0.1],
		["tracer_width", 1.0, "Tracer thickness", 0.5, 4.0, 0.1],
	]],
	["Recoil", [
		["gun_kick", 1.0, "Gun jumps back", 0.0, 4.0, 0.1],
		["gun_return", 16.0, "Gun settles (higher is faster)", 4.0, 40.0, 1.0],
		["aim_throw", 0.0, "Recoil throws your aim (degrees)", 0.0, 6.0, 0.1],
		["aim_settle", 9.0, "Aim recovers (higher is faster)", 2.0, 25.0, 0.5],
		["recoil_push", 1.0, "Recoil pushes you", 0.0, 4.0, 0.1],
		["cam_kick", 1.0, "Camera kick", 0.0, 4.0, 0.1],
		["shake", 1.0, "Screen shake", 0.0, 3.0, 0.1],
		["flash", 1.0, "Muzzle flash light", 0.0, 4.0, 0.1],
		["hitstop", 1.0, "Hit freeze", 0.0, 3.0, 0.1],
		["knockback", 1.0, "Enemy knockback", 0.0, 4.0, 0.1],
	]],
	["Move", [
		["move_speed", 7.5, "Run speed", 3.0, 14.0, 0.25],
		["accel", 70.0, "Speeding up (higher is snappier)", 8.0, 120.0, 2.0],
		["brake", 70.0, "Stopping (higher is snappier)", 8.0, 120.0, 2.0],
		["aim_pace", 0.55, "Speed while aiming", 0.2, 1.0, 0.05],
		["crouch_pace", 0.5, "Speed while crouched", 0.2, 1.0, 0.05],
		["dash_speed", 24.0, "Dash speed", 10.0, 45.0, 1.0],
		["dash_time", 0.16, "Dash length (seconds)", 0.05, 0.4, 0.01],
		["dash_wait", 0.75, "Wait between dashes (seconds)", 0.2, 3.0, 0.05],
		["jump_high", 1.35, "Jump height", 0.5, 4.0, 0.05],
		["jump_time", 0.52, "Time in the air (seconds)", 0.3, 1.2, 0.02],
		["jump_steer", 18.0, "Steering in the air", 0.0, 80.0, 2.0],
		["cam_zoom", 0.78, "Camera distance", 0.4, 1.8, 0.01],
		["cam_turn", 35.0, "Camera turn (degrees)", -180.0, 180.0, 1.0],
		["cam_tilt", 54.0, "Camera height (90 looks straight down)", 35.0, 80.0, 1.0],
		["cam_follow", 7.0, "Camera follow (higher is tighter)", 1.0, 25.0, 0.5],
		["cam_lead", 3.2, "Camera looks toward cursor", 0.0, 8.0, 0.2],
	]],
	["Cable", [
		["cord_length", 27.0, "Cable length (metres)", 8.0, 80.0, 1.0],
		["cord_stiff", 0.3, "Cable stiffness", 0.0, 1.0, 0.05],
		["cord_floor", 7.0, "How much it drags on the floor", 0.0, 20.0, 0.5],
		["cord_drag", 0.5, "How much the cable slows you", 0.0, 1.5, 0.05],
		["cord_give", 2.5, "Slowing before it pulls tight", 0.0, 8.0, 0.25],
		["cord_dash", 0.6, "Dash strength while plugged in", 0.2, 1.0, 0.05],
		["self_reel", 10.0, "Reeling yourself in (Q)", 2.0, 25.0, 0.5],
		["brace_pace", 0.65, "Speed while it is locked (Z)", 0.2, 1.0, 0.05],
		["live_time", 5.0, "Seconds of live cable (G)", 1.0, 30.0, 0.5],
		["live_rest", 5.0, "Seconds to recharge it", 0.5, 30.0, 0.5],
		["circuit_time", 1.2, "Seconds to power a circuit", 0.1, 6.0, 0.1],
		["cleat_turn", 135.0, "Wrap needed on a cleat (degrees)", 90.0, 700.0, 10.0],
		["cord_shock", 22.0, "Damage from a tight cable", 0.0, 100.0, 2.0],
		["cord_prize", 3.0, "Cable won per room cleared", 0.0, 15.0, 1.0],
		["throw_reach", 9.0, "How far you can throw the loop", 4.0, 14.0, 0.5],
		["throw_feel", 1.0, "Throw feel: 1 heavy, 2 snap, 3 heavy auto (Y)", 1.0, 3.0, 1.0],
		["throw_speed", 20.0, "How fast a full throw flies", 8.0, 40.0, 1.0],
		["haul_speed", 12.0, "How fast it winds in what you caught", 4.0, 30.0, 1.0],
		["throw_help", 1.0, "How much the throw helps you aim", 0.0, 2.0, 0.1],
		["throw_pull", 520.0, "Mouse distance for a full pull", 200.0, 900.0, 20.0],
		["throw_catch", 1.1, "How wide a throw catches", 0.3, 3.0, 0.1],
		["club_length", 1.44, "Club length", 0.8, 3.0, 0.02],
		["whip_time", 0.2, "Seconds per swing", 0.08, 0.8, 0.02],
		["whip_hurt", 48.0, "Club damage", 0.0, 200.0, 2.0],
		["whip_shove", 15.0, "Club knockback", 0.0, 50.0, 1.0],
		["slam_wide", 1.7, "Slam shockwave size", 0.5, 5.0, 0.1],
		["club_step", 1.0, "Step into each blow", 0.0, 3.0, 0.1],
		["club_solid", 1.0, "How hard walls stop the club (0: it passes through)", 0.0, 2.0, 0.1],
		["club_wrap", 0.42, "Seconds it stays wrapped round a pillar", 0.05, 1.5, 0.02],
		["club_curl", 1.0, "How tightly it wraps", 0.0, 2.0, 0.1],
		["club_free", 0.14, "Seconds to come free", 0.03, 0.6, 0.01],
		["loose_many", 26.0, "Loose objects in a room (after a restart)", 0.0, 80.0, 2.0],
		["loose_club", 1.0, "How hard the club knocks them", 0.0, 3.0, 0.1],
		["loose_hurt", 1.0, "Damage when one hits a robot", 0.0, 4.0, 0.1],
		["loose_parts", 40.0, "Robot parts with real weight at once", 0.0, 120.0, 5.0],
		["club_view", 5.0, "Camera closes in while you club", 0.0, 12.0, 0.5],
		["fight_light", 4.0, "Light on the one you fight", 0.0, 8.0, 0.2],
		["hit_rock", 1.0, "How far a hit rocks a robot", 0.0, 2.0, 0.1],
		["hit_shudder", 1.0, "Shudder of whoever you hit", 0.0, 3.0, 0.1],
		["loose_last", 25.0, "Seconds rubble stays", 2.0, 120.0, 1.0],
		["club_reach", 4.4, "How far he steps to strike someone", 1.5, 9.0, 0.1],
		["stun_rate", 1.0, "How fast blows stun", 0.0, 4.0, 0.1],
		["guard_wear", 1.0, "How fast blocking tires", 0.0, 4.0, 0.1],
		["overload_rate", 1.0, "How fast the overload fills", 0.0, 10.0, 0.25],
		["overload_wide", 4.6, "Overload size", 2.0, 10.0, 0.2],
		["foe_fight", 1.0, "How hard robots fight back (0 = as before)", 0.0, 2.0, 0.1],
		["foe_guard", 1.0, "How often robots block or hop back", 0.0, 3.0, 0.1],
		["crowd_most", 3.0, "How many attack at once", 1.0, 10.0, 1.0],
		["crowd_gap", 0.55, "Seconds between attackers", 0.0, 3.0, 0.05],
		["crowd_view", 1.0, "Camera backs off in a crowd", 0.0, 3.0, 0.1],
		["club_trail", 1.0, "Swing trail", 0.0, 4.0, 0.1],
		["grip_time", 5.0, "Seconds you can hold something", 1.0, 20.0, 0.5],
		["carry_pace", 0.75, "Speed while holding it", 0.2, 1.0, 0.05],
		["fling_speed", 20.0, "How hard you throw it", 8.0, 50.0, 1.0],
		["fling_hurt", 70.0, "Damage when it lands", 0.0, 300.0, 5.0],
		["zip_speed", 11.5, "Winching to a hook (Q)", 4.0, 35.0, 1.0],
		["tow_speed", 2.4, "Dragging heavy things", 0.5, 8.0, 0.1],
		["cord_bite", 5.0, "Damage when something chews it", 0.0, 30.0, 1.0],
		["chewers", 0.4, "Scrappers that go for the cable", 0.0, 1.0, 0.05],
		["reel_wait", 0.9, "Wait before it reels you in", 0.0, 3.0, 0.1],
		["reel_speed", 13.0, "Reel-in speed", 3.0, 40.0, 1.0],
	]],
	# The electricity in the club (volt.gd). Power 0 switches it off.
	["Electric", [
		["volt_power", 1.0, "Overall power", 0.0, 2.0, 0.05],
		["volt_idle", 0.5, "Power when he just holds it", 0.0, 1.0, 0.05],
		["volt_rise", 0.08, "Time to charge up (seconds)", 0.01, 0.6, 0.01],
		["volt_fade", 0.45, "Time to die down (seconds)", 0.05, 2.0, 0.05],
		["volt_flicker", 0.35, "Flicker", 0.0, 1.0, 0.05],
		["volt_buzz", 24.0, "Jumps per second", 4.0, 60.0, 1.0],
		["volt_hue", 0.53, "Neon color", 0.0, 1.0, 0.01],
		["volt_hue2", 0.72, "Second color (arcs and trail)", 0.0, 1.0, 0.01],
		["volt_rich", 0.95, "How strong the color is", 0.0, 1.0, 0.05],
		["volt_white", 0.7, "White-hot middle", 0.0, 1.0, 0.05],
	]],
	["Current", [
		["volt_speed", 7.0, "Speed round the loop (metres a second)", 0.0, 30.0, 0.5],
		["volt_pulses", 3.0, "Pulses on the loop", 1.0, 12.0, 1.0],
		["volt_pulse_long", 0.3, "Length of a pulse", 0.05, 1.0, 0.05],
		["volt_steady", 0.25, "Glow between the pulses", 0.0, 1.0, 0.05],
		["volt_climb", 2.0, "Arcs climbing between the strands", 0.0, 8.0, 1.0],
		["volt_stripes", 0.85, "Yellow stripes turn to neon", 0.0, 1.0, 0.05],
		["volt_through", 0.7, "Current along the whole cable", 0.0, 2.0, 0.05],
		["volt_glow", 1.0, "Brightness", 0.0, 4.0, 0.05],
		["volt_halo", 1.0, "Soft glow round it", 0.0, 4.0, 0.05],
		["volt_wide", 0.26, "Width of the glow (metres)", 0.05, 1.0, 0.01],
		["volt_light", 2.0, "Light on the room", 0.0, 10.0, 0.1],
		["volt_light_far", 4.0, "How far that light reaches", 1.0, 12.0, 0.25],
	]],
	["Arcs", [
		["volt_crawl", 5.0, "Arcs crawling along it", 0.0, 16.0, 1.0],
		["volt_cross", 3.0, "Arcs across the loop", 0.0, 12.0, 1.0],
		["volt_ground", 1.5, "Arcs to the floor and metal", 0.0, 8.0, 0.25],
		["volt_reach", 0.9, "How far those jump (metres)", 0.2, 3.0, 0.05],
		["volt_jump", 0.10, "How far arcs stand off", 0.02, 0.5, 0.01],
		["volt_jag", 1.0, "Jaggedness", 0.0, 3.0, 0.05],
		["volt_fork", 0.35, "Forks", 0.0, 1.0, 0.05],
		["volt_cling", 0.5, "Arcs left on what he hits (seconds)", 0.0, 3.0, 0.1],
		["volt_thick", 0.07, "Arc thickness", 0.02, 0.3, 0.01],
	]],
	["Sparks", [
		["volt_sparks", 70.0, "Sparks a second in a swing", 0.0, 400.0, 5.0],
		["volt_drip", 6.0, "Sparks a second when held", 0.0, 100.0, 1.0],
		["volt_hit_sparks", 60.0, "Sparks on a hit", 0.0, 200.0, 5.0],
		["volt_spark_speed", 3.5, "Spark speed", 0.5, 14.0, 0.25],
		["volt_spark_life", 0.5, "Spark life (seconds)", 0.1, 2.0, 0.05],
		["volt_spark_size", 1.0, "Spark size", 0.3, 4.0, 0.1],
		["volt_spark_fall", 9.0, "Spark gravity", -5.0, 25.0, 0.5],
		["volt_spark_bounce", 0.45, "Spark bounce", 0.0, 0.95, 0.05],
		["volt_blur", 1.0, "Motion blur", 0.0, 1.0, 0.05],
		["volt_shutter", 0.03, "Blur length (seconds)", 0.005, 0.12, 0.005],
		["volt_trail", 1.0, "Light trail", 0.0, 4.0, 0.05],
		["volt_trail_long", 0.16, "Trail length (seconds)", 0.03, 0.8, 0.01],
		["volt_streaks", 0.6, "Streaks in the trail", 0.0, 1.0, 0.05],
		["volt_hit_flash", 1.0, "Flash on a hit", 0.0, 3.0, 0.1],
	]],
	["Aim + lean", [
		["aim_tight", 0.25, "Spread while aiming", 0.0, 1.0, 0.05],
		["hip_loose", 1.8, "Spread from the hip", 0.5, 5.0, 0.1],
		["aim_raise", 12.0, "How fast you aim", 2.0, 30.0, 1.0],
		["gun_swing", 60.0, "Gun turn speed (60 is instant)", 4.0, 60.0, 1.0],
		["aim_zoom", 4.5, "Aim zoom", 0.0, 14.0, 0.5],
		["aim_look", 0.9, "Aim looks further ahead", 0.0, 3.0, 0.1],
		["laser", 1.0, "Laser brightness", 0.0, 3.0, 0.1],
		["lean_reach", 0.7, "Lean distance", 0.2, 1.5, 0.05],
		["lean_speed", 13.0, "Lean speed", 3.0, 30.0, 1.0],
		["lean_tilt", 0.42, "Body tilt when leaning", 0.0, 1.0, 0.02],
		["pad_assist", 9.0, "Gamepad aim help (degrees)", 0.0, 25.0, 1.0],
	]],
	["Cover", [
		["cover_reach", 5.5, "Reach of C from the open", 2.0, 12.0, 0.5],
		["cover_jump", 9.5, "Reach of C, cover to cover", 3.0, 16.0, 0.5],
		["cover_dash", 17.0, "Speed of the slide into cover", 6.0, 35.0, 1.0],
		["cover_slide", 0.9, "Speed along cover", 0.2, 1.5, 0.05],
		["cover_stick", 0.06, "Push time to enter (seconds)", 0.0, 0.8, 0.02],
		["cover_leave", 0.05, "Pull time to leave (seconds)", 0.0, 0.8, 0.02],
		["duck_speed", 18.0, "Ducking and standing speed", 4.0, 40.0, 1.0],
		["pop_delay", 0.08, "Delay before first shot up", 0.0, 0.5, 0.02],
		["pop_hold", 0.14, "Stay up after firing (seconds)", 0.0, 1.0, 0.02],
		["cover_steady", 0.55, "Spread when aiming from cover", 0.1, 1.0, 0.05],
		["cover_reload", 0.75, "Reload time in cover", 0.3, 1.0, 0.05],
		["blind_spread", 3.5, "Blind fire extra spread", 0.0, 10.0, 0.5],
	]],
	["Materials", [
		["pierce", 1.0, "Bullets go through wood and glass", 0.0, 1.8, 0.05],
		["ricochet", 1.0, "Ricochets off metal", 0.0, 3.0, 0.1],
		["tough_concrete", 1.0, "Concrete toughness", 0.1, 6.0, 0.1],
		["tough_pillar", 1.0, "Pillar toughness", 0.1, 6.0, 0.1],
		["tough_wood", 1.0, "Wood toughness", 0.1, 6.0, 0.1],
		["tough_glass", 1.0, "Glass toughness", 0.1, 10.0, 0.1],
		["tough_metal", 1.0, "Metal toughness", 0.1, 4.0, 0.1],
		["blast_cover", 1.0, "Explosions against cover", 0.0, 4.0, 0.1],
		["debris", 1.0, "Amount of debris", 0.0, 3.0, 0.1],
		["crush_dust", 1.0, "Concrete dust", 0.0, 3.0, 0.1],
	]],
	["Enemies", [
		["enemy_health", 1.0, "Health", 0.2, 5.0, 0.1],
		["enemy_damage", 1.0, "Damage to you", 0.0, 5.0, 0.1],
		["enemy_speed", 1.0, "Speed", 0.2, 2.5, 0.1],
		["enemy_warn", 0.55, "Gunner warning before firing", 0.1, 2.0, 0.05],
		["enemy_burst", 3.0, "Gunner shots per burst", 1.0, 12.0, 1.0],
		["enemy_gap", 0.16, "Time between burst shots", 0.05, 0.5, 0.01],
		["enemy_miss", 2.9, "Gunner inaccuracy (degrees)", 0.0, 15.0, 0.1],
		["enemy_bullet", 27.0, "Enemy bullet speed", 8.0, 80.0, 1.0],
		["enemy_guns", 2.0, "Gunners firing at once", 1.0, 8.0, 1.0],
		["enemy_flank", 0.5, "How many gunners flank", 0.0, 1.0, 0.05],
		["enemy_grenade", 9.0, "Seconds between grenades", 2.0, 40.0, 1.0],
	]],
	["Robots", [
		["scrapper_health", 90.0, "Scrapper health", 10.0, 400.0, 5.0],
		["scrapper_speed", 3.4, "Scrapper speed", 1.0, 9.0, 0.1],
		["scrapper_lunge", 13.0, "Scrapper lunge speed", 4.0, 25.0, 0.5],
		["scrapper_hit", 10.0, "Scrapper damage", 0.0, 50.0, 1.0],
		["arm_health", 280.0, "Assembler health", 50.0, 1000.0, 10.0],
		["arm_reach", 7.5, "Assembler reach", 3.0, 14.0, 0.5],
		["arm_warn", 0.7, "Assembler warning before a strike", 0.2, 2.0, 0.05],
		["arm_wait", 1.5, "Time between strikes", 0.2, 6.0, 0.1],
		["arm_hit", 16.0, "Assembler strike damage", 0.0, 60.0, 1.0],
		["arm_grab", 1.5, "Hiding time before it grabs you", 0.3, 8.0, 0.1],
		["arm_pull", 3.5, "How far it drags you", 0.0, 9.0, 0.25],
		["limb_tough", 26.0, "Damage to shoot a limb off", 4.0, 150.0, 2.0],
		["arm_sway", 1.0, "How much the arms move", 0.0, 2.5, 0.1],
		["rebuild", 1.1, "Seconds to bolt scrap on", 0.2, 5.0, 0.1],
		["scrap_sight", 8.0, "How far they look for scrap", 0.0, 20.0, 0.5],
		["scrap_time", 16.0, "Seconds scrap stays", 2.0, 60.0, 1.0],
		["scrap_heal", 25.0, "Health from a piece of scrap", 0.0, 100.0, 5.0],
		["grow_most", 3.0, "Extra armour it can add", 0.0, 8.0, 1.0],
	]],
	["Explosions", [
		["boom_size", 1.0, "Size of every explosion", 0.3, 2.5, 0.05],
		["boom_ring", 1.25, "Shock wave you see", 0.0, 3.0, 0.1],
		["boom_wave", 1.0, "Shock wave that throws things", 0.0, 3.0, 0.1],
		["boom_sparks", 1.0, "Sparks", 0.0, 4.0, 0.1],
		["boom_smoke", 1.0, "Smoke thrown out", 0.0, 3.0, 0.1],
		["boom_streaks", 15.0, "Spikes of flying grit", 0.0, 30.0, 1.0],
		["boom_dust", 1.0, "Dust swept off the floor", 0.0, 4.0, 0.1],
		["boom_rocks", 1.0, "Broken concrete", 0.0, 4.0, 0.1],
		["boom_fuel", 0.25, "Flame (0 is none, 1 a big fireball)", 0.0, 2.0, 0.05],
		["boom_push", 1.0, "Force of the first burst", 0.0, 3.0, 0.1],
		["boom_flash", 1.0, "Flash of light", 0.0, 3.0, 0.1],
		["boom_glare", 0.5, "Glare in the lens", 0.0, 1.5, 0.05],
		["boom_dip", 0.5, "Dark moment after the flash", 0.0, 1.0, 0.05],
		["boom_kick", 1.0, "Camera kick", 0.0, 3.0, 0.1],
		["boom_ears", 0.7, "Ears ringing when close", 0.0, 1.0, 0.05],
	]],
	["Blast parts", [
		["boom_lobes", 6.0, "Lobes it breaks into", 0.0, 12.0, 1.0],
		["boom_lean", 1.0, "Leans to one side", 0.0, 3.0, 0.1],
		["boom_tall", 1.0, "Height", 0.3, 2.5, 0.1],
		["boom_jets", 1.0, "Tongues of flame", 0.0, 12.0, 1.0],
		["boom_pops", 1.0, "Second blasts inside the smoke", 0.0, 6.0, 1.0],
		["boom_lumps", 5.0, "Smoking wreckage thrown out", 0.0, 20.0, 1.0],
		["boom_embers", 0.5, "Floating embers", 0.0, 5.0, 0.1],
		["boom_fires", 0.0, "Small fires left behind", 0.0, 10.0, 1.0],
		["boom_rain", 5.0, "Dust shaken from above", 0.0, 20.0, 1.0],
		["boom_soot", 1.0, "Scorch marks", 0.0, 2.0, 0.1],
		["boom_cracks", 1.0, "Cracked floor", 0.0, 1.0, 0.1],
	]],
	["Smoke + fire", [
		["air_quality", 2.0, "Smoke quality (0 is for small cards)", 0.0, 2.0, 1.0],
		["air_thick", 6.0, "Thickness of smoke", 0.5, 16.0, 0.5],
		["air_smoke_fade", 0.6, "How fast smoke clears", 0.05, 3.0, 0.05],
		["air_dust_fade", 0.28, "How fast dust settles", 0.05, 3.0, 0.05],
		["smoke_stir", 1.0, "How hard swipes and robots stir smoke", 0.0, 2.5, 0.05],
		["air_clear", 0.8, "Smoke thins in front of the player", 0.0, 1.0, 0.05],
		["air_soot", 0.75, "Soot from fire", 0.0, 3.0, 0.05],
		["air_fire", 3.0, "Brightness of fire", 0.0, 10.0, 0.25],
		["air_burn", 13.0, "How fast fuel burns", 1.0, 25.0, 0.5],
		["air_cool", 2.6, "How fast fire cools", 0.2, 6.0, 0.1],
		["air_swell", 1.0, "How far fire swells", 0.0, 2.5, 0.05],
		["air_rise", 7.0, "How fast heat rises", 0.0, 25.0, 0.5],
		["air_curl", 9.0, "Swirl", 0.0, 30.0, 0.5],
		["air_detail", 0.5, "Fine detail in the smoke", 0.0, 1.2, 0.05],
		["air_drag", 0.12, "How fast the air goes still", 0.0, 3.0, 0.05],
		["air_glow", 0.35, "Fire lighting the smoke", 0.0, 2.0, 0.05],
		["air_light", 1.0, "Fire lighting the room", 0.0, 3.0, 0.1],
	]],
	["Grenades", [
		["nade_size", 3.0, "Grenade reach (metres)", 1.0, 8.0, 0.1],
		["nade_hurt", 85.0, "Grenade damage", 0.0, 300.0, 5.0],
		["nade_fuse", 0.65, "Fuse after landing (seconds)", 0.0, 3.0, 0.05],
		["nade_carry", 3.0, "Grenades carried", 1.0, 9.0, 1.0],
		["nade_refill", 5.0, "Seconds to make another", 0.1, 30.0, 0.5],
		["plasma_size", 3.8, "Plasma reach (metres)", 1.0, 8.0, 0.1],
		["plasma_hurt", 45.0, "Plasma damage", 0.0, 200.0, 5.0],
		["plasma_pull", 1.0, "Plasma pulls in first", 0.0, 3.0, 0.1],
		["plasma_arcs", 7.0, "Lightning bolts", 0.0, 24.0, 1.0],
		["air_ions", 1.0, "Glow of the electric smoke", 0.0, 4.0, 0.1],
		["armor", 1.0, "How easily shots skip off robots", 0.0, 2.0, 0.1],
		["coil_size", 1.55, "Coil shield size (metres)", 0.0, 3.0, 0.05],
		["coil_snap", 0.28, "Time to send shots straight back", 0.0, 1.0, 0.02],
		["coil_cost", 0.14, "What each shot drains from the coil", 0.0, 0.6, 0.01],
		["coil_refill", 0.45, "Coil recharge a second", 0.05, 3.0, 0.05],
	]],
	# The robot factory's concrete and colour. The Look page has the lamps and fog.
	["Style", [
		["style_concrete", 1.0, "Concrete rooms (next restart)", 0.0, 1.0, 1.0],
		["style_level_looks", 1.0, "Each level its own look (next restart)", 0.0, 1.0, 1.0],
		["style_tone", 1.0, "Concrete light or dark", 0.4, 1.8, 0.05],
		["style_warm", -0.25, "Concrete cold to sandy", -1.0, 1.0, 0.05],
		["style_grime", 1.0, "Grime", 0.0, 1.6, 0.05],
		["style_wet", 0.65, "Wet floor and runs", 0.0, 1.5, 0.05],
		["style_cracks", 0.9, "Cracks", 0.0, 1.8, 0.05],
		["style_streaks", 0.85, "Water stains down walls", 0.0, 1.6, 0.05],
		["style_forms", 1.0, "Pour lines and tie holes", 0.0, 1.5, 0.05],
		["style_bumps", 0.7, "Surface roughness", 0.0, 2.5, 0.05],
		["style_contrast", 1.12, "Contrast", 0.8, 1.5, 0.01],
		["style_colour", 0.9, "Colour strength", 0.0, 1.5, 0.05],
		["style_shadow_hue", 0.55, "Colour of the shadows (hue)", 0.0, 1.0, 0.01],
		["style_shadow_tint", 0.35, "How much the shadows are coloured", 0.0, 1.0, 0.05],
		["style_skylight", 0.16, "Daylight through the broken roof", 0.0, 1.0, 0.01],
		["style_lamp_warm", 0.0, "Lamps cold to orange", -1.0, 1.0, 0.05],
		["style_haze_warm", 0.0, "Haze cold to dusty", -1.0, 1.0, 0.05],
	]],
	["Look", [
		["ambient", 0.12, "Background light", 0.0, 2.0, 0.05],
		["exposure", 1.1, "Brightness", 0.5, 2.5, 0.05],
		["lamps", 1.0, "Room lights", 0.0, 4.0, 0.1],
		["torch", 16.0, "Your lamp", 0.0, 50.0, 1.0],
		["halo", 0.9, "Soft light around you", 0.0, 4.0, 0.1],
		["torch_wide", 30.0, "How wide your lamp shines", 10.0, 60.0, 1.0],
		["torch_beam", 1.3, "Your lamp's beam in the fog", 0.0, 12.0, 0.5],
		["detail", 0.3, "Surface detail", 0.0, 1.0, 0.05],
		["glow", 0.9, "Glow", 0.0, 3.0, 0.1],
		["fog", 0.026, "Fog", 0.0, 0.1, 0.002],
		["ground_fog", 0.12, "Ground fog", 0.0, 1.0, 0.02],
		["sparks", 1.0, "Number of sparks", 0.0, 4.0, 0.1],
		["spark_size", 1.0, "Spark size", 0.3, 4.0, 0.1],
		["spark_life", 1.0, "How long sparks last", 0.3, 4.0, 0.1],
		["smoke", 1.0, "Smoke", 0.0, 3.0, 0.1],
		["edges", 0.9, "Dark screen edges", 0.0, 1.0, 0.05],
		["volume", 0.8, "Volume", 0.0, 1.0, 0.05],
		["music", 0.45, "Music", 0.0, 1.0, 0.05],
	]],
]

# Starting points for feel. Anything not listed goes back to its starting value;
# the Look group is never touched.
const PRESETS := {
	"Default": {},
	"Heavy": {
		"carbine_rate": 7.5, "carbine_damage": 19.0, "bloom": 2.6, "scatter_rate": 1.0, "scatter_damage": 14.0,
		"reload": 1.35, "gun_kick": 1.8, "gun_return": 10.0, "aim_throw": 1.4, "aim_settle": 6.0, "recoil_push": 1.7,
		"cam_kick": 1.7, "shake": 1.4, "flash": 1.5, "hitstop": 1.3, "knockback": 1.8, "move_speed": 5.75,
		"accel": 32.0, "brake": 28.0, "gun_swing": 16.0, "aim_raise": 8.0, "dash_speed": 20.0, "dash_wait": 1.2,
		"lean_speed": 8.0, "duck_speed": 11.0, "cover_dash": 13.0, "pop_delay": 0.14},
	"Snappy": {
		"carbine_rate": 14.0, "carbine_damage": 9.0, "bloom": 1.2, "scatter_rate": 2.2, "reload": 0.7,
		"bullet_speed": 110.0, "gun_kick": 0.8, "gun_return": 26.0, "recoil_push": 0.5, "shake": 0.7,
		"hitstop": 0.6, "move_speed": 9.5, "accel": 120.0, "brake": 120.0, "aim_pace": 0.7, "dash_speed": 30.0,
		"dash_wait": 0.45, "cam_follow": 11.0, "aim_raise": 20.0, "lean_speed": 22.0, "duck_speed": 30.0,
		"cover_dash": 25.0, "pop_delay": 0.02},
	"Tactical": {
		"carbine_rate": 10.0, "carbine_damage": 24.0, "bloom": 2.8, "hip_loose": 3.2, "aim_tight": 0.1,
		"bullet_speed": 130.0, "reload": 1.4, "aim_throw": 0.8, "gun_kick": 1.3, "shake": 0.6, "cam_kick": 1.2,
		"hitstop": 0.3, "move_speed": 5.5, "accel": 46.0, "brake": 50.0, "aim_pace": 0.45, "crouch_pace": 0.4,
		"gun_swing": 28.0, "aim_zoom": 7.0, "aim_look": 1.5, "lean_reach": 0.85, "dash_wait": 1.6,
		"enemy_damage": 2.5, "enemy_bullet": 45.0, "enemy_miss": 4.0, "enemy_warn": 0.7},
}
const SLOTS := 3
# One cable, one thickness, from the base to his head. The arm's wheels are cut to fit it.
const CABLE := 0.036

static var defaults := _starting()
static var v: Dictionary = defaults.duplicate()
static var slots := {}
static var path := "user://sandbox.json"
# What the sliders were before the last preset, load, paste or reset.
static var before := {}

static func _starting() -> Dictionary:
	var d := {}
	for group in GROUPS:
		for row in group[1]:
			d[row[0]] = row[1]
	return d

# Only what differs from the starting values, so later changes to those still come through.
static func altered(from: Dictionary = v) -> Dictionary:
	var d := {}
	for key in from:
		if not is_equal_approx(float(from[key]), float(defaults[key])):
			d[key] = from[key]
	return d

# Take known settings from saved or pasted data, kept inside the slider limits.
static func clean(data: Variant) -> Dictionary:
	var d := {}
	if not data is Dictionary:
		return d
	for group in GROUPS:
		for row in group[1]:
			var x: Variant = data.get(row[0])
			if x is float or x is int:
				d[row[0]] = clampf(float(x), row[3], row[4])
	return d

# Replace every setting; anything missing goes back to its starting value.
static func use(settings: Dictionary) -> void:
	before = v.duplicate()
	for key in defaults:
		v[key] = settings.get(key, defaults[key])

# Whole looks for explosions: what differs from the starting values.
const BOOMS := {
	"As built": {},
	"Hard flash": {"boom_fuel": 0.05, "boom_flash": 1.7, "boom_glare": 0.9, "boom_dip": 0.75, "boom_ring": 1.8, "boom_sparks": 1.8, "boom_streaks": 24.0, "air_smoke_fade": 1.0, "boom_push": 1.6},
	"Spark storm": {"boom_sparks": 3.2, "boom_embers": 2.0, "boom_smoke": 0.55, "boom_lumps": 12.0, "boom_fuel": 0.1, "boom_dust": 0.6, "boom_streaks": 8.0},
	"Concrete": {"boom_fuel": 0.0, "boom_dust": 2.2, "boom_rocks": 2.4, "boom_streaks": 24.0, "boom_smoke": 1.3, "boom_rain": 12.0, "boom_sparks": 0.6, "air_smoke_fade": 0.25, "air_dust_fade": 0.25, "boom_flash": 0.7},
	"Black smoke": {"boom_fuel": 0.5, "air_soot": 1.8, "air_thick": 9.0, "air_smoke_fade": 0.2, "boom_tall": 1.5, "boom_dust": 0.6, "boom_fires": 3.0},
	"Fireball": {"boom_fuel": 1.0, "boom_smoke": 0.3, "boom_jets": 4.0, "boom_pops": 2.0, "boom_fires": 3.0, "boom_lumps": 7.0, "boom_streaks": 4.0, "air_cool": 1.7, "air_burn": 9.0, "boom_embers": 1.0},
}

static func boom_look(name: String) -> void:
	var d := v.duplicate()
	for key in defaults:
		if key.begins_with("boom_") or key.begins_with("air_") and not key in ["air_quality", "air_ions"]:
			d[key] = BOOMS[name].get(key, defaults[key])
	use(d)

# Whole looks for the factory. Each sets the Style page and a few lamp and fog settings;
# what it leaves out goes back to its starting value.
const STYLE_ALSO := ["ambient", "exposure", "lamps", "fog", "ground_fog", "glow", "edges", "torch"]
const STYLES := {
	"Cold works": {},
	"Sodium shift": {"style_warm": 0.15, "style_tone": 0.85, "style_lamp_warm": 0.85, "style_haze_warm": 0.8, "style_shadow_hue": 0.62, "style_shadow_tint": 0.5, "style_colour": 1.0, "fog": 0.034, "glow": 1.1},
	"Flooded": {"style_wet": 1.5, "style_tone": 0.75, "style_warm": -0.6, "style_streaks": 1.4, "style_shadow_hue": 0.47, "style_shadow_tint": 0.55, "style_lamp_warm": -0.45, "ground_fog": 0.3, "ambient": 0.14, "style_skylight": 0.12},
	"Dust and ash": {"style_wet": 0.0, "style_tone": 1.15, "style_warm": 0.35, "style_grime": 0.7, "style_colour": 0.5, "style_haze_warm": 0.6, "style_lamp_warm": 0.35, "style_shadow_tint": 0.15, "style_contrast": 1.04, "fog": 0.042, "ambient": 0.22, "style_skylight": 0.35},
	"Black and rust": {"style_tone": 0.6, "style_grime": 1.5, "style_cracks": 1.4, "style_contrast": 1.28, "style_colour": 0.75, "style_lamp_warm": 0.55, "style_haze_warm": 0.3, "ambient": 0.07, "style_skylight": 0.07, "exposure": 1.2, "edges": 1.0, "torch": 20.0},
}

static func style_look(name: String) -> void:
	var d := v.duplicate()
	for key in defaults:
		if (key.begins_with("style_") and key != "style_concrete" and key != "style_level_looks") or key in STYLE_ALSO:
			d[key] = STYLES[name].get(key, defaults[key])
	use(d)

# A look for the electric club, by its number in volt.gd. Everything else stays as it is.
static func volt_look(n: int) -> void:
	var d := v.duplicate()
	var look: Dictionary = preload("res://scripts/volt.gd").PRESETS[n][1]
	for key in defaults:
		if key.begins_with("volt_"):
			d[key] = look.get(key.trim_prefix("volt_"), defaults[key])
	use(d)

static func use_preset(name: String) -> void:
	var d: Dictionary = PRESETS[name].duplicate()
	for row in GROUPS[-1][1]:
		d[row[0]] = v[row[0]]
	for key in v:
		if key.begins_with("volt_") or key.begins_with("boom_") or key.begins_with("air_") or key.begins_with("style_"):
			d[key] = v[key]
	use(d)

# The camera you chose as your own. Reset and presets come back to this one.
const VIEW := ["cam_zoom", "cam_turn", "cam_tilt"]
static var original := _starting()
static var own_view := {}

static func keep_view() -> void:
	for key in VIEW:
		own_view[key] = v[key]
		defaults[key] = v[key]
	save()

static func first_view() -> void:
	own_view.clear()
	for key in VIEW:
		defaults[key] = original[key]
		v[key] = original[key]
	save()

static func save() -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"now": altered(), "slots": slots, "view": own_view}, "  "))

static func restore() -> void:
	if not FileAccess.file_exists(path):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		return
	var mine := clean(data.get("view"))
	for key in VIEW:
		if mine.has(key):
			own_view[key] = mine[key]
			defaults[key] = mine[key]
			v[key] = mine[key]
	v.merge(clean(data.get("now")), true)
	var kept: Variant = data.get("slots")
	if kept is Dictionary:
		for name in kept:
			slots[name] = clean(kept[name])
