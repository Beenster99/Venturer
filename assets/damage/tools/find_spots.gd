extends SceneTree
## Finds pipes, seams and benches where water can come in and fire can take hold, by looking about from the gangway of every compartment.
## godot --headless --path . -s res://assets/damage/tools/find_spots.gd -- t_class [u_class ...]

var _meshes: Array[Dictionary] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for id in OS.get_cmdline_user_args():
		var boat: Node3D = load("res://assets/boats/%s/interior.tscn" % id).instantiate()
		root.add_child(boat)
		await process_frame
		_meshes.clear()
		for mi: MeshInstance3D in boat.get_node("Rooms").find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null or _in_a_door(mi):
				continue
			var tri := mi.mesh.generate_triangle_mesh()
			if tri:
				_meshes.append({"tri": tri, "back": mi.global_transform.affine_inverse(), "at": mi.global_transform, "box": (mi.global_transform * mi.get_aabb()).grow(0.01)})
		var spots := DamageSpots.new()
		var rooms := boat.get_node("Rooms") as BoatRooms
		var from: float = rooms.compartments[0].z - (6.5 if id == "t_class" else 5.0)
		for c in rooms.compartments:
			var to: float = c.z if c != rooms.compartments[-1] else from + 7.0
			spots.rooms[c.name] = _look_about(from, to, hash(c.name))
			var flanges: Array[Dictionary] = []
			for n in 2:
				for part: MeshInstance3D in boat.find_children("Ctl_leak_%s_%d" % [c.name, n + 1], "MeshInstance3D", true, false):
					_from_flange(part.global_transform * part.get_aabb().get_center(), from, to, hash(c.name) + n, flanges)
			if flanges.size() < 2:
				print("  only %d flanges can leak in %s" % [flanges.size(), c.name])
			spots.rooms[c.name].jets = flanges + spots.rooms[c.name].jets
			print(id, " ", c.name, " ", [from, to], " floor %.2f ceiling %.2f" % [spots.rooms[c.name].floor, spots.rooms[c.name].ceiling],
				" jets %d drips %d fires %d" % [spots.rooms[c.name].jets.size(), spots.rooms[c.name].drips.size(), spots.rooms[c.name].fires.size()])
			from = to
		ResourceSaver.save(spots, "res://assets/damage/spots/%s.tres" % id)
		boat.free()
	quit()


func _in_a_door(n: Node) -> bool:
	while n:
		if n.get_meta("kind", "") == "door" or str(n.name).begins_with("Door_"):
			return true
		n = n.get_parent()
	return false


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var best := {}
	var near := a.distance_to(b)
	for m in _meshes:
		if not (m.box as AABB).intersects_segment(a, b):
			continue
		var back: Transform3D = m.back
		var hit: Dictionary = (m.tri as TriangleMesh).intersect_segment(back * a, back * b)
		if hit.is_empty():
			continue
		var p: Vector3 = (m.at as Transform3D) * (hit.position as Vector3)
		var d := a.distance_to(p)
		if d < near:
			near = d
			b = p
			var n := ((m.at as Transform3D).basis.inverse().transposed() * (hit.normal as Vector3)).normalized()
			best = {"position": p, "normal": n if n.dot(a - p) > 0.0 else -n}
	return best


