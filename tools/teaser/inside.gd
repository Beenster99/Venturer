extends Node
## The shots inside the boat, filmed in a real patrol with the crew at their posts.
## Places are in the boat's own measure: bow -Z, starboard +X, the deck of the control room at 0.

const FPS := 24.0
## light, then the camera's path (from, to) and what it looks at (from, to), field, and the state of the compartments.
const SHOTS := {
	"control": {"s": 3.0, "light": "red", "from": [Vector3(0.62, 1.62, 3.3), Vector3(0.5, 1.5, 2.2)], "at": [Vector3(-0.7, 1.15, -0.6), Vector3(-0.75, 1.1, -0.7)], "fov": 54.0},
	"listening": {"s": 2.0, "light": "red", "from": [Vector3(1.02, 1.34, 2.42), Vector3(1.04, 1.32, 2.52)], "at": [Vector3(0.88, 1.16, 3.5), Vector3(0.9, 1.16, 3.5)], "fov": 46.0, "glow": [Vector3(1.3, 1.2, 2.95), Color(1.0, 0.62, 0.3), 0.35]},
	"firing": {"s": 1.4, "light": "red", "from": [Vector3(-0.35, 1.6, 3.0), Vector3(-0.42, 1.58, 3.08)], "at": [Vector3(-1.05, 1.36, 4.1), Vector3(-1.08, 1.36, 4.1)], "fov": 50.0, "glow": [Vector3(-1.1, 1.75, 3.5), Color(1.0, 0.5, 0.25), 0.35]},
	"shaken": {"s": 1.5, "light": "white", "from": [Vector3(0.42, 1.52, 2.95), Vector3(0.4, 1.5, 2.75)], "at": [Vector3(-0.45, 1.2, -0.4), Vector3(-0.45, 1.2, -0.4)], "fov": 60.0, "blows": [0.2], "rooms": {"control_room": {"leak": 0.5, "water": 4.0}}},
	"burning": {"s": 1.1, "light": "white", "from": [Vector3(0.0, 1.55, 11.2), Vector3(0.0, 1.5, 11.6)], "at": [Vector3(0.0, 1.0, 18.0), Vector3(0.0, 1.0, 18.0)], "fov": 62.0, "blows": [0.3], "rooms": {"engine_room": {"fire": 0.65, "smoke": 0.25}}},
	"flooding": {"s": 1.2, "light": "white", "from": [Vector3(0.1, 1.5, -10.2), Vector3(0.1, 1.45, -10.5)], "at": [Vector3(0.0, 0.8, -15.0), Vector3(0.0, 0.8, -15.0)], "fov": 64.0, "blows": [0.4], "rooms": {"messes": {"leak": 1.2, "water_share": 0.22}}},
}

var _eye := Camera3D.new()        # films
var _twin := Camera3D.new()       # tells the boat which rooms are in view
var _patrol: Node3D
var _world: SimWorld
var _film: Node
var _glow := OmniLight3D.new()    # the light of the dials on a face, a little stronger than they give
var _blow := 0.0


func film(by: Node, shots: Array[String]) -> void:
	_film = by
	by.add_child(self)
	Settings.set_value("gameplay/harbour_films", false)
	Settings.set_value("gameplay/hints", false)
	Net.host_game(true)
	Game.start_patrol({"seed": 5, "scenario_id": "first_contact", "boat_id": "t_class"})
	while Game.state != &"PATROL":
		await get_tree().process_frame
	print("TEASER loaded at %.0f s" % (Time.get_ticks_msec() / 1000.0))
	_patrol = Game.patrol
	_world = Net._world
	_world.command("dive")
	_eye.near = 0.03
	add_child(_twin)
	by.screen.own_world_3d = false
	by.screen.world_3d = get_tree().root.world_3d
	by.screen.add_child(_eye)
	_glow.omni_range = 1.6
	_glow.shadow_enabled = true
	add_child(_glow)
	_eye.make_current()
	by.screen.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for i in int(FPS * (30.0 if not OS.has_environment("PEEK") else 8.0)):      # under water, the crew at their work and the boat steady
		await get_tree().process_frame
	_world.boat.depth = 40.0
	_world.boat.depth_order = 40.0
	for shot in shots:
		await _shoot(shot, SHOTS[shot])
	print("TEASER inside done")


func _shoot(shot: String, plan: Dictionary) -> void:
	seed(hash(shot))
	_film.screen.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_glow.visible = plan.has("glow")
	if _glow.visible:
		_glow.position = plan.glow[0]
		_glow.light_color = plan.glow[1]
		_glow.light_energy = plan.glow[2]
	_world.command("lighting", {"mode": plan.light})
	for id: String in _world.boat.compartments:
		var c: Dictionary = _world.boat.compartments[id]
		c.water = 0.0
		c.leak = 0.0
		c.fire = 0.0
		c.smoke = 0.0
	for i in 60 if not OS.has_environment("PEEK") else 10:
		_hold(plan)
		_place(plan, 0.0, 0.0)
		await get_tree().process_frame
	_film.screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for i in 40:                   # one new lamp is lit each frame, and the reflections follow
		_hold(plan)
		_place(plan, 0.0, 0.0)
		await RenderingServer.frame_post_draw
	if OS.has_environment("PEEK"):      # one picture of each, to choose where the camera stands
		_place(plan, 0.0, 0.5)
		await _film.keep(shot, 6)
		print("TEASER ", shot)
		return
	_blow = 0.0
	var blows: Array = plan.get("blows", [])
	for i in int(plan.s * FPS):
		var t := i / FPS
		for at: float in blows:
			if int(at * FPS) == i:
				_blow = 1.0
				_world.raise("charge_explosion", "warning", "", {"bearing_deg": 70.0, "distance_m": 22.0, "above_m": 4.0, "shock": 0.9})
		_blow *= 0.93
		_hold(plan)
		_place(plan, t, t / float(plan.s))
		await _film.keep(shot, i)
	print("TEASER ", shot)


## The room stays as the shot wants it.
func _hold(plan: Dictionary) -> void:
	for id: String in plan.get("rooms", {}):
		var c: Dictionary = _world.boat.compartments[id]
		for key: String in plan.rooms[id]:
			if key == "water_share":
				for room: Dictionary in _world.boat.spec().compartments:
					if room.id == id:
						c.water = float(room.volume_t) * float(plan.rooms[id][key])
			else:
				c[key] = plan.rooms[id][key]
	_world.boat.hull = 1.0
	_world.boat.alive = true


func _place(plan: Dictionary, t: float, f: float) -> void:
	var from: Vector3
	var at: Vector3
	from = (plan.from[0] as Vector3).lerp(plan.from[1], smoothstep(-0.2, 1.2, f))
	at = (plan.at[0] as Vector3).lerp(plan.at[1], smoothstep(-0.2, 1.2, f))
	from += _film.hand(t, 0.04) + _film.hand(t * 16.0, 0.14 * _blow)
	at += _film.hand(t + 4.0, 0.06) + _film.hand(t * 16.0 + 8.0, 0.45 * _blow)
	_eye.look_at_from_position(from, at)
	_eye.fov = plan.get("fov", 50.0)
	_twin.global_transform = _eye.global_transform
	_twin.fov = _eye.fov
	_twin.make_current()
