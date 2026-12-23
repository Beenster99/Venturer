extends Node3D
## Every sound of a patrol, driven only by Net.snapshot, Net.scene and Net.sim_event. It holds the
## machinery and sea loops, turns events and changes of state into single sounds, works out how
## dangerous things feel for the music, and owns the hydrophone.
##
## Stations may also call Audio.play("wheel", position) and the like for the player's own hands.
## set_outside(true, under_water) switches from inside the boat to the outside view.

## name: [file, bus, level dB, where in the boat, metres heard at full level]
const LOOPS := {
	"room": ["amb_control_room", &"HullEffects", -19.0, Vector3(0, 1.8, 0), 0.0],
	"fan": ["vent_fan", &"HullEngines", -20.0, Vector3(-0.9, 2.0, -1.5), 3.0],
	"motors": ["motors", &"HullEngines", -4.0, Vector3(0, 0.2, 19.0), 11.0],
	"diesel": ["diesel", &"HullEngines", 2.0, Vector3(0, 0.6, 12.0), 11.0],
	"compressor": ["compressor", &"HullEngines", -7.0, Vector3(1.0, 0.2, 17.0), 9.0],
	"pump": ["ballast_pump", &"HullEngines", -13.0, Vector3(-0.8, -0.8, 2.5), 3.5],
	"blow": ["air_blow", &"HullEffects", -7.0, Vector3(0.9, 0.9, 1.5), 4.0],
	"flood": ["tank_flood", &"HullEffects", -5.0, Vector3(0, -1.5, -2.0), 6.0],
	"leak": ["leak_spray", &"HullEffects", -8.0, Vector3(0, 0.6, 5.0), 3.5],
	"bilge": ["bilge_water", &"HullEffects", -14.0, Vector3(0, -0.6, 1.0), 3.0],
	"hoist": ["periscope_hoist", &"HullEffects", -10.0, Vector3(0, 0.4, 0), 2.5],
	"flow": ["hull_flow", &"Sea", -15.0, Vector3.ZERO, 0.0],
	"waves": ["waves_hull", &"Sea", -15.0, Vector3.ZERO, 0.0],
	"wind": ["wind_sea", &"Sea", -13.0, Vector3.ZERO, 0.0],
	"rain": ["rain", &"Sea", -16.0, Vector3.ZERO, 0.0],
	"deep": ["underwater", &"Sea", -10.0, Vector3.ZERO, 0.0],
}
## Where each compartment is along the boat, for leaks and damage heard from the control room.
const PLACES := {
	"tube_space": -22.0, "torpedo_stowage": -16.0, "accommodation": -8.0, "control_room": 0.0,
	"engine_room": 12.0, "motor_room": 19.0, "after_ends": 25.0,
}
const TUBES := Vector3(0, 0.8, -20.0)
const CLOSE_SHIP_M := 900.0    ## Within this, screws are heard through the hull with no headphones.
const MACHINERY: Array[String] = ["turbine", "diesel", "motor_ship", "steam_recip", "steam_escort", "uboat", "cruiser", "electric"]
const TORPEDO_HEARD_M := 1400.0
const DANGER := {"none": -1, "possible": 0, "hunted": 1, "under_attack": 2}

var outside := false
var under_water := true
var _level := {}        ## loop name: smoothed gain 0..1
var _want := {}
var _pitch := {}
var _players := {}
var _before := {}       ## The last values, for noticing changes.
var _hull_ships := {}   ## ship id: {player, gain, want, kind, rpm, at}
var _torpedo: AudioStreamPlayer3D
var _incoming := {}     ## enemy torpedo id: {player, gain, want}
var _creak_wait := 20.0
var _drip_wait := 6.0
var _thunder_wait := 15.0
var _stress := 0.0
var _wet := 0.0
var _weather := ""
var _worst_danger := -1
var _ended := false
var _phones: Hydrophone


