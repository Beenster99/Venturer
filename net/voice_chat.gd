class_name VoiceChat
extends Node
## Microphone to friends, and friends to speakers. The microphone is only opened while a friend is aboard and voice chat
## is on, and nothing is sent unless the player is holding push to talk or, in open mode, actually speaking.

const START_FRAMES := 3        # 60 ms held back at the start of each burst, to ride out uneven arrival
const MAX_WAITING := 12
const HANG_S := 0.35           # open mode keeps sending this long after the last loud sound

var muted := false             # the player's own microphone, by the mute key
var _latched := false          # opened by one press, in the setting that keeps it open until the next
var _last_state := ""

var _listening := false
var _device := ""
var _codec := VoiceCodec.new()
var _sequence := 0
var _waiting := PackedFloat32Array()   # at 16 kHz, less than one frame
var _position := 0.0
var _last := 0.0
var _low := 0.0
var _hang := 0.0
var _softer := {}      # peer id -> decibels
var _speakers := {}
var _muted := {}


class Speaker:
	var player: AudioStreamPlayer
	var playback: AudioStreamGeneratorPlayback
	var frames := {}           # sequence -> samples
	var next := -1
	var started := false
	var last := PackedFloat32Array()
	var missed := 0


func _ready() -> void:
	Net.voice_received.connect(receive)


func set_muted(peer_id: int, muted: bool) -> void:
	_muted[peer_id] = muted
	if muted and _speakers.has(peer_id):
		_speakers[peer_id].frames.clear()


func _setting(key: String, fallback: Variant) -> Variant:
	var v: Variant = Settings.get_value("multiplayer/" + key)
	return v if v != null else fallback


func _process(_delta: float) -> void:
	_mind_microphone()
	for id: int in _speakers.keys():
		_play(id, _speakers[id])


# ---------------------------------------------------------------- Speaking

func _mind_microphone() -> void:
	var friends := 0
	for seat: Dictionary in Net._roster:
		friends += int(seat.connected)
	var wanted: bool = friends > 1 and Net.get_state() in ["lobby", "loading", "in_patrol"] and _setting("voice_chat", true)
	var device := str(_setting("voice_input_device", "Default"))
	if wanted and device != _device:
		_device = device
		AudioServer.input_device = device if device in AudioServer.get_input_device_list() else "Default"
	if wanted != _listening:
		_listening = wanted
		if AudioServer.set_input_device_active(wanted) != OK and wanted:
			Net.notice.emit("The microphone can't be opened. Check that Windows lets games use it.")
	if Net.get_state() != _last_state:
		_last_state = Net.get_state()
		_latched = false  # nobody leaves a patrol with the microphone still open
	if not _listening:
		_latched = false
		return
	var count := AudioServer.get_input_frames_available()
	if count > 0:
		hear(AudioServer.get_input_frames(count), AudioServer.get_input_mix_rate(), _open_channel())


func _unhandled_input(event: InputEvent) -> void:
	if _listening and InputMap.has_action("push_to_talk") and event.is_action_pressed("push_to_talk") and _press_once():
		_latched = not _latched
	if _listening and event.is_action_pressed("mute_voice"):
		muted = not muted
		Net.notice.emit("Your microphone is off." if muted else "Your microphone is on.")
		get_viewport().set_input_as_handled()


func _open_channel() -> int:
	if muted:
		return 0
	if str(_setting("voice_mode", "push_to_talk")).begins_with("push"):
		if _press_once():
			return int(_latched)
		return 1 if InputMap.has_action("push_to_talk") and Input.is_action_pressed("push_to_talk") else 0
	return 2


func _press_once() -> bool:
	return str(Settings.get_value("controls/talk_mode")) == "toggle"


## Whether what is said here reaches the others at this moment.
func is_open() -> bool:
	return _listening and (_open_channel() == 1 or (_open_channel() == 2 and _hang > 0.0))


