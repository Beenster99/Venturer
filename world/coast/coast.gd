class_name Coast
extends Node3D
## A mountainous coast far off across the water: Norway or Crete as a submarine sees them. Shapes come from CoastShape,
## so the land is always in the same place on every machine.

const NEAR_M := 9000.0           ## with the shore this near, a stretch of it is drawn finely
const PATCH := Vector2(5200.0, 3000.0)
const CELL := 26.0

var _shape: CoastShape
var _far: ShaderMaterial
var _close: ShaderMaterial
var _patch: MeshInstance3D
var _patch_at := INF              # how far along the coast the fine stretch lies
var _patch_in := 0.0
var _next := {}                   # the stretch being worked out
var _job := -1
var _hamlet: Node3D


## Builds the land once, while loading. dry = 1 for the bare brown hills of the Mediterranean. Coordinates are the patrol area's own, metres east and north.
func build(shape: CoastShape, dry := 0.0) -> void:
	if _job >= 0:
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1
	_shape = shape
	for c in get_children():
		c.queue_free()
	_patch = null
	_hamlet = null
	_patch_at = INF
	if shape == null:
		return
	var m := ShaderMaterial.new()
	m.shader = load("res://world/coast/coast.gdshader")
	m.set_shader_parameter("noise_tex", load("res://world/sky/cloud_shape.res"))
	m.set_shader_parameter("snow_line", shape.snow_line)
	m.set_shader_parameter("dry", dry)
	m.set_shader_parameter("hole", Vector4(0, 0, 0, 0))
	m.set_shader_parameter("lie", Vector4(shape._along.x, shape._along.y, shape._in.x, shape._in.y))
	_far = m
	_close = m.duplicate()
	_close.set_shader_parameter("fine", 1.0)
	# The skerries and shore finely, the mountains behind them more coarsely.
	_strip(-4200.0, 2000.0, 41, 190.0, 34000.0, m)
	_strip(1500.0, 14500.0, 40, 330.0, 52000.0, m)


func _strip(near: float, far: float, rows: int, step: float, half: float, m: ShaderMaterial) -> void:
	var cols := int(half * 2.0 / step) + 1
	var points := PackedVector3Array()
	points.resize(cols * rows)
	for j in rows:
		var s := lerpf(near, far, pow(float(j) / (rows - 1), 1.25 if near > 0.0 else 1.0))
		for i in cols:
			var p := _shape.place((i - cols / 2) * step, s)
			points[j * cols + i] = Vector3(p.x, maxf(_shape.height(p.x, p.y), -12.0), -p.y)
	var mesh := _knit(points, cols, rows)
	if mesh:
		add_child(_hang(mesh, m))


func _hang(mesh: ArrayMesh, m: ShaderMaterial) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.extra_cull_margin = 2000.0
	return n


static func _knit(points: PackedVector3Array, cols: int, rows: int) -> ArrayMesh:
	var normals := PackedVector3Array()
	normals.resize(points.size())
	var index := PackedInt32Array()
	for j in rows:
		for i in cols:
			var k := j * cols + i
			var a := points[k + (1 if i < cols - 1 else 0)] - points[k - (1 if i > 0 else 0)]
			var b := points[k + (cols if j < rows - 1 else 0)] - points[k - (cols if j > 0 else 0)]
			var n := a.cross(b).normalized()
			normals[k] = n if n.y > 0.0 else -n
			# Squares wholly under the sea are left out.
			if i < cols - 1 and j < rows - 1 and maxf(maxf(points[k].y, points[k + 1].y), maxf(points[k + cols].y, points[k + cols + 1].y)) > -4.0:
				index.append_array([k, k + 1, k + cols, k + 1, k + cols + 1, k + cols])
	if index.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Height of the land or the water's edge at a place in the patrol area, east and north; 0 with no coast.
func ground(x_m: float, y_m: float) -> float:
	return maxf(_shape.height(x_m, y_m), 0.0) if _shape else 0.0


## Where the shore runs at a distance along the coast, looking inland from a place off it: metres inland of the mean line.
func shore_at(along: float, from: float) -> float:
	for i in 160:
		var s := from + i * 15.0
		var p := _shape.place(along, s)
		if _shape.height(p.x, p.y) > 1.0:
			return s
	return INF


