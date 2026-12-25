extends Node
## A watch on the headphones: each trait in turn, the set trained from one sister to another, and a change of speed.
##   godot --headless res://audio/tests/demo_watch.tscn -- <out.wav> [voice] [turns a minute]

var _phones := Hydrophone.new()
var _marks := []
var _record := AudioEffectRecord.new()


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var kind: String = args[1] if args.size() > 1 else "turbine"
	var rpm := float(args[2]) if args.size() > 2 else 240.0
	add_child(_phones)
	AudioServer.add_bus_effect(0, _record)
	_record.set_recording_active(true)
	_phones.active = true
	await get_tree().create_timer(0.5).timeout
	for t: String in ["even", "tick", "whine", "flutter"]:
		await _hear(t, 7.0, func(_x: float) -> Array: return [_ship(kind, t, t, 0.8, rpm)])
		await _hear("", 1.0, func(_x: float) -> Array: return [])
	await _hear("trained from the tick to the whine", 9.0, func(x: float) -> Array:
		return [_ship(kind, "a", "tick", lerpf(0.8, 0.25, smoothstep(0.35, 0.65, x)), rpm), _ship(kind, "b", "whine", lerpf(0.25, 0.8, smoothstep(0.35, 0.65, x)), rpm * 1.06)])
	await _hear("", 1.0, func(_x: float) -> Array: return [])
	await _hear("speeds up and slows down", 16.0, func(x: float) -> Array:
		return [_ship(kind, "c", "tick", 0.8, rpm * (lerpf(0.5, 1.5, smoothstep(0.1, 0.5, x)) if x < 0.6 else lerpf(1.5, 0.4, smoothstep(0.6, 0.95, x))))])
	_record.set_recording_active(false)
	_record.get_recording().save_to_wav(args[0])
	print("RECORDED ", JSON.stringify(_marks))
	get_tree().quit()


func _ship(kind: String, key: String, t: String, strength: float, rpm: float) -> Dictionary:
	return {"key": key, "trait": t, "kind": kind, "strength": strength, "peak": 0.8, "rpm": rpm, "bearing_deg": 40.0, "blades": 3}


func _hear(what: String, seconds: float, sounds: Callable) -> void:
	if what != "":
		_marks.append([snappedf(_record.get_recording().get_length(), 0.01), what])
	for i in int(seconds * 10.0):
		_phones.update_sounds({"works": true, "own_noise": 0.05, "sounds": sounds.call(i / (seconds * 10.0))})
		await get_tree().create_timer(0.1).timeout
