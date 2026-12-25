extends Node3D
## Everyone aboard: the player at this computer, their friends, and the sailors who fill the empty places.

const PLAYER := preload("res://player/player.tscn")
const EMPTY_FOR := 5.0     ## seconds before a sailor comes back to a place a player has left

var player: LocalPlayer
var stations: Node
var _friends := {}      # peer id -> CrewFigure
var _sailors: Array = []      # [CrewFigure, station]
var _empty_for := {}         # station -> seconds without a player
var _softness := {}          # peer id -> decibels, for voices
var _unwatched := 0.0        # seconds a raised periscope has had no player at it
var _watch_wait := 0.0
var _watch: WatchBill
var _light_gunner: CrewBody        # the sailor at the light gun, while there is one
var _rooms: Node3D            # BoatRooms, when the whole boat is here
var _spawns: Array[Transform3D] = []


func _ready() -> void:
	stations = get_parent().get_node_or_null("Stations")
	var interior := get_parent().get_node_or_null("Interior") as Node3D
	if interior != null:
		_find_spawns(interior)
	if _spawns.is_empty():
		_spawns.append(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 1.5)))
	player = PLAYER.instantiate()
	player.stations = stations
	add_child(player)
	player.place(_spawns[_my_place() % _spawns.size()])
	if interior != null and stations != null:
		_post_sailors(interior)
		if interior.has_node("Rooms"):
			_rooms = interior.get_node("Rooms")
			RoomState.rooms = _rooms
			_watch = WatchBill.new()
			_watch.name = "WatchBill"
			add_child(_watch)
			var starts: Array[Vector3] = []
			starts.assign(_spawns.map(func(t: Transform3D) -> Vector3: return t.origin))
			_settle_in(starts)
	Net.roster_changed.connect(_refresh)
	Net.pose_received.connect(_on_pose)
	Net.sim_event.connect(_on_event)
	_refresh()
	_change_places(0.0, true)


func _settle_in(starts: Array[Vector3]) -> void:
	await _watch.board(stations, starts)
	if is_inside_tree():
		_watch.find_berths(_sailors.map(func(post: Array) -> CrewFigure: return post[0]))


func rescue(who: LocalPlayer) -> void:
	who.place(_spawns[0])


## Somebody's head has been under water too long: his shipmates haul him out to the nearest dry floor.
func haul_out(who: LocalPlayer) -> void:
	var to := _watch._dry_place(who.global_position) if _watch != null else Vector3.INF
	if to == Vector3.INF:
		return
	who.place(Transform3D(Basis(Vector3.UP, who.yaw), to + Vector3.UP * 0.05))
	Net.notice.emit("Your shipmates hauled you out of the water.")


func _find_spawns(node: Node) -> void:
	for marker: Marker3D in node.find_children("Spawn_*", "Marker3D", true, false):
		_spawns.append(marker.global_transform)


## A sailor at every working place in the room. Each belongs to the station whose controls are in front of him.
func _post_sailors(interior: Node3D) -> void:
	var places: Array[Marker3D] = []
	places.assign(interior.find_children("Crew_*", "Marker3D", true, false))
	var covered := {}
	var orders := []
	for marker in places:
		var work := _work_at(marker.global_transform, "")
		var station: String = work[0].entry.station if not work.is_empty() else ""
		covered[station] = true
		orders.append([marker, station, work])
	for station in Net.STATIONS:
		var marker: Marker3D = stations.marker_for(station)
		if not covered.has(station) and marker != null:
			orders.append([marker, station, _work_at(marker.global_transform, station)])
	if orders.is_empty():
		return
	# The way out: a marker named Door if the room has one, otherwise past the furthest place people start from.
	var door := interior.find_child("Door", true, false) as Node3D
	var aft: Transform3D = _spawns.reduce(func(a: Transform3D, b: Transform3D) -> Transform3D: return a if a.origin.z > b.origin.z else b)
	var way_out := door.global_position if door != null else aft.origin + Vector3(0.0, 0.0, CrewFigure.TO_DOOR)
	for i in orders.size():
		var at: Transform3D = orders[i][0].global_transform
		var stance: String = orders[i][0].get_meta("pose", "sit" if orders[i][0].get_meta("eye_height", 1.62) < 1.4 else "stand")
		var sailor := CrewFigure.new()
		add_child(sailor)
		sailor.stand_at(at, stance, CrewLooks.SAILORS[i % CrewLooks.SAILORS.size()], orders[i][2], way_out, _spawns[0].origin.x)
		_sailors.append([sailor, orders[i][1]])


