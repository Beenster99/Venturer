class_name BoatRooms
extends Node3D
## The rooms of a whole boat, each a child scene. Draws only the room the camera is in and those that can be seen
## from there through open doors, and keeps lamps that cast no shadow from shining through the bulkheads.

## Sent as the uppermost hatch moves: 0 shut, 1 standing open to the sky.
signal sky_shows(share: float)

## Openings between rooms: {a, b, z, x, y, w, h, door}. x and y are the middle of the opening. A door's name is the
## node that swings in it; with no door the way is always open.
@export var openings: Array[Dictionary] = []
## Where each compartment ends, going aft: {name, z}. The names are those used by the simulation.
@export var compartments: Array[Dictionary] = []

## Rooms that stand on another: {name, on, x, z, floor, door, sky_door}. door is the hatch below, sky_door the one above.
@export var towers: Array[Dictionary] = []

const FIRST_ROOM_LAYER := 10   # drawing layers 11 to 20, one for each room; everything that moves stays on layer 1
const IN_THE_DOORWAY := 0.35   # this near an opening, everything beyond it can be seen
const HATCH_SHOWS := 2.2        # this near a tower's axis, its open lower hatch can be looked up through

var _rooms: Dictionary = {}
var _doors: Dictionary = {}
var _seen: Dictionary = {}
var _sky := 0.0
var _shaded: Dictionary = {}          # room: its lamps that cast shadows
var _waiting: Array[Node3D] = []      # lamps of a room just come into view, lit one a frame


func _ready() -> void:
	# Equal places in the shadow map, enough for every lamp aboard. With a few large ones the lamps took them from
	# each other over and over, and drew their shadows afresh each time though nothing had moved.
	for quarter in 4:
		get_viewport().set_positional_shadow_atlas_quadrant_subdiv(quarter, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_16)
	for room: Node3D in get_children():
		_rooms[str(room.name)] = room
		var bit := 1 << (FIRST_ROOM_LAYER + _rooms.size() - 1)
		for mesh: VisualInstance3D in room.find_children("*", "GeometryInstance3D", true, false):
			mesh.layers = bit
		for light: Light3D in room.find_children("Light", "Light3D", true, false):
			if not light.shadow_enabled:
				light.light_cull_mask = bit | 1
			elif light.get_parent() is GeometryInstance3D:
				_shaded.get_or_add(str(room.name), []).append(light.get_parent())
	for way in openings:
		_find_door(way.door)
	for tower in towers:
		_find_door(tower.door)
		_find_door(tower.sky_door)


func _find_door(id: String) -> void:
	if id == "":
		return
	for door: Node3D in find_children(id + "*", "Node3D", true, false):
		if door.has_meta("control_id"):
			var swing := deg_to_rad(maxf(absf(door.get_meta("min_deg", 0.0)), absf(door.get_meta("max_deg", 90.0))))
			_doors.get_or_add(id, []).append({"node": door, "shut": door.basis, "swing": swing})


func _process(_delta: float) -> void:
	if not _waiting.is_empty():
		_waiting.pop_front().visible = true
	var camera := get_viewport().get_camera_3d()
	if camera:
		look_from(to_local(camera.global_position))
	for tower in towers:
		var share := how_open(tower.sky_door)
		if not is_equal_approx(share, _sky):
			_sky = share
			sky_shows.emit(share)


## Shows what can be seen from here, and hides the rest.
func look_from(eye: Vector3) -> void:
	var seen := rooms_seen(eye)
	if seen.hash() == _seen.hash():
		return
	# Every lamp that comes into view draws its shadows afresh. All at once that is a stumble, so they follow one another.
	for id: String in _rooms:
		var comes: bool = seen.has(id) and not _seen.is_empty() and not _seen.has(id)
		for lamp: Node3D in _shaded.get(id, []):
			if comes:
				lamp.visible = false
				_waiting.append(lamp)
			elif not seen.has(id):
				lamp.visible = true
				_waiting.erase(lamp)
		_rooms[id].visible = seen.has(id)
	_seen = seen


## The compartment, by its name in the simulation, that holds this point.
func compartment_at(point: Vector3) -> String:
	for tower in towers:
		if point.y > float(tower.floor):
			return tower.name
	for c in compartments:
		if point.z < float(c.z):
			return c.name
	return compartments.back().name if not compartments.is_empty() else ""


## True when the door in this opening stands even slightly open.
func is_open(door: String) -> bool:
	if door == "":
		return true
	return how_open(door) > 0.01


## How far a door stands open: 0 shut, 1 as far as it goes.
func how_open(door: String) -> float:
	var most := 0.0
	for leaf: Dictionary in _doors.get(door, []):
		var turned := (leaf.node as Node3D).basis.get_rotation_quaternion().angle_to((leaf.shut as Basis).get_rotation_quaternion())
		most = maxf(most, turned / float(leaf.swing))
	return minf(most, 1.0)


func rooms_seen(eye: Vector3) -> Dictionary:
	for tower in towers:
		var close := Vector2(eye.x - tower.x, eye.z - tower.z).length()
		if eye.y > float(tower.floor):
			return {tower.name: true, tower.on: true} if is_open(tower.door) else {tower.name: true}
		if close < HATCH_SHOWS and is_open(tower.door):
			return _seen_level(eye).merged({tower.name: true})
	return _seen_level(eye)


func _seen_level(eye: Vector3) -> Dictionary:
	var here := _room_at(eye)
	var seen := {here: true}
	for way_on: float in [-1.0, 1.0]:
		_follow(here, way_on, eye, Rect2(-1e4, -1e4, 2e4, 2e4), seen)
	return seen


func _room_at(eye: Vector3) -> String:
	var forward := ""
	for way in openings:
		if eye.z < float(way.z):
			return way.a
		forward = way.b
	return forward


## Openings all lie across the boat, so what is seen through a row of them is the overlap of their outlines, each
## measured as slopes from the eye.
func _follow(from: String, way_on: float, eye: Vector3, view: Rect2, seen: Dictionary) -> void:
	for way in openings:
		var next: String = way.b if way_on > 0.0 else way.a
		if (way.a if way_on > 0.0 else way.b) != from or not is_open(way.door):
			continue
		var ahead := (float(way.z) - eye.z) * way_on
		var left := view
		if ahead > IN_THE_DOORWAY:
			var low := Vector2(way.x - way.w / 2.0 - eye.x, way.y - way.h / 2.0 - eye.y) / ahead
			left = view.intersection(Rect2(low, Vector2(way.w, way.h) / ahead))
			if left.size.x <= 0.0 or left.size.y <= 0.0:
				continue
		seen[next] = true
		_follow(next, way_on, eye, left, seen)
