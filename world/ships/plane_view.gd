class_name PlaneView
extends Node3D
## One aircraft as the rules report it: flies smoothly between reports, leans into its turns, turns its propellers.

const PROP := preload("res://world/ships/propeller.gdshader")

var id: Variant
var seen := true
var x := 0.0
var z := 0.0
var heading := 0.0
var model: ShipModel
var _from: Dictionary
var _to: Dictionary
var _blend := 1.0
var _span := 0.1
var _height := 0.0
var _bank := 0.0
var _climb := 0.0
var _turns := 0.0
var _clock := 0.0
var _smoke: GPUParticles3D
var _fire: GPUParticles3D


func setup(plane: Dictionary) -> void:
	id = plane.id
	var path := "res://assets/ships/%s.tscn" % plane.get("type", "he115")
	if not ResourceLoader.exists(path):
		push_warning("No model for the aircraft " + path)
		path = "res://assets/ships/he115.tscn"
	model = (load(path) as PackedScene).instantiate()
	add_child(model)
	for part: String in ["prop_p", "prop_s"]:
		if model.parts.has(part):
			_blur(model.parts[part])
	_from = plane
	_to = plane
	_take(1.0)


## A turning propeller is a faint shimmer to the eye, so the blades give way to a disc.
func _blur(prop: MeshInstance3D) -> void:
	for i in prop.mesh.get_surface_count():
		if prop.mesh.surface_get_material(i).resource_name == "blade":
			(prop.get_surface_override_material(i) as ShaderMaterial).set_shader_parameter("dissolve", 2.0)
	var disc := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(3.3, 3.3)
	disc.mesh = quad
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = PROP
	disc.material_override = mat
	prop.add_child(disc)


func receive(plane: Dictionary, span: float) -> void:
	_from = _to.duplicate()
	_from.x_m = x
	_from.y_m = -z
	_from.height_m = _height
	_from.heading_deg = rad_to_deg(heading)
	_to = plane
	_blend = 0.0
	_span = span
	seen = plane.get("seen", true)


func _take(f: float) -> void:
	x = lerpf(_from.x_m, _to.x_m, f)
	z = -lerpf(_from.y_m, _to.y_m, f)
	_height = lerpf(_from.get("height_m", 300.0), _to.get("height_m", 300.0), f)
	heading = lerp_angle(deg_to_rad(_from.heading_deg), deg_to_rad(_to.heading_deg), f)


func step(delta: float, ox: float, oz: float, eye: Vector3) -> void:
	_blend = minf(_blend + delta / maxf(_span, 0.02), 1.6)
	var was_heading := heading
	var was_height := _height
	_take(_blend)
	_clock += delta
	var speed := maxf(float(_to.get("speed_kn", 120.0)) * 0.5144, 30.0)
	var ease := 1.0 - exp(-delta * 1.5)
	var turning := angle_difference(was_heading, heading) / maxf(delta, 0.001)
	var bank: float = deg_to_rad(_to.bank_deg) if _to.has("bank_deg") else clampf(atan(speed * turning / 9.81), -0.8, 0.8)
	if not _to.get("falling", false):
		_bank = lerpf(_bank, bank, ease)
	if _to.get("falling", false):
		# Nobody is flying her now: her nose drops and she rolls onto a wing.
		_climb = move_toward(_climb, -0.62, delta * 0.35)
		_bank = move_toward(_bank, 1.25, delta * 0.4)
	else:
		_climb = lerpf(_climb, clampf((_height - was_height) / maxf(delta, 0.001) / speed, -0.3, 0.3), ease)
	var rel := Vector2(x - ox, z - oz)
	var drop := (Vector2(eye.x, eye.z) - rel).length_squared() / (2.0 * 7400000.0)
	position = Vector3(rel.x, _height - drop, rel.y)
	# Air near the sea is never quite still.
	rotation = Vector3(_climb + 0.012 * sin(_clock * 0.9), -heading, -(_bank + 0.02 * sin(_clock * 0.63 + 1.0)))
	_turns = fmod(_turns + delta * 9.0, TAU)
	for part: String in ["prop_p", "prop_s"]:
		if model.parts.has(part):
			(model.parts[part] as Node3D).rotation.z = _turns


## Whether she was last seen on her way into the sea.
func down() -> bool:
	return _to.get("falling", false)


## A hurt engine trails black smoke, and one on fire trails flame as well.
func trail_smoke(fx: SeaFx) -> void:
	var falling := down()
	if _smoke == null and (falling or _to.get("smoking", false)):
		_smoke = fx.emitter("smoke", {"count": 260, "life": 9.0, "speed": [0.5, 3.0], "spread": 40.0, "gravity": fx.wind * 0.08, "size": [2.6, 13.0], "color": Color(0.028, 0.026, 0.025, 0.85),
			"color_end": Color(0.2, 0.2, 0.2, 0.08), "radius": 0.5, "rough": 0.6})
		_smoke.position = _engine()
		add_child(_smoke)
	if _fire == null and falling:
		_fire = fx.emitter("fire", {"count": 70, "life": 0.5, "speed": [1.0, 5.0], "spread": 40.0, "size": [4.6, 2.2], "color": Color(0.42, 0.33, 0.25, 0.95), "radius": 0.9, "hold": 0.6})
		_fire.position = _engine()
		add_child(_fire)


## She is gone, but her smoke hangs in the air a while.
func leave_smoke(world: Node3D) -> void:
	if _smoke:
		_smoke.reparent(world)
		_smoke.emitting = false
		get_tree().create_timer(10.0).timeout.connect(_smoke.queue_free)


func _engine() -> Vector3:
	return (model.parts.prop_p as Node3D).position + Vector3(0, 0, 2.0) if model.parts.has("prop_p") else Vector3(0, 0, -2.0)