func _ready() -> void:
	for id: String in LOOPS:
		var spec: Array = LOOPS[id]
		var p: Node
		if spec[4] > 0.0:
			var placed := AudioStreamPlayer3D.new()
			placed.unit_size = spec[4]
			placed.attenuation_filter_db = 0.0
			placed.panning_strength = 0.7
			placed.position = spec[3]
			p = placed
		else:
			p = AudioStreamPlayer.new()
		p.stream = SoundTable.stream(spec[0], true)
		p.bus = spec[1]
		p.volume_db = -80.0
		add_child(p)
		_players[id] = p
		_level[id] = 0.0
		_want[id] = 0.0
		_pitch[id] = 1.0
	_torpedo = AudioStreamPlayer3D.new()
	_torpedo.stream = SoundTable.stream("hydro_torpedo", true)
	_torpedo.bus = &"HullEffects"
	_torpedo.unit_size = 14.0
	add_child(_torpedo)
	_phones = Hydrophone.new()
	add_child(_phones)
	Net.snapshot_changed.connect(_on_snapshot)
	Net.sim_event.connect(_on_event)
	Events.station_entered.connect(func(id: StringName) -> void: if id == &"hydrophone": set_headphones(true))
	Events.station_left.connect(func(id: StringName) -> void: if id == &"hydrophone": set_headphones(false))
	_tone(false, true)


func _exit_tree() -> void:
	Audio.listening = false
	Audio.stop_effects()
	_tone(false, true)


## Headphones shut the boat out: its sounds drop back and dull, and the sea opens up.
func set_headphones(on: bool) -> void:
	if on == _phones.active:
		return
	Audio.play("headphones")
	_phones.active = on
	Audio.listening = on
	if on:
		_phones.update_sounds(Net.snapshot.get("hydrophone", {}))
	_tone(on)


func set_outside(on: bool, below: bool = true) -> void:
	outside = on
	under_water = below
	_tone(_phones.active)


func _tone(muffled: bool, at_once := false) -> void:
	var inside_db := 0.0
	var cutoff := 20000.0
	if outside:
		inside_db = -16.0
		cutoff = 500.0
	elif muffled:
		inside_db = -15.0
		cutoff = 700.0
	var sea_cut := 20000.0 if outside and not under_water else (1400.0 if outside else 1300.0)
	for spec: Array in [[&"HullEngines", 0, cutoff, inside_db], [&"HullEffects", 1, cutoff, inside_db], [&"Sea", 0, sea_cut if not muffled or outside else 400.0, 0.0 if not muffled or outside else -12.0]]:
		var bus := AudioServer.get_bus_index(spec[0])
		var filter := AudioServer.get_bus_effect(bus, spec[1]) as AudioEffectLowPassFilter
		if at_once:
			filter.cutoff_hz = spec[2]
			AudioServer.set_bus_volume_db(bus, spec[3])
		else:
			var tween := create_tween().set_parallel()
			tween.tween_property(filter, "cutoff_hz", spec[2], 0.5).set_trans(Tween.TRANS_EXPO)
			tween.tween_method(func(db: float) -> void: AudioServer.set_bus_volume_db(bus, db), AudioServer.get_bus_volume_db(bus), spec[3], 0.5)


# --- State ------------------------------------------------------------------

