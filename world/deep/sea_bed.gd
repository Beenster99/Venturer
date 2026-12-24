class_name SeaBed
extends Node3D
## The sea floor round the boat, built from the sim's own terrain so what grounds the boat is what you see.
## Tiles and the things on them are made on worker threads, nearest first, and dropped when left behind.

const TILE := 128.0
const REACH := 2            ## tiles each way
const SIGHT := 230.0        ## further off than this from the eye, the floor is lost in the gloom

var terrain: SimTerrain
var amount := 1.0           ## how much weed and stone, from the detail setting
## 0 = Mediterranean, 1 = off Norway: kelp on the rocks and stones the ice left behind
var cold := 0.0:
	set(value):
		if absf(value - cold) > 0.3:
			cold = value
			if terrain:
				use(terrain)

var _tiles: Dictionary = {}       # Vector2i -> Node3D
var _coming: Dictionary = {}      # Vector2i -> task id
var _done: Array = []
var _lock := Mutex.new()
var _ground := ShaderMaterial.new()
var _stone := ShaderMaterial.new()
var _weed := ShaderMaterial.new()
var _rough := FastNoiseLite.new()
var _rocks: Array[ArrayMesh] = []
var _tuft: ArrayMesh
var _kelp: ArrayMesh
var _dune := FastNoiseLite.new()
var _features: Dictionary = {}
var _feature_cell := Vector2i(1 << 20, 0)
var _origin := Vector2.ZERO
var _footholds: Dictionary = {}   # ship -> places where weed can take hold

const GONE := {"dissolve": 2.0}      ## people, lamps and canvas do not last
const WRECKS := {"ankara": 0.72, "orsa": 0.70, "trawler": 0.75}      ## how much of the hull below her waterline lies in the bottom


func _init() -> void:
	for m: ShaderMaterial in [_ground, _stone]:
		m.shader = load("res://world/deep/bed.gdshader")
		m.set_shader_parameter("noise_tex", load("res://world/sky/cloud_shape.res"))
	_stone.set_shader_parameter("stone", true)
	_weed.shader = load("res://world/deep/weed.gdshader")
	_rough.seed = 41
	_rough.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_rough.frequency = 1.0 / 30.0
	_rough.fractal_octaves = 4
	_rough.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_dune.seed = 12
	_dune.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_dune.frequency = 1.0 / 46.0
	_dune.fractal_octaves = 2
	for i in 6:
		_rocks.append(_rock(i))
	_tuft = _grass(11, 0.022, 0.42)
	_kelp = _fronds()


func use(t: SimTerrain) -> void:
	terrain = t
	for n: Node3D in _tiles.values():
		n.queue_free()
	for n: Node3D in _features.values():
		n.queue_free()
	_tiles.clear()
	_features.clear()
	_feature_cell = Vector2i(1 << 20, 0)
	_rough.seed = 41


## Height of the drawn floor under a place given relative to the boat.
func height_at(rel: Vector2) -> float:
	if terrain == null:
		return -4000.0
	return _height(_origin.x + rel.x, _origin.y + rel.y)


## x east, z south, in true metres.
func step(origin_x: float, origin_z: float, eye: Vector3, heading: float, half_length: float, keel_y: float) -> void:
	_origin = Vector2(origin_x, origin_z)
	_gather()
	var near := terrain != null and eye.y < 0.0 and eye.y - height_at(Vector2(eye.x, eye.z)) < SIGHT
	visible = near
	if not near:
		return
	position = Vector3(-origin_x, 0, -origin_z)
	for m: ShaderMaterial in [_ground, _stone]:
		m.set_shader_parameter("origin", _origin)
		m.set_shader_parameter("hull", Vector4(sin(heading), -cos(heading), half_length, keel_y))
	var c := Vector2i(floori((origin_x + eye.x) / TILE), floori((origin_z + eye.z) / TILE))
	for key: Vector2i in _tiles.keys():
		if maxi(absi(key.x - c.x), absi(key.y - c.y)) > REACH + 1:
			(_tiles[key] as Node3D).queue_free()
			_tiles.erase(key)
	var wanted: Array[Vector2i] = []
	for dx in range(-REACH, REACH + 1):
		for dz in range(-REACH, REACH + 1):
			var k := c + Vector2i(dx, dz)
			if not _tiles.has(k) and not _coming.has(k):
				wanted.append(k)
	wanted.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - c).length_squared() < (b - c).length_squared())
	while _coming.size() < 3 and not wanted.is_empty():
		var k: Vector2i = wanted.pop_front()
		_coming[k] = WorkerThreadPool.add_task(_make.bind(k, terrain, 64 if amount > 0.6 else 40, cold), false, "sea floor")
	_place_features(Vector2(origin_x + eye.x, origin_z + eye.z))


