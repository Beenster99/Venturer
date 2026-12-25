class_name BoatAcoustics
extends RefCounted
## How sound travels through the boat. Compartments are joined by doors and hatches: an open one lets
## sound through a little quieter, a shut one leaves only a dull remnant. A sound in another compartment
## is heard from the doorway it comes through. With no doors in the interior (the control room alone)
## it changes nothing.

const SHUT_DB := 21.0
const OPEN_DB := 2.5
const SILENT_DB := 58.0
const TUBE_SPACE_M := 4.6    ## How far the first and last compartments run, when the interior does not show it.
const AFTER_ENDS_M := 7.7
## Compartments, bow to stern, with the z of the bulkhead at the after end of each: the T-class. An interior
## that lists its own compartments replaces these.
const HULL: Array[Array] = [
	["tube_space", -23.2], ["stowage", -15.2], ["messes", -9.42], ["wardroom", -4.8], ["control_room", 10.2],
	["engine_room", 19.0], ["motor_room", 24.5], ["after_ends", 40.0],
]
const OLD_NAMES := {"torpedo_stowage": "stowage", "accommodation": "messes"}

var active := false
var room := "control_room"   ## Where the listener is.
var ear := Vector3(0, 1.6, 0)
var surfaced := true
var links: Array[Dictionary] = []  ## {a, b, at, doors, open}. With no doors the way is always open.
var tower_at := Vector3(0, 2.55, 1.05)   ## The lower hatch. Above it is the conning tower.
var bridge_at := Vector3(0, 5.2, 1.05)   ## The upper hatch.
var _ends := {}              ## compartment: z of its after bulkhead
var _bow := -23.2 - TUBE_SPACE_M
var _stern := 24.5 + AFTER_ENDS_M
var _paths := {}             ## compartment: {db, muffled, metres, doorway}


func _init() -> void:
	for i in HULL.size():
		_ends[HULL[i][0]] = HULL[i][1]
		if i + 1 < HULL.size():
			links.append({"a": HULL[i][0], "b": HULL[i + 1][0], "at": Vector3(0, 1.0, HULL[i][1]), "doors": [], "open": 0.0})
	links.append({"a": "control_room", "b": "conning_tower", "at": tower_at, "doors": [], "open": 0.0})
	links.append({"a": "conning_tower", "b": "bridge", "at": bridge_at, "doors": [], "open": 0.0})


## Takes the boat's shape from her interior: her compartments, where the interior lists them, and every
## Door_<from>_<to>. Two doors side by side, as either side of the tubes, end in _port and _starboard.
func find_doors(interior: Node) -> void:
	var rooms := interior.get_node_or_null("Rooms")
	var listed: Variant = rooms.get("compartments") if rooms else null
	var has_list: bool = listed is Array and not listed.is_empty()
	if has_list:
		for c: Dictionary in listed:
			_ends[c.name] = float(c.z)
		for link in links:
			if _ends.has(link.a):
				link.at.z = _ends[link.a]
	for node: Node in interior.find_children("Door_*", "Node3D", true, false):
		var pair := str(node.name).trim_prefix("Door_").trim_suffix("_port").trim_suffix("_starboard")
		for link in links:
			if pair != link.a + "_" + link.b and pair != link.b + "_" + link.a:
				continue
			link.at = centre(node as Node3D)
			link.doors.append(node)
			active = true
			if link.b == "conning_tower":
				tower_at = link.at
			elif link.b == "bridge":
				bridge_at = link.at
			elif not has_list:
				_ends[link.a] = link.at.z
	_bow = _fitting_z(interior, "Ctl_tube_door_1", _ends.tube_space - TUBE_SPACE_M)
	_stern = _fitting_z(interior, "Ctl_hand_steering", _ends.motor_room + AFTER_ENDS_M)


static func _fitting_z(interior: Node, id: String, otherwise: float) -> float:
	var node := interior.find_child(id, true, false) as Node3D
	return centre(node).z if node else otherwise


