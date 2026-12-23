class_name MicMeter
extends Control
## Live microphone level with the open-microphone mark. Uses its own muted capture bus.

const BUS := "MicMeter"

var _level := 0.0
var _peak := 0.0
var _player: AudioStreamPlayer


func _ready() -> void:
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, BUS)
		AudioServer.set_bus_volume_db(AudioServer.bus_count - 1, -80.0)
	_player = AudioStreamPlayer.new()
	_player.stream = AudioStreamMicrophone.new()
	_player.bus = BUS
	# The bus is silent, so measure before its volume with a capture effect.
	var bus := AudioServer.get_bus_index(BUS)
	if AudioServer.get_bus_effect_count(bus) == 0:
		AudioServer.add_bus_effect(bus, AudioEffectCapture.new())
	add_child(_player)
	visibility_changed.connect(_update_running)
	Settings.changed.connect(func(_k: String, _v: Variant) -> void: _update_running())
	_update_running()


func _update_running() -> void:
	var on: bool = is_visible_in_tree() and Settings.get_value("multiplayer/voice_enabled")
	if on and not _player.playing:
		_player.play()
	elif not on:
		_player.stop()


func _process(delta: float) -> void:
	var capture := AudioServer.get_bus_effect(AudioServer.get_bus_index(BUS), 0) as AudioEffectCapture
	var loudest := 0.0
	if capture:
		for frame in capture.get_buffer(capture.get_frames_available()):
			loudest = maxf(loudest, absf(frame.x))
	# Same scale as the threshold setting: 0 is -60 dB and 1 is full.
	var target := clampf((linear_to_db(maxf(loudest, 0.0001)) + 60.0) / 60.0, 0.0, 1.0)
	_level = maxf(target, _level - delta * 1.5)
	_peak = maxf(_level, _peak - delta * 0.35)
	queue_redraw()


func _draw() -> void:
	var y := roundf(size.y * 0.5)
	var width := size.x - 20.0
	draw_rect(Rect2(10, y - 6, width, 12), VTheme.colour("night"))
	var passing: bool = _level >= Settings.get_value("multiplayer/voice_threshold") or Settings.get_value("multiplayer/voice_mode") != "open"
	draw_rect(Rect2(10, y - 6, width * _level, 12), VTheme.colour("good" if passing else "fog"))
	draw_line(Vector2(10 + width * _peak, y - 6), Vector2(10 + width * _peak, y + 6), VTheme.colour("bone"), 2.0)
	if Settings.get_value("multiplayer/voice_mode") == "open":
		var at: float = 10 + width * Settings.get_value("multiplayer/voice_threshold")
		draw_line(Vector2(at, y - 13), Vector2(at, y + 13), VTheme.colour("brass"), 2.0)
