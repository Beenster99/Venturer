class_name Hydrophone
extends Node
## What the listener hears. It plays exactly the sim's hydrophone.sounds list: each vessel has a voice
## made for its machinery (see source/synth.py), at its true shaft speed, and as loud as the trained
## bearing makes it. Between two of the speeds a voice was made at, both sound together, turn for turn, so a
## change of speed is heard as it happens. A ship's trait is laid over her voice and tells her from her
## sisters. The boat's own rush rises with own_noise and buries everything else.

## Shaft speeds each voice was made at. The nearest are used, and shifted in pitch the rest of the way.
const VOICES := {
	"turbine": [110, 170, 260, 400],
	"diesel": [110, 180, 290, 400],
	"motor_ship": [45, 70, 105, 150],  ## A diesel with one four-bladed screw: a cargo ship, not a corvette.
	"steam_recip": [50, 75, 110],
	"steam_escort": [110, 180, 290],  ## Fast piston engines, as in a minesweeper.
	"uboat": [120, 200, 320, 460],
	"cruiser": [90, 150, 230, 320],
	"electric": [60, 110, 190],
	"torpedo": [],
	"pump": [],
	"breaking_up": [],
	"chipped": [75, 150, 300],  ## The traits. See source/traits.py.
	"singing": [200],
}
## trait: [voice laid over hers, dB against her own]
const TRAITS := {"tick": ["chipped", 8.0], "whine": ["singing", -10.0]}
const FLUTTER_TURNS := 5.0       ## A bent shaft swells and fades once in so many turns,
const FLUTTER_DB := [-13.0, 2.0] ## between these.
const TRIM_DB := {"electric": -9.0, "pump": -4.0, "torpedo": 1.0}  ## Quiet machinery is quiet at any range.
const MATCH_DEG := 14.0
const FADE_S := 0.45

var active := false: set = _set_active
var _beds := {}      ## name: AudioStreamPlayer
var _contacts: Array[Dictionary] = []  ## {key, kind, trait, bearing, layers, gain, target, rpm, turns, db, seen}
var _short := {}     ## one-shot kinds: bearing and time last heard, so each is played once
var _own := 0.0
var _works := true


func _ready() -> void:
	for id: String in ["hydro_sea", "hydro_receiver", "hydro_own"]:
		_beds[id] = _make(SoundTable.stream(id, true))


func _make(stream: AudioStream) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = &"Headphones"
	p.volume_db = -80.0
	add_child(p)
	return p


func _set_active(on: bool) -> void:
	if on == active:
		return
	active = on
	for p: AudioStreamPlayer in _beds.values():
		if on:
			p.play(randf() * p.stream.get_length())
		else:
			p.stop()
	if not on:
		for c in _contacts:
			_silence(c)
		_contacts.clear()


## The voice for a sound in the sim's list. "" when there is none.
static func voice_for(sound: Dictionary) -> String:
	var own: String = sound.get("voice", "")  ## A vessel may name its own voice.
	if VOICES.has(own):
		return own
	var kind: String = sound.get("kind", "")
	if kind == "steam_recip" and int(sound.get("blades", 4)) == 3:
		return "steam_escort"
	if kind == "diesel" and int(sound.get("blades", 3)) >= 4:
		return "motor_ship"
	return kind if VOICES.has(kind) else ""


static func file_for(kind: String, rpm: float) -> Dictionary:
	if kind == "breaking_up":
		return {"file": "breaking_up_1", "anchor": 0.0}
	var anchors: Array = VOICES.get(kind, [])
	if anchors.is_empty():
		return {"file": "hydro_" + kind, "anchor": 0.0}
	var best: int = anchors[0]
	for a: int in anchors:
		if absf(log(maxf(rpm, 1.0) / a)) < absf(log(maxf(rpm, 1.0) / best)):
			best = a
	return {"file": "hydro_%s_%d" % [kind, best], "anchor": float(best)}