## Waits until everything in reach is there. For pictures and tests.
func finish(eye: Vector3) -> void:
	for i in 3000:
		step(_origin.x, _origin.y, eye, 0.0, 1.0, 0.0)
		if _coming.is_empty():
			return
		OS.delay_msec(4)


func _exit_tree() -> void:
	for id: int in _coming.values():
		WorkerThreadPool.wait_for_task_completion(id)
	_coming.clear()


func _height(x: float, z: float) -> float:
	var rock := 0.0
	for at: Vector2 in [Vector2.ZERO, Vector2(2, 0), Vector2(-2, 0), Vector2(0, 2), Vector2(0, -2)]:
		if terrain.kind(x + at.x, -z - at.y) == "rock":
			rock += 0.2
	return -terrain.depth_m(x, -z) + _lift(x, z, rock)


## What the drawn floor adds to the depth the rules know: crags broken into ledges, and low swells of sand.
## Sand stays within a man's height of the true depth, so what grounds the boat is still what you see.
func _lift(x: float, z: float, rock: float) -> float:
	var up := (1.0 - rock) * 0.7 * _dune.get_noise_2d(x, z * 0.6)
	if rock > 0.0:
		var crag := maxf(_rough.get_noise_2d(x, z), 0.0) * 9.0
		var tread := 1.7
		var part := fposmod(crag, tread) / tread
		up += rock * (crag - part * tread + smoothstep(0.35, 0.8, part) * tread)
	return up


# --- Tiles, made on worker threads ---------------------------------------------

