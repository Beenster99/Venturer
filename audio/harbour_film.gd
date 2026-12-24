class_name HarbourFilm
extends Node
## The sound of the two harbour films: a piece of music timed to three equal shots, and the harbour
## around it as each shot would hear it. The boat herself is hushed until the film is over.

const HUSHED: Array[StringName] = [&"HullEngines", &"HullEffects", &"Sea", &"Headphones", &"CrewVoices", &"Telephone"]
const QUIET := -60.0
## Level in dB of each sound in each shot, by where the camera stands.
const SHOTS := {
	"low": {"harbour_water": -9.0, "diesel": -13.0, "gulls": -27.0, "wind_sea": -34.0},
	"quay": {"harbour_water": -16.0, "diesel": -19.0, "gulls": -22.0, "wind_sea": -34.0},
	"high": {"harbour_water": -25.0, "diesel": -27.0, "gulls": -25.0, "wind_sea": -23.0},
}
const ORDER := {false: ["low", "quay", "high"], true: ["high", "low", "quay"]}
const PLACES := {  ## Added to those levels.
	"malta": {},
	"lerwick": {"wind_sea": 11.0, "gulls": -3.0, "harbour_water": 1.0},
}
const BUSES := {"diesel": &"Engines"}

var running := false
var _hush := {}      ## bus: its AudioEffectAmplify
var _loops := {}
var _music: AudioStreamPlayer
var _pipe: AudioStreamPlayer
var _place := ""
var _home := false
var _length := 27.0
var _t := 0.0
var _fade_rate := 0.0


func _ready() -> void:
	for bus in HUSHED:
		var amplify := AudioEffectAmplify.new()
		AudioServer.add_bus_effect(AudioServer.get_bus_index(bus), amplify)
		_hush[bus] = amplify
	for id: String in SHOTS.low:
		_loops[id] = _player(BUSES.get(id, &"Effects"), SoundTable.stream(id, true))
	_music = _player(&"Score", null)
	_pipe = _player(&"Effects", SoundTable.stream("bosuns_pipe"))


func _player(bus: StringName, stream: AudioStream) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	p.stream = stream
	p.volume_db = QUIET
	add_child(p)
	return p


func begin(place: String, coming_home: bool, seconds: float) -> void:
	if running:
		return
	running = true
	_place = place if PLACES.has(place) else "malta"
	_home = coming_home
	_length = maxf(seconds, 3.0)
	_t = 0.0
	for id: String in _loops:
		var p: AudioStreamPlayer = _loops[id]
		p.volume_db = QUIET
		p.pitch_scale = 0.78 if id == "diesel" else 1.0  # Slow ahead in harbour.
		if p.stream:
			p.play(0.0 if id == "gulls" else randf() * p.stream.get_length())
	_music.stream = SoundTable.stream("film_coming_home" if coming_home else "film_setting_out")
	_music.volume_db = 3.0
	_music.play()


## The film reached its end, was skipped, or was left. Music that has reached its last chord may ring.
func finish() -> void:
	if not running:
		return
	running = false
	_fade_rate = 9.0 if _t > _length - 2.0 else 70.0


func _exit_tree() -> void:
	for p: AudioStreamPlayer in _loops.values() + [_music, _pipe]:
		p.stop()
		p.stream = null


func _process(delta: float) -> void:
	for amplify: AudioEffectAmplify in _hush.values():
		amplify.volume_db = move_toward(amplify.volume_db, QUIET if running else 0.0, delta * (60.0 if running else 75.0))
	if not running:
		_fade(_music, _fade_rate, delta)
		for p: AudioStreamPlayer in _loops.values() + [_pipe]:
			_fade(p, 90.0, delta)
		return
	var before := _t
	_t += delta
	var shots: Array = ORDER[_home]
	var shot: String = shots[clampi(int(_t / _length * 3.0), 0, 2)]
	for id: String in _loops:
		var target: float = SHOTS[shot][id] + PLACES[_place].get(id, 0.0)
		# Quick, but not a click, when the picture cuts. Slower as it first comes up from black.
		var p: AudioStreamPlayer = _loops[id]
		if _t < 1.5:
			p.volume_db = lerpf(-45.0, target, _t / 1.5)
		else:
			p.volume_db = move_toward(p.volume_db, target, delta * 45.0)
	# The side is piped as she passes the people on the quay.
	var piped := (shots.find("quay") / 3.0) * _length + 1.6
	if before < piped and _t >= piped:
		_pipe.volume_db = -19.0
		_pipe.play()


func _fade(p: AudioStreamPlayer, rate: float, delta: float) -> void:
	if p.playing:
		p.volume_db -= rate * delta
		if p.volume_db <= QUIET + 5.0:
			p.stop()
