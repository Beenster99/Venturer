class_name WatchBill
extends Node3D
## The sailors outside the control room: those on watch at the engines, motors and tubes, and the hands who go wherever
## the boat needs them. Where they are follows from the boat's state, so every player sees them at the same work.

## Where each man belongs when nothing calls him, by the control in front of him, and how he is dressed.
const WATCHES := [["diesel_port", "stoker"], ["diesel_starboard", "leading_stoker"], ["main_breaker", "electrician"], ["tube_drain_3", "torpedoman"],
	["reload_tackle", "leading_torpedoman"], ["leak_messes_1", "cook"], ["steering_change", "messenger"]]
## The fitting to work at when equipment in a compartment is being mended.
const MENDING := {"tubes": "tube_door_4", "fore_planes": "leak_stowage_1", "battery": "leak_messes_2", "hydrophone": "battery_vent",
	"diesels": "diesel_port", "motors": "motor_starboard", "steering": "steering_change", "after_planes": "after_planes_hand"}
## Where men from the control room go when a player relieves them, by the nearest fitting.
const OFF_WATCH := ["leak_control_room_2", "telephone_control_room", "leak_wardroom_1", "leak_wardroom_2", "leak_control_room_1", "leak_messes_2",
	"extinguisher_messes", "telephone_messes", "leak_stowage_2", "extinguisher_stowage"]
const LOOK_AGAIN_S := 1.0

var plan := DeckPlan.new()
var hands: Array[CrewFigure] = []

var _stations: Node
var _home: Array[Dictionary] = []      # for each hand, {id, at}
var _doing: Array[String] = []          # for each hand, the job he is at, or ""
var _spots := {}                        # control id -> where to stand
var _sheltering: Array[bool] = []       # for each hand, whether he has left a room that is not fit to stand in
var _off_duty: Array[CrewFigure] = []   # the control room's men, who have berths elsewhere
var _refuges: Array[Vector3] = []       # places to stand in every room
var _wait := 0.0


func board(stations: Node, starts: Array[Vector3]) -> void:
	_stations = stations
	await get_tree().physics_frame
	await get_tree().physics_frame
	await plan.survey(get_world_3d(), starts, stations)
	if not is_inside_tree():
		return
	var taken: Array[Vector3] = []
	for watch: Array in WATCHES:
		if not stations.controls.has(watch[0]):
			continue
		var part: Vector3 = stations.controls[watch[0]].part.global_position
		var at := _place_in(RoomState.name_at(Vector3(part.x, 0.0, part.z)), part, taken, 0.5, 1.9, true)
		if at == Vector3.INF:
			continue
		taken.append(at)
		_spots[watch[0]] = at
		var man := CrewFigure.new()
		add_child(man)
		man.stand_at(_facing(at, watch[0]), "stand", watch[1], [] as Array[BoatControl], Vector3.ZERO, 0.0)
		man.plan = plan
		hands.append(man)
		_home.append({"id": watch[0], "at": at})
		_doing.append("")
		_sheltering.append(false)


## Finds each of these men somewhere to be when he is off watch.
func find_berths(men: Array) -> void:
	var taken: Array[Vector3] = []
	taken.assign(_spots.values())
	var left: Array[Vector3] = []
	for id: String in OFF_WATCH:
		if _stations.controls.has(id):
			var at := plan.place_by(_stations.controls[id].part.global_position, taken, 0.5, 1.25, true)
			if at != Vector3.INF:
				taken.append(at)
				left.append(at)
	if left.size() < men.size():
		push_warning("Only %d of %d men have somewhere to go off watch" % [left.size(), men.size()])
	for i in mini(men.size(), left.size()):
		# He stands with his back to the hull, looking across the boat.
		men[i].give_berth(_across_the_boat(left[i]), plan)
		_off_duty.append(men[i])
	_find_refuges()


## Along both sides of the boat, wherever a man can stand clear of the others.
func _find_refuges() -> void:
	for id: String in _stations.controls:
		var part: Vector3 = _stations.controls[id].part.global_position
		if part.y > 2.2 or id.begins_with("door_"):
			continue
		var at := plan.place_by(part, _refuges, 0.7)
		if at != Vector3.INF:
			_refuges.append(at)