## Controls a man at this place would work, nearest first. With no station named, the nearest control decides it.
func _work_at(at: Transform3D, station: String) -> Array[BoatControl]:
	var centre := at * Vector3(0.0, 1.05, -0.6)
	var found: Array[BoatControl] = []
	for control: BoatControl in stations.controls.values():
		if control.usable() and not str(control.entry.station).is_empty() and control.entry.kind != "surface" \
				and control.part.global_position.distance_to(centre) < 1.0:
			found.append(control)
	found.sort_custom(func(a: BoatControl, b: BoatControl) -> bool:
		return a.part.global_position.distance_squared_to(centre) < b.part.global_position.distance_squared_to(centre))
	if station.is_empty() and not found.is_empty():
		station = found[0].entry.station
	return found.filter(func(c: BoatControl) -> bool: return c.entry.station == station)


func _my_place() -> int:
	var roster := Net.get_roster()
	for i in roster.size():
		if roster[i].is_local:
			return i
	return 0


func _refresh() -> void:
	var here := {}
	var roster := Net.get_roster()
	for i in roster.size():
		var seat: Dictionary = roster[i]
		if not seat.connected or seat.is_local:
			continue
		here[seat.peer_id] = true
		if not _friends.has(seat.peer_id):
			var figure := CrewFigure.new()
			add_child(figure)
			figure.become_player(seat.name, seat.peer_id, CrewLooks.PLAYERS[i % CrewLooks.PLAYERS.size()])
			figure.place(_spawns[i % _spawns.size()])
			_friends[seat.peer_id] = figure
		(_friends[seat.peer_id] as CrewFigure).player_name = seat.name
	for id: int in _friends.keys():
		if not here.has(id):
			_friends[id].queue_free()
			_friends.erase(id)
			if stations != null:
				stations.friend_at(id, null)


func _process(delta: float) -> void:
	_change_places(delta, false)
	_hear_friends(delta)
	_watch_wait -= delta
	if _watch_wait <= 0.0:
		_watch_wait = 1.0
		_keep_the_target_in_sight()
	_draw_only_who_can_be_seen()
	_tell_who_comes()
	_turn_the_guns(delta)
	var at_the_gun := _gun_crew()
	if at_the_gun != null:
		at_the_gun.step(delta, Net.snapshot)


## A gun that a player has turns as he turns it. The sailors turn the deck gun themselves; the light gun goes back to its rest.
func _turn_the_guns(delta: float) -> void:
	var outside: Node3D = stations.bridge.people() if stations != null else null
	for id: String in ["deck", "light"]:
		var mount := GunMount.of(outside, id)
		if mount == null:
			continue
		var now := Gunner.state(id)
		if player.gunner.gun == id:
			mount.lay(player.gunner.train, player.gunner.barrel(), true)
		elif Gunner.holder(id) != 0 or id == "light" and now.get("crewed", false):
			var ease := 1.0 - exp(-delta * 9.0)
			mount.lay(mount.train + SimUnits.wrap180(now.train_deg - mount.train) * ease, lerpf(mount.elevation, now.elevation_deg, ease), true)
		elif id == "light":
			mount.lay(mount.train + clampf(SimUnits.wrap180(mount.rest_deg - mount.train), -40.0 * delta, 40.0 * delta), move_toward(mount.elevation, 0.0, 25.0 * delta))
		else:
			mount.lay(-rad_to_deg(mount.node.rotation.y), move_toward(mount.elevation, 3.0 if Net.snapshot.get("weapons", {}).get("gun", {}).get("firing", false) else 0.0, 4.0 * delta))
		if mount.step(delta, now) > 0 and player.gunner.gun == id:
			player.feel_the_gun()
		if id == "light":
			_man_the_light_gun(outside, mount, now, delta)


