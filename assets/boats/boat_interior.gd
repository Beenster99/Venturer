class_name BoatInterior
extends Node3D
## A walkable boat interior: its lamps, periscopes and the way it shakes. Nothing here changes the game's rules.

const RAISE_SECONDS := 1.5  # the sim sets the pace; this only smooths between its reports
const LAMP_GLOW := {"white": 6.0, "chart": 6.0, "red": 5.0, "dial": 3.0, "shade": 1.6, "hand": 5.0}
const DIM_AMBER := Color(1.0, 0.42, 0.16)

var _lamps: Array[Dictionary] = []
var _light := BoatLamps.new()
var _rooms: BoatRooms
var _calm := false      # the setting that softens flashes: lamps dip once and recover, and never ripple
var _sway := 1.0        # how far things swing, from the settings
var _scopes: Dictionary = {}
var _mode := "white"
var _shock := 0.0
var _relight := false
var _time := 0.0
var _day: SpotLight3D
var _day_colour := Color.BLACK
var _day_strength := 0.0
var _hatch_open := 0.0
var _flicker := RandomNumberGenerator.new()


func _ready() -> void:
	_rooms = get_node_or_null("Rooms") as BoatRooms
	if _rooms:
		BoatLamps.hang_hand_lamps(_rooms)
	for light: Light3D in find_children("Light", "Light3D", true, false):
		if light.get_meta("kind", "") == "day":
			_day = light
		else:
			_register_lamp(light)
	for node: Node3D in find_children("Scope_*", "Node3D", true, false):
		if node.has_meta("scope"):
			_scopes[node.get_meta("scope")] = {"node": node, "up": node.position.y, "travel": float(node.get_meta("hoist_travel_m")),
				"height": 1.0, "wanted": 1.0, "turn": node.get_node("%s_turn" % node.name), "turn_wanted": 0.0,
				"grips": node.find_children("Scope_*_grip_*", "Node3D", true, false)}
	set_periscope("search", 0.0, true)
	set_periscope("attack", 0.0, true)
	set_lighting("white", true)
	if _rooms:
		_rooms.sky_shows.connect(_on_sky_shows)
	var settings := get_node_or_null("/root/Settings")
	if settings:
		settings.changed.connect(_on_setting)
		for key: String in ["accessibility/reduce_flashes", "accessibility/camera_motion"]:
			_on_setting(key, settings.get_value(key))
	var net := get_node_or_null("/root/Net")
	if net and net.has_signal("snapshot_changed"):
		net.snapshot_changed.connect(_on_snapshot.bind(net))
		net.sim_event.connect(_on_sim_event)


func _on_setting(key: String, value: Variant) -> void:
	if key == "accessibility/reduce_flashes":
		_calm = value
	elif key == "accessibility/camera_motion":
		_sway = value


func _on_snapshot(net: Node) -> void:
	set_damage(net.snapshot.get("damage", {}))
	if _light.mend(float(net.snapshot.get("clock", {}).get("time_s", 0.0))):
		_light_changes()
	var seen: Dictionary = net.snapshot.get("periscope", {})
	var boat: Dictionary = net.snapshot.get("boat", {})
	var raised := str(seen.get("raised", ""))
	for id: String in _scopes:
		set_periscope(id, float(seen.get("height", 0.0)) if id == raised else 0.0)
	if _scopes.has(raised):
		_scopes[raised].turn_wanted = -deg_to_rad(float(seen.get("bearing_deg", 0.0)) - float(boat.get("heading_deg", 0.0)))


func _on_sim_event(event: Dictionary) -> void:
	if event.get("type", "") == "charge_explosion":
		shake(float(event.get("shock", 0.0)))
		if _light.burst(_lamps, event) > 0:
			_light_changes()


