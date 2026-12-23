extends Node3D
## Everyone aboard: the player at this computer, their friends, and the sailors who fill the empty places.

const PLAYER := preload("res://player/player.tscn")

var player: LocalPlayer
var stations: Node
var _friends := {}      # peer id -> CrewFigure
var _stand_ins := {}    # station -> CrewFigure
var _spawns: Array[Transform3D] = []


func _ready() -> void:
	stations = get_parent().get_node_or_null("Stations")
	var interior := get_parent().get_node_or_null("Interior")
	if interior != null:
		_find_places(interior)
	if _spawns.is_empty():
		_spawns.append(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 1.5)))
	player = PLAYER.instantiate()
	player.stations = stations
	add_child(player)
	player.place(_spawns[_my_place() % _spawns.size()])
	Net.roster_changed.connect(_refresh)
	Net.pose_received.connect(_on_pose)
	Net.sim_event.connect(_on_event)
	_refresh()


func rescue(who: LocalPlayer) -> void:
	who.place(_spawns[0])


func _find_places(node: Node) -> void:
	if node is Marker3D:
		if node.name.begins_with("Spawn_"):
			_spawns.append(node.global_transform)
		elif node.name.begins_with("Crew_"):
			var sailor := CrewFigure.new()
			add_child(sailor)
			sailor.stand_at(node.global_transform, str(node.get_meta("pose", "stand")), node.name.hash())
	for child in node.get_children():
		_find_places(child)


func _my_place() -> int:
	var roster := Net.get_roster()
	for i in roster.size():
		if roster[i].is_local:
			return i
	return 0


func _refresh() -> void:
	var here := {}
	var manned := []
	for seat: Dictionary in Net.get_roster():
		if not seat.connected:
			continue
		manned.append(seat.station)
		if seat.is_local:
			continue
		here[seat.peer_id] = true
		if not _friends.has(seat.peer_id):
			var figure := CrewFigure.new()
			add_child(figure)
			figure.become_player(seat.name, seat.peer_id)
			figure.place(_spawns[_friends.size() % _spawns.size()])
			_friends[seat.peer_id] = figure
		(_friends[seat.peer_id] as CrewFigure).player_name = seat.name
	for id: int in _friends.keys():
		if not here.has(id):
			_friends[id].queue_free()
			_friends.erase(id)
	if stations == null:
		return
	for station in Net.STATIONS:
		var wanted := station not in manned and stations.marker_for(station) != null
		if wanted and not _stand_ins.has(station):
			var figure := CrewFigure.new()
			add_child(figure)
			var spot: Marker3D = stations.marker_for(station)
			figure.stand_at(spot.global_transform, "sit" if spot.get_meta("eye_height", 1.62) < 1.4 else "stand", station.hash(), true)
			_stand_ins[station] = figure
		elif not wanted and _stand_ins.has(station):
			_stand_ins[station].queue_free()
			_stand_ins.erase(station)


func _on_pose(peer_id: int, data: PackedByteArray) -> void:
	var pose := CrewPose.unpack(data)
	if pose.is_empty() or not _friends.has(peer_id):
		return
	var hand := Vector3.INF
	if stations != null and pose.control >= 0 and pose.control < stations.controls.size():
		hand = stations.controls.values()[pose.control].part.global_position
	_friends[peer_id].follow(pose, hand)


## Loose things slide with the boat and jump with a near miss.
func _on_event(event: Dictionary) -> void:
	if event.get("type") != "charge_explosion":
		return
	var shock: float = event.get("shock", 0.0)
	for body in get_tree().get_nodes_in_group("loose"):
		if body is RigidBody3D:
			body.apply_central_impulse(Vector3(randf_range(-1, 1), randf_range(0.5, 1.6), randf_range(-1, 1)) * body.mass * shock * 2.5)


func _physics_process(_delta: float) -> void:
	var boat: Dictionary = Net.snapshot.get("boat", {})
	var down := (Basis(Vector3.RIGHT, deg_to_rad(boat.get("pitch_deg", 0.0)))
		* Basis(Vector3.BACK, -deg_to_rad(boat.get("roll_deg", 0.0)))).inverse() * Vector3.DOWN
	PhysicsServer3D.area_set_param(get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY_VECTOR, down)


func _exit_tree() -> void:
	PhysicsServer3D.area_set_param(get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY_VECTOR, Vector3.DOWN)
