class_name Coast
extends Node3D
## A mountainous coast far off across the water: Norway or Crete as a submarine sees them. Shapes come from CoastShape,
## so the land is always in the same place on every machine.

var _shape: CoastShape


## Builds the land once, while loading. dry = 1 for the bare brown hills of the Mediterranean. Coordinates are the patrol area's own, metres east and north.
func build(shape: CoastShape, dry := 0.0) -> void:
	_shape = shape
	for c in get_children():
		c.queue_free()
	if shape == null:
		return
	var m := ShaderMaterial.new()
	m.shader = load("res://world/coast/coast.gdshader")
	m.set_shader_parameter("noise_tex", load("res://world/sky/cloud_shape.res"))
	m.set_shader_parameter("snow_line", shape.snow_line)
	m.set_shader_parameter("dry", dry)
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
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.extra_cull_margin = 2000.0
	add_child(n)


func step(origin_x: float, origin_z: float) -> void:
	position = Vector3(-origin_x, 0, -origin_z)
