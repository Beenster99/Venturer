class_name ShipModel
extends Node3D
## One vessel's looks: paint, wear and moving parts. Origin amidships on the waterline, bow -Z.
## It is told what to show by SeaWorld and works nothing out about the battle.

@export var ship_id := ""
@export var length_m := 90.0
@export var beam_m := 10.0
@export var draught_m := 3.5
@export var model: PackedScene
@export var ao: Texture2D
## Material name -> settings for ship.gdshader. "all" applies to every one.
@export var paint: Dictionary = {}
## Electric lamps of a ship that shows herself at night: place, and kind (0 plain, 1 red, 2 green, 3 masthead).
@export var lamps: PackedVector4Array = []

const NOISE := preload("res://world/sky/cloud_shape.res")
const SHADER := preload("res://assets/ships/ship.gdshader")
const WIRE := preload("res://assets/ships/wire.gdshader")
const LAMP := preload("res://assets/ships/lamp.gdshader")
const LAMP_COLOURS: Array[Color] = [Color(1.0, 0.74, 0.44), Color(1.0, 0.10, 0.05), Color(0.10, 1.0, 0.35), Color(1.0, 0.88, 0.66)]
const BASE := {
	"metal": {"paint": Color(0.16, 0.16, 0.17), "rough": 0.5, "metal": 0.6}, "gun": {"paint": Color(0.19, 0.21, 0.23), "rough": 0.42, "metal": 0.35},
	"dark": {"paint": Color(0.025, 0.025, 0.028), "rough": 0.8}, "brass": {"paint": Color(0.52, 0.36, 0.14), "rough": 0.38, "metal": 0.9},
	"canvas": {"paint": Color(0.42, 0.40, 0.34), "rough": 0.95}, "wood": {"paint": Color(0.34, 0.24, 0.15), "rough": 0.85},
	"glass": {"paint": Color(0.02, 0.03, 0.035), "rough": 0.06, "wear": 0.0}, "lamp": {"paint": Color(0.75, 0.78, 0.8), "rough": 0.08, "wear": 0.0},
	"soot": {"paint": Color(0.035, 0.033, 0.032), "rough": 0.9}, "charge": {"paint": Color(0.10, 0.11, 0.12), "rough": 0.6},
	"uniform": {"paint": Color(0.035, 0.045, 0.075), "rough": 0.95, "wear": 0.0}, "skin": {"paint": Color(0.55, 0.36, 0.26), "rough": 0.7, "wear": 0.0},
	"cap": {"paint": Color(0.75, 0.75, 0.72), "rough": 0.9, "wear": 0.0}, "red": {"paint": Color(0.4, 0.02, 0.02)}, "green": {"paint": Color(0.02, 0.25, 0.08)},
	"deck": {"paint": Color(0.17, 0.17, 0.165), "rough": 0.8},
}

var parts: Dictionary = {}
var _materials: Array[ShaderMaterial] = []
var _lit := 0.0
var _way := 0.0
var _lights: MultiMeshInstance3D


func _ready() -> void:
	if model == null:
		return
	var m := model.instantiate()
	add_child(m)
	var made: Dictionary = {}
	for node: Node in m.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		parts[String(mi.name)] = mi
		for i in mi.mesh.get_surface_count():
			var id := mi.mesh.surface_get_material(i).resource_name if mi.mesh.surface_get_material(i) else "paint"
			if not made.has(id):
				made[id] = _material(id)
			mi.set_surface_override_material(i, made[id])


func _material(id: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	if id == "wire" or id == "rail":
		mat.shader = WIRE
		mat.set_shader_parameter("radius", 0.012 if id == "wire" else 0.016)
		mat.set_shader_parameter("paint", Color(0.10, 0.10, 0.11) if id == "wire" else (paint.get("paint", {}) as Dictionary).get("paint", Color(0.4, 0.42, 0.44)))
		return mat
	mat.shader = SHADER
	mat.set_shader_parameter("ao_tex", ao)
	mat.set_shader_parameter("noise_tex", NOISE)
	for source: Dictionary in [BASE.get(id, {}), paint.get("all", {}), paint.get(id, {})]:
		for key: String in source:
			mat.set_shader_parameter(key, source[key])
	_materials.append(mat)
	return mat


## Foam climbs her side when she moves through the water, metres a second.
func make_way(speed_mps: float) -> void:
	if absf(speed_mps - _way) < 0.15 and (speed_mps > 0.0 or _way == 0.0):
		return
	_way = speed_mps
	for m in _materials:
		m.set_shader_parameter("half_len", length_m * 0.5)
		m.set_shader_parameter("wash", _way)


## Lamps on (1) or off (0). Far off each lamp is still a point of light, too small to be seen as a bulb.
func light_up(on: float) -> void:
	if is_equal_approx(on, _lit) or not is_inside_tree():
		return
	_lit = on
	for m in _materials:
		m.set_shader_parameter("lit", on)
	if _lights == null and not lamps.is_empty():
		_lights = MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE
		mm.mesh = quad
		mm.instance_count = lamps.size()
		for i in lamps.size():
			var l := lamps[i]
			mm.set_instance_transform(i, Transform3D(Basis(), Vector3(l.x, l.y, l.z)))
			var c := LAMP_COLOURS[int(l.w)]
			c.a = 3.0 if l.w > 0.5 else 1.0
			mm.set_instance_color(i, c)
		_lights.multimesh = mm
		var mat := ShaderMaterial.new()
		mat.shader = LAMP
		_lights.material_override = mat
		_lights.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_lights.extra_cull_margin = 4.0
		add_child(_lights)
	if _lights:
		_lights.visible = on > 0.0
		(_lights.material_override as ShaderMaterial).set_shader_parameter("lit", on)


## Turns a gun or searchlight: degrees clockwise from the bow.
func train(part: String, bearing_deg: float) -> void:
	if parts.has(part):
		(parts[part] as Node3D).rotation.y = -deg_to_rad(bearing_deg)
