class_name Hydrophone
extends Node
## What the listener hears. It plays exactly the sim's hydrophone.sounds list: each vessel has a voice
## made for its machinery (see source/synth.py), at its true shaft speed, and as loud as the trained
## bearing makes it. The boat's own rush rises with own_noise and buries everything else.

## Shaft speeds each voice was made at. The nearest is used, and shifted in pitch the rest of the way.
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
}
const TRIM_DB := {"electric": -9.0, "pump": -4.0, "torpedo": 1.0}  ## Quiet machinery is quiet at any range.
const MATCH_DEG := 14.0
const FADE_S := 0.45

var active := false: set = _set_active
var _beds := {}      ## name: AudioStreamPlayer
var _contacts: Array[Dictionary] = []  ## {kind, bearing, player, anchor, gain, target, rpm, seen}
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
			c.player.queue_free()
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
		var c := _find(kind, bearing)
		if c.is_empty():
			c = {"kind": kind, "gain": 0.0, "anchor": -1.0, "player": null, "rpm": float(s.get("rpm", 0.0))}
			_contacts.append(c)
		c.bearing = bearing
		c.target = strength
		c.wanted_rpm = float(s.get("rpm", 0.0))
		c.seen = true
	for c in _contacts:
		if not c.seen:
			c.target = 0.0


func _find(kind: String, bearing: float) -> Dictionary:
	var best := {}
	var nearest := MATCH_DEG
	for c in _contacts:
		var off := absf(wrapf(c.bearing - bearing, -180.0, 180.0))
		if c.kind == kind and not c.seen and off < nearest:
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
			if c.player:
				c.player.queue_free()
			_contacts.remove_at(i)
			continue
		c.rpm = lerpf(c.rpm, c.get("wanted_rpm", c.rpm), 1.0 - exp(-delta * 1.5))
		_voice(c)


func _voice(c: Dictionary) -> void:
	var want := file_for(c.kind, c.rpm)
	# Change recording only when clearly past the halfway point, so it never flutters.
	var stale: bool = c.anchor > 0.0 and want.anchor != c.anchor and absf(log(c.rpm / c.anchor)) > absf(log(c.rpm / want.anchor)) + 0.08
	if c.player == null or stale:
		var old: AudioStreamPlayer = c.player
		var fresh := _make(SoundTable.stream(want.file, true))
		var from := randf()
		if old:
			from = fmod(old.get_playback_position() / old.stream.get_length(), 1.0)
			var fade := create_tween()
			fade.tween_property(old, "volume_db", -60.0, 0.35)
			fade.tween_callback(old.queue_free)
		if fresh.stream:
			fresh.play(from * fresh.stream.get_length())
		c.player = fresh
		c.anchor = want.anchor
	c.player.pitch_scale = clampf(c.rpm / c.anchor, 0.5, 2.0) if c.anchor > 0.0 and c.rpm > 0.0 else 1.0
	c.player.volume_db = linear_to_db(maxf(pow(c.gain, 1.35), 0.0001)) - 3.0 + TRIM_DB.get(c.kind, 0.0)


func _level(p: AudioStreamPlayer, db: float, amount: float, delta: float) -> void:
	var now := db_to_linear(p.volume_db)
	p.volume_db = linear_to_db(maxf(lerpf(now, db_to_linear(db) * amount, 1.0 - exp(-delta * 4.0)), 0.0001))


## For tests and tools: what is sounding, loudest first.
func voices() -> Array:
	var out := []
	for c in _contacts:
		if c.player:
			out.append({"kind": c.kind, "db": c.player.volume_db, "pitch": c.player.pitch_scale, "anchor": c.anchor})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.db > b.db)
	return out