## "white", "red" or "emergency", as in the snapshot's systems.lighting.
func set_lighting(mode: String, at_once: bool = false) -> void:
	if not BoatLamps.LEVELS.has(mode) or (mode == _mode and not at_once):
		return
	_mode = mode
	_light_changes()
	if at_once:
		for lamp in _lamps:
			lamp.level = lamp.wanted
			_apply(lamp, 1.0)


## The state of each compartment, as in the snapshot's damage: rooms without power go dark.
func set_damage(damage: Dictionary) -> void:
	if _light.read(damage):
		_light_changes()


func _light_changes() -> void:
	_relight = true
	for lamp in _lamps:
		lamp.wanted = _light.wanted(lamp, _mode)
		var power := _light.has_power(lamp.room)
		if lamp.power and not power:
			lamp.failing = BoatLamps.FAILS_IN + (BoatLamps.HAND_LAMP_AFTER if lamp.kind in ["hand", "red"] else 0.0)
		lamp.power = power
	set_process(true)


## The light outside, which falls down the conning tower while the upper hatch is open. strength is 0 at night, 1 at noon.
func set_daylight(colour: Color, strength: float) -> void:
	_day_colour = colour
	_day_strength = clampf(strength, 0.0, 1.0)
	_on_sky_shows(_hatch_open)


