extends Node
## Plays a scripted patrol through the real mixer and records it, to check levels and to listen to.
##   godot --headless res://audio/tests/demo.tscn -- attack|listen|menu <out.wav>

var _t := 0.0
var _plan: Array = []
var _snap := {}
var _scene := {}
var _record := AudioEffectRecord.new()
var _out := ""
var _sound: Node
var _tick := 0.0
var _ship := {}


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[1]
	AudioServer.set_bus_volume_db(0, 0.0)
	AudioServer.add_bus_effect(0, _record)
	_record.set_recording_active(true)
	call("_" + args[0])


func _at(seconds: float, what: Callable) -> void:
	_plan.append([seconds, what])


func _put(section: String, values: Dictionary) -> void:
	if not _snap.has(section):
		_snap[section] = {}
	_snap[section].merge(values, true)


func _event(type: String, extra := {}) -> void:
	var e := {"type": type, "text": "", "severity": "info"}
	e.merge(extra)
	Net.sim_event.emit(e)


func _begin() -> void:
	_put("boat", {"speed_kn": 11.0, "rpm": 260.0, "propulsion": "diesel", "surfaced": true, "depth_m": 4.5, "heading_deg": 0.0, "telegraph": "half", "alive": true})
	_put("systems", {"main_vents_open": false, "main_ballast": 0.0, "blowing": false, "trim_pump": "off", "compressor": false, "silent_running": false, "lighting": "white"})
	_put("environment", {"sea_state": 3, "wind_kn": 16.0, "weather": "rain"})
	_put("threat", {"level": "none"})
	_put("damage", {"hull_stress": 0.0, "compartments": []})
	_put("hydrophone", {"works": true, "own_noise": 0.1, "sounds": []})
	_snap.contacts = []
	Net.snapshot = _snap
	Audio._on_state(&"PATROL", &"LOADING")
	_sound = (load("res://audio/boat_sound.tscn") as PackedScene).instantiate()
	var camera := Camera3D.new()
	camera.position = Vector3(0, 1.62, 1.0)
	add_child(camera)
	add_child(_sound)


func _attack() -> void:
	_begin()
	_at(7, func() -> void:
		_event("order_ack", {"command": "crash_dive"})
		_put("systems", {"main_vents_open": true})
		_put("boat", {"propulsion": "motor", "telegraph": "full", "rpm": 280.0}))
	_at(13, func() -> void: _put("boat", {"surfaced": false, "depth_m": 14.0, "speed_kn": 6.0}))
	_at(18, func() -> void: _put("systems", {"main_vents_open": false, "main_ballast": 1.0}))
	_at(22, func() -> void:
		_put("boat", {"telegraph": "silent", "rpm": 60.0, "speed_kn": 2.0, "depth_m": 60.0})
		_put("systems", {"silent_running": true})
		_put("damage", {"hull_stress": 0.5})
		_snap.contacts = [{"status": "tracked"}]
		_event("contact_new", {"bearing_deg": 40.0}))
	_at(30, func() -> void: _put("threat", {"level": "hunted"}))
	for i in 9:
		_at(31 + i * 2.4, func() -> void: _event("asdic_ping", {"bearing_deg": 40.0, "strength": 0.25 + i * 0.08}))
	_at(32, func() -> void: _ship = {"from": 32.0})
	_at(48, func() -> void: _put("threat", {"level": "under_attack"}))
	for i in 4:
		_at(49 + i * 0.7, func() -> void: _event("charge_splash", {"bearing_deg": 20.0 + i * 40.0, "strength": 0.8}))
	for hit: Array in [[55.0, 420.0, 0.05], [57.5, 210.0, 0.22], [60.0, 60.0, 0.6], [61.6, 25.0, 0.95], [64.5, 180.0, 0.25]]:
		_at(hit[0], func() -> void: _event("charge_explosion", {"bearing_deg": hit[0] * 40.0, "distance_m": hit[1], "above_m": 15.0, "shock": hit[2]}))
	_at(62, func() -> void:
		_event("leak", {"compartment": "control_room"})
		_put("damage", {"compartments": [{"id": "control_room", "leak_tps": 0.06, "water": 0.1, "pump": false}]}))
	_at(72, func() -> void:
		_put("damage", {"compartments": [{"id": "control_room", "leak_tps": 0.0, "water": 0.05, "pump": true}]})
		_event("leak_stopped", {"compartment": "control_room"})
		_put("threat", {"level": "none"})
		_snap.contacts = [])
	_at(88, _finish)


func _listen() -> void:
	_begin()
	_put("boat", {"propulsion": "motor", "surfaced": false, "depth_m": 30.0, "rpm": 60.0, "speed_kn": 2.0})
	_put("environment", {"weather": "clear"})
	_at(2, func() -> void: _sound.set_headphones(true))
	var start := 4.0
	for c: Array in [["steam_recip", 78.0], ["diesel", 95.0, 4], ["turbine", 210.0], ["turbine", 340.0], ["diesel", 220.0], ["electric", 90.0], ["torpedo", 1200.0]]:
		_at(start, func() -> void: _put("hydrophone", {"sounds": [{"kind": c[0], "rpm": c[1], "strength": 0.85, "peak": 0.9, "bearing_deg": 70.0, "blades": c[2] if c.size() > 2 else 3}]}))
		start += 7.0
	_at(start, func() -> void: _put("hydrophone", {"sounds": [{"kind": "steam_recip", "rpm": 78.0, "strength": 0.5, "peak": 0.9, "bearing_deg": 70.0, "blades": 4}, {"kind": "turbine", "rpm": 210.0, "strength": 0.25, "peak": 0.5, "bearing_deg": 100.0, "blades": 3}]}))
	_at(start + 6.0, func() -> void: _put("hydrophone", {"own_noise": 0.9}))
	_at(start + 12.0, func() -> void: _put("hydrophone", {"own_noise": 0.1}))
	_at(start + 18.0, func() -> void: _sound.set_headphones(false))
	_at(start + 22.0, _finish)


func _menu() -> void:
	Audio._on_state(&"MENU", &"BOOT")
	for i in 5:
		_at(6.0 + i * 0.7, func() -> void: Audio.ui("hover"))
	_at(10.0, func() -> void: Audio.ui("click"))
	_at(12.0, func() -> void: Audio.ui("page"))
	_at(14.0, func() -> void: Audio.ui("confirm"))
	_at(16.0, func() -> void: Audio.ui("refused"))
	_at(30.0, _finish)


func _finish() -> void:
	_record.set_recording_active(false)
	_record.get_recording().save_to_wav(_out)
	print("RECORDED ", _out)
	get_tree().quit()


func _process(delta: float) -> void:
	_t += delta
	for step: Array in _plan.duplicate():
		if _t >= step[0]:
			_plan.erase(step)
			step[1].call()
	_tick += delta
	if _tick < 0.1 or _snap.is_empty():
		return
	_tick = 0.0
	if not _ship.is_empty():
		var away: float = 900.0 - (_t - _ship.from) * 42.0
		_scene = {"boat": {"x_m": 0.0, "y_m": 0.0}, "ships": [{"id": "e", "x_m": 60.0, "y_m": away, "speed_kn": 18.0}]}
		_put("hydrophone", {"sounds": [{"kind": "turbine", "rpm": 230.0, "bearing_deg": rad_to_deg(atan2(60.0, away)), "strength": 0.0, "peak": 0.9, "blades": 3}]})
		Net.scene_state = _scene
	Net.snapshot_changed.emit()