func _on_snapshot() -> void:
	var snap: Dictionary = Net.snapshot
	var boat: Dictionary = snap.get("boat", {})
	if boat.is_empty():
		return
	var systems: Dictionary = snap.get("systems", {})
	var speed := absf(boat.get("speed_kn", 0.0))
	var rpm := absf(boat.get("rpm", 0.0))
	var diesel: bool = str(boat.get("propulsion", "motor")).begins_with("diesel")
	var surfaced: bool = boat.get("surfaced", false)
	var silent: bool = systems.get("silent_running", false)
	var turning := clampf(rpm / 300.0, 0.0, 1.0)
	_want.room = 0.45 if silent else 1.0
	_want.fan = 0.0 if silent else 0.8
	_want.motors = 0.0 if diesel or rpm < 4.0 else lerpf(0.22, 1.0, turning) * (0.6 if silent else 1.0)
	_pitch.motors = lerpf(0.55, 1.3, turning)
	_want.diesel = lerpf(0.65, 1.0, turning) if diesel else 0.0
	_pitch.diesel = lerpf(0.72, 1.18, turning)
	_want.compressor = 1.0 if systems.get("compressor", false) else 0.0
	var ballast: float = systems.get("main_ballast", 1.0)
	_want.flood = 1.0 if systems.get("main_vents_open", false) and ballast < 0.98 else (0.5 if _rising("q_tank", systems.get("q_tank", 0.0)) else 0.0)
	_want.blow = 1.0 if systems.get("blowing", false) else 0.0
	_want.flow = clampf(speed / 9.0, 0.0, 1.3)
	var environment: Dictionary = snap.get("environment", {})
	var sea := clampf(float(environment.get("sea_state", 2)) / 6.0, 0.0, 1.0)
	var near_surface := 1.0 if surfaced else clampf(1.0 - boat.get("depth_m", 30.0) / 22.0, 0.0, 0.5)
	_want.waves = near_surface * lerpf(0.35, 1.3, sea)
	_want.wind = lerpf(0.2, 1.5, clampf(float(environment.get("wind_kn", 8.0)) / 45.0, 0.0, 1.0)) if surfaced or (outside and not under_water) else 0.0
	_weather = str(environment.get("weather", ""))
	var raining := "rain" in _weather or "storm" in _weather or "squall" in _weather
	_want.rain = near_surface if raining else 0.0
	_want.deep = 1.0 if outside and under_water else 0.0
	_damage(snap.get("damage", {}), systems)
	_controls(snap, boat, systems)
	_danger(snap)
	_phones.update_sounds(snap.get("hydrophone", {}))
	_ships(snap.get("hydrophone", {}))
	_torpedoes()


func _rising(key: String, value: float) -> bool:
	var up: bool = value > _before.get(key, value) + 0.0005
	_before[key] = value
	return up


## True once each time a value changes, but not the first time it is seen.
func _changed(key: String, value: Variant) -> bool:
	var known := _before.has(key)
	var different: bool = known and _before[key] != value
	_before[key] = value
	return different


func _damage(damage: Dictionary, systems: Dictionary) -> void:
	_stress = clampf(damage.get("hull_stress", 0.0), 0.0, 1.0)
	var leak := 0.0
	var water := 0.0
	var pumping: bool = systems.get("trim_pump", "off") != "off"
	var worst := 0.0
	for c: Dictionary in damage.get("compartments", []):
		var here: float = c.get("leak_tps", 0.0)
		leak += here
		water = maxf(water, c.get("water", 0.0) * (1.0 if c.id == "control_room" else 0.5))
		pumping = pumping or c.get("pump", false) == true
		if here > worst:
			worst = here
			_players.leak.position.z = PLACES.get(c.id, 0.0)
	_want.leak = clampf(sqrt(leak * 6.0), 0.0, 1.0)
	_want.bilge = clampf(water * 4.0, 0.0, 1.0)
	_want.pump = 1.0 if pumping else 0.0
	_wet = maxf(_want.leak, _want.bilge)


