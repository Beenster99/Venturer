class_name BoatAcoustics
extends RefCounted
## How sound travels through the boat. Compartments are joined by doors and hatches: an open one lets
## sound through a little quieter, a shut one leaves only a dull remnant. A sound in another compartment
## is heard from the doorway it comes through. With no doors in the interior (the control room alone)
## it changes nothing.

const SHUT_DB := 21.0
const OPEN_DB := 2.5
const SILENT_DB := 58.0
const HULL_TOP_M := 2.55     ## Above this, over the control room, is the conning tower.
const BRIDGE_M := 5.2
## Compartments, bow to stern, with the z of the bulkhead at the after end of each. A door found in the
## interior moves the bulkhead it stands in.
const HULL: Array[Array] = [
	["tube_space", -23.2], ["stowage", -15.2], ["messes", -9.4], ["wardroom", -4.8], ["control_room", 10.2],
	["engine_room", 17.4], ["motor_room", 24.5], ["after_ends", 40.0],
]
const TOWER_AT := Vector3(0, HULL_TOP_M, 1.05)
const BRIDGE_AT := Vector3(0, BRIDGE_M, 1.05)
## Joined without a door unless the interior has one there.
const NO_DOOR: Array[String] = ["messes_wardroom", "engine_room_motor_room"]
const OLD_NAMES := {"torpedo_stowage": "stowage", "accommodation": "messes"}

var active := false
var room := "control_room"   ## Where the listener is.
var ear := Vector3(0, 1.6, 0)
var surfaced := true
var links: Array[Dictionary] = []  ## {a, b, at, node, open}
var _ends := {}              ## compartment: z of its after bulkhead
var _paths := {}             ## compartment: {db, muffled, metres, doorway}


func _init() -> void:
	for i in HULL.size():
		_ends[HULL[i][0]] = HULL[i][1]
		if i + 1 < HULL.size():
			links.append({"a": HULL[i][0], "b": HULL[i + 1][0], "at": Vector3(0, 1.0, HULL[i][1]), "node": null, "open": 0.0})
	links.append({"a": "control_room", "b": "conning_tower", "at": TOWER_AT, "node": null, "open": 0.0})
	links.append({"a": "conning_tower", "b": "bridge", "at": BRIDGE_AT, "node": null, "open": 0.0})


## Finds every Door_<from>_<to> under the interior.
func find_doors(interior: Node) -> void:
	for node: Node in interior.find_children("Door_*", "Node3D", true, false):
		var pair := str(node.name).trim_prefix("Door_")
		for link in links:
			if pair == link.a + "_" + link.b or pair == link.b + "_" + link.a:
				link.node = node
				link.at = _centre(node as Node3D)
				if _ends.has(link.a) and _ends.has(link.b):
					_ends[link.a] = link.at.z
				active = true


func _centre(node: Node3D) -> Vector3:
	var at := node.global_position if node.is_inside_tree() else node.position
	return at + Vector3.UP if at.y < 0.6 else at


static func openness(node: Node) -> float:
	var value: Variant = node.get("openness")
	return clampf(value, 0.0, 1.0) if value is float or value is int else 0.0


func room_at(at: Vector3) -> String:
	if at.y > BRIDGE_M:
		return "bridge"
	if at.y > HULL_TOP_M:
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
			return TOWER_AT + Vector3.UP
		"bridge":
			return BRIDGE_AT + Vector3.UP
		"tube_space":
			return Vector3(0, 0.8, _ends.tube_space - 2.3)
		"after_ends":
			return Vector3(0, 0.8, _ends.motor_room + 3.8)
	var before := 0.0
	for entry in HULL:
		if entry[0] == id:
			return Vector3(0, 0.8, (before + _ends[id]) / 2.0)
		before = _ends[entry[0]]
	return Vector3.ZERO


## Works out the quietest loss from the listener to every compartment. Call when anything has moved.
func listen_from(at: Vector3) -> void:
	ear = at
	if not active:
		room = "control_room"
		return
	room = room_at(at)
	for link in links:
		if is_instance_valid(link.node):
			link.open = openness(link.node)
		elif link.b in ["conning_tower", "bridge"]:
			link.open = 1.0 if surfaced else 0.0
		else:
			link.open = 1.0 if link.a + "_" + link.b in NO_DOOR else 0.0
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
