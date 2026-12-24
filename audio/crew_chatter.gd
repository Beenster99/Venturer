class_name CrewChatter
extends Node3D
## The talk one overhears aboard: off watch, on watch, in whispers while the boat is hunted, and what is shouted out when a
## charge goes off close by. It is only for the ear. It carries no news, and gives way to every report.

signal overheard(who: String, text: String)

const TALK := "res://audio/crew_chatter.json"
const WAIT := {"calm": Vector2(70.0, 210.0), "after": Vector2(12.0, 45.0), "hunted": Vector2(45.0, 120.0), "home": Vector2(40.0, 120.0)}
const AFTER_S := 240.0       ## How long the talk is of what has just happened.
const SHOUT_GAP_S := 14.0
const LEVEL := {"calm": -8.0, "after": -7.0, "hunted": -11.0, "home": -7.0, "shock": -1.0, "wide": -5.0, "hit": -2.0}
const WITHIN_EARSHOT_DB := -8.0

var crew: CrewVoice
var acoustics: BoatAcoustics
var danger := -1: set = _set_danger
var going_home := false
var _mouth: AudioStreamPlayer3D
var _talks := {}             ## when: [index into _all, ...]
var _all: Array = []
var _heard := {}             ## index: how often
var _lines: Array = []       ## Still to be said: [who, text, when, where].
var _wait := 60.0
var _pause := 0.0
var _since_hunt := INF
var _since_shout := INF


func _ready() -> void:
	_mouth = AudioStreamPlayer3D.new()
	_mouth.bus = CrewVoice.DIRECT
	_mouth.unit_size = 3.0
	_mouth.attenuation_filter_db = 0.0
	add_child(_mouth)
	_all = JSON.parse_string(FileAccess.get_file_as_string(TALK)).talk
	for i in _all.size():
		_talks.get_or_add(_all[i].when, []).append(i)


func _set_danger(now: int) -> void:
	if danger >= 1 and now < 1:
		_since_hunt = 0.0
		_wait = minf(_wait, randf_range(6.0, 20.0))
	elif danger < 1 and now >= 1:
		stop()
		_wait = randf_range(20.0, 60.0)
	danger = now


func mood() -> String:
	if danger >= 1:
		return "hunted"
	if _since_hunt < AFTER_S:
		return "after"
	return "home" if going_home else "calm"


## Somebody calls out: "shock", "wide" or "hit".
func shout(when: String, delay: float) -> void:
	if _since_shout < SHOUT_GAP_S or randf() < 0.35:
		return
	_since_shout = 0.0
	stop()
	_begin(when)
	_pause = delay


func stop() -> void:
	_lines.clear()
	_mouth.stop()


func _process(delta: float) -> void:
	_since_hunt += delta
	_since_shout += delta
	if crew.busy():
		if _mouth.playing and crew.speaking != "":
			_mouth.volume_db = move_toward(_mouth.volume_db, -40.0, delta * 60.0)
			if _mouth.volume_db <= -39.0:
				stop()
		return
	if _mouth.playing:
		return
	_pause -= delta
	if not _lines.is_empty():
		if _pause <= 0.0:
			_say(_lines.pop_front())
		return
	_wait -= delta
	if _wait <= 0.0:
		var when := mood()
		_wait = randf_range(WAIT[when].x, WAIT[when].y)
		_begin(when)


func _begin(when: String) -> void:
	var near := {}           ## Compartments that can be heard from here: where they are.
	for id: String in ["messes", "wardroom", "stowage", "control_room", "engine_room", "motor_room", "bridge"]:
		var heard := acoustics.hear(acoustics.middle(id))
		if id == acoustics.room or (not heard.muffled and heard.db > WITHIN_EARSHOT_DB):
			near[id] = acoustics.middle(id)
	near.any = acoustics.ear + Vector3([-1.6, 1.6].pick_random(), 0.0, randf_range(-2.5, 2.5))
	var fits: Array = _talks.get(when, []).filter(func(i: int) -> bool: return near.has(_all[i].in))
	if fits.is_empty():
		return
	var fewest: int = fits.map(func(i: int) -> int: return _heard.get(i, 0)).min()
	var i: int = fits.filter(func(n: int) -> bool: return _heard.get(n, 0) == fewest).pick_random()
	_heard[i] = fewest + 1
	var at: Vector3 = near[_all[i].in]
	at.y = 1.4 if at.y < 2.0 else at.y
	for l: Array in _all[i].lines:
		_lines.append([l[0], l[1], when, at + Vector3(0.8 if _lines.size() % 2 else -0.8, 0.0, 0.5 if _lines.size() % 2 else -0.3)])


func _say(line: Array) -> void:
	var bank := VoiceBank.shared()
	var words := bank.talk(line[0], line[1]) if bank else null
	if words == null:
		_lines.clear()
		return
	var heard := acoustics.hear(line[3])
	if heard.muffled:
		_lines.clear()
		return
	_mouth.stream = words
	_mouth.volume_db = LEVEL[line[2]] + heard.db
	_mouth.position = heard.position
	_mouth.play()
	_pause = randf_range(0.25, 0.8)
	overheard.emit(line[0], line[1])
