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

static var sharp := 900.0      ## pixels to a radian in the view, so that things too small to be seen are not worked on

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
var _hurt: Array[GPUParticles3D] = []     # places that smoke since they were hit, the oldest first
var _pitch := 0.0
var _roll := 0.0
var _heave := 0.0
var _ride := Vector3.ZERO      # what the waves ask of her: heave, pitch, roll
var _ride_t := 0.0
var _flash_seen := 0.0
var _lamps := 0.0
var _bared := 0.0          # a decoy's guns: 0 hidden, 1 uncovered
var _foam_t := 0.0
var _strewn := 0               # pieces of wreckage she has left
var _wobble := randf() * 10.0
var _diver := false            # a U-boat: she can go under
var _under := 0.0
var _going := 0.0              # metres a second, down positive
var _scope := 0.0
var _turns := 0.0
var _rest := {}
var _cable: MultiMeshInstance3D      # while she lies at anchor

## Where smoke leaves the funnel, by ship: metres from amidships (aft positive) and height.
const FUNNEL := {"orsa": Vector3(0, 11.4, -5.2), "ankara": Vector3(0, 19.4, 11.2), "hermes": Vector3(0, 15.4, -7.4),
	"m35": Vector3(0, 11.4, -6.2), "prinz_eugen": Vector3(0, 24.4, -7.5), "ore_steamer": Vector3(0, 20.3, 2.0),
	"z_1936a": Vector3(0, 15.5, -12.7), "gabbiano": Vector3(0, 9.7, 2.3), "karlsruhe": Vector3(0, 20.3, -28.8), "trawler": Vector3(0, 9.4, 4.4),
	"admiral_hipper": Vector3(0, 24.4, -7.5), "koeln": Vector3(0, 20.3, -28.8), "uj_corvette": Vector3(0, 9.7, 2.3), "cargo_steamer": Vector3(0, 20.3, 2.0),
	"scharnhorst": Vector3(0, 23.6, 6.9), "tirpitz": Vector3(0, 25.2, 0.0),
	"hospital_ship": Vector3(0, 28.4, 1.2), "neutral_steamer": Vector3(0, 20.3, 2.0), "coaster": Vector3(0, 12.7, 18.2), "decoy_steamer": Vector3(0, 12.7, 18.2),
	"fishing_boat": Vector3(0.55, 3.9, 5.6)}


func setup(ship: Dictionary, fx: SeaFx) -> void:
	id = ship.id
	_fx = fx
	var kind: String = ship.ship_id
	var path := "res://assets/ships/%s.tscn" % kind
	if not ResourceLoader.exists(path) and ship.get("model", "") != "":      # a sister ship, drawn as another
		kind = ship.model
		path = "res://assets/ships/%s.tscn" % kind
	if not ResourceLoader.exists(path):
		push_warning("No model for " + String(ship.ship_id))
		path = "res://assets/ships/ankara.tscn"
	model = (load(path) as PackedScene).instantiate()
	add_child(model)
	trail.setup(false)
	trail.life = 260.0
	trail.start_width = model.beam_m * 0.75
	trail.end_width = model.beam_m * 2.6
	_funnel = fx.funnel_smoke(ship.ship_id == "ankara", clampf(model.length_m / 100.0, 0.8, 2.0))
	_funnel.position = FUNNEL.get(kind, Vector3(0, 12, 0))
	add_child(_funnel)
	for s: float in [-1.0, 1.0]:
		var e := fx.bow_spray(model.beam_m, s)
		e.position = Vector3(s * model.beam_m * 0.20, 0.5, -model.length_m * 0.5 + model.beam_m * 0.6)
		add_child(e)
		_spray.append(e)
	_diver = model.parts.has("periscope_fwd")
	_under = float(ship.get("depth_m", 0.0))
	for name: String in model.parts:
		_rest[name] = (model.parts[name] as Node3D).position
	_lamps = 1.0 if bool(ship.get("lit", false)) else 0.0
	if bool(ship.get("guns_out", false)):
		_bared = 0.99
	if ship.get("gun_flash_s") != null:
		_flash_seen = maxf(float(ship.gun_flash_s), 0.0)      # shots from before we met are over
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
	d.depth_m = _under
	return d


func _take(f: float) -> void:
	x = lerpf(_from.x_m, _to.x_m, f)
	z = -lerpf(_from.y_m, _to.y_m, f)
	heading = lerp_angle(deg_to_rad(_from.heading_deg), deg_to_rad(_to.heading_deg), f)
	speed = lerpf(_from.get("speed_kn", 0.0), _to.get("speed_kn", 0.0), f) * 0.5144
	_under = lerpf(_from.get("depth_m", 0.0), _to.get("depth_m", 0.0), f)


