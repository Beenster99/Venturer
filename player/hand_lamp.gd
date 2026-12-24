class_name HandLamp
extends Node3D
## The battery lamp a man takes up when the boat's own lamps fail. Shines along -Z from the origin.

const WARM := Color(1.0, 0.84, 0.60)
const REACH_M := 7.5

var on := false: set = _switch

var _beam := SpotLight3D.new()
var _spill := OmniLight3D.new()
static var _shape: Array = []      # [mesh, place, material], the same for every lamp aboard


## held: drawn in somebody's hand. The player's own is out of sight below the eye, and only its light is seen.
func _init(held := true) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	visible = false
	_beam.light_color = WARM
	_beam.light_energy = 3.2 if held else 4.0
	_beam.spot_range = REACH_M
	_beam.spot_angle = 27.0
	_beam.spot_angle_attenuation = 0.55
	_beam.spot_attenuation = 1.1
	_beam.light_specular = 0.6
	_beam.light_volumetric_fog_energy = 2.0
	_beam.shadow_enabled = not held
	_beam.shadow_bias = 0.04
	_beam.position.z = -0.10
	add_child(_beam)
	_spill.light_color = WARM
	_spill.light_energy = 0.12
	_spill.omni_range = 1.6
	_spill.position.z = -0.14
	add_child(_spill)
	if held:
		for piece: Array in _pieces():
			var mesh := MeshInstance3D.new()
			mesh.mesh = piece[0]
			mesh.transform = piece[1]
			mesh.material_override = piece[2]
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mesh)


func _switch(lit: bool) -> void:
	if lit == on:
		return
	on = lit
	visible = lit
	RoomState.sound("lamp_switch", global_position if is_inside_tree() else Vector3.ZERO)


## A service torch: a ribbed black barrel, a brass rim and a bull's-eye glass.
static func _pieces() -> Array:
	if not _shape.is_empty():
		return _shape
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.02, 0.022, 0.025)
	black.roughness = 0.45
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.62, 0.45, 0.20)
	brass.metallic = 1.0
	brass.roughness = 0.38
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.9, 0.85, 0.75)
	glass.emission_enabled = true
	glass.emission = WARM
	glass.emission_energy_multiplier = 5.0
	var along := Basis(Vector3.RIGHT, -PI / 2.0)
	for tube: Array in [[0.019, 0.019, 0.150, 0.045, black], [0.022, 0.022, 0.006, 0.105, brass], [0.030, 0.020, 0.040, -0.048, black],
			[0.033, 0.033, 0.010, -0.072, brass], [0.028, 0.028, 0.004, -0.077, glass]]:
		var m := CylinderMesh.new()
		m.top_radius = tube[0]
		m.bottom_radius = tube[1]
		m.height = tube[2]
		m.radial_segments = 20
		m.rings = 1
		_shape.append([m, Transform3D(along, Vector3(0.0, 0.0, tube[3])), tube[4]])
	return _shape
