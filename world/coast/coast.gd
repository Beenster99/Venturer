class_name Coast
extends Node3D
## A mountainous coast far off across the water: Norway or Crete as a submarine sees them. Shapes come from CoastShape,
## so the land is always in the same place on every machine.

const FAR_STEP := 190.0           ## between the corners of the shore as drawn far off, along it
const FAR_ROWS := 41
const FAR_FROM := -4200.0
const FAR_TO := 2000.0
const NEAR_M := 9000.0           ## with the shore this near, a stretch of it is drawn finely

var _shape: CoastShape
var _far: ShaderMaterial
var _close: ShaderMaterial
var _detail: CoastDetail
var amount := 1.0                 ## how much stands on the land near by, 0.25 on low to 1.4 on ultra
var _patch: Node3D
var _laid := {}                   # what the fine stretch was made from
var _clear: Array[Vector3] = []   # x, z and how far trees keep off
var _patch_at := INF              # how far along the coast the fine stretch lies
var _next := {}                   # the stretch being worked out
var _job := -1
var _hamlet: Node3D
var _marked := false              # the patrol has landmarks of its own, so nothing else ashore may pass for one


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
	_laid = {}
	_clear.clear()
	_marked = false
	if shape == null:
		return
	var m := ShaderMaterial.new()
	m.shader = _shader("coast")
	_detail = CoastDetail.new(shape, 1.0 if dry > 0.5 else 0.0, amount)
	m.set_shader_parameter("ground_tex", CoastDetail.GROUND)
	m.set_shader_parameter("plain_from", 0.0 if amount < 0.4 else (2200.0 if amount < 0.8 else 1e9))
	m.set_shader_parameter("mean_line", shape.distance)
	m.set_shader_parameter("snow_line", shape.snow_line)
	m.set_shader_parameter("dry", dry)
	m.set_shader_parameter("hole", Vector4(0, 0, 0, 0))
	m.set_shader_parameter("lie", Vector4(shape._along.x, shape._along.y, shape._in.x, shape._in.y))
	_far = m
	_close = m.duplicate()
	_close.set_shader_parameter("fine", 1.0)
	# The skerries and shore finely, the mountains behind them more coarsely.
	_strip(FAR_FROM, FAR_TO, FAR_ROWS, FAR_STEP, 34000.0, m)
	if amount < 0.8:
		_strip(1500.0, 14500.0, 40, 330.0 if amount < 0.4 else 270.0, 52000.0, m)
	else:
		_strip(1500.0, 14500.0, 66, 200.0, 52000.0, m)


## Low and Medium work out the air and the soft light at the corners of the mesh only.
func _shader(of: String) -> Shader:
	return load("res://world/coast/%s%s.gdshader" % [of, "_plain" if amount < 0.8 else ""])


func _strip(near: float, far: float, rows: int, step: float, half: float, m: ShaderMaterial) -> void:
	var cols := int(half * 2.0 / step) + 1
	var points := PackedVector3Array()
	points.resize(cols * rows)
	for j in rows:
		var s := lerpf(near, far, pow(float(j) / (rows - 1), 1.25 if near > 0.0 else 1.0))
		for i in cols:
			var p := _shape.place((i - cols / 2) * step, s)
			points[j * cols + i] = Vector3(p.x, maxf(_shape.height(p.x, p.y), -12.0), -p.y)
	for mesh in knit(points, cols, rows, 8):
		add_child(_hang(mesh, m))


func _hang(mesh: ArrayMesh, m: ShaderMaterial) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.extra_cull_margin = 200.0      # the earth's curve lowers what is far off
	return n


## pieces: cut into so many lengths along the shore, so that those behind the camera are not drawn.
static func knit(points: PackedVector3Array, cols: int, rows: int, pieces := 1) -> Array[ArrayMesh]:
	var normals := PackedVector3Array()
	normals.resize(points.size())
	for j in rows:
		for i in cols:
			var k := j * cols + i
			var a := points[k + (1 if i < cols - 1 else 0)] - points[k - (1 if i > 0 else 0)]
			var b := points[k + (cols if j < rows - 1 else 0)] - points[k - (cols if j > 0 else 0)]
			var n := a.cross(b).normalized()
			normals[k] = n if n.y > 0.0 else -n
	var out: Array[ArrayMesh] = []
	for piece in pieces:
		var from := (cols - 1) * piece / pieces
		var wide := (cols - 1) * (piece + 1) / pieces - from + 1
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var index := PackedInt32Array()
		for j in rows:
			v.append_array(points.slice(j * cols + from, j * cols + from + wide))
			n.append_array(normals.slice(j * cols + from, j * cols + from + wide))
			for i in wide - 1:
				var k := j * cols + from + i
				# Squares wholly under the sea are left out.
				if j < rows - 1 and maxf(maxf(points[k].y, points[k + 1].y), maxf(points[k + cols].y, points[k + cols + 1].y)) > -4.0:
					var m := j * wide + i
					index.append_array([m, m + 1, m + wide, m + 1, m + wide + 1, m + wide])
		if index.is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = n
		arrays[Mesh.ARRAY_INDEX] = index
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.append(mesh)
	return out