func _make(key: Vector2i, land: SimTerrain, cells: int, north: float) -> void:
	var CELLS := cells
	var step_m := TILE / CELLS
	var n := CELLS + 3              # one row spare all round, for smooth normals
	var hs := PackedFloat32Array()
	var ks := PackedColorArray()
	hs.resize(n * n)
	ks.resize(n * n)
	for j in n:
		for i in n:
			var x := key.x * TILE + (i - 1) * step_m
			var z := key.y * TILE + (j - 1) * step_m
			var kind := land.kind(x, -z)
			var c := Color(0, 0, 0)
			if kind == "rock":
				c.r = 1.0
			elif kind == "weed":
				c.g = 1.0
			elif kind == "mud":
				c.b = 1.0
			ks[j * n + i] = c
			hs[j * n + i] = -land.depth_m(x, -z)
	# The kinds are blurred first, so they rise gently.
	for j in n:
		for i in n:
			var r := (ks[j * n + i].r * 2.0 + ks[j * n + maxi(i - 1, 0)].r + ks[j * n + mini(i + 1, n - 1)].r + ks[maxi(j - 1, 0) * n + i].r + ks[mini(j + 1, n - 1) * n + i].r) / 6.0
			hs[j * n + i] += _lift(key.x * TILE + (i - 1) * step_m, key.y * TILE + (j - 1) * step_m, r)
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var cc := PackedColorArray()
	var idx := PackedInt32Array()
	var m := CELLS + 1
	for j in m:
		for i in m:
			var at := (j + 1) * n + i + 1
			v.append(Vector3(i * step_m, hs[at], j * step_m))
			nn.append(Vector3(hs[at - 1] - hs[at + 1], 2.0 * step_m, hs[at - n] - hs[at + n]).normalized())
			cc.append(ks[at] * 0.4 + ks[at - 1] * 0.15 + ks[at + 1] * 0.15 + ks[at - n] * 0.15 + ks[at + n] * 0.15)
			if i < CELLS and j < CELLS:
				var a := j * m + i
				idx.append_array([a, a + 1, a + m, a + 1, a + m + 1, a + m])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = nn
	arrays[Mesh.ARRAY_COLOR] = cc
	arrays[Mesh.ARRAY_INDEX] = idx
	# Loose stones and sea grass.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var stones: Array[Transform3D] = []
	var grass: Array[Transform3D] = []
	var kelp: Array[Transform3D] = []
	for t in int(4500 * amount):
		var fx := rng.randf() * CELLS
		var fz := rng.randf() * CELLS
		var i := int(fx)
		var j := int(fz)
		var at := (j + 1) * n + i + 1
		var h := lerpf(lerpf(hs[at], hs[at + 1], fx - i), lerpf(hs[at + n], hs[at + n + 1], fx - i), fz - j)
		var k := ks[at]
		var luck := rng.randf()
		var p := Vector3(fx * step_m, h, fz * step_m)
		var stony := k.r > 0.5
		# Meadows have bare lanes in them, and stones lie in fields.
		var patch := _dune.get_noise_2d((key.x * TILE + p.x) * 1.7 + 900.0, (key.y * TILE + p.z) * 1.7)
		if north > 0.5 and h > -42.0 and (stony or k.g > 0.5) and luck < 0.30 + patch * 0.5:
			kelp.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.5)), p - Vector3(0, 0.1, 0)))
		elif k.g > 0.5 and patch > -0.25 and luck > 0.02:
			grass.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.7, 1.0, 1.7) * rng.randf_range(0.6, 1.5)), p))
		elif luck < (0.09 if stony else 0.004 + 0.05 * maxf(patch - 0.15, 0.0) + 0.006 * north):
			var s := 0.22 + pow(rng.randf(), 5.0) * (3.6 if stony else 1.0 + 2.4 * north)
			stones.append(Transform3D(Basis.from_euler(Vector3(rng.randf(), rng.randf() * TAU, rng.randf())).scaled(Vector3(s, s * rng.randf_range(0.5, 0.9), s)), p - Vector3(0, s * 0.25, 0)))
	_lock.lock()
	_done.append({"key": key, "arrays": arrays, "stones": stones, "grass": grass, "kelp": kelp, "shape": rng.randi() % 6, "land": land})
	_lock.unlock()


func _gather() -> void:
	_lock.lock()
	var ready := _done.duplicate()
	_done.clear()
	_lock.unlock()
	for d: Dictionary in ready:
		var key: Vector2i = d.key
		if _coming.has(key):
			WorkerThreadPool.wait_for_task_completion(_coming[key])
			_coming.erase(key)
		if d.land != terrain or _tiles.has(key):
			continue
		var root := Node3D.new()
		root.position = Vector3(key.x * TILE, 0, key.y * TILE)
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, d.arrays)
		var floor_mesh := MeshInstance3D.new()
		floor_mesh.mesh = mesh
		floor_mesh.material_override = _ground
		floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(floor_mesh)
		if not d.stones.is_empty():
			root.add_child(_many(_rocks[d.shape], d.stones, _stone, SIGHT))
		if not d.grass.is_empty():
			root.add_child(_many(_tuft, d.grass, _weed, 120.0))
		if not d.kelp.is_empty():
			root.add_child(_many(_kelp, d.kelp, _weed, 130.0))
		add_child(root)
		_tiles[key] = root


