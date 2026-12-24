class_name DamageView
extends Node3D
## Flooding, leaks, fire, smoke and shaken-down paint inside the boat, as the rules report them.
## Add the scene next to the interior and call setup(interior). It then follows Net by itself. While nothing is wrong
## it holds no pictures and does no work each frame.

const SETTLE_S := 2.2      ## how long water takes to find its new level after the boat has tilted

var rooms: BoatRooms
var _spots: DamageSpots
var _order: Array[Dictionary] = []      ## compartments from the bow: {id, spot, door (opening to the next one aft, or null)}
var _sick: Dictionary = {}              ## compartment id -> DamageRoom
var _boat: Dictionary = {}
var _doors_shut: Dictionary = {}
var _tilt := Vector2.ZERO
var _swing := Vector2.ZERO
var _murk: MeshInstance3D
var _net: Node
var _fresh := true                      ## nothing shown yet: the first figures are taken as they stand


func _init() -> void:
	set_process(false)
	add_to_group("damage_view")


func setup(interior: Node3D) -> void:
	rooms = interior.get_node_or_null("Rooms") as BoatRooms
	if rooms == null:
		return
	var path := "res://assets/damage/spots/%s.tres" % interior.scene_file_path.get_base_dir().get_file()
	_spots = load(path if ResourceLoader.exists(path) else "res://assets/damage/spots/t_class.tres")
	_order.clear()
	for c in rooms.compartments:
		var way: Variant = null
		for o in rooms.openings:
			if absf(float(o.z) - float(c.z)) < 0.4:
				way = o
		_order.append({"id": c.name, "spot": _spots.rooms[c.name], "way": way})
	for t in rooms.towers:
		_order.append({"id": t.name, "way": null, "spot": {"z0": t.z - 0.75, "z1": t.z + 0.75, "x": t.x, "floor": t.floor + 0.03, "ceiling": t.floor + 1.95, "jets": [], "drips": [], "fires": [], "tower": t}})
	_net = get_node_or_null("/root/Net")
	for id: String in _sick:
		_sick[id].queue_free()
	_sick.clear()
	_fresh = true
	if _net and _net.has_signal("snapshot_changed"):
		if not _net.snapshot_changed.is_connected(_on_snapshot):
			_net.snapshot_changed.connect(_on_snapshot)
			_net.sim_event.connect(_on_event)
		_on_snapshot()


func _on_snapshot() -> void:
	if is_instance_valid(rooms) and _net.snapshot.has("damage"):
		show_damage(_net.snapshot.damage, _net.snapshot.get("boat", {}), _fresh)
		_fresh = false


## The same figures as snapshot.damage and snapshot.boat. at_once skips the rising of the water, for a loaded game.
func show_damage(damage: Dictionary, boat: Dictionary, at_once: bool = false) -> void:
	_boat = boat
	_doors_shut = damage.get("doors", {})
	var tower_wet := 0.0
	for c: Dictionary in damage.get("compartments", []):
		if c.id == "conning_tower":
			tower_wet = float(c.get("water", 0.0))
	for c: Dictionary in damage.get("compartments", []):
		var pour := 0.0
		for t in rooms.towers:
			if t.on == c.id and tower_wet > 0.01 and rooms.is_open(t.door):
				pour = 1.0
		var ill: bool = float(c.get("water", 0.0)) > 0.001 or float(c.get("leak_tps", 0.0)) > 0.0 or float(c.get("fire", 0.0)) > 0.0 or float(c.get("smoke", 0.0)) > 0.004 or pour > 0.0
		if ill and not _sick.has(c.id):
			_open(c.id)
		if _sick.has(c.id):
			var room: DamageRoom = _sick[c.id]
			room.take(c, at_once)
			room.pour = pour
	if at_once:
		_tilt = _level_tilt()
	set_process(not _sick.is_empty())


func _open(id: String) -> void:
	for o in _order:
		if o.id == id:
			var room := DamageRoom.new()
			var spot: Dictionary = o.spot.duplicate()
			for t in rooms.towers:
				if t.on == id:
					spot.hatch = Vector2(t.x, t.z)
			room.setup(id, spot)
			add_child(room)
			_sick[id] = room
			return


func _on_event(e: Dictionary) -> void:
	match e.get("type", ""):
		"charge_explosion":
			blow(float(e.get("shock", 0.0)))
		"battery_explosion":
			blow(1.0)


## A blow to the hull, 0..1. Only rooms in view show it.
func blow(shock: float) -> void:
	_swing += Vector2(randf_range(-1.0, 1.0), randf_range(-0.4, 0.4)) * 0.12 * shock
	if shock < 0.12 or not is_instance_valid(rooms):
		return
	for o in _order:
		if o.spot.has("tower") or not _in_view(o):
			continue
		if _sick.has(o.id):
			(_sick[o.id] as DamageRoom).jolt(shock)
		else:
			var passing := DamageRoom.new()
			passing.setup(o.id, o.spot)
			add_child(passing)
			passing.jolt(shock)
			get_tree().create_timer(6.0).timeout.connect(passing.queue_free)