func _facing(at: Vector3, id: String) -> Transform3D:
	var to: Vector3 = _stations.controls[id].part.global_position - at
	return Transform3D(Basis(Vector3.UP, atan2(-to.x, -to.z)), at)


func _tools(id: String) -> Array[BoatControl]:
	var out: Array[BoatControl] = [_stations.controls[id]]
	return out


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or hands.is_empty():
		return
	_wait = LOOK_AGAIN_S
	var jobs := work_to_do(Net.snapshot)
	var players := _players()
	for id: String in jobs.keys():      # he leaves the tubes to a player who comes to load
		if jobs[id] == "load" and _stations.is_wanted_by_a_player(_stations.controls[id].middle(), players):
			jobs.erase(id)
	for i in hands.size():
		if _doing[i] != "" and (not jobs.has(_doing[i]) or RoomState.depth_at(hands[i].position) > RoomState.CHEST_M):
			_doing[i] = ""
			_sheltering[i] = false
			hands[i].hurrying = false
			hands[i].opens_doors = true
			hands[i].go_to(_facing(_home[i].at, _home[i].id), [] as Array[BoatControl])
	for id: String in jobs:
		if _doing.has(id) or not _stations.controls.has(_fitting(id)) or _player_is_at(id):
			continue
		var at: Vector3 = _stations.controls[_fitting(id)].part.global_position
		if RoomState.depth_at(Vector3(at.x, 0.0, at.z)) > RoomState.CHEST_M:
			continue  # nobody can work there now
		var man := _nearest_free(at.z, jobs[id] in ["leak", "fire"])
		if man >= 0:
			_doing[man] = id
			_sheltering[man] = false
			_send(man, id, jobs[id])
	_get_out_of_it()


## Nobody without work there stays in a flooded, burning or smoke-filled room. They come back when it is fit again,
## and make room for a torpedo on its way to a tube.
func _get_out_of_it() -> void:
	for i in hands.size():
		if _doing[i] != "":
			continue
		if not _sheltering[i] and _is_unfit(_home[i].at):
			var refuge := _dry_place(hands[i].position)
			if refuge != Vector3.INF:
				_sheltering[i] = true
				hands[i].hurrying = true
				hands[i].opens_doors = true
				hands[i].go_to(_across_the_boat(refuge), [] as Array[BoatControl])
		elif _sheltering[i] and (not _is_unfit(_home[i].at)):
			_sheltering[i] = false
			hands[i].hurrying = false
			hands[i].opens_doors = true
			hands[i].go_to(_facing(_home[i].at, _home[i].id), [] as Array[BoatControl])
	for man in _off_duty:
		if man.is_off_watch() and _is_unfit(man.berth()):
			var refuge := _dry_place(man.position)
			if refuge != Vector3.INF:
				man.hurrying = true
				man.opens_doors = true
				man.move_berth(_across_the_boat(refuge))


## The nearest place fit to stand in where nobody is or is going.
func _dry_place(from: Vector3) -> Vector3:
	var taken: Array[Vector3] = []
	for one in hands + _off_duty:
		taken.append(one.bound_for())
	var best := Vector3.INF
	for spot in _refuges:
		if not _is_unfit(spot) and not taken.any(func(t: Vector3) -> bool: return t.distance_to(spot) < 0.5) \
				and (best == Vector3.INF or absf(spot.z - from.z) < absf(best.z - from.z)):
			best = spot
	return best


func _is_unfit(at: Vector3) -> bool:
	return RoomState.is_bad(at) or _stations.torpedo_passes(at) or _stations.is_wanted_by_a_player(at, _players())


func _players() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var me := get_tree().get_first_node_in_group("local_player") as Node3D
	if me != null:
		out.append(me.global_position)
	for figure: CrewFigure in get_parent()._friends.values():
		out.append(figure.global_position)
	return out


static func _across_the_boat(at: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI / 2.0 if at.x > 0.0 else -PI / 2.0), at)