func snow_line() -> float:
	return _shape.snow_line if _shape else 5000.0


## Height of the land or the water's edge at a place in the patrol area, east and north; 0 with no coast.
func ground(x_m: float, y_m: float) -> float:
	return maxf(_detail.height(x_m, y_m), 0.0) if _shape else 0.0


## Height at which something ashore must stand to touch the ground as it is drawn just now. Beyond the fine stretch the ground
## has few corners, and may lie many metres from its true height.
func stands(x_m: float, y_m: float) -> float:
	if _shape == null:
		return 0.0
	var a := Vector2(x_m, y_m).dot(_shape._along)
	var s := Vector2(x_m, y_m).dot(_shape._in) - _shape.distance
	var off := s - _detail.shore(a)
	var fine: bool = _patch != null and absf(a - _patch_at) < CoastDetail.HALF - 20.0 and off > CoastDetail.FROM + 20.0 and off < CoastDetail.TO - 20.0
	if fine or s >= FAR_TO:
		return ground(x_m, y_m)
	var row := (FAR_TO - FAR_FROM) / (FAR_ROWS - 1)
	var i := floorf(a / FAR_STEP)
	var j := floorf((s - FAR_FROM) / row)
	var u := a / FAR_STEP - i
	var v := (s - FAR_FROM) / row - j
	var at := func(di: float, dj: float) -> float:
		var p := _shape.place((i + di) * FAR_STEP, FAR_FROM + (j + dj) * row)
		return maxf(_shape.height(p.x, p.y), -12.0)
	var h := 0.0
	if u + v <= 1.0:
		h = at.call(0.0, 0.0) * (1.0 - u - v) + at.call(1.0, 0.0) * u + at.call(0.0, 1.0) * v
	else:
		h = at.call(1.0, 1.0) * (u + v - 1.0) + at.call(1.0, 0.0) * (1.0 - v) + at.call(0.0, 1.0) * (1.0 - u)
	return maxf(h, 0.0)


## The sim's landmarks in the words of a shore target: each faces the sea.
func marks(list: Array) -> Array:
	var out := []
	if _shape:
		for m: Dictionary in list:
			out.append(Landmark.as_target(m, fposmod(_shape.bearing_deg + 180.0, 360.0), _detail.dry > 0.5))
	return out


## Where the shore runs at a distance along the coast, looking inland from a place off it: metres inland of the mean line.
func shore_at(along: float, from: float) -> float:
	for i in 160:
		var s := from + i * 15.0
		var p := _shape.place(along, s)
		if _shape.height(p.x, p.y) > 1.0:
			return s
	return INF


## Buildings the patrol is after: [{x_m, y_m, heading_deg, kind}]. Trees and villages keep clear of them and some stand on levelled ground.
func make_room(targets: Array) -> void:
	_clear.clear()
	var pads: Array[Vector4] = []
	var sizes: Array[Vector4] = []
	_marked = false
	for t: Dictionary in targets.slice(0, 8):
		var kind := String(t.get("kind", "")).trim_suffix("_north")
		_marked = _marked or kind in Landmark.KINDS
		_clear.append(Vector3(t.x_m, -float(t.y_m), ShoreTarget.REACH.get(kind, 40.0)))
		if ShoreTarget.LEVEL.has(kind) and ground(t.x_m, t.y_m) > 1.5:
			var half: Vector2 = ShoreTarget.LEVEL[kind]
			var h := deg_to_rad(float(t.get("heading_deg", 0.0)))
			pads.append(Vector4(t.x_m, -float(t.y_m), ground(t.x_m, t.y_m), 18.0))
			sizes.append(Vector4(half.x, half.y, sin(h), -cos(h)))
		if ShoreTarget.BANKS.has(kind):
			var bank: Vector3 = ShoreTarget.BANKS[kind]
			var h := deg_to_rad(float(t.get("heading_deg", 0.0)))
			for e: float in [-1.0, 1.0]:
				var mid := Vector2(t.x_m, -float(t.y_m)) + Vector2(cos(h), sin(h)) * e * (bank.x + bank.y)
				pads.append(Vector4(mid.x, mid.y, ground(t.x_m, t.y_m) + bank.z, 46.0))
				sizes.append(Vector4(5.0, bank.y, sin(h), -cos(h)))
				_clear.append(Vector3(mid.x, mid.y, bank.y))
	pads.resize(mini(pads.size(), 8))
	while pads.size() < 8:
		pads.append(Vector4.ZERO)
		sizes.append(Vector4.ZERO)
	for m: ShaderMaterial in [_far, _close]:
		if m:
			m.set_shader_parameter("pads", pads)
			m.set_shader_parameter("pad_size", sizes)
	if not _laid.is_empty():
		_lay(_laid)