## hydrophone: the snapshot section. Called whenever a snapshot arrives.
func update_sounds(hydrophone: Dictionary) -> void:
	_works = hydrophone.get("works", true)
	_own = hydrophone.get("own_noise", 0.0)
	if not active:
		return
	var now := Time.get_ticks_msec() / 1000.0
	for c in _contacts:
		c.seen = false
	for s: Dictionary in hydrophone.get("sounds", []):
		var kind: String = s.get("kind", "")
		var strength := clampf(s.get("strength", 0.0), 0.0, 1.0)
		var bearing: float = s.get("bearing_deg", 0.0)
		if kind == "asdic_ping" or kind == "explosion":
			_heard_once(kind, bearing, strength, now)
			continue
		kind = voice_for(s)
		if kind == "":
			continue
		var key: String = str(s.get("key", ""))
		var c := _find(kind, bearing, key)
		if c.is_empty():
			c = {"key": key, "kind": kind, "gain": 0.0, "rpm": float(s.get("rpm", 0.0)), "turns": randf() * FLUTTER_TURNS, "db": -80.0, "layers": {}}
			_contacts.append(c)
		c.trait = s.get("trait", "even")
		c.bearing = bearing
		c.target = strength
		c.wanted_rpm = float(s.get("rpm", 0.0))
		c.seen = true
	for c in _contacts:
		if not c.seen:
			c.target = 0.0


## The voice already sounding for this ship: by her key, or where the sim gives none, by where she was last heard.
func _find(kind: String, bearing: float, key: String) -> Dictionary:
	var best := {}
	var nearest := MATCH_DEG
	for c in _contacts:
		if c.kind != kind or c.seen or c.key != key:
			continue
		if key != "":
			return c
		var off := absf(wrapf(c.bearing - bearing, -180.0, 180.0))
		if off < nearest:
			nearest = off
			best = c
	return best


func _heard_once(kind: String, bearing: float, strength: float, now: float) -> void:
	var last: Dictionary = _short.get(kind, {"t": -10.0, "bearing": 0.0})
	var same := absf(wrapf(last.bearing - bearing, -180.0, 180.0)) < MATCH_DEG
	# A sound stays in the list for a moment. Only its first appearance is a new sound.
	var fresh: bool = now - last.t > 0.6 or not same
	_short[kind] = {"t": now, "bearing": bearing}
	if fresh and strength > 0.02 and _works:
		Audio.play("phones_asdic" if kind == "asdic_ping" else "phones_explosion", null, linear_to_db(pow(strength, 0.8)))


func _process(delta: float) -> void:
	if not active:
		return
	var on := 1.0 if _works else 0.0
	_level(_beds.hydro_sea, -21.0, on, delta)
	_level(_beds.hydro_receiver, -36.0 if _works else -27.0, 1.0, delta)
	_level(_beds.hydro_own, 0.0, pow(clampf(_own, 0.0, 1.0), 1.25) * 1.5 * on, delta)
	for i in range(_contacts.size() - 1, -1, -1):
		var c := _contacts[i]
		c.gain = move_toward(c.gain, c.target * on, delta / FADE_S)
		if c.gain <= 0.001 and not c.seen:
			_silence(c)
			_contacts.remove_at(i)
			continue
		c.rpm = lerpf(c.rpm, c.get("wanted_rpm", c.rpm), 1.0 - exp(-delta * 3.0))
		_voice(c, delta)


func _voice(c: Dictionary, delta: float) -> void:
	c.turns = fmod(c.turns + c.rpm / 60.0 * delta, FLUTTER_TURNS)
	c.db = linear_to_db(maxf(pow(c.gain, 1.35), 0.0001)) - 3.0 + TRIM_DB.get(c.kind, 0.0)
	var swell := 0.0
	if c.trait == "flutter":
		swell = lerpf(FLUTTER_DB[0], FLUTTER_DB[1], 0.5 - 0.5 * cos(TAU * c.turns / FLUTTER_TURNS))
	_play_layer(c, c.kind, c.db + swell)
	for t: String in TRAITS:
		var over: String = TRAITS[t][0]
		if c.trait == t:
			_play_layer(c, over, c.db + TRAITS[t][1])
		elif c.layers.has(over):
			_drop(c.layers, over)