## channel: 0 shut, 1 open, 2 open while there is speech.
func hear(sound: PackedVector2Array, rate: float, channel: int) -> void:
	if channel == 0:
		_waiting.clear()
		_hang = 0.0
		return
	var step := rate / VoiceCodec.RATE
	var smooth := 1.0 - exp(-TAU * 6500.0 / rate)  # keeps hiss above the new range from folding back into it
	for frame in sound:
		var before := _low
		_low += ((frame.x + frame.y) * 0.5 - _low) * smooth
		_position += 1.0
		while _position >= step:
			_position -= step
			_waiting.append(lerpf(_low, before, clampf(_position, 0.0, 1.0)))
	while _waiting.size() >= VoiceCodec.FRAME:
		var samples := _waiting.slice(0, VoiceCodec.FRAME)
		_waiting = _waiting.slice(VoiceCodec.FRAME)
		var loud := 0.0
		for s in samples:
			loud += s * s
		loud = sqrt(loud / VoiceCodec.FRAME)
		if loud > db_to_linear(float(_setting("voice_threshold", 0.36)) * 60.0 - 60.0):
			_hang = HANG_S
		else:
			_hang -= 0.02
		if channel == 1 or _hang > 0.0:
			Net.send_voice(_sequence, _codec.encode(samples))
		_sequence += 1


# ---------------------------------------------------------------- Hearing

func receive(peer_id: int, sequence: int, packet: PackedByteArray) -> void:
	if _muted.get(peer_id, false) or not _setting("voice_chat", true):
		return
	if not _speakers.has(peer_id):
		_speakers[peer_id] = _new_speaker()
	var speaker: Speaker = _speakers[peer_id]
	if absi(sequence - speaker.next) > 100:  # they rejoined, or fell silent for a while
		speaker.frames.clear()
		speaker.started = false
		speaker.next = sequence
	if sequence < speaker.next and speaker.started:
		return  # too late to be heard
	var samples := VoiceCodec.decode(packet)
	if samples.size() == VoiceCodec.FRAME:
		speaker.frames[sequence] = samples


func _new_speaker() -> Speaker:
	var speaker := Speaker.new()
	var stream := AudioStreamGenerator.new()
	stream.mix_rate = VoiceCodec.RATE
	stream.buffer_length = 0.12
	speaker.player = AudioStreamPlayer.new()
	speaker.player.stream = stream
	speaker.player.bus = &"Voice" if AudioServer.get_bus_index("Voice") >= 0 else &"Master"
	add_child(speaker.player)
	speaker.player.play()
	speaker.playback = speaker.player.get_stream_playback()
	return speaker


func _play(id: int, speaker: Speaker) -> void:
	if speaker.playback == null:
		return
	speaker.player.volume_db = linear_to_db(maxf(0.0001, float(_setting("voice_volume", 1.0)) * _own_volume(id))) + _softer.get(id, 0.0)
	while speaker.playback.get_frames_available() >= VoiceCodec.FRAME:
		var samples := next_frame(speaker)
		if samples.is_empty():
			return
		var out := PackedVector2Array()
		out.resize(VoiceCodec.FRAME)
		for i in VoiceCodec.FRAME:
			out[i] = Vector2(samples[i], samples[i])
		speaker.playback.push_buffer(out)


## Set by whoever knows where people are: how much quieter a friend sounds for being behind a shut door. Never by much.
func set_softer(id: int, db: float) -> void:
	_softer[id] = clampf(db, -6.0, 0.0)


func _own_volume(id: int) -> float:
	if not Settings.has_method("get_player_volume"):
		return 1.0
	for seat: Dictionary in Net._roster:
		if seat.peer_id == id:
			return float(Settings.call("get_player_volume", seat.name))
	return 1.0


## The next 20 ms, or nothing while there is nothing to say. A lost frame is covered by an echo of the last one.
static func next_frame(speaker: Speaker) -> PackedFloat32Array:
	if not speaker.started:
		if speaker.frames.size() < START_FRAMES:
			return PackedFloat32Array()
		speaker.started = true
		speaker.next = speaker.frames.keys().min()
		speaker.missed = 0
	if speaker.frames.size() > MAX_WAITING:
		speaker.next = speaker.frames.keys().max() - START_FRAMES  # fallen behind, so skip ahead
		for old: int in speaker.frames.keys():
			if old < speaker.next:
				speaker.frames.erase(old)
	var samples: PackedFloat32Array
	if speaker.frames.has(speaker.next):
		samples = speaker.frames[speaker.next]
		speaker.frames.erase(speaker.next)
		speaker.last = samples
		speaker.missed = 0
	else:
		speaker.missed += 1
		if speaker.missed > 5 and speaker.frames.is_empty():
			speaker.started = false
			return PackedFloat32Array()
		samples = speaker.last.duplicate()
		var level := pow(0.5, speaker.missed)
		for i in samples.size():
			samples[i] *= level * (1.0 - 0.5 * i / samples.size())
	speaker.next += 1
	return samples