## An explosion ashore lights the hillside for a moment. at: east, up, south in the patrol area.
func light_up(at: Vector3, size: float) -> void:
	var t := create_tween()
	t.tween_method(func(k: float) -> void:
		for m: ShaderMaterial in [_far, _close]:
			if m:
				m.set_shader_parameter("blast", Vector4(at.x, at.y, at.z, k)), 0.55 * size, 0.0, 1.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


func _free_at(p: Vector3, room: float) -> bool:
	for c in _clear:
		if Vector2(p.x - c.x, p.z - c.y).length_squared() < pow(c.z + room, 2.0):
			return false
	return true


func _lay(out: Dictionary) -> void:
	_laid = out
	if _patch:
		_patch.queue_free()
		_patch = null
	_patch_at = out.along
	if out.meshes.is_empty():
		_far.set_shader_parameter("hole", Vector4.ZERO)
		return
	_patch = Node3D.new()
	for mesh: ArrayMesh in out.meshes:
		_patch.add_child(_hang(mesh, _close))
	add_child(_patch)
	var line := Image.create_from_data(out.line.size(), 1, false, Image.FORMAT_RF, (out.line as PackedFloat32Array).to_byte_array())
	_far.set_shader_parameter("shore_tex", ImageTexture.create_from_image(line))
	_far.set_shader_parameter("hole", Vector4(out.along, CoastDetail.HALF - 20.0, CoastDetail.FROM + 20.0, CoastDetail.TO - 20.0))
	var farms: Array[Vector4] = out.farms.duplicate()
	while farms.size() < CoastDetail.MOST_FARMS:
		farms.append(Vector4.ZERO)
	_close.set_shader_parameter("farms", farms)
	if not out.trees.is_empty():
		var quad := QuadMesh.new()
		# Woods are kept in lengths of shore, so that those behind the camera are not drawn.
		for piece in 6:
			var stand: Array[Transform3D] = []
			var kinds := PackedColorArray()
			for i in out.trees.size():
				var at := (out.trees[i] as Transform3D).origin
				var along := (Vector2(at.x, -at.z).dot(_shape._along) - float(out.along)) / CoastDetail.HALF
				if clampi(int((along + 1.0) * 3.0), 0, 5) == piece and (_clear.is_empty() or _free_at(at, 0.0)):
					stand.append(out.trees[i])
					kinds.append(out.kinds[i])
			if stand.is_empty():
				continue
			var trees := _many(quad, "tree")
			trees.material_override.set_shader_parameter("tree_tex", preload("res://world/coast/trees.png"))
			trees.material_override.set_shader_parameter("face_tex", preload("res://world/coast/trees_n.png"))
			trees.material_override.set_shader_parameter("winter", 1.0 - smoothstep(300.0, 480.0, _shape.snow_line))
			_fill(trees.multimesh, stand, kinds)
	for thing: CoastDetail.Thing in out.things:
		if _marked and thing == CoastDetail.Thing.LIGHTHOUSE:
			continue
		var houses := _many(CoastDetail.model(thing), "house")
		var at: Array[Transform3D] = []
		var paint := PackedColorArray()
		for h: Array in out.things[thing]:
			if not _free_at((h[0] as Transform3D).origin, 12.0):
				continue
			at.append(h[0])
			paint.append(h[1])
		_fill(houses.multimesh, at, paint)


func _many(mesh: Mesh, shader: String) -> MultiMeshInstance3D:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_custom_data = true
	m.mesh = mesh
	var n := MultiMeshInstance3D.new()
	n.multimesh = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.extra_cull_margin = 200.0
	var mat := ShaderMaterial.new()
	mat.shader = _shader(shader)
	mat.set_shader_parameter("snow_line", _shape.snow_line)
	mat.set_shader_parameter("ground_tex", CoastDetail.GROUND)
	n.material_override = mat
	_patch.add_child(n)
	return n


static func _fill(m: MultiMesh, at: Array[Transform3D], data: PackedColorArray) -> void:
	m.instance_count = at.size()
	var all := PackedFloat32Array()
	all.resize(at.size() * 16)
	var k := 0
	for i in at.size():
		var t := at[i]
		for r in 3:
			all[k] = t.basis.x[r]
			all[k + 1] = t.basis.y[r]
			all[k + 2] = t.basis.z[r]
			all[k + 3] = t.origin[r]
			k += 4
		var c := data[i]
		all[k] = c.r
		all[k + 1] = c.g
		all[k + 2] = c.b
		all[k + 3] = c.a
		k += 4
	m.buffer = all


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
	_next = {"along": snappedf(along, _detail.cell())}      # the same corners, so the same trees, as last time
	if _patch_at == INF:
		_detail.work_out(_next)      # still loading
		_lay(_next)
	else:
		_job = WorkerThreadPool.add_task(_detail.work_out.bind(_next))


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
		var y := _detail.height(p.x, p.y) if name.begins_with("hut") else 0.0
		part.position = Vector3(p.x, y, -p.y)
		part.rotation.y = turn
