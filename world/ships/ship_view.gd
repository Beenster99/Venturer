class_name ShipView
extends Node3D
## One ship as SeaWorld shows it: model, smoke, spray, wake, lights. Follows the sim, rides the waves.

var id := ""
var seen := false
var model: ShipModel
var x := 0.0          # true place: east, south
var z := 0.0
var heading := 0.0    # radians
var speed := 0.0      # metres a second
var trail := FoamTrail.new()

var _from := {}
var _to := {}
var _blend := 1.0
var _span := 0.1
var _fx: SeaFx
var _funnel: GPUParticles3D
var _spray: Array[GPUParticles3D] = []
var _fire: Node3D
var _light: SpotLight3D
var _beam: MeshInstance3D
var _pitch := 0.0
var _roll := 0.0
var _heave := 0.0
var _flash_seen := -1.0
var _foam_t := 0.0
var _wobble := randf() * 10.0

## Where smoke leaves the funnel, by ship: metres from amidships (aft positive) and height.
const FUNNEL := {"orsa": Vector3(0, 11.4, -5.2), "ankara": Vector3(0, 19.4, 11.2)}


func setup(ship: Dictionary, fx: SeaFx) -> void:
	id = ship.id
	_fx = fx
	var path := "res://assets/ships/%s.tscn" % ship.ship_id
	if not ResourceLoader.exists(path):
		push_warning("No model for " + String(ship.ship_id))
		path = "res://assets/ships/ankara.tscn"
	model = (load(path) as PackedScene).instantiate()
	add_child(model)
	trail.setup(false)
	trail.life = 260.0
	trail.start_width = model.beam_m * 0.75
	trail.end_width = model.beam_m * 2.6
	_funnel = fx.funnel_smoke(ship.ship_id == "ankara")
	_funnel.position = FUNNEL.get(ship.ship_id, Vector3(0, 12, 0))
	add_child(_funnel)
	for s: float in [-1.0, 1.0]:
		var e := fx.bow_spray(model.beam_m)
		e.position = Vector3(s * model.beam_m * 0.16, 0.6, -model.length_m * 0.47)
		add_child(e)
		_spray.append(e)
	_from = ship
	_to = ship
	_take(1.0)


func receive(ship: Dictionary, span: float) -> void:
	_from = _now()
	_to = ship
	_blend = 0.0
	_span = span
	seen = ship.get("seen", true)


func _now() -> Dictionary:
	var d := _to.duplicate()
	d.x_m = x
	d.y_m = -z
	d.heading_deg = rad_to_deg(heading)
	return d


func _take(f: float) -> void:
	x = lerpf(_from.x_m, _to.x_m, f)
	z = -lerpf(_from.y_m, _to.y_m, f)
	heading = lerp_angle(deg_to_rad(_from.heading_deg), deg_to_rad(_to.heading_deg), f)
	speed = lerpf(_from.get("speed_kn", 0.0), _to.get("speed_kn", 0.0), f) * 0.5144