static func centre(node: Node3D) -> Vector3:
	var at := node.global_position if node.is_inside_tree() else node.position
	return at + Vector3.UP if at.y < 0.6 else at


static func openness(node: Node) -> float:
	var value: Variant = node.get("openness")
	return clampf(value, 0.0, 1.0) if value is float or value is int else 0.0


func room_at(at: Vector3) -> String:
	if at.y > bridge_at.y:
		return "bridge"
	if at.y > tower_at.y + 0.4 and absf(at.z - bridge_at.z) > 2.5:
		return "bridge"  # Out on the casing, at the deck gun.
	if at.y > tower_at.y:
		return "conning_tower"
	for entry in HULL:
		if at.z < _ends[entry[0]]:
			return entry[0]
	return "after_ends"


## The middle of a compartment. Takes the sim's earlier names too.
func middle(id: String) -> Vector3:
	id = OLD_NAMES.get(id, id)
	match id:
		"conning_tower":
			return tower_at + Vector3.UP
		"bridge":
			return bridge_at + Vector3.UP
	return along(id, 0.5)


## A place in a compartment, this share of the way aft through it.
func along(id: String, share: float, x := 0.0, y := 0.8) -> Vector3:
	var before := _bow
	for entry in HULL:
		var end: float = _stern if entry[0] == "after_ends" else _ends[entry[0]]
		if entry[0] == id:
			return Vector3(x, y, lerpf(before, end, share))
		before = end
	return Vector3(x, y, 0.0)


## Works out the quietest loss from the listener to every compartment. Call when anything has moved.
func listen_from(at: Vector3) -> void:
	ear = at
	if not active:
		room = "control_room"
		return
	room = room_at(at)
	for link in links:
		link.doors = link.doors.filter(func(door: Variant) -> bool: return is_instance_valid(door))
		if not link.doors.is_empty():
			link.open = link.doors.reduce(func(most: float, door: Node) -> float: return maxf(most, openness(door)), 0.0)
		elif link.b in ["conning_tower", "bridge"]:
			link.open = 1.0 if surfaced else 0.0
		else:
			link.open = 1.0
	_paths = {room: {"db": 0.0, "muffled": false, "metres": 0.0, "from": at, "doorway": at}}
	var edge: Array[String] = [room]
	while not edge.is_empty():
		var here: String = edge.pop_front()
		var path: Dictionary = _paths[here]
		for link in links:
			if link.a != here and link.b != here:
				continue
			var there: String = link.b if link.a == here else link.a
			var db: float = path.db + lerpf(SHUT_DB, OPEN_DB, pow(link.open, 0.6))
			if _paths.has(there) and _paths[there].db <= db:
				continue
			_paths[there] = {
				"db": db, "muffled": path.muffled or link.open < 0.12, "from": link.at,
				"metres": path.metres + (path.from as Vector3).distance_to(link.at),
				"doorway": link.at if here == room else path.doorway,
			}
			edge.append(there)


## How a sound at this place in the boat reaches the listener: {db, muffled, position}.
func hear(at: Vector3) -> Dictionary:
	if not active:
		return {"db": 0.0, "muffled": false, "position": at}
	var path: Dictionary = _paths.get(room_at(at), {})
	if path.is_empty():
		return {"db": -SILENT_DB, "muffled": true, "position": at}
	if path.metres == 0.0 and path.db == 0.0:
		return {"db": 0.0, "muffled": false, "position": at}
	var way: Vector3 = path.doorway - ear
	var metres: float = path.metres + (path.from as Vector3).distance_to(at)
	var toward := way.normalized() if way.length() > 0.05 else (at - ear).normalized()
	return {"db": -minf(path.db, SILENT_DB), "muffled": path.muffled, "position": ear + toward * metres}


## 1 in the open air, 0 sealed in: how far sea and wind come down through the hatches.
func open_air() -> float:
	if not active:
		return 0.0
	return clampf(1.0 - _paths.get("bridge", {"db": 60.0}).db / 14.0, 0.0, 1.0)