func _controls(snap: Dictionary, boat: Dictionary, systems: Dictionary) -> void:
	if _changed("telegraph", boat.get("telegraph")):
		Audio.play("telegraph", _station("helm", Vector3(-0.8, 1.2, -1.6)))
	if _changed("vents", systems.get("main_vents_open")) or _changed("blowing", systems.get("blowing")):
		Audio.play("lever", _station("ballast", Vector3(1.0, 1.3, 1.0)))
	for key: String in ["trim_pump", "compressor", "silent_running", "lighting"]:
		if _changed(key, systems.get(key)):
			Audio.play("switch", _station("ballast", Vector3(1.0, 1.4, 1.0)))
	var scope: Dictionary = snap.get("periscope", {})
	var height: float = scope.get("height", 0.0)
	var moving := absf(height - _before.get("height", height)) > 0.002
	if _before.get("hoisting", false) and not moving:
		Audio.play("periscope_stop", Vector3(0, 0.3, 0))
	_before.height = height
	_before.hoisting = moving
	_want.hoist = 1.0 if moving else 0.0
	if _changed("solved", snap.get("solution", {}).get("solved", false)) and _before.solved == true:
		Audio.play("bell", _station("fruit_machine", Vector3(1.0, 1.3, -0.8)))
	for tube: Dictionary in snap.get("weapons", {}).get("tubes", []):
		var key := "tube_%s" % tube.id
		var was: Variant = _before.get(key)
		if _changed(key, tube.state):
			if tube.state == "loading":
				Audio.play("tube_load", TUBES)
			elif tube.state == "ready" or (tube.state == "loaded" and was == "ready"):
				Audio.play("tube_door", TUBES)


func _danger(snap: Dictionary) -> void:
	if _ended:
		return
	var level: int = DANGER.get(snap.get("threat", {}).get("level", "none"), -1)
	if level < 0:
		for c: Dictionary in snap.get("contacts", []):
			if c.get("status") == "tracked":
				level = 0
	Audio.set_danger(level)
	if level >= 1:
		_worst_danger = maxi(_worst_danger, level)
	elif level < 0 and _worst_danger >= 1:
		_worst_danger = -1
		Audio.cue("evaded")


## A ship passing close is heard by everyone, through the plating.
func _ships(hydrophone: Dictionary) -> void:
	for s: Dictionary in _hull_ships.values():
		s.want = 0.0
	var scene: Dictionary = Net.scene
	var boat: Dictionary = scene.get("boat", {})
	if boat.is_empty() or Net.snapshot.boat.get("surfaced", false):
		return
	for ship: Dictionary in scene.get("ships", []):
		var offset := Vector2(ship.x_m - boat.get("x_m", 0.0), ship.y_m - boat.get("y_m", 0.0))
		var distance := offset.length()
		if distance > CLOSE_SHIP_M or ship.get("sunk", false) or absf(ship.get("speed_kn", 0.0)) < 0.5:
			continue
		var voice := _machinery(hydrophone, rad_to_deg(atan2(offset.x, offset.y)))
		if voice.is_empty():
			continue
		var id := str(ship.id)
		if not _hull_ships.has(id) or _hull_ships[id].kind != voice.kind:
			if _hull_ships.has(id):
				_hull_ships[id].player.queue_free()
			var p := AudioStreamPlayer3D.new()
			p.bus = &"Sea"
			p.unit_size = 14.0
			p.volume_db = -80.0
			add_child(p)
			var file := Hydrophone.file_for(voice.kind, voice.rpm)
			p.stream = SoundTable.stream(file.file, true)
			p.play(randf() * p.stream.get_length())
			_hull_ships[id] = {"player": p, "gain": 0.0, "want": 0.0, "kind": voice.kind, "anchor": file.anchor}
		var s: Dictionary = _hull_ships[id]
		s.want = pow(1.0 - distance / CLOSE_SHIP_M, 2.0)
		s.player.pitch_scale = clampf(voice.rpm / s.anchor, 0.5, 2.0)
		s.player.position = _direction(rad_to_deg(atan2(offset.x, offset.y))) * 5.0 + Vector3.UP * lerpf(2.0, 7.0, s.want)