func _many(mesh: Mesh, places: Array[Transform3D], mat: Material, reach: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = places.size()
	for i in places.size():
		mm.set_instance_transform(i, places[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = reach
	return node


# --- Wrecks, ridges and boulder fields ------------------------------------------

func _place_features(eye: Vector2) -> void:
	var cell := Vector2i((eye / 200.0).floor())
	if cell == _feature_cell:
		return
	_feature_cell = cell
	var here := {}
	for f: Dictionary in terrain.features(Rect2(eye.x - 700.0, -eye.y - 700.0, 1400.0, 1400.0)):
		here[f.id] = true
		if _features.has(f.id):
			continue
		var node := _feature(f)
		add_child(node)
		_features[f.id] = node
	for id: String in _features.keys():
		if not here.has(id):
			(_features[id] as Node3D).queue_free()
			_features.erase(id)


func _feature(f: Dictionary) -> Node3D:
	var root := Node3D.new()
	var x: float = f.x_m
	var z: float = -f.y_m
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(f.id)
	root.position = Vector3(x, _height(x, z), z)
	root.rotation.y = -deg_to_rad(f.heading_deg)
	match f.kind:
		"wreck":
			var id := "trawler" if f.size_m < 50.0 else ("orsa" if f.size_m < 66.0 else "ankara")
			var ship: ShipModel = (load("res://assets/ships/%s.tscn" % id) as PackedScene).instantiate()
			ship.paint = _drowned(Color(0.17, 0.11, 0.075))
			var s: float = f.size_m / ship.length_m
			ship.scale = Vector3.ONE * s
			# Lying over on one side and following the slope, one end deeper than the other, half swallowed by the bottom.
			var side := 1.0 if rng.randf() < 0.5 else -1.0
			var list := deg_to_rad(rng.randf_range(20.0, 46.0)) * side
			var ahead: Vector2 = Vector2(sin(root.rotation.y), cos(root.rotation.y)) * -f.size_m * 0.36
			var bow := _height(x + ahead.x, z + ahead.y)
			var stern := _height(x - ahead.x, z - ahead.y)
			ship.rotation = Vector3(atan2(bow - stern, f.size_m * 0.72) + deg_to_rad(rng.randf_range(0.5, 1.6)) * (1.0 if rng.randf() < 0.5 else -1.0), 0, list)
			var deep := (ship.beam_m * 0.5 * absf(sin(list)) + ship.draught_m * cos(list)) * s
			ship.position.y = (bow + stern) * 0.25 + root.position.y * 0.5 - root.position.y + deep * (1.0 - WRECKS[id])
			root.add_child(_drift(ship.beam_m * s, f.size_m, -side, rng, root))
			_overgrow(ship, id, rng)
			root.add_child(ship)
			root.add_child(_strew(rng, f.size_m * 0.6, 26, 0.3, 1.5, x, z, root.rotation.y))
		"ridge":
			var n := int(f.size_m / 5.0)
			var places: Array[Transform3D] = []
			for i in n:
				var t := (i + rng.randf()) / n * 2.0 - 1.0
				var bulk := (1.0 - t * t) * rng.randf_range(4.0, 9.0) + 2.0
				var p := Vector3(rng.randfn(0.0, 4.0) + sin(t * 5.0) * 6.0, 0, t * f.size_m * 0.5)
				places.append(_seat(p, Vector3(bulk * 0.8, bulk * 0.42, bulk * 1.3), rng, x, z, root))
			root.add_child(_many(_rocks[rng.randi() % 6], places, _stone, SIGHT * 1.4))
			root.add_child(_strew(rng, f.size_m * 0.45, 60, 0.4, 2.2, x, z, root.rotation.y))
		_:
			root.add_child(_strew(rng, f.size_m, int(12 + f.size_m), 0.6, 4.2, x, z, root.rotation.y))
			if rng.randf() < 0.09:
				_lost_aircraft(root, rng, f.size_m)
	# Fish gather round anything that stands up from the bottom, and most of all round wrecks.
	for i in (3 if f.kind == "wreck" else rng.randi_range(0, 1)):
		var fish := Shoal.new()
		fish.gather(rng, rng.randf_range(12.0, 26.0))
		fish.position.y = rng.randf_range(4.0, 7.0) + i * 3.0
		root.add_child(fish)
	return root


## Silt banked up against a wreck by the current, higher on one side, and dark where it meets her.
func _drift(beam: float, length: float, high: float, rng: RandomNumberGenerator, root: Node3D) -> MeshInstance3D:
	var along := 56
	var across := 36
	var seed_at := rng.randf() * 1000.0
	var top := clampf(beam * 0.24, 1.0, 3.6)
	var at := func(i: int, j: int) -> Array:
		var t := (float(i) / along * 2.0 - 1.0) * 1.22
		var v := (float(j) / across * 2.0 - 1.0) * beam * 2.1
		var hull := beam * 0.52 * maxf(1.0 - pow(absf(t), 2.6), 0.0)
		var off := maxf(absf(v) - hull, 0.0) + maxf(absf(t) - 0.98, 0.0) * length * 0.5
		var lee := 0.5 + 0.5 * tanh(v * high / beam * 3.0)
		var bank := top * lerpf(0.45, 1.0, lee) * (0.75 + 0.9 * _dune.get_noise_2d(t * length * 1.3 + seed_at, v * 0.8))
		var p := Vector3(v, 0, t * length * 0.5)
		var q := p.rotated(Vector3.UP, root.rotation.y)
		var heap := exp(-pow(off / (beam * lerpf(0.34, 0.62, lee)), 1.5))
		p.y = _height(root.position.x + q.x, root.position.z + q.z) - root.position.y + bank * heap - 0.35
		# Silt by the hull, thinning into whatever ground lies round about.
		var ground := terrain.kind(root.position.x + q.x, -root.position.z - q.z)
		var c := Color(1.0 if ground == "rock" else 0.0, 1.0 if ground == "weed" else 0.0, 1.0 if ground == "mud" else 0.0).lerp(Color(0.0, 0.0, 0.35), smoothstep(0.12, 0.6, heap))
		c.a = clampf(0.30 + off / (beam * lerpf(0.55, 0.30, lee)), 0.0, 1.0)
		return [p, c]
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var cc := PackedColorArray()
	var idx := PackedInt32Array()
	for i in along + 1:
		for j in across + 1:
			var here: Array = at.call(i, j)
			v.append(here[0])
			cc.append(here[1])
	var row := across + 1
	for i in along + 1:
		for j in row:
			var a := v[mini(i + 1, along) * row + j] - v[maxi(i - 1, 0) * row + j]
			var b := v[i * row + mini(j + 1, across)] - v[i * row + maxi(j - 1, 0)]
			nn.append(a.cross(b).normalized())
			if i < along and j < across:
				var k := i * row + j
				idx.append_array([k, k + 1, k + row, k + 1, k + row + 1, k + row])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = nn
	arrays[Mesh.ARRAY_COLOR] = cc
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _ground
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## Weed and soft growth on whatever of her faces up. The places are found once for each kind of ship.
func _overgrow(ship: ShipModel, id: String, rng: RandomNumberGenerator) -> void:
	if not _footholds.has(id):
		var found: Array[Transform3D] = []
		var scene := ship.model.instantiate()
		var body := scene.find_child("body", true, false) as MeshInstance3D
		for i in body.mesh.get_surface_count():
			var made_of := body.mesh.surface_get_material(i)
			if made_of == null or made_of.resource_name not in ["hull", "deck", "wood", "wooddeck", "paint", "white"]:
				continue
			var arrays := body.mesh.surface_get_arrays(i)
			var pts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var ups: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var tries := mini(pts.size(), 700)
			for t in tries:
				var k := rng.randi() % pts.size()
				if pts[k].y > -ship.draught_m * 0.6:
					var up := ups[k]
					found.append(Transform3D(Basis(Quaternion(Vector3.UP, up)) if up.y > -0.99 else Basis.FLIP_Y, pts[k]))
		scene.free()
		_footholds[id] = found
	var tilt := ship.transform.basis.orthonormalized()
	var places: Array[Transform3D] = []
	for t: Transform3D in _footholds[id]:
		var up := tilt * t.basis.y
		if up.y > 0.25 and rng.randf() < 0.55 * amount:
			# It grows towards the light, not square to the plate.
			var lean := tilt.inverse() * up.lerp(Vector3.UP, 0.6).normalized()
			places.append(Transform3D(Basis(Quaternion(Vector3.UP, lean)) * Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(0.8, 0.55, 0.8) * rng.randf_range(0.5, 1.5) / ship.scale.x), t.origin))
	if not places.is_empty():
		ship.add_child(_many(_tuft, places, _weed, 120.0))


func _drowned(rust: Color) -> Dictionary:
	var d := {"all": {"paint": rust, "camo_on": 0.0, "wear": 1.0, "growth": 1.0, "boot_top": -100.0, "rough": 0.95, "metal": 0.0, "planks": 0.0}, "paint": {"paint": rust}}
	for gone: String in ["uniform", "skin", "cap", "lamp", "glass", "canvas"]:
		d[gone] = GONE
	return d


## A floatplane that did not come home, one wing in the silt.
func _lost_aircraft(root: Node3D, rng: RandomNumberGenerator, spread: float) -> void:
	var plane: ShipModel = (load("res://assets/ships/he115.tscn") as PackedScene).instantiate()
	plane.paint = _drowned(Color(0.15, 0.15, 0.13))
	plane.rotation = Vector3(deg_to_rad(rng.randf_range(-12.0, -5.0)), rng.randf() * TAU, deg_to_rad(rng.randf_range(9.0, 16.0)))
	plane.position = Vector3(spread * 0.5 + 12.0, 2.3, 0)
	var at := plane.position.rotated(Vector3.UP, root.rotation.y) + root.position
	plane.position.y += _height(at.x, at.z) - root.position.y
	root.add_child(plane)


func _strew(rng: RandomNumberGenerator, spread: float, count: int, least: float, most: float, x: float, z: float, turn: float) -> Node3D:
	var holder := Node3D.new()
	holder.rotation.y = -turn          # undo the feature's own turn, so heights are looked up simply
	var sets: Array = [[] as Array[Transform3D], [] as Array[Transform3D]]
	for i in count:
		var a := rng.randf() * TAU
		var p := Vector3(cos(a), 0, sin(a)) * spread * sqrt(rng.randf())
		var s := least + pow(rng.randf(), 2.5) * (most - least)
		(sets[i % 2] as Array[Transform3D]).append(_seat(p, Vector3(s, s * rng.randf_range(0.5, 0.85), s), rng, x, z, null))
	for i in 2:
		if not (sets[i] as Array).is_empty():
			holder.add_child(_many(_rocks[(rng.randi() + i) % 6], sets[i], _stone, SIGHT))
	return holder


func _seat(p: Vector3, size: Vector3, rng: RandomNumberGenerator, x: float, z: float, root: Node3D) -> Transform3D:
	var q := p.rotated(Vector3.UP, root.rotation.y) if root else p
	p.y = _height(x + q.x, z + q.z) - _height(x, z) - size.y * 0.3
	return Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU if root == null else rng.randf_range(-0.4, 0.4), rng.randf_range(-0.2, 0.2))) * Basis.from_scale(size), p)


