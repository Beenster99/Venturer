class_name TubeWork
extends Node
## The sailors' slow work at the tubes, as weapons.tubes tells it: loading one, or drawing a torpedo out, checking it and
## running it home. A player at the same job makes a sound with every stroke (see source/strokes.py), so these loops
## keep out of his way: they belong to work that goes on with no player's hands at it. Only the gyro runs for both.

const STAGES := {
	"draw": {"file": "torpedo_haul", "db": 0.0, "size": 12.0, "pitch": 1.0, "over": "tube_load", "over_db": -1.0, "every": [5.0, 8.0]},
	"home": {"file": "torpedo_haul", "db": 0.0, "size": 12.0, "pitch": 0.93, "over": "tube_load", "over_db": -1.0, "every": [5.0, 8.0]},
	"check": {"file": "torpedo_check", "db": -15.5, "size": 2.5, "pitch": 1.0, "over": "spanner", "over_db": -9.0, "every": [4.0, 9.0]},
}
## What the sailors are heard to do as each stage of loading begins.
const LOADING := {"drain": "tube_drain", "open": "tube_door_open", "rig": "tackle_heave", "haul": "tube_load", "shut": "tube_door_shut"}
const MOVING_S := 2.5  ## The sim moves the work on once a second.
const STOP_S := 0.04   ## At once, but without a click.

var hauling := false   ## the sailors have a torpedo on the chain hoist
var _acoustics: BoatAcoustics
var _at := {}          ## tube id: where her door is
var _work := {}        ## tube id: {stage, player, wait, over}
var _seen := {}        ## tube id: {progress, moved, begun}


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
	hauling = false
	for tube: Dictionary in tubes:
		var id := str(tube.id)
		var stage: String = str(tube.get("stage", ""))
		var sailors := _sailors(id, tube)
		if tube.get("state") == "service" and STAGES.has(stage) and (sailors or stage == "check" and _hands(tube.get("hands", 0)) > 0):
			busy[id] = stage
		elif tube.get("state") == "loading" and sailors:
			hauling = hauling or stage == "haul"
			if _seen[id].begun != stage and LOADING.has(stage):
				Audio.play(LOADING[stage], place(id))
			_seen[id].begun = stage
		if _work.has(id):
			_work[id].sailors = sailors
	for id: String in _work.keys():
		if busy.get(id) != _work[id].stage:
			_stop(id)
	for id: String in busy:
		if not _work.has(id):
			_begin(id, busy[id])


## Whether the work goes on without a player: the sim says so, or it moves with nobody's hands at it.
func _sailors(id: String, tube: Dictionary) -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	var progress := float(tube.get("progress", 0.0))
	if not _seen.has(id) or not tube.get("state") in ["loading", "service"]:
		_seen[id] = {"progress": progress, "moved": -INF, "begun": ""}
	var s: Dictionary = _seen[id]
	if progress > s.progress:
		s.moved = now
	s.progress = progress
	if tube.has("sailors"):
		return tube.sailors == true
	return _hands(tube.get("hands", 0)) == 0 and now - s.moved < MOVING_S


## The door goes to, unless a player has just shut it himself.
func shut(id: String) -> void:
	if Audio.since("tube_door_shut") > 4.0:
		Audio.play("tube_door", place(id))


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
	_work[id] = {"stage": stage, "player": p, "wait": randf_range(0.4, 1.5), "over": null, "sailors": false}
	_put(id)
	# The gyro is always heard to start. The tackle may be anywhere in its round.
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
			if w.sailors:
				w.over = Audio.play(s.over, place(id), s.over_db)