## An enemy torpedo running in: its whine swells through the plating from the side it is on.
func _torpedoes() -> void:
	for id: String in _incoming:
		_incoming[id].want = 0.0
	var boat: Dictionary = Net.scene.get("boat", {})
	for t: Dictionary in Net.scene.get("torpedoes", []):
		var id := str(t.get("id", ""))
		if not _incoming.has(id):
			continue
		var offset := Vector2(t.x_m - boat.get("x_m", 0.0), t.y_m - boat.get("y_m", 0.0))
		var bearing := rad_to_deg(atan2(offset.x, offset.y))
		_incoming[id].want = pow(clampf(1.0 - offset.length() / TORPEDO_HEARD_M, 0.0, 1.0), 2.0)
		_incoming[id].player.position = _direction(bearing) * 4.0 + Vector3.UP


func _torpedo_coming(bearing: float) -> void:
	Audio.play("alarm", Vector3(-0.7, 2.0, 1.0))
	var boat: Dictionary = Net.scene.get("boat", {})
	var best := ""
	var nearest := 20.0
	for t: Dictionary in Net.scene.get("torpedoes", []):
		var offset := Vector2(t.x_m - boat.get("x_m", 0.0), t.y_m - boat.get("y_m", 0.0))
		var off := absf(wrapf(rad_to_deg(atan2(offset.x, offset.y)) - bearing, -180.0, 180.0))
		if off < nearest and not _incoming.has(str(t.get("id", ""))):
			nearest = off
			best = str(t.get("id", ""))
	if best == "":
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = SoundTable.stream("hydro_torpedo", true)
	p.bus = &"HullEffects"
	p.unit_size = 12.0
	p.volume_db = -80.0
	add_child(p)
	p.play(randf() * p.stream.get_length())
	_incoming[best] = {"player": p, "gain": 0.0, "want": 0.0}


## The kind of engine in that direction, as the hydrophone has it. Nothing, if it hears nothing there.
func _machinery(hydrophone: Dictionary, bearing: float) -> Dictionary:
	var best := {}
	var nearest := 25.0
	for s: Dictionary in hydrophone.get("sounds", []):
		var off := absf(wrapf(s.get("bearing_deg", 0.0) - bearing, -180.0, 180.0))
		var kind := Hydrophone.voice_for(s)
		if kind in MACHINERY and off < nearest:
			nearest = off
			best = {"kind": kind, "rpm": maxf(1.0, s.get("rpm", 100.0))}
	return best


## Unit vector inside the boat for a true bearing. The bow is -Z.
func _direction(bearing_deg: float) -> Vector3:
	var relative := deg_to_rad(bearing_deg - Net.snapshot.get("boat", {}).get("heading_deg", 0.0))
	return Vector3(sin(relative), 0.0, -cos(relative))


func _station(id: String, otherwise: Vector3) -> Vector3:
	var interior := get_parent().get_node_or_null("Interior") if get_parent() else null
	var marker := interior.find_child("Stn_" + id, true, false) as Node3D if interior else null
	if marker == null or not marker.is_inside_tree():
		return otherwise
	return marker.global_position + marker.global_basis * Vector3(0, 1.2, -0.5)


# --- Events -----------------------------------------------------------------

