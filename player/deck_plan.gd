class_name DeckPlan
extends RefCounted
## Where people can stand and walk in this boat, felt out from her solid shapes when she is boarded.
## Doors are left out of the plan; whoever walks a path asks at each doorway whether it is open.

const CELL := 0.12
const RADIUS := 0.21
const STAND := 1.70
const STOOP := 1.20
const WAYS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const PER_FRAME := 500

var cells := {}            # floor square -> true to stand upright there, false to stoop
var doorways: Array[Dictionary] = []      # {z, x, door: BoatControl}
var ready := false
var _through: Array[Vector2i] = []    # corners of the way from one end of the boat to the other

var _space: PhysicsDirectSpaceState3D
var _ask := PhysicsShapeQueryParameters3D.new()
var _body := CapsuleShape3D.new()


## Spread over a few frames, so that boarding does not stutter.
func survey(world: World3D, starts: Array[Vector3], stations: Node) -> void:
	_space = world.direct_space_state
	_body.radius = RADIUS
	_ask.shape = _body
	_ask.collision_mask = 1
	var solid: Array[RID] = []
	for control: BoatControl in stations.controls.values():
		if control.id.begins_with("door_") and control.part.global_position.y < 2.0:
			doorways.append({"z": control.part.global_position.z, "door": control})
			for leaf in control.solid():
				solid.append(leaf.get_rid())
	_ask.exclude = solid
	var todo: Array[Vector2i] = []
	for at in starts:
		todo.append(cell_of(at))
	var seen := {}
	var count := 0
	while not todo.is_empty():
		var cell: Vector2i = todo.pop_back()
		if seen.has(cell) or absi(cell.x) > 30 or absi(cell.y) > 600:
			continue
		seen[cell] = true
		if not _has_floor(cell):
			continue
		var upright := _fits(cell, STAND)
		if not upright and not _fits(cell, STOOP):
			continue
		cells[cell] = upright
		for way in WAYS:
			todo.append(cell + way)
		count += 1
		if count % PER_FRAME == 0:
			await (Engine.get_main_loop() as SceneTree).physics_frame
			_space = world.direct_space_state
	_find_the_way_through()
	ready = true


func _find_the_way_through() -> void:
	var ends: Array[Vector2i] = [Vector2i.ZERO, Vector2i.ZERO]
	for cell: Vector2i in cells:
		if cell.y < ends[0].y:
			ends[0] = cell
		if cell.y > ends[1].y:
			ends[1] = cell
	_through = [_nearest(ends[0])]
	for corner in path(at_cell(ends[0]), at_cell(ends[1])):
		_through.append(cell_of(corner))


## How far, in metres, a man standing here is in the way of whoever walks through the boat.
func in_the_way(at: Vector3) -> float:
	var here := Vector2(at.x, at.z)
	var away := INF
	for i in range(1, _through.size()):
		away = minf(away, Geometry2D.get_closest_point_to_segment(here, Vector2(_through[i - 1]) * CELL, Vector2(_through[i]) * CELL).distance_to(here))
	return maxf(0.0, 0.5 - away)


static func cell_of(at: Vector3) -> Vector2i:
	return Vector2i(roundi(at.x / CELL), roundi(at.z / CELL))


static func at_cell(cell: Vector2i) -> Vector3:
	return Vector3(cell.x * CELL, 0.0, cell.y * CELL)


func _has_floor(cell: Vector2i) -> bool:
	var at := at_cell(cell)
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 0.3, 1)
	return not _space.intersect_ray(ray).is_empty()


func _fits(cell: Vector2i, tall: float) -> bool:
	_body.height = tall
	_ask.transform.origin = at_cell(cell) + Vector3.UP * (0.06 + tall * 0.5)
	return _space.intersect_shape(_ask, 1).is_empty()


## The best square from which to work something, clear of every spot already taken. Vector3.INF when there is none.
## A man who will be there a long time (`stays`) keeps out of the gangway where he can.
func place_by(part: Vector3, taken: Array[Vector3], from_it := 0.5, most := 1.05, stays := false) -> Vector3:
	var best := Vector3.INF
	var least := INF
	var middle := cell_of(part)
	var reach := ceili(most / CELL)
	for dx in range(-reach, reach + 1):
		for dz in range(-reach, reach + 1):
			var cell := middle + Vector2i(dx, dz)
			if not cells.get(cell, false):
				continue
			var at := at_cell(cell)
			var away := Vector2(at.x - part.x, at.z - part.z).length()
			if away > most or taken.any(func(t: Vector3) -> bool: return t.distance_to(at) < 0.5):
				continue
			var cost := absf(away - from_it) + (in_the_way(at) * 1.5 if stays else 0.0)
			if cost < least:
				least = cost
				best = at
	return best