## Works out a fine stretch of shore. Runs beside the game, so it touches nothing but what it is given.
static func _refine(shape: CoastShape, along: float, inland: float, out: Dictionary) -> void:
	var cols := int(PATCH.x / CELL) + 1
	var rows := int(PATCH.y / CELL) + 1
	var points := PackedVector3Array()
	points.resize(cols * rows)
	for j in rows:
		for i in cols:
			var p := shape.place(along + (i - cols / 2) * CELL, inland + (j - rows / 2) * CELL)
			points[j * cols + i] = Vector3(p.x, maxf(shape.height(p.x, p.y), -12.0), -p.y)
	out.mesh = _knit(points, cols, rows)


func _lay(out: Dictionary) -> void:
	if _patch:
		_patch.queue_free()
		_patch = null
	_patch_at = out.along
	_patch_in = out.inland
	if out.mesh == null:
		_far.set_shader_parameter("hole", Vector4.ZERO)
		return
	_patch = _hang(out.mesh, _close)
	add_child(_patch)
	_far.set_shader_parameter("hole", Vector4(out.along, out.inland + _shape.distance, PATCH.x * 0.5 - CELL, PATCH.y * 0.5 - CELL))


func step(origin_x: float, origin_z: float) -> void:
	position = Vector3(-origin_x, 0, -origin_z)
	if _shape == null:
		return
	if _job >= 0:
		if WorkerThreadPool.is_task_completed(_job):
			WorkerThreadPool.wait_for_task_completion(_job)
			_job = -1
			_lay(_next)
		return
	var here := Vector2(origin_x, -origin_z)
	var out := here.dot(_shape._in) - _shape.distance
	if out < -NEAR_M or out > 4000.0:
		return
	var along := here.dot(_shape._along)
	if absf(along - _patch_at) < 900.0:
		return
	_next = {"along": along, "inland": -_shape._bays.get_noise_1d(along) * 2600.0 + PATCH.y * 0.5 - 1400.0}
	if _patch_at == INF:
		_refine(_shape, _next.along, _next.inland, _next)      # still loading
		_lay(_next)
	else:
		_job = WorkerThreadPool.add_task(_refine.bind(_shape, _next.along, _next.inland, _next))


func _exit_tree() -> void:
	if _job >= 0:
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1


## A few stone huts and a mole on the shore nearest an anchorage, or nothing.
func settle(place: Variant) -> void:
	if place == null or _shape == null:
		if _hamlet:
			_hamlet.queue_free()
			_hamlet = null
		return
	if _hamlet:
		return
	_hamlet = Node3D.new()
	add_child(_hamlet)
	var model: ShipModel = (load("res://world/harbour/hamlet.tscn") as PackedScene).instantiate()
	_hamlet.add_child(model)
	var along := Vector2(place.x_m, place.y_m).dot(_shape._along)
	var off := Vector2(place.x_m, place.y_m).dot(_shape._in) - _shape.distance
	# The gentlest bit of shore within a few hundred metres.
	var best := INF
	var where := Vector2(along, 0.0)
	for i in 21:
		var a := along + (i - 10) * 60.0
		var s := shore_at(a, off)
		if s == INF:
			continue
		var p := _shape.place(a, s + 60.0)
		var steep := _shape.height(p.x, p.y) + absf(i - 10) * 0.6
		if steep < best and _shape.height(p.x, p.y) > 1.0:
			best = steep
			where = Vector2(a, s)
	if best == INF:
		_hamlet.queue_free()
		_hamlet = null
		return
	# In the model +x points inland and +z along the shore.
	var turn := atan2(_shape._in.y, _shape._in.x)
	for name: String in model.parts:
		var part: Node3D = model.parts[name]
		var at := part.position
		var p := _shape.place(where.x + at.z, where.y + at.x)
		var y := _shape.height(p.x, p.y) if name.begins_with("hut") else 0.0
		part.position = Vector3(p.x, y, -p.y)
		part.rotation.y = turn