func _on_event(e: Dictionary) -> void:
	var bearing: float = e.get("bearing_deg", 0.0)
	var strength: float = clampf(e.get("strength", 0.6), 0.0, 1.0)
	match e.type:
		"asdic_ping":
			Audio.play("asdic", _direction(bearing) * 4.0 + Vector3.UP * 1.5, lerpf(-20.0, 3.0, strength))
		"charge_splash":
			Audio.play("charge_splash", _direction(bearing) * 4.0 + Vector3.UP * 6.0, lerpf(-16.0, 2.0, strength))
		"charge_explosion":
			_explosion(bearing, e.get("distance_m", 400.0), e.get("above_m", 0.0), e.get("shock", 0.0))
		"torpedo_incoming":
			_torpedo_coming(bearing)
		"hull_creak":
			_creak(strength)
		"leak":
			Audio.play("leak_burst", _place(e))
		"equipment_damaged":
			Audio.play("spark" if e.get("equipment", "") in ["motors", "battery", "lighting", "gyro", "hydrophone"] else "rattle", _place(e))
		"equipment_repaired", "leak_stopped":
			Audio.play("spanner", _place(e))
		"torpedo_fired":
			Audio.play("torpedo_fire", TUBES)
			_run_torpedo()
		"tube_loaded":
			Audio.play("tube_door", TUBES)
		"torpedo_hit":
			Audio.play("torpedo_hit", _direction(bearing) * 6.0)
			if _phones.active:
				Audio.play("phones_explosion")
			Audio.cue("hit")
		"contact_sunk":
			Audio.play("breaking_up", _direction(bearing) * 6.0)
		"contact_new":
			if Audio.danger < 1 and _worst_danger < 1:
				Audio.cue("contact")
		"gun_fired":
			if e.get("by", "us") == "us":
				Audio.play("gun_fire", Vector3(0, 4.0, -6.0))
			else:
				Audio.play("gun_far", _direction(bearing) * 8.0 + Vector3.UP * 2.0)
		"shell_splash", "gun_hit":
			var near := clampf(1.0 - e.get("range_m", 200.0) / 4000.0, 0.0, 1.0)
			Audio.play("shell_splash", _direction(bearing) * 7.0 + Vector3.UP * 2.0, lerpf(-22.0, 2.0, near))
		"order_ack":
			if e.get("command", "") == "crash_dive":
				Audio.play("klaxon", Vector3(0.6, 2.0, 1.2))
		"surfaced":
			Audio.play("surface_break")
		"bottomed":
			Audio.play("creak_big", Vector3(0, -1.5, -4.0))
			Audio.play("rattle", Vector3(0, 0.8, 1.0))
		"warning":
			Audio.ui("warning")
		"time_changed":
			Audio.ui("hint")
		"ended":
			_finish(e.get("outcome", {}))


func _place(e: Dictionary) -> Vector3:
	return Vector3(randf_range(-1.0, 1.0), randf_range(0.2, 1.8), PLACES.get(e.get("compartment", ""), 0.0))


func _explosion(bearing: float, distance: float, above: float, shock: float) -> void:
	if _phones.active:
		Audio.play("phones_explosion", null, lerpf(-9.0, 3.0, clampf(shock * 2.0, 0.0, 1.0)))
	var from := _direction(bearing) * 5.0 + Vector3.UP * clampf(above / 6.0, -4.0, 6.0)
	if distance < 3.0 and shock > 0.9:  # A torpedo has struck us.
		Audio.play("torpedo_hit", from, 4.0)
	if shock > 0.35:
		Audio.play("charge_near", from, lerpf(-6.0, 1.0, shock))
		Audio.play("rattle", Vector3(randf_range(-1, 1), 1.2, randf_range(-2, 2)), lerpf(-10.0, 3.0, shock))
		if shock > 0.6:
			Audio.play("glass", Vector3(randf_range(-1, 1), 1.6, randf_range(-2, 2)))
		await get_tree().create_timer(randf_range(0.9, 1.8)).timeout
		_creak(shock)
		return
	# Farther off, the sound arrives after the event: 1,500 metres a second in water.
	await get_tree().create_timer(clampf(distance / 1500.0, 0.0, 3.0)).timeout
	if shock > 0.08:
		Audio.play("charge_mid", from, lerpf(-9.0, 1.0, shock / 0.35))
		Audio.play("rattle", Vector3(0.8, 1.4, 0.5), -16.0)
	else:
		Audio.play("charge_far", from, lerpf(-15.0, 0.0, clampf(1.0 - distance / 5000.0, 0.0, 1.0)))


