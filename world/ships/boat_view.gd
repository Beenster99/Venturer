class_name BoatView
extends Node3D
## Our own boat from outside. She sits at the middle of the world and shows what the sim says she is doing.

## Where the interior's zero point (control room deck plates, at the search periscope) lies in the exterior's frame.
const INSIDE := {"t_class": Vector3(0, -1.5, -0.37), "u_class": Vector3(0, -1.45, 1.45), "v_class": Vector3(0, -1.9, 1.8), "s_class": Vector3(0, -1.73, 1.05)}
## The middle of the bridge deck in the interior's frame. She is about 2.4 m wide there; the front of the bridge is 1.5 m ahead of this point.
const BRIDGE_DECK := {"t_class": Vector3(0, 5.85, -1.53), "u_class": Vector3(0, 4.95, -0.6), "v_class": Vector3(0, 5.5, -0.65), "s_class": Vector3(0, 5.93, -0.8)}

var model: ShipModel
var trail := FoamTrail.new()
var feather := FoamTrail.new()       # the streak a raised periscope leaves

## Things put here use the interior's own coordinates and move with the boat: the fine bridge, and the people on it.
var inside := Node3D.new()

var _fx: SeaFx
var _spray: Array[GPUParticles3D] = []
var _vents: Array[GPUParticles3D] = []
var _pitch := 0.0
var _roll := 0.0
var _heave := 0.0
var _fold := -1.0          # 1 = fore planes folded up against the casing
var _planes := Vector2.ZERO
var _rudder := 0.0
var _turns := 0.0
var _scopes := {"periscope_fwd": 0.0, "periscope_aft": 0.0}
var _rest: Dictionary = {}
var _foam_wait := 0.0
var _fine: Node3D          # the detailed bridge
var _sea_wait := 0.0


func setup(class_id: String, fx: SeaFx) -> bool:
	var path := "res://assets/boats/%s/exterior.tscn" % class_id
	if not ResourceLoader.exists(path):
		return false
	_fx = fx
	model = (load(path) as PackedScene).instantiate()
	add_child(model)
	inside.position = INSIDE.get(class_id, Vector3.ZERO)
	add_child(inside)
	for name: String in model.parts:
		_rest[name] = (model.parts[name] as Node3D).position
	trail.setup(false)
	trail.life = 200.0
	trail.start_width = model.beam_m * 0.7
	trail.end_width = model.beam_m * 2.2
	feather.setup(false)
	feather.life = 14.0
	feather.start_width = 0.5
	feather.end_width = 2.4
	feather.spacing = 2.0
	for side: float in [-1.0, 1.0]:
		var e := fx.bow_spray(6.0)
		e.position = Vector3(side * 1.1, 0.4, -model.length_m * 0.475)
		add_child(e)
		_spray.append(e)
		for z: float in [-20.0, -6.0, 9.0, 18.0]:
			var v := fx.vent_spray()
			v.position = Vector3(side * 2.4, 0.6, z)
			add_child(v)
			_vents.append(v)
	return true


## Puts a detailed bridge (ordinary Godot materials, interior coordinates) in place of the plain one seen from outside.
func fit_bridge(fine: Node3D) -> void:
	_fine = fine
	inside.add_child(fine)
	if model.parts.has("bridge"):
		(model.parts.bridge as Node3D).visible = false


## The fine bridge knows nothing of the light under water, so there the plain one takes its place again.
func seen_from(under_water: bool) -> void:
	if _fine and _fine.visible == under_water:
		_fine.visible = not under_water
		if model.parts.has("bridge"):
			(model.parts.bridge as Node3D).visible = under_water


## A player is up here: the painted lookouts make room.
func manned(by_player: bool) -> void:
	if by_player and model.parts.has("watch"):
		(model.parts.watch as Node3D).visible = false