## A sailor stands behind the light gun while the boat's own men work it.
func _man_the_light_gun(outside: Node3D, mount: GunMount, now: Dictionary, delta: float) -> void:
	var wanted: bool = now.get("crewed", false) and Gunner.holder("light") == 0
	if not wanted:
		if is_instance_valid(_light_gunner):
			_light_gunner.queue_free()
		_light_gunner = null
		return
	if not is_instance_valid(_light_gunner):
		_light_gunner = CrewBody.new()
		outside.add_child(_light_gunner)
		_light_gunner.dress("leading_seaman")
	var at := mount.gunner(outside)
	_light_gunner.position = at
	_light_gunner.upright = Basis(Vector3.UP, -deg_to_rad(mount.train))
	_light_gunner.basis = _light_gunner.upright
	_light_gunner.look_pitch = deg_to_rad(mount.elevation)
	_light_gunner.stoop_more = 0.14
	_light_gunner.hands = mount.grips()
	if now.get("firing", false):
		_light_gunner.shake(0.02, Vector2.ZERO)
	_light_gunner.move(delta)


## Sailors step aside for whoever comes through: you, or a friend.
func _tell_who_comes() -> void:
	CrewFigure.passers = [[player.global_position, Vector3(player.velocity.x, 0.0, player.velocity.z)]]
	for friend: CrewFigure in _friends.values():
		CrewFigure.passers.append([friend.position, friend.going])
	CrewFigure.standing.clear()
	for one: CrewFigure in (_watch.hands if _watch != null else [] as Array[CrewFigure]) + _sailors.map(func(post: Array) -> CrewFigure: return post[0]):
		CrewFigure.standing[one] = true


func _draw_only_who_can_be_seen() -> void:
	if _rooms == null:
		return
	var seen: Dictionary = _rooms.rooms_seen(_rooms.to_local(player.camera.global_position))
	var people: Array = _friends.values() + _watch.hands + _sailors.map(func(post: Array) -> CrewFigure: return post[0])
	for one: CrewFigure in people:
		var room: String = "conning_tower" if one.position.y > 1.2 else _rooms._room_at(one.position + Vector3.UP)
		one.hide_from_view(not seen.has(room) and one.position.y < 4.2)


## A friend's voice is always clear. Through shut doors it only drops a little, so that distance can be felt.
func _hear_friends(delta: float) -> void:
	for id: int in _friends:
		var away: float = Audio.carry(_friends[id].position + Vector3.UP * CrewFigure.EYE_M).db
		_softness[id] = move_toward(_softness.get(id, 0.0), clampf(away * 0.3, -6.0, 0.0), delta * 9.0)
		Net.voice.set_softer(id, _softness[id])


## A player who leaves a raised periscope hands it to a sailor, who follows the marked ship and calls fresh marks.
## So one person can work the torpedo board while the periscope stays on her. Lowering it is still theirs to order.
func _keep_the_target_in_sight() -> void:
	var scope: Dictionary = Net.snapshot.get("periscope", {})
	var target: Variant = Net.snapshot.get("solution", {}).get("contact")
	var manned: bool = player.mode == LocalPlayer.Mode.PERISCOPE \
		or _friends.values().any(func(f: CrewFigure) -> bool: return f.present().get("mode", 0) == LocalPlayer.Mode.PERISCOPE)
	_unwatched = 0.0 if manned or not scope.get("usable", false) or target == null else _unwatched + 1.0
	if not Net.is_host() or _unwatched < 3.0:
		return
	for c: Dictionary in Net.snapshot.contacts:
		if c.id == target:
			Net.sailor_order("periscope_train", {"bearing_deg": fposmod(c.bearing_deg, 360.0)})
	if scope.get("on_contact") == target and fmod(_unwatched, 15.0) < 1.0:
		Net.sailor_order("observe")