## Height of the flood water at a place in the boat, tilt included, in the interior's own measure, or -INF where the plates are dry.
func water_top(at: Vector3) -> float:
	if _sick.is_empty() or not is_instance_valid(rooms):
		return -INF
	var room: DamageRoom = _sick.get(rooms.compartment_at(at))
	if room == null:
		return -INF
	var h := room.height_at(at.x, at.z)
	return h if h > room.spot.floor else -INF


## Someone's legs move through the water here: rings and a little foam. Call it while they move; it fades by itself.
func wade(at: Vector3, speed_mps: float) -> void:
	if water_top(at) > -INF:
		(_sick[rooms.compartment_at(at)] as DamageRoom).wade(at.x, at.z, speed_mps / 1.5)


## Where the biggest fire burns in a room, or Vector3.INF. In the interior's own measure, like leak_at.
func fire_at(compartment: String) -> Vector3:
	var room: DamageRoom = _sick.get(compartment)
	return room.fire_place() if room else Vector3.INF


## Where water spurts in, hardest first. The first two are the flanges that can be tightened.
func leak_at(compartment: String) -> Array[Vector3]:
	var room: DamageRoom = _sick.get(compartment)
	var none: Array[Vector3] = []
	return room.leak_places() if room else none


## How a level surface lies in a boat that is drawn upright: rise for each metre to starboard and aft.
func _level_tilt() -> Vector2:
	return Vector2(tan(deg_to_rad(clampf(_boat.get("roll_deg", 0.0), -35.0, 35.0))), tan(deg_to_rad(clampf(_boat.get("pitch_deg", 0.0), -35.0, 35.0))))


func _in_view(o: Dictionary) -> bool:
	for id: String in rooms._seen:
		if o.spot.has("tower") or id == "conning_tower":
			if id == o.id:
				return true
			continue
		var from := -1e4
		var to := 1e4
		for way in rooms.openings:
			if way.b == id:
				from = way.z
			if way.a == id:
				to = way.z
		if o.spot.z1 > from + 0.1 and o.spot.z0 < to - 0.1:
			return true
	return false


func _process(delta: float) -> void:
	if not is_instance_valid(rooms):
		return
	delta = minf(delta, 0.1)
	# Water in a tilting hull swings past its level and back.
	var pull := (_level_tilt() - _tilt) * pow(TAU / SETTLE_S, 2.0) - _swing * 1.6
	_swing += pull * delta
	_tilt += _swing * delta
	for i in _order.size():
		var o := _order[i]
		if not _sick.has(o.id):
			continue
		var room: DamageRoom = _sick[o.id]
		room.tilt = _tilt
		room.stir = lerpf(room.stir, clampf(_swing.length() * 6.0 + room.leak * 3.0 + room.pour, 0.0, 1.0), 0.05)
		if not o.spot.has("tower"):
			var fore := _join(i - 1, room, o.spot.z0) if i > 0 else Vector3(0, 1, room.smoke)
			var aft := _join(i, room, o.spot.z1) if i < rooms.compartments.size() - 1 else Vector3(0, 1, room.smoke)
			room.joins = Vector4(fore.x, aft.x, fore.y, aft.y)
			room.next_smoke = Vector3(fore.z, aft.z, minf(1.6, room.length_m() * 0.45))
		room.step(delta, _in_view(o))
		if room.is_quiet():
			room.queue_free()
			_sick.erase(o.id)
	_look_through_water()
	if _sick.is_empty():
		set_process(false)


## What passes between compartment n and the next one aft at z: how much higher the water stands at the join than in this room,
## how far in the slope reaches, and the smoke there.
func _join(n: int, room: DamageRoom, z: float) -> Vector3:
	var way: Variant = _order[n].way
	var share := 1.0 if way == null else rooms.how_open(way.door) if way.door != "" else 1.0
	var other := n + 1 if _order[n].id == String(room.name) else n
	if share < 0.02:
		return Vector3(0, 1, room.smoke)
	var next: DamageRoom = _sick.get(_order[other].id)
	var reach := 0.5 if way != null else 1.4
	if next == null:
		return Vector3(-0.0, reach, room.smoke * (1.0 - 0.5 * share))
	var mine: float = room.level + _tilt.y * (z - (room.spot.z0 + room.spot.z1) * 0.5)
	var theirs: float = next.level + _tilt.y * (z - (next.spot.z0 + next.spot.z1) * 0.5)
	return Vector3((theirs - mine) * 0.5, reach, lerpf(room.smoke, (room.smoke + next.smoke) * 0.5, share))


## With the eye under the surface everything but the nearest things is lost.
func _look_through_water() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or rooms == null:
		return
	var eye := rooms.to_local(camera.global_position)
	var over := water_top(eye) - eye.y
	var under := over > -0.08
	if under and _murk == null:
		_murk = MeshInstance3D.new()
		var q := QuadMesh.new()
		_murk.mesh = q
		var m := ShaderMaterial.new()
		m.shader = preload("res://assets/damage/murk.gdshader")
		m.render_priority = 100
		_murk.material_override = m
		_murk.extra_cull_margin = 16000.0
		add_child(_murk)
	if _murk:
		_murk.visible = under
		_murk.global_position = camera.global_position - camera.global_basis.z
		(_murk.material_override as ShaderMaterial).set_shader_parameter("line", over)