## boat = the sim's own words; x, z = her true place; near = true when looking out through her own periscope or from her bridge.
func step(delta: float, boat: Dictionary, x: float, z: float, heading: float, depth: float, ocean: Ocean, near: bool) -> void:
	var under := depth - model.draught_m
	var afloat := clampf(1.0 - under / 9.0, 0.0, 1.0)      # how much the waves can still move her
	var fwd := Vector2(sin(heading), -cos(heading))
	var side := Vector2(-fwd.y, fwd.x)
	var l := model.length_m * 0.36
	var bow := ocean.height_at(fwd * l)
	var stern := ocean.height_at(-fwd * l)
	var ease := 1.0 - exp(-delta * 0.8)
	_heave = lerpf(_heave, (bow + stern + ocean.height_at(Vector2.ZERO) * 2.0) * 0.22, ease)
	_pitch = lerpf(_pitch, atan2(bow - stern, 2.0 * l) * 0.7, ease)
	_roll = lerpf(_roll, atan2(ocean.height_at(side * -4.0) - ocean.height_at(side * 4.0), 8.0) * 0.6, ease * 1.4)
	position = Vector3(0, -under + _heave * afloat, 0)
	rotation = Vector3(deg_to_rad(boat.get("pitch_deg", 0.0)) + _pitch * afloat, -heading, -(deg_to_rad(boat.get("roll_deg", 0.0)) + _roll * afloat))
	var speed: float = absf(boat.get("speed_kn", 0.0)) * 0.5144
	_work_parts(delta, boat, speed, under, near)
	var top := under < 4.0
	var power := clampf((speed - 2.0) / 6.5, 0.0, 1.0) if under < 2.0 else 0.0
	for s in _spray:
		s.emitting = power > 0.03 and not near
		s.amount_ratio = clampf(power, 0.05, 1.0)
	_ship_a_sea(delta, ocean.height_at(fwd * model.length_m * 0.46), speed, under, near)
	var venting: bool = _open(boat.get("main_vents_open", false)) and under > -0.5 and under < 3.5 and _moving_down(depth, delta)
	for v in _vents:
		v.emitting = venting
	trail.lay(x - fwd.x * model.length_m * 0.45, z - fwd.y * model.length_m * 0.45, clampf(speed / 5.5, 0.0, 1.0) * clampf(1.0 - under / 5.0, 0.0, 1.0))
	trail.visible = true
	trail.step(delta, x, z)
	var scope_out: bool = under > 5.0 and position.y + maxf(_scopes.periscope_fwd, _scopes.periscope_aft) + 7.0 > 0.0 and maxf(_scopes.periscope_fwd, _scopes.periscope_aft) > 0.3
	feather.lay(x, z, clampf(speed / 3.0, 0.0, 1.0) * 0.8 if scope_out else 0.0)
	feather.visible = not near
	feather.step(delta, x, z)
	# Air and foam boiling up while she blows her tanks or breaks surface.
	_foam_wait -= delta
	if _foam_wait < 0.0 and under > 0.4 and under < 9.0 and (_open(boat.get("blowing", false)) or venting):
		_foam_wait = 0.7
		var k := randf_range(-0.35, 0.35) * model.length_m
		ocean.add_boil(x + fwd.x * k + randf_range(-3, 3), z + fwd.y * k + randf_range(-3, 3), randf_range(3.0, 6.5), 0.75, 6.0)
	if not top:
		return


