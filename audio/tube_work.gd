class_name TubeWork
extends Node
## A torpedo drawn back out of its tube, checked, and run home, as weapons.tubes tells it: loud chain and steel, then
## a quiet spell with small tools and the gyro, then loud again. It is heard while hands are at it, and stops with them.

const STAGES := {
	"draw": {"file": "torpedo_haul", "db": 0.0, "size": 12.0, "pitch": 1.0, "over": "tube_load", "over_db": -1.0, "every": [5.0, 8.0]},
	"home": {"file": "torpedo_haul", "db": 0.0, "size": 12.0, "pitch": 0.93, "over": "tube_load", "over_db": -1.0, "every": [5.0, 8.0]},
	"check": {"file": "torpedo_check", "db": -15.5, "size": 2.5, "pitch": 1.0, "over": "spanner", "over_db": -9.0, "every": [4.0, 9.0]},
}
const STOP_S := 0.04   ## At once, but without a click.

var _acoustics: BoatAcoustics
var _at := {}          ## tube id: where her door is
var _work := {}        ## tube id: {stage, player, wait, over}


func _init(acoustics: BoatAcoustics, interior: Node) -> void:
	_acoustics = acoustics
	if interior:
		for door: Node in interior.find_children("Ctl_tube_door_*", "Node3D", true, false):
			_at[str(door.name).trim_prefix("Ctl_tube_door_")] = door


func _exit_tree() -> void:
	for id: String in _work.keys():
		_stop(id, true)


func place(id: String) -> Vector3:
	return BoatAcoustics.centre(_at[id]) if is_instance_valid(_at.get(id)) else _acoustics.middle("tube_space")


func update(tubes: Array) -> void:
	var busy := {}
	for tube: Dictionary in tubes:
		var stage: String = str(tube.get("stage", ""))
		if tube.get("state") == "service" and _hands(tube.get("hands", 0)) > 0 and STAGES.has(stage):
			busy[str(tube.id)] = stage
	for id: String in _work.keys():
		if busy.get(id) != _work[id].stage:
			_stop(id)
	for id: String in busy:
		if not _work.has(id):
			_begin(id, busy[id])


## A number of men, or the list of them.
static func _hands(value: Variant) -> int:
	return value.size() if value is Array or value is Dictionary else int(value) if value is int or value is float else 0


## Something was found and put right.
func checked(id: String, found: Variant) -> void:
	if found != null and not str(found) in ["", "nothing"]:
		Audio.play("part_seats", place(id))


func _begin(id: String, stage: String) -> void:
	var s: Dictionary = STAGES[stage]
	var p := AudioStreamPlayer3D.new()
	p.stream = SoundTable.stream(s.file, true)
	p.unit_size = s.size
	p.pitch_scale = s.pitch
	p.attenuation_filter_db = 0.0
	p.panning_strength = 0.7
	add_child(p)
	_work[id] = {"stage": stage, "player": p, "wait": randf_range(0.4, 1.5), "over": null}
	_put(id)
	# The check begins with the tools, so the gyro is always heard to start. The tackle may be anywhere in its round.
	p.play(0.0 if stage == "check" else randf() * p.stream.get_length())


func _stop(id: String, now := false) -> void:
	var w: Dictionary = _work[id]
	_work.erase(id)
	for p: Variant in [w.player, w.over]:
		if not is_instance_valid(p) or (p == w.over and p.get_meta("id", "") != STAGES[w.stage].over):
			continue  # that player has gone on to another sound
		if now:
			p.stop()
			continue
		var fade := create_tween()
		fade.tween_property(p, "volume_db", -60.0, STOP_S)
		fade.tween_callback(p.stop if p == w.over else p.queue_free)


func _put(id: String) -> void:
	var w: Dictionary = _work[id]
	var heard := _acoustics.hear(place(id))
	w.player.position = heard.position
	w.player.volume_db = STAGES[w.stage].db + heard.db
	w.player.bus = Audio.THROUGH[&"HullEffects"] if heard.muffled else &"HullEffects"


func _process(delta: float) -> void:
	for id: String in _work:
		_put(id)
		var w: Dictionary = _work[id]
		w.wait -= delta
		if w.wait <= 0.0:
			var s: Dictionary = STAGES[w.stage]
			w.wait = randf_range(s.every[0], s.every[1])
			w.over = Audio.play(s.over, place(id), s.over_db)
