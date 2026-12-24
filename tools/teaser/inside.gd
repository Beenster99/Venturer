extends Node
## The shots inside the boat, filmed in a real patrol with the crew at their posts.
## Places are in the boat's own measure: bow -Z, starboard +X, the deck of the control room at 0.

const FPS := 24.0
## light, then the camera's path (from, to) and what it looks at (from, to), field, and the state of the compartments.
const SHOTS := {
	"control": {"s": 3.0, "light": "red", "from": [Vector3(0.35, 1.62, 6.6), Vector3(0.25, 1.55, 4.9)], "at": [Vector3(-0.35, 1.35, 0.0), Vector3(-0.4, 1.3, -1.0)], "fov": 52.0},
	"listening": {"s": 2.0, "light": "red", "station": "hydrophone"},
	"firing": {"s": 1.4, "light": "red", "station": "torpedo"},
	"shaken": {"s": 1.5, "light": "white", "from": [Vector3(0.3, 1.5, 5.6), Vector3(0.3, 1.45, 5.3)], "at": [Vector3(-0.3, 1.3, 0.0), Vector3(-0.3, 1.3, 0.0)], "fov": 62.0, "blows": [0.2], "rooms": {"control_room": {"leak": 0.5, "water": 4.0}}},
	"burning": {"s": 1.1, "light": "white", "from": [Vector3(0.0, 1.55, 11.2), Vector3(0.0, 1.5, 11.9)], "at": [Vector3(0.0, 1.0, 18.0), Vector3(0.0, 1.0, 18.0)], "fov": 62.0, "blows": [0.3], "rooms": {"engine_room": {"fire": 0.65, "smoke": 0.25}}},
	"flooding": {"s": 1.2, "light": "white", "from": [Vector3(0.1, 1.5, -10.2), Vector3(0.1, 1.45, -10.6)], "at": [Vector3(0.0, 0.8, -15.0), Vector3(0.0, 0.8, -15.0)], "fov": 64.0, "blows": [0.4], "rooms": {"messes": {"leak": 1.2, "water_share": 0.22}}},
}

var _eye := Camera3D.new()        # films
var _twin := Camera3D.new()       # tells the boat which rooms are in view
var _patrol: Node3D
var _world: SimWorld
var _film: Node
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
	_eye.make_current()
	for i in int(FPS * 30.0):      # under water, the crew at their work and the boat steady
		await get_tree().process_frame
	_world.boat.depth = 40.0
	_world.boat.depth_order = 40.0
	for shot in shots:
		await _shoot(shot, SHOTS[shot])
	print("TEASER inside done")


func _shoot(shot: String, plan: Dictionary) -> void:
	seed(hash(shot))
	_world.command("lighting", {"mode": plan.light})
	for id: String in _world.boat.compartments:
		var c: Dictionary = _world.boat.compartments[id]
		c.water = 0.0
		c.leak = 0.0
		c.fire = 0.0
		c.smoke = 0.0
	for i in 60:
		_hold(plan)
		_place(plan, 0.0, 0.0)
		await get_tree().process_frame
	for i in 40:                   # one new lamp is lit each frame, and the reflections follow
		_hold(plan)
		_place(plan, 0.0, 0.0)
		await RenderingServer.frame_post_draw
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
	if plan.has("station"):
		var post := _patrol.get_node("Interior").find_child("Stn_" + str(plan.station), true, false) as Node3D
		var g := post.global_transform
		# Over the shoulder of the man at the work, drifting in.
		from = g * Vector3(0.75 - 0.12 * f, 1.5, 0.75 - 0.1 * f)
		at = g * Vector3(-0.1, 1.28, -0.35)
	else:
		from = (plan.from[0] as Vector3).lerp(plan.from[1], smoothstep(-0.2, 1.2, f))
		at = (plan.at[0] as Vector3).lerp(plan.at[1], smoothstep(-0.2, 1.2, f))
	from += _film.hand(t, 0.04) + _film.hand(t * 16.0, 0.14 * _blow)
	at += _film.hand(t + 4.0, 0.06) + _film.hand(t * 16.0 + 8.0, 0.45 * _blow)
	_eye.look_at_from_position(from, at)
	_eye.fov = plan.get("fov", 50.0)
	_twin.global_transform = _eye.global_transform
	_twin.fov = _eye.fov
	_twin.make_current()