func _creak(strength: float) -> void:
	var side := -1.0 if randf() < 0.5 else 1.0
	var at := Vector3(side * 2.2, randf_range(0.5, 2.4), randf_range(-5.0, 5.0))
	Audio.play("creak_big" if strength > 0.55 else "creak_small", at, lerpf(-9.0, 2.0, strength), lerpf(1.08, 0.9, strength))


## Our own torpedo running out: a hard whine that shrinks away ahead.
func _run_torpedo() -> void:
	_torpedo.position = Vector3(0, 0, -10.0)
	_torpedo.volume_db = -60.0
	_torpedo.play()
	var tween := create_tween()
	tween.tween_property(_torpedo, "volume_db", -15.0, 1.2).set_delay(0.7)
	tween.tween_property(_torpedo, "volume_db", -60.0, 16.0).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(_torpedo, "position:z", -60.0, 16.0)
	tween.tween_callback(_torpedo.stop)


func _finish(outcome: Dictionary) -> void:
	if _ended:
		return
	_ended = true
	Audio.set_danger(-1)
	var good: bool = str(outcome.get("result", "")) in ["victory", "fought_off", "escaped"]
	Audio.cue("success" if good and Net.snapshot.get("boat", {}).get("alive", true) else "loss")


# --- Every frame ------------------------------------------------------------

func _process(delta: float) -> void:
	for id: String in LOOPS:
		var gain: float = move_toward(_level[id], _want[id], delta * (0.7 if _want[id] > _level[id] else 0.55))
		_level[id] = gain
		var p: Node = _players[id]
		if gain <= 0.001 or p.stream == null:
			if p.playing:
				p.stop()
			continue
		if not p.playing:
			p.pitch_scale = _pitch[id]
			p.play(randf() * p.stream.get_length())
		p.volume_db = LOOPS[id][2] + linear_to_db(gain)
		p.pitch_scale = lerpf(p.pitch_scale, _pitch[id], 1.0 - exp(-delta * 0.9))
	for id: String in _hull_ships.keys():
		var s: Dictionary = _hull_ships[id]
		s.gain = move_toward(s.gain, s.want, delta * 0.35)
		s.player.volume_db = -3.0 + linear_to_db(maxf(s.gain, 0.0001))
		if s.gain <= 0.0 and s.want <= 0.0:
			s.player.queue_free()
			_hull_ships.erase(id)
	for id: String in _incoming.keys():
		var t: Dictionary = _incoming[id]
		t.gain = move_toward(t.gain, t.want, delta * (0.5 if t.want > 0.0 else 1.6))
		t.player.volume_db = -6.0 + linear_to_db(maxf(t.gain, 0.0001))
		if t.gain <= 0.0 and t.want <= 0.0:
			t.player.queue_free()
			_incoming.erase(id)
	_wandering(delta)


## Small sounds with no single cause: the hull settling under pressure, drips, thunder.
func _wandering(delta: float) -> void:
	_creak_wait -= delta * lerpf(0.0, 1.6, _stress) if _stress > 0.15 else 0.0
	if _creak_wait <= 0.0:
		_creak_wait = randf_range(16.0, 44.0)
		_creak(_stress * randf_range(0.55, 1.0))
	_drip_wait -= delta * (1.0 + 5.0 * _wet)
	if _drip_wait <= 0.0:
		_drip_wait = randf_range(3.0, 14.0)
		Audio.play("drip", Vector3(randf_range(-1.6, 1.6), 0.1, randf_range(-3.5, 3.5)))
	if ("storm" in _weather or "thunder" in _weather) and _level.waves > 0.2:
		_thunder_wait -= delta
		if _thunder_wait <= 0.0:
			_thunder_wait = randf_range(14.0, 50.0)
			Audio.play("thunder", null, randf_range(-8.0, 0.0))


## For tests and tools: the loops that can be heard now.
func sounding() -> Dictionary:
	var out := {}
	for id: String in LOOPS:
		if _level[id] > 0.01:
			out[id] = _level[id]
	return out