## Every job that wants a man now, most pressing first, and what kind of work it is. A second or third man at one
## fire has the same fitting with a number after it.
static func work_to_do(state: Dictionary) -> Dictionary:
	var out := {}
	var damage: Dictionary = state.get("damage", {})
	for c: Dictionary in damage.get("compartments", []):
		if c.teams > 0 and c.get("fire", 0.0) > 0.0:
			for man in int(c.teams):
				out["extinguisher_" + c.id + ("" if man == 0 else "#%d" % (man + 1))] = "fire"
		elif c.teams > 0 and c.leak_tps > 0.0:
			out["leak_%s_1" % c.id] = "leak"
			if c.teams > 1:
				out["leak_%s_2" % c.id] = "leak"
	for t: Dictionary in state.get("weapons", {}).get("tubes", []):
		if t.state == "loading" and t.kind == "internal" and state.get("crew", {}).get("assist", {}).get("tubes", true) \
				and not state.get("systems", {}).get("silent_running", false):
			if t.get("stage") in ["drain", "open"] and t.get("hands", 0) == 0:      # later the torpedo itself fills that place
				out["tube_door_%d" % t.id] = "load"
			out["reload_tackle"] = "load"
			break
	for e: Dictionary in damage.get("equipment", []):
		if e.teams > 0 and MENDING.has(e.id) and not out.has(MENDING[e.id]):
			out[MENDING[e.id]] = "mend"
	return out


static func _fitting(job: String) -> String:
	return job.get_slice("#", 0)


func _player_is_at(id: String) -> bool:
	var player := get_tree().get_first_node_in_group("local_player") as LocalPlayer
	return player != null and player.held != null and player.held.id == id


func _nearest_free(z: float, urgent: bool) -> int:
	var best := -1
	for i in hands.size():
		if _doing[i] == "" and (urgent or plan.way_is_open(hands[i].position.z, z)) \
				and (best < 0 or absf(hands[i].position.z - z) < absf(hands[best].position.z - z)):
			best = i
	return best


func _send(man: int, id: String, kind: String) -> void:
	var part: Vector3 = _stations.controls[_fitting(id)].part.global_position
	var room := RoomState.name_at(Vector3(part.x, 0.0, part.z))
	var fire := RoomState.fire_at(_fitting(id).trim_prefix("extinguisher_")) if kind == "fire" else Vector3.INF
	var at: Vector3 = _spots.get(id, Vector3.INF)
	if at == Vector3.INF or kind == "fire":
		var taken: Array[Vector3] = []
		for other: String in _spots:
			if other != id:
				taken.append(_spots[other])
		if fire != Vector3.INF:
			at = _place_in(room, fire, taken, 1.7, 2.6)
		if at == Vector3.INF:
			at = _place_in(room, part, taken, 0.5, 1.05) if not "#" in id else _place_in(room, part, taken, 0.9, 2.2)
		if at == Vector3.INF:
			at = _place_in(room, part, taken, 0.5, 1.9, true)
		_spots[id] = at
	if at == Vector3.INF:
		return
	hands[man].hurrying = kind in ["leak", "fire"]
	hands[man].opens_doors = true
	var to := (fire if fire != Vector3.INF else _middle_of_the_room(at)) if kind == "fire" else part
	hands[man].aim = to if kind == "fire" else Vector3.INF
	hands[man].go_to(Transform3D(Basis(Vector3.UP, atan2(at.x - to.x, at.z - to.z)), at), _tools(_fitting(id)), true, kind if kind != "load" else "")


## A place to stand on this side of the bulkheads.
func _place_in(room: String, by: Vector3, taken: Array[Vector3], from_it: float, most: float, stays := false) -> Vector3:
	var refused := taken.duplicate()
	for attempt in 8:
		var at := plan.place_by(by, refused, from_it, most, stays)
		if at == Vector3.INF or RoomState.name_at(at) == room:
			return at
		refused.append(at)
	return Vector3.INF


## Along the boat from him, towards the longer end of the room, at the foot of whatever burns there.
func _middle_of_the_room(at: Vector3) -> Vector3:
	var fore := -INF
	for c: Dictionary in RoomState.rooms.compartments if RoomState.rooms != null else []:
		if at.z < float(c.z):
			var middle := (maxf(fore, at.z - 8.0) + float(c.z)) / 2.0
			return Vector3(0.35 * signf(-at.x), 0.35, at.z + signf(middle - at.z) * 2.0)
		fore = c.z
	return at + Vector3(0.0, 0.35, -2.0)
