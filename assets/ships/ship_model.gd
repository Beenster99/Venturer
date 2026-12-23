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

const NOISE := preload("res://world/sky/cloud_shape.res")
const SHADER := preload("res://assets/ships/ship.gdshader")
const WIRE := preload("res://assets/ships/wire.gdshader")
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


## Turns a gun or searchlight: degrees clockwise from the bow.
func train(part: String, bearing_deg: float) -> void:
	if parts.has(part):
		(parts[part] as Node3D).rotation.y = -deg_to_rad(bearing_deg)