func step(delta: float, ox: float, oz: float, ocean: Ocean, eye: Vector3) -> void:
	_blend = minf(_blend + delta / maxf(_span, 0.02), 1.6)   # runs on a little if the next report is late
	var was := _under
	_take(_blend)
	_going = lerpf(_going, (_under - was) / maxf(delta, 0.001), 0.1)
	var awash := clampf(1.0 - _under / 9.0, 0.0, 1.0) if _diver else 1.0     # how much the waves still move her
	var rel := Vector2(x - ox, z - oz)
	var fwd := Vector2(sin(heading), -cos(heading))
	var side := Vector2(-fwd.y, fwd.x)
	var sinking: float = _to.get("sinking", 0.0)
	# A hull averages the water along its length, so big ships move less.
	var l := model.length_m * 0.36
	var b := model.beam_m * 0.5
	var px := sharp / maxf(Vector2(eye.x, eye.z).distance_to(rel), 1.0)      # how many pixels a metre of her fills
	_ride_t -= delta
	if _ride_t <= 0.0:
		_ride_t = 0.0 if px > 4.0 else (0.08 if px > 1.0 else 0.2)
		var bow := ocean.height_at(rel + fwd * l)
		var stern := ocean.height_at(rel - fwd * l)
		var mid := ocean.height_at(rel)
		var star := ocean.height_at(rel + side * b)
		var port := ocean.height_at(rel - side * b)
		_ride = Vector3((bow + stern + mid * 2.0) * 0.25, atan2(bow - stern, 2.0 * l) * 0.8, atan2(port - star, 2.0 * b) * 0.55)
	var ease := 1.0 - exp(-delta * 60.0 / maxf(model.length_m, 30.0))
	_heave = lerpf(_heave, _ride.x, ease)
	_pitch = lerpf(_pitch, _ride.y, ease)
	_roll = lerpf(_roll, _ride.z, ease * 1.3)
	var drop := (Vector2(eye.x, eye.z) - rel).length_squared() / (2.0 * 7400000.0)
	position = Vector3(rel.x, _heave * (1.0 - sinking) * awash - drop - _under, rel.y)
	rotation = Vector3(_pitch * awash + deg_to_rad(_to.get("pitch_deg", 0.0)), -heading, -(_roll * awash + deg_to_rad(float(_to.get("roll_deg", 0.0)) + float(_to.get("list_deg", 0.0)))))
	var sunk: bool = _to.get("sunk", false)
	var afloat := sinking < 0.6 and not sunk and not (_diver and _under > 5.0)
	_funnel.emitting = afloat and not _diver and float(_to.get("smoke", 0.4)) > 0.02
	_funnel.amount_ratio = clampf(0.3 + float(_to.get("smoke", 0.4)) * 0.7, 0.05, 1.0) if not _to.get("anchored", false) else 0.07
	_funnel.amount_ratio *= clampf(px / 0.12, 0.25, 1.0)
	trail.every = 0.05 if px > 3.0 else (0.2 if px > 0.7 else 0.8)
	_ride_to_anchor(bool(_to.get("anchored", false)) and afloat)
	var bow_power := clampf((speed - 2.5) / 9.0, 0.0, 1.0) * smoothstep(0.12, 0.9, px)      # a puff is some two metres across
	for s in _spray:
		s.emitting = bow_power > 0.03 and afloat and not (_diver and _under > 1.5)
		s.amount_ratio = clampf(bow_power, 0.05, 1.0)
	trail.lay(x - fwd.x * model.length_m * 0.48, z - fwd.y * model.length_m * 0.48, clampf(speed / 7.0, 0.0, 1.0) * (clampf(1.0 - _under / 5.0, 0.0, 1.0) if _diver else 1.0) if afloat else 0.0)
	model.make_way(speed if afloat and not (_diver and _under > 1.5) else 0.0)
	_turn_screws(delta)
	if _diver:
		_dive(delta, ocean, fwd, sunk or sinking > 0.02)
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
			_leave_wreckage(sinking, fwd, ocean)
			# Air and steam driven out of her as she fills.
			if sinking > 0.5 and visible:
				_fx.burst("steam", Vector3(rel.x + fwd.x * k * 0.4, 1.0, rel.y + fwd.y * k * 0.4), {"count": 30, "life": 6.5, "speed": [6.0, 20.0], "spread": 13.0, "drag": [3.0, 5.0], "gravity": _fx.wind * 0.25, "size": [3.0, 17.0], "color": Color(0.88, 0.90, 0.92, 0.75), "radius": 2.5, "burst": 0.4})
			if sinking > 0.35:
				_fx.burst("mist", Vector3(rel.x + fwd.x * k, 0.5, rel.y + fwd.y * k), {"count": 22, "life": 7.0, "speed": [3.0, 11.0], "spread": 34.0, "drag": [1.5, 3.0], "size": [4.0, 19.0], "color": Color(0.9, 0.92, 0.94, 0.6), "radius": 5.0, "burst": 0.3})
	# Her engines drown before her lamps do.
	_lamps = move_toward(_lamps, 1.0 if bool(_to.get("lit", false)) and sinking < 0.45 and not sunk else 0.0, delta * 0.7)
	model.light_up(_lamps)
	if model.parts.has("cover_top_fore") and _bared < 1.0 and (bool(_to.get("guns_out", false)) or float(_to.gun_flash_s if _to.get("gun_flash_s") != null else -99.0) > _flash_seen or _bared > 0.0):
		_uncover(delta)
	_searchlight(delta)
	_gun()


