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
		var at := plan.place_by(stations.controls[watch[0]].part.global_position, taken)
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


## Finds each of these men somewhere to be when he is off watch.
func find_berths(men: Array) -> void:
	var taken: Array[Vector3] = []
	taken.assign(_spots.values())
	var left: Array[Vector3] = []
	for id: String in OFF_WATCH:
		if _stations.controls.has(id):
			var at := plan.place_by(_stations.controls[id].part.global_position, taken)
			if at != Vector3.INF:
				taken.append(at)
				left.append(at)
	if left.size() < men.size():
		push_warning("Only %d of %d men have somewhere to go off watch" % [left.size(), men.size()])
	for i in mini(men.size(), left.size()):
		# He stands with his back to the hull, looking across the boat.
		men[i].give_berth(Transform3D(Basis(Vector3.UP, PI / 2.0 if left[i].x > 0.0 else -PI / 2.0), left[i]), plan)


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
	for i in hands.size():
		if _doing[i] != "" and not jobs.has(_doing[i]):
			_doing[i] = ""
			hands[i].go_to(_facing(_home[i].at, _home[i].id), [] as Array[BoatControl])
	for id: String in jobs:
		if _doing.has(id) or not _stations.controls.has(id) or _player_is_at(id):
			continue
		var man := _nearest_free(_stations.controls[id].part.global_position.z)
		if man >= 0:
			_doing[man] = id
			_send(man, id)


## Every place that wants a pair of hands now, most pressing first.
static func work_to_do(state: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var damage: Dictionary = state.get("damage", {})
	for c: Dictionary in damage.get("compartments", []):
		if c.teams > 0 and c.get("fire", 0.0) > 0.0:
			out.append("extinguisher_" + c.id)
		if c.teams > 0 and c.leak_tps > 0.0:
			out.append_array(["leak_%s_1" % c.id, "leak_%s_2" % c.id])
	for t: Dictionary in state.get("weapons", {}).get("tubes", []):
		if t.state == "loading" and t.kind == "internal" and state.get("crew", {}).get("assist", {}).get("tubes", true):
			out.append_array(["tube_door_%d" % t.id, "reload_tackle"])
			break
	for e: Dictionary in damage.get("equipment", []):
		if e.teams > 0 and MENDING.has(e.id):
			out.append(MENDING[e.id])
	return out


func _player_is_at(id: String) -> bool:
	var player := get_tree().get_first_node_in_group("local_player") as LocalPlayer
	return player != null and player.held != null and player.held.id == id


func _nearest_free(z: float) -> int:
	var best := -1
	for i in hands.size():
		if _doing[i] == "" and plan.way_is_open(hands[i].position.z, z) \
				and (best < 0 or absf(hands[i].position.z - z) < absf(hands[best].position.z - z)):
			best = i
	return best


func _send(man: int, id: String) -> void:
	if not _spots.has(id):
		var taken: Array[Vector3] = []
		taken.assign(_spots.values())
		_spots[id] = plan.place_by(_stations.controls[id].part.global_position, taken)
	if _spots[id] == Vector3.INF:
		return
	hands[man].go_to(_facing(_spots[id], id), _tools(id), true)