## Sounds one of a contact's voices at her shaft speed, from the recordings made just below and just above it.
func _play_layer(c: Dictionary, kind: String, db: float) -> void:
	if not c.layers.has(kind):
		c.layers[kind] = {}
	var players: Dictionary = c.layers[kind]  # anchor: AudioStreamPlayer
	var shares := blend_for(kind, c.rpm)
	for anchor: float in shares:
		if shares[anchor] > 0.01 and not players.has(anchor):
			players[anchor] = _start(kind, anchor, players)
	for anchor: float in players.keys():
		var p: AudioStreamPlayer = players[anchor]
		var share: float = shares.get(anchor, 0.0)
		if share <= 0.0:
			p.queue_free()
			players.erase(anchor)
			continue
		p.pitch_scale = clampf(c.rpm / anchor, 0.3, 2.5) if anchor > 0.0 and c.rpm > 0.0 else 1.0
		p.volume_db = db + linear_to_db(share)


## {anchor: how loud} for this shaft speed. Two neighbours share it, and their power adds up to one.
static func blend_for(kind: String, rpm: float) -> Dictionary:
	var anchors: Array = VOICES.get(kind, [])
	if anchors.is_empty():
		return {0.0: 1.0}
	if rpm <= anchors[0]:
		return {float(anchors[0]): 1.0}
	for i in range(1, anchors.size()):
		if rpm < anchors[i]:
			var way: float = smoothstep(0.0, 1.0, log(rpm / anchors[i - 1]) / log(float(anchors[i]) / anchors[i - 1])) * PI / 2.0
			return {float(anchors[i - 1]): cos(way), float(anchors[i]): sin(way)}
	return {float(anchors[-1]): 1.0}


## A new recording joins the one already playing at the same point of the shaft's turn, so the beat goes on unbroken.
func _start(kind: String, anchor: float, others: Dictionary) -> AudioStreamPlayer:
	var file := "breaking_up_1" if kind == "breaking_up" else ("hydro_%s_%d" % [kind, anchor] if anchor > 0.0 else "hydro_" + kind)
	var p := _make(SoundTable.stream(file, true))
	if p.stream == null:
		return p
	var from := randf()
	for other: float in others:
		var beside: AudioStreamPlayer = others[other]
		if beside.stream and anchor > 0.0:
			var part := fmod(beside.get_playback_position() / 60.0 * other, 1.0)
			var turns := roundf(p.stream.get_length() / 60.0 * anchor)
			from = (floorf(from * turns) + part) / turns
	p.play(from * p.stream.get_length())
	return p


static func _drop(layers: Dictionary, kind: String) -> void:
	for p: AudioStreamPlayer in layers[kind].values():
		p.queue_free()
	layers.erase(kind)


static func _silence(c: Dictionary) -> void:
	for kind: String in c.layers.keys():
		_drop(c.layers, kind)


func _level(p: AudioStreamPlayer, db: float, amount: float, delta: float) -> void:
	var now := db_to_linear(p.volume_db)
	p.volume_db = linear_to_db(maxf(lerpf(now, db_to_linear(db) * amount, 1.0 - exp(-delta * 4.0)), 0.0001))


## For tests and tools: what is sounding, loudest first.
func voices() -> Array:
	var out := []
	for c in _contacts:
		if c.layers.has(c.kind):
			out.append({"key": c.key, "kind": c.kind, "trait": c.trait, "db": c.db, "rpm": c.rpm, "layers": c.layers.keys()})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.db > b.db)
	return out