## Her cable, from the hawse down into the water ahead of her.
func _ride_to_anchor(down: bool) -> void:
	if _cable:
		_cable.visible = down
		return
	if not down:
		return
	# The hawse is a little below the edge of the deck, close to the stem.
	var edge := Vector2(model.beam_m * 0.12, model.length_m * 0.05)
	var z_at := -model.length_m * 0.445
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			if m == null or m.resource_name != "hull":
				continue
			var top := 0.0
			for v: Vector3 in mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				if absf(v.z - z_at) < model.length_m * 0.012 and v.y > top and absf(v.x) > 0.05:
					top = v.y
					edge = Vector2(absf(v.x), v.y)
	var thick := clampf(model.length_m * 0.0007, 0.03, 0.12)      # half the width of a link
	var from := Vector3(edge.x + thick * 2.0, edge.y * 0.74, z_at)
	var to := Vector3(from.x + 0.6, -9.0, z_at - from.y * 1.6 - 9.0)
	var link := TorusMesh.new()
	link.inner_radius = thick * 0.85
	link.outer_radius = thick * 1.9
	link.rings = 10
	link.ring_segments = 6
	var length := from.distance_to(to) * 1.02
	var pitch := thick * 4.2
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = link
	mm.instance_count = mini(int(length / pitch), 400)
	for i in mm.instance_count:
		var t := float(i) / mm.instance_count
		var at := from.lerp(to, t) - Vector3(0, length * 0.16 * t * (1.0 - t), 0)
		var way := (to - from - Vector3(0, length * 0.16 * (1.0 - 2.0 * t), 0)).normalized()
		var side := way.cross(Vector3.UP).normalized()
		var flat := side if i % 2 == 0 else side.cross(way)
		mm.set_instance_transform(i, Transform3D(Basis(way * 1.45, flat, way.cross(flat)), at))
	_cable = MultiMeshInstance3D.new()
	_cable.multimesh = mm
	_cable.material_override = TorpedoMesh.paint()
	_cable.visibility_range_end = 1600.0
	add_child(_cable)


## A decoy shows what she is: the canvas goes, and the walls of the false cargo and the false house fall outwards.
func _uncover(delta: float) -> void:
	_bared = minf(_bared + delta / 1.6, 1.0)
	for name: String in model.parts:
		if not name.begins_with("cover_"):
			continue
		var part: Node3D = model.parts[name]
		if name.begins_with("cover_top"):
			part.visible = _bared < 0.12
			continue
		var fall := pow(clampf(_bared * 1.25 - 0.15, 0.0, 1.0), 2.2) * PI * 0.53
		match name.substr(6, 1):
			"p": part.rotation.z = fall
			"s": part.rotation.z = -fall
			"f": part.rotation.x = -fall
			"a": part.rotation.x = fall


## Up to six of her lamps on the side towards us, for their light on the water: place in the sea scene and brightness.
func glints() -> PackedVector4Array:
	var out := PackedVector4Array()
	if _lamps <= 0.0 or not visible:
		return out
	var near := model.to_local(Vector3.ZERO)
	var some: Array[Vector4] = []
	for l in model.lamps:
		if l.w < 0.5 and l.x * near.x > 0.0:
			some.append(l)
	some.sort_custom(func(p: Vector4, q: Vector4) -> bool: return p.z < q.z)
	for i in mini(6, some.size()):
		var l := some[int((i + 0.5) * some.size() / 6.0)]
		var at := model.to_global(Vector3(l.x, l.y, l.z))
		out.append(Vector4(at.x, at.y, at.z, 6.0 * _lamps))
	return out