## Sailors make way at once for a player, and come back when nobody has worked their station for a while.
func _change_places(delta: float, at_once: bool) -> void:
	for station in Net.STATIONS:
		_empty_for[station] = _empty_for.get(station, EMPTY_FOR) + delta if Net.station_holder(station).is_empty() else 0.0
	for post: Array in _sailors:
		var empty: float = _empty_for.get(post[1], EMPTY_FOR)
		var unfit := not at_once and RoomState.is_bad((post[0] as CrewFigure).post_at(), true)
		if empty == 0.0 or empty >= EMPTY_FOR or unfit:
			post[0].hurrying = unfit
			post[0].opens_doors = post[0].opens_doors or unfit
			post[0].relieve(empty == 0.0 or unfit, at_once)


func _on_pose(peer_id: int, data: PackedByteArray) -> void:
	var pose := CrewPose.unpack(data)
	if pose.is_empty() or not _friends.has(peer_id):
		return
	var hand := Vector3.INF
	if stations != null and pose.mode != LocalPlayer.Mode.GUN and pose.control >= 0 and pose.control < stations.controls.size():
		hand = stations.controls.values()[pose.control].part.global_position
	if stations != null:
		stations.friend_at(peer_id, stations.controls.values()[pose.control] if hand != Vector3.INF and pose.mode == LocalPlayer.Mode.HOLD else null)
	var figure: CrewFigure = _friends[peer_id]
	var home: Node = self
	if stations != null and (pose.mode == LocalPlayer.Mode.GUN or pose.at.y + CrewFigure.EYE_M > stations.bridge.head_out_m) and stations.bridge.people() != null:
		home = stations.bridge.people()
		hand = Vector3.INF
	if figure.get_parent() != home:
		figure.reparent(home, false)
	figure.follow(pose, hand)


## Loose things slide with the boat and jump with a near miss.
func _on_event(event: Dictionary) -> void:
	if event.get("type") == "gun_fired" and event.get("by", "us") == "us" and _gun_crew() != null:
		_gun_crew().fired(event.get("bearing_deg", 0.0))
		GunMount.of(stations.bridge.people(), "deck").fired()
	if event.get("type") != "charge_explosion":
		return
	var shock: float = event.get("shock", 0.0)
	var way := Basis(Vector3.UP, -deg_to_rad(event.get("bearing_deg", 0.0) - Net.snapshot.get("boat", {}).get("heading_deg", 0.0))) * Vector3.FORWARD
	for post: Array in _sailors:
		post[0].feel(shock, way)
	if _watch != null:
		for man in _watch.hands:
			man.feel(shock, way)
	for body in get_tree().get_nodes_in_group("loose"):
		if body is RigidBody3D:
			body.apply_central_impulse(Vector3(randf_range(-1, 1), randf_range(0.5, 1.6), randf_range(-1, 1)) * body.mass * shock * 2.5)


func _gun_crew() -> GunCrew:
	return GunCrew.of(stations.bridge.people()) if stations != null and stations.bridge != null else null


func _physics_process(_delta: float) -> void:
	var boat: Dictionary = Net.snapshot.get("boat", {})
	var down := (Basis(Vector3.RIGHT, deg_to_rad(boat.get("pitch_deg", 0.0)))
		* Basis(Vector3.BACK, -deg_to_rad(boat.get("roll_deg", 0.0)))).inverse() * Vector3.DOWN
	PhysicsServer3D.area_set_param(get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY_VECTOR, down)


func _exit_tree() -> void:
	PhysicsServer3D.area_set_param(get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY_VECTOR, Vector3.DOWN)