## The shortest step, out of `most` metres, to where a man is in nobody's way. `crowds` tells how much he is, in metres, at a place.
## Zero when he does best to stay.
func step_aside(from: Vector3, most: float, others: Array[Vector3], crowds: Callable) -> Vector3:
	var start := _nearest(cell_of(from))
	if start == Vector2i.MAX:
		return Vector3.ZERO
	var best := Vector3.ZERO
	var least: float = crowds.call(from) * 6.0
	var reach := ceili(most / CELL)
	for dx in range(-reach, reach + 1):
		for dz in range(-reach, reach + 1):
			var cell := start + Vector2i(dx, dz)
			if not cells.get(cell, false):
				continue
			var step := at_cell(cell) - Vector3(from.x, 0.0, from.z)
			if step.length() > most:
				continue
			var cost: float = crowds.call(from + step) * 6.0 + step.length()
			for other in others:
				cost += maxf(0.0, 0.45 - Vector2(other.x - from.x - step.x, other.z - from.z - step.z).length()) * 4.0
			if cost < least - 0.02 and _clear(start, cell):
				least = cost
				best = step
	return best


## Corner points from one place to another, or empty when there is no way.
func path(from: Vector3, to: Vector3) -> Array[Vector3]:
	var goal := _nearest(cell_of(to))
	var start := _nearest(cell_of(from))
	var out: Array[Vector3] = []
	if goal == Vector2i.MAX or start == Vector2i.MAX:
		return out
	var back := {goal: goal}
	var edge: Array[Vector2i] = [goal]
	var i := 0
	while i < edge.size() and not back.has(start):
		var cell := edge[i]
		i += 1
		for way in WAYS:
			var next := cell + way
			if cells.has(next) and not back.has(next):
				back[next] = cell
				edge.append(next)
	if not back.has(start):
		return out
	var steps: Array[Vector2i] = [start]
	while steps[-1] != goal:
		steps.append(back[steps[-1]])
	# Straighten: from each corner, go as far as can be walked in a straight line.
	var at := 0
	while at < steps.size() - 1:
		var far := at + 1
		for reach in range(mini(steps.size() - 1, at + 60), at + 1, -1):
			if _clear(steps[at], steps[reach]):
				far = reach
				break
		out.append(at_cell(steps[far]))
		at = far
	out.append(Vector3(to.x, 0.0, to.z))
	return out


func _nearest(cell: Vector2i) -> Vector2i:
	if cells.has(cell):
		return cell
	var best := Vector2i.MAX
	var least := 1 << 30
	for dx in range(-6, 7):
		for dz in range(-6, 7):
			if cells.has(cell + Vector2i(dx, dz)) and dx * dx + dz * dz < least:
				least = dx * dx + dz * dz
				best = cell + Vector2i(dx, dz)
	return best


func _clear(a: Vector2i, b: Vector2i) -> bool:
	var steps := maxi(absi(b.x - a.x), absi(b.y - a.y)) * 2
	for i in range(1, steps):
		if not cells.has(Vector2i(Vector2(a).lerp(Vector2(b), float(i) / steps).round())):
			return false
	return true


func must_stoop(at: Vector3) -> bool:
	return cells.get(cell_of(at), true) == false


## Whether every door between two places along the boat stands open.
func way_is_open(from_z: float, to_z: float) -> bool:
	for way in doorways:
		if (from_z - way.z) * (to_z - way.z) < 0.0 and way.door.current() != true:
			return false
	return true


## The shut door just ahead of somebody walking towards to_z, or null.
func door_ahead(at_z: float, to_z: float) -> BoatControl:
	for way in doorways:
		var ahead: float = (way.z - at_z) * signf(to_z - at_z)
		if ahead > 0.0 and ahead < 0.75 and way.door.current() != true:
			return way.door
	return null