## Oil, and whatever floats, come up round her as she goes. Things of an unseen ship are not shown.
func _leave_wreckage(sinking: float, fwd: Vector2, ocean: Ocean) -> void:
	if not seen or sinking < 0.2:
		return
	if _strewn == 0:
		ocean.add_slick(x, z, model.length_m * 0.9)
	var want := int(clampf(sinking * 1.3, 0.0, 1.0) * clampf(model.length_m * 0.22, 5.0, 26.0))
	while _strewn < want:
		_strewn += 1
		var f := Flotsam.new()
		f.setup("wreckage", hash(id) + _strewn)
		var along := randf_range(-0.55, 0.55) * model.length_m
		var out := (1.0 if randf() < 0.5 else -1.0) * (model.beam_m * 0.6 + absf(randfn(0.0, 16.0)))
		f.x = x + fwd.x * along - fwd.y * out
		f.z = z + fwd.y * along + fwd.x * out
		f.life = randf_range(500.0, 1100.0)
		get_parent().add_child(f)


func _turn_screws(delta: float) -> void:
	_turns = fmod(_turns + speed * delta * 1.9, TAU)
	for s: String in ["screw_p", "screw_s"]:
		if model.parts.has(s):
			(model.parts[s] as Node3D).rotation.z = _turns * (1.0 if s == "screw_p" else -1.0)


## What a U-boat does besides float: clears her bridge, boils the water as she goes under or comes up, shows a periscope.
func _dive(delta: float, ocean: Ocean, fwd: Vector2, lost: bool) -> void:
	var p := model.parts
	if p.has("watch"):
		(p.watch as Node3D).visible = _under < 0.3 and _going < 0.02 and not lost
	var tilt := clampf(_going * 25.0, -20.0, 20.0) if not lost else 0.0
	for s: String in ["fore_plane_p", "fore_plane_s", "after_planes"]:
		if p.has(s):
			var n: Node3D = p[s]
			n.rotation.x = lerpf(n.rotation.x, deg_to_rad(-tilt if s != "after_planes" else tilt), 1.0 - exp(-delta * 0.8))
	# Lens about a metre out of the water while she waits at periscope depth, all the way down when she is deeper.
	var want := clampf(_under - 4.9, 0.0, 4.8) if _under > 5.0 and _under < 10.0 and absf(_going) < 0.12 and not lost else 0.0
	_scope = move_toward(_scope, want, delta * 1.2)
	(p.periscope_fwd as Node3D).position = (_rest.periscope_fwd as Vector3) + Vector3(0, _scope, 0)
	_foam_t -= delta
	if not lost and _foam_t < 0.0 and _under > 0.4 and _under < 9.0 and absf(_going) > 0.03:
		_foam_t = 0.8
		var k := randf_range(-0.35, 0.35) * model.length_m
		ocean.add_boil(x + fwd.x * k + randf_range(-2.5, 2.5), z + fwd.y * k + randf_range(-2.5, 2.5), randf_range(2.5, 5.5), 0.7, 6.0)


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


## The sim gives the moment of her latest shot. Every gun that can bear turns on us; a big ship uses her lighter battery.
func _gun() -> void:
	var t := float(_to.get("gun_flash_s", -99.0)) if _to.get("gun_flash_s") != null else -99.0
	if t <= _flash_seen:
		return
	_flash_seen = t
	var rel := Vector3(-global_position.x, 0, -global_position.z)
	var brg := wrapf(atan2(rel.x, -rel.z) - heading, -PI, PI)
	var dir := rel.normalized()
	var light := model.parts.keys().any(func(n: String) -> bool: return n.begins_with("flak_"))
	var fired := 0
	for name: String in model.parts:
		if not name.begins_with("flak_" if light else "gun_") or name == "gun_aa":
			continue
		var aft := name.contains("_aft")
		var gun: Node3D = model.parts[name]
		# The ship's own upperworks are in the way of the guns at the far end, and of the light guns on the far side.
		if (cos(brg) < -0.6 and not aft) or (cos(brg) > 0.6 and aft) or (light and signf(sin(brg)) * gun.position.x < 0.0):
			continue
		gun.rotation.y = -(brg - PI) if aft else -brg
		if fired < 3:
			_fx.gun_flash(gun.global_position + dir * 5.4 + Vector3(0, 0.9, 0), dir + Vector3(0, 0.12, 0), 100.0)
		fired += 1


## One of our shells strikes her, on the side that faces us.
func struck() -> void:
	var to_us := Vector2(-position.x, -position.z).normalized()
	var starboard := signf(to_us.dot(Vector2(cos(heading), sin(heading))))
	var long := randf_range(-0.36, 0.40)
	var place := Vector3(starboard * model.beam_m * 0.46 * (1.0 - absf(long) * 0.9), randf_range(1.5, 3.0 + model.length_m * 0.035), long * model.length_m)
	_fx.shell_hit(transform * place, Vector3(to_us.x, 0.3, to_us.y))
	var s := _fx.smoulder()
	s.position = place * Vector3(0.8, 1.0, 1.0)
	add_child(s)
	_hurt.append(s)
	if _hurt.size() > 3:
		(_hurt.pop_front() as GPUParticles3D).queue_free()


func leave() -> void:
	trail.dead = true
	queue_free()