func _on_sky_shows(share: float) -> void:
	_hatch_open = share
	if _day == null:
		return
	_day.visible = share * _day_strength > 0.002
	_day.light_color = _day_colour
	_day.light_energy = float(_day.get_meta("energy")) * share * _day_strength
	var sky := _day.get_parent().get_node("Sky") as MeshInstance3D
	(sky.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color = _day_colour * maxf(_day_strength, 0.004)


## Raises or lowers a periscope: "search" or "attack", 0 down to 1 up.
func set_periscope(id: String, height: float, at_once: bool = false) -> void:
	if not _scopes.has(id):
		return
	_scopes[id].wanted = clampf(height, 0.0, 1.0)
	if at_once:
		_scopes[id].height = _scopes[id].wanted
		_place_scope(_scopes[id])
	set_process(true)


## A blow to the hull, 0..1: lamps swing, dip and flicker, then settle.
func shake(strength: float) -> void:
	_shock = clampf(maxf(_shock, strength), 0.0, 1.0)
	set_process(true)


func _register_lamp(light: Light3D) -> void:
	var kind: String = light.get_meta("kind", "white")
	var bulb := light.get_parent() as MeshInstance3D
	var glow: StandardMaterial3D = null
	if bulb and bulb.mesh:
		glow = bulb.mesh.surface_get_material(0).duplicate()
		bulb.set_surface_override_material(0, glow)
	var room := _rooms.compartment_at(_rooms.to_local(light.global_position)) if _rooms else ""
	var space := room
	if _rooms:
		for tower in _rooms.towers:
			if room == tower.name:
				room = tower.on  # The conning tower is lit from the room below it.
	_lamps.append({"light": light, "bulb": bulb, "room": room, "space": space, "power": true, "failing": 0.0, "kind": kind, "energy": light.light_energy, "colour": light.light_color, "glow": glow, "holder": _holder(light), "level": 1.0,
		"wanted": 1.0, "rest": light.position, "seed": _flicker.randf() * 100.0})


## The whole hand lamp a light belongs to, or nothing.
func _holder(light: Light3D) -> Node3D:
	return light.get_parent().get_parent() as Node3D if light.get_meta("kind", "") == "hand" else null


func _process(delta: float) -> void:
	_time += delta
	_shock = move_toward(_shock, 0.0, delta * 0.35)
	var busy := _shock > 0.0 or _light.any_uneasy()
	var changing := false
	for lamp in _lamps:
		if lamp.failing > 0.0:
			lamp.failing -= delta
			changing = true
			if lamp.kind in ["hand", "red"]:
				lamp.level = move_toward(lamp.level, 0.0, delta * 3.0)
				_apply(lamp, 1.0)
				continue
			# The current goes: a few gasps, then nothing.
			lamp.level = lamp.wanted if lamp.failing <= 0.0 else lamp.level
			var left := clampf(lamp.failing / BoatLamps.FAILS_IN, 0.0, 1.0)
			_apply(lamp, left if _calm else left * (0.35 + 0.65 * float(sin(_time * 37.0 + lamp.room.length()) > -0.2)))
			continue
		if lamp.level != lamp.wanted:
			lamp.level = move_toward(lamp.level, lamp.wanted, delta * 3.0)
			changing = true
		var dip := 1.0
		if _calm:
			dip = 1.0 - 0.6 * smoothstep(0.0, 0.8, _shock) if _shock > 0.0 else 1.0
		elif _shock > 0.0:
			var ripple := sin(_time * 31.0 + lamp.seed) * sin(_time * 13.0 + lamp.seed * 2.0)
			dip = clampf(1.0 - _shock * (0.55 + 0.75 * ripple), 0.03, 1.1)
		if not _calm and lamp.power and lamp.kind != "hand":
			dip *= _unsteady(lamp)
		_apply(lamp, dip)
	for scope: Dictionary in _scopes.values():
		var turn: Node3D = scope.turn
		if absf(angle_difference(turn.rotation.y, scope.turn_wanted)) > 0.001:
			turn.rotation.y = lerp_angle(turn.rotation.y, scope.turn_wanted, 1.0 - exp(-8.0 * delta))
			busy = true
		if scope.height != scope.wanted:
			scope.height = move_toward(scope.height, scope.wanted, delta / RAISE_SECONDS)
			_place_scope(scope)
			busy = true
	if _relight and not changing:
		_relight = false
		_refresh_reflections()
	if not busy and not changing:
		set_process(false)


## Fire and water in a room get at the wiring: its lamps sag together now and then, for a moment at a time.
func _unsteady(lamp: Dictionary) -> float:
	var bad := _light.uneasy(lamp.room)
	if bad <= 0.0:
		return 1.0
	var beat := _time * 1.7 + float(hash(lamp.room) % 97)
	var sag := smoothstep(0.86 - 0.35 * bad, 1.0, sin(beat) * sin(beat * 0.37 + 1.0) * 0.5 + 0.5)
	return 1.0 - sag * (0.35 + 0.4 * bad) * (0.75 + 0.25 * sin(_time * 23.0))


## The reflection probes hold one picture each, so they must be taken again after the lamps change.
func _refresh_reflections() -> void:
	for probe: ReflectionProbe in find_children("*", "ReflectionProbe", true, false):
		probe.max_distance = 8.0 if probe.max_distance > 8.0 else 8.01


func _apply(lamp: Dictionary, dip: float) -> void:
	var light: Light3D = lamp.light
	var level: float = lamp.level * dip
	light.visible = level > 0.005
	if lamp.kind == "hand":
		(lamp.holder as Node3D).visible = level > 0.005
	light.light_energy = lamp.energy * level
	light.light_color = DIM_AMBER if lamp.kind == "dial" and _mode != "white" else lamp.colour
	var swing := Vector3(sin(_time * 5.1 + lamp.seed), 0.0, cos(_time * 4.3 + lamp.seed)) * (0.12 if lamp.kind == "hand" else 0.05) * _shock * _sway
	light.position = lamp.rest + (swing if lamp.kind != "dial" else Vector3.ZERO)
	if lamp.glow:
		lamp.glow.emission_energy_multiplier = LAMP_GLOW[lamp.kind] * level


func _place_scope(scope: Dictionary) -> void:
	var node: Node3D = scope.node
	node.position.y = scope.up - scope.travel * (1.0 - smoothstep(0.0, 1.0, scope.height))
	var folded := 1.0 - smoothstep(0.85, 1.0, scope.height)
	for grip: Node3D in scope.grips:
		grip.rotation.z = deg_to_rad(float(grip.get_meta("fold_deg"))) * folded