# --- Shapes ----------------------------------------------------------------------

func _rock(which: int) -> ArrayMesh:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 22
	ball.rings = 12
	var a := ball.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var cell := FastNoiseLite.new()
	cell.seed = 100 + which
	cell.noise_type = FastNoiseLite.TYPE_CELLULAR
	cell.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	cell.frequency = 0.75
	var soft := FastNoiseLite.new()
	soft.seed = which
	soft.frequency = 0.9
	soft.fractal_octaves = 3
	for i in v.size():
		var p := v[i]
		v[i] = p * (0.86 + 0.34 * cell.get_noise_3dv(p) + 0.30 * soft.get_noise_3dv(p))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in a[Mesh.ARRAY_INDEX]:
		st.set_smooth_group(0)
		st.add_vertex(v[i])
	st.index()
	st.generate_normals()
	return st.commit()


## A tuft of so many blades, each so wide at the foot, growing within a circle.
func _grass(blades: int, wide: float, spread: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for b in blades:
		var a := rng.randf() * TAU
		var foot := Vector3(cos(a), 0, sin(a)) * rng.randf() * spread
		var side := Vector3(-sin(a * 3.1), 0, cos(a * 3.1)) * wide
		var tall := rng.randf_range(0.45, 1.0)
		var lean := Vector3(rng.randfn(0, 0.16), 0, rng.randfn(0, 0.16))
		st.set_color(Color(rng.randf(), 0, 0))
		var last := foot
		for k in 3:
			var f0 := k / 3.0
			var f1 := (k + 1) / 3.0
			var next := foot + Vector3(0, tall * f1, 0) + lean * f1 * f1
			var w0 := side * (1.0 - f0 * 0.5)
			var w1 := side * (1.0 - f1 * 0.7)
			for q: Array in [[last - w0, f0], [last + w0, f0], [next + w1, f1], [last - w0, f0], [next + w1, f1], [next - w1, f1]]:
				st.set_uv(Vector2(0, q[1]))
				st.set_normal(Vector3.UP)
				st.add_vertex(q[0])
			last = next
	return st.commit()


## Kelp: a bare stalk as thick as a wrist, and a hand of long straps that hang over at the top.
func _fronds() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	for plant in 2:
		var foot := Vector3(rng.randfn(0, 0.35), 0, rng.randfn(0, 0.35)) * plant
		var stalk := rng.randf_range(0.7, 1.2)
		var top := foot + Vector3(rng.randfn(0, 0.12), stalk, rng.randfn(0, 0.12))
		st.set_color(Color(rng.randf(), 0, 0))
		_strap(st, PackedVector3Array([foot, foot.lerp(top, 0.5), top]), PackedFloat32Array([0.035, 0.025, 0.03]), 0.0, 0.25, 0.4)
		_strap(st, PackedVector3Array([foot, foot.lerp(top, 0.5), top]), PackedFloat32Array([0.035, 0.025, 0.03]), 1.57, 0.25, 0.4)
		for b in 7:
			var a := TAU * (b + rng.randf() * 0.7) / 7.0
			var out := Vector3(cos(a), 0, sin(a))
			var length := rng.randf_range(0.7, 1.5)
			var line := PackedVector3Array()
			for k in 5:
				var f := k / 4.0
				line.append(top + out * length * (f * 0.75) + Vector3(0, length * (0.55 * f - 0.95 * f * f), 0))
			_strap(st, line, PackedFloat32Array([0.02, 0.07, 0.085, 0.06, 0.008]), a + 1.57, 0.4, 1.0)
	return st.commit()


## A ribbon along a line, so wide at each point (half width), turned to face across `turn`.
func _strap(st: SurfaceTool, line: PackedVector3Array, wide: PackedFloat32Array, turn: float, from: float, to: float) -> void:
	var side := Vector3(cos(turn), 0, sin(turn))
	for k in line.size() - 1:
		var f0 := lerpf(from, to, float(k) / (line.size() - 1))
		var f1 := lerpf(from, to, float(k + 1) / (line.size() - 1))
		var a := side * wide[k]
		var b := side * wide[k + 1]
		for q: Array in [[line[k] - a, f0], [line[k] + a, f0], [line[k + 1] + b, f1], [line[k] - a, f0], [line[k + 1] + b, f1], [line[k + 1] - b, f1]]:
			st.set_uv(Vector2(0, q[1]))
			st.set_normal(Vector3.UP)
			st.add_vertex(q[0])