## The bow goes into a wave: a sheet of water flies up and the wind of her own way carries it back over the bridge.
func _ship_a_sea(delta: float, wave: float, speed: float, under: float, near: bool) -> void:
	_sea_wait -= delta
	var bow := transform * Vector3(0, 2.0, -model.length_m * 0.46)
	var bite := wave - bow.y + 1.5
	if near or _sea_wait > 0.0 or under > 1.5 or bite < 0.45 or speed < 1.5:
		return
	_sea_wait = randf_range(1.4, 3.2)
	var force := clampf(bite * 0.5 + speed * 0.05, 0.3, 1.6)
	var aft := global_basis.z
	var carry := aft * (5.0 + speed) + _fx.wind * 0.6
	_fx.burst("water_tall", Vector3(bow.x, wave, bow.z), {"count": 60, "life": 1.6, "speed": [3.0, 9.0 * force], "spread": 50.0, "gravity": Vector3(0, -9.8, 0) + carry * 0.5, "size": [0.8, 3.0 * force],
		"color": Color(0.93, 0.96, 0.98, 0.75), "box": Vector3(1.8, 0.3, 1.8), "burst": 0.8, "spin": 0.0})
	# The fine stuff that reaches the people on the bridge.
	_fx.burst("water", transform * Vector3(0, 4.0, -model.length_m * 0.34), {"count": 70, "life": 1.5, "dir": (aft + Vector3(0, 0.35, 0)).normalized(), "speed": [10.0, 20.0], "spread": 14.0,
		"gravity": Vector3(0, -7.0, 0), "size": [0.25, 1.3], "color": Color(0.93, 0.96, 0.98, 0.35 * force), "box": Vector3(2.5, 0.6, 1.5), "burst": 0.6, "spin": 0.0}, 0.45)


var _last_depth := 0.0
var _sinking := 0.0
func _moving_down(depth: float, delta: float) -> bool:
	_sinking = lerpf(_sinking, (depth - _last_depth) / maxf(delta, 0.001), 0.1)
	_last_depth = depth
	return _sinking > 0.02


static func _open(v: Variant) -> bool:
	if v is bool:
		return v
	if v is Dictionary:
		return (v as Dictionary).values().has(true)
	return v is Array and (v as Array).has(true)


func _work_parts(delta: float, boat: Dictionary, speed: float, under: float, near: bool) -> void:
	var p := model.parts
	_planes = _planes.move_toward(Vector2(boat.get("fore_planes_deg", 0.0), boat.get("after_planes_deg", 0.0)), delta * 12.0)
	_rudder = move_toward(_rudder, boat.get("rudder_deg", 0.0), delta * 10.0)
	if _fold < 0.0:
		_fold = 1.0 if under < 0.8 else 0.0
	_fold = move_toward(_fold, 1.0 if under < 0.8 else 0.0, delta / 9.0)
	for s: String in ["p", "s"]:
		var plane: Node3D = p.get("fore_plane_" + s)
		if plane:
			var sign_s := 1.0 if s == "s" else -1.0
			plane.basis = Basis(Vector3.BACK, sign_s * deg_to_rad(82.0) * _fold) * Basis(Vector3.RIGHT, deg_to_rad(_planes.x) * (1.0 - _fold))
	if p.has("after_planes"):
		(p.after_planes as Node3D).rotation.x = -deg_to_rad(_planes.y)
	if p.has("rudder"):
		(p.rudder as Node3D).rotation.y = -deg_to_rad(_rudder)
	_turns += speed * delta * 1.9
	for s: String in ["screw_p", "screw_s"]:
		if p.has(s):
			(p[s] as Node3D).rotation.z = _turns * (1.0 if s == "screw_p" else -1.0)
	var using: Variant = boat.get("periscope", "")
	var up := {"periscope_fwd": using == "search", "periscope_aft": using == "attack"}
	for s: String in _scopes:
		if not p.has(s):
			continue
		var want: float = 4.2 * float(boat.get("periscope_height", 0.0)) if up[s] else 0.0
		_scopes[s] = move_toward(_scopes[s], want, delta * 1.5)
		var tube: Node3D = p[s]
		tube.position = (_rest[s] as Vector3) + Vector3(0, _scopes[s], 0)
		tube.rotation.y = -(deg_to_rad(boat.get("periscope_bearing_deg", 0.0)))
		tube.visible = not near
	if p.has("watch"):
		(p.watch as Node3D).visible = under < 0.8 and not near
	model.arm("oerlikon" in boat.get("refits", []))
	if p.has("gun_aa"):       # a machine gun goes below before she dives; the Oerlikon stays
		(p.gun_aa as Node3D).visible = under < 0.8 or model.top_gun_stays()
	if p.has("ensign"):
		(p.ensign as Node3D).visible = under < 0.8
