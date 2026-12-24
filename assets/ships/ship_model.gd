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
## Finer models that stand in for plain parts near to: {scene, ao, part (moves with it), yaw (how the part rests, degrees
## clockwise from the bow), instead_of (names of plain parts), new_at (makes the part, here in her frame), floor (height of the deck beside a gun)}.
## A gun's own nodes: "elevate" (rotation.x about the trunnions) with "recoil" or "drum", and bare points "muzzle", "eye", "breech", "layer",
## "trainer", "loader", "wheel_layer", "wheel_trainer", "grip_l", "grip_r".
@export var fittings: Array[Dictionary] = []
## Where our boat carries a light gun, part "gun_aa": yaw, instead_of and new_at as above, stand = she has no pedestal of her own for the heavy one.
@export var top_gun: Dictionary = {}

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
	"deck": {"paint": Color(0.17, 0.17, 0.165), "rough": 0.8}, "egg": {"paint": Color(0.13, 0.065, 0.04), "rough": 0.22, "wear": 0.0},
}
## Paint and metal of the fittings, where an arm's length is near.
const FINE := {
	"all": {"edges": 1.0, "wear": 0.35, "salt": 0.3, "rough": 0.5}, "steel": {"paint": Color(0.30, 0.305, 0.31), "rough": 0.34, "metal": 0.85, "wear": 0.2}, "barrel": {"paint": Color(0.17, 0.195, 0.215), "rough": 0.42, "metal": 0.2},
	"brass": {"paint": Color(0.33, 0.25, 0.13), "rough": 0.36, "metal": 0.8, "wear": 0.1}, "rubber": {"paint": Color(0.022, 0.022, 0.022), "rough": 0.75, "wear": 0.0, "edges": 0.0}, "leather": {"paint": Color(0.11, 0.055, 0.025), "rough": 0.6, "wear": 0.0, "edges": 0.3},
	"wood": {"paint": Color(0.17, 0.10, 0.055), "rough": 0.5, "edges": 0.0, "wear": 0.0}, "gun": {"paint": Color(0.20, 0.235, 0.26), "rough": 0.46}, "deck": {"tread": 1.0, "paint": Color(0.10, 0.115, 0.125), "rough": 0.62, "wear": 0.5},
	"canvas": {"paint": Color(0.17, 0.165, 0.13), "wear": 0.0, "edges": 0.0, "rough": 0.95}, "dark": {"edges": 0.0}, "glass": {"edges": 0.0, "wear": 0.0, "rough": 0.05},
}
const GUNS := "res://assets/boats/guns/"
const NEAR := 70.0          ## metres within which the fine fittings are drawn

var parts: Dictionary = {}
var _materials: Array[ShaderMaterial] = []
var _armed := ""
var _top: Array[Node] = []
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
		_dress(mi, made, _material)
	for f in fittings:
		_fit(f)
	arm(false)


## Sets up her light gun: the 20 mm Oerlikon once she has been refitted with it, a .303 Vickers until then.
func arm(heavy: bool) -> void:
	var kind := "oerlikon" if heavy else "vickers"
	if top_gun.is_empty() or kind == _armed:
		return
	_armed = kind
	for n in _top:
		n.get_parent().remove_child(n)
		n.queue_free()
	_top.clear()
	for name: String in ["oerlikon_stand", kind] if heavy and top_gun.get("stand", false) else [kind]:
		var f := top_gun.duplicate()
		f.merge({"part": "gun_aa", "scene": load(GUNS + name + ".glb"), "ao": load(GUNS + name + "_ao.png")})
		_top.append_array(_fit(f))


func _dress(mi: MeshInstance3D, made: Dictionary, make: Callable) -> void:
	for i in mi.mesh.get_surface_count():
		var id := mi.mesh.surface_get_material(i).resource_name if mi.mesh.surface_get_material(i) else "paint"
		if not made.has(id):
			made[id] = make.call(id)
		mi.set_surface_override_material(i, made[id])


func top_gun_stays() -> bool:
	return _armed == "oerlikon"


## Puts a fine fitting on her. Far off the plain part is seen instead.
func _fit(f: Dictionary) -> Array[Node]:
	if f.has("new_at") and not parts.has(f.part):
		var made_part := Node3D.new()
		made_part.name = f.part
		made_part.position = f.new_at
		add_child(made_part)
		parts[f.part] = made_part
	var on: Node3D = parts.get(f.get("part", ""), self)
	if f.has("yaw"):
		on.rotation.y = -deg_to_rad(f.yaw)
	var fine: Node3D = (f.scene as PackedScene).instantiate()
	var made: Dictionary = {}
	for node: Node in fine.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		_dress(mi, made, _fine_material.bind(f.ao))
		mi.visibility_range_end = NEAR
	var put := fine.get_children()
	for node in put:
		node.owner = null
		for below: Node in node.find_children("*", "", true, false):
			below.owner = null
		node.reparent(on, false)
		if String(node.name) in ["layer", "trainer", "loader"]:
			(node as Node3D).position.y = f.get("floor", 0.0)
	fine.free()
	for name: String in f.get("instead_of", []):
		(parts[name] as GeometryInstance3D).visibility_range_begin = NEAR
	return put


func _fine_material(id: String, shade: Texture2D) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("ao_tex", shade)
	mat.set_shader_parameter("noise_tex", NOISE)
	for source: Dictionary in [BASE.get(id, {}), paint.get("all", {}), paint.get(id, {}), FINE.all, FINE.get(id, {})]:
		for key: String in source:
			mat.set_shader_parameter(key, source[key])
	return mat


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