func _look_about(z0: float, z1: float, seed_at: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_at
	var floors: Array[float] = []
	var ceilings: Array[float] = []
	var jets: Array[Dictionary] = []
	var drips: Array[Dictionary] = []
	var fires: Array[Dictionary] = []
	var z := z0 + 0.35
	while z < z1 - 0.3:
		var eye := Vector3(rng.randf_range(0.0, 0.3), 1.45, z)
		var below := _ray(eye, eye + Vector3.DOWN * 4.0)
		var above := _ray(eye, eye + Vector3.UP * 3.0)
		if not below.is_empty():
			floors.append(below.position.y)
		if not above.is_empty():
			ceilings.append(above.position.y)
		for side: float in [-1.0, 1.0]:
			var a := rng.randf_range(-0.15, 0.95)
			var hit := _ray(eye, eye + Vector3(side * cos(a), sin(a), rng.randf_range(-0.3, 0.3)) * 4.0)
			if not hit.is_empty() and eye.distance_to(hit.position) > 0.65 and hit.position.z > z0 + 0.15 and hit.position.z < z1 - 0.15:
				_try_jet(hit, eye, z0, z1, rng, jets)
			var up := _ray(eye, eye + Vector3(side * rng.randf_range(0.0, 0.8), 1.0, rng.randf_range(-0.3, 0.3)) * 3.0)
			if not up.is_empty() and up.position.y > 1.7 and up.normal.y < 0.2:
				var at: Vector3 = up.position + Vector3.DOWN * 0.01
				var fall := _ray(at + Vector3.DOWN * 0.03, at + Vector3.DOWN * 5.0)
				if not fall.is_empty() and at.y - fall.position.y > 0.5:
					drips.append({"at": at, "end": fall.position})
			for tries in 3:
				var down := _ray(eye, eye + Vector3(side * rng.randf_range(0.5, 1.7), rng.randf_range(-1.6, -0.5), rng.randf_range(-0.3, 0.3)) * 2.0)
				if down.is_empty() or down.normal.y < 0.7 or absf(down.position.x) < 0.45 or down.position.y > 1.15 or down.position.z < z0 + 0.3 or down.position.z > z1 - 0.3:
					continue
				var room := _ray(down.position + Vector3.UP * 0.03, down.position + Vector3.UP * 3.0)
				var clear: float = 2.0 if room.is_empty() else room.position.y - down.position.y
				if clear > 0.7:
					fires.append({"at": down.position, "room": clear, "shows": _shows(down.position + Vector3.UP * 0.3)})
					break
		z += 0.32
	floors.sort()
	ceilings.sort()
	return {"z0": z0, "z1": z1, "floor": floors[floors.size() / 2] if floors else 0.0, "ceiling": ceilings[ceilings.size() / 2] if ceilings else 2.2,
		"jets": _some(jets, 12, rng), "drips": _some(drips, 14, rng), "fires": _spread(fires, 7)}


## The joint the crew can tighten: the first water comes from there, past the handwheel and into the gangway.
func _from_flange(middle: Vector3, z0: float, z1: float, seed_at: int, into: Array[Dictionary]) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_at
	var best: Array[Dictionary] = []
	for tries in 24:
		var aim := Vector3(rng.randf_range(-0.35, 0.35), middle.y + rng.randf_range(-0.7, 0.35), clampf(middle.z + rng.randf_range(-1.3, 1.3), z0 + 0.3, z1 - 0.3))
		var way := (aim - middle).normalized()
		_try_jet({"position": middle + way * 0.10, "normal": way}, aim, z0, z1, rng, best)
	best.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.t > b.t)
	if not best.is_empty():
		into.append(best[mini(2, best.size() - 1)])


## Follows the water from the hole until it meets something.
func _try_jet(hit: Dictionary, eye: Vector3, z0: float, z1: float, rng: RandomNumberGenerator, into: Array[Dictionary]) -> void:
	for tries in 4:
		var way: Vector3 = ((hit.normal as Vector3) + (eye + Vector3(0, rng.randf_range(-0.9, 0.3), rng.randf_range(-1.6, 1.6)) - hit.position).normalized() * 1.2).normalized()
		var at: Vector3 = hit.position + hit.normal * 0.012
		var last := at + way * 0.03
		var v := way * DamageSpots.JET_SPEED
		for i in range(1, 60):
			var t := i * 0.012
			var next := at + v * t + Vector3.DOWN * 4.905 * t * t
			var end := _ray(last, next)
			if not end.is_empty() or i == 59:
				var land: Vector3 = end.get("position", next)
				if at.distance_to(land) > 0.8 and land.z > z0 and land.z < z1:
					into.append({"at": at, "way": way, "side": hit.normal, "end": land, "t": t - 0.012 + 0.012 * last.distance_to(land) / maxf(last.distance_to(next), 0.001)})
					return
				break
			last = next


func _some(from: Array[Dictionary], most: int, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	while not from.is_empty() and out.size() < most:
		out.append(from.pop_at(rng.randi() % from.size()))
	return out


## From how many places along the passage a fire here could be seen.
func _shows(at: Vector3) -> int:
	var n := 0
	for away: float in [-3.0, -2.0, -1.2, -0.5, 0.5, 1.2, 2.0, 3.0]:
		var eye := Vector3(0.0, 1.5, at.z + away)
		if _ray(eye, at).is_empty():
			n += 1
	return n


## The fires that show best, first, and well apart from each other.
func _spread(from: Array[Dictionary], most: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	while not from.is_empty() and out.size() < most:
		var best := 0
		var best_score := -INF
		for i in from.size():
			var score := float(from[i].shows)
			for o in out:
				score -= 9.0 * exp(-(o.at as Vector3).distance_to(from[i].at) * 1.1)
			if score > best_score:
				best_score = score
				best = i
		var pick: Dictionary = from.pop_at(best)
		pick.erase("shows")
		out.append(pick)
	return out