func step(delta: float, ox: float, oz: float, ocean: Ocean, eye: Vector3) -> void:
	_blend = minf(_blend + delta / maxf(_span, 0.02), 1.6)   # runs on a little if the next report is late
	_take(_blend)
	var rel := Vector2(x - ox, z - oz)
	var fwd := Vector2(sin(heading), -cos(heading))
	var side := Vector2(-fwd.y, fwd.x)
	var sinking: float = _to.get("sinking", 0.0)
	# A hull averages the water along its length, so big ships move less.
	var l := model.length_m * 0.36
	var b := model.beam_m * 0.5
	var bow := ocean.height_at(rel + fwd * l)
	var stern := ocean.height_at(rel - fwd * l)
	var mid := ocean.height_at(rel)
	var star := ocean.height_at(rel + side * b)
	var port := ocean.height_at(rel - side * b)
	var ease := 1.0 - exp(-delta * 60.0 / maxf(model.length_m, 30.0))
	_heave = lerpf(_heave, (bow + stern + mid * 2.0) * 0.25, ease)
	_pitch = lerpf(_pitch, atan2(bow - stern, 2.0 * l) * 0.8, ease)
	_roll = lerpf(_roll, atan2(port - star, 2.0 * b) * 0.55, ease * 1.3)
	var drop := (Vector2(eye.x, eye.z) - rel).length_squared() / (2.0 * 7400000.0)
	position = Vector3(rel.x, _heave * (1.0 - sinking) - drop - float(_to.get("depth_m", 0.0)), rel.y)
	rotation = Vector3(_pitch + deg_to_rad(_to.get("pitch_deg", 0.0)), -heading, -(_roll + deg_to_rad(float(_to.get("roll_deg", 0.0)) + float(_to.get("list_deg", 0.0)))))
	var sunk: bool = _to.get("sunk", false)
	var afloat := sinking < 0.6 and not sunk
	_funnel.emitting = afloat and float(_to.get("smoke", 0.4)) > 0.02
	_funnel.amount_ratio = clampf(0.3 + float(_to.get("smoke", 0.4)) * 0.7, 0.05, 1.0)
	var bow_power := clampf((speed - 2.5) / 9.0, 0.0, 1.0)
	for s in _spray:
		s.emitting = bow_power > 0.03 and afloat
		s.amount_ratio = clampf(bow_power, 0.05, 1.0)
	trail.lay(x - fwd.x * model.length_m * 0.48, z - fwd.y * model.length_m * 0.48, clampf(speed / 7.0, 0.0, 1.0) if afloat else 0.0)
	var alight: bool = bool(_to.get("burning", false)) and position.y > -model.length_m * 0.12 and not sunk
	if alight and _fire == null:
		_fire = _fx.burning(clampf(model.length_m / 110.0, 0.6, 1.3))
		_fire.position = Vector3(0, 6.0, model.length_m * 0.08)
		add_child(_fire)
	elif not alight and _fire:
		for e in _fire.get_children():
			if e is GPUParticles3D:
				e.emitting = false
			else:
				e.queue_free()
		get_tree().create_timer(28.0).timeout.connect(_fire.queue_free)
		_fire = null
	if sinking > 0.02 and position.y > -model.length_m * 0.5:
		_foam_t -= delta
		if _foam_t < 0.0:
			_foam_t = 2.2
			var k := randf_range(-0.4, 0.4) * model.length_m
			ocean.add_boil(x + fwd.x * k, z + fwd.y * k, model.beam_m * randf_range(0.9, 1.8), 0.4 + 0.5 * sinking, 9.0)
			if sinking > 0.35:
				_fx.burst("mist", Vector3(rel.x + fwd.x * k, 0.5, rel.y + fwd.y * k), {"count": 14, "life": 5.0, "speed": [2.0, 7.0], "spread": 30.0, "drag": [1.0, 2.0], "size": [3.0, 14.0], "color": Color(0.9, 0.92, 0.94, 0.4), "radius": 5.0, "burst": 0.3})
	_searchlight(delta)
	_gun()


func _searchlight(delta: float) -> void:
	var deg: Variant = _to.get("searchlight_deg")
	if deg == null:
		if _light:
			_light.visible = false
			_beam.visible = false
		return
	if _light == null:
		_light = SpotLight3D.new()
		_light.light_color = Color(0.86, 0.93, 1.0)
		_light.light_energy = 40.0
		_light.spot_range = 3500.0
		_light.spot_attenuation = 0.4
		_light.spot_angle = 2.2
		var base: Node3D = model.parts.get("searchlight", model)
		_light.position = base.position if base != model else Vector3(0, 12, -8)
		add_child(_light)
		_beam = MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.45
		cone.bottom_radius = 42.0
		cone.height = 1200.0
		cone.cap_top = false
		cone.cap_bottom = false
		cone.radial_segments = 24
		_beam.mesh = cone
		_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_beam.position = Vector3(0, 0, -600)
		_beam.rotation = Vector3(PI / 2, 0, 0)
		var m := ShaderMaterial.new()
		m.shader = load("res://world/fx/beam.gdshader")
		_beam.material_override = m
		_light.add_child(_beam)
	_light.visible = true
	_beam.visible = true
	_wobble += delta
	var rel := -(deg_to_rad(deg) - heading)
	_light.rotation = Vector3(deg_to_rad(-0.45 + 0.15 * sin(_wobble * 0.7)), rel + deg_to_rad(0.4 * sin(_wobble * 0.43)), 0)
	if model.parts.has("searchlight"):
		(model.parts.searchlight as Node3D).rotation.y = rel


func _gun() -> void:
	var t: float = _to.get("gun_flash_s", -1.0) if _to.get("gun_flash_s") != null else -1.0
	if t < 0.0:
		_flash_seen = -1.0
		return
	if _flash_seen < 0.0 or t < _flash_seen:
		var rel := Vector3(-global_position.x, 0, -global_position.z)
		var brg := atan2(rel.x, -rel.z) - heading
		var fore := cos(brg) > -0.1
		var gun: Node3D = model.parts.get("gun_fore" if fore and model.parts.has("gun_fore") else "gun_aft")
		if gun:
			gun.rotation.y = -brg if fore else -(brg - PI)
			var dir := rel.normalized()
			_fx.gun_flash(gun.global_position + dir * 5.4 + Vector3(0, 0.9, 0), dir + Vector3(0, 0.12, 0), 100.0)
	_flash_seen = t


func leave() -> void:
	trail.dead = true
	queue_free()
